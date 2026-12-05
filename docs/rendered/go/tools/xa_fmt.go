// [Alien pure view (go) | 469 fns, 0 structs | 35 effectful]
// effects: sys-exec=24, pmap=2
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
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// Rebuild CST item replacing its node while preserving lead-triv & eol-cmt (single-eval).
// macro
func xafItemWithNode(it any, nd any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("it#"), alUnquote(it))), alList(alSym("xaf-mk-item"), alList(alSym("xaf-item-triv"), alSym("it#")), alUnquote(nd), alList(alSym("xaf-item-eol"), alSym("it#")))))
}

// Return (values t (xaf-mk-list-node items trail)) if chg, else (values nil orig).
// macro
func xafRetListIf(chg any, items any, trail any, orig any) any {
	return alQuasiquote(alList(alSym("if"), alUnquote(chg), alList(alSym("values"), alList(alSym("not"), nil), alList(alSym("xaf-mk-list-node"), alUnquote(items), alUnquote(trail))), alList(alSym("values"), nil, alUnquote(orig))))
}

// Eager self-test runner (runs every form without short-circuiting) + unchanged helper.
// macro
func xafAllPass(forms ...any) any {
	if (forms == nil) {
		return alQuasiquote(alList(alSym("not"), nil))
	} else if (alTail(forms) == nil) {
		return alHead(forms)
	} else {
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("ok#"), alUnquote(alHead(forms))), alList(alSym("rest#"), alList(alSym("xaf-all-pass"), alUnquoteSplice(alTail(forms))))), alList(alSym("and"), alSym("ok#"), alSym("rest#"))))
	}
}

// Self-test helper asserting that formatting leaves a source snippet byte-identical.
// macro
func xafStUnchanged(name any, src any, flags any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("s#"), alUnquote(src))), alList(alSym("xaf-st-case"), alUnquote(name), alSym("s#"), alSym("s#"), alUnquote(flags))))
}

// Shared type aliases for common formatter containers and pure higher-order callbacks.
type XafStrList = []string

type XafStrSet = map[string]bool

type XafStrMap = map[string]string

type XafParseRes = struct{ Head bool; Tail any }

type XafPred[A any] = func(A) bool

type XafCmp[A any] = func(A, A) bool

// Classify ASCII whitespace bytes (space, tab, LF, CR) for tokenization.
func xafWsP(cc int64) bool {
	return ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13))
}

// Identify delimiter bytes that terminate plain atoms in the Alien reader grammar.
func xafDelimP(cc int64) bool {
	return (alTruthy(xafWsP(cc)) ||
		(cc == 40) ||
		(cc == 41) ||
		(cc == 59) ||
		(cc == 34) ||
		(cc == 39) ||
		(cc == 44) ||
		(cc == 96))
}

// Tail-recursive accumulator measuring list length without stack growth.
func xafListLenLoop[A any](xs []A, n int64) int64 {
	if (xs == nil) {
		return n
	} else {
		return xafListLenLoop(alTail(xs), alWrap((n + 1)))
	}
}

// Compute proper list length for AST/CST arity and bounds checks.
func xafListLen[A any](xs []A) int64 {
	return xafListLenLoop(xs, 0)
}

// Prepend reversed elements onto a tail list in linear time.
func xafRevAppend[A any](rxs []A, tail []A) []A {
	if (rxs == nil) {
		return tail
	} else {
		return xafRevAppend(alTail(rxs), alCons(alHead(rxs), tail))
	}
}

// Non-destructively concatenate two lists for trivia and AST item splicing.
func xafAppend[A any](xs []A, ys []A) []A {
	return xafRevAppend(reverse(xs), ys)
}

// Check whether a pure predicate holds for at least one element of a list.
func xafAnyP[A any](xs []A, pred XafPred[A]) bool {
	if (xs == nil) {
		return nil
	} else if alTruthy(pred(alHead(xs))) {
		return true
	} else {
		return xafAnyP(alTail(xs), pred)
	}
}

// Check whether a pure predicate holds for every element of a list.
func xafAllP[A any](xs []A, pred XafPred[A]) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(pred(alHead(xs))) {
		return xafAllP(alTail(xs), pred)
	} else {
		return nil
	}
}

// Build an indentation string using 16-, 4-, and 1-space chunks to cut allocations.
func xafSpacesLoop(n int64, acc XafStrList) string {
	if (n <= 0) {
		return bytesConcat(acc)
	} else if (n >= 16) {
		return xafSpacesLoop(alWrap((n - 16)), alCons("                ", acc))
	} else if (n >= 4) {
		return xafSpacesLoop(alWrap((n - 4)), alCons("    ", acc))
	} else {
		return xafSpacesLoop(alWrap((n - 1)), alCons(" ", acc))
	}
}

// Produce an indentation prefix of ASCII spaces for emitted lines.
func xafSpaces(n int64) string {
	if (n <= 0) {
		return ""
	} else {
		return xafSpacesLoop(n, nil)
	}
}

// Scan backward from a byte offset to the preceding newline to find its column.
func xafLineColLoop(src string, pos int64, i int64) int64 {
	if (i < 0) {
		return pos
	} else if (alAt(src, i) == 10) {
		return alWrap((pos - alWrap((i + 1))))
	} else {
		return xafLineColLoop(src, pos, alWrap((i - 1)))
	}
}

// Compute the 0-based source column of a token for span-preserving reindentation.
func xafLineCol(src string, pos int64) int64 {
	return xafLineColLoop(src, pos, alWrap((pos - 1)))
}

// Check whether a rendered fragment spans multiple lines to decide inline vs. block layout.
func xafHasNl(s string) bool {
	return (bytesFindByte(s, 0, 10) >= 0)
}

// Strip trailing horizontal whitespace and CR bytes from the end of a comment slice.
func xafTrimRightLoop(s string, i int64) string {
	if (i <= 0) {
		return ""
	} else {
		c := alAt(s, alWrap((i - 1)))
		if ((c == 32) || (c == 9) || (c == 13)) {
			return xafTrimRightLoop(s, alWrap((i - 1)))
		} else {
			return alSub(s, 0, i)
		}
	}
}

// Normalize captured comment text by removing trailing spaces, tabs, and CR.
func xafTrimRight(s string) string {
	return xafTrimRightLoop(s, alLen(s))
}

// Locate the first newline byte in a string, or -1 if single-line.
func xafFirstNlPos(s string) int64 {
	return bytesFindByte(s, 0, 10)
}

// Scanner state shared by every raw-text scanner below; it mirrors the builtin reader's tokenizer (parse-lisp) exactly.
// Mode: nil = at a token start (after whitespace, a delimiter or a closed literal), 1 = inside a plain atom (a `|` there is an
// ordinary byte), 34 = inside "string", 124 = inside |symbol|. Inside a literal a backslash escapes the next byte and only the
// matching unescaped terminator closes it (`;` `(` `"` ... are ordinary bytes there). `esc` = previous byte was an escaping
// backslash.
// Check whether the raw-text scanner is currently inside a string or |symbol| literal.
func xafLitP(m any) any {
	return alAnd(m, func() any { return ((m == 34) || (m == 124)) })
}

// Advance the raw-text scanner mode on one non-literal, non-comment byte.
func xafStepMode(c any) any {
	if (c == 34) {
		return 34
	} else if (c == 124) {
		return 124
	} else if alTruthy(xafDelimP(c)) {
		return nil
	} else {
		return 1
	}
}

// Mode after consuming s[i,end). A `;` outside a literal skips to the end of its line. Mode 1 never survives a line end.
func xafScanMode(s any, i any, end any, m any, esc any) any {
	if (i >= end) {
		if alEq(m, 1) {
			return nil
		} else {
			return m
		}
	} else {
		c := alAt(s, i)
		if alTruthy(xafLitP(m)) {
			if alTruthy(esc) {
				return xafScanMode(s, alWrap((i + 1)), end, m, nil)
			} else if (c == 92) {
				return xafScanMode(s, alWrap((i + 1)), end, m, true)
			} else if (c == m) {
				return xafScanMode(s, alWrap((i + 1)), end, nil, nil)
			} else {
				return xafScanMode(s, alWrap((i + 1)), end, m, nil)
			}
		} else if (c == 59) {
			nl := bytesFindByte(s, i, 10)
			if ((nl < 0) || (nl >= end)) {
				return nil
			} else {
				return xafScanMode(s, nl, end, nil, nil)
			}
		} else if (alEq(m, 1) && (c == 124)) {
			return xafScanMode(s, alWrap((i + 1)), end, 1, nil)
		} else {
			return xafScanMode(s, alWrap((i + 1)), end, xafStepMode(c), nil)
		}
	}
}

// Does s[i,n) (one line, starting in mode m) contain a `;` comment outside any literal?
func xafLineHasCmtLoop(s any, i any, n any, m any, esc any) any {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if alTruthy(xafLitP(m)) {
			if alTruthy(esc) {
				return xafLineHasCmtLoop(s, alWrap((i + 1)), n, m, nil)
			} else if (c == 92) {
				return xafLineHasCmtLoop(s, alWrap((i + 1)), n, m, true)
			} else if (c == m) {
				return xafLineHasCmtLoop(s, alWrap((i + 1)), n, nil, nil)
			} else {
				return xafLineHasCmtLoop(s, alWrap((i + 1)), n, m, nil)
			}
		} else if (c == 59) {
			return true
		} else if (alEq(m, 1) && (c == 124)) {
			return xafLineHasCmtLoop(s, alWrap((i + 1)), n, 1, nil)
		} else {
			return xafLineHasCmtLoop(s, alWrap((i + 1)), n, xafStepMode(c), nil)
		}
	}
}

// Detect a live `;` comment on a rendered block's final line so closing parens break safely.
func xafHasTrailingLineCmt(s any) any {
	if (bytesFindByte(s, 0, 59) < 0) {
		return nil
	} else {
		n := alLen(s)
		ls := xafFindLastNl(s, alWrap((n - 1)))
		st := alWrap((ls + 1))
		m0 := xafScanMode(s, 0, st, nil, nil)
		return xafLineHasCmtLoop(s, st, n, m0, nil)
	}
}

// Scan backward for the final newline byte to isolate a string's last line.
func xafFindLastNl(s any, i any) any {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 10) {
		return i
	} else {
		return xafFindLastNl(s, alWrap((i - 1)))
	}
}

// Construct a CST item pairing a node with its leading trivia and end-of-line comment.
func xafMkItem(triv any, node any, eol any) any {
	return []any{alSym("item"), triv, node, eol}
}

// Access the leading comments and blank-line markers attached to a CST item.
func xafItemTriv(it any) any {
	return alAt(it, 1)
}

// Access the underlying CST node wrapped by an item.
func xafItemNode(it any) any {
	return alAt(it, 2)
}

// Access the trailing same-line comment string attached to a CST item.
func xafItemEol(it any) any {
	return alAt(it, 3)
}

// Read the structural tag ('atom, 'quote, 'list, 'vec, or 'dot) of a CST node.
func xafNodeKind(nd any) any {
	return alAt(nd, 0)
}

// Read a CST node's original source start offset (-1 for rewritten synthetic nodes).
func xafNodeStart(nd any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return alAt(nd, 3)
	} else if alEq(k, alSym("quote")) {
		return alAt(nd, 3)
	} else if alEq(k, alSym("dot")) {
		return alAt(nd, 4)
	} else {
		return alAt(nd, 3)
	}
}

// Read a CST node's original source end offset for verbatim span emission.
func xafNodeEnd(nd any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return alAt(nd, 4)
	} else if alEq(k, alSym("quote")) {
		return alAt(nd, 4)
	} else if alEq(k, alSym("dot")) {
		return alAt(nd, 5)
	} else {
		return alAt(nd, 4)
	}
}

// Read a CST node's original starting column to compute reindentation deltas.
func xafNodeCol(nd any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return alAt(nd, 5)
	} else if alEq(k, alSym("quote")) {
		return alAt(nd, 5)
	} else if alEq(k, alSym("dot")) {
		return alAt(nd, 6)
	} else {
		return alAt(nd, 5)
	}
}

// Distinguish symbol atoms (including |...| escapes) from strings and numeric literals.
func xafIsSymNode(nd any) any {
	return alAnd(alEq(alAt(nd, 0), alSym("atom")), func() any { return alAt(nd, 6) })
}

// Exactly parse-lisp's number grammar (xa-std-is-int-str / xa-std-fl-lit-p): an integer is -?DIGITS; an f64 literal is
// [+-]?DIGITS(.DIGITS)?([eE][+-]?DIGITS)? with a fraction or an exponent and nothing left over. Everything else (`+5`, `1.`,
// `.5`, `1e`, `1abc`, `0x1f`, `-`) is a symbol.
// Scan past a contiguous ASCII digit run for reader-exact number classification.
func xafDigitsEnd(s string, i int64, n int64) int64 {
	if (i >= n) {
		return i
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xafDigitsEnd(s, alWrap((i + 1)), n)
		} else {
			return i
		}
	}
}

// Validate and advance past an optional float exponent (`e`/`E` with sign and digits).
func xafExpEnd(s any, i any, n any) any {
	if ((i < n) && ((alAt(s, i) == 101) || (alAt(s, i) == 69))) {
		j := func() any {
			if ((alWrap((i + 1)) < n) &&
				((alAt(s, alWrap((i + 1))) == 45) || (alAt(s, alWrap((i + 1))) == 43))) {
				return alWrap((i + 2))
			} else {
				return alWrap((i + 1))
			}
		}()
		k := xafDigitsEnd(s, j, n)
		if (k == j) {
			return -1
		} else {
			return k
		}
	} else {
		return i
	}
}

// Classify whether an unquoted atom token parses as an integer or f64 literal in parse-lisp.
func xafAtomIsNumP(raw any) any {
	n := alLen(raw)
	if (n == 0) {
		return nil
	} else {
		c0 := alAt(raw, 0)
		if (!(((c0 >= 48) && (c0 <= 57)) || (c0 == 45) || (c0 == 43))) {
			return nil
		} else {
			i1 := func() any { if ((c0 == 45) || (c0 == 43)) { return 1 }; return 0 }()
			e1 := xafDigitsEnd(raw, i1, n)
			if (e1 == i1) {
				return nil
			} else {
				dot := ((e1 < n) && (alAt(raw, e1) == 46))
				e2 := func() any { if alTruthy(dot) { return xafDigitsEnd(raw, alWrap((e1 + 1)), n) }; return e1 }()
				if (alTruthy(dot) && (e2 == alWrap((e1 + 1)))) {
					return nil
				} else if ((!alTruthy(dot)) && (e1 == n)) {
					return (!(c0 == 43))
				} else {
					e3 := xafExpEnd(raw, e2, n)
					return alAnd((e3 == n), func() any { return alOr(dot, func() any { return (e3 > e2) }) })
				}
			}
		}
	}
}

// Name of a |...| symbol token: the bytes between the bars with `\n` `\t` `\r` unescaped and any other `\x` read as x.
func xafBarNameLoop(raw any, i any, n any, acc any) any {
	if (i >= alWrap((n - 1))) {
		return bytesConcat(reverse(acc))
	} else if (alAt(raw, i) == 92) {
		e := alAt(raw, alWrap((i + 1)))
		return xafBarNameLoop(
			raw,
			alWrap((i + 2)),
			n,
			alCons(func() any {
				if (e == 110) {
					return "\n"
				} else if (e == 116) {
					return "\t"
				} else if (e == 114) {
					return "\r"
				} else {
					return alSub(raw, alWrap((i + 1)), alWrap((i + 2)))
				}
			}(), acc),
		)
	} else {
		return xafBarNameLoop(raw, alWrap((i + 1)), n, alCons(alSub(raw, i, alWrap((i + 1))), acc))
	}
}

// Matching key of a symbol token. A plain atom is its lower-cased text; |name| is the SAME symbol as the plain atom `name`
// (so it keys like it, including |t| / |T| -> "t"), except that names the reader would not read back as a symbol (nil,
// numbers, `.`, `"`-leading names, the empty name) or names already starting with "|" get a "|" prefix so the map is
// bijective and no plain atom, string literal, or distinct bar symbol can ever alias another.
func xafBarLow(raw any) any {
	name := xafBarNameLoop(raw, 1, alLen(raw), nil)
	low := stringDowncase(name)
	if (alEqual(low, "nil") ||
		alEqual(name, ".") ||
		(alLen(name) == 0) ||
		(alAt(low, 0) == 124) ||
		(alAt(low, 0) == 34) ||
		alTruthy(xafAtomIsNumP(name))) {
		return alCat("|", low)
	} else {
		return low
	}
}

// Return the canonical lowercased matching key of a symbol node, or nil for non-symbols.
func xafSymLow(nd any) any {
	if alTruthy(xafIsSymNode(nd)) {
		return alAt(nd, 2)
	} else {
		return nil
	}
}

// Extract the lowercased head symbol name of a non-empty list node for form dispatch.
func xafListHeadLow(nd []any) any {
	if alEq(alAt(nd, 0), alSym("list")) {
		hd := alListHeadOr(alAt(nd, 1), nil)
		if (hd == nil) {
			return nil
		} else {
			return xafSymLow(xafItemNode(hd))
		}
	} else {
		return nil
	}
}

// Scan an escaped string or |symbol| in one pass, carrying the last line start.
func xafSkipLitLoop(src string, i int64, n int64, term int64, ls int64) (any, any, any) {
	if (i >= n) {
		return nil, func() any { if (term == 34) { return "Unterminated string literal" }; return "Unterminated |symbol|" }(), ls
	} else {
		c := alAt(src, i)
		next := alWrap((i + 1))
		if (c == term) {
			return true, next, ls
		} else if (c == 92) {
			if (next >= n) {
				return xafSkipLitLoop(src, n, n, term, ls)
			} else {
				after := alWrap((next + 1))
				return xafSkipLitLoop(
					src,
					after,
					n,
					term,
					func() any { if (alAt(src, next) == 10) { return after }; return ls }(),
				)
			}
		} else {
			return xafSkipLitLoop(src, next, n, term, func() any { if (c == 10) { return next }; return ls }())
		}
	}
}

// Check whether an ASCII string contains any uppercase A..Z byte, avoiding string-downcase allocation when already lowercase.
// local
func xafHasUpperP(s string, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if ((c >= 65) && (c <= 90)) {
			return true
		} else {
			return xafHasUpperP(s, alWrap((i + 1)), n)
		}
	}
}

// Return `s` unchanged when already lowercase, falling back to `string-downcase` only when A..Z is present.
// local
func xafFastDowncase(s string) string {
	if alTruthy(xafHasUpperP(s, 0, alLen(s))) {
		return stringDowncase(s)
	} else {
		return s
	}
}

// Advance past contiguous horizontal ASCII whitespace (` `, `\t`, `\r`) in a tight loop.
// local
func xafSkipHorizWs(src string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else {
		c := alAt(src, i)
		if ((c == 32) || (c == 9) || (c == 13)) {
			return xafSkipHorizWs(src, alWrap((i + 1)), n)
		} else {
			return i
		}
	}
}

// Consume horizontal whitespace and an optional trailing `;` comment on the same line.
func xafScanEolCmt(src string, i int64, n int64) (any, any) {
	p := xafSkipHorizWs(src, i, n)
	if ((p < n) && (alAt(src, p) == 59)) {
		nl := bytesFindByte(src, p, 10)
		end := func() any { if (nl < 0) { return n }; return nl }()
		txt := xafTrimRight(alSub(src, p, end))
		return txt, end
	} else {
		return "", p
	}
}

// Advance past leading trivia, also tracking current line-start offset ls in O(1).
// Collect leading comments and blank-line separators preceding the next token.
func xafScanTriviaLoop(src string, i int64, n int64, nls int64, ls int64, acc any) (any, any, any) {
	if (i >= n) {
		return reverse(acc), i, ls
	} else {
		c := alAt(src, i)
		if ((c == 32) || (c == 9) || (c == 13)) {
			return xafScanTriviaLoop(src, xafSkipHorizWs(src, alWrap((i + 1)), n), n, nls, ls, acc)
		} else if (c == 10) {
			next := bytesSkipWs(src, alWrap((i + 1)))
			last := xafFindLastNl(src, alWrap((next - 1)))
			blank := ((nls > 0) || (last > i))
			n2 := func() any { if alTruthy(blank) { return 2 }; return 1 }()
			return xafScanTriviaLoop(
				src,
				next,
				n,
				n2,
				alWrap((last + 1)),
				func() any { if (alTruthy(blank) && (nls < 2)) { return alCons(alCons(alSym("blank"), 1), acc) }; return acc }(),
			)
		} else if (c == 59) {
			nl := bytesFindByte(src, i, 10)
			end := func() any { if (nl < 0) { return n }; return nl }()
			txt := xafTrimRight(alSub(src, i, end))
			nxt := func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }()
			ls2 := func() any { if (nl < 0) { return ls }; return alWrap((nl + 1)) }()
			return xafScanTriviaLoop(src, nxt, n, 1, ls2, alCons(alCons(alSym("cmt"), txt), acc))
		} else {
			return reverse(acc), i, ls
		}
	}
}

// Wrap pending quote prefixes inside-out, scanning for trailing comments only on the complete item.
// local
func xafAttachNode(src string, node []any, endPos int64, quotes [][]any, triv []AlPair) (any, any) {
	if (quotes == nil) {
		eol, nxt := xafScanEolCmt(src, endPos, alLen(src))
		return nxt, xafMkItem(triv, node, eol)
	} else {
		q := alHead(quotes)
		inner := xafMkItem(triv, node, "")
		wrapped := []any{alSym("quote"), alAt(q, 0), inner, alAt(q, 1), endPos, alAt(q, 2)}
		return xafAttachNode(src, wrapped, endPos, alTail(quotes), alAt(q, 3))
	}
}

// Dotted pairs follow parse-lisp exactly: a bare unquoted `.` token is a normal item until its list closes; it is the
// dotted-pair marker only when it is the PENULTIMATE item and at least one item precedes it (so `(. a)`, `(a . b c)` and
// `#(. 1)` keep `.` as an ordinary symbol, while `(a . b)` is dotted and `#(a . b)` is rejected). A quoted dot (`'.`) or
// the symbol |.| is never a marker (those are quote / bar nodes, not the bare atom ".").
// Recognize a bare unquoted `.` atom that may serve as a dotted-pair separator on list close.
func xafBareDotItemP(it any) any {
	nd := xafItemNode(it)
	return (alEq(alAt(nd, 0), alSym("atom")) && alEqual(alAt(nd, 1), "."))
}

// Check whether a reversed list's penultimate item is a bare `.` with at least one head element.
func xafDotPenultP(ritems any) any {
	return alAnd(
		pairp(ritems),
		func() any {
			return alAnd(
				pairp(alTail(ritems)),
				func() any {
					return alAnd(
						pairp(alTail(alTail(ritems))),
						func() any {
							return xafBareDotItemP(alHead(alTail(ritems)))
						},
					)
				},
			)
		},
	)
}

// Fold any leading/EOL comments on the `.` separator into the dotted tail item so none are lost.
func xafMergeDotTail(dotIt any, tailIt any) any {
	eol := xafItemEol(dotIt)
	extra := func() any { if (alLen(eol) > 0) { return []any{alCons(alSym("cmt"), eol)} }; return nil }()
	return xafMkItem(
		xafAppend(xafItemTriv(dotIt), xafAppend(extra, xafItemTriv(tailIt))),
		xafItemNode(tailIt),
		xafItemEol(tailIt),
	)
}

// Finish one streaming item at top level; otherwise tail-call the specialized reader.
// macro
func xafParseNext(single any, loop any, src any, pos any, n any, ls any, frames any, item any, ritems any) any {
	resume := alQuasiquote(alList(alUnquote(loop), alUnquote(src), alUnquote(pos), alUnquote(n), alUnquote(ls), alUnquote(frames), nil, alList(alSym("cons"), alUnquote(item), alUnquote(ritems))))
	if alTruthy(single) {
		return alQuasiquote(alList(alSym("if"), alList(alSym("null"), alUnquote(frames)), alList(alSym("values"), alList(alSym("quote"), alSym("ok")), alUnquote(item), alUnquote(pos), alUnquote(ls)), alUnquote(resume)))
	} else {
		return resume
	}
}

// Preserve the two reader result protocols without branching on mode at runtime.
// macro
func xafParseError(single any, msg any, pos any, ls any) any {
	if alTruthy(single) {
		return alQuasiquote(alList(alSym("values"), alList(alSym("quote"), alSym("err")), alUnquote(msg), alUnquote(pos), alUnquote(ls)))
	} else {
		return alQuasiquote(alList(alSym("values"), nil, alUnquote(msg), nil))
	}
}

// Generate the shared EOL fast path, with the appropriate top-level continuation.
// macro
func xafDefineParseAdd(single any, name any, loop any) any {
	return alQuasiquote(alList(alSym("def-"), alUnquote(name), alList(alList(alSym("src"), alSym("str")), alList(alSym("end-pos"), alSym("i64")), alList(alSym("n"), alSym("i64")), alList(alSym("ls"), alSym("i64")), alList(alSym("frames"), alList(alSym("list"), alSym("vec"))), alList(alSym("quotes"), alList(alSym("list"), alSym("vec"))), alList(alSym("triv"), alList(alSym("list"), alSym("pair"))), alList(alSym("ritems"), alList(alSym("list"), alSym("vec"))), alList(alSym("node"), alSym("vec"))), alList(alSym("cond"), alList(alList(alSym("not"), alList(alSym("null"), alSym("quotes"))), alList(alSym("bind"), alList(alSym("next"), alSym("item")), alList(alSym("xaf-attach-node"), alSym("src"), alSym("node"), alSym("end-pos"), alSym("quotes"), alSym("triv")), alList(alSym("xaf-parse-next"), alUnquote(single), alUnquote(loop), alSym("src"), alSym("next"), alSym("n"), alSym("ls"), alSym("frames"), alSym("item"), alSym("ritems")))), alList(alList(alSym("fx>="), alSym("end-pos"), alSym("n")), alList(alSym("xaf-parse-next"), alUnquote(single), alUnquote(loop), alSym("src"), alSym("n"), alSym("n"), alSym("ls"), alSym("frames"), alList(alSym("vec"), alList(alSym("quote"), alSym("item")), alSym("triv"), alSym("node"), ""), alSym("ritems"))), alList(true, alList(alSym("let"), alList(alList(alSym("c1"), alList(alSym("byte"), alSym("src"), alSym("end-pos")))), alList(alSym("cond"), alList(alList(alSym("or"), alList(alSym("fx="), alSym("c1"), 41), alList(alSym("fx="), alSym("c1"), 10)), alList(alSym("xaf-parse-next"), alUnquote(single), alUnquote(loop), alSym("src"), alSym("end-pos"), alSym("n"), alSym("ls"), alSym("frames"), alList(alSym("vec"), alList(alSym("quote"), alSym("item")), alSym("triv"), alSym("node"), ""), alSym("ritems"))), alList(alList(alSym("and"), alList(alSym("fx="), alSym("c1"), 32), alList(alSym("fx<"), alList(alSym("fx+"), alSym("end-pos"), 1), alSym("n")), alList(alSym("let"), alList(alList(alSym("c2"), alList(alSym("byte"), alSym("src"), alList(alSym("fx+"), alSym("end-pos"), 1)))), alList(alSym("and"), alList(alSym("fx>"), alSym("c2"), 32), alList(alSym("not"), alList(alSym("fx="), alSym("c2"), 59))))), alList(alSym("xaf-parse-next"), alUnquote(single), alUnquote(loop), alSym("src"), alList(alSym("fx+"), alSym("end-pos"), 1), alSym("n"), alSym("ls"), alSym("frames"), alList(alSym("vec"), alList(alSym("quote"), alSym("item")), alSym("triv"), alSym("node"), ""), alSym("ritems"))), alList(true, alList(alSym("bind"), alList(alSym("eol"), alSym("next")), alList(alSym("xaf-scan-eol-cmt"), alSym("src"), alSym("end-pos"), alSym("n")), alList(alSym("xaf-parse-next"), alUnquote(single), alUnquote(loop), alSym("src"), alSym("next"), alSym("n"), alSym("ls"), alSym("frames"), alList(alSym("vec"), alList(alSym("quote"), alSym("item")), alSym("triv"), alSym("node"), alSym("eol")), alSym("ritems"))))))))))
}

// Generate both readers from one scanner so full and streaming mode recognize identical tokens.
// macro
func xafDefineParseLoop(single any, loop any, attach any) any {
	return alQuasiquote(alList(alSym("def-"), alUnquote(loop), alList(alList(alSym("src"), alSym("str")), alList(alSym("i"), alSym("i64")), alList(alSym("n"), alSym("i64")), alList(alSym("ls"), alSym("i64")), alList(alSym("frames"), alList(alSym("list"), alSym("vec"))), alList(alSym("quotes"), alList(alSym("list"), alSym("vec"))), alList(alSym("ritems"), alList(alSym("list"), alSym("vec")))), alList(alSym("bind"), alList(alSym("triv"), alSym("p"), alSym("ls1")), alList(alSym("if"), alList(alSym("and"), alList(alSym("fx<"), alSym("i"), alSym("n")), alList(alSym("let"), alList(alList(alSym("c0"), alList(alSym("byte"), alSym("src"), alSym("i")))), alList(alSym("and"), alList(alSym("fx>"), alSym("c0"), 32), alList(alSym("not"), alList(alSym("fx="), alSym("c0"), 59))))), alList(alSym("values"), nil, alSym("i"), alSym("ls")), alList(alSym("xaf-scan-trivia-loop"), alSym("src"), alSym("i"), alSym("n"), 0, alSym("ls"), nil)), alList(alSym("if"), alList(alSym("fx>="), alSym("p"), alSym("n")), alList(alSym("if"), alList(alSym("or"), alList(alSym("pairp"), alSym("frames")), alList(alSym("pairp"), alSym("quotes"))), alList(alSym("xaf-parse-error"), alUnquote(single), "Unclosed '(' or '#(' or dangling quote", alSym("n"), alSym("ls1")), alUnquote(func() any { if alTruthy(single) { return []any{alSym("values"), []any{alSym("quote"), alSym("eof")}, nil, alSym("n"), alSym("ls1")} }; return []any{alSym("values"), true, []any{alSym("reverse"), alSym("ritems")}, alSym("triv")} }())), alList(alSym("let"), alList(alList(alSym("c"), alList(alSym("byte"), alSym("src"), alSym("p")))), alList(alSym("cond"), alList(alList(alSym("or"), alList(alSym("fx="), alSym("c"), 39), alList(alSym("fx="), alSym("c"), 96), alList(alSym("fx="), alSym("c"), 44)), alList(alSym("let*"), alList(alList(alSym("splice"), alList(alSym("and"), alList(alSym("fx="), alSym("c"), 44), alList(alSym("fx<"), alList(alSym("fx+"), alSym("p"), 1), alSym("n")), alList(alSym("fx="), alList(alSym("byte"), alSym("src"), alList(alSym("fx+"), alSym("p"), 1)), 64))), alList(alSym("qstr"), alList(alSym("cond"), alList(alList(alSym("fx="), alSym("c"), 39), "'"), alList(alList(alSym("fx="), alSym("c"), 96), "`"), alList(alSym("splice"), ",@"), alList(true, ","))), alList(alSym("next"), alList(alSym("fx+"), alSym("p"), alList(alSym("if"), alSym("splice"), 2, 1)))), alList(alUnquote(loop), alSym("src"), alSym("next"), alSym("n"), alSym("ls1"), alSym("frames"), alList(alSym("cons"), alList(alSym("vec"), alSym("qstr"), alSym("p"), alList(alSym("fx-"), alSym("p"), alSym("ls1")), alSym("triv")), alSym("quotes")), alSym("ritems")))), alList(alList(alSym("or"), alList(alSym("fx="), alSym("c"), 40), alList(alSym("and"), alList(alSym("fx="), alSym("c"), 35), alList(alSym("fx<"), alList(alSym("fx+"), alSym("p"), 1), alSym("n")), alList(alSym("fx="), alList(alSym("byte"), alSym("src"), alList(alSym("fx+"), alSym("p"), 1)), 40))), alList(alSym("let"), alList(alList(alSym("fr"), alList(alSym("vec"), alList(alSym("if"), alList(alSym("fx="), alSym("c"), 40), alList(alSym("quote"), alSym("list")), alList(alSym("quote"), alSym("vec"))), alSym("p"), alList(alSym("fx-"), alSym("p"), alSym("ls1")), alSym("ritems"), alSym("quotes"), alSym("triv")))), alList(alUnquote(loop), alSym("src"), alList(alSym("fx+"), alSym("p"), alList(alSym("if"), alList(alSym("fx="), alSym("c"), 40), 1, 2)), alSym("n"), alSym("ls1"), alList(alSym("cons"), alSym("fr"), alSym("frames")), nil, nil))), alList(alList(alSym("fx="), alSym("c"), 41), alList(alSym("if"), alList(alSym("or"), alList(alSym("null"), alSym("frames")), alList(alSym("pairp"), alSym("quotes"))), alList(alSym("xaf-parse-error"), alUnquote(single), "Unexpected ')'", alSym("p"), alSym("ls1")), alList(alSym("let*"), alList(alList(alSym("fr"), alList(alSym("car"), alSym("frames"))), alList(alSym("kind"), alList(alSym("at"), alSym("fr"), 0)), alList(alSym("start"), alList(alSym("at"), alSym("fr"), 1)), alList(alSym("col"), alList(alSym("at"), alSym("fr"), 2)), alList(alSym("end-pos"), alList(alSym("fx+"), alSym("p"), 1)), alList(alSym("dotted"), alList(alSym("xaf-dot-penult-p"), alSym("ritems")))), alList(alSym("if"), alList(alSym("and"), alSym("dotted"), alList(alSym("eq"), alSym("kind"), alList(alSym("quote"), alSym("vec")))), alList(alSym("xaf-parse-error"), alUnquote(single), "Dotted pair syntax not allowed inside vector literal", alSym("p"), alSym("ls1")), alList(alSym("let"), alList(alList(alSym("node"), alList(alSym("if"), alSym("dotted"), alList(alSym("vec"), alList(alSym("quote"), alSym("dot")), alList(alSym("reverse"), alList(alSym("cddr"), alSym("ritems"))), alList(alSym("xaf-merge-dot-tail"), alList(alSym("cadr"), alSym("ritems")), alList(alSym("car"), alSym("ritems"))), alSym("triv"), alSym("start"), alSym("end-pos"), alSym("col")), alList(alSym("vec"), alSym("kind"), alList(alSym("reverse"), alSym("ritems")), alSym("triv"), alSym("start"), alSym("end-pos"), alSym("col"))))), alList(alUnquote(attach), alSym("src"), alSym("end-pos"), alSym("n"), alSym("ls1"), alList(alSym("cdr"), alSym("frames")), alList(alSym("at"), alSym("fr"), 4), alList(alSym("at"), alSym("fr"), 5), alList(alSym("at"), alSym("fr"), 3), alSym("node"))))))), alList(alList(alSym("or"), alList(alSym("fx="), alSym("c"), 34), alList(alSym("fx="), alSym("c"), 124)), alList(alSym("bind"), alList(alSym("ok"), alSym("end-pos"), alSym("ls2")), alList(alSym("xaf-skip-lit-loop"), alSym("src"), alList(alSym("fx+"), alSym("p"), 1), alSym("n"), alSym("c"), alSym("ls1")), alList(alSym("if"), alList(alSym("null"), alSym("ok")), alList(alSym("xaf-parse-error"), alUnquote(single), alSym("end-pos"), alSym("p"), alSym("ls1")), alList(alSym("let*"), alList(alList(alSym("raw"), alList(alSym("sub"), alSym("src"), alSym("p"), alSym("end-pos"))), alList(alSym("node"), alList(alSym("vec"), alList(alSym("quote"), alSym("atom")), alSym("raw"), alList(alSym("if"), alList(alSym("fx="), alSym("c"), 34), alSym("raw"), alList(alSym("xaf-bar-low"), alSym("raw"))), alSym("p"), alSym("end-pos"), alList(alSym("fx-"), alSym("p"), alSym("ls1")), alList(alSym("not"), alList(alSym("fx="), alSym("c"), 34))))), alList(alUnquote(attach), alSym("src"), alSym("end-pos"), alSym("n"), alSym("ls2"), alSym("frames"), alSym("quotes"), alSym("triv"), alSym("ritems"), alSym("node")))))), alList(true, alList(alSym("let*"), alList(alList(alSym("end-pos"), alList(alSym("bytes-scan-atom"), alSym("src"), alSym("p"))), alList(alSym("raw"), alList(alSym("sub"), alSym("src"), alSym("p"), alSym("end-pos"))), alList(alSym("numeric"), alList(alSym("and"), alList(alSym("or"), alList(alSym("fx="), alSym("c"), 45), alList(alSym("fx="), alSym("c"), 43), alList(alSym("and"), alList(alSym("fx>="), alSym("c"), 48), alList(alSym("fx<="), alSym("c"), 57))), alList(alSym("xaf-atom-is-num-p"), alSym("raw")))), alList(alSym("node"), alList(alSym("vec"), alList(alSym("quote"), alSym("atom")), alSym("raw"), alList(alSym("xaf-fast-downcase"), alSym("raw")), alSym("p"), alSym("end-pos"), alList(alSym("fx-"), alSym("p"), alSym("ls1")), alList(alSym("not"), alSym("numeric"))))), alList(alUnquote(attach), alSym("src"), alSym("end-pos"), alSym("n"), alSym("ls1"), alSym("frames"), alSym("quotes"), alSym("triv"), alSym("ritems"), alSym("node"))))))))))
}

func init() {
	xafDefineParseAdd(nil, xafParseAddFast, xafParseLoop)
}

func init() {
	xafDefineParseLoop(nil, xafParseLoop, xafParseAddFast)
}

func init() {
	xafDefineParseAdd(true, xafParseOneAdd, xafParseOneLoop)
}

func init() {
	xafDefineParseLoop(true, xafParseOneLoop, xafParseOneAdd)
}

// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
func xafShebangEnd(src string) int64 {
	n := alLen(src)
	if ((n >= 2) && (alAt(src, 0) == 35) && (alAt(src, 1) == 33)) {
		nl := bytesFindByte(src, 2, 10)
		if (nl < 0) {
			return n
		} else {
			return alWrap((nl + 1))
		}
	} else {
		return 0
	}
}

// Parse Alien source text into top-level CST items plus trailing end-of-file trivia.
func xafParseCst(src any) any {
	n := alLen(src)
	sbEnd := xafShebangEnd(src)
	start := func() any { if ((sbEnd > 0) && (alAt(src, alWrap((sbEnd - 1))) == 10)) { return alWrap((sbEnd - 1)) }; return sbEnd }()
	return xafParseLoop(src, start, n, sbEnd, nil, nil, nil)
}

// Reject special forms and control constructs that cannot be safely rewritten into `->>` steps.
func xafThreadBadHeadP(hn any) any {
	return (alEqual(hn, "quote") ||
		alEqual(hn, "quasiquote") ||
		alEqual(hn, "unquote") ||
		alEqual(hn, "unquote-splicing") ||
		alEqual(hn, "defmacro") ||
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
		alEqual(hn, "trait") ||
		alEqual(hn, "impl") ||
		alEqual(hn, "import") ||
		alEqual(hn, "export") ||
		alEqual(hn, "extern-c") ||
		alEqual(hn, "export-c") ||
		alEqual(hn, "ffi-callback") ||
		alEqual(hn, "c-fn") ||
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

// Check whether a node is a colon-prefixed keyword symbol (e.g., `:field`).
func xafIsKwSymP(nd any) any {
	return alAnd(
		xafIsSymNode(nd),
		func() any {
			return func() any {
				s := alAt(nd, 2)
				return ((alLen(s) > 1) && (alAt(s, 0) == 58))
			}()
		},
	)
}

// Detect keyword arguments in a call so keyword-macro invocations are never threaded.
func xafHasKwArgP(items [][]any) bool {
	return xafAnyP(
		items,
		func(it any) any {
			return xafIsKwSymP(xafItemNode(it))
		},
	)
}

// Test whether `name` is registered in `bound`'s macro set without allocating a prefixed lookup key.
// local
func xafHasMacP(name string, bound map[any]any) bool {
	ms := alGet(bound, "__xaf_mac_set__")
	return ((!(ms == nil)) && alHas(ms, name))
}

// Record one macro name into `bound`'s `"__xaf_mac_set__"` sub-map.
// local
func xafPutMac(bmap map[any]any, name string) map[any]any {
	ms := alGet(bmap, "__xaf_mac_set__")
	return alPut(bmap, "__xaf_mac_set__", alPut(func() any { if (ms == nil) { return map[any]any{} }; return ms }(), name, true))
}

// Record one local top-level def name into `bound`'s `"__xaf_ldef_set__"` sub-map.
// local
func xafPutLdef(bmap map[any]any, name string) map[any]any {
	ls := alGet(bmap, "__xaf_ldef_set__")
	return alPut(bmap, "__xaf_ldef_set__", alPut(func() any { if (ls == nil) { return map[any]any{} }; return ls }(), name, true))
}

// Identify calls to user-defined, compiler-internal, or opaque imported macros to block unsafe rewrites.
func xafIsUserMacP(hn any, bound any) any {
	return alAnd(
		(!(hn == nil)),
		func() any {
			return alOr(
				((alLen(hn) > 2) &&
					(alAt(hn, 0) == 120) &&
					(alEqual(hn, "xa-asm") ||
						alEqual(hn, "xa-emit") ||
						alEqual(hn, "xa-cmod-upd") ||
						alEqual(hn, "xa-fnctx-upd"))),
				func() any {
					return alOr(
						xafHasMacP(hn, bound),
						func() any {
							return alAnd(
								alHas(bound, "__xaf_ext_imp__"),
								func() any {
									return alAnd(
										func() any {
											ls := alGet(bound, "__xaf_ldef_set__")
											return ((ls == nil) || (!(alHas(ls, hn))))
										}(),
										func() any {
											return ((!alTruthy(xafThreadBadHeadP(hn))) && (!alTruthy(xafIsCoreFnP(hn))))
										},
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

// Whitelist built-in core functions known not to be macros even when opaque imports are present.
func xafIsCoreFnP(hn any) any {
	return (alEqual(hn, "+") ||
		alEqual(hn, "-") ||
		alEqual(hn, "*") ||
		alEqual(hn, "/") ||
		alEqual(hn, "mod") ||
		alEqual(hn, "=") ||
		alEqual(hn, "<") ||
		alEqual(hn, ">") ||
		alEqual(hn, "<=") ||
		alEqual(hn, ">=") ||
		alEqual(hn, "fx+") ||
		alEqual(hn, "fx-") ||
		alEqual(hn, "fx*") ||
		alEqual(hn, "fx/") ||
		alEqual(hn, "fxmod") ||
		alEqual(hn, "fx=") ||
		alEqual(hn, "fx<") ||
		alEqual(hn, "fx>") ||
		alEqual(hn, "fx<=") ||
		alEqual(hn, "fx>=") ||
		alEqual(hn, "cons") ||
		alEqual(hn, "car") ||
		alEqual(hn, "cdr") ||
		alEqual(hn, "cadr") ||
		alEqual(hn, "cddr") ||
		alEqual(hn, "list") ||
		alEqual(hn, "null") ||
		alEqual(hn, "not") ||
		alEqual(hn, "eq") ||
		alEqual(hn, "equal") ||
		alEqual(hn, "pairp") ||
		alEqual(hn, "symbolp") ||
		alEqual(hn, "stringp") ||
		alEqual(hn, "numberp") ||
		alEqual(hn, "append") ||
		alEqual(hn, "reverse") ||
		alEqual(hn, "nth") ||
		alEqual(hn, "len") ||
		alEqual(hn, "at") ||
		alEqual(hn, "put") ||
		alEqual(hn, "get") ||
		alEqual(hn, "has") ||
		alEqual(hn, "del") ||
		alEqual(hn, "cat") ||
		alEqual(hn, "sub") ||
		alEqual(hn, "str") ||
		alEqual(hn, "sym") ||
		alEqual(hn, "int") ||
		alEqual(hn, "vec") ||
		alEqual(hn, "map-get-or") ||
		alEqual(hn, "get-or") ||
		alEqual(hn, "vec-get-or") ||
		alEqual(hn, "pvec-get-or") ||
		alEqual(hn, "list-head-or") ||
		alEqual(hn, "try-parse-lisp") ||
		alEqual(hn, "print") ||
		alEqual(hn, "error"))
}

// Register macro names (bare or module-prefixed) into the lexical bound/macro tracking map.
func xafAddMacNames(pfx any, mns any, acc any) any {
	if (mns == nil) {
		return acc
	} else {
		return xafAddMacNames(
			pfx,
			alTail(mns),
			xafPutMac(
				acc,
				func() any { if (pfx == nil) { return alHead(mns) }; return alCat(pfx, "/", alHead(mns)) }(),
			),
		)
	}
}

// Gather `defmacro` names declared directly inside a `(module ...)` body.
func xafCollectModMacs(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "defmacro") && pairp(alTail(xs))) {
				mn := xafSymLow(xafItemNode(alHead(alTail(xs))))
				return xafCollectModMacs(
					alTail(items),
					func() any { if (mn == nil) { return acc }; return alCons(mn, acc) }(),
				)
			} else {
				return xafCollectModMacs(alTail(items), acc)
			}
		} else {
			return xafCollectModMacs(alTail(items), acc)
		}
	}
}

// Collect exported symbol names listed inside an `(export ...)` clause.
func xafCollectExportSyms(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		s := xafSymLow(xafItemNode(alHead(items)))
		return xafCollectExportSyms(
			alTail(items),
			func() any { if (s == nil) { return acc }; return alCons(s, acc) }(),
		)
	}
}

// Aggregate all symbols exported by a `(module ...)` body for import resolution.
func xafCollectModExports(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if alEqual(hn, "export") {
				return xafCollectModExports(alTail(items), xafCollectExportSyms(alTail(xs), acc))
			} else {
				return xafCollectModExports(alTail(items), acc)
			}
		} else {
			return xafCollectModExports(alTail(items), acc)
		}
	}
}

// First-pass scope scan indexing top-level macros, local defs, and in-file module definitions.
func xafCollectTopPass1(items any, bmap any, mmods any, mexports any) (any, any, any) {
	if (items == nil) {
		return bmap, mmods, mexports
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "defmacro") && pairp(alTail(xs))) {
				mn := xafSymLow(xafItemNode(alHead(alTail(xs))))
				return xafCollectTopPass1(
					alTail(items),
					func() any { if (mn == nil) { return bmap }; return xafPutMac(bmap, mn) }(),
					mmods,
					mexports,
				)
			} else if (alTruthy(xafDefunHeadP(hn)) && pairp(alTail(xs))) {
				fn := xafTypeHdrName(xafItemNode(alHead(alTail(xs))))
				return xafCollectTopPass1(
					alTail(items),
					func() any { if (fn == nil) { return bmap }; return xafPutLdef(bmap, fn) }(),
					mmods,
					mexports,
				)
			} else if (alEqual(hn, "module") && pairp(alTail(xs))) {
				modn := xafSymLow(xafItemNode(alHead(alTail(xs))))
				if (modn == nil) {
					return xafCollectTopPass1(alTail(items), bmap, mmods, mexports)
				} else {
					mmacs := xafCollectModMacs(alTail(alTail(xs)), nil)
					mexps := xafCollectModExports(alTail(alTail(xs)), nil)
					b2 := xafAddMacNames(modn, mmacs, bmap)
					return xafCollectTopPass1(alTail(items), b2, alPut(mmods, modn, mmacs), alPut(mexports, modn, mexps))
				}
			} else {
				return xafCollectTopPass1(alTail(items), bmap, mmods, mexports)
			}
		} else {
			return xafCollectTopPass1(alTail(items), bmap, mmods, mexports)
		}
	}
}

// Second-pass scan resolving `(import ...)` forms to propagate module macro visibility and external-import flags.
func xafCollectImportsPass2(items any, mmods any, bmap any) any {
	if (items == nil) {
		return bmap
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "import") && pairp(alTail(xs))) {
				modn := xafSymLow(xafItemNode(alHead(alTail(xs))))
				if (modn == nil) {
					return xafCollectImportsPass2(alTail(items), mmods, bmap)
				} else if (!(alHas(mmods, modn))) {
					return xafCollectImportsPass2(alTail(items), mmods, alPut(bmap, "__xaf_ext_imp__", true))
				} else {
					mmacs := alMapGetOr(mmods, modn, nil)
					rest := alTail(alTail(xs))
					r0 := alListHeadOr(rest, nil)
					kw := func() any { if (r0 == nil) { return nil }; return xafSymLow(xafItemNode(r0)) }()
					b2 := func() any {
						if (alEqual(kw, ":as") && pairp(alTail(rest))) {
							al := xafSymLow(xafItemNode(alHead(alTail(rest))))
							if (al == nil) {
								return bmap
							} else {
								return xafAddMacNames(al, mmacs, bmap)
							}
						} else {
							return xafAddMacNames(nil, mmacs, bmap)
						}
					}()
					return xafCollectImportsPass2(alTail(items), mmods, b2)
				}
			} else if (alEqual(hn, "module") && pairp(alTail(xs)) && pairp(alTail(alTail(xs)))) {
				return xafCollectImportsPass2(
					alTail(items),
					mmods,
					xafCollectImportsPass2(alTail(alTail(xs)), mmods, bmap),
				)
			} else {
				return xafCollectImportsPass2(alTail(items), mmods, bmap)
			}
		} else {
			return xafCollectImportsPass2(alTail(items), mmods, bmap)
		}
	}
}

// Collect direct `(type ...)` alias definitions and nominal `struct`/`data` declarations in one scope.
func xafCollectScopeTypes(items any, owner any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "type") && (xafListLen(xs) == 3)) {
				hdrNd := xafItemNode(alHead(alTail(xs)))
				tname := xafTypeHdrName(hdrNd)
				return xafCollectScopeTypes(
					alTail(items),
					owner,
					func() any { if (tname == nil) { return acc }; return alPut(acc, tname, []any{xafTypeHdrTparams(hdrNd), xafItemNode(nth(2, xs)), owner, tname}) }(),
				)
			} else if ((alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")) &&
				pairp(alTail(xs))) {
				sname := xafTypeHdrName(xafItemNode(alHead(alTail(xs))))
				return xafCollectScopeTypes(
					alTail(items),
					owner,
					func() any { if ((sname == nil) || alHas(acc, sname)) { return acc }; return alPut(acc, sname, alSym("nominal")) }(),
				)
			} else {
				return xafCollectScopeTypes(alTail(items), owner, acc)
			}
		} else {
			return xafCollectScopeTypes(alTail(items), owner, acc)
		}
	}
}

// Collect raw local type and struct/data tables for every top-level `(module ...)` body in the file.
func xafCollectModRawTypes(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "module") && pairp(alTail(xs))) {
				modn := xafSymLow(xafItemNode(alHead(alTail(xs))))
				if (modn == nil) {
					return xafCollectModRawTypes(alTail(items), acc)
				} else {
					mt := xafCollectScopeTypes(alTail(alTail(xs)), modn, map[any]any{})
					return xafCollectModRawTypes(
						alTail(items),
						func() any { if (alLen(mt) > 0) { return alPut(acc, modn, mt) }; return acc }(),
					)
				}
			} else {
				return xafCollectModRawTypes(alTail(items), acc)
			}
		} else {
			return xafCollectModRawTypes(alTail(items), acc)
		}
	}
}

// Overlay all key-value entries from one scope map onto another.
func xafMergeMapKeys(ks any, src any, dst any) any {
	if (ks == nil) {
		return dst
	} else {
		k := alHead(ks)
		return xafMergeMapKeys(alTail(ks), src, alPut(dst, k, alGet(src, k)))
	}
}

// Bind exported module type aliases and nominal types into an importing scope map respecting `:as` and `:only`.
func xafBindImpTypesLoop(exps any, mt any, pfx any, alias any, onlymap any, hasOnly any, tmap any) any {
	if (exps == nil) {
		return tmap
	} else {
		tn := alHead(exps)
		if (!(alHas(mt, tn))) {
			return xafBindImpTypesLoop(alTail(exps), mt, pfx, alias, onlymap, hasOnly, tmap)
		} else {
			ent := alGet(mt, tn)
			inOnly := ((!alTruthy(hasOnly)) || alHas(onlymap, tn))
			t1 := func() any { if ((alias == nil) || alTruthy(inOnly)) { return alPut(tmap, alCat(pfx, "/", tn), ent) }; return tmap }()
			t2 := func() any { if ((alias == nil) && alTruthy(inOnly)) { return alPut(t1, tn, ent) }; return t1 }()
			return xafBindImpTypesLoop(alTail(exps), mt, pfx, alias, onlymap, hasOnly, t2)
		}
	}
}

// Apply in-file `(import ...)` clauses in one scope to bring exported module type aliases into view.
func xafApplyTypeImports(items any, rawMtypes any, mexports any, tmap any) any {
	if (items == nil) {
		return tmap
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "import") && pairp(alTail(xs))) {
				modn := xafSymLow(xafItemNode(alHead(alTail(xs))))
				if ((modn == nil) || (!(alHas(rawMtypes, modn)))) {
					return xafApplyTypeImports(alTail(items), rawMtypes, mexports, tmap)
				} else {
					ok, alias, onlymap, onlykeys, hasOnly := xafParseMacrosImpOpts(alTail(alTail(xs)), nil, map[any]any{}, nil, nil)
					if (ok == nil) {
						return xafApplyTypeImports(alTail(items), rawMtypes, mexports, tmap)
					} else {
						pfx := func() any { if (alias == nil) { return modn }; return alias }()
						exps := alMapGetOr(mexports, modn, nil)
						mt := alGet(rawMtypes, modn)
						return xafApplyTypeImports(
							alTail(items),
							rawMtypes,
							mexports,
							xafBindImpTypesLoop(exps, mt, pfx, alias, onlymap, hasOnly, tmap),
						)
					}
				}
			} else {
				return xafApplyTypeImports(alTail(items), rawMtypes, mexports, tmap)
			}
		} else {
			return xafApplyTypeImports(alTail(items), rawMtypes, mexports, tmap)
		}
	}
}

// Build per-module effective type maps combining top-level types, module imports, and local overrides.
func xafBuildModTypeMaps(items any, topRaw any, rawMtypes any, mexports any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "module") && pairp(alTail(xs))) {
				modn := xafSymLow(xafItemNode(alHead(alTail(xs))))
				if (modn == nil) {
					return xafBuildModTypeMaps(alTail(items), topRaw, rawMtypes, mexports, acc)
				} else {
					mRaw := alMapGetOr(rawMtypes, modn, map[any]any{})
					mImp := xafApplyTypeImports(alTail(alTail(xs)), rawMtypes, mexports, topRaw)
					mTmap := xafMergeMapKeys(mapKeys(mRaw), mRaw, mImp)
					return xafBuildModTypeMaps(alTail(items), topRaw, rawMtypes, mexports, alPut(acc, modn, mTmap))
				}
			} else {
				return xafBuildModTypeMaps(alTail(items), topRaw, rawMtypes, mexports, acc)
			}
		} else {
			return xafBuildModTypeMaps(alTail(items), topRaw, rawMtypes, mexports, acc)
		}
	}
}

// Collect the `!`-prefixed effect-variable names of one parameterized header `(Name !e ...)`.
func xafCollectHdrEvars(pitems any, acc any) any {
	if (pitems == nil) {
		return acc
	} else {
		pn := xafItemNode(alHead(pitems))
		if (alTruthy(xafIsSymNode(pn)) &&
			alTruthy(func() any {
				s := alAt(pn, 2)
				return ((alLen(s) > 1) && (alAt(s, 0) == 33))
			}())) {
			return xafCollectHdrEvars(alTail(pitems), alPut(acc, alAt(pn, 2), true))
		} else {
			return xafCollectHdrEvars(alTail(pitems), acc)
		}
	}
}

// Scan a scope's `type`/`struct`/`data`/`def` headers (descending into inline modules) for declared
// effect variables, so `!e` in a type argument is never mistaken for a unique `!Type` marker.
func xafCollectEvarsItems(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		nd := xafItemNode(alHead(items))
		if (!(alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1)))) {
			return xafCollectEvarsItems(alTail(items), acc)
		} else {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "module") && pairp(alTail(xs))) {
				return xafCollectEvarsItems(alTail(items), xafCollectEvarsItems(alTail(alTail(xs)), acc))
			} else if (alTruthy(xafTraitImplHeadP(hn)) && pairp(alTail(xs))) {
				hdr, members := xafSplitTraitImplHdr(hn, alTail(xs))
				h0 := xafItemNode(alHead(hdr))
				acc1 := func() any {
					if (alEqual(hn, "trait") && alEq(alAt(h0, 0), alSym("list")) && pairp(alAt(h0, 1))) {
						return xafCollectHdrEvars(alTail(alAt(h0, 1)), acc)
					} else if (alEqual(hn, "impl") &&
						pairp(alTail(hdr)) &&
						alEq(alAt(h0, 0), alSym("list")) &&
						pairp(alAt(h0, 1))) {
						return xafCollectHdrEvars(alAt(h0, 1), acc)
					} else {
						return acc
					}
				}()
				return xafCollectEvarsItems(alTail(items), xafCollectEvarsItems(members, acc1))
			} else if ((alEqual(hn, "type") ||
					alEqual(hn, "struct") ||
					alEqual(hn, "defstruct") ||
					alEqual(hn, "data") ||
					alEqual(hn, "def") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "defun-local")) &&
				pairp(alTail(xs))) {
				hdr := xafItemNode(alHead(alTail(xs)))
				return xafCollectEvarsItems(
					alTail(items),
					func() any { if (alEq(alAt(hdr, 0), alSym("list")) && pairp(alAt(hdr, 1))) { return xafCollectHdrEvars(alTail(alAt(hdr, 1)), acc) }; return acc }(),
				)
			} else {
				return xafCollectEvarsItems(alTail(items), acc)
			}
		}
	}
}

// Attach top-level and per-module type-alias maps onto the scope map when any type declarations exist.
func xafAttachTypeMaps(items any, mexports any, bmap any) any {
	topRaw := xafCollectScopeTypes(items, "", map[any]any{})
	rawMtypes := xafCollectModRawTypes(items, map[any]any{})
	if ((alLen(topRaw) == 0) && (alLen(rawMtypes) == 0)) {
		return bmap
	} else {
		topTmap := xafApplyTypeImports(items, rawMtypes, mexports, topRaw)
		allTmaps := xafBuildModTypeMaps(items, topRaw, rawMtypes, mexports, alPut(map[any]any{}, "", topTmap))
		return alPut(alPut(bmap, "__xaf_types__", topTmap), "__xaf_mtypes__", allTmaps)
	}
}

// Run both collection passes to build the macro/def/type-alias map alongside per-module macro and export tables.
func xafCollectMacrosWithMods(items any, acc any) (any, any, any) {
	b1, mmods, mexports := xafCollectTopPass1(items, acc, map[any]any{}, map[any]any{})
	b2 := xafCollectImportsPass2(items, mmods, b1)
	evars := xafCollectEvarsItems(items, map[any]any{})
	b2e := func() any { if (alLen(evars) == 0) { return b2 }; return alPut(b2, "__xaf_evars__", evars) }()
	b3 := xafAttachTypeMaps(items, mexports, b2e)
	return b3, mmods, mexports
}

// Convenience wrapper returning the collected macro map and per-module macro table.
func xafCollectMacrosWithMmods(items any, acc any) (any, any) {
	b2, mmods, mexports := xafCollectMacrosWithMods(items, acc)
	return b2, mmods
}

// Convenience wrapper returning only the collected macro/def visibility map.
func xafCollectMacrosLoop(items any, acc any) any {
	b2, mmods, mexports := xafCollectMacrosWithMods(items, acc)
	return b2
}

// Push the CST nodes of an item list onto an explicit traversal stack.
func xafPushItemNodes(items any, stk any) any {
	if (items == nil) {
		return stk
	} else {
		return xafPushItemNodes(alTail(items), alCons(xafItemNode(alHead(items)), stk))
	}
}

// Push CST nodes paired with their current quasiquote nesting depth onto a traversal stack.
func xafPushItemNodesQq(items any, qq any, stk any) any {
	if (items == nil) {
		return stk
	} else {
		return xafPushItemNodesQq(alTail(items), qq, alCons(alCons(xafItemNode(alHead(items)), qq), stk))
	}
}

// Expand a compound CST node onto the mention-search stack while updating quasiquote depth accurately.
func xafMentionsPushChildren(nd any, qq any, rem any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("quote")) {
		qstr := alAt(nd, 1)
		inner := xafItemNode(alAt(nd, 2))
		if alEqual(qstr, "'") {
			if (qq == 0) {
				return rem
			} else {
				return alCons(alCons(inner, qq), rem)
			}
		} else if alEqual(qstr, "`") {
			return alCons(alCons(inner, alWrap((qq + 1))), rem)
		} else if (alEqual(qstr, ",") || alEqual(qstr, ",@")) {
			return alCons(alCons(inner, func() any { if (qq > 0) { return alWrap((qq - 1)) }; return 0 }()), rem)
		} else {
			return alCons(alCons(inner, qq), rem)
		}
	} else if alEq(k, alSym("vec")) {
		return xafPushItemNodesQq(alAt(nd, 1), qq, rem)
	} else if alEq(k, alSym("dot")) {
		return alCons(alCons(xafItemNode(alAt(nd, 2)), qq), xafPushItemNodesQq(alAt(nd, 1), qq, rem))
	} else if alEq(k, alSym("list")) {
		items := alAt(nd, 1)
		if (items == nil) {
			return rem
		} else {
			hn := xafSymLow(xafItemNode(alHead(items)))
			if alEqual(hn, "quote") {
				if (qq == 0) {
					return rem
				} else {
					return xafPushItemNodesQq(alTail(items), qq, rem)
				}
			} else if alEqual(hn, "quasiquote") {
				return xafPushItemNodesQq(alTail(items), alWrap((qq + 1)), rem)
			} else if (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing")) {
				return xafPushItemNodesQq(
					alTail(items),
					func() any { if (qq > 0) { return alWrap((qq - 1)) }; return 0 }(),
					rem,
				)
			} else {
				return xafPushItemNodesQq(items, qq, rem)
			}
		}
	} else {
		return rem
	}
}

// Explicit-stack search checking whether a target symbol appears evaluated (qq=0) in a subtree.
func xafMentionsSymLoop(stk any, target any) any {
	if (stk == nil) {
		return nil
	} else {
		ent := alHead(stk)
		nd := alHead(ent)
		qq := alTail(ent)
		rem := alTail(stk)
		if alEq(alAt(nd, 0), alSym("atom")) {
			if ((qq == 0) && alTruthy(xafIsSymNode(nd)) && alEqual(alAt(nd, 2), target)) {
				return true
			} else {
				return xafMentionsSymLoop(rem, target)
			}
		} else {
			return xafMentionsSymLoop(xafMentionsPushChildren(nd, qq, rem), target)
		}
	}
}

// Determine if a CST subtree references a symbol in evaluated position (guarding against capture).
func xafMentionsSym(nd any, target any) any {
	return xafMentionsSymLoop([]any{alCons(nd, 0)}, target)
}

// Explicit-stack search checking if any symbol from a map appears evaluated in a subtree.
func xafMentionsAnyLoop(stk any, tmap any) any {
	if (stk == nil) {
		return nil
	} else {
		ent := alHead(stk)
		nd := alHead(ent)
		qq := alTail(ent)
		rem := alTail(stk)
		if alEq(alAt(nd, 0), alSym("atom")) {
			if ((qq == 0) && alTruthy(xafIsSymNode(nd)) && alHas(tmap, alAt(nd, 2))) {
				return true
			} else {
				return xafMentionsAnyLoop(rem, tmap)
			}
		} else {
			return xafMentionsAnyLoop(xafMentionsPushChildren(nd, qq, rem), tmap)
		}
	}
}

// Determine if a CST subtree references any symbol in a set (used for parallel-let safety).
func xafMentionsAny(nd any, tmap any) any {
	if (alLen(tmap) == 0) {
		return nil
	} else {
		return xafMentionsAnyLoop([]any{alCons(nd, 0)}, tmap)
	}
}

// t if nd contains (at quasiquote depth 0, outside quotes) a call whose head is a user/opaque macro.
// Such calls may expand to arbitrary symbols, so textual capture checks are unsound.
func xafHasUserMacCallLoop(stk any, bound any) any {
	if (stk == nil) {
		return nil
	} else {
		ent := alHead(stk)
		nd := alHead(ent)
		qq := alTail(ent)
		rem := alTail(stk)
		k := alAt(nd, 0)
		if (alEq(k, alSym("list")) && (qq == 0)) {
			items := alAt(nd, 1)
			hn := func() any { if pairp(items) { return xafSymLow(xafItemNode(alHead(items))) }; return nil }()
			if alEqual(hn, "quote") {
				return xafHasUserMacCallLoop(rem, bound)
			} else if alTruthy(xafIsUserMacP(hn, bound)) {
				return true
			} else {
				return xafHasUserMacCallLoop(xafMentionsPushChildren(nd, qq, rem), bound)
			}
		} else if (alEq(k, alSym("quote")) ||
			alEq(k, alSym("vec")) ||
			alEq(k, alSym("dot")) ||
			alEq(k, alSym("list"))) {
			return xafHasUserMacCallLoop(xafMentionsPushChildren(nd, qq, rem), bound)
		} else {
			return xafHasUserMacCallLoop(rem, bound)
		}
	}
}

// Check whether an expression contains an unquoted user/opaque macro call whose expansion could capture variables.
func xafHasUserMacCallP(nd any, bound any) any {
	return xafHasUserMacCallLoop([]any{alCons(nd, 0)}, bound)
}

// Check whether any item in a list contains an unquoted user or opaque macro call.
func xafItemsHaveUserMacCallP(items any, bound any) any {
	if (items == nil) {
		return nil
	} else if alTruthy(xafHasUserMacCallP(xafItemNode(alHead(items)), bound)) {
		return true
	} else {
		return xafItemsHaveUserMacCallP(alTail(items), bound)
	}
}

// t if nd contains (anywhere, including inside quotes) a compiler-internal __xa*/__xam* symbol.
func xafHasInternalSymLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		nd := alHead(stk)
		rem := alTail(stk)
		k := alAt(nd, 0)
		if alEq(k, alSym("atom")) {
			low := alAt(nd, 2)
			if (alTruthy(xafIsSymNode(nd)) && (alLen(low) >= 4) && alTruthy(stringEqAt(low, 0, "__xa"))) {
				return true
			} else {
				return xafHasInternalSymLoop(rem)
			}
		} else if alEq(k, alSym("quote")) {
			return xafHasInternalSymLoop(alCons(xafItemNode(alAt(nd, 2)), rem))
		} else if (alEq(k, alSym("list")) || alEq(k, alSym("vec"))) {
			return xafHasInternalSymLoop(xafPushItemNodes(alAt(nd, 1), rem))
		} else if alEq(k, alSym("dot")) {
			return xafHasInternalSymLoop(alCons(xafItemNode(alAt(nd, 2)), xafPushItemNodes(alAt(nd, 1), rem)))
		} else {
			return xafHasInternalSymLoop(rem)
		}
	}
}

// Check whether any item in a list references compiler-internal `__xa*` symbols.
func xafItemsHaveInternalSymP(items any) any {
	return xafHasInternalSymLoop(xafPushItemNodes(items, nil))
}

// Test whether any item in a list references a given symbol in evaluated position.
func xafItemsMentionSym(items any, target any) any {
	if (items == nil) {
		return nil
	} else if alTruthy(xafMentionsSym(xafItemNode(alHead(items)), target)) {
		return true
	} else {
		return xafItemsMentionSym(alTail(items), target)
	}
}

// Check whether a node is an atom or simple quote that cannot have evaluation side effects.
func xafPureAtomP(nd any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return true
	} else if alEq(k, alSym("quote")) {
		return alEqual(alAt(nd, 1), "'")
	} else if (alEq(k, alSym("list")) && alEqual(xafListHeadLow(nd), "quote")) {
		return true
	} else {
		return nil
	}
}

// Verify that all intermediate arguments in a nested call are pure atoms so unwrapping preserves evaluation order.
func xafAllPureAtomsP(items [][]any) bool {
	return xafAllP(
		items,
		func(it any) any {
			return xafPureAtomP(xafItemNode(it))
		},
	)
}

// Recognize pure constant literals (nil, t, numbers, strings, quoted atoms) safe to deduplicate in guards.
func xafPureLiteralP(nd any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		raw := alAt(nd, 1)
		low := alAt(nd, 2)
		return alOr(
			alEqual(low, "nil"),
			func() any {
				return alOr(
					alEqual(low, "t"),
					func() any {
						return alOr(((alLen(raw) > 0) && (alAt(raw, 0) == 34)), func() any { return xafAtomIsNumP(raw) })
					},
				)
			},
		)
	} else if alEq(k, alSym("quote")) {
		return (alEqual(alAt(nd, 1), "'") && alEq(alAt(xafItemNode(alAt(nd, 2)), 0), alSym("atom")))
	} else if (alEq(k, alSym("list")) &&
		alEqual(xafListHeadLow(nd), "quote") &&
		(xafListLen(alAt(nd, 1)) == 2)) {
		return alEq(alAt(xafItemNode(alHead(alTail(alAt(nd, 1)))), 0), alSym("atom"))
	} else {
		return nil
	}
}

// Recursively compare two item lists for structural AST equality ignoring comments and spans.
func xafNodeStructEqList(xs any, ys any) any {
	if ((xs == nil) && (ys == nil)) {
		return true
	} else if ((xs == nil) || (ys == nil)) {
		return nil
	} else if alTruthy(xafNodeStructEq(xafItemNode(alHead(xs)), xafItemNode(alHead(ys)))) {
		return xafNodeStructEqList(alTail(xs), alTail(ys))
	} else {
		return nil
	}
}

// Compare two CST nodes for canonical structural equality (using lowercased symbol keys and atom-kind parity).
func xafNodeStructEq(a any, b any) any {
	ka := alAt(a, 0)
	kb := alAt(b, 0)
	if (!(alEq(ka, kb))) {
		return nil
	} else if alEq(ka, alSym("atom")) {
		return (alEq(xafIsSymNode(a), xafIsSymNode(b)) && alEqual(alAt(a, 2), alAt(b, 2)))
	} else if alEq(ka, alSym("quote")) {
		return alAnd(
			alEqual(alAt(a, 1), alAt(b, 1)),
			func() any {
				return xafNodeStructEq(xafItemNode(alAt(a, 2)), xafItemNode(alAt(b, 2)))
			},
		)
	} else if (alEq(ka, alSym("list")) || alEq(ka, alSym("vec"))) {
		return xafNodeStructEqList(alAt(a, 1), alAt(b, 1))
	} else if alEq(ka, alSym("dot")) {
		return alAnd(
			xafNodeStructEqList(alAt(a, 1), alAt(b, 1)),
			func() any {
				return xafNodeStructEq(xafItemNode(alAt(a, 2)), xafItemNode(alAt(b, 2)))
			},
		)
	} else {
		return nil
	}
}

// Extract the bound variable name from either a plain `x` or typed `(x Type)` binding LHS.
func xafBndLhsSym(bndNd any) any {
	if (alEq(alAt(bndNd, 0), alSym("list")) && (xafListLen(alAt(bndNd, 1)) == 2)) {
		lhs := xafItemNode(alHead(alAt(bndNd, 1)))
		if alTruthy(xafIsSymNode(lhs)) {
			return alAt(lhs, 2)
		} else if (alEq(alAt(lhs, 0), alSym("list")) &&
			pairp(alAt(lhs, 1)) &&
			alTruthy(xafIsSymNode(xafItemNode(alHead(alAt(lhs, 1)))))) {
			return alAt(xafItemNode(alHead(alAt(lhs, 1))), 2)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Extract the bound variable name only when the binding LHS is an untyped plain symbol.
func xafBndPlainSym(bndNd any) any {
	if (alEq(alAt(bndNd, 0), alSym("list")) && (xafListLen(alAt(bndNd, 1)) == 2)) {
		lhs := xafItemNode(alHead(alAt(bndNd, 1)))
		if alTruthy(xafIsSymNode(lhs)) {
			return alAt(lhs, 2)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Return the RHS expression item of a two-element `(lhs rhs)` let-binding node.
func xafBndRhsItem(bndNd any) any {
	return alHead(alTail(alAt(bndNd, 1)))
}

// Verify that a let-binding node is a well-formed 2-element list with a recognizable LHS symbol.
func xafBndValidP(bndNd any) any {
	return (alEq(alAt(bndNd, 0), alSym("list")) &&
		(xafListLen(alAt(bndNd, 1)) == 2) &&
		(!(xafBndLhsSym(bndNd) == nil)))
}

// Ensure every binding in a let/let* header is well-formed before attempting flattening.
func xafAllBndsValidP(bitems [][]any) bool {
	return xafAllP(
		bitems,
		func(it any) any {
			return xafBndValidP(xafItemNode(it))
		},
	)
}

// Walk parallel `let` bindings checking that no RHS mentions an earlier binder in the same header.
func xafParLetSeqSafeLoop(bitems any, seen any, bound any) any {
	if (bitems == nil) {
		return true
	} else {
		bnd := xafItemNode(alHead(bitems))
		nm := xafBndLhsSym(bnd)
		rhs := xafItemNode(xafBndRhsItem(bnd))
		if (alTruthy(xafMentionsAny(rhs, seen)) ||
			((alLen(seen) > 0) && alTruthy(xafHasUserMacCallP(rhs, bound)))) {
			return nil
		} else {
			return xafParLetSeqSafeLoop(
				alTail(bitems),
				func() any { if (nm == nil) { return seen }; return alPut(seen, nm, true) }(),
				bound,
			)
		}
	}
}

// Decide whether a parallel `let` can be safely converted to sequential `let*` without changing scoping.
func xafParLetSeqSafeP(bitems any, bound any) any {
	if ((bitems == nil) || (alTail(bitems) == nil)) {
		return true
	} else {
		return xafParLetSeqSafeLoop(bitems, map[any]any{}, bound)
	}
}

// Distinguish effect capability markers (`!io`, `!fs`, `!ffi`, etc.) from linear/unique `!Type` annotations.
func xafCapSymP(s any) any {
	return (alEqual(s, "!io") ||
		alEqual(s, "!fs") ||
		alEqual(s, "!fs-ro") ||
		alEqual(s, "!fs-rw") ||
		alEqual(s, "!net") ||
		alEqual(s, "!exec") ||
		alEqual(s, "!actors") ||
		alEqual(s, "!jit") ||
		alEqual(s, "!try") ||
		alEqual(s, "!dyn") ||
		alEqual(s, "!ffi") ||
		alEqual(s, "!pure"))
}

// Recognize built-in Alien type names and keywords so unresolved external types can be distinguished.
func xafIsBuiltinTypeNameP(s any) any {
	return (alEqual(s, "any") ||
		alEqual(s, "t") ||
		alEqual(s, "nil") ||
		alEqual(s, "_") ||
		alEqual(s, "i64") ||
		alEqual(s, "int") ||
		alEqual(s, "fixnum") ||
		alEqual(s, "num") ||
		alEqual(s, "number") ||
		alEqual(s, "f64") ||
		alEqual(s, "float") ||
		alEqual(s, "bool") ||
		alEqual(s, "boolean") ||
		alEqual(s, "str") ||
		alEqual(s, "string") ||
		alEqual(s, "sym") ||
		alEqual(s, "symbol") ||
		alEqual(s, "slice") ||
		alEqual(s, "bytes") ||
		alEqual(s, "chan") ||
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
		alEqual(s, "pair") ||
		alEqual(s, "list") ||
		alEqual(s, "?") ||
		alEqual(s, "or") ||
		alEqual(s, "tuple") ||
		alEqual(s, "future") ||
		alEqual(s, "fn") ||
		alEqual(s, "function") ||
		alEqual(s, "values") ||
		alEqual(s, "struct") ||
		alEqual(s, "data") ||
		alEqual(s, "type") ||
		alEqual(s, "module") ||
		alEqual(s, "import"))
}

// Test whether a symbol string is a non-capability linear/unique `!Type` marker.
func xafBangTypeSymP(s any) any {
	return ((alLen(s) > 1) && (alAt(s, 0) == 33) && (!alTruthy(xafCapSymP(s))))
}

// Push type-argument CST nodes onto the uniqueness-resolution worklist under the caller's scope.
func xafPushTypeItems(items any, tmap any, tps any, topP any, stk any) any {
	if (items == nil) {
		return stk
	} else {
		return xafPushTypeItems(
			alTail(items),
			tmap,
			tps,
			topP,
			alCons([]any{xafItemNode(alHead(items)), tmap, tps, topP}, stk),
		)
	}
}

// Return true when a parameterized type alias body can expose a type argument at top-level position.
func xafTypeAliasArgTopP(ebody any, etps any, ntmap any) any {
	if alTruthy(xafIsSymNode(ebody)) {
		return alHas(etps, alAt(ebody, 2))
	} else if (alEq(alAt(ebody, 0), alSym("list")) && pairp(alAt(ebody, 1))) {
		hd := xafItemNode(alHead(alAt(ebody, 1)))
		if (!alTruthy(xafIsSymNode(hd))) {
			return nil
		} else {
			hs := alAt(hd, 2)
			return (alEqual(hs, "or") ||
				((!alTruthy(xafIsBuiltinTypeNameP(hs))) &&
					(!((!(ntmap == nil)) && alEq(alGet(ntmap, hs), alSym("nominal"))))))
		}
	} else {
		return nil
	}
}

// True when a `!`-prefixed type argument names an effect variable declared by a header in this file
// (`(struct (Router !e) ...)`) rather than a linear/unique `!Type` ownership marker.
func xafEvarSymP(s any, evars any) bool {
	return ((!(evars == nil)) && alHas(evars, s))
}

// Search a type annotation AST (resolving local and module-scoped `(type ...)` aliases safely
// with cycle/DAG memoization) for any linear/unique `!Type` ownership marker.
func xafNodeHasBangTypeLoop(stk any, allTmaps any, hasExtImp any, evars any, seen any) any {
	if (stk == nil) {
		return nil
	} else {
		fr := alHead(stk)
		rem := alTail(stk)
		nd := alAt(fr, 0)
		tmap := alAt(fr, 1)
		tps := alAt(fr, 2)
		topP := alAt(fr, 3)
		k := alAt(nd, 0)
		if alTruthy(xafIsSymNode(nd)) {
			s := alAt(nd, 2)
			if alTruthy(xafBangTypeSymP(s)) {
				if alTruthy(xafEvarSymP(s, evars)) {
					return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen)
				} else {
					return true
				}
			} else if ((!(tps == nil)) && alHas(tps, s)) {
				return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen)
			} else if ((!(tmap == nil)) && alHas(tmap, s)) {
				ent := alGet(tmap, s)
				if (alEq(ent, alSym("nominal")) || (alLen(alAt(ent, 0)) > 0)) {
					return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen)
				} else {
					eowner := alAt(ent, 2)
					ckey := alCat(alStr(alLen(eowner)), ":", eowner, ":", alAt(ent, 3))
					if alHas(seen, ckey) {
						return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen)
					} else {
						ntmap := func() any { if (allTmaps == nil) { return tmap }; return alMapGetOr(allTmaps, eowner, tmap) }()
						return xafNodeHasBangTypeLoop(
							alCons([]any{alAt(ent, 1), ntmap, alAt(ent, 0), topP}, rem),
							allTmaps,
							hasExtImp,
							evars,
							alPut(seen, ckey, true),
						)
					}
				}
			} else if (alTruthy(topP) && alTruthy(hasExtImp) && (!alTruthy(xafIsBuiltinTypeNameP(s)))) {
				return true
			} else {
				return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen)
			}
		} else if alEq(k, alSym("list")) {
			items := alAt(nd, 1)
			if (items == nil) {
				return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen)
			} else {
				hdNd := xafItemNode(alHead(items))
				args := alTail(items)
				if (!alTruthy(xafIsSymNode(hdNd))) {
					return xafNodeHasBangTypeLoop(
						xafPushTypeItems(items, tmap, tps, nil, rem),
						allTmaps,
						hasExtImp,
						evars,
						seen,
					)
				} else {
					hs := alAt(hdNd, 2)
					if alTruthy(xafBangTypeSymP(hs)) {
						return true
					} else if (alEqual(hs, "struct") || alEqual(hs, "fn") || alEqual(hs, "function")) {
						return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen)
					} else if ((!((!(tps == nil)) && alHas(tps, hs))) && (!(tmap == nil)) && alHas(tmap, hs)) {
						ent := alGet(tmap, hs)
						if alEq(ent, alSym("nominal")) {
							return xafNodeHasBangTypeLoop(
								xafPushTypeItems(args, tmap, tps, nil, rem),
								allTmaps,
								hasExtImp,
								evars,
								seen,
							)
						} else {
							etps := alAt(ent, 0)
							ebody := alAt(ent, 1)
							eowner := alAt(ent, 2)
							ntmap := func() any { if (allTmaps == nil) { return tmap }; return alMapGetOr(allTmaps, eowner, tmap) }()
							argTop := alAnd(topP, func() any { return xafTypeAliasArgTopP(ebody, etps, ntmap) })
							rem1 := xafPushTypeItems(args, tmap, tps, argTop, rem)
							ckey := alCat(alStr(alLen(eowner)), ":", eowner, ":", alAt(ent, 3))
							if alHas(seen, ckey) {
								return xafNodeHasBangTypeLoop(rem1, allTmaps, hasExtImp, evars, seen)
							} else {
								return xafNodeHasBangTypeLoop(
									alCons([]any{ebody, ntmap, etps, topP}, rem1),
									allTmaps,
									hasExtImp,
									evars,
									alPut(seen, ckey, true),
								)
							}
						}
					} else if (alTruthy(topP) &&
						alTruthy(hasExtImp) &&
						(!((!(tps == nil)) && alHas(tps, hs))) &&
						(!alTruthy(xafIsBuiltinTypeNameP(hs)))) {
						return true
					} else {
						return xafNodeHasBangTypeLoop(
							xafPushTypeItems(
								args,
								tmap,
								tps,
								func() any { if alEqual(hs, "or") { return topP }; return nil }(),
								rem,
							),
							allTmaps,
							hasExtImp,
							evars,
							seen,
						)
					}
				}
			}
		} else {
			return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen)
		}
	}
}

// Walk the CST list spines to find uniqueness annotations or imports without a work cell per token.
// local
func xafItemsHaveUqOrImpLoop(items [][]any, stack [][][]any) bool {
	if (items == nil) {
		return (pairp(stack) && alTruthy(xafItemsHaveUqOrImpLoop(alHead(stack), alTail(stack))))
	} else {
		nd := xafItemNode(alHead(items))
		rest := alTail(items)
		kind := alAt(nd, 0)
		if alEq(kind, alSym("list")) {
			children := alAt(nd, 1)
			if (children == nil) {
				return xafItemsHaveUqOrImpLoop(rest, stack)
			} else if alEqual(xafSymLow(xafItemNode(alHead(children))), "import") {
				return true
			} else {
				return xafItemsHaveUqOrImpLoop(
					children,
					func() any { if (rest == nil) { return stack }; return alCons(rest, stack) }(),
				)
			}
		} else if (alEq(kind, alSym("atom")) &&
			alTruthy(alAt(nd, 6)) &&
			alTruthy(func() any {
				name := alAt(nd, 2)
				return ((alLen(name) > 1) && (alAt(name, 0) == 33) && (!alTruthy(xafCapSymP(name))))
			}())) {
			return true
		} else {
			return xafItemsHaveUqOrImpLoop(rest, stack)
		}
	}
}

// Check whether a typed binding or parameter carries (directly or via `(type ...)` aliases) a unique `!Type` annotation.
func xafLhsIsUniqP(lhsNd any, bmap any) any {
	return alAnd(
		alEq(alAt(lhsNd, 0), alSym("list")),
		func() any {
			return alAnd(
				pairp(alAt(lhsNd, 1)),
				func() any {
					return alAnd(
						pairp(alTail(alAt(lhsNd, 1))),
						func() any {
							return func() any {
								tmap := func() any { if (bmap == nil) { return nil }; return alGet(bmap, "__xaf_types__") }()
								allTmaps := func() any { if (bmap == nil) { return nil }; return alGet(bmap, "__xaf_mtypes__") }()
								fnTps := func() any { if (bmap == nil) { return nil }; return alGet(bmap, "__xaf_fn_tparams__") }()
								evars := func() any { if (bmap == nil) { return nil }; return alGet(bmap, "__xaf_evars__") }()
								hasExt := ((!(bmap == nil)) && alHas(bmap, "__xaf_ext_imp__"))
								return xafNodeHasBangTypeLoop(
									[]any{[]any{xafItemNode(alHead(alTail(alAt(lhsNd, 1)))), tmap, fnTps, true}},
									allTmaps,
									hasExt,
									evars,
									map[any]any{},
								)
							}()
						},
					)
				},
			)
		},
	)
}

// Record function/lambda/bind parameter names (tagging unique `!Type` params and skipping `&rest`) in the lexical scope map.
func xafBindParamsMap(pitems any, bmap any) any {
	if (pitems == nil) {
		return bmap
	} else {
		pn := xafItemNode(alHead(pitems))
		if alTruthy(xafIsSymNode(pn)) {
			s := alAt(pn, 2)
			return xafBindParamsMap(
				alTail(pitems),
				func() any { if alEqual(s, "&rest") { return bmap }; return alPut(bmap, s, true) }(),
			)
		} else if (alEq(alAt(pn, 0), alSym("list")) &&
			pairp(alAt(pn, 1)) &&
			alTruthy(xafIsSymNode(xafItemNode(alHead(alAt(pn, 1)))))) {
			nm := alAt(xafItemNode(alHead(alAt(pn, 1))), 2)
			if alEqual(nm, "&rest") {
				return xafBindParamsMap(alTail(pitems), bmap)
			} else {
				tag := func() any { if alTruthy(xafLhsIsUniqP(pn, bmap)) { return alSym("uniq") }; return true }()
				return xafBindParamsMap(alTail(pitems), alPut(bmap, nm, tag))
			}
		} else {
			return xafBindParamsMap(alTail(pitems), bmap)
		}
	}
}

// Record let-binding LHS names (tagging unique `!Type` bindings) in the lexical scope map.
func xafBindLetBndsMap(bitems any, bmap any) any {
	if (bitems == nil) {
		return bmap
	} else {
		bnd := xafItemNode(alHead(bitems))
		nm := xafBndLhsSym(bnd)
		if (nm == nil) {
			return xafBindLetBndsMap(alTail(bitems), bmap)
		} else {
			lhsNd := xafItemNode(alHead(alAt(bnd, 1)))
			tag := func() any { if alTruthy(xafLhsIsUniqP(lhsNd, bmap)) { return alSym("uniq") }; return true }()
			return xafBindLetBndsMap(alTail(bitems), alPut(bmap, nm, tag))
		}
	}
}

// Record let-binding LHS names as shadowed in the lexical scope map.
func xafBindBndsMap(bitems any, bmap any) any {
	if (bitems == nil) {
		return bmap
	} else {
		nm := xafBndLhsSym(xafItemNode(alHead(bitems)))
		return xafBindBndsMap(
			alTail(bitems),
			func() any { if (nm == nil) { return bmap }; return alPut(bmap, nm, true) }(),
		)
	}
}

// Filter blank-line entries out of trivia lists, retaining only actual comment entries.
func xafStripBlankTriv(triv any, acc any) any {
	if (triv == nil) {
		return reverse(acc)
	} else if alEq(alHead(alHead(triv)), alSym("cmt")) {
		return xafStripBlankTriv(alTail(triv), alCons(alHead(triv), acc))
	} else {
		return xafStripBlankTriv(alTail(triv), acc)
	}
}

// Attach relocated comments to the front of a CST item's leading trivia so comments survive rewrites.
func xafPrependTrivToItem(extra any, it any) any {
	if (extra == nil) {
		return it
	} else {
		return xafMkItem(xafAppend(extra, xafItemTriv(it)), xafItemNode(it), xafItemEol(it))
	}
}

// Collect both leading and EOL comments from an absorbed wrapper item for lossless relocation.
func xafItemExtraCmts(it any) any {
	lead := xafStripBlankTriv(xafItemTriv(it), nil)
	eol := xafItemEol(it)
	if (alLen(eol) > 0) {
		return xafAppend(lead, []any{alCons(alSym("cmt"), eol)})
	} else {
		return lead
	}
}

// Create a synthetic symbol CST item with no trivia for newly synthesized form heads.
func xafMkSymItem(name any) any {
	return xafMkItem(nil, []any{alSym("atom"), name, stringDowncase(name), -1, -1, -1, true}, "")
}

// Create a synthetic list CST node (start=-1) that will be formatted by the emitter.
func xafMkListNode(items any, trail any) any {
	return []any{alSym("list"), items, trail, -1, -1, -1}
}

// Split a non-empty list into its leading prefix elements and its final element.
func xafSplitLastLoop[A any](xs []A, acc []A) (any, any) {
	if (alTail(xs) == nil) {
		return reverse(acc), alHead(xs)
	} else {
		return xafSplitLastLoop(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Check whether a CST item carries any leading or end-of-line comments.
func xafItemHasCmtsP(it []any) bool {
	return ((!(xafStripBlankTriv(xafItemTriv(it), nil) == nil)) || (alLen(xafItemEol(it)) > 0))
}

// Check whether any item in a list carries comments that would be lost or reordered by a rewrite.
func xafItemsHaveCmtsP(items [][]any) bool {
	return xafAnyP(items, xafItemHasCmtsP)
}

// Match call (fn a1 ... ak target) or nested pure-arg (fn1 a... (fn2 b... target))
// where target does not occur in intermediate args and comments will not be dropped/reordered.
// Returns (values t step-pairs-list) in execution order, or (values nil nil).
func xafMatchThreadStep(nd any, target any, allowUnwrap any, bound any) (any, any) {
	if ((!(alEq(alAt(nd, 0), alSym("list")))) || (!(xafStripBlankTriv(alAt(nd, 2), nil) == nil))) {
		return nil, nil
	} else {
		items := alAt(nd, 1)
		if ((items == nil) || (alTail(items) == nil)) {
			return nil, nil
		} else {
			hdIt := alHead(items)
			hdNd := xafItemNode(hdIt)
			hn := xafSymLow(hdNd)
			if ((hn == nil) ||
				alEqual(hn, target) ||
				alTruthy(xafThreadBadHeadP(hn)) ||
				alTruthy(xafIsUserMacP(hn, bound)) ||
				alTruthy(xafHasKwArgP(alTail(items))) ||
				alTruthy(xafItemHasCmtsP(hdIt))) {
				return nil, nil
			} else {
				mid, lastIt := xafSplitLastLoop(alTail(items), nil)
				lastNd := xafItemNode(lastIt)
				if (alTruthy(xafItemsMentionSym(mid, target)) || alTruthy(xafItemHasCmtsP(lastIt))) {
					return nil, nil
				} else if (alTruthy(xafIsSymNode(lastNd)) && alEqual(alAt(lastNd, 2), target)) {
					stepNd := func() any { if (mid == nil) { return hdNd }; return xafMkListNode(alCons(xafMkItem(nil, hdNd, ""), mid), nil) }()
					return true, []any{alCons(nil, stepNd)}
				} else if (alTruthy(allowUnwrap) &&
					(!(alEqual(hn, "f64-vec-axpy"))) &&
					alEq(alAt(lastNd, 0), alSym("list")) &&
					alTruthy(xafAllPureAtomsP(mid)) &&
					(!alTruthy(xafItemsHaveCmtsP(mid)))) {
					ok, innerPairs := xafMatchThreadStep(lastNd, target, allowUnwrap, bound)
					if (ok == nil) {
						return nil, nil
					} else {
						stepNd := func() any { if (mid == nil) { return hdNd }; return xafMkListNode(alCons(xafMkItem(nil, hdNd, ""), mid), nil) }()
						return true, xafAppend(innerPairs, []any{alCons(nil, stepNd)})
					}
				} else {
					return nil, nil
				}
			}
		}
	}
}

// Convert matched thread-step nodes into CST items, attaching absorbed leading and EOL comments.
func xafPairsToStepItems(pairs any, leadCmts any, tailEol any, firstp any, acc any) any {
	if (pairs == nil) {
		return reverse(acc)
	} else {
		p := alHead(pairs)
		extra := alHead(p)
		nd := alTail(p)
		triv := func() any { if alTruthy(firstp) { return xafAppend(leadCmts, extra) }; return extra }()
		eol := func() any { if (alTail(pairs) == nil) { return tailEol }; return "" }()
		it := xafMkItem(triv, nd, eol)
		return xafPairsToStepItems(alTail(pairs), leadCmts, tailEol, nil, alCons(it, acc))
	}
}

// Walk bindings backwards from body to find longest sound thread-last suffix.
// rbitems: reversed list of binding items (b_N, b_{N-1}, ...)
// cur-step-items: accumulated step items (in forward order)
// absorbed: number of bindings absorbed so far
// Returns (values prefix-bitems-rev init-item steps-items absorbed-cnt)
func xafThreadSuffixLoop(rbitems any, curVar any, curStepItems any, absorbed any, allowUnwrap any, bound any) (any, any, any, any) {
	if (rbitems == nil) {
		return nil, nil, curStepItems, absorbed
	} else {
		bi := alHead(rbitems)
		bnd := xafItemNode(bi)
		vnm := xafBndPlainSym(bnd)
		if ((vnm == nil) || (!(alEqual(vnm, curVar)))) {
			return rbitems, nil, curStepItems, absorbed
		} else {
			lhsIt := alHead(alAt(bnd, 1))
			rhsIt := xafBndRhsItem(bnd)
			rhsNd := xafItemNode(rhsIt)
			remRb := alTail(rbitems)
			bPre := xafAppend(xafStripBlankTriv(xafItemTriv(bi), nil), xafItemExtraCmts(lhsIt))
			bPost := xafAppend(
				xafStripBlankTriv(alAt(bnd, 2), nil),
				func() any { if (alLen(xafItemEol(bi)) > 0) { return []any{alCons(alSym("cmt"), xafItemEol(bi))} }; return nil }(),
			)
			stepsPost := func() any { if (pairp(curStepItems) && (!(bPost == nil))) { return alCons(xafPrependTrivToItem(bPost, alHead(curStepItems)), alTail(curStepItems)) }; return curStepItems }()
			if (remRb == nil) {
				return nil, xafPrependTrivToItem(bPre, rhsIt), stepsPost, alWrap((absorbed + 1))
			} else {
				prevBnd := xafItemNode(alHead(remRb))
				prevVar := xafBndPlainSym(prevBnd)
				if (prevVar == nil) {
					return remRb, xafPrependTrivToItem(bPre, rhsIt), stepsPost, alWrap((absorbed + 1))
				} else {
					ok, stPairs := xafMatchThreadStep(rhsNd, prevVar, allowUnwrap, bound)
					if ((ok == nil) ||
						((!(alEqual(prevVar, curVar))) && alTruthy(xafItemsMentionSym(stepsPost, prevVar)))) {
						return remRb, xafPrependTrivToItem(bPre, rhsIt), stepsPost, alWrap((absorbed + 1))
					} else {
						lead := xafAppend(bPre, xafStripBlankTriv(xafItemTriv(rhsIt), nil))
						newIts := xafPairsToStepItems(stPairs, lead, xafItemEol(rhsIt), true, nil)
						return xafThreadSuffixLoop(
							remRb,
							prevVar,
							xafAppend(newIts, stepsPost),
							alWrap((absorbed + 1)),
							allowUnwrap,
							bound,
						)
					}
				}
			}
		}
	}
}

// Return the peelable leaf symbol key if an initial call peels safely to a non-unique symbol
// without reordering side effects, borrows, or comments; otherwise nil.
func xafPeelLeafSafeSym(nd any, bound any) any {
	if alTruthy(xafIsSymNode(nd)) {
		s := alAt(nd, 2)
		if alEq(alGet(bound, s), alSym("uniq")) {
			return nil
		} else {
			return s
		}
	} else if (alEq(alAt(nd, 0), alSym("list")) &&
		(xafStripBlankTriv(alAt(nd, 2), nil) == nil) &&
		pairp(alAt(nd, 1)) &&
		pairp(alTail(alAt(nd, 1)))) {
		items := alAt(nd, 1)
		hdIt := alHead(items)
		hn := xafSymLow(xafItemNode(hdIt))
		if ((hn == nil) ||
			alEqual(hn, "f64-vec-axpy") ||
			alTruthy(xafThreadBadHeadP(hn)) ||
			alTruthy(xafIsUserMacP(hn, bound)) ||
			alTruthy(xafHasKwArgP(alTail(items))) ||
			alTruthy(xafItemHasCmtsP(hdIt))) {
			return nil
		} else {
			mid, lastIt := xafSplitLastLoop(alTail(items), nil)
			if (alTruthy(xafAllPureAtomsP(mid)) &&
				(!alTruthy(xafItemsHaveCmtsP(mid))) &&
				(!alTruthy(xafItemHasCmtsP(lastIt)))) {
				leaf := xafPeelLeafSafeSym(xafItemNode(lastIt), bound)
				if ((!(leaf == nil)) && (!(alTruthy(xafItemsMentionSym(mid, leaf))))) {
					return leaf
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Optionally peel init-item = (fn a1 ... ak init0) -> init0 + (fn a1 ... ak)
// recursively while evaluation order, borrow/consume order, comment order, and !T uniqueness are preserved.
func xafMaybePeelInit(initIt any, steps any, bound any, allowNested any) (any, any) {
	nd := xafItemNode(initIt)
	if ((!(alEq(alAt(nd, 0), alSym("list")))) || (!(xafStripBlankTriv(alAt(nd, 2), nil) == nil))) {
		return initIt, steps
	} else {
		items := alAt(nd, 1)
		if ((items == nil) || (alTail(items) == nil)) {
			return initIt, steps
		} else {
			hdIt := alHead(items)
			hdNd := xafItemNode(hdIt)
			hn := xafSymLow(hdNd)
			if ((hn == nil) ||
				alEqual(hn, "f64-vec-axpy") ||
				alTruthy(xafThreadBadHeadP(hn)) ||
				alTruthy(xafIsUserMacP(hn, bound)) ||
				alTruthy(xafHasKwArgP(alTail(items))) ||
				alTruthy(xafItemHasCmtsP(hdIt))) {
				return initIt, steps
			} else {
				mid, lastIt := xafSplitLastLoop(alTail(items), nil)
				lastNd := xafItemNode(lastIt)
				okSym := alAnd(
					xafIsSymNode(lastNd),
					func() any {
						return ((!(alEq(alGet(bound, alAt(lastNd, 2)), alSym("uniq")))) &&
							(!(alTruthy(xafItemsMentionSym(mid, alAt(lastNd, 2))))) &&
							(!(alTruthy(xafItemsHaveUserMacCallP(mid, bound)))))
					},
				)
				nestLeaf := func() any {
					if (alTruthy(allowNested) &&
						alEq(alAt(lastNd, 0), alSym("list")) &&
						alTruthy(xafAllPureAtomsP(mid))) {
						return xafPeelLeafSafeSym(lastNd, bound)
					} else {
						return nil
					}
				}()
				okNest := ((!(nestLeaf == nil)) && (!(alTruthy(xafItemsMentionSym(mid, nestLeaf)))))
				if ((alTruthy(okSym) || alTruthy(okNest)) &&
					(!alTruthy(xafItemHasCmtsP(lastIt))) &&
					(!alTruthy(xafItemsHaveCmtsP(mid)))) {
					initCmts := xafStripBlankTriv(xafItemTriv(initIt), nil)
					stNd := func() any { if (mid == nil) { return hdNd }; return xafMkListNode(alCons(xafMkItem(nil, hdNd, ""), mid), nil) }()
					stIt := xafMkItem(nil, stNd, xafItemEol(initIt))
					newInit := xafMkItem(initCmts, lastNd, "")
					return xafMaybePeelInit(newInit, alCons(stIt, steps), bound, allowNested)
				} else {
					return initIt, steps
				}
			}
		}
	}
}

// Match body against last-var: either a normal call (fn ... last-var) OR an existing (->> init s1 ...)
// where init is last-var (or matches last-var) and last-var does not occur in s1...
func xafMatchThreadBody(bodyIt any, lastVar any, allowUnwrap any, bound any) (any, any, any) {
	bnd := xafItemNode(bodyIt)
	if (alEqual(xafListHeadLow(bnd), "->>") &&
		pairp(alTail(alAt(bnd, 1))) &&
		(!(alTruthy(xafItemHasCmtsP(alHead(alAt(bnd, 1))))))) {
		args := alTail(alAt(bnd, 1))
		initIt := alHead(args)
		initNd := xafItemNode(initIt)
		steps := alTail(args)
		blead := xafStripBlankTriv(xafItemTriv(bodyIt), nil)
		beol := func() any { if (alLen(xafItemEol(bodyIt)) > 0) { return []any{alCons(alSym("cmt"), xafItemEol(bodyIt))} }; return nil }()
		btr := xafAppend(xafStripBlankTriv(alAt(bnd, 2), nil), beol)
		if alTruthy(xafItemsMentionSym(steps, lastVar)) {
			return nil, nil, nil
		} else if (alTruthy(xafIsSymNode(initNd)) && alEqual(alAt(initNd, 2), lastVar) && pairp(steps)) {
			icmts := xafAppend(blead, xafItemExtraCmts(initIt))
			steps2 := alCons(xafPrependTrivToItem(icmts, alHead(steps)), alTail(steps))
			return true, steps2, btr
		} else {
			ok, bpairs := xafMatchThreadStep(initNd, lastVar, allowUnwrap, bound)
			if (ok == nil) {
				return nil, nil, nil
			} else {
				ilead := xafAppend(blead, xafStripBlankTriv(xafItemTriv(initIt), nil))
				psteps := xafPairsToStepItems(bpairs, ilead, xafItemEol(initIt), true, nil)
				return true, xafAppend(psteps, steps), btr
			}
		}
	} else {
		ok, bpairs := xafMatchThreadStep(bnd, lastVar, allowUnwrap, bound)
		if (ok == nil) {
			return nil, nil, nil
		} else {
			blead := xafStripBlankTriv(xafItemTriv(bodyIt), nil)
			firstSteps := xafPairsToStepItems(bpairs, blead, xafItemEol(bodyIt), true, nil)
			return true, firstSteps, nil
		}
	}
}

// Try turning suffix of (let* bnds-it body-it) into (->> ...)
// Requires >= 2 chained bindings (i.e. >= 3 expressions) so trivial 1-let stays readable.
func xafTryThreadLetstar(hdIt any, bndsIt any, bodyIt any, trail any, bound any) (any, any) {
	if alHas(bound, "->>") {
		return nil, nil
	} else {
		bndsNd := xafItemNode(bndsIt)
		bitems := alAt(bndsNd, 1)
		allowUnwrap := (alGet(bound, "__xaf_uq_file__") == nil)
		if ((bitems == nil) || (alTail(bitems) == nil)) {
			return nil, nil
		} else {
			rbitems := reverse(bitems)
			lastBnd := xafItemNode(alHead(rbitems))
			lastVar := xafBndPlainSym(lastBnd)
			if (lastVar == nil) {
				return nil, nil
			} else {
				ok, firstSteps0, btrail := xafMatchThreadBody(bodyIt, lastVar, allowUnwrap, bound)
				if (ok == nil) {
					return nil, nil
				} else {
					bAfter := xafAppend(
						xafStripBlankTriv(alAt(bndsNd, 2), nil),
						func() any { if (alLen(xafItemEol(bndsIt)) > 0) { return []any{alCons(alSym("cmt"), xafItemEol(bndsIt))} }; return nil }(),
					)
					firstSteps := func() any { if (pairp(firstSteps0) && (!(bAfter == nil))) { return alCons(xafPrependTrivToItem(bAfter, alHead(firstSteps0)), alTail(firstSteps0)) }; return firstSteps0 }()
					remRb, initIt, steps, absorbed := xafThreadSuffixLoop(rbitems, lastVar, firstSteps, 0, allowUnwrap, bound)
					if (absorbed < 2) {
						return nil, nil
					} else {
						hdCmts := xafAppend(xafItemExtraCmts(hdIt), xafStripBlankTriv(xafItemTriv(bndsIt), nil))
						pfx := reverse(remRb)
						initBound := xafBindLetBndsMap(pfx, bound)
						if (alHas(initBound, "->>") ||
							((!(pfx == nil)) && (!(alTail(pfx) == nil)) && alHas(bound, "let*"))) {
							return nil, nil
						} else {
							init2, steps2 := xafMaybePeelInit(initIt, steps, initBound, allowUnwrap)
							init3 := func() any { if ((pfx == nil) && (!(hdCmts == nil))) { return xafPrependTrivToItem(hdCmts, init2) }; return init2 }()
							thNd := xafMkListNode(alCons(xafMkSymItem("->>"), alCons(init3, steps2)), xafAppend(btrail, trail))
							if (pfx == nil) {
								return true, thNd
							} else {
								hdSym := func() any { if (alTail(pfx) == nil) { return "let" }; return "let*" }()
								pfx2 := func() any { if (hdCmts == nil) { return pfx }; return alCons(xafPrependTrivToItem(hdCmts, alHead(pfx)), alTail(pfx)) }()
								return true, xafMkListNode(
									[]any{
										xafMkSymItem(hdSym),
										xafMkItem(nil, xafMkListNode(pfx2, nil), ""),
										xafMkItem(nil, thNd, ""),
									},
									nil,
								)
							}
						}
					}
				}
			}
		}
	}
}

// Transform A: Flatten nested (let ...) / (let* ...) into a single (let* ...)
// Preserves every comment in exact source order!
func xafFlattenLetLoop(curNd any, accBnds any, accTrail any, anyMerged any, bound any) (any, any) {
	items := alAt(curNd, 1)
	body := alTail(alTail(items))
	if ((anyMerged == nil) &&
		((body == nil) ||
			(!(alTail(body) == nil)) ||
			alTruthy(func() any {
				b0Hn := xafListHeadLow(xafItemNode(alHead(body)))
				return (!(alEqual(b0Hn, "let") || alEqual(b0Hn, "let*")))
			}()))) {
		return nil, curNd
	} else {
		hdIt := alHead(items)
		hn := xafSymLow(xafItemNode(hdIt))
		bndsIt := alHead(alTail(items))
		bndsNd := xafItemNode(bndsIt)
		curTrail := xafStripBlankTriv(alAt(curNd, 2), nil)
		if ((!(alEq(alAt(bndsNd, 0), alSym("list")))) ||
			(body == nil) ||
			(!(alTruthy(xafAllBndsValidP(alAt(bndsNd, 1)))))) {
			return nil, curNd
		} else {
			bitems := alAt(bndsNd, 1)
			isLet := alEqual(hn, "let")
			seqOk := func() any { if alTruthy(isLet) { return xafParLetSeqSafeP(bitems, bound) }; return true }()
			if ((anyMerged == nil) && (!alTruthy(seqOk))) {
				return nil, curNd
			} else {
				preBnds := xafAppend(xafItemExtraCmts(hdIt), xafStripBlankTriv(xafItemTriv(bndsIt), nil))
				bitems2 := func() any { if (pairp(bitems) && (!(preBnds == nil))) { return alCons(xafPrependTrivToItem(preBnds, alHead(bitems)), alTail(bitems)) }; return bitems }()
				nacc := xafAppend(accBnds, bitems2)
				afterBnds0 := xafAppend(
					func() any { if (bitems == nil) { return preBnds }; return nil }(),
					xafStripBlankTriv(alAt(bndsNd, 2), nil),
				)
				afterBnds := func() any { if (alLen(xafItemEol(bndsIt)) > 0) { return xafAppend(afterBnds0, []any{alCons(alSym("cmt"), xafItemEol(bndsIt))}) }; return afterBnds0 }()
				ntrail := xafAppend(curTrail, accTrail)
				if (alTail(body) == nil) {
					b0It := alHead(body)
					b0Nd := xafItemNode(b0It)
					b0Hn := xafListHeadLow(b0Nd)
					if ((alEqual(b0Hn, "let") || alEqual(b0Hn, "let*")) &&
						(xafListLen(alAt(b0Nd, 1)) >= 3) &&
						alTruthy(func() any {
							ib := xafItemNode(alHead(alTail(alAt(b0Nd, 1))))
							return alAnd(
								alEq(alAt(ib, 0), alSym("list")),
								func() any {
									return alAnd(
										xafAllBndsValidP(alAt(ib, 1)),
										func() any {
											return alOr(alEqual(b0Hn, "let*"), func() any { return xafParLetSeqSafeP(alAt(ib, 1), bound) })
										},
									)
								},
							)
						}())) {
						b0Lead := xafAppend(afterBnds, xafStripBlankTriv(xafItemTriv(b0It), nil))
						b0Eol := func() any { if (alLen(xafItemEol(b0It)) > 0) { return []any{alCons(alSym("cmt"), xafItemEol(b0It))} }; return nil }()
						iitems := alAt(b0Nd, 1)
						ihdIt := xafPrependTrivToItem(b0Lead, alHead(iitems))
						nextNd := xafMkListNode(alCons(ihdIt, alTail(iitems)), alAt(b0Nd, 2))
						return xafFlattenLetLoop(nextNd, nacc, xafAppend(b0Eol, ntrail), true, bound)
					} else if alTruthy(anyMerged) {
						body2 := func() any { if (afterBnds == nil) { return body }; return alCons(xafPrependTrivToItem(afterBnds, alHead(body)), alTail(body)) }()
						return true, xafMkListNode(
							alCons(xafMkSymItem("let*"), alCons(xafMkItem(nil, xafMkListNode(nacc, nil), ""), body2)),
							ntrail,
						)
					} else {
						return nil, curNd
					}
				} else if alTruthy(anyMerged) {
					body2 := func() any { if (afterBnds == nil) { return body }; return alCons(xafPrependTrivToItem(afterBnds, alHead(body)), alTail(body)) }()
					return true, xafMkListNode(
						alCons(xafMkSymItem("let*"), alCons(xafMkItem(nil, xafMkListNode(nacc, nil), ""), body2)),
						ntrail,
					)
				} else {
					return nil, curNd
				}
			}
		}
	}
}

// Transform C: Nested else-if chains -> (cond ...)
// Reject `t`/`else`/`otherwise` as `if` tests when building `cond` so default clauses aren't misread.
func xafCondTestSafeP(tstNd any) any {
	low := xafSymLow(tstNd)
	return (!(alEqual(low, "t") || alEqual(low, "else") || alEqual(low, "otherwise")))
}

// Flatten a right-nested chain of 3-arg `if` forms (and trailing `cond`) into `cond` clauses while preserving comments.
func xafCollectElseifLoop(curNd any, accCls any, accTrail any) any {
	hn := xafListHeadLow(curNd)
	if (alEqual(hn, "if") && (xafListLen(alAt(curNd, 1)) == 4)) {
		items := alAt(curNd, 1)
		hdIt := alHead(items)
		tstIt := alHead(alTail(items))
		thnIt := nth(2, items)
		elsIt := nth(3, items)
		if (!alTruthy(xafCondTestSafeP(xafItemNode(tstIt)))) {
			return alValues(reverse(accCls), xafMkItem(nil, curNd, ""), accTrail)
		} else {
			clLead := xafAppend(xafItemExtraCmts(hdIt), xafStripBlankTriv(xafItemTriv(tstIt), nil))
			clNd := xafMkListNode([]any{xafMkItem(nil, xafItemNode(tstIt), xafItemEol(tstIt)), thnIt}, nil)
			clIt := xafMkItem(clLead, clNd, "")
			elsCmts := xafStripBlankTriv(xafItemTriv(elsIt), nil)
			elsEol := func() any { if (alLen(xafItemEol(elsIt)) > 0) { return []any{alCons(alSym("cmt"), xafItemEol(elsIt))} }; return nil }()
			elsNd := xafItemNode(elsIt)
			curTr := xafStripBlankTriv(alAt(curNd, 2), nil)
			ntrail := xafAppend(curTr, accTrail)
			if (alEqual(xafListHeadLow(elsNd), "if") &&
				(xafListLen(alAt(elsNd, 1)) == 4) &&
				alTruthy(xafCondTestSafeP(xafItemNode(alHead(alTail(alAt(elsNd, 1))))))) {
				eitems := alAt(elsNd, 1)
				ehd := xafPrependTrivToItem(elsCmts, alHead(eitems))
				nxt := xafMkListNode(alCons(ehd, alTail(eitems)), alAt(elsNd, 2))
				return xafCollectElseifLoop(nxt, alCons(clIt, accCls), xafAppend(elsEol, ntrail))
			} else if (alEqual(xafListHeadLow(elsNd), "cond") && pairp(alTail(alAt(elsNd, 1)))) {
				icls := alTail(alAt(elsNd, 1))
				ihdCmts := xafAppend(elsCmts, xafItemExtraCmts(alHead(alAt(elsNd, 1))))
				icls2 := func() any { if (ihdCmts == nil) { return icls }; return alCons(xafPrependTrivToItem(ihdCmts, alHead(icls)), alTail(icls)) }()
				allCls := xafAppend(reverse(alCons(clIt, accCls)), icls2)
				innerTr := xafStripBlankTriv(alAt(elsNd, 2), nil)
				return alValues(allCls, nil, xafAppend(innerTr, xafAppend(elsEol, ntrail)))
			} else {
				return alValues(reverse(alCons(clIt, accCls)), elsIt, ntrail)
			}
		}
	} else {
		return alValues(reverse(accCls), xafMkItem(nil, curNd, ""), accTrail)
	}
}

// Transform C: rewrite nested else-if chains into `(cond ...)` when `t` and `cond` are unshadowed.
func xafTryElseifToCond(nd any, bound any) (any, any) {
	if (alHas(bound, "t") || alHas(bound, "cond")) {
		return nil, nd
	} else {
		items := alAt(nd, 1)
		if (!(xafListLen(items) == 4)) {
			return nil, nd
		} else {
			elsNd := xafItemNode(nth(3, items))
			ehn := xafListHeadLow(elsNd)
			if ((alEqual(ehn, "if") && (xafListLen(alAt(elsNd, 1)) == 4)) ||
				(alEqual(ehn, "cond") && pairp(alTail(alAt(elsNd, 1))))) {
				cls, lastEls, trail := xafCollectElseifLoop(nd, nil, nil)
				if ((cls == nil) || ((!(lastEls == nil)) && (alTail(cls) == nil))) {
					return nil, nd
				} else {
					allCls := func() any {
						if (lastEls == nil) {
							return cls
						} else {
							tCl := xafMkItem(
								xafStripBlankTriv(xafItemTriv(lastEls), nil),
								xafMkListNode(
									[]any{xafMkSymItem("t"), xafMkItem(nil, xafItemNode(lastEls), xafItemEol(lastEls))},
									nil,
								),
								"",
							)
							return xafAppend(cls, []any{tCl})
						}
					}()
					return true, xafMkListNode(alCons(xafMkSymItem("cond"), allCls), trail)
				}
			} else {
				return nil, nd
			}
		}
	}
}

// Transform D: (if c1 (if c2 body alt) alt) -> (if (and c1 c2) body alt)
// Check that an existing `(and ...)` test has no inner wrapper comments blocking argument splicing.
func xafAndSpliceOkP(nd any) any {
	if (alEqual(xafListHeadLow(nd), "and") && pairp(alTail(alAt(nd, 1)))) {
		return ((!(alTruthy(xafItemHasCmtsP(alHead(alAt(nd, 1)))))) &&
			(xafStripBlankTriv(alAt(nd, 2), nil) == nil))
	} else {
		return true
	}
}

// Extract the operand list of an `(and ...)` node, or wrap a non-`and` test as a singleton list.
func xafAndParts(nd any) any {
	if (alEqual(xafListHeadLow(nd), "and") && pairp(alTail(alAt(nd, 1)))) {
		return alTail(alAt(nd, 1))
	} else {
		return []any{xafMkItem(nil, nd, "")}
	}
}

// Transform D: collapse `(if c1 (if c2 body alt) alt)` with identical pure-literal `alt` into `(if (and c1 c2) body alt)`.
func xafTryThenGuard(nd any, bound any) (any, any) {
	if alHas(bound, "and") {
		return nil, nd
	} else {
		items := alAt(nd, 1)
		if (!(xafListLen(items) == 4)) {
			return nil, nd
		} else {
			hd1It := alHead(items)
			tst1It := alHead(alTail(items))
			thn1It := nth(2, items)
			els1It := nth(3, items)
			thn1Nd := xafItemNode(thn1It)
			els1Nd := xafItemNode(els1It)
			if (alEqual(xafListHeadLow(thn1Nd), "if") &&
				(xafListLen(alAt(thn1Nd, 1)) == 4) &&
				alTruthy(xafPureLiteralP(els1Nd)) &&
				alTruthy(xafNodeStructEq(els1Nd, xafItemNode(nth(3, alAt(thn1Nd, 1)))))) {
				titems := alAt(thn1Nd, 1)
				hd2It := alHead(titems)
				tst2It := alHead(alTail(titems))
				bodyIt := nth(2, titems)
				els2It := nth(3, titems)
				if (alTruthy(xafItemHasCmtsP(hd1It)) ||
					alTruthy(xafItemHasCmtsP(hd2It)) ||
					(alLen(xafItemEol(tst1It)) > 0) ||
					(alLen(xafItemEol(tst2It)) > 0) ||
					(alLen(xafItemEol(thn1It)) > 0) ||
					alTruthy(xafItemHasCmtsP(els2It)) ||
					(!(xafStripBlankTriv(alAt(thn1Nd, 2), nil) == nil)) ||
					(!alTruthy(xafAndSpliceOkP(xafItemNode(tst1It)))) ||
					(!alTruthy(xafAndSpliceOkP(xafItemNode(tst2It))))) {
					return nil, nd
				} else {
					p1 := xafAndParts(xafItemNode(tst1It))
					p2 := xafAndParts(xafItemNode(tst2It))
					andNd := xafMkListNode(alCons(xafMkSymItem("and"), xafAppend(p1, p2)), nil)
					cmts := xafAppend(
						xafStripBlankTriv(xafItemTriv(tst1It), nil),
						xafAppend(
							xafStripBlankTriv(xafItemTriv(thn1It), nil),
							xafStripBlankTriv(xafItemTriv(tst2It), nil),
						),
					)
					return true, xafMkListNode(
						[]any{xafMkSymItem("if"), xafMkItem(cmts, andNd, ""), bodyIt, els1It},
						alAt(nd, 2),
					)
				}
			} else {
				return nil, nd
			}
		}
	}
}

// Exact match with lib/macros.aln valid-binder-p on lowercased symbol name.
func xafValidMacroBinderP(low any) any {
	if (low == nil) {
		return nil
	} else {
		n := alLen(low)
		if (n == 0) {
			return nil
		} else if alEqual(low, "nil") {
			return nil
		} else if alEqual(low, "|nil") {
			return nil
		} else if alEqual(low, "|") {
			return nil
		} else if alEqual(low, "t") {
			return nil
		} else if (alAt(low, 0) == 58) {
			return nil
		} else if (alAt(low, 0) == 33) {
			return nil
		} else if alEqual(low, "&rest") {
			return nil
		} else if alEqual(low, "quote") {
			return nil
		} else if alEqual(low, "quasiquote") {
			return nil
		} else if alEqual(low, "unquote") {
			return nil
		} else if alEqual(low, "unquote-splicing") {
			return nil
		} else if ((n >= 5) && alEqual(alSub(low, 0, 5), "__xa_")) {
			return nil
		} else if ((n >= 6) && alEqual(alSub(low, 0, 6), "__xam_")) {
			return nil
		} else if ((n >= 7) && alEqual(alSub(low, 0, 7), "xa-std-")) {
			return nil
		} else if (bytesFindByte(low, 0, 47) >= 0) {
			return nil
		} else {
			return true
		}
	}
}

// Check whether a lowercased symbol ends with `#` (auto-gensym suffix syntax).
func xafHasTrailingHashP(low any) any {
	if (low == nil) {
		return nil
	} else {
		n := alLen(low)
		return ((n >= 2) && (alAt(low, alWrap((n - 1))) == 35))
	}
}

// Test whether a CST node is a symbol ending with `#`.
func xafHasTrailingHashNodeP(nd any) any {
	return alAnd(xafIsSymNode(nd), func() any { return xafHasTrailingHashP(alAt(nd, 2)) })
}

// Identify valid auto-gensym names (`foo#`, excluding keywords, caps, and qualified paths).
func xafIsGsSymP(low any) any {
	if (low == nil) {
		return nil
	} else {
		n := alLen(low)
		return ((n >= 2) &&
			(alAt(low, alWrap((n - 1))) == 35) &&
			(!(alAt(low, 0) == 58)) &&
			(!(alAt(low, 0) == 33)) &&
			(bytesFindByte(low, 0, 47) < 0))
	}
}

// Test whether a CST node is a valid auto-gensym symbol.
func xafIsGsNodeP(nd any) any {
	return alAnd(xafIsSymNode(nd), func() any { return xafIsGsSymP(alAt(nd, 2)) })
}

// Extract the parameter name from either a plain symbol or a typed `(name Type)` parameter.
func xafParamLhsSym(nd any) any {
	if alTruthy(xafIsSymNode(nd)) {
		return alAt(nd, 2)
	} else if (alEq(alAt(nd, 0), alSym("list")) &&
		pairp(alAt(nd, 1)) &&
		alTruthy(xafIsSymNode(xafItemNode(alHead(alAt(nd, 1)))))) {
		return alAt(xafItemNode(alHead(alAt(nd, 1))), 2)
	} else {
		return nil
	}
}

// Unwrap the template body of either `` `form `` or `(quasiquote form)`.
func xafQqInner(nd any) any {
	k := alAt(nd, 0)
	if (alEq(k, alSym("quote")) && alEqual(alAt(nd, 1), "`")) {
		return xafItemNode(alAt(nd, 2))
	} else if (alEq(k, alSym("list")) &&
		(xafListLen(alAt(nd, 1)) == 2) &&
		alEqual(xafListHeadLow(nd), "quasiquote")) {
		return xafItemNode(alHead(alTail(alAt(nd, 1))))
	} else {
		return nil
	}
}

// Unwrap the expression inside either `,expr` or `(unquote expr)`.
func xafUnqInner(nd any) any {
	k := alAt(nd, 0)
	if (alEq(k, alSym("quote")) && alEqual(alAt(nd, 1), ",")) {
		return xafItemNode(alAt(nd, 2))
	} else if (alEq(k, alSym("list")) &&
		(xafListLen(alAt(nd, 1)) == 2) &&
		alEqual(xafListHeadLow(nd), "unquote")) {
		return xafItemNode(alHead(alTail(alAt(nd, 1))))
	} else {
		return nil
	}
}

// Detect unquote-splicing forms (`,@x` or `(unquote-splicing x)`), which Tier 2 templates forbid.
func xafIsUnqSpliceP(nd any) any {
	k := alAt(nd, 0)
	return ((alEq(k, alSym("quote")) && alEqual(alAt(nd, 1), ",@")) ||
		(alEq(k, alSym("list")) && alEqual(xafListHeadLow(nd), "unquote-splicing")))
}

// Detect nested quasiquote forms, which Tier 2 template validation rejects.
func xafIsAnyQqP(nd any) any {
	k := alAt(nd, 0)
	return ((alEq(k, alSym("quote")) && alEqual(alAt(nd, 1), "`")) ||
		(alEq(k, alSym("list")) && alEqual(xafListHeadLow(nd), "quasiquote")))
}

// Sum AST node counts across a list of CST items for shrinkage gating.
func xafAstNodeCountItems(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		return xafAstNodeCountItems(alTail(items), alWrap((acc + xafAstNodeCount(xafItemNode(alHead(items))))))
	}
}

// Count total CST nodes in a subtree to ensure macro folds strictly reduce AST size.
func xafAstNodeCount(nd any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return 1
	} else if alEq(k, alSym("quote")) {
		return alWrap((1 + xafAstNodeCount(xafItemNode(alAt(nd, 2)))))
	} else if (alEq(k, alSym("list")) || alEq(k, alSym("vec"))) {
		return xafAstNodeCountItems(alAt(nd, 1), 1)
	} else if alEq(k, alSym("dot")) {
		return alWrap((xafAstNodeCountItems(alAt(nd, 1), 1) + xafAstNodeCount(xafItemNode(alAt(nd, 2)))))
	} else {
		return 1
	}
}

// Accumulate comment strings from a trivia list in source order.
func xafCstCmtsAppendTriv(triv any, acc any) any {
	if (triv == nil) {
		return acc
	} else {
		t0 := alHead(triv)
		return xafCstCmtsAppendTriv(
			alTail(triv),
			func() any { if alEq(alHead(t0), alSym("cmt")) { return alCons(alTail(t0), acc) }; return acc }(),
		)
	}
}

// Collect all comments attached to a CST item (leading trivia, inner node, and EOL).
func xafCstItemCmts(it any, acc any) any {
	a1 := xafCstCmtsAppendTriv(xafItemTriv(it), acc)
	a2 := xafCstNodeCmtsAcc(xafItemNode(it), a1)
	eol := xafItemEol(it)
	if (alLen(eol) > 0) {
		return alCons(eol, a2)
	} else {
		return a2
	}
}

// Collect all comments across a sequence of CST items in source order.
func xafCstItemsCmts(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		return xafCstItemsCmts(alTail(items), xafCstItemCmts(alHead(items), acc))
	}
}

// Recursively collect every comment inside a CST node to verify lossless preservation.
func xafCstNodeCmtsAcc(nd any, acc any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return acc
	} else if alEq(k, alSym("quote")) {
		return xafCstItemCmts(alAt(nd, 2), acc)
	} else if (alEq(k, alSym("list")) || alEq(k, alSym("vec"))) {
		return xafCstCmtsAppendTriv(alAt(nd, 2), xafCstItemsCmts(alAt(nd, 1), acc))
	} else if alEq(k, alSym("dot")) {
		return xafCstCmtsAppendTriv(
			alAt(nd, 3),
			xafCstItemCmts(alAt(nd, 2), xafCstItemsCmts(alAt(nd, 1), acc)),
		)
	} else {
		return acc
	}
}

// Fast-path check for whether a trivia list holds any `'cmt` entry so macro folding can skip comment-diffing when none exist.
func xafTrivHasCmtP(triv any) any {
	if (triv == nil) {
		return nil
	} else if alEq(alHead(alHead(triv)), alSym("cmt")) {
		return true
	} else {
		return xafTrivHasCmtP(alTail(triv))
	}
}

// Check whether a CST item carries leading, end-of-line, or nested comments so lossless folding can short-circuit on comment-free nodes.
func xafCstItemHasCmtsP(it any) any {
	return alOr(
		xafTrivHasCmtP(xafItemTriv(it)),
		func() any {
			return alOr((alLen(xafItemEol(it)) > 0), func() any { return xafCstHasCmtsP(xafItemNode(it)) })
		},
	)
}

// Return true on the first CST item in a list that contains any comment.
func xafCstItemsHasCmtsP(items any) any {
	if (items == nil) {
		return nil
	} else if alTruthy(xafCstItemHasCmtsP(alHead(items))) {
		return true
	} else {
		return xafCstItemsHasCmtsP(alTail(items))
	}
}

// Recursively detect whether any comment lives inside a CST node (quotes, lists, vectors, and dotted pairs).
func xafCstHasCmtsP(nd any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return nil
	} else if alEq(k, alSym("quote")) {
		return xafCstItemHasCmtsP(alAt(nd, 2))
	} else if (alEq(k, alSym("list")) || alEq(k, alSym("vec"))) {
		return alOr(xafTrivHasCmtP(alAt(nd, 2)), func() any { return xafCstItemsHasCmtsP(alAt(nd, 1)) })
	} else if alEq(k, alSym("dot")) {
		return alOr(
			xafTrivHasCmtP(alAt(nd, 3)),
			func() any {
				return alOr(xafCstItemHasCmtsP(alAt(nd, 2)), func() any { return xafCstItemsHasCmtsP(alAt(nd, 1)) })
			},
		)
	} else {
		return nil
	}
}

// Return the ordered list of all comment strings inside a CST node for equality checking.
func xafCstNodeCmts(nd any) any {
	return reverse(xafCstNodeCmtsAcc(nd, nil))
}

// Check whether a trait method declaration or an impl member definition in this file binds a name.
// This set only ever blocks a fold (a call to such a name resolves to the method, not to a macro);
// it is deliberately separate from `topdefs`, which `xaf-tmpl-sym-mod-unsafe-p` also reads to permit folds.
// local
func xafTimShadowedP(sym any, bound any) any {
	if ((sym == nil) || (bound == nil)) {
		return nil
	} else {
		m := alGet(bound, "__xaf_tim_defs__")
		return ((!(m == nil)) && (!(alGet(m, sym) == nil)))
	}
}

// Verify a core operator or target macro name is not shadowed by locals, top-level defs, or macros.
func xafCoreUnshadowedP(sym any, bound any, fctx any) any {
	topdefs := alAt(fctx, 2)
	mcnts := alAt(fctx, 3)
	return ((alGet(bound, sym) == nil) &&
		(alGet(topdefs, sym) == nil) &&
		(alGet(mcnts, sym) == nil) &&
		(!(alTruthy(xafTimShadowedP(sym, bound)))) &&
		(!(alTruthy(xafHasMacP(sym, bound)))))
}

// Whitelist side-effect-free pure operations safe to duplicate when collapsing repeated macro parameters.
func xafPureOpP(hn any) any {
	return (alEqual(hn, "+") ||
		alEqual(hn, "-") ||
		alEqual(hn, "*") ||
		alEqual(hn, "fx+") ||
		alEqual(hn, "fx-") ||
		alEqual(hn, "fx*") ||
		alEqual(hn, "f64+") ||
		alEqual(hn, "f64-") ||
		alEqual(hn, "f64*") ||
		alEqual(hn, "bitand") ||
		alEqual(hn, "bitor") ||
		alEqual(hn, "bitxor") ||
		alEqual(hn, "shl") ||
		alEqual(hn, "shr") ||
		alEqual(hn, "fxand") ||
		alEqual(hn, "fxor") ||
		alEqual(hn, "fxxor") ||
		alEqual(hn, "fxshl") ||
		alEqual(hn, "fxshr") ||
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
		alEqual(hn, "f64<=") ||
		alEqual(hn, "f64>=") ||
		alEqual(hn, "eq") ||
		alEqual(hn, "equal") ||
		alEqual(hn, "null") ||
		alEqual(hn, "not") ||
		alEqual(hn, "pairp") ||
		alEqual(hn, "symbolp") ||
		alEqual(hn, "stringp") ||
		alEqual(hn, "numberp") ||
		alEqual(hn, "vecp") ||
		alEqual(hn, "mapp") ||
		alEqual(hn, "cons") ||
		alEqual(hn, "list") ||
		alEqual(hn, "vec") ||
		alEqual(hn, "len") ||
		alEqual(hn, "cat") ||
		alEqual(hn, "str") ||
		alEqual(hn, "string-downcase") ||
		alEqual(hn, "string-upcase") ||
		alEqual(hn, "reverse") ||
		alEqual(hn, "append") ||
		alEqual(hn, "and") ||
		alEqual(hn, "or") ||
		alEqual(hn, "if"))
}

// Identify built-in core symbols and keywords that remain safe even in scopes with opaque imports.
func xafIsCoreSymP(s any) any {
	return alOr(
		alEqual(s, "t"),
		func() any {
			return alOr(
				alEqual(s, "nil"),
				func() any {
					return alOr(
						alEqual(s, "else"),
						func() any {
							return alOr(
								alEqual(s, "otherwise"),
								func() any {
									return alOr(
										alEqual(s, "_"),
										func() any {
											return alOr(
												((alLen(s) > 0) && (alAt(s, 0) == 58)),
												func() any {
													return alOr(
														xafThreadBadHeadP(s),
														func() any {
															return alOr(
																xafIsCoreFnP(s),
																func() any {
																	return alOr(
																		xafPureOpP(s),
																		func() any {
																			return (alEqual(s, "f64/") ||
																				alEqual(s, "bytes-concat") ||
																				alEqual(s, "bytes-find-byte") ||
																				alEqual(s, "string-find") ||
																				alEqual(s, "char-code-at") ||
																				alEqual(s, "read-file") ||
																				alEqual(s, "write-file") ||
																				alEqual(s, "map-keys") ||
																				alEqual(s, "map-len") ||
																				alEqual(s, "map-get") ||
																				alEqual(s, "map-has") ||
																				alEqual(s, "map-put") ||
																				alEqual(s, "map-del") ||
																				alEqual(s, "make-map") ||
																				alEqual(s, "vec-len") ||
																				alEqual(s, "vec-ref") ||
																				alEqual(s, "pvecp") ||
																				alEqual(s, "pvec-empty") ||
																				alEqual(s, "pvec-len") ||
																				alEqual(s, "pvec-ref") ||
																				alEqual(s, "pvec-set") ||
																				alEqual(s, "pvec-push") ||
																				alEqual(s, "i64") ||
																				alEqual(s, "f64") ||
																				alEqual(s, "num") ||
																				alEqual(s, "number") ||
																				alEqual(s, "bool") ||
																				alEqual(s, "any") ||
																				alEqual(s, "pvec") ||
																				alEqual(s, "f64-vec") ||
																				alEqual(s, "i64-vec") ||
																				alEqual(s, "f32-vec") ||
																				alEqual(s, "i32-vec") ||
																				alEqual(s, "u8-vec"))
																		},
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

// Reject template symbols that module qualification or opaque imports could rebind at expansion time.
func xafTmplSymModUnsafeP(sym any, fctx any) any {
	if ((fctx == nil) || (sym == nil)) {
		return nil
	} else {
		sl := xafFindLastSlash(sym, alWrap((alLen(sym) - 1)))
		if ((sl > 0) && (!(alEqual(sym, "/"))) && (!(alEqual(sym, "fx/"))) && (!(alEqual(sym, "f64/")))) {
			return alHas(alAt(fctx, 6), alSub(sym, 0, sl))
		} else {
			modLocals := alAt(fctx, 4)
			impSyms := alAt(fctx, 5)
			hasOpaque := alAt(fctx, 7)
			fileTopdefs := alAt(fctx, 8)
			return alOr(
				((!(modLocals == nil)) && alHas(modLocals, sym)),
				func() any {
					return alOr(
						alHas(impSyms, sym),
						func() any {
							return alAnd(
								hasOpaque,
								func() any {
									return ((!alTruthy(xafIsCoreSymP(sym))) && (!(alHas(fileTopdefs, sym))))
								},
							)
						},
					)
				},
			)
		}
	}
}

// Reject literal binders in templates or `when-let` that would shadow module-local or imported symbols.
func xafBinderModUnsafeP(v any, fctx any) any {
	if ((fctx == nil) || (v == nil)) {
		return nil
	} else {
		modLocals := alAt(fctx, 4)
		impSyms := alAt(fctx, 5)
		hasOpaque := alAt(fctx, 7)
		return alOr(
			hasOpaque,
			func() any {
				return (((!(modLocals == nil)) && alHas(modLocals, v)) || alHas(impSyms, v))
			},
		)
	}
}

// Check that all sub-patterns in a list avoid module-unsafe binder shadowing.
func xafPatBindersModOkItems(items any, fctx any) any {
	if (items == nil) {
		return true
	} else if alTruthy(xafPatBindersModOkP(xafItemNode(alHead(items)), fctx)) {
		return xafPatBindersModOkItems(alTail(items), fctx)
	} else {
		return nil
	}
}

// Verify a `match` pattern binds no symbol that collides with module-local or imported names.
func xafPatBindersModOkP(patNd any, fctx any) any {
	if (fctx == nil) {
		return true
	} else {
		k := alAt(patNd, 0)
		if alEq(k, alSym("atom")) {
			if alTruthy(xafIsSymNode(patNd)) {
				low := alAt(patNd, 2)
				if (alEqual(low, "_") ||
					alEqual(low, "nil") ||
					alEqual(low, "t") ||
					((alLen(low) > 0) && (alAt(low, 0) == 58))) {
					return true
				} else {
					return (!(alTruthy(xafBinderModUnsafeP(low, fctx))))
				}
			} else {
				return true
			}
		} else if alEq(k, alSym("quote")) {
			return true
		} else if alEq(k, alSym("vec")) {
			return xafPatBindersModOkItems(alAt(patNd, 1), fctx)
		} else if alEq(k, alSym("dot")) {
			return alAnd(
				xafPatBindersModOkItems(alAt(patNd, 1), fctx),
				func() any {
					return xafPatBindersModOkP(xafItemNode(alAt(patNd, 2)), fctx)
				},
			)
		} else if alEq(k, alSym("list")) {
			items := alAt(patNd, 1)
			if ((items == nil) || alEqual(xafSymLow(xafItemNode(alHead(items))), "quote")) {
				return true
			} else {
				return xafPatBindersModOkItems(alTail(items), fctx)
			}
		} else {
			return true
		}
	}
}

// Check that every argument item in a call is provably side-effect-free.
func xafExprPureItemsP(items any, bound any, fctx any) any {
	if (items == nil) {
		return true
	} else if alTruthy(xafExprPureP(xafItemNode(alHead(items)), bound, fctx)) {
		return xafExprPureItemsP(alTail(items), bound, fctx)
	} else {
		return nil
	}
}

// Determine if an expression is provably pure so duplicating it across repeated macro parameters preserves semantics.
func xafExprPureP(nd any, bound any, fctx any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return true
	} else if alEq(k, alSym("quote")) {
		return alEqual(alAt(nd, 1), "'")
	} else if alEq(k, alSym("vec")) {
		return true
	} else if alEq(k, alSym("list")) {
		items := alAt(nd, 1)
		if (items == nil) {
			return nil
		} else {
			hn := xafSymLow(xafItemNode(alHead(items)))
			if (hn == nil) {
				return nil
			} else if alEqual(hn, "quote") {
				return xafCoreUnshadowedP("quote", bound, fctx)
			} else if (alTruthy(xafPureOpP(hn)) &&
				alTruthy(xafCoreUnshadowedP(hn, bound, fctx)) &&
				(!(alTruthy(xafIsUserMacP(hn, bound))))) {
				return xafExprPureItemsP(alTail(items), bound, fctx)
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Add all pattern-bound variables across a list of sub-patterns to the lexical bound map.
func xafBindPatVarsItems(items any, bound any) any {
	if (items == nil) {
		return bound
	} else {
		return xafBindPatVarsItems(alTail(items), xafBindPatVars(xafItemNode(alHead(items)), bound))
	}
}

// Collect variables bound by a `match` pattern into the lexical scope map.
func xafBindPatVars(patNd any, bound any) any {
	k := alAt(patNd, 0)
	if alEq(k, alSym("atom")) {
		if alTruthy(xafIsSymNode(patNd)) {
			low := alAt(patNd, 2)
			if (alEqual(low, "_") || alEqual(low, "nil") || ((alLen(low) > 0) && (alAt(low, 0) == 58))) {
				return bound
			} else {
				return alPut(bound, low, true)
			}
		} else {
			return bound
		}
	} else if alEq(k, alSym("quote")) {
		return bound
	} else if alEq(k, alSym("vec")) {
		return xafBindPatVarsItems(alAt(patNd, 1), bound)
	} else if alEq(k, alSym("dot")) {
		return xafBindPatVars(xafItemNode(alAt(patNd, 2)), xafBindPatVarsItems(alAt(patNd, 1), bound))
	} else if alEq(k, alSym("list")) {
		items := alAt(patNd, 1)
		if (items == nil) {
			return bound
		} else {
			hn := xafSymLow(xafItemNode(alHead(items)))
			if alEqual(hn, "quote") {
				return bound
			} else {
				return xafBindPatVarsItems(alTail(items), bound)
			}
		}
	} else {
		return bound
	}
}

// Scope definition & macro harvesting for Tier 1 and Tier 2
// Extract the type or field name from either a plain symbol or parameterized `(Name T...)` header.
func xafTypeHdrName(nd any) any {
	if alTruthy(xafIsSymNode(nd)) {
		return alAt(nd, 2)
	} else if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
		return xafSymLow(xafItemNode(alHead(alAt(nd, 1))))
	} else {
		return nil
	}
}

// Resolve one generic header element to its type variable: bare `a` or constrained `(a Ord Show)`.
// Returns nil for `!`-prefixed effect variables and anything that is not a type variable.
// local
func xafTparamName(pn any) any {
	snd := func() any {
		if alTruthy(xafIsSymNode(pn)) {
			return pn
		} else if (alEq(alAt(pn, 0), alSym("list")) && pairp(alAt(pn, 1))) {
			h := xafItemNode(alHead(alAt(pn, 1)))
			if alTruthy(xafIsSymNode(h)) {
				return h
			} else {
				return nil
			}
		} else {
			return nil
		}
	}()
	if (snd == nil) {
		return nil
	} else {
		s := alAt(snd, 2)
		if ((alLen(s) > 0) && (!(alAt(s, 0) == 33))) {
			return s
		} else {
			return nil
		}
	}
}

// Collect value type parameter names from a header list, skipping `!`-prefixed effect variables.
func xafBindTparamsMap(pitems any, bmap any) any {
	if (pitems == nil) {
		return bmap
	} else {
		nm := xafTparamName(xafItemNode(alHead(pitems)))
		if (nm == nil) {
			return xafBindTparamsMap(alTail(pitems), bmap)
		} else {
			return xafBindTparamsMap(alTail(pitems), alPut(bmap, nm, true))
		}
	}
}

// Collect generic value type parameter names from a parameterized `def`/`struct`/`data` header (excluding `!e` effect vars).
func xafTypeHdrTparams(nd any) any {
	if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1)) && pairp(alTail(alAt(nd, 1)))) {
		return xafBindTparamsMap(alTail(alAt(nd, 1)), map[any]any{})
	} else {
		return map[any]any{}
	}
}

// Recognize built-in, `!Type`, compound, or type-parameter annotations in struct field specs.
func xafIsBuiltinTypeNodeP(nd any, tparams any) any {
	if alEq(alAt(nd, 0), alSym("list")) {
		return true
	} else if alTruthy(xafIsSymNode(nd)) {
		s := alAt(nd, 2)
		return (alHas(tparams, s) ||
			((alLen(s) > 1) && (alAt(s, 0) == 33)) ||
			alEqual(s, "int") ||
			alEqual(s, "i64") ||
			alEqual(s, "f64") ||
			alEqual(s, "num") ||
			alEqual(s, "number") ||
			alEqual(s, "str") ||
			alEqual(s, "string") ||
			alEqual(s, "bool") ||
			alEqual(s, "any") ||
			alEqual(s, "list") ||
			alEqual(s, "vec") ||
			alEqual(s, "pvec") ||
			alEqual(s, "map") ||
			alEqual(s, "pair") ||
			alEqual(s, "tuple") ||
			alEqual(s, "future") ||
			alEqual(s, "f64-vec") ||
			alEqual(s, "i64-vec") ||
			alEqual(s, "f32-vec") ||
			alEqual(s, "i32-vec") ||
			alEqual(s, "u8-vec") ||
			alEqual(s, "bytes") ||
			alEqual(s, "chan") ||
			alEqual(s, "pid") ||
			alEqual(s, "symbol") ||
			alEqual(s, "sym") ||
			alEqual(s, "fn"))
	} else {
		return nil
	}
}

// Register generated `struct-field` accessor and `struct-with-field` updater names in topdefs.
func xafAddStructField(sname any, fn any, topdefs any) any {
	if (fn == nil) {
		return topdefs
	} else {
		return alPut(alPut(topdefs, alCat(sname, "-", fn), true), alCat(sname, "-with-", fn), true)
	}
}

// Register field accessors/updaters for every field spec in a `struct` definition.
func xafAddStructTopdefs(sname any, fields any, topdefs any) any {
	if (fields == nil) {
		return topdefs
	} else {
		fnd := xafItemNode(alHead(fields))
		fn := xafTypeHdrName(fnd)
		return xafAddStructTopdefs(sname, alTail(fields), xafAddStructField(sname, fn, topdefs))
	}
}

// Register constructor, predicate, and field helpers generated by a `struct`/`defstruct` form.
func xafAddStructFormDefs(sn any, hdrNd any, r2 any, topdefs any) any {
	t1 := alPut(alPut(alPut(topdefs, sn, true), alCat("make-", sn), true), alCat(sn, "-p"), true)
	if (r2 == nil) {
		return t1
	} else if ((alTail(r2) == nil) && alEq(alAt(xafItemNode(alHead(r2)), 0), alSym("list"))) {
		f0its := alAt(xafItemNode(alHead(r2)), 1)
		if (f0its == nil) {
			return t1
		} else if alEq(alAt(xafItemNode(alHead(f0its)), 0), alSym("list")) {
			return xafAddStructTopdefs(sn, f0its, t1)
		} else if (!(xafListLen(f0its) == 2)) {
			return xafAddStructTopdefs(sn, f0its, t1)
		} else {
			tparams := xafTypeHdrTparams(hdrNd)
			a0 := xafSymLow(xafItemNode(alHead(f0its)))
			bNd := xafItemNode(alHead(alTail(f0its)))
			t2 := xafAddStructField(sn, a0, t1)
			if alTruthy(xafIsBuiltinTypeNodeP(bNd, tparams)) {
				return t2
			} else {
				return xafAddStructField(sn, xafSymLow(bNd), t2)
			}
		}
	} else {
		return xafAddStructTopdefs(sn, r2, t1)
	}
}

// Register field accessor names generated for an ADT variant's payload fields.
func xafAddDataVarFields(vname any, fspecs any, topdefs any) any {
	if (fspecs == nil) {
		return topdefs
	} else {
		fnd := xafItemNode(alHead(fspecs))
		fn := xafTypeHdrName(fnd)
		return xafAddDataVarFields(
			vname,
			alTail(fspecs),
			func() any { if (fn == nil) { return topdefs }; return alPut(topdefs, alCat(vname, "-", fn), true) }(),
		)
	}
}

// Register constructors, predicates, and field accessors for every variant of a `data` definition.
func xafAddDataTopdefs(vars any, topdefs any) any {
	if (vars == nil) {
		return topdefs
	} else {
		vnd := xafItemNode(alHead(vars))
		vn := xafTypeHdrName(vnd)
		if (vn == nil) {
			return xafAddDataTopdefs(alTail(vars), topdefs)
		} else {
			t1 := alPut(alPut(topdefs, vn, true), alCat(vn, "-p"), true)
			t2 := func() any { if (alEq(alAt(vnd, 0), alSym("list")) && pairp(alTail(alAt(vnd, 1)))) { return xafAddDataVarFields(vn, alTail(alAt(vnd, 1)), t1) }; return t1 }()
			return xafAddDataTopdefs(alTail(vars), t2)
		}
	}
}

// Harvest all top-level/module value definitions and macro occurrence counts for shadowing checks.
func xafCollectScopeDefs(items any, topdefs any, mcnts any) (any, any) {
	if (items == nil) {
		return topdefs, mcnts
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "defmacro") && pairp(alTail(xs))) {
				mn := xafSymLow(xafItemNode(alHead(alTail(xs))))
				if (mn == nil) {
					return xafCollectScopeDefs(alTail(items), topdefs, mcnts)
				} else {
					return xafCollectScopeDefs(
						alTail(items),
						topdefs,
						alPut(mcnts, mn, alWrap((alMapGetOr(mcnts, mn, 0) + 1))),
					)
				}
			} else if (alTruthy(xafDefunHeadP(hn)) && pairp(alTail(xs))) {
				fn := xafTypeHdrName(xafItemNode(alHead(alTail(xs))))
				return xafCollectScopeDefs(
					alTail(items),
					func() any { if (fn == nil) { return topdefs }; return alPut(topdefs, fn, true) }(),
					mcnts,
				)
			} else if (alEqual(hn, "defvar") && pairp(alTail(xs))) {
				fn := xafSymLow(xafItemNode(alHead(alTail(xs))))
				return xafCollectScopeDefs(
					alTail(items),
					func() any { if (fn == nil) { return topdefs }; return alPut(topdefs, fn, true) }(),
					mcnts,
				)
			} else if ((alEqual(hn, "struct") || alEqual(hn, "defstruct")) && pairp(alTail(xs))) {
				hdrNd := xafItemNode(alHead(alTail(xs)))
				sn := xafTypeHdrName(hdrNd)
				t2 := func() any { if (sn == nil) { return topdefs }; return xafAddStructFormDefs(sn, hdrNd, alTail(alTail(xs)), topdefs) }()
				return xafCollectScopeDefs(alTail(items), t2, mcnts)
			} else if (alEqual(hn, "data") && pairp(alTail(xs))) {
				dn := xafTypeHdrName(xafItemNode(alHead(alTail(xs))))
				t1 := func() any { if (dn == nil) { return topdefs }; return alPut(alPut(topdefs, dn, true), alCat(dn, "-p"), true) }()
				t2 := xafAddDataTopdefs(alTail(alTail(xs)), t1)
				return xafCollectScopeDefs(alTail(items), t2, mcnts)
			} else if (alEqual(hn, "type") && pairp(alTail(xs))) {
				tn := xafTypeHdrName(xafItemNode(alHead(alTail(xs))))
				return xafCollectScopeDefs(
					alTail(items),
					func() any { if (tn == nil) { return topdefs }; return alPut(topdefs, tn, true) }(),
					mcnts,
				)
			} else {
				return xafCollectScopeDefs(alTail(items), topdefs, mcnts)
			}
		} else {
			return xafCollectScopeDefs(alTail(items), topdefs, mcnts)
		}
	}
}

// Insert a list of string keys into a HAMT map with value `t`.
func xafPutStrList(ks XafStrList, m XafStrSet) XafStrSet {
	if (ks == nil) {
		return m
	} else {
		return xafPutStrList(alTail(ks), alPut(m, alHead(ks), true))
	}
}

// Return the canonical list of macro names exported by standard `lib/macros.aln`.
func xafMacrosExportsList() XafStrList {
	return []any{
		"when",
		"unless",
		"if-let",
		"when-let",
		"->",
		"doto",
		"let-ok",
		"cond-let",
		"some->",
		"as->",
		"cond->",
		"and-let*",
		"let-result",
		"let-some",
		"newtype",
		"do-with",
	}
}

// Validate a module alias or `:only` symbol name (non-keyword, non-cap, unqualified).
func xafValidAliasSymP(low any) any {
	return ((!(low == nil)) &&
		(alLen(low) > 0) &&
		(!(alAt(low, 0) == 58)) &&
		(!(alAt(low, 0) == 33)) &&
		(bytesFindByte(low, 0, 47) < 0))
}

// Parse the symbol list following `:only` in an `(import ...)` form.
func xafParseOnlySyms(items any, acc any, ks any) (any, any, any) {
	if (items == nil) {
		return true, acc, reverse(ks)
	} else {
		s := xafSymLow(xafItemNode(alHead(items)))
		if ((!(s == nil)) && alTruthy(xafValidAliasSymP(s))) {
			return xafParseOnlySyms(alTail(items), alPut(acc, s, true), alCons(s, ks))
		} else {
			return nil, nil, nil
		}
	}
}

// Parse `:as` and `:only` options on an `(import ...)` form, failing closed on unknown options.
func xafParseMacrosImpOpts(opts any, alias any, onlymap any, onlykeys any, hasOnly any) (any, any, any, any, any) {
	if (opts == nil) {
		return true, alias, onlymap, onlykeys, hasOnly
	} else {
		kw := xafSymLow(xafItemNode(alHead(opts)))
		if alEqual(kw, ":as") {
			if ((!(alias == nil)) || (alTail(opts) == nil)) {
				return nil, nil, nil, nil, nil
			} else {
				al := xafSymLow(xafItemNode(alHead(alTail(opts))))
				if (!alTruthy(xafValidAliasSymP(al))) {
					return nil, nil, nil, nil, nil
				} else {
					return xafParseMacrosImpOpts(alTail(alTail(opts)), al, onlymap, onlykeys, hasOnly)
				}
			}
		} else if alEqual(kw, ":only") {
			if (alTruthy(hasOnly) || (alTail(opts) == nil)) {
				return nil, nil, nil, nil, nil
			} else {
				ond := xafItemNode(alHead(alTail(opts)))
				if (!(alEq(alAt(ond, 0), alSym("list")))) {
					return nil, nil, nil, nil, nil
				} else {
					ok, om, oks := xafParseOnlySyms(alAt(ond, 1), map[any]any{}, nil)
					if (ok == nil) {
						return nil, nil, nil, nil, nil
					} else {
						return xafParseMacrosImpOpts(alTail(alTail(opts)), alias, om, oks, true)
					}
				}
			}
		} else {
			return nil, nil, nil, nil, nil
		}
	}
}

// Extract the `:as` alias symbol from an import option list, if present.
func xafFindImpAlias(opts any) any {
	if (opts == nil) {
		return nil
	} else {
		kw := xafSymLow(xafItemNode(alHead(opts)))
		if (alEqual(kw, ":as") && pairp(alTail(opts))) {
			return xafSymLow(xafItemNode(alHead(alTail(opts))))
		} else {
			return xafFindImpAlias(alTail(opts))
		}
	}
}

// Detect module alias collisions across imports so Tier 1 folding never emits an ambiguous prefix.
func xafCollectAliasConflicts(items any, mmods any, amap any) any {
	if (items == nil) {
		return amap
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "import") && pairp(alTail(xs))) {
				modn := xafSymLow(xafItemNode(alHead(alTail(xs))))
				if (modn == nil) {
					return xafCollectAliasConflicts(alTail(items), mmods, amap)
				} else {
					al0 := xafFindImpAlias(alTail(alTail(xs)))
					al := func() any { if (al0 == nil) { return modn }; return al0 }()
					prev := alGet(amap, al)
					val := func() any {
						if (alHas(mmods, al) && (!(alEqual(al, modn)))) {
							return "__conflict__"
						} else if ((!(prev == nil)) && (!(alEqual(prev, modn)))) {
							return "__conflict__"
						} else {
							return modn
						}
					}()
					return xafCollectAliasConflicts(alTail(items), mmods, alPut(amap, al, val))
				}
			} else {
				return xafCollectAliasConflicts(alTail(items), mmods, amap)
			}
		} else {
			return xafCollectAliasConflicts(alTail(items), mmods, amap)
		}
	}
}

// Activate a Tier 1 macro (`when`/`unless`/`when-let`/`if-let`) in the fold table unless shadowed or filtered.
func xafT1PutIfAllowed(t1Map XafStrMap, cname string, pfx string, onlymap any, hasOnly any, impSyms XafStrSet, alias any) XafStrMap {
	if (alHas(t1Map, cname) ||
		((alias == nil) && alHas(impSyms, cname)) ||
		(alTruthy(hasOnly) && (alGet(onlymap, cname) == nil))) {
		return t1Map
	} else {
		return alPut(t1Map, cname, alCat(pfx, cname))
	}
}

// Update the fold context in source order upon encountering an `(import ...)` form.
func xafApplyImportToFctx(nd any, fctx any, mmods any, modExports any, aconf any) any {
	if ((fctx == nil) || (!(alEq(alAt(nd, 0), alSym("list"))))) {
		return fctx
	} else {
		xs := alAt(nd, 1)
		if ((xs == nil) ||
			(alTail(xs) == nil) ||
			(!(alEqual(xafSymLow(xafItemNode(alHead(xs))), "import")))) {
			return fctx
		} else {
			t1Map := alAt(fctx, 0)
			t2List := alAt(fctx, 1)
			topdefs := alAt(fctx, 2)
			mcnts := alAt(fctx, 3)
			modLocals := alAt(fctx, 4)
			impSyms := alAt(fctx, 5)
			impAliases := alAt(fctx, 6)
			hasOpaque := alAt(fctx, 7)
			fileTopdefs := alAt(fctx, 8)
			modn := xafSymLow(xafItemNode(alHead(alTail(xs))))
			if (modn == nil) {
				return []any{t1Map, t2List, topdefs, mcnts, modLocals, impSyms, impAliases, true, fileTopdefs}
			} else {
				ok, alias, onlymap, onlykeys, hasOnly := xafParseMacrosImpOpts(alTail(alTail(xs)), nil, nil, nil, nil)
				if (ok == nil) {
					al0 := xafFindImpAlias(alTail(alTail(xs)))
					aliases2 := func() any { if (al0 == nil) { return impAliases }; return alPut(impAliases, al0, true) }()
					return []any{t1Map, t2List, topdefs, mcnts, modLocals, impSyms, aliases2, true, fileTopdefs}
				} else {
					aliases2 := func() any { if (alias == nil) { return impAliases }; return alPut(impAliases, alias, true) }()
					isLocalMod := alHas(modExports, modn)
					isStdMacros := (alEqual(modn, "macros") && (!(alHas(mmods, "macros"))) && (!alTruthy(isLocalMod)))
					t1New := func() any {
						if (alTruthy(isStdMacros) && ((alias == nil) || alEqual(alGet(aconf, alias), "macros"))) {
							pfx := func() any { if (alias == nil) { return "" }; return alCat(alias, "/") }()
							m1 := xafT1PutIfAllowed(t1Map, "when", pfx, onlymap, hasOnly, impSyms, alias)
							m2 := xafT1PutIfAllowed(m1, "unless", pfx, onlymap, hasOnly, impSyms, alias)
							m3 := xafT1PutIfAllowed(m2, "when-let", pfx, onlymap, hasOnly, impSyms, alias)
							m4 := xafT1PutIfAllowed(m3, "if-let", pfx, onlymap, hasOnly, impSyms, alias)
							return m4
						} else {
							return t1Map
						}
					}()
					if (!(alias == nil)) {
						return []any{t1New, t2List, topdefs, mcnts, modLocals, impSyms, aliases2, hasOpaque, fileTopdefs}
					} else if alTruthy(hasOnly) {
						return []any{
							t1New,
							t2List,
							topdefs,
							mcnts,
							modLocals,
							xafPutStrList(onlykeys, impSyms),
							aliases2,
							hasOpaque,
							fileTopdefs,
						}
					} else if alTruthy(isLocalMod) {
						return []any{
							t1New,
							t2List,
							topdefs,
							mcnts,
							modLocals,
							xafPutStrList(alGet(modExports, modn), impSyms),
							aliases2,
							hasOpaque,
							fileTopdefs,
						}
					} else if alTruthy(isStdMacros) {
						return []any{
							t1New,
							t2List,
							topdefs,
							mcnts,
							modLocals,
							xafPutStrList(xafMacrosExportsList(), impSyms),
							aliases2,
							hasOpaque,
							fileTopdefs,
						}
					} else {
						return []any{t1New, t2List, topdefs, mcnts, modLocals, impSyms, aliases2, true, fileTopdefs}
					}
				}
			}
		}
	}
}

// Check whether a head symbol matches any currently active Tier 1 macro name (bare or aliased).
func xafT1UsesNameP(t1Map XafStrMap, nm string) bool {
	return (alEqual(alGet(t1Map, "when"), nm) ||
		alEqual(alGet(t1Map, "unless"), nm) ||
		alEqual(alGet(t1Map, "when-let"), nm) ||
		alEqual(alGet(t1Map, "if-let"), nm))
}

// Test whether a list head is an active Tier 1 macro in the current lexical scope.
func xafIsT1ActiveHeadP(hn any, bound any) any {
	fctx := alGet(bound, "__xaf_fold_ctx__")
	if ((fctx == nil) || (hn == nil)) {
		return nil
	} else {
		return xafT1UsesNameP(alAt(fctx, 0), hn)
	}
}

// Resolve the emitted name for a Tier 1 macro if imported and unshadowed in the current scope.
func xafT1Target(cname any, bound any, fctx any) any {
	target := alGet(alAt(fctx, 0), cname)
	if (target == nil) {
		return nil
	} else if alTruthy(xafCoreUnshadowedP(target, bound, fctx)) {
		return target
	} else {
		return nil
	}
}

// Tier 2 harvesting: validate pure quasiquote template macros
// Check string membership in a list (used for gensym scope tracking).
func xafListMemStr(xs XafStrList, s string) bool {
	return xafAnyP(
		xs,
		func(x any) any {
			return alEqual(x, s)
		},
	)
}

// Reject special forms, contracts, and proof directives as Tier 2 foldable macro names.
func xafT2ReservedNameP(nm any) any {
	return alOr(
		xafThreadBadHeadP(nm),
		func() any {
			return (alEqual(nm, "requires") ||
				alEqual(nm, "ensures") ||
				alEqual(nm, "decreases") ||
				alEqual(nm, "invariant") ||
				alEqual(nm, "law") ||
				alEqual(nm, "bidi-law") ||
				alEqual(nm, "verify-theorem") ||
				alEqual(nm, "nil") ||
				alEqual(nm, "t"))
		},
	)
}

// Validate a Tier 2 macro's parameter list (unique plain binders, no `&rest` or `#` suffix).
func xafT2ParseParams(pitems any, seen any, acc any) (any, any, any) {
	if (pitems == nil) {
		if (acc == nil) {
			return nil, nil, nil
		} else {
			return true, reverse(acc), seen
		}
	} else {
		pnd := xafItemNode(alHead(pitems))
		if (!alTruthy(xafIsSymNode(pnd))) {
			return nil, nil, nil
		} else {
			low := alAt(pnd, 2)
			if ((!alTruthy(xafValidMacroBinderP(low))) ||
				alTruthy(xafHasTrailingHashP(low)) ||
				alHas(seen, low)) {
				return nil, nil, nil
			} else {
				return xafT2ParseParams(alTail(pitems), alPut(seen, low, true), alCons(low, acc))
			}
		}
	}
}

// Check that all items inside a quoted list literal in a template contain no unquotes or `#` symbols.
func xafT2QuoteLiteralOkItems(items [][]any) bool {
	return xafAllP(
		items,
		func(it any) any {
			return xafT2QuoteLiteralOkP(xafItemNode(it))
		},
	)
}

// Verify a quoted datum inside a Tier 2 template is a pure constant without unquotes or gensym suffixes.
func xafT2QuoteLiteralOkP(nd any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return (!alTruthy(xafHasTrailingHashNodeP(nd)))
	} else if alEq(k, alSym("quote")) {
		return alAnd(
			alEqual(alAt(nd, 1), "'"),
			func() any {
				return xafT2QuoteLiteralOkP(xafItemNode(alAt(nd, 2)))
			},
		)
	} else if alEq(k, alSym("list")) {
		return alAnd(
			(!alTruthy(xafIsUnqSpliceP(nd))),
			func() any {
				return alAnd(
					(!alTruthy(xafIsAnyQqP(nd))),
					func() any {
						return alAnd((xafUnqInner(nd) == nil), func() any { return xafT2QuoteLiteralOkItems(alAt(nd, 1)) })
					},
				)
			},
		)
	} else {
		return nil
	}
}

// Validate `let`/`let*` bindings in a Tier 2 template, tracking in-scope auto-gensyms and module safety.
func xafT2ValidateLetBnds(bitems any, pset any, gsScope any, seqP any, used any, seenLhs any, newGs any, fctx any) (any, any, any) {
	if (bitems == nil) {
		return true, used, func() any { if alTruthy(seqP) { return gsScope }; return xafAppend(newGs, gsScope) }()
	} else {
		bnd := xafItemNode(alHead(bitems))
		if ((!(alEq(alAt(bnd, 0), alSym("list")))) || (!(xafListLen(alAt(bnd, 1)) == 2))) {
			return nil, nil, nil
		} else {
			lhs := xafItemNode(alHead(alAt(bnd, 1)))
			rhs := xafItemNode(alHead(alTail(alAt(bnd, 1))))
			ok1, u1 := xafT2ValidateTmpl(rhs, pset, gsScope, used, fctx)
			if (ok1 == nil) {
				return nil, nil, nil
			} else if alTruthy(xafIsGsNodeP(lhs)) {
				gs := alAt(lhs, 2)
				if (alTruthy(xafListMemStr(gsScope, gs)) || alTruthy(xafListMemStr(seenLhs, gs))) {
					return nil, nil, nil
				} else {
					return xafT2ValidateLetBnds(
						alTail(bitems),
						pset,
						func() any { if alTruthy(seqP) { return alCons(gs, gsScope) }; return gsScope }(),
						seqP,
						u1,
						alCons(gs, seenLhs),
						alCons(gs, newGs),
						fctx,
					)
				}
			} else {
				ok2, u2 := xafT2ValidateBinderNode(lhs, pset, gsScope, u1, fctx)
				if (ok2 == nil) {
					return nil, nil, nil
				} else {
					return xafT2ValidateLetBnds(alTail(bitems), pset, gsScope, seqP, u2, seenLhs, newGs, fctx)
				}
			}
		}
	}
}

// Verify that a list of CST items inside a Tier-2 static type position is static and module-safe.
func xafT2StaticTypeItemsOkP(items any, fctx any) any {
	if (items == nil) {
		return true
	} else if alTruthy(xafT2StaticTypeOkP(xafItemNode(alHead(items)), fctx)) {
		return xafT2StaticTypeItemsOkP(alTail(items), fctx)
	} else {
		return nil
	}
}

// Verify that a Tier-2 template static type CST node (lambda return type or typed binder annotation)
// is purely static (no `,`, `,@`, `` ` ``, `'`, `(quote ...)`, or `x#`) and has no module-unsafe symbols.
func xafT2StaticTypeOkP(nd any, fctx any) any {
	if (!(xafUnqInner(nd) == nil)) {
		return nil
	} else if alTruthy(xafIsUnqSpliceP(nd)) {
		return nil
	} else if alTruthy(xafIsAnyQqP(nd)) {
		return nil
	} else if alTruthy(xafHasTrailingHashNodeP(nd)) {
		return nil
	} else if alEq(alAt(nd, 0), alSym("quote")) {
		return nil
	} else if alEq(alAt(nd, 0), alSym("atom")) {
		if alTruthy(xafIsSymNode(nd)) {
			return (!(alTruthy(xafTmplSymModUnsafeP(alAt(nd, 2), fctx))))
		} else {
			return true
		}
	} else if alEq(alAt(nd, 0), alSym("list")) {
		if alEqual(xafListHeadLow(nd), "quote") {
			return nil
		} else {
			return xafT2StaticTypeItemsOkP(alAt(nd, 1), fctx)
		}
	} else if alEq(alAt(nd, 0), alSym("vec")) {
		return xafT2StaticTypeItemsOkP(alAt(nd, 1), fctx)
	} else if alEq(alAt(nd, 0), alSym("dot")) {
		return alAnd(
			xafT2StaticTypeItemsOkP(alAt(nd, 1), fctx),
			func() any {
				return xafT2StaticTypeOkP(xafItemNode(alAt(nd, 2)), fctx)
			},
		)
	} else {
		return nil
	}
}

// Validate a non-gensym, non-&rest Tier-2 binder (unquoted param, plain sym, or typed `(var Type)` with static type).
// local
func xafT2ValidateBinderNode(nd any, pset any, gsScope any, used any, fctx any) any {
	if (!(xafUnqInner(nd) == nil)) {
		return xafT2ValidateTmpl(nd, pset, gsScope, used, fctx)
	} else if alTruthy(xafIsSymNode(nd)) {
		bnm := alAt(nd, 2)
		if (alTruthy(xafValidMacroBinderP(bnm)) &&
			(!alTruthy(xafHasTrailingHashP(bnm))) &&
			(!(alTruthy(xafBinderModUnsafeP(bnm, fctx)))) &&
			(!(alTruthy(xafTmplSymModUnsafeP(bnm, fctx))))) {
			return alValues(true, used)
		} else {
			return alValues(nil, nil)
		}
	} else if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1)) && pairp(alTail(alAt(nd, 1)))) {
		v0 := xafItemNode(alHead(alAt(nd, 1)))
		if (!alTruthy(xafIsSymNode(v0))) {
			return alValues(nil, nil)
		} else {
			bnm := alAt(v0, 2)
			if (alTruthy(xafValidMacroBinderP(bnm)) &&
				(!alTruthy(xafHasTrailingHashP(bnm))) &&
				(!(alTruthy(xafBinderModUnsafeP(bnm, fctx)))) &&
				(!(alTruthy(xafTmplSymModUnsafeP(bnm, fctx)))) &&
				alTruthy(xafT2StaticTypeItemsOkP(alTail(alAt(nd, 1)), fctx))) {
				return alValues(true, used)
			} else {
				return alValues(nil, nil)
			}
		}
	} else {
		return alValues(nil, nil)
	}
}

// Validate `lambda`/`bind` parameter lists in a Tier 2 template for unique gensyms, static typed binders, and trailing `&rest`.
func xafT2ValidateSymBinders(vitems any, pset any, gsScope any, used any, seenLhs any, newGs any, fctx any, allowRest any) (any, any, any) {
	if (vitems == nil) {
		return true, used, xafAppend(newGs, gsScope)
	} else {
		vnd := xafItemNode(alHead(vitems))
		if (alTruthy(xafIsSymNode(vnd)) && alEqual(alAt(vnd, 2), "&rest")) {
			if (alTruthy(allowRest) && pairp(alTail(vitems)) && (alTail(alTail(vitems)) == nil)) {
				return xafT2ValidateSymBinders(alTail(vitems), pset, gsScope, used, seenLhs, newGs, fctx, nil)
			} else {
				return nil, nil, nil
			}
		} else if alTruthy(xafIsGsNodeP(vnd)) {
			gs := alAt(vnd, 2)
			if (alTruthy(xafListMemStr(gsScope, gs)) || alTruthy(xafListMemStr(seenLhs, gs))) {
				return nil, nil, nil
			} else {
				return xafT2ValidateSymBinders(
					alTail(vitems),
					pset,
					gsScope,
					used,
					alCons(gs, seenLhs),
					alCons(gs, newGs),
					fctx,
					allowRest,
				)
			}
		} else {
			ok1, u1 := xafT2ValidateBinderNode(vnd, pset, gsScope, used, fctx)
			if (ok1 == nil) {
				return nil, nil, nil
			} else {
				return xafT2ValidateSymBinders(alTail(vitems), pset, gsScope, u1, seenLhs, newGs, fctx, allowRest)
			}
		}
	}
}

// Validate `case` clauses in a Tier 2 template, allowing constant tags or unquoted parameter tags.
func xafT2ValidateCaseCls(cls any, pset any, gsScope any, used any, fctx any) (any, any) {
	if (cls == nil) {
		return true, used
	} else {
		cnd := xafItemNode(alHead(cls))
		if ((!(alEq(alAt(cnd, 0), alSym("list")))) || (alAt(cnd, 1) == nil)) {
			return nil, nil
		} else {
			tag := xafItemNode(alHead(alAt(cnd, 1)))
			body := alTail(alAt(cnd, 1))
			if (!(xafUnqInner(tag) == nil)) {
				okt, ut := xafT2ValidateTmpl(tag, pset, gsScope, used, fctx)
				if (okt == nil) {
					return nil, nil
				} else {
					okb, ub := xafT2ValidateItems(body, pset, gsScope, ut, fctx)
					if (okb == nil) {
						return nil, nil
					} else {
						return xafT2ValidateCaseCls(alTail(cls), pset, gsScope, ub, fctx)
					}
				}
			} else if (!alTruthy(xafT2QuoteLiteralOkP(tag))) {
				return nil, nil
			} else {
				okb, ub := xafT2ValidateItems(body, pset, gsScope, used, fctx)
				if (okb == nil) {
					return nil, nil
				} else {
					return xafT2ValidateCaseCls(alTail(cls), pset, gsScope, ub, fctx)
				}
			}
		}
	}
}

// Validate `match`/`recv-match` clauses in a Tier 2 template, checking pattern binder safety.
func xafT2ValidateMatchCls(cls any, pset any, gsScope any, used any, fctx any, isRecv any) (any, any) {
	if (cls == nil) {
		return true, used
	} else {
		cnd := xafItemNode(alHead(cls))
		if ((!(alEq(alAt(cnd, 0), alSym("list")))) ||
			(alAt(cnd, 1) == nil) ||
			(alTail(alAt(cnd, 1)) == nil)) {
			return nil, nil
		} else {
			pat := xafItemNode(alHead(alAt(cnd, 1)))
			rest := alTail(alAt(cnd, 1))
			isAfter := alAnd(
				isRecv,
				func() any {
					return (alEq(alAt(pat, 0), alSym("list")) &&
						pairp(alAt(pat, 1)) &&
						alEqual(xafSymLow(xafItemNode(alHead(alAt(pat, 1)))), ":after"))
				},
			)
			if ((!alTruthy(isAfter)) && (!(alTruthy(xafPatBindersModOkP(pat, fctx))))) {
				return nil, nil
			} else {
				okp, up := xafT2ValidateTmpl(pat, pset, gsScope, used, fctx)
				if (okp == nil) {
					return nil, nil
				} else {
					okb, ub := xafT2ValidateItems(rest, pset, gsScope, up, fctx)
					if (okb == nil) {
						return nil, nil
					} else {
						return xafT2ValidateMatchCls(alTail(cls), pset, gsScope, ub, fctx, isRecv)
					}
				}
			}
		}
	}
}

// Validate every item in a Tier 2 template list and accumulate which macro parameters are referenced.
func xafT2ValidateItems(items any, pset any, gsScope any, used any, fctx any) (any, any) {
	if (items == nil) {
		return true, used
	} else {
		ok1, u1 := xafT2ValidateTmpl(xafItemNode(alHead(items)), pset, gsScope, used, fctx)
		if (ok1 == nil) {
			return nil, nil
		} else {
			return xafT2ValidateItems(alTail(items), pset, gsScope, u1, fctx)
		}
	}
}

// Certify that a quasiquoted `defmacro` body is a pure, hygienic Tier 2 template safe for anti-unification.
func xafT2ValidateTmpl(nd any, pset any, gsScope any, used any, fctx any) any {
	if (alTruthy(xafIsUnqSpliceP(nd)) || alTruthy(xafIsAnyQqP(nd))) {
		return alValues(nil, nil)
	} else if (!(xafUnqInner(nd) == nil)) {
		u := xafUnqInner(nd)
		if (alTruthy(xafIsSymNode(u)) && alHas(pset, alAt(u, 2))) {
			return alValues(true, alPut(used, alAt(u, 2), true))
		} else {
			return alValues(nil, nil)
		}
	} else {
		k := alAt(nd, 0)
		if alEq(k, alSym("atom")) {
			if alTruthy(xafIsGsNodeP(nd)) {
				if alTruthy(xafListMemStr(gsScope, alAt(nd, 2))) {
					return alValues(true, used)
				} else {
					return alValues(nil, nil)
				}
			} else if alTruthy(xafHasTrailingHashNodeP(nd)) {
				return alValues(nil, nil)
			} else if (alTruthy(xafIsSymNode(nd)) && alTruthy(xafTmplSymModUnsafeP(alAt(nd, 2), fctx))) {
				return alValues(nil, nil)
			} else {
				return alValues(true, used)
			}
		} else if alEq(k, alSym("quote")) {
			if (alEqual(alAt(nd, 1), "'") && alTruthy(xafT2QuoteLiteralOkP(xafItemNode(alAt(nd, 2))))) {
				return alValues(true, used)
			} else {
				return alValues(nil, nil)
			}
		} else if alEq(k, alSym("list")) {
			items := alAt(nd, 1)
			if (items == nil) {
				return alValues(true, used)
			} else {
				hd := xafItemNode(alHead(items))
				hn := xafSymLow(hd)
				if alEqual(hn, "quote") {
					if ((xafListLen(items) == 2) && alTruthy(xafT2QuoteLiteralOkP(xafItemNode(alHead(alTail(items)))))) {
						return alValues(true, used)
					} else {
						return alValues(nil, nil)
					}
				} else if ((alEqual(hn, "let") ||
						alEqual(hn, "let*") ||
						(alEqual(hn, "par-let") &&
							(xafListLen(items) >= 3) &&
							alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list")) &&
							alTruthy(xafAllBndsValidP(alAt(xafItemNode(alHead(alTail(items))), 1))))) &&
					(xafListLen(items) >= 3) &&
					alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
					okb, ub, gs2 := xafT2ValidateLetBnds(
	alAt(xafItemNode(alHead(alTail(items))), 1),
	pset,
	gsScope,
	alEqual(hn, "let*"),
	used,
	nil,
	nil,
	fctx,
)
					if (okb == nil) {
						return alValues(nil, nil)
					} else {
						return xafT2ValidateItems(alTail(alTail(items)), pset, gs2, ub, fctx)
					}
				} else if (alEqual(hn, "lambda") &&
					(xafListLen(items) >= 3) &&
					alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
					okp, up, gs2 := xafT2ValidateSymBinders(
	alAt(xafItemNode(alHead(alTail(items))), 1),
	pset,
	gsScope,
	used,
	nil,
	nil,
	fctx,
	true,
)
					if (okp == nil) {
						return alValues(nil, nil)
					} else {
						lhdr, lbody := xafSkipLambdaHeader(alTail(alTail(items)))
						if (!(alTruthy(xafT2StaticTypeItemsOkP(lhdr, fctx)))) {
							return alValues(nil, nil)
						} else {
							return xafT2ValidateItems(lbody, pset, gs2, up, fctx)
						}
					}
				} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) &&
					(xafListLen(items) >= 4) &&
					alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
					okpr, upr := xafT2ValidateTmpl(xafItemNode(nth(2, items)), pset, gsScope, used, fctx)
					if (okpr == nil) {
						return alValues(nil, nil)
					} else {
						okv, uv, gs2 := xafT2ValidateSymBinders(
	alAt(xafItemNode(alHead(alTail(items))), 1),
	pset,
	gsScope,
	upr,
	nil,
	nil,
	fctx,
	nil,
)
						if (okv == nil) {
							return alValues(nil, nil)
						} else {
							return xafT2ValidateItems(alTail(alTail(alTail(items))), pset, gs2, uv, fctx)
						}
					}
				} else if (alEqual(hn, "case") && (xafListLen(items) >= 2)) {
					okk, uk := xafT2ValidateTmpl(xafItemNode(alHead(alTail(items))), pset, gsScope, used, fctx)
					if (okk == nil) {
						return alValues(nil, nil)
					} else {
						return xafT2ValidateCaseCls(alTail(alTail(items)), pset, gsScope, uk, fctx)
					}
				} else if (alEqual(hn, "match") && (xafListLen(items) >= 2)) {
					oks, us := xafT2ValidateTmpl(xafItemNode(alHead(alTail(items))), pset, gsScope, used, fctx)
					if (oks == nil) {
						return alValues(nil, nil)
					} else {
						return xafT2ValidateMatchCls(alTail(alTail(items)), pset, gsScope, us, fctx, nil)
					}
				} else if alEqual(hn, "recv-match") {
					return xafT2ValidateMatchCls(alTail(items), pset, gsScope, used, fctx, true)
				} else {
					return xafT2ValidateItems(items, pset, gsScope, used, fctx)
				}
			}
		} else {
			return alValues(nil, nil)
		}
	}
}

// Ensure every declared Tier 2 macro parameter appears at least once in its template.
func xafT2AllParamsUsedP(params any, used any) any {
	if (params == nil) {
		return true
	} else if alHas(used, alHead(params)) {
		return xafT2AllParamsUsedP(alTail(params), used)
	} else {
		return nil
	}
}

// Recognize a bare type-variable symbol valid in a parameterized `impl` constraint list
// (plain non-builtin, non-keyword, non-`!`, unqualified identifier).
// local
func xafImplTyvarSymP(nd []any) bool {
	return (alTruthy(xafIsSymNode(nd)) &&
		alTruthy(func() any {
			s := alAt(nd, 2)
			return ((alLen(s) > 0) &&
				(!(alAt(s, 0) == 58)) &&
				(!(alAt(s, 0) == 33)) &&
				(bytesFindByte(s, 0, 47) < 0) &&
				(!alTruthy(xafIsBuiltinTypeNameP(s))))
		}()))
}

// Recognize a trait name symbol inside a `(tyvar Trait ...)` constraint clause.
// local
func xafImplTraitSymP(nd []any) bool {
	return (alTruthy(xafIsSymNode(nd)) &&
		alTruthy(func() any {
			s := alAt(nd, 2)
			return ((alLen(s) > 0) && (!(alAt(s, 0) == 58)) && (!(alAt(s, 0) == 33)))
		}()))
}

// Check whether one element of an `impl` constraint list is `(tyvar Trait ...)`, a bare tyvar, or an `!e` effect var.
// local
func xafImplConsElemP(it []any) bool {
	nd := xafItemNode(it)
	if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
		xs := alAt(nd, 1)
		return (alTruthy(xafImplTyvarSymP(xafItemNode(alHead(xs)))) &&
			alTruthy(xafAllP(
				alTail(xs),
				func(tIt any) any {
					return xafImplTraitSymP(xafItemNode(tIt))
				},
			)))
	} else if alTruthy(xafImplTyvarSymP(nd)) {
		return true
	} else if alTruthy(xafIsSymNode(nd)) {
		s := alAt(nd, 2)
		return ((alLen(s) > 1) && (alAt(s, 0) == 33) && (!alTruthy(xafCapSymP(s))))
	} else {
		return nil
	}
}

// Recognize the leading constraint list `((a Ord) ...)` (or single bare tyvar `(a)`) of a parameterized `impl`,
// distinguishing it from concrete `(Trait Type ...)` headers even when the first body form is a macro call.
// local
func xafImplConsShapeP(nd []any) bool {
	return (alEq(alAt(nd, 0), alSym("list")) &&
		pairp(alAt(nd, 1)) &&
		alTruthy(func() any {
			xs := alAt(nd, 1)
			x0 := xafItemNode(alHead(xs))
			return alAnd(
				(alEq(alAt(x0, 0), alSym("list")) || (alTail(xs) == nil)),
				func() any {
					return xafAllP(
						xs,
						func(it any) any {
							return xafImplConsElemP(it)
						},
					)
				},
			)
		}()))
}

// Split the arguments after `trait` or `impl` into `(values hdr-items member-items)`, keeping
// `:super <arg>` on `trait` and a leading `<constraints> <trait-app>` pair on parameterized `impl` as header.
// local
func xafSplitTraitImplHdr(hn string, args [][]any) (any, any) {
	if (args == nil) {
		return nil, nil
	} else {
		a0 := alHead(args)
		rest := alTail(args)
		if (alEqual(hn, "trait") &&
			pairp(rest) &&
			alEqual(xafSymLow(xafItemNode(alHead(rest))), ":super") &&
			pairp(alTail(rest))) {
			return []any{a0, alHead(rest), alHead(alTail(rest))}, alTail(alTail(rest))
		} else if (alEqual(hn, "impl") &&
			pairp(rest) &&
			alTruthy(xafImplConsShapeP(xafItemNode(a0))) &&
			alTruthy(func() any {
				a1Nd := xafItemNode(alHead(rest))
				return alAnd(
					alEq(alAt(a1Nd, 0), alSym("list")),
					func() any {
						return alAnd(
							pairp(alAt(a1Nd, 1)),
							func() any {
								return alAnd(
									pairp(alTail(alAt(a1Nd, 1))),
									func() any {
										return func() any {
											h1 := xafSymLow(xafItemNode(alHead(alAt(a1Nd, 1))))
											return ((!(h1 == nil)) && (!alTruthy(xafDefunHeadP(h1))))
										}()
									},
								)
							},
						)
					},
				)
			}())) {
			return []any{a0, alHead(rest)}, alTail(rest)
		} else {
			return []any{a0}, rest
		}
	}
}

// Name bound by one `trait` or `impl` member: the head of a bodyless method declaration, or the
// defined name of a `def`/`def-`/`defun`/`defun-local` member (plain or parameterized header).
// local
func xafTraitImplMemberName(nd any) any {
	if (!(alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1)))) {
		return nil
	} else {
		xs := alAt(nd, 1)
		hn := xafSymLow(xafItemNode(alHead(xs)))
		if (hn == nil) {
			return nil
		} else if alTruthy(xafDefunHeadP(hn)) {
			if pairp(alTail(xs)) {
				return xafTypeHdrName(xafItemNode(alHead(alTail(xs))))
			} else {
				return nil
			}
		} else {
			return hn
		}
	}
}

// Collect the member names declared by every `trait` and defined by every `impl` in a scope,
// descending into inline modules, so folding never emits a call those methods would capture.
// local
func xafCollectTraitImplDefs(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		nd := xafItemNode(alHead(items))
		if (!(alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1)))) {
			return xafCollectTraitImplDefs(alTail(items), acc)
		} else {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if (alEqual(hn, "module") && pairp(alTail(xs))) {
				return xafCollectTraitImplDefs(alTail(items), xafCollectTraitImplDefs(alTail(alTail(xs)), acc))
			} else if (alTruthy(xafTraitImplHeadP(hn)) && pairp(alTail(xs))) {
				_hdr, members := xafSplitTraitImplHdr(hn, alTail(xs))
				return xafCollectTraitImplDefs(alTail(items), xafCollectMemberNames(members, acc))
			} else {
				return xafCollectTraitImplDefs(alTail(items), acc)
			}
		}
	}
}

// Fold one trait/impl body into the shadow set, skipping members that declare no name.
// local
func xafCollectMemberNames(members any, acc any) any {
	if (members == nil) {
		return acc
	} else {
		nm := xafTraitImplMemberName(xafItemNode(alHead(members)))
		return xafCollectMemberNames(
			alTail(members),
			func() any { if (nm == nil) { return acc }; return alPut(acc, nm, true) }(),
		)
	}
}

// Recognize the `trait` and `impl` declaration heads, whose headers and method declarations
// are never expression sites for rewriting, folding, or discovery.
// local
func xafTraitImplHeadP(name any) any {
	return (alEqual(name, "trait") || alEqual(name, "impl"))
}

// Reject top-level definition forms, quotes, and unquoted heads as Tier 2 template roots.
func xafT2BadTmplHeadP(hd any) any {
	return alOr(
		(!(xafUnqInner(hd) == nil)),
		func() any {
			return alOr(
				xafIsUnqSpliceP(hd),
				func() any {
					return alOr(
						xafIsAnyQqP(hd),
						func() any {
							return alOr(
								xafHasTrailingHashNodeP(hd),
								func() any {
									return func() any {
										hn := xafSymLow(hd)
										return alOr(
											alEqual(hn, "def"),
											func() any {
												return alOr(
													alEqual(hn, "defun"),
													func() any {
														return alOr(
															alEqual(hn, "def-"),
															func() any {
																return alOr(
																	alEqual(hn, "defun-local"),
																	func() any {
																		return alOr(
																			alEqual(hn, "defmacro"),
																			func() any {
																				return alOr(
																					alEqual(hn, "defvar"),
																					func() any {
																						return alOr(
																							alEqual(hn, "struct"),
																							func() any {
																								return alOr(
																									alEqual(hn, "defstruct"),
																									func() any {
																										return alOr(
																											alEqual(hn, "data"),
																											func() any {
																												return alOr(
																													alEqual(hn, "module"),
																													func() any {
																														return alOr(
																															alEqual(hn, "import"),
																															func() any {
																																return alOr(
																																	alEqual(hn, "export"),
																																	func() any {
																																		return alOr(
																																			alEqual(hn, "extern-c"),
																																			func() any {
																																				return alOr(
																																					alEqual(hn, "export-c"),
																																					func() any {
																																						return alOr(
																																							xafTraitImplHeadP(hn),
																																							func() any {
																																								return (alEqual(hn, "quote") ||
																																									alEqual(hn, "quasiquote") ||
																																									alEqual(hn, "unquote") ||
																																									alEqual(hn, "unquote-splicing"))
																																							},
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

// Harvest unique, unshadowed pure quasiquote `defmacro` definitions in a scope as Tier 2 fold specs.
func xafCollectT2Macros(items any, topdefs any, mcnts any, fctx0 any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) &&
			(xafListLen(alAt(nd, 1)) == 4) &&
			alEqual(xafListHeadLow(nd), "defmacro")) {
			xs := alAt(nd, 1)
			mnd := xafItemNode(alHead(alTail(xs)))
			pnd := xafItemNode(nth(2, xs))
			bnd := xafItemNode(nth(3, xs))
			mlow := xafSymLow(mnd)
			if ((!(mlow == nil)) &&
				alTruthy(xafValidMacroBinderP(mlow)) &&
				(!alTruthy(xafT2ReservedNameP(mlow))) &&
				(alGet(mcnts, mlow) == 1) &&
				(alGet(topdefs, mlow) == nil) &&
				alEq(alAt(pnd, 0), alSym("list"))) {
				okp, params, pset := xafT2ParseParams(alAt(pnd, 1), map[any]any{}, nil)
				tmpl := func() any { if alTruthy(okp) { return xafQqInner(bnd) }; return nil }()
				if (alTruthy(okp) &&
					(!(tmpl == nil)) &&
					alEq(alAt(tmpl, 0), alSym("list")) &&
					pairp(alAt(tmpl, 1)) &&
					(!(alTruthy(xafT2BadTmplHeadP(xafItemNode(alHead(alAt(tmpl, 1)))))))) {
					okt, used := xafT2ValidateTmpl(tmpl, pset, nil, map[any]any{}, fctx0)
					if (alTruthy(okt) && alTruthy(xafT2AllParamsUsedP(params, used))) {
						return xafCollectT2Macros(
							alTail(items),
							topdefs,
							mcnts,
							fctx0,
							alCons([]any{alAt(mnd, 1), mlow, params, tmpl, xafDiscTmplFreeSyms(tmpl, map[any]any{}, nil)}, acc),
						)
					} else {
						return xafCollectT2Macros(alTail(items), topdefs, mcnts, fctx0, acc)
					}
				} else {
					return xafCollectT2Macros(alTail(items), topdefs, mcnts, fctx0, acc)
				}
			} else {
				return xafCollectT2Macros(alTail(items), topdefs, mcnts, fctx0, acc)
			}
		} else {
			return xafCollectT2Macros(alTail(items), topdefs, mcnts, fctx0, acc)
		}
	}
}

// Initialize a scope's fold context with harvested definitions, module-local tables, and Tier 2 macro specs.
func xafBuildFoldCtxInit(items any, isMod any, fileTopdefs any) any {
	topdefs, mcnts := xafCollectScopeDefs(items, map[any]any{}, map[any]any{})
	modLocals := func() any { if alTruthy(isMod) { return xafPutStrList(mapKeys(mcnts), topdefs) }; return nil }()
	ftd := func() any { if (fileTopdefs == nil) { return topdefs }; return fileTopdefs }()
	fctx0 := []any{map[any]any{}, nil, topdefs, mcnts, modLocals, map[any]any{}, map[any]any{}, nil, ftd}
	t2List := xafCollectT2Macros(items, topdefs, mcnts, fctx0, nil)
	return []any{map[any]any{}, t2List, topdefs, mcnts, modLocals, map[any]any{}, map[any]any{}, nil, ftd}
}

// Tier 1 Folding: when, unless, when-let, if-let
// Check whether a `(progn ...)` branch can be spliced into `when`/`unless`/`when-let` without losing comments.
func xafPrognUnwrapOkP(nd any, it any, nb any, fctx any) any {
	return alAnd(
		alEq(alAt(nd, 0), alSym("list")),
		func() any {
			return alAnd(
				alEqual(xafListHeadLow(nd), "progn"),
				func() any {
					return alAnd(
						pairp(alTail(alAt(nd, 1))),
						func() any {
							return alAnd(
								xafCoreUnshadowedP("progn", nb, fctx),
								func() any {
									return ((!(alTruthy(xafItemHasCmtsP(alHead(alAt(nd, 1)))))) &&
										(xafStripBlankTriv(alAt(nd, 2), nil) == nil) &&
										(alLen(xafItemEol(it)) == 0))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Tier 1 fold: rewrite `(if c body nil)` to `when` and `(if c nil body)` to `unless` with shrinkage/comment checks.
func xafTryFoldIfT1(nd any, bound any) (any, any) {
	fctx := alGet(bound, "__xaf_fold_ctx__")
	if ((fctx == nil) || (!(alEq(alAt(nd, 0), alSym("list")))) || (!(xafListLen(alAt(nd, 1)) == 4))) {
		return nil, nd
	} else {
		items := alAt(nd, 1)
		hdIt := alHead(items)
		cIt := alHead(alTail(items))
		thnIt := nth(2, items)
		elsIt := nth(3, items)
		thnNd := xafItemNode(thnIt)
		elsNd := xafItemNode(elsIt)
		thnNil := alEqual(xafSymLow(thnNd), "nil")
		elsNil := alEqual(xafSymLow(elsNd), "nil")
		if ((!(alEqual(xafSymLow(xafItemNode(hdIt)), "if"))) ||
			alTruthy(xafItemHasCmtsP(hdIt)) ||
			(!(alTruthy(xafCoreUnshadowedP("if", bound, fctx)))) ||
			(!(alTruthy(xafCoreUnshadowedP("nil", bound, fctx))))) {
			return nil, nd
		} else if (alTruthy(elsNil) && (!alTruthy(thnNil))) {
			tgt := xafT1Target("when", bound, fctx)
			if ((tgt == nil) || alTruthy(xafItemHasCmtsP(elsIt))) {
				return nil, nd
			} else {
				bodyIts := func() any {
					if alTruthy(xafPrognUnwrapOkP(thnNd, thnIt, bound, fctx)) {
						pargs := alTail(alAt(thnNd, 1))
						plead := xafStripBlankTriv(xafItemTriv(thnIt), nil)
						if (plead == nil) {
							return pargs
						} else {
							return alCons(xafPrependTrivToItem(plead, alHead(pargs)), alTail(pargs))
						}
					} else {
						return []any{thnIt}
					}
				}()
				res := xafMkListNode(alCons(xafMkSymItem(tgt), alCons(cIt, bodyIts)), alAt(nd, 2))
				if ((xafAstNodeCount(res) < xafAstNodeCount(nd)) &&
					alEqual(xafCstNodeCmts(nd), xafCstNodeCmts(res))) {
					return true, res
				} else {
					return nil, nd
				}
			}
		} else if (alTruthy(thnNil) && (!alTruthy(elsNil))) {
			tgt := xafT1Target("unless", bound, fctx)
			if ((tgt == nil) || alTruthy(xafItemHasCmtsP(thnIt))) {
				return nil, nd
			} else {
				bodyIts := func() any {
					if alTruthy(xafPrognUnwrapOkP(elsNd, elsIt, bound, fctx)) {
						pargs := alTail(alAt(elsNd, 1))
						plead := xafStripBlankTriv(xafItemTriv(elsIt), nil)
						if (plead == nil) {
							return pargs
						} else {
							return alCons(xafPrependTrivToItem(plead, alHead(pargs)), alTail(pargs))
						}
					} else {
						return []any{elsIt}
					}
				}()
				res := xafMkListNode(alCons(xafMkSymItem(tgt), alCons(cIt, bodyIts)), alAt(nd, 2))
				if ((xafAstNodeCount(res) < xafAstNodeCount(nd)) &&
					alEqual(xafCstNodeCmts(nd), xafCstNodeCmts(res))) {
					return true, res
				} else {
					return nil, nd
				}
			}
		} else {
			return nil, nd
		}
	}
}

// Tier 1 fold: rewrite `(let ((v expr)) (if v then else))` to `when-let` or `if-let` when hygiene and comments hold.
func xafTryFoldLetT1(nd any, bound any, flags any) (any, any) {
	fctx := alGet(bound, "__xaf_fold_ctx__")
	if ((fctx == nil) || (!(alEq(alAt(nd, 0), alSym("list")))) || (!(xafListLen(alAt(nd, 1)) == 3))) {
		return nil, nd
	} else {
		items := alAt(nd, 1)
		hdIt := alHead(items)
		bndsIt := alHead(alTail(items))
		bodyIt := nth(2, items)
		bndsNd := xafItemNode(bndsIt)
		bodyNd := xafItemNode(bodyIt)
		if ((!(alEqual(xafSymLow(xafItemNode(hdIt)), "let"))) ||
			(!(alEq(alAt(bndsNd, 0), alSym("list")))) ||
			(!(xafListLen(alAt(bndsNd, 1)) == 1)) ||
			(!(alEq(alAt(bodyNd, 0), alSym("list")))) ||
			(!(xafListLen(alAt(bodyNd, 1)) == 4)) ||
			(!(alEqual(xafListHeadLow(bodyNd), "if"))) ||
			alTruthy(xafItemHasCmtsP(hdIt)) ||
			alTruthy(xafItemHasCmtsP(bndsIt)) ||
			(!(xafStripBlankTriv(alAt(bndsNd, 2), nil) == nil)) ||
			(alLen(xafItemEol(bodyIt)) > 0) ||
			(!(xafStripBlankTriv(alAt(bodyNd, 2), nil) == nil)) ||
			(!(alTruthy(xafCoreUnshadowedP("let", bound, fctx)))) ||
			(!(alTruthy(xafCoreUnshadowedP("if", bound, fctx)))) ||
			(!(alTruthy(xafCoreUnshadowedP("nil", bound, fctx))))) {
			return nil, nd
		} else {
			bi := alHead(alAt(bndsNd, 1))
			bndNd := xafItemNode(bi)
			v := xafBndPlainSym(bndNd)
			ifIts := alAt(bodyNd, 1)
			ifHdIt := alHead(ifIts)
			condIt := alHead(alTail(ifIts))
			thnIt := nth(2, ifIts)
			elsIt := nth(3, ifIts)
			condSym := xafSymLow(xafItemNode(condIt))
			thnNd := xafItemNode(thnIt)
			elsNd := xafItemNode(elsIt)
			thnNil := alEqual(xafSymLow(thnNd), "nil")
			elsNil := alEqual(xafSymLow(elsNd), "nil")
			if ((v == nil) ||
				(!alTruthy(xafValidMacroBinderP(v))) ||
				alTruthy(xafBinderModUnsafeP(v, fctx)) ||
				alEqual(v, "if") ||
				alEqual(v, "let") ||
				(!(alEqual(condSym, v))) ||
				alTruthy(xafItemHasCmtsP(ifHdIt)) ||
				alTruthy(xafItemHasCmtsP(condIt))) {
				return nil, nd
			} else {
				nb := alPut(bound, v, true)
				lhsIt := alHead(alAt(bndNd, 1))
				rhsIt := alHead(alTail(alAt(bndNd, 1)))
				bodyLead := xafStripBlankTriv(xafItemTriv(bodyIt), nil)
				if (alTruthy(elsNil) && (!alTruthy(thnNil))) {
					tgt := xafT1Target("when-let", bound, fctx)
					if ((tgt == nil) || alTruthy(xafItemHasCmtsP(elsIt))) {
						return nil, nd
					} else {
						rchg, rhs2 := xafXformNode(xafItemNode(rhsIt), bound, flags)
						bi2 := func() any { if alTruthy(rchg) { return xafItemWithNode(bi, xafMkListNode([]any{lhsIt, xafItemWithNode(rhsIt, rhs2)}, alAt(bndNd, 2))) }; return bi }()
						if alTruthy(xafPrognUnwrapOkP(thnNd, thnIt, nb, fctx)) {
							pchg, pbody2 := xafXformItems(alTail(alAt(thnNd, 1)), nb, flags)
							lead := xafAppend(bodyLead, xafStripBlankTriv(xafItemTriv(thnIt), nil))
							bIts := func() any { if (lead == nil) { return pbody2 }; return alCons(xafPrependTrivToItem(lead, alHead(pbody2)), alTail(pbody2)) }()
							res := xafMkListNode(alCons(xafMkSymItem(tgt), alCons(bi2, bIts)), alAt(nd, 2))
							postCnt := alWrap((9 + alWrap((xafAstNodeCount(xafItemNode(bi2)) + xafAstNodeCountItems(pbody2, 0)))))
							if ((xafAstNodeCount(res) < postCnt) && alEqual(xafCstNodeCmts(nd), xafCstNodeCmts(res))) {
								return true, res
							} else {
								return nil, nd
							}
						} else {
							tchg, thn2 := xafXformNode(thnNd, nb, flags)
							thnIt2 := xafPrependTrivToItem(
								bodyLead,
								func() any { if alTruthy(tchg) { return xafItemWithNode(thnIt, thn2) }; return thnIt }(),
							)
							res := xafMkListNode([]any{xafMkSymItem(tgt), bi2, thnIt2}, alAt(nd, 2))
							postCnt := alWrap((7 + alWrap((xafAstNodeCount(xafItemNode(bi2)) + xafAstNodeCount(thn2)))))
							if ((!(alEqual(xafSymLow(thn2), "nil"))) &&
								(xafAstNodeCount(res) < postCnt) &&
								alEqual(xafCstNodeCmts(nd), xafCstNodeCmts(res))) {
								return true, res
							} else {
								return nil, nd
							}
						}
					}
				} else if (!alTruthy(elsNil)) {
					tgt := xafT1Target("if-let", bound, fctx)
					if ((tgt == nil) ||
						alTruthy(xafMentionsSym(elsNd, v)) ||
						alTruthy(xafHasUserMacCallP(elsNd, bound))) {
						return nil, nd
					} else {
						rchg, rhs2 := xafXformNode(xafItemNode(rhsIt), bound, flags)
						tchg, thn2 := xafXformNode(thnNd, nb, flags)
						echg, els2 := xafXformNode(elsNd, nb, flags)
						if (alEqual(xafSymLow(els2), "nil") || alTruthy(xafMentionsSym(els2, v))) {
							return nil, nd
						} else {
							bi2 := func() any { if alTruthy(rchg) { return xafItemWithNode(bi, xafMkListNode([]any{lhsIt, xafItemWithNode(rhsIt, rhs2)}, alAt(bndNd, 2))) }; return bi }()
							thnIt2 := xafPrependTrivToItem(
								bodyLead,
								func() any { if alTruthy(tchg) { return xafItemWithNode(thnIt, thn2) }; return thnIt }(),
							)
							elsIt2 := func() any { if alTruthy(echg) { return xafItemWithNode(elsIt, els2) }; return elsIt }()
							res := xafMkListNode([]any{xafMkSymItem(tgt), bi2, thnIt2, elsIt2}, alAt(nd, 2))
							postCnt := alWrap((6 + alWrap((xafAstNodeCount(xafItemNode(bi2)) + alWrap((xafAstNodeCount(thn2) + xafAstNodeCount(els2)))))))
							if ((xafAstNodeCount(res) < postCnt) && alEqual(xafCstNodeCmts(nd), xafCstNodeCmts(res))) {
								return true, res
							} else {
								return nil, nd
							}
						}
					}
				} else {
					return nil, nd
				}
			}
		}
	}
}

// Tier 2 Folding: Pure Template Macro Anti-Unification + Self-Certifying Round-Trip
// menv = #(bound fctx gs-scope tloc)
// mst  = #(pmap gsmap revgs)  (pmap maps param -> (cons nd bound))
// Check whether a template literal symbol is shadowed by an in-scope auto-gensym binding.
func xafGsScopeCollidesSymP(sym any, gsScope any, gsmap any) any {
	if (gsScope == nil) {
		return nil
	} else if alEqual(alGet(gsmap, alHead(gsScope)), sym) {
		return true
	} else {
		return xafGsScopeCollidesSymP(sym, alTail(gsScope), gsmap)
	}
}

// Check whether a matched macro argument references a local variable bound by an enclosing template gensym.
func xafGsScopeCapturedByArgP(argNd any, gsScope any, gsmap any) any {
	if (gsScope == nil) {
		return nil
	} else if alTruthy(func() any {
		mapped := alGet(gsmap, alHead(gsScope))
		return alAnd((!(mapped == nil)), func() any { return xafMentionsSym(argNd, mapped) })
	}()) {
		return true
	} else {
		return xafGsScopeCapturedByArgP(argNd, alTail(gsScope), gsmap)
	}
}

// Match a template auto-gensym binder against a source symbol, enforcing a 1-to-1 bijection across bindings.
func xafMatchGsBinder(gs any, candNd any, gsmap any, revgs any, newGs any) (any, any, any, any) {
	if ((!alTruthy(xafIsSymNode(candNd))) || alTruthy(xafListMemStr(newGs, gs))) {
		return nil, nil, nil, nil
	} else {
		sym := alAt(candNd, 2)
		if (!alTruthy(xafValidMacroBinderP(sym))) {
			return nil, nil, nil, nil
		} else {
			prev := alGet(gsmap, gs)
			if (!(prev == nil)) {
				if alEqual(prev, sym) {
					return true, gsmap, revgs, alCons(gs, newGs)
				} else {
					return nil, nil, nil, nil
				}
			} else if alHas(revgs, sym) {
				return nil, nil, nil, nil
			} else {
				return true, alPut(gsmap, gs, sym), alPut(revgs, sym, gs), alCons(gs, newGs)
			}
		}
	}
}

// Match a non-gensym template binder (plain, typed, or unquoted param) against a source binding LHS.
func xafMatchLiteralBinderNode(tlhs any, nlhs any, evalMenv any, mst any) any {
	if (!(xafUnqInner(tlhs) == nil)) {
		name := xafSymLow(nlhs)
		fctx := alAt(evalMenv, 1)
		if ((alTruthy(xafValidMacroBinderP(name)) && (!alTruthy(xafHasTrailingHashP(name)))) ||
			(alEq(alAt(nlhs, 0), alSym("list")) &&
				pairp(alAt(nlhs, 1)) &&
				pairp(alTail(alAt(nlhs, 1))) &&
				alTruthy(func() any {
					pnm := xafParamLhsSym(nlhs)
					return alAnd(xafValidMacroBinderP(pnm), func() any { return (!alTruthy(xafHasTrailingHashP(pnm))) })
				}()) &&
				alTruthy(xafT2StaticTypeItemsOkP(alTail(alAt(nlhs, 1)), fctx)) &&
				(alAt(fctx, 4) == nil) &&
				(alAt(fctx, 7) == nil) &&
				(mapKeys(alAt(fctx, 5)) == nil) &&
				(mapKeys(alAt(fctx, 6)) == nil))) {
			return xafMatchTmpl(tlhs, nlhs, evalMenv, mst, nil)
		} else {
			return nil
		}
	} else if (alEq(alAt(tlhs, 0), alSym("list")) &&
		alEq(alAt(nlhs, 0), alSym("list")) &&
		pairp(alAt(tlhs, 1)) &&
		pairp(alAt(nlhs, 1)) &&
		(xafListLen(alAt(tlhs, 1)) == xafListLen(alAt(nlhs, 1)))) {
		mst1 := xafMatchTmpl(
			xafItemNode(alHead(alAt(tlhs, 1))),
			xafItemNode(alHead(alAt(nlhs, 1))),
			evalMenv,
			mst,
			nil,
		)
		if ((!(mst1 == nil)) &&
			alTruthy(xafNodeStructEqList(alTail(alAt(tlhs, 1)), alTail(alAt(nlhs, 1))))) {
			return mst1
		} else {
			return nil
		}
	} else {
		return xafMatchTmpl(tlhs, nlhs, evalMenv, mst, nil)
	}
}

// Unify `let`/`let*`/`par-let` binding lists between a Tier 2 template and candidate AST while updating scope.
func xafMatchLetBnds(titems any, nitems any, outerMenv any, curMenv any, mst any, seqP any, newGs any, seenPar any) any {
	if ((titems == nil) && (nitems == nil)) {
		ogs := alAt(outerMenv, 2)
		cbound := alAt(curMenv, 0)
		fctx := alAt(curMenv, 1)
		cgs := alAt(curMenv, 2)
		ctloc := alAt(curMenv, 3)
		finGs := func() any { if alTruthy(seqP) { return cgs }; return xafAppend(newGs, ogs) }()
		return alValues(mst, []any{cbound, fctx, finGs, ctloc})
	} else if ((titems == nil) || (nitems == nil)) {
		return alValues(nil, nil)
	} else {
		tb := xafItemNode(alHead(titems))
		nb := xafItemNode(alHead(nitems))
		if ((!(alEq(alAt(tb, 0), alSym("list")))) ||
			(!(alEq(alAt(nb, 0), alSym("list")))) ||
			(!(xafListLen(alAt(tb, 1)) == 2)) ||
			(!(xafListLen(alAt(nb, 1)) == 2))) {
			return alValues(nil, nil)
		} else {
			tlhs := xafItemNode(alHead(alAt(tb, 1)))
			trhs := xafItemNode(alHead(alTail(alAt(tb, 1))))
			nlhs := xafItemNode(alHead(alAt(nb, 1)))
			nrhs := xafItemNode(alHead(alTail(alAt(nb, 1))))
			bnm := xafBndLhsSym(nb)
			fctx := alAt(curMenv, 1)
			if ((!alTruthy(seqP)) && (!(bnm == nil)) && alHas(seenPar, bnm)) {
				return alValues(nil, nil)
			} else {
				seenPar2 := func() any { if (alTruthy(seqP) || (bnm == nil)) { return seenPar }; return alPut(seenPar, bnm, true) }()
				evalMenv := func() any { if alTruthy(seqP) { return curMenv }; return outerMenv }()
				mst1 := xafMatchTmpl(trhs, nrhs, evalMenv, mst, nil)
				if (mst1 == nil) {
					return alValues(nil, nil)
				} else {
					cbound := alAt(curMenv, 0)
					cgs := alAt(curMenv, 2)
					ctloc := alAt(curMenv, 3)
					if alTruthy(xafIsGsNodeP(tlhs)) {
						ok2, g2, r2, ng2 := xafMatchGsBinder(alAt(tlhs, 2), nlhs, alAt(mst1, 1), alAt(mst1, 2), newGs)
						if (ok2 == nil) {
							return alValues(nil, nil)
						} else {
							mst2 := []any{alAt(mst1, 0), g2, r2}
							cbound2 := func() any { if (bnm == nil) { return cbound }; return alPut(cbound, bnm, true) }()
							cgs2 := func() any { if alTruthy(seqP) { return alCons(alAt(tlhs, 2), cgs) }; return cgs }()
							cur2 := []any{cbound2, fctx, cgs2, ctloc}
							return xafMatchLetBnds(alTail(titems), alTail(nitems), outerMenv, cur2, mst2, seqP, ng2, seenPar2)
						}
					} else {
						tbnm := xafBndLhsSym(tb)
						if (((xafUnqInner(tlhs) == nil) && (!(tbnm == nil)) && alTruthy(xafBinderModUnsafeP(tbnm, fctx))) ||
							((!(xafUnqInner(tlhs) == nil)) && (!(bnm == nil)) && alTruthy(xafBinderModUnsafeP(bnm, fctx)))) {
							return alValues(nil, nil)
						} else {
							mst2 := xafMatchLiteralBinderNode(tlhs, nlhs, evalMenv, mst1)
							if (mst2 == nil) {
								return alValues(nil, nil)
							} else {
								cbound2 := func() any { if (bnm == nil) { return cbound }; return alPut(cbound, bnm, true) }()
								ctloc2 := func() any { if ((xafUnqInner(tlhs) == nil) && (!(tbnm == nil))) { return alPut(ctloc, tbnm, true) }; return ctloc }()
								cur2 := []any{cbound2, fctx, cgs, ctloc2}
								return xafMatchLetBnds(alTail(titems), alTail(nitems), outerMenv, cur2, mst2, seqP, newGs, seenPar2)
							}
						}
					}
				}
			}
		}
	}
}

// Unify `lambda`/`mv-let`/`bind` parameter lists between a Tier 2 template and candidate AST.
func xafMatchSymBinders(titems any, nitems any, outerMenv any, curMenv any, mst any, newGs any, seenPar any, allowRest any) any {
	if ((titems == nil) && (nitems == nil)) {
		cbound := alAt(curMenv, 0)
		fctx := alAt(curMenv, 1)
		ctloc := alAt(curMenv, 3)
		return alValues(mst, []any{cbound, fctx, xafAppend(newGs, alAt(outerMenv, 2)), ctloc})
	} else if ((titems == nil) || (nitems == nil)) {
		return alValues(nil, nil)
	} else {
		tn := xafItemNode(alHead(titems))
		nn := xafItemNode(alHead(nitems))
		tRest := alAnd(xafIsSymNode(tn), func() any { return alEqual(alAt(tn, 2), "&rest") })
		nRest := alAnd(xafIsSymNode(nn), func() any { return alEqual(alAt(nn, 2), "&rest") })
		if (alTruthy(tRest) || alTruthy(nRest)) {
			if (alTruthy(allowRest) &&
				alTruthy(tRest) &&
				alTruthy(nRest) &&
				pairp(alTail(titems)) &&
				(alTail(alTail(titems)) == nil) &&
				pairp(alTail(nitems)) &&
				(alTail(alTail(nitems)) == nil)) {
				return xafMatchSymBinders(alTail(titems), alTail(nitems), outerMenv, curMenv, mst, newGs, seenPar, nil)
			} else {
				return alValues(nil, nil)
			}
		} else {
			bnm := xafParamLhsSym(nn)
			cbound := alAt(curMenv, 0)
			fctx := alAt(curMenv, 1)
			cgs := alAt(curMenv, 2)
			ctloc := alAt(curMenv, 3)
			if ((!(bnm == nil)) && alHas(seenPar, bnm)) {
				return alValues(nil, nil)
			} else {
				seenPar2 := func() any { if (bnm == nil) { return seenPar }; return alPut(seenPar, bnm, true) }()
				if alTruthy(xafIsGsNodeP(tn)) {
					ok1, g1, r1, ng1 := xafMatchGsBinder(alAt(tn, 2), nn, alAt(mst, 1), alAt(mst, 2), newGs)
					if (ok1 == nil) {
						return alValues(nil, nil)
					} else {
						mst1 := []any{alAt(mst, 0), g1, r1}
						cbound2 := func() any { if (bnm == nil) { return cbound }; return alPut(cbound, bnm, true) }()
						cur2 := []any{cbound2, fctx, cgs, ctloc}
						return xafMatchSymBinders(
							alTail(titems),
							alTail(nitems),
							outerMenv,
							cur2,
							mst1,
							ng1,
							seenPar2,
							allowRest,
						)
					}
				} else {
					tbnm := xafParamLhsSym(tn)
					if (((xafUnqInner(tn) == nil) && (!(tbnm == nil)) && alTruthy(xafBinderModUnsafeP(tbnm, fctx))) ||
						((!(xafUnqInner(tn) == nil)) && (!(bnm == nil)) && alTruthy(xafBinderModUnsafeP(bnm, fctx)))) {
						return alValues(nil, nil)
					} else {
						mst1 := xafMatchLiteralBinderNode(tn, nn, outerMenv, mst)
						if (mst1 == nil) {
							return alValues(nil, nil)
						} else {
							cbound2 := func() any { if (bnm == nil) { return cbound }; return alPut(cbound, bnm, true) }()
							ctloc2 := func() any { if ((xafUnqInner(tn) == nil) && (!(tbnm == nil))) { return alPut(ctloc, tbnm, true) }; return ctloc }()
							cur2 := []any{cbound2, fctx, cgs, ctloc2}
							return xafMatchSymBinders(
								alTail(titems),
								alTail(nitems),
								outerMenv,
								cur2,
								mst1,
								newGs,
								seenPar2,
								allowRest,
							)
						}
					}
				}
			}
		}
	}
}

// Unify `case` clauses between a Tier 2 template and candidate AST.
func xafMatchCaseCls(tcls any, ncls any, menv any, mst any) any {
	if ((tcls == nil) && (ncls == nil)) {
		return mst
	} else if ((tcls == nil) || (ncls == nil)) {
		return nil
	} else {
		tc := xafItemNode(alHead(tcls))
		nc := xafItemNode(alHead(ncls))
		if ((!(alEq(alAt(tc, 0), alSym("list")))) ||
			(!(alEq(alAt(nc, 0), alSym("list")))) ||
			(alAt(tc, 1) == nil) ||
			(alAt(nc, 1) == nil) ||
			(!(xafListLen(alAt(tc, 1)) == xafListLen(alAt(nc, 1))))) {
			return nil
		} else {
			ttag := xafItemNode(alHead(alAt(tc, 1)))
			ntag := xafItemNode(alHead(alAt(nc, 1)))
			tbody := alTail(alAt(tc, 1))
			nbody := alTail(alAt(nc, 1))
			mst1 := func() any {
				if (!(xafUnqInner(ttag) == nil)) {
					return xafMatchTmpl(ttag, ntag, menv, mst, nil)
				} else if (alTruthy(xafT2QuoteLiteralOkP(ttag)) && alTruthy(xafNodeStructEq(ttag, ntag))) {
					return mst
				} else {
					return nil
				}
			}()
			if (mst1 == nil) {
				return nil
			} else {
				mst2 := xafMatchTmplItems(tbody, nbody, menv, mst1)
				if (mst2 == nil) {
					return nil
				} else {
					return xafMatchCaseCls(alTail(tcls), alTail(ncls), menv, mst2)
				}
			}
		}
	}
}

// Unify `match`/`recv-match` clauses between a Tier 2 template and candidate AST, binding pattern vars.
func xafMatchMatchCls(tcls any, ncls any, menv any, mst any, isRecv any) any {
	if ((tcls == nil) && (ncls == nil)) {
		return mst
	} else if ((tcls == nil) || (ncls == nil)) {
		return nil
	} else {
		tc := xafItemNode(alHead(tcls))
		nc := xafItemNode(alHead(ncls))
		if ((!(alEq(alAt(tc, 0), alSym("list")))) ||
			(!(alEq(alAt(nc, 0), alSym("list")))) ||
			(alAt(tc, 1) == nil) ||
			(alAt(nc, 1) == nil) ||
			(alTail(alAt(tc, 1)) == nil) ||
			(alTail(alAt(nc, 1)) == nil) ||
			(!(xafListLen(alAt(tc, 1)) == xafListLen(alAt(nc, 1))))) {
			return nil
		} else {
			tpat := xafItemNode(alHead(alAt(tc, 1)))
			npat := xafItemNode(alHead(alAt(nc, 1)))
			trest := alTail(alAt(tc, 1))
			nrest := alTail(alAt(nc, 1))
			fctx := alAt(menv, 1)
			isAfter := alAnd(
				isRecv,
				func() any {
					return (alEq(alAt(tpat, 0), alSym("list")) &&
						pairp(alAt(tpat, 1)) &&
						alEqual(xafSymLow(xafItemNode(alHead(alAt(tpat, 1)))), ":after"))
				},
			)
			if ((!alTruthy(isAfter)) &&
				((!(alTruthy(xafPatBindersModOkP(tpat, fctx)))) ||
					(!(alTruthy(xafPatBindersModOkP(npat, fctx)))))) {
				return nil
			} else {
				mst1 := xafMatchTmpl(tpat, npat, menv, mst, nil)
				if (mst1 == nil) {
					return nil
				} else {
					bmenv := func() any {
						if alTruthy(isAfter) {
							return menv
						} else {
							return []any{
								xafBindPatVars(npat, alAt(menv, 0)),
								fctx,
								alAt(menv, 2),
								xafBindPatVars(tpat, alAt(menv, 3)),
							}
						}
					}()
					mst2 := xafMatchTmplItems(trest, nrest, bmenv, mst1)
					if (mst2 == nil) {
						return nil
					} else {
						return xafMatchMatchCls(alTail(tcls), alTail(ncls), menv, mst2, isRecv)
					}
				}
			}
		}
	}
}

// Sequentially unify corresponding items of a template list and candidate list.
func xafMatchTmplItems(titems any, nitems any, menv any, mst any) any {
	if ((titems == nil) && (nitems == nil)) {
		return mst
	} else if ((titems == nil) || (nitems == nil)) {
		return nil
	} else {
		mst1 := xafMatchTmpl(xafItemNode(alHead(titems)), xafItemNode(alHead(nitems)), menv, mst, nil)
		if (mst1 == nil) {
			return nil
		} else {
			return xafMatchTmplItems(alTail(titems), alTail(nitems), menv, mst1)
		}
	}
}

// Anti-unify a Tier 2 macro template against a candidate CST node with capture, purity, and shadowing guards.
func xafMatchTmpl(tnd any, nd any, menv any, mst any, isHead any) any {
	unq := xafUnqInner(tnd)
	bound := alAt(menv, 0)
	fctx := alAt(menv, 1)
	gsScope := alAt(menv, 2)
	tloc := alAt(menv, 3)
	if (!(unq == nil)) {
		p := alAt(unq, 2)
		pmap := alAt(mst, 0)
		gsmap := alAt(mst, 1)
		revgs := alAt(mst, 2)
		if (alTruthy(xafGsScopeCapturedByArgP(nd, gsScope, gsmap)) ||
			((!(gsScope == nil)) && alTruthy(xafHasUserMacCallP(nd, bound)))) {
			return nil
		} else if alHas(pmap, p) {
			prev := alGet(pmap, p)
			if (alTruthy(xafNodeStructEq(alHead(prev), nd)) &&
				alTruthy(xafExprPureP(alHead(prev), alTail(prev), fctx)) &&
				alTruthy(xafExprPureP(nd, bound, fctx))) {
				return mst
			} else {
				return nil
			}
		} else {
			return []any{alPut(pmap, p, alCons(nd, bound)), gsmap, revgs}
		}
	} else {
		tk := alAt(tnd, 0)
		nk := alAt(nd, 0)
		if (!(alEq(tk, nk))) {
			return nil
		} else if alEq(tk, alSym("atom")) {
			gsmap := alAt(mst, 1)
			if alTruthy(xafIsGsNodeP(tnd)) {
				gs := alAt(tnd, 2)
				if (alTruthy(xafListMemStr(gsScope, gs)) &&
					alTruthy(xafIsSymNode(nd)) &&
					((!alTruthy(isHead)) || (!(alTruthy(xafIsCoreSymP(alAt(nd, 2)))))) &&
					alEqual(alAt(nd, 2), alGet(gsmap, gs))) {
					return mst
				} else {
					return nil
				}
			} else if alTruthy(xafHasTrailingHashNodeP(tnd)) {
				return nil
			} else if alTruthy(xafIsSymNode(tnd)) {
				sym := alAt(tnd, 2)
				if (alTruthy(xafIsSymNode(nd)) &&
					alEqual(sym, alAt(nd, 2)) &&
					(!(alTruthy(xafGsScopeCollidesSymP(sym, gsScope, gsmap)))) &&
					((!alTruthy(isHead)) || (alGet(bound, sym) == nil) || alHas(tloc, sym)) &&
					(alHas(tloc, sym) || (!(alTruthy(xafTmplSymModUnsafeP(sym, fctx)))))) {
					return mst
				} else {
					return nil
				}
			} else {
				if ((!alTruthy(xafIsSymNode(nd))) && alEqual(alAt(tnd, 2), alAt(nd, 2))) {
					return mst
				} else {
					return nil
				}
			}
		} else if alEq(tk, alSym("quote")) {
			if (alEqual(alAt(tnd, 1), "'") &&
				alTruthy(xafT2QuoteLiteralOkP(xafItemNode(alAt(tnd, 2)))) &&
				alTruthy(xafNodeStructEq(tnd, nd))) {
				return mst
			} else {
				return nil
			}
		} else if alEq(tk, alSym("list")) {
			tits := alAt(tnd, 1)
			nits := alAt(nd, 1)
			if ((tits == nil) && (nits == nil)) {
				return mst
			} else if ((tits == nil) || (nits == nil)) {
				return nil
			} else {
				tlen := xafListLen(tits)
				if (!(tlen == xafListLen(nits))) {
					return nil
				} else {
					thd := xafItemNode(alHead(tits))
					nhd := xafItemNode(alHead(nits))
					thn := xafSymLow(thd)
					if alEqual(thn, "quote") {
						if ((tlen == 2) &&
							alTruthy(xafCoreUnshadowedP("quote", bound, fctx)) &&
							alTruthy(xafT2QuoteLiteralOkP(xafItemNode(alHead(alTail(tits))))) &&
							alTruthy(xafNodeStructEq(tnd, nd))) {
							return mst
						} else {
							return nil
						}
					} else {
						mst1 := xafMatchTmpl(thd, nhd, menv, mst, true)
						if (mst1 == nil) {
							return nil
						} else if ((alEqual(thn, "let") ||
								alEqual(thn, "let*") ||
								(alEqual(thn, "par-let") &&
									(tlen >= 3) &&
									alEq(alAt(xafItemNode(alHead(alTail(tits))), 0), alSym("list")) &&
									alEq(alAt(xafItemNode(alHead(alTail(nits))), 0), alSym("list")) &&
									alTruthy(xafAllBndsValidP(alAt(xafItemNode(alHead(alTail(tits))), 1))) &&
									alTruthy(xafAllBndsValidP(alAt(xafItemNode(alHead(alTail(nits))), 1))))) &&
							(tlen >= 3) &&
							alEq(alAt(xafItemNode(alHead(alTail(tits))), 0), alSym("list")) &&
							alEq(alAt(xafItemNode(alHead(alTail(nits))), 0), alSym("list")) &&
							alTruthy(xafCoreUnshadowedP(thn, bound, fctx))) {
							mst2, bmenv := xafMatchLetBnds(
	alAt(xafItemNode(alHead(alTail(tits))), 1),
	alAt(xafItemNode(alHead(alTail(nits))), 1),
	menv,
	menv,
	mst1,
	alEqual(thn, "let*"),
	nil,
	map[any]any{},
)
							if (mst2 == nil) {
								return nil
							} else {
								return xafMatchTmplItems(alTail(alTail(tits)), alTail(alTail(nits)), bmenv, mst2)
							}
						} else if (alEqual(thn, "lambda") &&
							(tlen >= 3) &&
							alEq(alAt(xafItemNode(alHead(alTail(tits))), 0), alSym("list")) &&
							alEq(alAt(xafItemNode(alHead(alTail(nits))), 0), alSym("list")) &&
							alTruthy(xafCoreUnshadowedP("lambda", bound, fctx))) {
							lhdrT, lbodyT := xafSkipLambdaHeader(alTail(alTail(tits)))
							lhdrN, lbodyN := xafSkipLambdaHeader(alTail(alTail(nits)))
							if (!(alTruthy(xafNodeStructEqList(lhdrT, lhdrN)))) {
								return nil
							} else {
								mst2, bmenv := xafMatchSymBinders(
	alAt(xafItemNode(alHead(alTail(tits))), 1),
	alAt(xafItemNode(alHead(alTail(nits))), 1),
	menv,
	menv,
	mst1,
	nil,
	map[any]any{},
	true,
)
								if (mst2 == nil) {
									return nil
								} else {
									return xafMatchTmplItems(lbodyT, lbodyN, bmenv, mst2)
								}
							}
						} else if ((alEqual(thn, "mv-let") || alEqual(thn, "bind")) &&
							(tlen >= 4) &&
							alEq(alAt(xafItemNode(alHead(alTail(tits))), 0), alSym("list")) &&
							alEq(alAt(xafItemNode(alHead(alTail(nits))), 0), alSym("list")) &&
							alTruthy(xafCoreUnshadowedP(thn, bound, fctx))) {
							mst2 := xafMatchTmpl(xafItemNode(nth(2, tits)), xafItemNode(nth(2, nits)), menv, mst1, nil)
							if (mst2 == nil) {
								return nil
							} else {
								mst3, bmenv := xafMatchSymBinders(
	alAt(xafItemNode(alHead(alTail(tits))), 1),
	alAt(xafItemNode(alHead(alTail(nits))), 1),
	menv,
	menv,
	mst2,
	nil,
	map[any]any{},
	nil,
)
								if (mst3 == nil) {
									return nil
								} else {
									return xafMatchTmplItems(alTail(alTail(alTail(tits))), alTail(alTail(alTail(nits))), bmenv, mst3)
								}
							}
						} else if (alEqual(thn, "case") && (tlen >= 2) && alTruthy(xafCoreUnshadowedP("case", bound, fctx))) {
							mst2 := xafMatchTmpl(
								xafItemNode(alHead(alTail(tits))),
								xafItemNode(alHead(alTail(nits))),
								menv,
								mst1,
								nil,
							)
							if (mst2 == nil) {
								return nil
							} else {
								return xafMatchCaseCls(alTail(alTail(tits)), alTail(alTail(nits)), menv, mst2)
							}
						} else if (alEqual(thn, "match") && (tlen >= 2) && alTruthy(xafCoreUnshadowedP("match", bound, fctx))) {
							mst2 := xafMatchTmpl(
								xafItemNode(alHead(alTail(tits))),
								xafItemNode(alHead(alTail(nits))),
								menv,
								mst1,
								nil,
							)
							if (mst2 == nil) {
								return nil
							} else {
								return xafMatchMatchCls(alTail(alTail(tits)), alTail(alTail(nits)), menv, mst2, nil)
							}
						} else if (alEqual(thn, "recv-match") && alTruthy(xafCoreUnshadowedP("recv-match", bound, fctx))) {
							return xafMatchMatchCls(alTail(tits), alTail(nits), menv, mst1, true)
						} else {
							return xafMatchTmplItems(alTail(tits), alTail(nits), menv, mst1)
						}
					}
				}
			}
		} else {
			return nil
		}
	}
}

// Instantiate every item of a template list for round-trip certification.
func xafInstTmplItems(titems any, pmap any, gsmap any, acc any) any {
	if (titems == nil) {
		return reverse(acc)
	} else {
		nd2 := xafInstTmpl(xafItemNode(alHead(titems)), pmap, gsmap)
		return xafInstTmplItems(alTail(titems), pmap, gsmap, alCons(xafMkItem(nil, nd2, ""), acc))
	}
}

// Re-expand a matched Tier 2 template with its captured arguments and gensyms to certify structural equality.
func xafInstTmpl(tnd any, pmap any, gsmap any) any {
	unq := xafUnqInner(tnd)
	if (!(unq == nil)) {
		return alHead(alGet(pmap, alAt(unq, 2)))
	} else {
		k := alAt(tnd, 0)
		if alEq(k, alSym("atom")) {
			if alTruthy(xafIsGsNodeP(tnd)) {
				mapped := alGet(gsmap, alAt(tnd, 2))
				return []any{alSym("atom"), mapped, mapped, -1, -1, -1, true}
			} else {
				return tnd
			}
		} else if alEq(k, alSym("quote")) {
			return tnd
		} else if alEq(k, alSym("list")) {
			if alEqual(xafListHeadLow(tnd), "quote") {
				return tnd
			} else {
				return xafMkListNode(xafInstTmplItems(alAt(tnd, 1), pmap, gsmap, nil), nil)
			}
		} else {
			return tnd
		}
	}
}

// Assemble the ordered macro call argument items from a matched parameter map.
func xafBuildT2Args(params any, pmap any, acc any) (any, any) {
	if (params == nil) {
		return true, reverse(acc)
	} else {
		p := alHead(params)
		if (!(alHas(pmap, p))) {
			return nil, nil
		} else {
			return xafBuildT2Args(alTail(params), pmap, alCons(xafMkItem(nil, alHead(alGet(pmap, p)), ""), acc))
		}
	}
}

// Core Tier 2 macro-folding matcher that checks shadowing, opaque imports, hygiene, AST shrinkage, comment preservation, and round-trip structural equality.
func xafTryOneT2Core(spec any, nd any, bound any, fctx any, skipTmplInt any, fileHasInt any, siteHasCmts any, knownSz any) (any, any, any) {
	mRaw := alAt(spec, 0)
	mLow := alAt(spec, 1)
	params := alAt(spec, 2)
	tmpl := alAt(spec, 3)
	if ((!(alGet(bound, mLow) == nil)) ||
		alTruthy(xafTimShadowedP(mLow, bound)) ||
		alTruthy(alAt(fctx, 7)) ||
		alTruthy(xafT1UsesNameP(alAt(fctx, 0), mLow)) ||
		alHas(alAt(fctx, 5), mLow)) {
		return nil, nil, 0
	} else {
		em := map[any]any{}
		menv0 := []any{bound, fctx, nil, em}
		mst0 := []any{em, em, em}
		mst := xafMatchTmpl(tmpl, nd, menv0, mst0, nil)
		if ((mst == nil) ||
			alTruthy(xafHasUserMacCallP(tmpl, bound)) ||
			((!alTruthy(skipTmplInt)) && alTruthy(xafHasInternalSymLoop([]any{tmpl})))) {
			return nil, nil, 0
		} else {
			pmap := alAt(mst, 0)
			gsmap := alAt(mst, 1)
			oka, argIts := xafBuildT2Args(params, pmap, nil)
			if ((oka == nil) || (alTruthy(fileHasInt) && alTruthy(xafItemsHaveInternalSymP(argIts)))) {
				return nil, nil, 0
			} else {
				oldCnt := func() any { if (knownSz > 0) { return knownSz }; return xafAstNodeCount(nd) }()
				newCnt := alWrap((2 + xafAstNodeCountItems(argIts, 0)))
				if (!(newCnt < oldCnt)) {
					return nil, nil, 0
				} else {
					callNd := xafMkListNode(alCons(xafMkSymItem(mRaw), argIts), alAt(nd, 2))
					if (alTruthy(siteHasCmts) &&
						alTruthy(xafCstHasCmtsP(nd)) &&
						(!(alEqual(xafCstNodeCmts(nd), xafCstNodeCmts(callNd))))) {
						return nil, nil, 0
					} else {
						inst := xafInstTmpl(tmpl, pmap, gsmap)
						if alTruthy(xafNodeStructEq(inst, nd)) {
							return true, callNd, newCnt
						} else {
							return nil, nil, 0
						}
					}
				}
			}
		}
	}
}

// Attempt to fold a CST node with one Tier 2 macro spec and verify round-trip equality, shrinkage, and comments.
func xafTryOneT2(spec any, nd any, bound any, fctx any) any {
	return xafTryOneT2Core(spec, nd, bound, fctx, nil, true, true, 0)
}

// Try all candidate Tier 2 macros against a node and pick the smallest valid fold.
func xafTryFoldT2Loop(specs any, nd any, bound any, fctx any, discoveryP any, bestNd any, bestCnt any) (any, any) {
	if (specs == nil) {
		if (bestNd == nil) {
			return nil, nd
		} else {
			return true, bestNd
		}
	} else {
		spec := alHead(specs)
		if (alTruthy(discoveryP) && alTruthy(xafDiscCapturesBoundP(alAt(spec, 4), bound))) {
			return xafTryFoldT2Loop(alTail(specs), nd, bound, fctx, discoveryP, bestNd, bestCnt)
		} else {
			ok, cand, cnt := xafTryOneT2(spec, nd, bound, fctx)
			if (alTruthy(ok) && ((bestNd == nil) || (cnt < bestCnt))) {
				return xafTryFoldT2Loop(alTail(specs), nd, bound, fctx, discoveryP, cand, cnt)
			} else {
				return xafTryFoldT2Loop(alTail(specs), nd, bound, fctx, discoveryP, bestNd, bestCnt)
			}
		}
	}
}

// Entry point attempting Tier 2 macro folding on a list node when a fold context is active.
func xafTryFoldT2(nd any, bound any, discoveryP any) (any, any) {
	fctx := alGet(bound, "__xaf_fold_ctx__")
	if ((fctx == nil) || (!(alEq(alAt(nd, 0), alSym("list")))) || (alAt(fctx, 1) == nil)) {
		return nil, nd
	} else {
		return xafTryFoldT2Loop(alAt(fctx, 1), nd, bound, fctx, discoveryP, nil, 0)
	}
}

// Finalize a transformed list node and optionally run Tier 2 macro folding when enabled.
func xafFinishListNode(chg any, items any, trail any, orig any, bound any, flags any) (any, any) {
	cur := func() any { if alTruthy(chg) { return xafMkListNode(items, trail) }; return orig }()
	if (alTruthy(alAt(flags, 4)) && (!(alTruthy(alAt(flags, 5))))) {
		fchg, fnd := xafTryFoldT2(cur, bound, nil)
		if alTruthy(fchg) {
			return true, fnd
		} else {
			return chg, cur
		}
	} else {
		return chg, cur
	}
}

// ->> steps: a symbol-headed step is never macro-expanded by the expander, so only
// transform its arguments, never the step node itself (no fold of the step head).
func xafXformThreadSteps(items any, bound any, flags any, acc any, anyChg any) (any, any) {
	if (items == nil) {
		return anyChg, reverse(acc)
	} else {
		it := alHead(items)
		snd := xafItemNode(it)
		if (alEq(alAt(snd, 0), alSym("list")) &&
			pairp(alAt(snd, 1)) &&
			alTruthy(xafIsSymNode(xafItemNode(alHead(alAt(snd, 1)))))) {
			chg, args2 := xafXformItems(alTail(alAt(snd, 1)), bound, flags)
			it2 := func() any { if alTruthy(chg) { return xafItemWithNode(it, xafMkListNode(alCons(alHead(alAt(snd, 1)), args2), alAt(snd, 2))) }; return it }()
			return xafXformThreadSteps(
				alTail(items),
				bound,
				flags,
				alCons(it2, acc),
				alOr(anyChg, func() any { return chg }),
			)
		} else {
			chg, nd2 := xafXformNode(snd, bound, flags)
			it2 := func() any { if alTruthy(chg) { return xafItemWithNode(it, nd2) }; return it }()
			return xafXformThreadSteps(
				alTail(items),
				bound,
				flags,
				alCons(it2, acc),
				alOr(anyChg, func() any { return chg }),
			)
		}
	}
}

// Transform siblings bottom-up, then reverse the rebuilt list after the first edit.
// local
func xafXformItemsChanged(items [][]any, bound map[any]any, flags []any, acc [][]any) (any, any) {
	if (items == nil) {
		return true, reverse(acc)
	} else {
		it := alHead(items)
		nd := xafItemNode(it)
		if alEq(alAt(nd, 0), alSym("list")) {
			chg, nd2 := xafXformNode(nd, bound, flags)
			return xafXformItemsChanged(
				alTail(items),
				bound,
				flags,
				alCons(func() any { if alTruthy(chg) { return xafItemWithNode(it, nd2) }; return it }(), acc),
			)
		} else {
			return xafXformItemsChanged(alTail(items), bound, flags, alCons(it, acc))
		}
	}
}

// Copy only the prefix that precedes an actual rewrite.
// local
func xafXformItemsPrefix(items [][]any, n int64, acc [][]any) [][]any {
	if (n == 0) {
		return acc
	} else {
		return xafXformItemsPrefix(alTail(items), alWrap((n - 1)), alCons(alHead(items), acc))
	}
}

// Scan unchanged siblings without allocating; only list nodes are transformable.
// local
func xafXformItemsLoop(items [][]any, bound map[any]any, flags []any, orig [][]any, n int64) (any, any) {
	if (items == nil) {
		return nil, orig
	} else {
		it := alHead(items)
		nd := xafItemNode(it)
		if alEq(alAt(nd, 0), alSym("list")) {
			chg, nd2 := xafXformNode(nd, bound, flags)
			if alTruthy(chg) {
				return xafXformItemsChanged(
					alTail(items),
					bound,
					flags,
					alCons(xafItemWithNode(it, nd2), xafXformItemsPrefix(orig, n, nil)),
				)
			} else {
				return xafXformItemsLoop(alTail(items), bound, flags, orig, alWrap((n + 1)))
			}
		} else {
			return xafXformItemsLoop(alTail(items), bound, flags, orig, alWrap((n + 1)))
		}
	}
}

// Transform siblings under one lexical scope, sharing the input list when no node changed.
// local
func xafXformItems(items [][]any, bound map[any]any, flags []any) any {
	return xafXformItemsLoop(items, bound, flags, items, 0)
}

// Recognize function definition heads (`def`, `defun`, `def-`, `defun-local`).
func xafDefunHeadP(name any) any {
	return (alEqual(name, "def") ||
		alEqual(name, "defun") ||
		alEqual(name, "def-") ||
		alEqual(name, "defun-local"))
}

// Transform top-level or direct `(module ...)` declaration items, preserving `(type ...)` aliases untouched.
func xafXformDeclItems(items any, bound any, flags any, acc any, anyChg any) (any, any) {
	if (items == nil) {
		return anyChg, reverse(acc)
	} else {
		it := alHead(items)
		nd := xafItemNode(it)
		if alEqual(xafListHeadLow(nd), "type") {
			return xafXformDeclItems(alTail(items), bound, flags, alCons(it, acc), anyChg)
		} else {
			chg, nd2 := xafXformNode(nd, bound, flags)
			it2 := func() any { if alTruthy(chg) { return xafItemWithNode(it, nd2) }; return it }()
			return xafXformDeclItems(
				alTail(items),
				bound,
				flags,
				alCons(it2, acc),
				alOr(anyChg, func() any { return chg }),
			)
		}
	}
}

// Transform top-level or module items in source order, updating the fold context at each `import`.
func xafXformScopeItems(items any, bound any, flags any, mmods any, mexports any, aconf any, acc any, anyChg any) (any, any) {
	if (items == nil) {
		return anyChg, reverse(acc)
	} else {
		it := alHead(items)
		nd := xafItemNode(it)
		name := xafListHeadLow(nd)
		if alEqual(name, "import") {
			fctx2 := xafApplyImportToFctx(nd, alGet(bound, "__xaf_fold_ctx__"), mmods, mexports, aconf)
			b2 := alPut(bound, "__xaf_fold_ctx__", fctx2)
			return xafXformScopeItems(alTail(items), b2, flags, mmods, mexports, aconf, alCons(it, acc), anyChg)
		} else if alEqual(name, "type") {
			return xafXformScopeItems(alTail(items), bound, flags, mmods, mexports, aconf, alCons(it, acc), anyChg)
		} else if (alTruthy(alAt(flags, 5)) && (!alTruthy(xafDefunHeadP(name)))) {
			return xafXformScopeItems(alTail(items), bound, flags, mmods, mexports, aconf, alCons(it, acc), anyChg)
		} else {
			chg, nd2 := xafXformNode(nd, bound, flags)
			it2 := func() any { if alTruthy(chg) { return xafItemWithNode(it, nd2) }; return it }()
			return xafXformScopeItems(
				alTail(items),
				bound,
				flags,
				mmods,
				mexports,
				aconf,
				alCons(it2, acc),
				alOr(anyChg, func() any { return chg }),
			)
		}
	}
}

// Transform RHS expressions of `let`/`let*`/`par-let` bindings under the appropriate parallel or sequential scope.
func xafXformLetBnds(bitems any, evalBound any, curBound any, seqP any, flags any, acc any, anyChg any) (any, any, any) {
	if (bitems == nil) {
		return anyChg, reverse(acc), curBound
	} else {
		bi := alHead(bitems)
		bnd := xafItemNode(bi)
		if (alEq(alAt(bnd, 0), alSym("list")) &&
			alTruthy(func() any {
				bs := alAt(bnd, 1)
				return (pairp(bs) && pairp(alTail(bs)) && (alTail(alTail(bs)) == nil))
			}())) {
			bs := alAt(bnd, 1)
			lhsIt := alHead(bs)
			rhsIt := alHead(alTail(bs))
			lhsNd := xafItemNode(lhsIt)
			rhsNd := xafItemNode(rhsIt)
			nm := func() any {
				if alTruthy(xafIsSymNode(lhsNd)) {
					return alAt(lhsNd, 2)
				} else if (alEq(alAt(lhsNd, 0), alSym("list")) &&
					pairp(alAt(lhsNd, 1)) &&
					alTruthy(xafIsSymNode(xafItemNode(alHead(alAt(lhsNd, 1)))))) {
					return alAt(xafItemNode(alHead(alAt(lhsNd, 1))), 2)
				} else {
					return nil
				}
			}()
			tag := func() any { if (alEq(alAt(lhsNd, 0), alSym("list")) && alTruthy(xafLhsIsUniqP(lhsNd, curBound))) { return alSym("uniq") }; return true }()
			eb := func() any { if alTruthy(seqP) { return curBound }; return evalBound }()
			nb := func() any { if (nm == nil) { return curBound }; return alPut(curBound, nm, tag) }()
			if alEq(alAt(rhsNd, 0), alSym("list")) {
				chg, rhs2 := xafXformNode(rhsNd, eb, flags)
				bi2 := func() any { if alTruthy(chg) { return xafItemWithNode(bi, xafMkListNode([]any{lhsIt, xafItemWithNode(rhsIt, rhs2)}, alAt(bnd, 2))) }; return bi }()
				return xafXformLetBnds(
					alTail(bitems),
					evalBound,
					nb,
					seqP,
					flags,
					alCons(bi2, acc),
					alOr(anyChg, func() any { return chg }),
				)
			} else {
				return xafXformLetBnds(alTail(bitems), evalBound, nb, seqP, flags, alCons(bi, acc), anyChg)
			}
		} else {
			return xafXformLetBnds(alTail(bitems), evalBound, curBound, seqP, flags, alCons(bi, acc), anyChg)
		}
	}
}

// Transform clause expressions, skipping the literal key in `case` but visiting the test in `cond`.
// local
func xafXformClauses(keepKey bool, cls [][]any, bound map[any]any, flags []any, acc [][]any, anyChg bool) (any, any) {
	if (cls == nil) {
		return anyChg, reverse(acc)
	} else {
		ci := alHead(cls)
		cnd := xafItemNode(ci)
		if (alEq(alAt(cnd, 0), alSym("list")) && ((!alTruthy(keepKey)) || pairp(alAt(cnd, 1)))) {
			items := alAt(cnd, 1)
			chg, body := xafXformItems(
	func() any { if alTruthy(keepKey) { return alTail(items) }; return items }(),
	bound,
	flags,
)
			ci2 := func() any {
				if alTruthy(chg) {
					return xafItemWithNode(
						ci,
						xafMkListNode(
							func() any { if alTruthy(keepKey) { return alCons(alHead(items), body) }; return body }(),
							alAt(cnd, 2),
						),
					)
				} else {
					return ci
				}
			}()
			return xafXformClauses(
				keepKey,
				alTail(cls),
				bound,
				flags,
				alCons(ci2, acc),
				alOr(anyChg, func() any { return chg }),
			)
		} else {
			return xafXformClauses(keepKey, alTail(cls), bound, flags, alCons(ci, acc), anyChg)
		}
	}
}

// Mark rewrite targets found in a pattern as shadowed in its clause.
// local
func xafBindPatSpecialsLoop(patNd any, bound map[any]any, names XafStrList) map[any]any {
	if (names == nil) {
		return bound
	} else {
		name := alHead(names)
		return xafBindPatSpecialsLoop(
			patNd,
			func() any { if alTruthy(xafMentionsSym(patNd, name)) { return alPut(bound, name, true) }; return bound }(),
			alTail(names),
		)
	}
}

// Keep formatter-introduced special forms from capturing pattern variables.
func xafBindPatSpecials(patNd any, bound any) any {
	return xafBindPatSpecialsLoop(patNd, bound, []any{"t", "cond", "and", "or", "->>", "let*"})
}

// Transform `match`/`recv-match` clause guards and bodies with pattern variables added to the bound map.
func xafXformMatchCls(cls any, bound any, flags any, acc any, anyChg any) (any, any) {
	if (cls == nil) {
		return anyChg, reverse(acc)
	} else {
		ci := alHead(cls)
		cnd := xafItemNode(ci)
		if (alEq(alAt(cnd, 0), alSym("list")) && pairp(alAt(cnd, 1)) && pairp(alTail(alAt(cnd, 1)))) {
			patNd := xafItemNode(alHead(alAt(cnd, 1)))
			b1 := xafBindPatSpecials(patNd, bound)
			b2 := func() any { if alTruthy(alAt(flags, 4)) { return xafBindPatVars(patNd, b1) }; return b1 }()
			rest := alTail(alAt(cnd, 1))
			if (alEqual(xafSymLow(xafItemNode(alHead(rest))), ":when") &&
				pairp(alTail(rest)) &&
				pairp(alTail(alTail(rest)))) {
				chg1, g2 := xafXformNode(xafItemNode(alHead(alTail(rest))), b2, flags)
				chg2, bd2 := xafXformItems(alTail(alTail(rest)), b2, flags)
				chg := alOr(chg1, func() any { return chg2 })
				ci2 := func() any {
					if alTruthy(chg) {
						return xafItemWithNode(
							ci,
							xafMkListNode(
								alCons(alHead(alAt(cnd, 1)), alCons(alHead(rest), alCons(xafItemWithNode(alHead(alTail(rest)), g2), bd2))),
								alAt(cnd, 2),
							),
						)
					} else {
						return ci
					}
				}()
				return xafXformMatchCls(
					alTail(cls),
					bound,
					flags,
					alCons(ci2, acc),
					alOr(anyChg, func() any { return chg }),
				)
			} else {
				chg, bd2 := xafXformItems(rest, b2, flags)
				ci2 := func() any { if alTruthy(chg) { return xafItemWithNode(ci, xafMkListNode(alCons(alHead(alAt(cnd, 1)), bd2), alAt(cnd, 2))) }; return ci }()
				return xafXformMatchCls(
					alTail(cls),
					bound,
					flags,
					alCons(ci2, acc),
					alOr(anyChg, func() any { return chg }),
				)
			}
		} else {
			return xafXformMatchCls(alTail(cls), bound, flags, alCons(ci, acc), anyChg)
		}
	}
}

// Orchestrate Tier 1 let-folding, iterative `let`/`let*` flattening, `->>` threading, and Tier 2 folding on let forms.
func xafXformLetForm(nd any, hn any, bound any, flags any) (any, any) {
	items := alAt(nd, 1)
	bndsIt := alHead(alTail(items))
	bndsNd := xafItemNode(bndsIt)
	body := alTail(alTail(items))
	isStar := alEqual(hn, "let*")
	if (!(alEq(alAt(bndsNd, 0), alSym("list")))) {
		return nil, nd
	} else {
		lt1Chg, lt1Nd := func() any { if (alTruthy(alAt(flags, 4)) && (!(alTruthy(alAt(flags, 5)))) && alEqual(hn, "let")) { return xafTryFoldLetT1(nd, bound, flags) }; return alValues(nil, nd) }()
		if alTruthy(lt1Chg) {
			return true, lt1Nd
		} else {
			flatChg, fnd := func() any {
	if (alTruthy(alAt(flags, 0)) &&
		(!(alHas(bound, "let*"))) &&
		(alEqual(hn, "let") || alEqual(hn, "let*"))) {
		return xafFlattenLetLoop(nd, nil, nil, nil, bound)
	} else {
		return alValues(nil, nd)
	}
}()
			fitems := alAt(fnd, 1)
			fhn := xafSymLow(xafItemNode(alHead(fitems)))
			fbndsIt := alHead(alTail(fitems))
			fbndsNd := xafItemNode(fbndsIt)
			fbody := alTail(alTail(fitems))
			fstar := alEqual(fhn, "let*")
			bchg, b2, nb := xafXformLetBnds(alAt(fbndsNd, 1), bound, bound, fstar, flags, nil, nil)
			bdchg, bd2 := xafXformItems(fbody, nb, flags)
			any1 := alOr(flatChg, func() any { return alOr(bchg, func() any { return bdchg }) })
			cur := func() any {
				if alTruthy(any1) {
					return xafMkListNode(
						alCons(alHead(fitems), alCons(xafItemWithNode(
							fbndsIt,
							func() any { if alTruthy(bchg) { return xafMkListNode(b2, alAt(fbndsNd, 2)) }; return fbndsNd }(),
						), bd2)),
						alAt(fnd, 2),
					)
				} else {
					return nd
				}
			}()
			flat2, fnd2 := func() any {
	if (alTruthy(bdchg) &&
		alTruthy(alAt(flags, 0)) &&
		(!(alHas(bound, "let*"))) &&
		(alEqual(fhn, "let") || alEqual(fhn, "let*"))) {
		return xafFlattenLetLoop(cur, nil, nil, nil, bound)
	} else {
		return alValues(nil, cur)
	}
}()
			any2 := alOr(any1, func() any { return flat2 })
			c2items := alAt(fnd2, 1)
			c2hn := xafSymLow(xafItemNode(alHead(c2items)))
			c2bnds := xafItemNode(alHead(alTail(c2items)))
			c2body := alTail(alTail(c2items))
			resChg, resNd := func() any {
	if (alTruthy(alAt(flags, 1)) &&
		alEqual(c2hn, "let*") &&
		pairp(c2body) &&
		(alTail(c2body) == nil) &&
		alEq(alAt(c2bnds, 0), alSym("list"))) {
		tchg, tnd := xafTryThreadLetstar(
	alHead(c2items),
	alHead(alTail(c2items)),
	alHead(c2body),
	alAt(fnd2, 2),
	bound,
)
		if alTruthy(tchg) {
			return alValues(true, tnd)
		} else {
			return alValues(any2, fnd2)
		}
	} else {
		return alValues(any2, fnd2)
	}
}()
			if (alTruthy(alAt(flags, 4)) && (!(alTruthy(alAt(flags, 5))))) {
				m2chg, m2nd := xafTryFoldT2(resNd, bound, nil)
				if alTruthy(m2chg) {
					return true, m2nd
				} else {
					return resChg, resNd
				}
			} else {
				return resChg, resNd
			}
		}
	}
}

// Orchestrate then-guard `and` folding, else-if `cond` flattening, and Tier 1/Tier 2 folding on `if` forms.
func xafXformIfForm(nd any, bound any, flags any) (any, any) {
	items := alAt(nd, 1)
	achg, a2 := xafXformItems(alTail(items), bound, flags)
	cur := func() any { if alTruthy(achg) { return xafMkListNode(alCons(alHead(items), a2), alAt(nd, 2)) }; return nd }()
	gchg, gnd := func() any { if alTruthy(alAt(flags, 3)) { return xafTryThenGuard(cur, bound) }; return alValues(nil, cur) }()
	cur2 := func() any { if alTruthy(gchg) { return gnd }; return cur }()
	cchg, cnd := func() any { if alTruthy(alAt(flags, 2)) { return xafTryElseifToCond(cur2, bound) }; return alValues(nil, cur2) }()
	cur3 := func() any { if alTruthy(cchg) { return cnd }; return cur2 }()
	any1 := alOr(achg, func() any { return alOr(gchg, func() any { return cchg }) })
	if ((!(alTruthy(alAt(flags, 4)))) || alTruthy(alAt(flags, 5))) {
		return any1, cur3
	} else {
		t1chg, t1nd := func() any { if alEqual(xafListHeadLow(cur3), "if") { return xafTryFoldIfT1(cur3, bound) }; return alValues(nil, cur3) }()
		if alTruthy(t1chg) {
			return true, t1nd
		} else {
			t2chg, t2nd := xafTryFoldT2(cur3, bound, nil)
			if alTruthy(t2chg) {
				return true, t2nd
			} else {
				return any1, cur3
			}
		}
	}
}

// Partition optional `-> RetType` and `!cap` annotations from a function definition's body items.
func xafSkipDefunHeader(rest any) (any, any) {
	h1 := func() any {
		if (pairp(rest) &&
			alEqual(xafSymLow(xafItemNode(alHead(rest))), "->") &&
			pairp(alTail(rest)) &&
			pairp(alTail(alTail(rest)))) {
			return []any{alHead(rest), alHead(alTail(rest))}
		} else {
			return nil
		}
	}()
	r1 := func() any { if (h1 == nil) { return rest }; return alTail(alTail(rest)) }()
	c0 := func() any { if (pairp(r1) && pairp(alTail(r1))) { return xafItemNode(alHead(r1)) }; return nil }()
	isCap := alAnd(
		(!(c0 == nil)),
		func() any {
			return alOr(
				alAnd(
					xafIsSymNode(c0),
					func() any {
						return ((alLen(alAt(c0, 2)) > 0) && (alAt(alAt(c0, 2), 0) == 33))
					},
				),
				func() any {
					return alAnd(
						alEq(alAt(c0, 0), alSym("list")),
						func() any {
							return alAnd(
								pairp(alAt(c0, 1)),
								func() any {
									return func() any {
										s := xafSymLow(xafItemNode(alHead(alAt(c0, 1))))
										return ((!(s == nil)) && (alLen(s) > 0) && (alAt(s, 0) == 33))
									}()
								},
							)
						},
					)
				},
			)
		},
	)
	if alTruthy(isCap) {
		return xafAppend(h1, []any{alHead(r1)}), alTail(r1)
	} else {
		return h1, r1
	}
}

// Partition an optional `-> RetType` return-type annotation from a `lambda` body list.
func xafSkipLambdaHeader(rest any) (any, any) {
	if (pairp(rest) &&
		alEqual(xafSymLow(xafItemNode(alHead(rest))), "->") &&
		pairp(alTail(rest)) &&
		pairp(alTail(alTail(rest)))) {
		return []any{alHead(rest), alHead(alTail(rest))}, alTail(alTail(rest))
	} else {
		return nil, rest
	}
}

// Separate leading `requires`/`ensures`/`decreases`/`invariant` contracts so formatting does not rewrite them.
func xafSkipDefunContracts(rest any, acc any) (any, any) {
	if (pairp(rest) && pairp(alTail(rest))) {
		hn := xafListHeadLow(xafItemNode(alHead(rest)))
		if (alEqual(hn, "requires") ||
			alEqual(hn, "ensures") ||
			alEqual(hn, "decreases") ||
			alEqual(hn, "invariant")) {
			return xafSkipDefunContracts(alTail(rest), alCons(alHead(rest), acc))
		} else {
			return reverse(acc), rest
		}
	} else {
		return reverse(acc), rest
	}
}

// Transform only the member definitions (`def`, `def-`, `defun`, `defun-local` with a body, fixed-arity or
// rest-symbol) of a `trait` or `impl` body; headers and bodyless declarations keep their source form.
// local
func xafXformTraitMembers(items any, bound any, flags any, acc any, anyChg any) (any, any) {
	if (items == nil) {
		return anyChg, reverse(acc)
	} else {
		it := alHead(items)
		nd := xafItemNode(it)
		xs := func() any { if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) { return alAt(nd, 1) }; return nil }()
		defp := alAnd(
			(!(xs == nil)),
			func() any {
				return alAnd(
					xafDefunHeadP(xafSymLow(xafItemNode(alHead(xs)))),
					func() any {
						return alAnd((xafListLen(xs) >= 4), func() any { return xafParamSpecNodeP(xafItemNode(nth(2, xs))) })
					},
				)
			},
		)
		if (defp == nil) {
			return xafXformTraitMembers(alTail(items), bound, flags, alCons(it, acc), anyChg)
		} else {
			chg, nd2 := xafXformNode(nd, bound, flags)
			it2 := func() any { if alTruthy(chg) { return xafItemWithNode(it, nd2) }; return it }()
			return xafXformTraitMembers(
				alTail(items),
				bound,
				flags,
				alCons(it2, acc),
				alOr(anyChg, func() any { return chg }),
			)
		}
	}
}

// Declaration-level handler for `(trait (C a) [:super ...] ...)` and `(impl [<constraints>] (C T) ...)`:
// never rewrite or fold the form itself, its header, or a bodyless method declaration; only descend into member bodies.
// local
func xafXformTraitImplForm(nd any, hn any, items any, bound any, flags any) any {
	hdr, members := xafSplitTraitImplHdr(hn, alTail(items))
	h0 := xafItemNode(alHead(hdr))
	b0 := func() any {
		if (alEqual(hn, "trait") &&
			alEq(alAt(h0, 0), alSym("list")) &&
			pairp(alAt(h0, 1)) &&
			pairp(alTail(alAt(h0, 1)))) {
			return alPut(bound, "__xaf_fn_tparams__", xafBindTparamsMap(alTail(alAt(h0, 1)), alMapGetOr(bound, "__xaf_fn_tparams__", map[any]any{})))
		} else if (alEqual(hn, "impl") &&
			pairp(alTail(hdr)) &&
			alEq(alAt(h0, 0), alSym("list")) &&
			pairp(alAt(h0, 1))) {
			return alPut(bound, "__xaf_fn_tparams__", xafBindTparamsMap(alAt(h0, 1), alMapGetOr(bound, "__xaf_fn_tparams__", map[any]any{})))
		} else {
			return bound
		}
	}()
	chg, ms := xafXformTraitMembers(members, b0, flags, nil, nil)
	return xafRetListIf(chg, alCons(alHead(items), xafAppend(hdr, ms)), alAt(nd, 2), nd)
}

// Top-level CST node transformer; folds discovered templates in preorder before descending.
func xafXformNode(nd any, bound any, flags any) (any, any) {
	if (alTruthy(alAt(flags, 5)) && alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
		head := xafItemNode(alHead(alAt(nd, 1)))
		name := xafSymLow(head)
		if ((name == nil) || alTruthy(xafDiscSkipFormP(name, bound)) || alTruthy(xafT2BadTmplHeadP(head))) {
			return xafXformNodeInner(nd, bound, flags)
		} else {
			folded, result := xafTryFoldT2(nd, bound, true)
			if alTruthy(folded) {
				return true, result
			} else {
				return xafXformNodeInner(nd, bound, flags)
			}
		}
	} else {
		return xafXformNodeInner(nd, bound, flags)
	}
}

// Check whether a head symbol belongs to the skip-untouched special/declaration forms (fast first-byte dispatch).
// local
func xafSkipHeadP(hn string, c0 int64) bool {
	__xar_case_k := c0
	switch __xar_case_k {
	case 113:
		return (alEqual(hn, "quote") || alEqual(hn, "quasiquote"))
	case 117:
		return (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing"))
	case 100:
		return (alEqual(hn, "defmacro") || alEqual(hn, "defstruct") || alEqual(hn, "data"))
	case 95:
		return alEqual(hn, "__xa_vec_lit")
	case 115:
		return alEqual(hn, "struct")
	case 101:
		return (alEqual(hn, "export") || alEqual(hn, "extern-c") || alEqual(hn, "export-c"))
	case 105:
		return alEqual(hn, "import")
	case 108:
		return alEqual(hn, "law")
	case 98:
		return alEqual(hn, "bidi-law")
	case 118:
		return alEqual(hn, "verify-theorem")
	default:
		return nil
	}
}

// Transform a normal function-call list node, skipping head inspection and `xaf-finish-list-node` in standard mode.
// local
func xafXformCallDefault(nd any, items any, bound any, flags any) (any, any) {
	if ((!(alTruthy(alAt(flags, 4)))) && (!(alEq(alAt(xafItemNode(alHead(items)), 0), alSym("list"))))) {
		chg, xs2 := xafXformItems(alTail(items), bound, flags)
		if alTruthy(chg) {
			return true, xafMkListNode(alCons(alHead(items), xs2), alAt(nd, 2))
		} else {
			return nil, nd
		}
	} else {
		chg, xs2 := xafXformItems(items, bound, flags)
		return xafFinishListNode(chg, xs2, alAt(nd, 2), nd, bound, flags)
	}
}

// Recognize a `def` or `lambda` parameter-list node: a parenthesized list, `nil`, or a bare rest symbol.
// local
func xafParamSpecNodeP(nd any) any {
	return alOr(alEq(alAt(nd, 0), alSym("list")), func() any { return xafIsSymNode(nd) })
}

// Extend `bmap` with all parameter names from a list, empty `nil`, or bare rest-symbol parameter spec.
// local
func xafBindParamSpec(nd any, bmap any) any {
	if alEq(alAt(nd, 0), alSym("list")) {
		return xafBindParamsMap(alAt(nd, 1), bmap)
	} else if alTruthy(xafIsSymNode(nd)) {
		s := alAt(nd, 2)
		if alEqual(s, "nil") {
			return bmap
		} else {
			return alPut(bmap, s, true)
		}
	} else {
		return bmap
	}
}

// Dispatch lexical-scope-aware AST transformations across all Alien special forms and function calls.
func xafXformNodeInner(nd any, bound any, flags any) any {
	k := alAt(nd, 0)
	if (!(alEq(k, alSym("list")))) {
		return alValues(nil, nd)
	} else {
		items := alAt(nd, 1)
		if (items == nil) {
			return alValues(nil, nd)
		} else {
			hn := xafSymLow(xafItemNode(alHead(items)))
			if ((hn == nil) || (alLen(hn) == 0)) {
				return xafXformCallDefault(nd, items, bound, flags)
			} else {
				c0 := alAt(hn, 0)
				if (alTruthy(xafSkipHeadP(hn, c0)) ||
					alTruthy(xafIsUserMacP(hn, bound)) ||
					(alTruthy(alAt(flags, 4)) &&
						(alEqual(hn, "requires") ||
							alEqual(hn, "ensures") ||
							alEqual(hn, "decreases") ||
							alEqual(hn, "invariant") ||
							alTruthy(xafIsT1ActiveHeadP(hn, bound))))) {
					return alValues(nil, nd)
				} else {
					__xar_case_k := c0
					switch __xar_case_k {
					case 100:
						if (alTruthy(xafDefunHeadP(hn)) &&
							(xafListLen(items) >= 4) &&
							alTruthy(xafParamSpecNodeP(xafItemNode(nth(2, items))))) {
							hdrNd := xafItemNode(alHead(alTail(items)))
							pNd := xafItemNode(nth(2, items))
							b1 := func() any {
								if (alEq(alAt(hdrNd, 0), alSym("list")) && pairp(alAt(hdrNd, 1)) && pairp(alTail(alAt(hdrNd, 1)))) {
									return alPut(bound, "__xaf_fn_tparams__", xafBindTparamsMap(
										alTail(alAt(hdrNd, 1)),
										alMapGetOr(bound, "__xaf_fn_tparams__", map[any]any{}),
									))
								} else {
									return bound
								}
							}()
							b2 := xafBindParamSpec(pNd, b1)
							hdr, rest1 := xafSkipDefunHeader(alTail(alTail(alTail(items))))
							ctrs, body := xafSkipDefunContracts(rest1, nil)
							chg, body2 := xafXformItems(body, b2, flags)
							return xafRetListIf(
								chg,
								alCons(alHead(items), alCons(alHead(alTail(items)), alCons(nth(2, items), xafAppend(hdr, xafAppend(ctrs, body2))))),
								alAt(nd, 2),
								nd,
							)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					case 109:
						if (alEqual(hn, "module") && (xafListLen(items) >= 3)) {
							modn := xafSymLow(xafItemNode(alHead(alTail(items))))
							mmacs := xafCollectModMacs(alTail(alTail(items)), nil)
							mtypes := alGet(bound, "__xaf_mtypes__")
							mb00 := xafAddMacNames(nil, mmacs, bound)
							mb0 := func() any { if ((!(modn == nil)) && (!(mtypes == nil)) && alHas(mtypes, modn)) { return alPut(mb00, "__xaf_types__", alGet(mtypes, modn)) }; return mb00 }()
							if alTruthy(alAt(flags, 4)) {
								mmods := alGet(bound, "__xaf_mmods__")
								mexports := alGet(bound, "__xaf_mexports__")
								ftd := alGet(bound, "__xaf_file_topdefs__")
								mfctx := xafBuildFoldCtxInit(alTail(alTail(items)), true, ftd)
								maconf := xafCollectAliasConflicts(alTail(alTail(items)), mmods, map[any]any{})
								mb := alPut(mb0, "__xaf_fold_ctx__", mfctx)
								chg, b2 := xafXformScopeItems(alTail(alTail(items)), mb, flags, mmods, mexports, maconf, nil, nil)
								return xafRetListIf(chg, alCons(alHead(items), alCons(alHead(alTail(items)), b2)), alAt(nd, 2), nd)
							} else {
								chg, b2 := xafXformDeclItems(alTail(alTail(items)), mb0, flags, nil, nil)
								return xafRetListIf(chg, alCons(alHead(items), alCons(alHead(alTail(items)), b2)), alAt(nd, 2), nd)
							}
						} else if (alEqual(hn, "mv-let") &&
							(xafListLen(items) >= 4) &&
							alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
							vitems := alAt(xafItemNode(alHead(alTail(items))), 1)
							b2 := xafBindParamsMap(vitems, bound)
							chg1, p2 := xafXformNode(xafItemNode(nth(2, items)), bound, flags)
							chg2, bd2 := xafXformItems(alTail(alTail(alTail(items))), b2, flags)
							return xafFinishListNode(
								alOr(chg1, func() any { return chg2 }),
								alCons(alHead(items), alCons(alHead(alTail(items)), alCons(xafItemWithNode(nth(2, items), p2), bd2))),
								alAt(nd, 2),
								nd,
								bound,
								flags,
							)
						} else if (alEqual(hn, "match") && (xafListLen(items) >= 2)) {
							chg1, s2 := xafXformNode(xafItemNode(alHead(alTail(items))), bound, flags)
							chg2, c2 := xafXformMatchCls(alTail(alTail(items)), bound, flags, nil, nil)
							return xafFinishListNode(
								alOr(chg1, func() any { return chg2 }),
								alCons(alHead(items), alCons(xafItemWithNode(alHead(alTail(items)), s2), c2)),
								alAt(nd, 2),
								nd,
								bound,
								flags,
							)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					case 108:
						if ((alEqual(hn, "let") || alEqual(hn, "let*")) && (xafListLen(items) >= 3)) {
							return xafXformLetForm(nd, hn, bound, flags)
						} else if (alEqual(hn, "lambda") &&
							(xafListLen(items) >= 3) &&
							alTruthy(xafParamSpecNodeP(xafItemNode(alHead(alTail(items)))))) {
							b2 := xafBindParamSpec(xafItemNode(alHead(alTail(items))), bound)
							lhdr, lbody := xafSkipLambdaHeader(alTail(alTail(items)))
							chg, bd2 := xafXformItems(lbody, b2, flags)
							return xafFinishListNode(
								chg,
								alCons(alHead(items), alCons(alHead(alTail(items)), xafAppend(lhdr, bd2))),
								alAt(nd, 2),
								nd,
								bound,
								flags,
							)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					case 112:
						if (alEqual(hn, "par-let") && (xafListLen(items) >= 3)) {
							return xafXformLetForm(nd, hn, bound, flags)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					case 98:
						if (alEqual(hn, "bind") &&
							(xafListLen(items) >= 4) &&
							alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
							vitems := alAt(xafItemNode(alHead(alTail(items))), 1)
							b2 := xafBindParamsMap(vitems, bound)
							chg1, p2 := xafXformNode(xafItemNode(nth(2, items)), bound, flags)
							chg2, bd2 := xafXformItems(alTail(alTail(alTail(items))), b2, flags)
							return xafFinishListNode(
								alOr(chg1, func() any { return chg2 }),
								alCons(alHead(items), alCons(alHead(alTail(items)), alCons(xafItemWithNode(nth(2, items), p2), bd2))),
								alAt(nd, 2),
								nd,
								bound,
								flags,
							)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					case 105:
						if alEqual(hn, "if") {
							return xafXformIfForm(nd, bound, flags)
						} else if (alEqual(hn, "impl") && (alGet(bound, hn) == nil) && (xafListLen(items) >= 2)) {
							return xafXformTraitImplForm(nd, hn, items, bound, flags)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					case 116:
						if (alEqual(hn, "trait") && (alGet(bound, hn) == nil) && (xafListLen(items) >= 2)) {
							return xafXformTraitImplForm(nd, hn, items, bound, flags)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					case 99:
						if alEqual(hn, "cond") {
							chg, cls2 := xafXformClauses(nil, alTail(items), bound, flags, nil, nil)
							return xafFinishListNode(chg, alCons(alHead(items), cls2), alAt(nd, 2), nd, bound, flags)
						} else if (alEqual(hn, "case") && (xafListLen(items) >= 2)) {
							chg1, k2 := xafXformNode(xafItemNode(alHead(alTail(items))), bound, flags)
							chg2, c2 := xafXformClauses(true, alTail(alTail(items)), bound, flags, nil, nil)
							return xafFinishListNode(
								alOr(chg1, func() any { return chg2 }),
								alCons(alHead(items), alCons(xafItemWithNode(alHead(alTail(items)), k2), c2)),
								alAt(nd, 2),
								nd,
								bound,
								flags,
							)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					case 114:
						if alEqual(hn, "recv-match") {
							chg, c2 := xafXformMatchCls(alTail(items), bound, flags, nil, nil)
							return xafFinishListNode(chg, alCons(alHead(items), c2), alAt(nd, 2), nd, bound, flags)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					case 45:
						if (alEqual(hn, "->>") && pairp(alTail(items))) {
							chg1, init2 := xafXformNode(xafItemNode(alHead(alTail(items))), bound, flags)
							chg2, steps2 := xafXformThreadSteps(alTail(alTail(items)), bound, flags, nil, nil)
							return xafFinishListNode(
								alOr(chg1, func() any { return chg2 }),
								alCons(alHead(items), alCons(func() any { if alTruthy(chg1) { return xafItemWithNode(alHead(alTail(items)), init2) }; return alHead(alTail(items)) }(), steps2)),
								alAt(nd, 2),
								nd,
								bound,
								flags,
							)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					case 97, 111:
						if (alTruthy(alAt(flags, 3)) &&
							(alEqual(hn, "and") || alEqual(hn, "or")) &&
							(!(alHas(bound, hn))) &&
							pairp(alTail(items))) {
							achg, a2 := xafXformItems(alTail(items), bound, flags)
							fchg, flatA, ftrail := xafFlattenAndorItems(a2, hn, nil, nil, alAt(nd, 2), nil)
							return xafFinishListNode(
								alOr(achg, func() any { return fchg }),
								alCons(alHead(items), flatA),
								ftrail,
								nd,
								bound,
								flags,
							)
						} else {
							return xafXformCallDefault(nd, items, bound, flags)
						}
					default:
						return xafXformCallDefault(nd, items, bound, flags)
					}
				}
			}
		}
	}
}

// Splice nested same-operator `(and ...)` or `(or ...)` children while preserving comments and skipping 0-arg forms.
func xafFlattenAndorItems(items any, op any, acc any, accTrail any, origTrail any, chg any) (any, any, any) {
	if (items == nil) {
		return chg, reverse(acc), xafAppend(accTrail, origTrail)
	} else {
		it := alHead(items)
		nd := xafItemNode(it)
		if (alEqual(xafListHeadLow(nd), op) && pairp(alTail(alAt(nd, 1)))) {
			cargs := alTail(alAt(nd, 1))
			lead := xafAppend(xafStripBlankTriv(xafItemTriv(it), nil), xafItemExtraCmts(alHead(alAt(nd, 1))))
			eol := xafItemEol(it)
			cargs2 := func() any { if (lead == nil) { return cargs }; return alCons(xafPrependTrivToItem(lead, alHead(cargs)), alTail(cargs)) }()
			ctrail0 := xafStripBlankTriv(alAt(nd, 2), nil)
			ctrail := func() any { if (alLen(eol) > 0) { return xafAppend(ctrail0, []any{alCons(alSym("cmt"), eol)}) }; return ctrail0 }()
			rem := alTail(items)
			if (pairp(rem) && (!(ctrail == nil))) {
				return xafFlattenAndorItems(
					alCons(xafPrependTrivToItem(ctrail, alHead(rem)), alTail(rem)),
					op,
					xafRevAppend(cargs2, acc),
					accTrail,
					origTrail,
					true,
				)
			} else {
				return xafFlattenAndorItems(
					rem,
					op,
					xafRevAppend(cargs2, acc),
					xafAppend(accTrail, ctrail),
					origTrail,
					true,
				)
			}
		} else {
			return xafFlattenAndorItems(alTail(items), op, alCons(it, acc), accTrail, origTrail, chg)
		}
	}
}

// Scan string literal state across [i, end)
// Count leading ASCII space characters on a line to compute relative indentation shifts.
func xafCountLeadSpaces(s any, i any, n any) any {
	if (i >= n) {
		return 0
	} else if (alAt(s, i) == 32) {
		return alWrap((1 + xafCountLeadSpaces(s, alWrap((i + 1)), n)))
	} else {
		return 0
	}
}

// Shift indentation of subsequent lines in a verbatim span while leaving multi-line string/|symbol| bodies untouched.
func xafReindentLines(s any, i any, n any, delta any, instr any, acc any) any {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		nl := bytesFindByte(s, i, 10)
		lend := func() any { if (nl < 0) { return n }; return nl }()
		nxt := func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }()
		line := alSub(s, i, lend)
		nlS := func() any { if (nl < 0) { return "" }; return "\n" }()
		instr2 := xafScanMode(s, i, lend, instr, nil)
		if (alTruthy(xafLitP(instr)) || (alLen(line) == 0)) {
			return xafReindentLines(s, nxt, n, delta, instr2, alCons(alCat(line, nlS), acc))
		} else {
			lsp := xafCountLeadSpaces(s, i, lend)
			nind := alWrap((lsp + delta))
			cind := func() any { if (nind < 0) { return 0 }; return nind }()
			rest := alSub(s, alWrap((i + lsp)), lend)
			return xafReindentLines(s, nxt, n, delta, instr2, alCons(alCat(xafSpaces(cind), rest, nlS), acc))
		}
	}
}

// Emit an untouched source span verbatim, reindenting continuation lines only when its starting column changed.
func xafReindentSpan(src any, st any, en any, oldCol any, newCol any) any {
	raw := alSub(src, st, en)
	if ((oldCol == newCol) || (!alTruthy(xafHasNl(raw)))) {
		return raw
	} else {
		nl := bytesFindByte(raw, 0, 10)
		first := alSub(raw, 0, alWrap((nl + 1)))
		instr1 := xafScanMode(raw, 0, nl, nil, nil)
		delta := alWrap((newCol - oldCol))
		return alCat(first, xafReindentLines(raw, alWrap((nl + 1)), alLen(raw), delta, instr1, nil))
	}
}

// Render leading blank lines and `;` comments aligned to the target column.
func xafEmitTriv(triv any, col any, acc any) any {
	if (triv == nil) {
		return bytesConcat(reverse(acc))
	} else {
		t0 := alHead(triv)
		if alEq(alHead(t0), alSym("blank")) {
			return xafEmitTriv(alTail(triv), col, alCons("\n", acc))
		} else {
			return xafEmitTriv(alTail(triv), col, alCons(alCat(xafSpaces(col), alTail(t0), "\n"), acc))
		}
	}
}

// Close a formatted S-expression, breaking onto a new indented line if trailing comments are present.
func xafEmitClose(bodyS any, trail any, col any) any {
	trS := xafEmitTriv(xafStripBlankTriv(trail, nil), col, nil)
	needNl := alOr((alLen(trS) > 0), func() any { return xafHasTrailingLineCmt(bodyS) })
	if alTruthy(needNl) {
		return alCat(bodyS, "\n", trS, xafSpaces(col), ")")
	} else {
		return alCat(bodyS, ")")
	}
}

// Emit a CST item's node followed by any attached same-line EOL comment.
func xafEmitItemBody(src any, it any, col any) any {
	s := xafEmitNode(src, xafItemNode(it), col)
	eol := xafItemEol(it)
	if (alLen(eol) > 0) {
		return alCat(s, " ", eol)
	} else {
		return s
	}
}

// Render a sequence of CST items one per line aligned to a common column.
func xafEmitLinesLoop(src any, items any, col any, acc any) any {
	if (items == nil) {
		return bytesConcat(reverse(acc))
	} else {
		it := alHead(items)
		tr := xafEmitTriv(xafItemTriv(it), col, nil)
		bs := xafEmitItemBody(src, it, col)
		sep := func() any { if (alTail(items) == nil) { return "" }; return "\n" }()
		return xafEmitLinesLoop(src, alTail(items), col, alCons(alCat(tr, xafSpaces(col), bs, sep), acc))
	}
}

// Render `let`/`let*` binding pairs aligned under the opening binding paren, keeping comments intact.
func xafEmitLetBnds(src any, bitems any, bcol any, acc any, firstp any) any {
	if (bitems == nil) {
		return bytesConcat(reverse(acc))
	} else {
		it := alHead(bitems)
		tr := xafEmitTriv(xafItemTriv(it), bcol, nil)
		bs := xafEmitItemBody(src, it, bcol)
		sep := func() any { if (alTail(bitems) == nil) { return "" }; return "\n" }()
		if (alTruthy(firstp) && (alLen(tr) == 0)) {
			return xafEmitLetBnds(src, alTail(bitems), bcol, alCons(alCat(bs, sep), acc), nil)
		} else {
			pfx := func() any { if alTruthy(firstp) { return alCat("\n", tr, xafSpaces(bcol)) }; return alCat(tr, xafSpaces(bcol)) }()
			return xafEmitLetBnds(src, alTail(bitems), bcol, alCons(alCat(pfx, bs, sep), acc), nil)
		}
	}
}

// Render one `cond` clause inline if short and comment-free, otherwise as a multi-line indented block.
func xafEmitCondClause(src any, ci any, col any) any {
	cnd := xafItemNode(ci)
	tr := xafEmitTriv(xafItemTriv(ci), col, nil)
	eol := xafItemEol(ci)
	eolS := func() any { if (alLen(eol) > 0) { return alCat(" ", eol) }; return "" }()
	if (!(alEq(alAt(cnd, 0), alSym("list")))) {
		return alCat(tr, xafSpaces(col), xafEmitNode(src, cnd, col), eolS)
	} else {
		citems := alAt(cnd, 1)
		if ((citems == nil) || (xafNodeStart(cnd) >= 0)) {
			return alCat(tr, xafSpaces(col), xafEmitNode(src, cnd, col), eolS)
		} else if (xafListLen(citems) == 2) {
			tIt := alHead(citems)
			bIt := alHead(alTail(citems))
			tTr := xafStripBlankTriv(xafItemTriv(tIt), nil)
			ts := xafEmitItemBody(src, tIt, alWrap((col + 1)))
			bTr := xafItemTriv(bIt)
			bsInline := xafEmitItemBody(src, bIt, (col + 2 + alLen(ts)))
			inlineOk := ((tTr == nil) &&
				(bTr == nil) &&
				(alAt(cnd, 2) == nil) &&
				(!alTruthy(xafHasNl(ts))) &&
				(!alTruthy(xafHasTrailingLineCmt(ts))) &&
				(!alTruthy(xafHasNl(bsInline))) &&
				(!alTruthy(xafHasTrailingLineCmt(bsInline))) &&
				((col + 3 + alLen(ts) + alLen(bsInline)) <= 78))
			if alTruthy(inlineOk) {
				return alCat(tr, xafSpaces(col), "(", ts, " ", bsInline, ")", eolS)
			} else {
				bcol := alWrap((col + 1))
				ttrS := xafEmitTriv(tTr, bcol, nil)
				tHdr := func() any { if (tTr == nil) { return alCat("(", ts) }; return alCat("(\n", ttrS, xafSpaces(bcol), ts) }()
				btrS := xafEmitTriv(bTr, bcol, nil)
				bs := xafEmitItemBody(src, bIt, bcol)
				inner := alCat(tHdr, "\n", btrS, xafSpaces(bcol), bs)
				return alCat(tr, xafSpaces(col), xafEmitClose(inner, alAt(cnd, 2), bcol), eolS)
			}
		} else {
			tIt := alHead(citems)
			tTr := xafStripBlankTriv(xafItemTriv(tIt), nil)
			bcol := alWrap((col + 1))
			ts := xafEmitItemBody(src, tIt, bcol)
			tHdr := func() any { if (tTr == nil) { return alCat("(", ts) }; return alCat("(\n", xafEmitTriv(tTr, bcol, nil), xafSpaces(bcol), ts) }()
			restS := xafEmitLinesLoop(src, alTail(citems), bcol, nil)
			inner := alCat(tHdr, "\n", restS)
			return alCat(tr, xafSpaces(col), xafEmitClose(inner, alAt(cnd, 2), bcol), eolS)
		}
	}
}

// Render all clauses of a `cond` form separated by newlines.
func xafEmitCondClauses(src any, cls any, col any, acc any) any {
	if (cls == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := xafEmitCondClause(src, alHead(cls), col)
		sep := func() any { if (alTail(cls) == nil) { return "" }; return "\n" }()
		return xafEmitCondClauses(src, alTail(cls), col, alCons(alCat(s, sep), acc))
	}
}

// Scan backward for `/` to separate module prefixes from base symbol names.
func xafFindLastSlash(s any, i any) any {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 47) {
		return i
	} else {
		return xafFindLastSlash(s, alWrap((i - 1)))
	}
}

// Strip any `mod/` qualifier from a symbol to recognize aliased Tier 1 layout forms.
func xafBaseSymName(hn any) any {
	if (hn == nil) {
		return nil
	} else {
		sl := xafFindLastSlash(hn, alWrap((alLen(hn) - 1)))
		if (sl < 0) {
			return hn
		} else {
			return alSub(hn, alWrap((sl + 1)), alLen(hn))
		}
	}
}

// Try rendering call arguments onto one line; return nil if any argument has comments or newlines.
func xafEmitInlineArgs(src any, items any, col any, acc any) any {
	if (items == nil) {
		return bytesConcat(reverse(acc))
	} else {
		it := alHead(items)
		tr := xafItemTriv(it)
		eol := xafItemEol(it)
		s := xafEmitNode(src, xafItemNode(it), col)
		if ((!(tr == nil)) || (alLen(eol) > 0) || alTruthy(xafHasNl(s))) {
			return nil
		} else {
			return xafEmitInlineArgs(src, alTail(items), (col + 1 + alLen(s)), alCons(alCat(" ", s), acc))
		}
	}
}

// Render a function definition's optional `-> RetType` and `!cap` annotations inline when single-line, or cleanly aligned when multiline.
func xafEmitDefunHdr(src any, hdr any, col any, hdrCol any) any {
	if (hdr == nil) {
		return ""
	} else {
		hs := xafEmitInlineArgs(src, hdr, hdrCol, nil)
		if (!(hs == nil)) {
			return hs
		} else {
			hcol := alWrap((col + 2))
			aIt := alHead(hdr)
			if (pairp(alTail(hdr)) &&
				alEqual(xafSymLow(xafItemNode(aIt)), "->") &&
				(alLen(xafItemEol(aIt)) == 0) &&
				(xafItemTriv(alHead(alTail(hdr))) == nil)) {
				aTr := xafEmitTriv(xafItemTriv(aIt), hcol, nil)
				rS := xafEmitItemBody(src, alHead(alTail(hdr)), alWrap((hcol + 3)))
				rest := alTail(alTail(hdr))
				restS := func() any { if (rest == nil) { return "" }; return alCat("\n", xafEmitLinesLoop(src, rest, hcol, nil)) }()
				return alCat("\n", aTr, xafSpaces(hcol), "-> ", rS, restS)
			} else {
				return alCat("\n", xafEmitLinesLoop(src, hdr, hcol, nil))
			}
		}
	}
}

// Render additional `trait` (`:super <arg>`) or parameterized `impl` (`<trait-app>`) header items
// on the opening line when comment-free, breaking to `col + 2` only for leading trivia or prior EOL comments.
// local
func xafEmitTraitHdrRest(src string, items [][]any, col int64, curCol int64, acc XafStrList) string {
	if (items == nil) {
		return bytesConcat(reverse(acc))
	} else {
		it := alHead(items)
		tr := xafItemTriv(it)
		eol := xafItemEol(it)
		needNl := ((curCol < 0) || (!(tr == nil)))
		icol := func() any { if alTruthy(needNl) { return alWrap((col + 2)) }; return alWrap((curCol + 1)) }()
		pfx := func() any { if alTruthy(needNl) { return alCat("\n", xafEmitTriv(tr, icol, nil), xafSpaces(icol)) }; return " " }()
		bs := xafEmitItemBody(src, it, icol)
		nextCol := func() any { if ((alLen(eol) > 0) || alTruthy(xafHasNl(bs))) { return -1 }; return alWrap((icol + alLen(bs))) }()
		return xafEmitTraitHdrRest(src, alTail(items), col, nextCol, alCons(alCat(pfx, bs), acc))
	}
}

// Wave-T11 trait and impl arm of `xaf-emit-node`: lays out a `trait`/`impl` form's header items and its members,
// keeping the first header item on the head line when it carries no leading trivia.
func xafEmitTraitImpl(src any, hn any, args any, hdS any, trail any, col any) any {
	hdr, members := xafSplitTraitImplHdr(hn, args)
	a0 := alHead(hdr)
	hdrS := func() any {
		if (xafItemTriv(a0) == nil) {
			a0Col := (col + alLen(hn) + 2)
			a0S := xafEmitItemBody(src, a0, a0Col)
			endCol := func() any { if ((alLen(xafItemEol(a0)) > 0) || alTruthy(xafHasNl(a0S))) { return -1 }; return alWrap((a0Col + alLen(a0S))) }()
			return alCat(" ", a0S, xafEmitTraitHdrRest(src, alTail(hdr), col, endCol, nil))
		} else {
			return xafEmitTraitHdrRest(src, hdr, col, -1, nil)
		}
	}()
	restS := func() any { if (members == nil) { return "" }; return alCat("\n", xafEmitLinesLoop(src, members, alWrap((col + 2)), nil)) }()
	return xafEmitClose(alCat("(", hdS, hdrS, restS), trail, alWrap((col + 2)))
}

// Pretty-print a CST node: verbatim-reindent unmodified spans and lay out rewritten forms cleanly.
func xafEmitNode(src any, nd any, col any) any {
	st := xafNodeStart(nd)
	if (st >= 0) {
		return xafReindentSpan(src, st, xafNodeEnd(nd), xafNodeCol(nd), col)
	} else {
		k := alAt(nd, 0)
		if alEq(k, alSym("atom")) {
			return alAt(nd, 1)
		} else if alEq(k, alSym("quote")) {
			qi := alAt(nd, 2)
			qtr := xafStripBlankTriv(xafItemTriv(qi), nil)
			if (qtr == nil) {
				return alCat(alAt(nd, 1), xafEmitItemBody(src, qi, alWrap((col + alLen(alAt(nd, 1))))))
			} else {
				return alCat(alAt(nd, 1), "\n", xafEmitTriv(qtr, col, nil), xafSpaces(col), xafEmitItemBody(src, qi, col))
			}
		} else if alEq(k, alSym("dot")) {
			items := alAt(nd, 1)
			tailIt := alAt(nd, 2)
			trail := alAt(nd, 3)
			inlHd := func() any { if (trail == nil) { return xafEmitInlineArgs(src, items, alWrap((col + 1)), nil) }; return nil }()
			tTr := xafItemTriv(tailIt)
			tEol := xafItemEol(tailIt)
			tS := func() any { if ((!(inlHd == nil)) && (tTr == nil) && (alLen(tEol) == 0)) { return xafEmitNode(src, xafItemNode(tailIt), (col + 4 + alLen(inlHd))) }; return nil }()
			if ((!(inlHd == nil)) &&
				(!(tS == nil)) &&
				(!alTruthy(xafHasNl(tS))) &&
				((col + 5 + alLen(inlHd) + alLen(tS)) <= 80)) {
				return alCat("(", alSub(inlHd, 1, alLen(inlHd)), " . ", tS, ")")
			} else {
				bcol := alWrap((col + 2))
				hdS := xafEmitLinesLoop(src, items, bcol, nil)
				tTrS := xafEmitTriv(tTr, bcol, nil)
				tBs := xafEmitItemBody(src, tailIt, alWrap((bcol + 2)))
				return xafEmitClose(alCat("(\n", hdS, "\n", tTrS, xafSpaces(bcol), ". ", tBs), trail, bcol)
			}
		} else if alEq(k, alSym("vec")) {
			items := alAt(nd, 1)
			trail := alAt(nd, 2)
			if (items == nil) {
				return xafEmitClose("#(", trail, alWrap((col + 2)))
			} else {
				inl := func() any { if (trail == nil) { return xafEmitInlineArgs(src, items, alWrap((col + 2)), nil) }; return nil }()
				if ((!(inl == nil)) && ((col + 2 + alLen(inl)) <= 78)) {
					return alCat("#(", alSub(inl, 1, alLen(inl)), ")")
				} else {
					return xafEmitClose(
						alCat("#(\n", xafEmitLinesLoop(src, items, alWrap((col + 2)), nil)),
						trail,
						alWrap((col + 2)),
					)
				}
			}
		} else if alEq(k, alSym("list")) {
			items := alAt(nd, 1)
			trail := alAt(nd, 2)
			if (items == nil) {
				return xafEmitClose("(", trail, alWrap((col + 2)))
			} else {
				hdIt := alHead(items)
				hdNd := xafItemNode(hdIt)
				hn := xafSymLow(hdNd)
				args := alTail(items)
				hdS := xafEmitNode(src, hdNd, alWrap((col + 1)))
				if alTruthy(xafItemHasCmtsP(hdIt)) {
					hdTr := xafStripBlankTriv(xafItemTriv(hdIt), nil)
					hdB := xafEmitItemBody(
						src,
						hdIt,
						func() any { if (hdTr == nil) { return alWrap((col + 1)) }; return alWrap((col + 2)) }(),
					)
					pfx := func() any { if (hdTr == nil) { return alCat("(", hdB) }; return alCat("(\n", xafEmitTriv(hdTr, alWrap((col + 2)), nil), xafSpaces(alWrap((col + 2))), hdB) }()
					restS := func() any { if (args == nil) { return "" }; return alCat("\n", xafEmitLinesLoop(src, args, alWrap((col + 2)), nil)) }()
					return xafEmitClose(alCat(pfx, restS), trail, alWrap((col + 2)))
				} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
					pairp(args) &&
					pairp(alTail(args)) &&
					alEq(alAt(xafItemNode(alHead(args)), 0), alSym("list"))) {
					bndsIt := alHead(args)
					bndsNd := xafItemNode(bndsIt)
					bitems := alAt(bndsNd, 1)
					bndsTr := xafStripBlankTriv(xafItemTriv(bndsIt), nil)
					bndsEol := xafItemEol(bndsIt)
					bndsEolS := func() any { if (alLen(bndsEol) > 0) { return alCat(" ", bndsEol) }; return "" }()
					bcol := func() any { if (bndsTr == nil) { return (col + alLen(hn) + 3) }; return alWrap((col + 3)) }()
					bstr := func() any { if (bitems == nil) { return xafEmitClose("(", alAt(bndsNd, 2), bcol) }; return xafEmitClose(alCat("(", xafEmitLetBnds(src, bitems, bcol, nil, true)), alAt(bndsNd, 2), bcol) }()
					bodyS := xafEmitLinesLoop(src, alTail(args), alWrap((col + 2)), nil)
					inner := func() any { if (bndsTr == nil) { return alCat("(", hdS, " ", bstr, bndsEolS, "\n", bodyS) }; return alCat("(", hdS, "\n", xafEmitTriv(bndsTr, alWrap((col + 2)), nil), xafSpaces(alWrap((col + 2))), bstr, bndsEolS, "\n", bodyS) }()
					return xafEmitClose(inner, trail, alWrap((col + 2)))
				} else if (alEqual(hn, "->>") && pairp(args)) {
					initIt := alHead(args)
					steps := alTail(args)
					initTr := xafStripBlankTriv(xafItemTriv(initIt), nil)
					initS := xafEmitItemBody(src, initIt, alWrap((col + 5)))
					if (steps == nil) {
						if (initTr == nil) {
							return xafEmitClose(alCat("(->> ", initS), trail, alWrap((col + 2)))
						} else {
							return xafEmitClose(
								alCat("(->>\n", xafEmitTriv(initTr, alWrap((col + 2)), nil), xafSpaces(alWrap((col + 2))), xafEmitItemBody(src, initIt, alWrap((col + 2)))),
								trail,
								alWrap((col + 2)),
							)
						}
					} else {
						stS := xafEmitLinesLoop(src, steps, alWrap((col + 2)), nil)
						hdr := func() any { if ((initTr == nil) && (!alTruthy(xafHasNl(initS)))) { return alCat("(->> ", initS, "\n") }; return alCat("(->>\n", xafEmitTriv(initTr, alWrap((col + 2)), nil), xafSpaces(alWrap((col + 2))), xafEmitItemBody(src, initIt, alWrap((col + 2))), "\n") }()
						return xafEmitClose(alCat(hdr, stS), trail, alWrap((col + 2)))
					}
				} else if alEqual(hn, "cond") {
					if (args == nil) {
						return xafEmitClose("(cond", trail, alWrap((col + 2)))
					} else {
						cs := xafEmitCondClauses(src, args, alWrap((col + 2)), nil)
						return xafEmitClose(alCat("(cond\n", cs), trail, alWrap((col + 2)))
					}
				} else if (alEqual(hn, "if") && (xafListLen(args) >= 2)) {
					tIt := alHead(args)
					tS := xafEmitItemBody(src, tIt, alWrap((col + 4)))
					tTr := xafStripBlankTriv(xafItemTriv(tIt), nil)
					bS := xafEmitLinesLoop(src, alTail(args), alWrap((col + 2)), nil)
					hdr := func() any { if (tTr == nil) { return alCat("(if ", tS, "\n") }; return alCat("(if\n", xafEmitTriv(tTr, alWrap((col + 2)), nil), xafSpaces(alWrap((col + 2))), xafEmitItemBody(src, tIt, alWrap((col + 2))), "\n") }()
					return xafEmitClose(alCat(hdr, bS), trail, alWrap((col + 2)))
				} else if (alTruthy(xafDefunHeadP(hn)) &&
					(xafListLen(args) >= 3) &&
					(!alTruthy(xafItemHasCmtsP(alHead(args)))) &&
					(!alTruthy(xafItemHasCmtsP(alHead(alTail(args)))))) {
					hdr, body := xafSkipDefunHeader(alTail(alTail(args)))
					nmCol := (col + alLen(hn) + 2)
					nmS := xafEmitItemBody(src, alHead(args), nmCol)
					nmMl := xafHasNl(nmS)
					psCol := func() any { if alTruthy(nmMl) { return alWrap((col + 2)) }; return alWrap((alWrap((nmCol + alLen(nmS))) + 1)) }()
					psSep := func() any { if alTruthy(nmMl) { return alCat("\n", xafSpaces(psCol)) }; return " " }()
					psS := xafEmitItemBody(src, alHead(alTail(args)), psCol)
					hdrCol := func() any { if alTruthy(xafHasNl(psS)) { return alWrap((col + 2)) }; return alWrap((alWrap((psCol + alLen(psS))) + 1)) }()
					hdrS := xafEmitDefunHdr(src, hdr, col, hdrCol)
					bS := xafEmitLinesLoop(src, body, alWrap((col + 2)), nil)
					return xafEmitClose(alCat("(", hdS, " ", nmS, psSep, psS, hdrS, "\n", bS), trail, alWrap((col + 2)))
				} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) &&
					(xafListLen(args) >= 3) &&
					(!alTruthy(xafItemHasCmtsP(alHead(args))))) {
					vsS := xafEmitItemBody(src, alHead(args), (col + alLen(hn) + 2))
					prIt := alHead(alTail(args))
					prS := xafEmitItemBody(src, prIt, (col + alLen(hn) + 3 + alLen(vsS)))
					bS := xafEmitLinesLoop(src, alTail(alTail(args)), alWrap((col + 2)), nil)
					hdr := func() any {
						if ((xafItemTriv(prIt) == nil) &&
							(!alTruthy(xafHasNl(prS))) &&
							((col + alLen(hn) + 4 + alLen(vsS) + alLen(prS)) <= 84)) {
							return alCat("(", hdS, " ", vsS, " ", prS, "\n")
						} else {
							return alCat("(", hdS, " ", vsS, "\n", xafEmitTriv(xafItemTriv(prIt), alWrap((col + 2)), nil), xafSpaces(alWrap((col + 2))), xafEmitItemBody(src, prIt, alWrap((col + 2))), "\n")
						}
					}()
					return xafEmitClose(alCat(hdr, bS), trail, alWrap((col + 2)))
				} else if (alEqual(hn, "lambda") && pairp(args) && (!alTruthy(xafItemHasCmtsP(alHead(args))))) {
					lhdr, lbody := xafSkipLambdaHeader(alTail(args))
					psCol := (col + alLen(hn) + 2)
					psS := xafEmitItemBody(src, alHead(args), psCol)
					hdrCol := func() any { if alTruthy(xafHasNl(psS)) { return alWrap((col + 2)) }; return alWrap((alWrap((psCol + alLen(psS))) + 1)) }()
					hdrS := xafEmitDefunHdr(src, lhdr, col, hdrCol)
					restS := func() any { if (lbody == nil) { return "" }; return alCat("\n", xafEmitLinesLoop(src, lbody, alWrap((col + 2)), nil)) }()
					return xafEmitClose(alCat("(", hdS, " ", psS, hdrS, restS), trail, alWrap((col + 2)))
				} else if (pairp(args) &&
					(alEqual(hn, "case") || alEqual(hn, "match") || alEqual(hn, "module")) &&
					(!alTruthy(xafItemHasCmtsP(alHead(args))))) {
					a0S := xafEmitItemBody(src, alHead(args), (col + alLen(hn) + 2))
					restS := func() any { if (alTail(args) == nil) { return "" }; return alCat("\n", xafEmitLinesLoop(src, alTail(args), alWrap((col + 2)), nil)) }()
					return xafEmitClose(alCat("(", hdS, " ", a0S, restS), trail, alWrap((col + 2)))
				} else if (pairp(args) &&
					alTruthy(xafTraitImplHeadP(hn)) &&
					alEq(alAt(xafItemNode(alHead(args)), 0), alSym("list"))) {
					return xafEmitTraitImpl(src, hn, args, hdS, trail, col)
				} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena") || alEqual(hn, "recv-match")) {
					if (args == nil) {
						return xafEmitClose(alCat("(", hdS), trail, alWrap((col + 2)))
					} else {
						return xafEmitClose(
							alCat("(", hdS, "\n", xafEmitLinesLoop(src, args, alWrap((col + 2)), nil)),
							trail,
							alWrap((col + 2)),
						)
					}
				} else if alTruthy(func() any {
					bn := xafBaseSymName(hn)
					return (pairp(args) &&
						(xafListLen(args) >= 3) &&
						(alEqual(bn, "if-let") ||
							alEqual(bn, "when") ||
							alEqual(bn, "unless") ||
							alEqual(bn, "when-let")))
				}()) {
					a0It := alHead(args)
					a0S := xafEmitItemBody(src, a0It, (col + 2 + alLen(hdS)))
					restS := xafEmitLinesLoop(src, alTail(args), alWrap((col + 2)), nil)
					if ((xafItemTriv(a0It) == nil) &&
						(!alTruthy(xafHasNl(a0S))) &&
						((col + 3 + alLen(hdS) + alLen(a0S)) <= 76)) {
						return xafEmitClose(alCat("(", hdS, " ", a0S, "\n", restS), trail, alWrap((col + 2)))
					} else {
						return xafEmitClose(
							alCat("(", hdS, "\n", xafEmitLinesLoop(src, args, alWrap((col + 2)), nil)),
							trail,
							alWrap((col + 2)),
						)
					}
				} else {
					inl := func() any { if ((trail == nil) && (!alTruthy(xafHasNl(hdS)))) { return xafEmitInlineArgs(src, args, (col + 1 + alLen(hdS)), nil) }; return nil }()
					if ((!(inl == nil)) && ((col + 2 + alLen(hdS) + alLen(inl)) <= 80)) {
						return alCat("(", hdS, inl, ")")
					} else if (args == nil) {
						return xafEmitClose(alCat("(", hdS), trail, alWrap((col + 2)))
					} else {
						a0It := alHead(args)
						a0S := xafEmitItemBody(src, a0It, (col + 2 + alLen(hdS)))
						if ((xafItemTriv(a0It) == nil) &&
							(!alTruthy(xafHasNl(a0S))) &&
							((col + 3 + alLen(hdS) + alLen(a0S)) <= 76)) {
							restS := func() any { if (alTail(args) == nil) { return "" }; return alCat("\n", xafEmitLinesLoop(src, alTail(args), alWrap((col + 2)), nil)) }()
							return xafEmitClose(alCat("(", hdS, " ", a0S, restS), trail, alWrap((col + 2)))
						} else {
							return xafEmitClose(
								alCat("(", hdS, "\n", xafEmitLinesLoop(src, args, alWrap((col + 2)), nil)),
								trail,
								alWrap((col + 2)),
							)
						}
					}
				}
			}
		} else {
			return ""
		}
	}
}

// Render top-level CST items as fragments for a single final join with the shebang and trailing trivia.
func xafEmitTopLoop(src any, items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		tr := xafEmitTriv(xafItemTriv(it), 0, nil)
		bs := xafEmitItemBody(src, it, 0)
		return xafEmitTopLoop(src, alTail(items), alCons("\n", alCons(bs, alCons(tr, acc))))
	}
}

// Join formatted fragments once before checking the output against the compiler reader.
func xafEmitChecked(src string, sbPfx string, items any, trail any) any {
	gitems := xafGuardLeadShebang(sbPfx, items)
	body := xafEmitTopLoop(src, gitems, []any{sbPfx})
	out := bytesConcat(reverse(alCons(xafEmitTriv(trail, 0, nil), body)))
	return xafCheckedOut(sbPfx, out)
}

// The compiler's own reader (pure builtin try-parse-lisp) is the oracle for what is valid source. Run it inside
// an arena and drop the parsed AST immediately on ok so large files never pin tens of MB on the GC heap.
func xafRefParse(src string) XafParseRes {
	// with-arena
	r := tryParseLisp(src)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alCons(true, nil)
	} else {
		return alCons(nil, alAt(r, 1))
	}
}

// Bar-quote a bare atom (escaping '|' and '\') so a leading `#!` symbol cannot become a byte-0 shebang.
func xafBarEscapeAtom(s string, i int64, n int64, acc XafStrList) string {
	if (i >= n) {
		return bytesConcat(reverse(alCons("|", acc)))
	} else {
		c := alAt(s, i)
		if (c == 124) {
			return xafBarEscapeAtom(s, alWrap((i + 1)), n, alCons("\\|", acc))
		} else if (c == 92) {
			return xafBarEscapeAtom(s, alWrap((i + 1)), n, alCons("\\\\", acc))
		} else {
			return xafBarEscapeAtom(s, alWrap((i + 1)), n, alCons(alSub(s, i, alWrap((i + 1))), acc))
		}
	}
}

// Guard the first top-level item against starting at byte offset 0 with `#!` when the input had no shebang.
func xafGuardLeadShebang(sbPfx string, items any) any {
	if ((alLen(sbPfx) > 0) || (items == nil)) {
		return items
	} else {
		it := alHead(items)
		nd := xafItemNode(it)
		if ((xafItemTriv(it) == nil) &&
			alEq(alAt(nd, 0), alSym("atom")) &&
			alTruthy(func() any {
				raw := alAt(nd, 1)
				return ((alLen(raw) >= 2) && (alAt(raw, 0) == 35) && (alAt(raw, 1) == 33))
			}())) {
			raw := alAt(nd, 1)
			qraw := xafBarEscapeAtom(raw, 0, alLen(raw), []any{"|"})
			nnd := []any{alSym("atom"), qraw, alAt(nd, 2), -1, -1, 0, true}
			return alCons(xafMkItem(nil, nnd, xafItemEol(it)), alTail(items))
		} else {
			return items
		}
	}
}

// Advance past ASCII whitespace and `;`-to-newline comments during zero-CST raw prescanning.
// local
func xafRawSkipWs(src string, i int64, n int64) int64 {
	p := bytesSkipWs(src, i)
	if (p >= n) {
		return n
	} else if (alAt(src, p) == 59) {
		nl := bytesFindByte(src, alWrap((p + 1)), 10)
		if (nl < 0) {
			return n
		} else {
			return xafRawSkipWs(src, alWrap((nl + 1)), n)
		}
	} else {
		return p
	}
}

// Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, returning `(values ok next-pos)` without CST allocation.
// local
func xafRawSkipBalanced(src string, i int64, n int64, depth int64) (any, any) {
	p := xafRawSkipWs(src, i, n)
	if (p >= n) {
		return nil, n
	} else {
		c := alAt(src, p)
		if (c == 41) {
			if (depth <= 1) {
				return true, alWrap((p + 1))
			} else {
				return xafRawSkipBalanced(src, alWrap((p + 1)), n, alWrap((depth - 1)))
			}
		} else if (c == 40) {
			return xafRawSkipBalanced(src, alWrap((p + 1)), n, alWrap((depth + 1)))
		} else if ((c == 35) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 40)) {
			return xafRawSkipBalanced(src, alWrap((p + 2)), n, alWrap((depth + 1)))
		} else if ((c == 34) || (c == 124)) {
			ok, endPos, _ls := xafSkipLitLoop(src, alWrap((p + 1)), n, c, 0)
			if (ok == nil) {
				return nil, n
			} else {
				return xafRawSkipBalanced(src, endPos, n, depth)
			}
		} else if ((c == 39) || (c == 96)) {
			return xafRawSkipBalanced(src, alWrap((p + 1)), n, depth)
		} else if (c == 44) {
			step := func() any { if ((alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 64)) { return 2 }; return 1 }()
			return xafRawSkipBalanced(src, alWrap((p + step)), n, depth)
		} else {
			end := bytesScanAtom(src, p)
			return xafRawSkipBalanced(
				src,
				func() any { if (end <= p) { return alWrap((p + 1)) }; return end }(),
				n,
				depth,
			)
		}
	}
}

// Skip one single raw datum (used for quoted forms that `xaf-items-have-uq-or-imp-loop` does not descend into).
// local
func xafRawSkipDatum(src string, i int64, n int64) (any, any) {
	p := xafRawSkipWs(src, i, n)
	if (p >= n) {
		return nil, n
	} else {
		c := alAt(src, p)
		if (c == 41) {
			return nil, p
		} else if (c == 40) {
			return xafRawSkipBalanced(src, alWrap((p + 1)), n, 1)
		} else if ((c == 35) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 40)) {
			return xafRawSkipBalanced(src, alWrap((p + 2)), n, 1)
		} else if ((c == 34) || (c == 124)) {
			ok, endPos, _ls := xafSkipLitLoop(src, alWrap((p + 1)), n, c, 0)
			if (ok == nil) {
				return nil, n
			} else {
				return true, endPos
			}
		} else if ((c == 39) || (c == 96)) {
			return xafRawSkipDatum(src, alWrap((p + 1)), n)
		} else if (c == 44) {
			step := func() any { if ((alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 64)) { return 2 }; return 1 }()
			return xafRawSkipDatum(src, alWrap((p + step)), n)
		} else {
			end := bytesScanAtom(src, p)
			return true, func() any { if (end <= p) { return alWrap((p + 1)) }; return end }()
		}
	}
}

// Scan a balanced list body (`depth >= 1`) without building CST nodes, tracking whether any unquoted `(import ...)` or non-cap `!Type` appears.
// local
func xafScanUqAndSkip(src string, i int64, n int64, depth int64, atHead bool, hasUq bool) (any, any, any) {
	p := xafRawSkipWs(src, i, n)
	if (p >= n) {
		return nil, n, hasUq
	} else {
		c := alAt(src, p)
		if (c == 41) {
			if (depth <= 1) {
				return true, alWrap((p + 1)), hasUq
			} else {
				return xafScanUqAndSkip(src, alWrap((p + 1)), n, alWrap((depth - 1)), nil, hasUq)
			}
		} else if (c == 40) {
			if alTruthy(hasUq) {
				ok, end := xafRawSkipBalanced(src, alWrap((p + 1)), n, alWrap((depth + 1)))
				return ok, end, true
			} else {
				return xafScanUqAndSkip(src, alWrap((p + 1)), n, alWrap((depth + 1)), true, nil)
			}
		} else if ((c == 35) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 40)) {
			ok, end := xafRawSkipBalanced(src, alWrap((p + 2)), n, 1)
			if (ok == nil) {
				return nil, n, hasUq
			} else {
				return xafScanUqAndSkip(src, end, n, depth, nil, hasUq)
			}
		} else if ((c == 39) || (c == 96) || (c == 44)) {
			step := func() any { if ((c == 44) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 64)) { return 2 }; return 1 }()
			ok, end := xafRawSkipDatum(src, alWrap((p + step)), n)
			if (ok == nil) {
				return nil, n, hasUq
			} else {
				return xafScanUqAndSkip(src, end, n, depth, nil, hasUq)
			}
		} else if (c == 34) {
			ok, end, _ls := xafSkipLitLoop(src, alWrap((p + 1)), n, 34, 0)
			if (ok == nil) {
				return nil, n, hasUq
			} else {
				return xafScanUqAndSkip(src, end, n, depth, nil, hasUq)
			}
		} else if (c == 124) {
			ok, end, _ls := xafSkipLitLoop(src, alWrap((p + 1)), n, 124, 0)
			if (ok == nil) {
				return nil, n, hasUq
			} else {
				nuq := func() any {
					if alTruthy(hasUq) {
						return true
					} else {
						low := xafBarLow(alSub(src, p, end))
						return alOr(
							alAnd(atHead, func() any { return alEqual(low, "import") }),
							func() any {
								return ((alLen(low) > 1) && (alAt(low, 0) == 33) && (!alTruthy(xafCapSymP(low))))
							},
						)
					}
				}()
				if alTruthy(nuq) {
					ok2, end2 := xafRawSkipBalanced(src, end, n, depth)
					return ok2, end2, true
				} else {
					return xafScanUqAndSkip(src, end, n, depth, nil, nil)
				}
			}
		} else {
			end := bytesScanAtom(src, p)
			nuq := func() any {
				if alTruthy(hasUq) {
					return true
				} else if ((c == 33) && (alWrap((end - p)) > 1)) {
					return (!(alTruthy(xafCapSymP(xafFastDowncase(alSub(src, p, end))))))
				} else if (alTruthy(atHead) && (alWrap((end - p)) == 6) && ((c == 105) || (c == 73))) {
					return alEqual(xafFastDowncase(alSub(src, p, end)), "import")
				} else {
					return nil
				}
			}()
			if alTruthy(nuq) {
				ok2, end2 := xafRawSkipBalanced(src, end, n, depth)
				return ok2, end2, true
			} else {
				return xafScanUqAndSkip(src, end, n, depth, nil, nil)
			}
		}
	}
}

// Extract the lowercased function name (second token or `(name ...)` head) from a raw `(def* ...)` header.
// local
func xafRawPeekDefunName(src string, i int64, n int64) any {
	p0 := xafRawSkipWs(src, i, n)
	if (p0 >= n) {
		return nil
	} else {
		c0 := alAt(src, p0)
		p := func() any { if (c0 == 40) { return xafRawSkipWs(src, alWrap((p0 + 1)), n) }; return p0 }()
		if (p >= n) {
			return nil
		} else {
			c := alAt(src, p)
			if ((c == 40) || (c == 41) || (c == 34) || (c == 39) || (c == 96) || (c == 44)) {
				return nil
			} else if (c == 124) {
				ok, end, _ls := xafSkipLitLoop(src, alWrap((p + 1)), n, 124, 0)
				if alTruthy(ok) {
					return xafBarLow(alSub(src, p, end))
				} else {
					return nil
				}
			} else {
				end := bytesScanAtom(src, p)
				raw := alSub(src, p, end)
				if (((c == 45) || (c == 43) || ((c >= 48) && (c <= 57))) && alTruthy(xafAtomIsNumP(raw))) {
					return nil
				} else {
					return xafFastDowncase(raw)
				}
			}
		}
	}
}

// Confirm a raw `has-uq` hit on one top-level form at offset `p` via exact CST `xaf-items-have-uq-or-imp-loop` inside an arena.
// local
func xafStreamConfirmUq(src string, p int64, n int64) AlSym {
	// with-arena
	st, it, _end, _ls := xafParseOneLoop(src, p, n, 0, nil, nil, nil)
	if (!(alEq(st, alSym("ok")))) {
		return alSym("err")
	} else if alTruthy(xafItemsHaveUqOrImpLoop([]any{it}, nil)) {
		return alSym("yes")
	} else {
		return alSym("no")
	}
}

// Preserve declarations for scope analysis instead of skipping them as raw data.
// local
func xafPrescanDecl(src string, pos int64, n int64, decls [][]any, ldefs map[any]any, hasUq bool) (any, any, any, any) {
	st, item, end, _ls := xafParseOneLoop(src, pos, n, 0, nil, nil, nil)
	if alEq(st, alSym("ok")) {
		return xafStreamPrescan(src, end, n, alCons(item, decls), ldefs, hasUq)
	} else {
		return alSym("err"), nil, ldefs, hasUq
	}
}

// Skip a non-declaration list, confirming the first suspected unique type or import against exact CST syntax.
// local
func xafPrescanListBody(src string, start int64, body int64, n int64, decls [][]any, ldefs map[any]any, hasUq bool, scanUq bool) any {
	ok, end, foundUq := xafScanUqAndSkip(src, body, n, 1, nil, scanUq)
	if (ok == nil) {
		return alValues(alSym("err"), nil, ldefs, hasUq)
	} else if ((!alTruthy(hasUq)) && alTruthy(foundUq)) {
		cf := xafStreamConfirmUq(src, start, n)
		if alEq(cf, alSym("err")) {
			return alValues(alSym("err"), nil, ldefs, hasUq)
		} else {
			return xafStreamPrescan(src, end, n, decls, ldefs, alEq(cf, alSym("yes")))
		}
	} else {
		return xafStreamPrescan(src, end, n, decls, ldefs, hasUq)
	}
}

// Pass 1 of streaming formatter: scan top-level forms collecting declaration CST items, local def names, and `!Type`/`import` presence.
// local
func xafStreamPrescan(src string, i int64, n int64, decls [][]any, ldefs map[any]any, hasUq bool) (any, any, any, any) {
	p := xafRawSkipWs(src, i, n)
	if (p >= n) {
		return alSym("ok"), reverse(decls), ldefs, hasUq
	} else {
		c := alAt(src, p)
		if (c == 41) {
			return alSym("err"), nil, ldefs, hasUq
		} else if ((c == 39) || (c == 96) || (c == 44)) {
			step := func() any { if ((c == 44) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 64)) { return 2 }; return 1 }()
			ok, end := xafRawSkipDatum(src, alWrap((p + step)), n)
			if (ok == nil) {
				return alSym("err"), nil, ldefs, hasUq
			} else {
				return xafStreamPrescan(src, end, n, decls, ldefs, hasUq)
			}
		} else if ((c == 35) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 40)) {
			ok, end := xafRawSkipBalanced(src, alWrap((p + 2)), n, 1)
			if (ok == nil) {
				return alSym("err"), nil, ldefs, hasUq
			} else {
				return xafStreamPrescan(src, end, n, decls, ldefs, hasUq)
			}
		} else if (c == 34) {
			ok, end, _ls := xafSkipLitLoop(src, alWrap((p + 1)), n, 34, 0)
			if (ok == nil) {
				return alSym("err"), nil, ldefs, hasUq
			} else {
				return xafStreamPrescan(src, end, n, decls, ldefs, hasUq)
			}
		} else if (c == 124) {
			ok, end, _ls := xafSkipLitLoop(src, alWrap((p + 1)), n, 124, 0)
			if (ok == nil) {
				return alSym("err"), nil, ldefs, hasUq
			} else {
				nuq := alOr(
					hasUq,
					func() any {
						return func() any {
							low := xafBarLow(alSub(src, p, end))
							return ((alLen(low) > 1) && (alAt(low, 0) == 33) && (!alTruthy(xafCapSymP(low))))
						}()
					},
				)
				return xafStreamPrescan(src, end, n, decls, ldefs, nuq)
			}
		} else if (c == 40) {
			hp := xafRawSkipWs(src, alWrap((p + 1)), n)
			if (hp >= n) {
				return alSym("err"), nil, ldefs, hasUq
			} else {
				hc := alAt(src, hp)
				if (hc == 41) {
					return xafStreamPrescan(src, alWrap((hp + 1)), n, decls, ldefs, hasUq)
				} else if (hc == 124) {
					return xafPrescanDecl(src, p, n, decls, ldefs, hasUq)
				} else if ((hc == 40) ||
					(hc == 34) ||
					(hc == 39) ||
					(hc == 96) ||
					(hc == 44) ||
					((hc == 35) && (alWrap((hp + 1)) < n) && (alAt(src, alWrap((hp + 1))) == 40))) {
					return xafPrescanListBody(src, p, hp, n, decls, ldefs, hasUq, hasUq)
				} else {
					hend := bytesScanAtom(src, hp)
					hlen := alWrap((hend - hp))
					hn := xafFastDowncase(alSub(src, hp, hend))
					if alEqual(hn, "module") {
						ok, end := xafRawSkipBalanced(src, hend, n, 1)
						if (ok == nil) {
							return alSym("err"), nil, ldefs, hasUq
						} else if (alWrap((alWrap((end - p)) * 4)) > n) {
							return alSym("fallback"), nil, ldefs, hasUq
						} else {
							return xafPrescanDecl(src, p, n, decls, ldefs, hasUq)
						}
					} else if (alEqual(hn, "defmacro") ||
						alEqual(hn, "import") ||
						alEqual(hn, "type") ||
						alEqual(hn, "struct") ||
						alEqual(hn, "defstruct") ||
						alEqual(hn, "data") ||
						alEqual(hn, "trait") ||
						alEqual(hn, "impl")) {
						return xafPrescanDecl(src, p, n, decls, ldefs, hasUq)
					} else if alTruthy(xafDefunHeadP(hn)) {
						hp2 := xafRawSkipWs(src, hend, n)
						polyHdr := ((hp2 < n) && (alAt(src, hp2) == 40))
						fn := xafRawPeekDefunName(src, hend, n)
						ldefs2 := func() any { if (fn == nil) { return ldefs }; return alPut(ldefs, fn, true) }()
						if alTruthy(polyHdr) {
							return xafPrescanDecl(src, p, n, decls, ldefs2, hasUq)
						} else {
							return xafPrescanListBody(src, p, hend, n, decls, ldefs2, hasUq, hasUq)
						}
					} else {
						nuq0 := alOr(hasUq, func() any { return ((hc == 33) && (hlen > 1) && (!alTruthy(xafCapSymP(hn)))) })
						return xafPrescanListBody(src, p, hend, n, decls, ldefs, hasUq, nuq0)
					}
				}
			}
		} else {
			end := bytesScanAtom(src, p)
			nuq := alOr(
				hasUq,
				func() any {
					return ((c == 33) &&
						(alWrap((end - p)) > 1) &&
						(!(alTruthy(xafCapSymP(xafFastDowncase(alSub(src, p, end)))))))
				},
			)
			return xafStreamPrescan(src, end, n, decls, ldefs, nuq)
		}
	}
}

// Pass 2 of streaming formatter: parse and check one top-level form at a time inside its own small arena.
// local
func xafStreamCheckLoop(src string, pos int64, n int64, ls int64, b0 map[any]any, flags []any) AlSym {
	step := func() any {
		// with-arena
		st, it, nextPos, nextLs := xafParseOneLoop(src, pos, n, ls, nil, nil, nil)
		if alEq(st, alSym("eof")) {
			return []any{alSym("eof"), nextPos, nextLs}
		} else if alEq(st, alSym("err")) {
			return []any{alSym("err"), 0, 0}
		} else {
			nd := xafItemNode(it)
			if alEqual(xafListHeadLow(nd), "type") {
				return []any{alSym("ok"), nextPos, nextLs}
			} else {
				chg, _nd2 := xafXformNode(nd, b0, flags)
				return []any{
					func() any { if alTruthy(chg) { return alSym("changed") }; return alSym("ok") }(),
					nextPos,
					nextLs,
				}
			}
		}
	}()
	st := alAt(step, 0)
	if alEq(st, alSym("ok")) {
		return xafStreamCheckLoop(src, alAt(step, 1), n, alAt(step, 2), b0, flags)
	} else if alEq(st, alSym("eof")) {
		return alSym("clean")
	} else if alEq(st, alSym("changed")) {
		return alSym("changed")
	} else {
		return alSym("err")
	}
}

// Format already-parsed CST items (building scope tables, transforming, emitting, and checking rewritten output).
// local
func xafFormatParsed(src string, flags []any, items any, trail any) (any, any, any) {
	sbPfx := alSub(src, 0, xafShebangEnd(src))
	hasUq := xafItemsHaveUqOrImpLoop(items, nil)
	initB := func() any { if alTruthy(hasUq) { return alPut(map[any]any{}, "__xaf_uq_file__", true) }; return map[any]any{} }()
	b0, mmods, mexports := xafCollectMacrosWithMods(items, initB)
	if alTruthy(alVecGetOr(flags, 4, nil)) {
		fctx0 := xafBuildFoldCtxInit(items, nil, nil)
		aconf := xafCollectAliasConflicts(items, mmods, map[any]any{})
		tim := xafCollectTraitImplDefs(items, map[any]any{})
		b0t := func() any { if (alLen(tim) == 0) { return b0 }; return alPut(b0, "__xaf_tim_defs__", tim) }()
		b1 := alPut(alPut(alPut(alPut(b0t, "__xaf_mmods__", mmods), "__xaf_mexports__", mexports), "__xaf_file_topdefs__", alAt(fctx0, 2)), "__xaf_fold_ctx__", fctx0)
		chg, items2 := xafXformScopeItems(items, b1, flags, mmods, mexports, aconf, nil, nil)
		if (!alTruthy(chg)) {
			return true, nil, src
		} else {
			return xafEmitChecked(src, sbPfx, items2, trail)
		}
	} else {
		chg, items2 := xafXformDeclItems(items, b0, flags, nil, nil)
		if (!alTruthy(chg)) {
			return true, nil, src
		} else {
			return xafEmitChecked(src, sbPfx, items2, trail)
		}
	}
}

// Parse, collect scope/macro tables, transform, emit, and re-parse-check a source string.
func xafFormatChecked(src string, flags []any) (any, any, any) {
	ok, items, trail := xafParseCst(src)
	if (ok == nil) {
		return nil, alCat("internal reader disagreement (parse-lisp accepts this source): ", items), nil
	} else {
		return xafFormatParsed(src, flags, items, trail)
	}
}

// Run full-file CST formatting inside an arena, deferring `xaf-ref-parse` to syntax-error fallback and rewritten-output validation.
// local
func xafFormatFull(src string, flags []any) (any, any, any) {
	res := func() any {
		// with-arena
		ok, items, trail := xafParseCst(src)
		if (ok == nil) {
			return []any{alSym("parse-err"), items, nil}
		} else {
			fok, chg, out := xafFormatParsed(src, flags, items, trail)
			return []any{fok, chg, out}
		}
	}()
	if alEq(alAt(res, 0), alSym("parse-err")) {
		ref := xafRefParse(src)
		if alTruthy(alHead(ref)) {
			return nil, alCat("internal reader disagreement (parse-lisp accepts this source): ", alAt(res, 1)), nil
		} else {
			return nil, alTail(ref), nil
		}
	} else {
		return alAt(res, 0), alAt(res, 1), alAt(res, 2)
	}
}

// Verify rewritten output still parses and preserves the exact byte-0 shebang prefix (fail closed).
func xafCheckedOut(sbPfx string, out string) any {
	chk := xafRefParse(out)
	outSb := alSub(out, 0, xafShebangEnd(out))
	if (alHead(chk) == nil) {
		return alValues(nil, alCat("internal error: rewritten output does not parse: ", alTail(chk)), nil)
	} else if (!(alEqual(outSb, sbPfx))) {
		return alValues(nil, "internal error: rewritten output altered byte-0 shebang prefix", nil)
	} else {
		return alValues(true, true, out)
	}
}

// Public formatting pipeline: use per-form arena streaming on large standard-mode inputs, falling back to full-file CST emit on edits or `try-parse-lisp` on parse errors.
func xafFormatSource(src string, flags []any) any {
	n := alLen(src)
	if (alTruthy(alVecGetOr(flags, 4, nil)) || (n <= 4096)) {
		return xafFormatFull(src, flags)
	} else {
		sbEnd := xafShebangEnd(src)
		start := func() any { if ((sbEnd > 0) && (alAt(src, alWrap((sbEnd - 1))) == 10)) { return alWrap((sbEnd - 1)) }; return sbEnd }()
		pst, decls, ldefs, hasUq0 := xafStreamPrescan(src, sbEnd, n, nil, map[any]any{}, nil)
		if alEq(pst, alSym("err")) {
			return xafFormatFull(src, flags)
		} else if alEq(pst, alSym("fallback")) {
			return xafFormatFull(src, flags)
		} else {
			hasUq := alOr(hasUq0, func() any { return xafItemsHaveUqOrImpLoop(decls, nil) })
			initB0 := func() any { if alTruthy(hasUq) { return alPut(map[any]any{}, "__xaf_uq_file__", true) }; return map[any]any{} }()
			initB := func() any { if (alLen(ldefs) > 0) { return alPut(initB0, "__xaf_ldef_set__", ldefs) }; return initB0 }()
			b0, _mm, _me := xafCollectMacrosWithMods(decls, initB)
			res := xafStreamCheckLoop(src, start, n, sbEnd, b0, flags)
			if alEq(res, alSym("clean")) {
				return alValues(true, nil, src)
			} else {
				return xafFormatFull(src, flags)
			}
		}
	}
}

// Lexicographically compare two strings byte-by-byte for deterministic candidate tie-breaking.
func xafDiscStrCmpLoop(a string, b string, i int64, na int64, nb int64) int64 {
	if ((i >= na) && (i >= nb)) {
		return 0
	} else if (i >= na) {
		return -1
	} else if (i >= nb) {
		return 1
	} else {
		ca := alAt(a, i)
		cb := alAt(b, i)
		if (ca < cb) {
			return -1
		} else if (ca > cb) {
			return 1
		} else {
			return xafDiscStrCmpLoop(a, b, alWrap((i + 1)), na, nb)
		}
	}
}

// Compare two canonical template strings to guarantee deterministic MDL ranking order.
func xafDiscStrCmp(a string, b string) int64 {
	return xafDiscStrCmpLoop(a, b, 0, alLen(a), alLen(b))
}

// Check that a CLI argument consists solely of ASCII decimal digits.
func xafDiscAllDigitsP(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xafDiscAllDigitsP(s, alWrap((i + 1)), n)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Parse a bounded non-negative CLI integer (<= 9 digits, rejecting BigInt overflow).
func xafDiscParseNonnegInt(s any) (any, any) {
	n := alLen(s)
	if ((n > 0) && (n <= 9) && alTruthy(xafDiscAllDigitsP(s, 0, n))) {
		return true, alInt(s)
	} else {
		return nil, 0
	}
}

// Verify that a `--discover-prefix` string contains only printable non-delimiter, non-slash ASCII bytes.
func xafDiscValidPrefixCharsP(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		c := alAt(s, i)
		if ((c > 32) && (c < 127) && (!alTruthy(xafDelimP(c))) && (!(c == 47))) {
			return xafDiscValidPrefixCharsP(s, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Validate `--discover-prefix` so generated macro names are legal, non-reserved, non-gensym identifiers.
func xafDiscValidPrefixP(pfx any) any {
	n := alLen(pfx)
	if ((n == 0) || (!(alTruthy(xafDiscValidPrefixCharsP(pfx, 0, n))))) {
		return nil
	} else {
		sample := alCat(pfx, "1")
		low := stringDowncase(sample)
		return alAnd(
			(!alTruthy(xafAtomIsNumP(sample))),
			func() any {
				return alAnd(
					xafValidMacroBinderP(low),
					func() any {
						return ((!alTruthy(xafT2ReservedNameP(low))) && (!alTruthy(xafIsGsSymP(low))))
					},
				)
			},
		)
	}
}

// Explicit-stack node counter that stops early once a subtree exceeds the size cap.
func xafDiscNodeCountLoop(stk any, acc any, cap_2 any) any {
	if (stk == nil) {
		return acc
	} else if (acc > cap_2) {
		return acc
	} else {
		nd := alHead(stk)
		rem := alTail(stk)
		k := alAt(nd, 0)
		acc1 := alWrap((acc + 1))
		if alEq(k, alSym("atom")) {
			return xafDiscNodeCountLoop(rem, acc1, cap_2)
		} else if alEq(k, alSym("quote")) {
			return xafDiscNodeCountLoop(alCons(xafItemNode(alAt(nd, 2)), rem), acc1, cap_2)
		} else if (alEq(k, alSym("list")) || alEq(k, alSym("vec"))) {
			return xafDiscNodeCountLoop(xafPushItemNodes(alAt(nd, 1), rem), acc1, cap_2)
		} else if alEq(k, alSym("dot")) {
			return xafDiscNodeCountLoop(
				alCons(xafItemNode(alAt(nd, 2)), xafPushItemNodes(alAt(nd, 1), rem)),
				acc1,
				cap_2,
			)
		} else {
			return xafDiscNodeCountLoop(rem, acc1, cap_2)
		}
	}
}

// Measure AST node count up to a cap to filter out tiny or oversized discovery sites quickly.
func xafDiscNodeCountCapped(nd any, cap_2 any) any {
	return xafDiscNodeCountLoop([]any{nd}, 0, cap_2)
}

// Strip source spans and trivia from a list of CST items.
func xafDiscStripSpansItems(items any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		nd2 := xafDiscStripSpans(xafItemNode(alHead(items)))
		return xafDiscStripSpansItems(alTail(items), alCons(xafMkItem(nil, nd2, ""), acc))
	}
}

// Remove original source spans and comments from a CST node to produce a clean synthetic template.
func xafDiscStripSpans(nd any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return []any{alSym("atom"), alAt(nd, 1), alAt(nd, 2), -1, -1, -1, alAt(nd, 6)}
	} else if alEq(k, alSym("quote")) {
		return []any{
			alSym("quote"),
			alAt(nd, 1),
			xafMkItem(nil, xafDiscStripSpans(xafItemNode(alAt(nd, 2))), ""),
			-1,
			-1,
			-1,
		}
	} else if alEq(k, alSym("list")) {
		return xafMkListNode(xafDiscStripSpansItems(alAt(nd, 1), nil), nil)
	} else if alEq(k, alSym("vec")) {
		return []any{alSym("vec"), xafDiscStripSpansItems(alAt(nd, 1), nil), nil, -1, -1, -1}
	} else if alEq(k, alSym("dot")) {
		return []any{
			alSym("dot"),
			xafDiscStripSpansItems(alAt(nd, 1), nil),
			xafMkItem(nil, xafDiscStripSpans(xafItemNode(alAt(nd, 2))), ""),
			nil,
			-1,
			-1,
			-1,
		}
	} else {
		return nd
	}
}

// Render list items into a canonical single-spaced string for template deduplication.
func xafDiscCanonItems(items any, acc any) any {
	if (items == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := xafDiscCanonStr(xafItemNode(alHead(items)))
		acc2 := func() any { if (acc == nil) { return []any{s} }; return alCons(s, alCons(" ", acc)) }()
		return xafDiscCanonItems(alTail(items), acc2)
	}
}

// Serialize a normalized AST/template into a canonical string key for dedup and tie-breaking.
func xafDiscCanonStr(nd any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		return alAt(nd, 1)
	} else if alEq(k, alSym("quote")) {
		return alCat(alAt(nd, 1), xafDiscCanonStr(xafItemNode(alAt(nd, 2))))
	} else if alEq(k, alSym("list")) {
		return alCat("(", xafDiscCanonItems(alAt(nd, 1), nil), ")")
	} else if alEq(k, alSym("vec")) {
		return alCat("#(", xafDiscCanonItems(alAt(nd, 1), nil), ")")
	} else if alEq(k, alSym("dot")) {
		return alCat("(", xafDiscCanonItems(alAt(nd, 1), nil), " . ", xafDiscCanonStr(xafItemNode(alAt(nd, 2))), ")")
	} else {
		return ""
	}
}

// Remove a shadowed symbol from an alpha-renaming map if present.
func xafDiscDelIfHas(m any, k any) any {
	if ((!(k == nil)) && alHas(m, k)) {
		return alDel(m, k)
	} else {
		return m
	}
}

// Check whether a local binder node can be safely alpha-renamed to a fresh `vN#` auto-gensym.
func xafDiscFreshBinderP(nd any, used any) any {
	return alAnd(
		xafIsSymNode(nd),
		func() any {
			return alAnd(
				xafValidMacroBinderP(alAt(nd, 2)),
				func() any {
					return ((!(alTruthy(xafIsCoreSymP(alAt(nd, 2))))) &&
						(!alTruthy(xafIsGsNodeP(nd))) &&
						(!(alHas(used, alAt(nd, 2)))))
				},
			)
		},
	)
}

// Alpha-normalize `lambda`/`bind` parameter lists (renaming binders when scoped discovery is active).
func xafDiscAlphaParams(pitems any, rmap any, used any, gcnt any, acc any) (any, any, any, any) {
	if (pitems == nil) {
		return xafMkListNode(reverse(acc), nil), rmap, used, gcnt
	} else {
		pn := xafItemNode(alHead(pitems))
		nm := xafParamLhsSym(pn)
		if (alHas(rmap, alSym("scoped-binders")) && alTruthy(xafDiscFreshBinderP(pn, used))) {
			gs := alCat("v", alStr(gcnt), "#")
			return xafDiscAlphaParams(
				alTail(pitems),
				alPut(rmap, nm, gs),
				alPut(used, nm, true),
				alWrap((gcnt + 1)),
				alCons(xafMkSymItem(gs), acc),
			)
		} else {
			return xafDiscAlphaParams(
				alTail(pitems),
				xafDiscDelIfHas(rmap, nm),
				used,
				gcnt,
				alCons(xafMkItem(nil, xafDiscStripSpans(pn), ""), acc),
			)
		}
	}
}

// Drop pattern-bound symbols across a list of sub-patterns from the alpha-renaming map.
func xafDiscDelPatVarsItems(items any, rmap any) any {
	if (items == nil) {
		return rmap
	} else {
		return xafDiscDelPatVarsItems(alTail(items), xafDiscDelPatVars(xafItemNode(alHead(items)), rmap))
	}
}

// Remove `match` pattern binders from the alpha-renaming map so inner references stay unrenamed.
func xafDiscDelPatVars(patNd any, rmap any) any {
	k := alAt(patNd, 0)
	if alEq(k, alSym("atom")) {
		if alTruthy(xafIsSymNode(patNd)) {
			low := alAt(patNd, 2)
			if (alEqual(low, "_") || alEqual(low, "nil") || ((alLen(low) > 0) && (alAt(low, 0) == 58))) {
				return rmap
			} else {
				return xafDiscDelIfHas(rmap, low)
			}
		} else {
			return rmap
		}
	} else if alEq(k, alSym("quote")) {
		return rmap
	} else if alEq(k, alSym("vec")) {
		return xafDiscDelPatVarsItems(alAt(patNd, 1), rmap)
	} else if alEq(k, alSym("dot")) {
		return xafDiscDelPatVars(xafItemNode(alAt(patNd, 2)), xafDiscDelPatVarsItems(alAt(patNd, 1), rmap))
	} else if alEq(k, alSym("list")) {
		items := alAt(patNd, 1)
		if ((items == nil) || alEqual(xafSymLow(xafItemNode(alHead(items))), "quote")) {
			return rmap
		} else {
			return xafDiscDelPatVarsItems(alTail(items), rmap)
		}
	} else {
		return rmap
	}
}

// Alpha-rename fresh `let`/`let*` binders to canonical `v0#`, `v1#`, ... auto-gensyms.
func xafDiscAlphaLetBnds(bitems any, outerRmap any, curRmap any, usedOrig any, gcnt any, seqP any, acc any) (any, any, any, any) {
	if (bitems == nil) {
		return reverse(acc), curRmap, usedOrig, gcnt
	} else {
		bi := alHead(bitems)
		bnd := xafItemNode(bi)
		if (alEq(alAt(bnd, 0), alSym("list")) && (xafListLen(alAt(bnd, 1)) == 2)) {
			lhs := xafItemNode(alHead(alAt(bnd, 1)))
			rhs := xafItemNode(alHead(alTail(alAt(bnd, 1))))
			evalRmap := func() any { if alTruthy(seqP) { return curRmap }; return outerRmap }()
			rhs2, u1, g1 := xafDiscAlphaNode(rhs, evalRmap, usedOrig, gcnt)
			if alTruthy(xafDiscFreshBinderP(lhs, u1)) {
				sym := alAt(lhs, 2)
				gs := alCat("v", alStr(g1), "#")
				lhs2 := []any{alSym("atom"), gs, gs, -1, -1, -1, true}
				nbnd := xafMkListNode([]any{xafMkItem(nil, lhs2, ""), xafMkItem(nil, rhs2, "")}, nil)
				return xafDiscAlphaLetBnds(
					alTail(bitems),
					outerRmap,
					alPut(curRmap, sym, gs),
					alPut(u1, sym, true),
					alWrap((g1 + 1)),
					seqP,
					alCons(xafMkItem(nil, nbnd, ""), acc),
				)
			} else {
				nm := xafBndLhsSym(bnd)
				lhs2 := xafDiscStripSpans(lhs)
				nbnd := xafMkListNode([]any{xafMkItem(nil, lhs2, ""), xafMkItem(nil, rhs2, "")}, nil)
				return xafDiscAlphaLetBnds(
					alTail(bitems),
					outerRmap,
					xafDiscDelIfHas(curRmap, nm),
					u1,
					g1,
					seqP,
					alCons(xafMkItem(nil, nbnd, ""), acc),
				)
			}
		} else {
			return xafDiscAlphaLetBnds(
				alTail(bitems),
				outerRmap,
				curRmap,
				usedOrig,
				gcnt,
				seqP,
				alCons(xafMkItem(nil, xafDiscStripSpans(bnd), ""), acc),
			)
		}
	}
}

// Alpha-normalize every item in a list, threading the fresh-gensym counter.
func xafDiscAlphaItems(items any, rmap any, usedOrig any, gcnt any, acc any) (any, any, any) {
	if (items == nil) {
		return reverse(acc), usedOrig, gcnt
	} else {
		nd2, u1, g1 := xafDiscAlphaNode(xafItemNode(alHead(items)), rmap, usedOrig, gcnt)
		return xafDiscAlphaItems(alTail(items), rmap, u1, g1, alCons(xafMkItem(nil, nd2, ""), acc))
	}
}

// Alpha-normalize `case` clause bodies while preserving literal datum keys verbatim.
func xafDiscAlphaCaseCls(cls any, rmap any, usedOrig any, gcnt any, acc any) (any, any, any) {
	if (cls == nil) {
		return reverse(acc), usedOrig, gcnt
	} else {
		cnd := xafItemNode(alHead(cls))
		if (alEq(alAt(cnd, 0), alSym("list")) && pairp(alAt(cnd, 1))) {
			k2 := xafDiscStripSpans(xafItemNode(alHead(alAt(cnd, 1))))
			b2, u1, g1 := xafDiscAlphaItems(alTail(alAt(cnd, 1)), rmap, usedOrig, gcnt, nil)
			nc := xafMkListNode(alCons(xafMkItem(nil, k2, ""), b2), nil)
			return xafDiscAlphaCaseCls(alTail(cls), rmap, u1, g1, alCons(xafMkItem(nil, nc, ""), acc))
		} else {
			return xafDiscAlphaCaseCls(
				alTail(cls),
				rmap,
				usedOrig,
				gcnt,
				alCons(xafMkItem(nil, xafDiscStripSpans(cnd), ""), acc),
			)
		}
	}
}

// Alpha-normalize `match`/`recv-match` clause guards and bodies while respecting pattern shadowing.
func xafDiscAlphaMatchCls(cls any, rmap any, usedOrig any, gcnt any, acc any) (any, any, any) {
	if (cls == nil) {
		return reverse(acc), usedOrig, gcnt
	} else {
		cnd := xafItemNode(alHead(cls))
		if (alEq(alAt(cnd, 0), alSym("list")) && pairp(alAt(cnd, 1)) && pairp(alTail(alAt(cnd, 1)))) {
			pat := xafItemNode(alHead(alAt(cnd, 1)))
			pat2 := xafDiscStripSpans(pat)
			rmap2 := xafDiscDelPatVars(pat, rmap)
			rest := alTail(alAt(cnd, 1))
			if (alEqual(xafSymLow(xafItemNode(alHead(rest))), ":when") &&
				pairp(alTail(rest)) &&
				pairp(alTail(alTail(rest)))) {
				g2, u1, gc1 := xafDiscAlphaNode(xafItemNode(alHead(alTail(rest))), rmap2, usedOrig, gcnt)
				bd2, u2, gc2 := xafDiscAlphaItems(alTail(alTail(rest)), rmap2, u1, gc1, nil)
				nc := xafMkListNode(
					alCons(xafMkItem(nil, pat2, ""), alCons(xafMkSymItem(":when"), alCons(xafMkItem(nil, g2, ""), bd2))),
					nil,
				)
				return xafDiscAlphaMatchCls(alTail(cls), rmap, u2, gc2, alCons(xafMkItem(nil, nc, ""), acc))
			} else {
				bd2, u1, gc1 := xafDiscAlphaItems(rest, rmap2, usedOrig, gcnt, nil)
				nc := xafMkListNode(alCons(xafMkItem(nil, pat2, ""), bd2), nil)
				return xafDiscAlphaMatchCls(alTail(cls), rmap, u1, gc1, alCons(xafMkItem(nil, nc, ""), acc))
			}
		} else {
			return xafDiscAlphaMatchCls(
				alTail(cls),
				rmap,
				usedOrig,
				gcnt,
				alCons(xafMkItem(nil, xafDiscStripSpans(cnd), ""), acc),
			)
		}
	}
}

// Normalize local binders to canonical `vN#` names so structurally identical expressions cluster together.
func xafDiscAlphaNode(nd any, rmap any, usedOrig any, gcnt any) any {
	k := alAt(nd, 0)
	if alEq(k, alSym("atom")) {
		if (alTruthy(xafIsSymNode(nd)) && alHas(rmap, alAt(nd, 2))) {
			gs := alGet(rmap, alAt(nd, 2))
			return alValues([]any{alSym("atom"), gs, gs, -1, -1, -1, true}, usedOrig, gcnt)
		} else {
			return alValues([]any{alSym("atom"), alAt(nd, 1), alAt(nd, 2), -1, -1, -1, alAt(nd, 6)}, usedOrig, gcnt)
		}
	} else if alEq(k, alSym("quote")) {
		return alValues(xafDiscStripSpans(nd), usedOrig, gcnt)
	} else if alEq(k, alSym("list")) {
		items := alAt(nd, 1)
		if (items == nil) {
			return alValues(xafMkListNode(nil, nil), usedOrig, gcnt)
		} else {
			hn := xafSymLow(xafItemNode(alHead(items)))
			if alEqual(hn, "quote") {
				return alValues(xafDiscStripSpans(nd), usedOrig, gcnt)
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
				(xafListLen(items) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				b2, r2, u1, g1 := xafDiscAlphaLetBnds(
	alAt(xafItemNode(alHead(alTail(items))), 1),
	rmap,
	rmap,
	usedOrig,
	gcnt,
	alEqual(hn, "let*"),
	nil,
)
				bd2, u2, g2 := xafDiscAlphaItems(alTail(alTail(items)), r2, u1, g1, nil)
				return alValues(xafMkListNode(
					alCons(xafMkItem(nil, xafDiscStripSpans(xafItemNode(alHead(items))), ""), alCons(xafMkItem(nil, xafMkListNode(b2, nil), ""), bd2)),
					nil,
				), u2, g2)
			} else if (alEqual(hn, "lambda") &&
				(xafListLen(items) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				ps2, rmap2, u1, g1 := xafDiscAlphaParams(alAt(xafItemNode(alHead(alTail(items))), 1), rmap, usedOrig, gcnt, nil)
				lhdr, lbody := xafSkipLambdaHeader(alTail(alTail(items)))
				lhdr2 := xafDiscStripSpansItems(lhdr, nil)
				bd2, u2, g2 := xafDiscAlphaItems(lbody, rmap2, u1, g1, nil)
				return alValues(xafMkListNode(
					alCons(xafMkItem(nil, xafDiscStripSpans(xafItemNode(alHead(items))), ""), alCons(xafMkItem(nil, ps2, ""), xafAppend(lhdr2, bd2))),
					nil,
				), u2, g2)
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) &&
				(xafListLen(items) >= 4) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				p2, u1, g1 := xafDiscAlphaNode(xafItemNode(nth(2, items)), rmap, usedOrig, gcnt)
				vs2, rmap2, u2, g2 := xafDiscAlphaParams(alAt(xafItemNode(alHead(alTail(items))), 1), rmap, u1, g1, nil)
				bd2, u3, g3 := xafDiscAlphaItems(alTail(alTail(alTail(items))), rmap2, u2, g2, nil)
				return alValues(xafMkListNode(
					alCons(xafMkItem(nil, xafDiscStripSpans(xafItemNode(alHead(items))), ""), alCons(xafMkItem(nil, vs2, ""), alCons(xafMkItem(nil, p2, ""), bd2))),
					nil,
				), u3, g3)
			} else if (alEqual(hn, "case") && (xafListLen(items) >= 2)) {
				k2, u1, g1 := xafDiscAlphaNode(xafItemNode(alHead(alTail(items))), rmap, usedOrig, gcnt)
				c2, u2, g2 := xafDiscAlphaCaseCls(alTail(alTail(items)), rmap, u1, g1, nil)
				return alValues(xafMkListNode(
					alCons(xafMkItem(nil, xafDiscStripSpans(xafItemNode(alHead(items))), ""), alCons(xafMkItem(nil, k2, ""), c2)),
					nil,
				), u2, g2)
			} else if (alEqual(hn, "match") && (xafListLen(items) >= 2)) {
				s2, u1, g1 := xafDiscAlphaNode(xafItemNode(alHead(alTail(items))), rmap, usedOrig, gcnt)
				c2, u2, g2 := xafDiscAlphaMatchCls(alTail(alTail(items)), rmap, u1, g1, nil)
				return alValues(xafMkListNode(
					alCons(xafMkItem(nil, xafDiscStripSpans(xafItemNode(alHead(items))), ""), alCons(xafMkItem(nil, s2, ""), c2)),
					nil,
				), u2, g2)
			} else if alEqual(hn, "recv-match") {
				c2, u1, g1 := xafDiscAlphaMatchCls(alTail(items), rmap, usedOrig, gcnt, nil)
				return alValues(xafMkListNode(
					alCons(xafMkItem(nil, xafDiscStripSpans(xafItemNode(alHead(items))), ""), c2),
					nil,
				), u1, g1)
			} else {
				xs2, u1, g1 := xafDiscAlphaItems(items, rmap, usedOrig, gcnt, nil)
				return alValues(xafMkListNode(xs2, nil), u1, g1)
			}
		}
	} else {
		return alValues(xafDiscStripSpans(nd), usedOrig, gcnt)
	}
}

// Entry point for alpha-normalizing a candidate site (optionally renaming lambda/bind parameters in scoped mode).
func xafDiscAlphaNorm(nd any, scopedP any) any {
	nd2, u, g := xafDiscAlphaNode(
	nd,
	func() any { if alTruthy(scopedP) { return alPut(map[any]any{}, alSym("scoped-binders"), true) }; return map[any]any{} }(),
	map[any]any{},
	0,
)
	return nd2
}

// Push reversed items as `'enter` frames onto the discovery DFS stack in source order.
func xafDiscPushRevFrames(ritems any, bound any, fctx any, stk any) any {
	if (ritems == nil) {
		return stk
	} else {
		return xafDiscPushRevFrames(
			alTail(ritems),
			bound,
			fctx,
			alCons([]any{alSym("enter"), xafItemNode(alHead(ritems)), bound, fctx}, stk),
		)
	}
}

// Schedule a list of expression items for left-to-right preorder DFS site extraction.
func xafDiscPushItems(items any, bound any, fctx any, stk any) any {
	return xafDiscPushRevFrames(reverse(items), bound, fctx, stk)
}

// Collect `(rhs . eval-bound)` pairs and the body scope for `let`/`let*`/`par-let` during site extraction.
func xafDiscPrepLetBnds(bitems any, evalBound any, curBound any, seqP any, acc any) (any, any) {
	if (bitems == nil) {
		return reverse(acc), curBound
	} else {
		bnd := xafItemNode(alHead(bitems))
		if (alEq(alAt(bnd, 0), alSym("list")) && (xafListLen(alAt(bnd, 1)) == 2)) {
			lhsIt := alHead(alAt(bnd, 1))
			rhsNd := xafItemNode(alHead(alTail(alAt(bnd, 1))))
			nm := xafBndLhsSym(bnd)
			tag := func() any { if alTruthy(xafLhsIsUniqP(xafItemNode(lhsIt), curBound)) { return alSym("uniq") }; return true }()
			eb := func() any { if alTruthy(seqP) { return curBound }; return evalBound }()
			nb := func() any { if (nm == nil) { return curBound }; return alPut(curBound, nm, tag) }()
			return xafDiscPrepLetBnds(alTail(bitems), evalBound, nb, seqP, alCons(alCons(rhsNd, eb), acc))
		} else {
			return xafDiscPrepLetBnds(alTail(bitems), evalBound, curBound, seqP, acc)
		}
	}
}

// Push reversed `(node . bound)` pairs onto the discovery DFS stack.
func xafDiscPushPairsRev(rpairs any, fctx any, stk any) any {
	if (rpairs == nil) {
		return stk
	} else {
		p := alHead(rpairs)
		return xafDiscPushPairsRev(
			alTail(rpairs),
			fctx,
			alCons([]any{alSym("enter"), alHead(p), alTail(p), fctx}, stk),
		)
	}
}

// Schedule `case` clause body expressions onto the discovery DFS stack.
func xafDiscPushCaseCls(rcls any, bound any, fctx any, stk any) any {
	if (rcls == nil) {
		return stk
	} else {
		cnd := xafItemNode(alHead(rcls))
		if (alEq(alAt(cnd, 0), alSym("list")) && pairp(alAt(cnd, 1))) {
			return xafDiscPushCaseCls(
				alTail(rcls),
				bound,
				fctx,
				xafDiscPushItems(alTail(alAt(cnd, 1)), bound, fctx, stk),
			)
		} else {
			return xafDiscPushCaseCls(alTail(rcls), bound, fctx, stk)
		}
	}
}

// Schedule `match`/`recv-match` clause guards and bodies with pattern variables bound.
func xafDiscPushMatchCls(rcls any, bound any, fctx any, stk any) any {
	if (rcls == nil) {
		return stk
	} else {
		cnd := xafItemNode(alHead(rcls))
		if (alEq(alAt(cnd, 0), alSym("list")) && pairp(alAt(cnd, 1)) && pairp(alTail(alAt(cnd, 1)))) {
			patNd := xafItemNode(alHead(alAt(cnd, 1)))
			b1 := xafBindPatSpecials(patNd, bound)
			b2 := xafBindPatVars(patNd, b1)
			rest := alTail(alAt(cnd, 1))
			if (alEqual(xafSymLow(xafItemNode(alHead(rest))), ":when") &&
				pairp(alTail(rest)) &&
				pairp(alTail(alTail(rest)))) {
				__th_1 := stk
				__th_2 := xafDiscPushItems(alTail(alTail(rest)), b2, fctx, __th_1)
				__th_3 := alCons([]any{alSym("enter"), xafItemNode(alHead(alTail(rest))), b2, fctx}, __th_2)
				return xafDiscPushMatchCls(alTail(rcls), bound, fctx, __th_3)
			} else {
				return xafDiscPushMatchCls(alTail(rcls), bound, fctx, xafDiscPushItems(rest, b2, fctx, stk))
			}
		} else {
			return xafDiscPushMatchCls(alTail(rcls), bound, fctx, stk)
		}
	}
}

// Schedule all test and body expressions of `cond` clauses onto the discovery DFS stack.
func xafDiscPushCondCls(rcls any, bound any, fctx any, stk any) any {
	if (rcls == nil) {
		return stk
	} else {
		cnd := xafItemNode(alHead(rcls))
		if alEq(alAt(cnd, 0), alSym("list")) {
			return xafDiscPushCondCls(alTail(rcls), bound, fctx, xafDiscPushItems(alAt(cnd, 1), bound, fctx, stk))
		} else {
			return xafDiscPushCondCls(alTail(rcls), bound, fctx, stk)
		}
	}
}

// ->> steps: the expander never macro-expands a symbol step head, so never record
// the step node itself as a fold site; only its argument subtrees.
func xafDiscPushThreadSteps(rsteps any, bound any, fctx any, stk any) any {
	if (rsteps == nil) {
		return stk
	} else {
		snd := xafItemNode(alHead(rsteps))
		if (alEq(alAt(snd, 0), alSym("list")) &&
			pairp(alAt(snd, 1)) &&
			alTruthy(xafIsSymNode(xafItemNode(alHead(alAt(snd, 1)))))) {
			return xafDiscPushThreadSteps(
				alTail(rsteps),
				bound,
				fctx,
				xafDiscPushItems(alTail(alAt(snd, 1)), bound, fctx, stk),
			)
		} else if alEq(alAt(snd, 0), alSym("list")) {
			return xafDiscPushThreadSteps(
				alTail(rsteps),
				bound,
				fctx,
				alCons([]any{alSym("enter"), snd, bound, fctx}, stk),
			)
		} else {
			return xafDiscPushThreadSteps(alTail(rsteps), bound, fctx, stk)
		}
	}
}

// Skip non-expression forms, quotes, contracts, defs, trait/impl declarations, and user/Tier-1 macros during discovery site extraction.
func xafDiscSkipFormP(hn any, bound any) any {
	return alOr(
		alEqual(hn, "quote"),
		func() any {
			return alOr(
				alEqual(hn, "quasiquote"),
				func() any {
					return alOr(
						alEqual(hn, "unquote"),
						func() any {
							return alOr(
								alEqual(hn, "unquote-splicing"),
								func() any {
									return alOr(
										alEqual(hn, "defmacro"),
										func() any {
											return alOr(
												alEqual(hn, "__xa_vec_lit"),
												func() any {
													return alOr(
														alEqual(hn, "struct"),
														func() any {
															return alOr(
																alEqual(hn, "defstruct"),
																func() any {
																	return alOr(
																		alEqual(hn, "data"),
																		func() any {
																			return alOr(
																				alEqual(hn, "export"),
																				func() any {
																					return alOr(
																						alEqual(hn, "import"),
																						func() any {
																							return alOr(
																								alEqual(hn, "extern-c"),
																								func() any {
																									return alOr(
																										alEqual(hn, "export-c"),
																										func() any {
																											return alOr(
																												alEqual(hn, "law"),
																												func() any {
																													return alOr(
																														alEqual(hn, "bidi-law"),
																														func() any {
																															return alOr(
																																alEqual(hn, "verify-theorem"),
																																func() any {
																																	return alOr(
																																		alEqual(hn, "requires"),
																																		func() any {
																																			return alOr(
																																				alEqual(hn, "ensures"),
																																				func() any {
																																					return alOr(
																																						alEqual(hn, "decreases"),
																																						func() any {
																																							return alOr(
																																								alEqual(hn, "invariant"),
																																								func() any {
																																									return alOr(
																																										alEqual(hn, "def"),
																																										func() any {
																																											return alOr(
																																												alEqual(hn, "defun"),
																																												func() any {
																																													return alOr(
																																														alEqual(hn, "def-"),
																																														func() any {
																																															return alOr(
																																																alEqual(hn, "defun-local"),
																																																func() any {
																																																	return alOr(
																																																		alAnd(xafTraitImplHeadP(hn), func() any { return (alGet(bound, hn) == nil) }),
																																																		func() any {
																																																			return alOr(xafIsUserMacP(hn, bound), func() any { return xafIsT1ActiveHeadP(hn, bound) })
																																																		},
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
}

// Explicit-stack DFS over expressions inside a file.
// Records raw sites #(file-idx in-id nd bound fctx fn-has-cmts file-has-int) in sites-rev and out-id in out-map[in-id].
func xafDiscWalkLoop(stk any, fileIdx any, fnHasCmts any, fileHasInt any, seq any, sitesRev any, outMap any) (any, any, any) {
	if (stk == nil) {
		return seq, sitesRev, outMap
	} else {
		fr := alHead(stk)
		rem := alTail(stk)
		tag := alAt(fr, 0)
		if alEq(tag, alSym("exit")) {
			return xafDiscWalkLoop(
				rem,
				fileIdx,
				fnHasCmts,
				fileHasInt,
				seq,
				sitesRev,
				alPut(outMap, alAt(fr, 1), seq),
			)
		} else {
			nd := alAt(fr, 1)
			bound := alAt(fr, 2)
			fctx := alAt(fr, 3)
			k := alAt(nd, 0)
			if (!(alEq(k, alSym("list")))) {
				return xafDiscWalkLoop(rem, fileIdx, fnHasCmts, fileHasInt, seq, sitesRev, outMap)
			} else {
				items := alAt(nd, 1)
				if (items == nil) {
					return xafDiscWalkLoop(rem, fileIdx, fnHasCmts, fileHasInt, seq, sitesRev, outMap)
				} else {
					hd := xafItemNode(alHead(items))
					hn := xafSymLow(hd)
					if alTruthy(xafDiscSkipFormP(hn, bound)) {
						return xafDiscWalkLoop(rem, fileIdx, fnHasCmts, fileHasInt, seq, sitesRev, outMap)
					} else {
						inId := alWrap((seq + 1))
						recOk := ((!(hn == nil)) && (!alTruthy(xafT2BadTmplHeadP(hd))))
						sites2 := func() any { if alTruthy(recOk) { return alCons([]any{fileIdx, inId, nd, bound, fctx, fnHasCmts, fileHasInt}, sitesRev) }; return sitesRev }()
						rem1 := alCons([]any{alSym("exit"), inId}, rem)
						stk2 := func() any {
							if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
								(xafListLen(items) >= 3) &&
								alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
								rhsPairs, nb := xafDiscPrepLetBnds(
							alAt(xafItemNode(alHead(alTail(items))), 1),
							bound,
							bound,
							alEqual(hn, "let*"),
							nil,
						)
								s1 := xafDiscPushItems(alTail(alTail(items)), nb, fctx, rem1)
								return xafDiscPushPairsRev(reverse(rhsPairs), fctx, s1)
							} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) &&
								(xafListLen(items) >= 4) &&
								alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
								b2 := xafBindParamsMap(alAt(xafItemNode(alHead(alTail(items))), 1), bound)
								s1 := xafDiscPushItems(alTail(alTail(alTail(items))), b2, fctx, rem1)
								return alCons([]any{alSym("enter"), xafItemNode(nth(2, items)), bound, fctx}, s1)
							} else if (alEqual(hn, "lambda") &&
								(xafListLen(items) >= 3) &&
								alTruthy(xafParamSpecNodeP(xafItemNode(alHead(alTail(items)))))) {
								b2 := xafBindParamSpec(xafItemNode(alHead(alTail(items))), bound)
								_lhdr, lbody := xafSkipLambdaHeader(alTail(alTail(items)))
								return xafDiscPushItems(lbody, b2, fctx, rem1)
							} else if (alEqual(hn, "case") && (xafListLen(items) >= 2)) {
								s1 := xafDiscPushCaseCls(reverse(alTail(alTail(items))), bound, fctx, rem1)
								return alCons([]any{alSym("enter"), xafItemNode(alHead(alTail(items))), bound, fctx}, s1)
							} else if (alEqual(hn, "match") && (xafListLen(items) >= 2)) {
								s1 := xafDiscPushMatchCls(reverse(alTail(alTail(items))), bound, fctx, rem1)
								return alCons([]any{alSym("enter"), xafItemNode(alHead(alTail(items))), bound, fctx}, s1)
							} else if alEqual(hn, "recv-match") {
								return xafDiscPushMatchCls(reverse(alTail(items)), bound, fctx, rem1)
							} else if alEqual(hn, "cond") {
								return xafDiscPushCondCls(reverse(alTail(items)), bound, fctx, rem1)
							} else if (alEqual(hn, "->>") && pairp(alTail(items))) {
								s1 := xafDiscPushThreadSteps(reverse(alTail(alTail(items))), bound, fctx, rem1)
								return alCons([]any{alSym("enter"), xafItemNode(alHead(alTail(items))), bound, fctx}, s1)
							} else {
								return xafDiscPushItems(
									func() any { if (hn == nil) { return items }; return alTail(items) }(),
									bound,
									fctx,
									rem1,
								)
							}
						}()
						return xafDiscWalkLoop(stk2, fileIdx, fnHasCmts, fileHasInt, inId, sites2, outMap)
					}
				}
			}
		}
	}
}

// Attach each site's DFS exit timestamp (`out-id`) for O(1) non-overlapping match skipping.
func xafDiscFinalizeSites(rawSites any, outMap any, acc any) any {
	if (rawSites == nil) {
		return acc
	} else {
		s := alHead(rawSites)
		inId := alAt(s, 1)
		outId := alGet(outMap, inId)
		return xafDiscFinalizeSites(
			alTail(rawSites),
			outMap,
			alCons([]any{
				alAt(s, 0),
				inId,
				func() any { if (outId == nil) { return inId }; return outId }(),
				alAt(s, 2),
				alAt(s, 3),
				alAt(s, 4),
				alAt(s, 5),
				alAt(s, 6),
				0,
			}, acc),
		)
	}
}

// Collect every symbol occurring anywhere in a file so generated macro names never collide.
func xafDiscCollectSymsLoop(stk any, used any) any {
	if (stk == nil) {
		return used
	} else {
		nd := alHead(stk)
		rem := alTail(stk)
		k := alAt(nd, 0)
		if alEq(k, alSym("atom")) {
			if alTruthy(xafIsSymNode(nd)) {
				return xafDiscCollectSymsLoop(rem, alPut(used, alAt(nd, 2), true))
			} else {
				return xafDiscCollectSymsLoop(rem, used)
			}
		} else if alEq(k, alSym("quote")) {
			return xafDiscCollectSymsLoop(alCons(xafItemNode(alAt(nd, 2)), rem), used)
		} else if (alEq(k, alSym("list")) || alEq(k, alSym("vec"))) {
			return xafDiscCollectSymsLoop(xafPushItemNodes(alAt(nd, 1), rem), used)
		} else if alEq(k, alSym("dot")) {
			return xafDiscCollectSymsLoop(
				xafPushItemNodes(alAt(nd, 1), alCons(xafItemNode(alAt(nd, 2)), rem)),
				used,
			)
		} else {
			return xafDiscCollectSymsLoop(rem, used)
		}
	}
}

// Walk top-level definitions in a file, updating import fold contexts and extracting expression sites from function bodies.
func xafDiscCollectTopForms(items any, bound any, fctx any, mmods any, mexports any, aconf any, fileIdx any, seq any, sitesRev any, outMap any) (any, any, any) {
	if (items == nil) {
		return seq, sitesRev, outMap
	} else {
		nd := xafItemNode(alHead(items))
		if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
			xs := alAt(nd, 1)
			hn := xafSymLow(xafItemNode(alHead(xs)))
			if alEqual(hn, "import") {
				fctx2 := xafApplyImportToFctx(nd, fctx, mmods, mexports, aconf)
				b2 := alPut(bound, "__xaf_fold_ctx__", fctx2)
				return xafDiscCollectTopForms(
					alTail(items),
					b2,
					fctx2,
					mmods,
					mexports,
					aconf,
					fileIdx,
					seq,
					sitesRev,
					outMap,
				)
			} else if (alTruthy(xafDefunHeadP(hn)) &&
				(xafListLen(xs) >= 4) &&
				alTruthy(xafParamSpecNodeP(xafItemNode(nth(2, xs))))) {
				hdrNd := xafItemNode(alHead(alTail(xs)))
				pNd := xafItemNode(nth(2, xs))
				b1 := func() any { if alEq(alAt(hdrNd, 0), alSym("list")) { return alPut(bound, "__xaf_fn_tparams__", xafTypeHdrTparams(hdrNd)) }; return bound }()
				b2 := xafBindParamSpec(pNd, b1)
				fnHasCmts := xafCstHasCmtsP(nd)
				fnHasInt := xafHasInternalSymLoop([]any{nd})
				hdr, rest1 := xafSkipDefunHeader(alTail(alTail(alTail(xs))))
				ctrs, body := xafSkipDefunContracts(rest1, nil)
				stk0 := xafDiscPushItems(body, b2, fctx, nil)
				seq2, sites2, om2 := xafDiscWalkLoop(stk0, fileIdx, fnHasCmts, fnHasInt, seq, sitesRev, outMap)
				return xafDiscCollectTopForms(
					alTail(items),
					bound,
					fctx,
					mmods,
					mexports,
					aconf,
					fileIdx,
					seq2,
					sites2,
					om2,
				)
			} else {
				return xafDiscCollectTopForms(
					alTail(items),
					bound,
					fctx,
					mmods,
					mexports,
					aconf,
					fileIdx,
					seq,
					sitesRev,
					outMap,
				)
			}
		} else {
			return xafDiscCollectTopForms(
				alTail(items),
				bound,
				fctx,
				mmods,
				mexports,
				aconf,
				fileIdx,
				seq,
				sitesRev,
				outMap,
			)
		}
	}
}

// Parse all input files, extract expression sites with lexical contexts, and collect all used symbol names.
func xafDiscParseAllFiles(srcPairs any, fileIdx any, accSites any, used any) (any, any, any) {
	if (srcPairs == nil) {
		return true, reverse(accSites), used
	} else {
		pair := alHead(srcPairs)
		path := alHead(pair)
		src := alTail(pair)
		ok, items, trail := xafParseCst(src)
		if (ok == nil) {
			return nil, alCat("alien-fmt parse error in ", path, ": ", items), used
		} else {
			hasUq := xafItemsHaveUqOrImpLoop(items, nil)
			initB := func() any { if alTruthy(hasUq) { return alPut(map[any]any{}, "__xaf_uq_file__", true) }; return map[any]any{} }()
			b0, mmods, mexports := xafCollectMacrosWithMods(items, initB)
			fctx0 := xafBuildFoldCtxInit(items, nil, nil)
			aconf := xafCollectAliasConflicts(items, mmods, map[any]any{})
			b1 := alPut(alPut(alPut(alPut(b0, "__xaf_mmods__", mmods), "__xaf_mexports__", mexports), "__xaf_file_topdefs__", alAt(fctx0, 2)), "__xaf_fold_ctx__", fctx0)
			u1 := xafPutStrList(
				mapKeys(alAt(fctx0, 2)),
				xafPutStrList(mapKeys(alAt(fctx0, 3)), xafPutStrList(mapKeys(mmods), used)),
			)
			u2 := xafDiscCollectSymsLoop(xafPushItemNodes(items, nil), u1)
			seq, sitesRev, outMap := xafDiscCollectTopForms(items, b1, fctx0, mmods, mexports, aconf, fileIdx, 0, nil, map[any]any{})
			fsites := xafDiscFinalizeSites(sitesRev, outMap, nil)
			acc2 := xafRevAppend(fsites, accSites)
			return xafDiscParseAllFiles(alTail(srcPairs), alWrap((fileIdx + 1)), acc2, u2)
		}
	}
}

// Produce the skeleton token for an atom (preserving gensyms, booleans, keywords, and optionally short literals).
func xafDiscSkelAtom(nd any, exactLitP any) any {
	raw := alAt(nd, 1)
	low := alAt(nd, 2)
	if alTruthy(xafIsGsNodeP(nd)) {
		return low
	} else if (alEqual(low, "nil") || alEqual(low, "t")) {
		return low
	} else if ((alLen(raw) > 0) && (alAt(raw, 0) == 58)) {
		return low
	} else if ((alLen(raw) > 0) && (alAt(raw, 0) == 34)) {
		if (alTruthy(exactLitP) && (alLen(raw) <= 18)) {
			return raw
		} else {
			return "$S"
		}
	} else if alTruthy(xafAtomIsNumP(raw)) {
		if alTruthy(exactLitP) {
			return raw
		} else {
			return "$N"
		}
	} else {
		return "_"
	}
}

// Build the skeleton string for a `let`/`let*` binding header.
func xafDiscSkelLetBnds(bitems any, d any, exactLitP any, maskRhsP any, acc any) any {
	if (bitems == nil) {
		return bytesConcat(reverse(acc))
	} else {
		bnd := xafItemNode(alHead(bitems))
		s := func() any {
			if (alEq(alAt(bnd, 0), alSym("list")) && (xafListLen(alAt(bnd, 1)) == 2)) {
				lhs := xafItemNode(alHead(alAt(bnd, 1)))
				rhs := xafItemNode(alHead(alTail(alAt(bnd, 1))))
				ls := func() any { if alTruthy(xafIsGsNodeP(lhs)) { return alAt(lhs, 2) }; return "_" }()
				rs := func() any { if alTruthy(maskRhsP) { return "_" }; return xafDiscSkel(rhs, alWrap((d - 1)), exactLitP) }()
				return alCat("(", ls, " ", rs, ")")
			} else {
				return "_"
			}
		}()
		acc2 := func() any { if (acc == nil) { return []any{s} }; return alCons(s, alCons(" ", acc)) }()
		return xafDiscSkelLetBnds(alTail(bitems), d, exactLitP, maskRhsP, acc2)
	}
}

// Build the skeleton string for `cond` clauses at a bounded depth.
func xafDiscSkelCondCls(cls any, d any, exactLitP any, acc any) any {
	if (cls == nil) {
		return bytesConcat(reverse(acc))
	} else {
		cnd := xafItemNode(alHead(cls))
		s := func() any { if alEq(alAt(cnd, 0), alSym("list")) { return alCat("(", xafDiscSkelItems(alAt(cnd, 1), alWrap((d - 1)), exactLitP, nil), ")") }; return "_" }()
		acc2 := func() any { if (acc == nil) { return []any{s} }; return alCons(s, alCons(" ", acc)) }()
		return xafDiscSkelCondCls(alTail(cls), d, exactLitP, acc2)
	}
}

// Build the space-separated skeleton string for a sequence of CST items.
func xafDiscSkelItems(items any, d any, exactLitP any, acc any) any {
	if (items == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := xafDiscSkel(xafItemNode(alHead(items)), d, exactLitP)
		acc2 := func() any { if (acc == nil) { return []any{s} }; return alCons(s, alCons(" ", acc)) }()
		return xafDiscSkelItems(alTail(items), d, exactLitP, acc2)
	}
}

// Compute a depth-bounded structural skeleton key to bucket potentially anti-unifiable sites.
func xafDiscSkel(nd any, d any, exactLitP any) any {
	k := alAt(nd, 0)
	if (d <= 0) {
		if alEq(k, alSym("atom")) {
			low := alAt(nd, 2)
			if (alTruthy(xafIsGsNodeP(nd)) || alEqual(low, "nil") || alEqual(low, "t")) {
				return low
			} else {
				return "_"
			}
		} else if (alEq(k, alSym("quote")) && alEqual(alAt(nd, 1), "'")) {
			return "'_"
		} else {
			return "_"
		}
	} else if alEq(k, alSym("atom")) {
		return xafDiscSkelAtom(nd, exactLitP)
	} else if alEq(k, alSym("quote")) {
		if alEqual(alAt(nd, 1), "'") {
			in := xafItemNode(alAt(nd, 2))
			if (alEq(alAt(in, 0), alSym("atom")) && (alTruthy(exactLitP) || (d >= 2))) {
				return alCat("'", alAt(in, 1))
			} else {
				return "'_"
			}
		} else {
			return "_"
		}
	} else if alEq(k, alSym("list")) {
		items := alAt(nd, 1)
		if (items == nil) {
			return "()"
		} else {
			hd := xafItemNode(alHead(items))
			hn := xafSymLow(hd)
			if alEqual(hn, "quote") {
				if ((xafListLen(items) == 2) && alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("atom"))) {
					return alCat("'", alAt(xafItemNode(alHead(alTail(items))), 1))
				} else {
					return "'_"
				}
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
				(xafListLen(items) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				bs := xafDiscSkelLetBnds(alAt(xafItemNode(alHead(alTail(items))), 1), d, exactLitP, nil, nil)
				bds := xafDiscSkelItems(alTail(alTail(items)), alWrap((d - 1)), exactLitP, nil)
				return alCat("(", hn, " (", bs, ") ", bds, ")")
			} else if (alEqual(hn, "cond") && pairp(alTail(items))) {
				return alCat("(cond ", xafDiscSkelCondCls(alTail(items), d, exactLitP, nil), ")")
			} else {
				hs := func() any { if (hn == nil) { return xafDiscSkel(hd, alWrap((d - 1)), exactLitP) }; return alAt(hd, 1) }()
				as := func() any { if (alTail(items) == nil) { return "" }; return alCat(" ", xafDiscSkelItems(alTail(items), alWrap((d - 1)), exactLitP, nil)) }()
				return alCat("(", hs, as, ")")
			}
		}
	} else {
		return "_"
	}
}

// Coarse skeleton focusing on let-body or first-child/if-guard shape.
func xafDiscSkelCoarse(nd any) any {
	items := alAt(nd, 1)
	hd := xafItemNode(alHead(items))
	hn := xafSymLow(hd)
	n := xafListLen(items)
	if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
		(n >= 3) &&
		alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
		bs := xafDiscSkelLetBnds(alAt(xafItemNode(alHead(alTail(items))), 1), 1, nil, true, nil)
		bds := xafDiscSkelItems(alTail(alTail(items)), 2, nil, nil)
		return alCat("1:(", hn, " (", bs, ") ", bds, ")")
	} else if (alEqual(hn, "if") && (n == 4)) {
		ts := xafDiscSkel(xafItemNode(alHead(alTail(items))), 1, nil)
		s1 := xafDiscSkel(xafItemNode(nth(2, items)), 0, nil)
		s2 := xafDiscSkel(xafItemNode(nth(3, items)), 0, nil)
		return alCat("1:(if ", ts, " ", s1, " ", s2, ")")
	} else if (n >= 2) {
		a0 := xafDiscSkel(xafItemNode(alHead(alTail(items))), 1, nil)
		return alCat("1:(", alAt(hd, 1), "/", alStr(n), " ", a0, ")")
	} else {
		return nil
	}
}

// Compute an extra shallow skeleton key capturing `let`/`let*` shape and `if`-with-nil/t idioms.
func xafDiscSkelExtra(nd any) any {
	items := alAt(nd, 1)
	hd := xafItemNode(alHead(items))
	hn := xafSymLow(hd)
	n := xafListLen(items)
	if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
		(n >= 3) &&
		alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
		bs := xafDiscSkelLetBnds(alAt(xafItemNode(alHead(alTail(items))), 1), 1, nil, true, nil)
		bds := xafDiscSkelItems(alTail(alTail(items)), 1, nil, nil)
		return alCat("4:(", hn, " (", bs, ") ", bds, ")")
	} else if (alEqual(hn, "if") && (n == 4)) {
		s1 := xafDiscSkel(xafItemNode(nth(2, items)), 0, nil)
		s2 := xafDiscSkel(xafItemNode(nth(3, items)), 0, nil)
		if (alEqual(s1, "nil") || alEqual(s2, "nil") || alEqual(s1, "t") || alEqual(s2, "t")) {
			return alCat("4:(if _ ", s1, " ", s2, ")")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Repeated-arg equality-class key for lists with 2..6 args (catches (* e e) etc.).
// Find the earliest index of a structurally equal argument to assign repetition equivalence classes.
func xafDiscFindEqArg(nd any, seen any, idx any) any {
	if (seen == nil) {
		return -1
	} else if alTruthy(xafNodeStructEq(nd, alHead(seen))) {
		return idx
	} else {
		return xafDiscFindEqArg(nd, alTail(seen), alWrap((idx + 1)))
	}
}

// Encode repeated-argument positions (e.g., `0,0`) for calls with 2-6 arguments, or nil if none repeat.
func xafDiscRepClasses(args any, seen any, nextC any, hasDup any, acc any) any {
	if (args == nil) {
		if alTruthy(hasDup) {
			return bytesConcat(reverse(acc))
		} else {
			return nil
		}
	} else {
		nd := xafItemNode(alHead(args))
		found := xafDiscFindEqArg(nd, seen, 0)
		sep := func() any { if (acc == nil) { return "" }; return "," }()
		if (found >= 0) {
			return xafDiscRepClasses(alTail(args), seen, nextC, true, alCons(alCat(sep, alStr(found)), acc))
		} else {
			return xafDiscRepClasses(
				alTail(args),
				xafAppend(seen, []any{nd}),
				alWrap((nextC + 1)),
				hasDup,
				alCons(alCat(sep, alStr(nextC)), acc),
			)
		}
	}
}

// Build a repeated-argument bucket key (catching patterns like `(* e e)` across distinct subtrees).
func xafDiscSkelRep(nd any) any {
	items := alAt(nd, 1)
	n := xafListLen(items)
	if ((n >= 3) && (n <= 7)) {
		cls := xafDiscRepClasses(alTail(items), nil, 0, nil, nil)
		if (cls == nil) {
			return nil
		} else {
			return alCat("R:", alAt(xafItemNode(alHead(items)), 1), "/", alStr(n), ":", cls)
		}
	} else {
		return nil
	}
}

// Insert an expression instance into a skeleton bucket while preserving first-seen key order.
func xafDiscAddBucket(bmap any, bkeys any, key any, inst any) any {
	if (key == nil) {
		return alValues(bmap, bkeys)
	} else if alHas(bmap, key) {
		return alValues(alPut(bmap, key, alCons(inst, alGet(bmap, key))), bkeys)
	} else {
		return alValues(alPut(bmap, key, []any{inst}), alCons(key, bkeys))
	}
}

// Build a `head#arity` index key to narrow whole-program match counting to compatible sites.
func xafDiscHeadArityKey(nd any) any {
	items := alAt(nd, 1)
	hn := xafSymLow(xafItemNode(alHead(items)))
	return alCat(hn, "#", alStr(xafListLen(items)))
}

// Reverse each accumulated candidate-site list into source order and prepend its count for O(1) bucket pruning during discovery.
func xafDiscFinalizeSiteIdx(ks any, siteIdx any) any {
	if (ks == nil) {
		return siteIdx
	} else {
		k := alHead(ks)
		rs := alGet(siteIdx, k)
		fs := reverse(rs)
		return xafDiscFinalizeSiteIdx(alTail(ks), alPut(siteIdx, k, alCons(xafListLen(fs), fs)))
	}
}

// Secondary exact index key for sites whose child-1 is a non-empty list with symbol head or an atom.
func xafDiscSiteSubkey(hak any, nd any) any {
	its := alAt(nd, 1)
	if (!pairp(alTail(its))) {
		return nil
	} else {
		c1 := xafItemNode(alHead(alTail(its)))
		k := alAt(c1, 0)
		if alEq(k, alSym("atom")) {
			return alCat(hak, ":A:", alAt(c1, 2))
		} else if (alEq(k, alSym("list")) && pairp(alAt(c1, 1))) {
			hd := xafItemNode(alHead(alAt(c1, 1)))
			if alTruthy(xafIsSymNode(hd)) {
				return alCat(hak, ":L:", alStr(xafListLen(alAt(c1, 1))), ":", alAt(hd, 2))
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Index extracted sites by `head#arity` and assign medium-sized sites to multi-depth skeleton buckets.
func xafDiscIndexSites(sites any, scopedP any, siteIdx any, bmap any, bkeys any) (any, any, any) {
	if (sites == nil) {
		return xafDiscFinalizeSiteIdx(mapKeys(siteIdx), siteIdx), bmap, reverse(bkeys)
	} else {
		s := alHead(sites)
		nd := alAt(s, 3)
		bound := alAt(s, 4)
		fctx := alAt(s, 5)
		sz := xafDiscNodeCountCapped(nd, 81)
		s2 := func() any { if (sz <= 80) { return []any{alAt(s, 0), alAt(s, 1), alAt(s, 2), nd, bound, fctx, alAt(s, 6), alAt(s, 7), sz} }; return s }()
		hak := xafDiscHeadArityKey(nd)
		siteIdx1 := alPut(siteIdx, hak, alCons(s2, alMapGetOr(siteIdx, hak, nil)))
		subk := xafDiscSiteSubkey(hak, nd)
		siteIdx2 := func() any { if (subk == nil) { return siteIdx1 }; return alPut(siteIdx1, subk, alCons(s2, alMapGetOr(siteIdx1, subk, nil))) }()
		if ((sz < 5) || (sz > 80)) {
			return xafDiscIndexSites(alTail(sites), scopedP, siteIdx2, bmap, bkeys)
		} else {
			anorm := xafDiscAlphaNorm(nd, scopedP)
			inst := []any{anorm, bound, fctx}
			k1 := xafDiscSkelCoarse(anorm)
			k2 := alCat("2:", xafDiscSkel(anorm, 2, nil))
			k3 := alCat("3:", xafDiscSkel(anorm, 3, true))
			k4 := xafDiscSkelExtra(anorm)
			kr := xafDiscSkelRep(anorm)
			bm1, bk1 := xafDiscAddBucket(bmap, bkeys, k1, inst)
			bm2, bk2 := xafDiscAddBucket(bm1, bk1, k2, inst)
			bm3, bk3 := xafDiscAddBucket(bm2, bk2, k3, inst)
			bm4, bk4 := xafDiscAddBucket(bm3, bk3, k4, inst)
			bm5, bk5 := xafDiscAddBucket(bm4, bk4, kr, inst)
			return xafDiscIndexSites(alTail(sites), scopedP, siteIdx2, bm5, bk5)
		}
	}
}

// Compare two item lists for exact raw-text and structure equality during LGG computation.
func xafDiscExactEqList(xs any, ys any) any {
	if ((xs == nil) && (ys == nil)) {
		return true
	} else if ((xs == nil) || (ys == nil)) {
		return nil
	} else if alTruthy(xafDiscExactEq(xafItemNode(alHead(xs)), xafItemNode(alHead(ys)))) {
		return xafDiscExactEqList(alTail(xs), alTail(ys))
	} else {
		return nil
	}
}

// Compare two CST nodes for exact raw-text and tag equality (stricter than case-insensitive structural equality).
func xafDiscExactEq(a any, b any) any {
	ka := alAt(a, 0)
	kb := alAt(b, 0)
	if (!(alEq(ka, kb))) {
		return nil
	} else if alEq(ka, alSym("atom")) {
		return (alEq(xafIsSymNode(a), xafIsSymNode(b)) && alEqual(alAt(a, 1), alAt(b, 1)))
	} else if alEq(ka, alSym("quote")) {
		return alAnd(
			alEqual(alAt(a, 1), alAt(b, 1)),
			func() any {
				return xafDiscExactEq(xafItemNode(alAt(a, 2)), xafItemNode(alAt(b, 2)))
			},
		)
	} else if (alEq(ka, alSym("list")) || alEq(ka, alSym("vec"))) {
		return xafDiscExactEqList(alAt(a, 1), alAt(b, 1))
	} else if alEq(ka, alSym("dot")) {
		return alAnd(
			xafDiscExactEqList(alAt(a, 1), alAt(b, 1)),
			func() any {
				return xafDiscExactEq(xafItemNode(alAt(a, 2)), xafItemNode(alAt(b, 2)))
			},
		)
	} else {
		return nil
	}
}

// Check whether a generalized LGG node is a placeholder `hole`.
func xafDiscIsHoleP(nd any) any {
	return alEq(alAt(nd, 0), alSym("hole"))
}

// Identify AST nodes (vectors, dotted pairs, quotes/unquotes) that cannot appear literally inside a template.
func xafDiscNonTmplNodeP(nd any) any {
	k := alAt(nd, 0)
	return alOr(
		alEq(k, alSym("vec")),
		func() any {
			return alOr(
				alEq(k, alSym("dot")),
				func() any {
					return alOr(
						xafIsAnyQqP(nd),
						func() any {
							return alOr(
								xafIsUnqSpliceP(nd),
								func() any {
									return ((!(xafUnqInner(nd) == nil)) ||
										(alEq(k, alSym("quote")) &&
											(!(alEqual(alAt(nd, 1), "'") && alTruthy(xafT2QuoteLiteralOkP(nd))))))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Sanitize a list of CST items by replacing non-template nodes with holes.
func xafDiscSanitizeItems(items any, hcnt any, acc any) (any, any) {
	if (items == nil) {
		return reverse(acc), hcnt
	} else {
		nd2, hc2 := xafDiscSanitizeInit(xafItemNode(alHead(items)), hcnt)
		return xafDiscSanitizeItems(alTail(items), hc2, alCons(xafMkItem(nil, nd2, ""), acc))
	}
}

// Sanitize `let`/`let*` bindings before starting LGG folding, failing on non-template LHS nodes.
func xafDiscSanitizeLetBnds(bitems any, hcnt any, acc any) (any, any, any) {
	if (bitems == nil) {
		return true, reverse(acc), hcnt
	} else {
		bnd := xafItemNode(alHead(bitems))
		if (alEq(alAt(bnd, 0), alSym("list")) && (xafListLen(alAt(bnd, 1)) == 2)) {
			lhs := xafItemNode(alHead(alAt(bnd, 1)))
			rhs := xafItemNode(alHead(alTail(alAt(bnd, 1))))
			if alTruthy(xafDiscNonTmplNodeP(lhs)) {
				return nil, nil, hcnt
			} else {
				rhs2, hc2 := xafDiscSanitizeInit(rhs, hcnt)
				nb := xafMkListNode([]any{xafMkItem(nil, xafDiscStripSpans(lhs), ""), xafMkItem(nil, rhs2, "")}, nil)
				return xafDiscSanitizeLetBnds(alTail(bitems), hc2, alCons(xafMkItem(nil, nb, ""), acc))
			}
		} else {
			return nil, nil, hcnt
		}
	}
}

// Convert a bucket's first instance into an initial LGG template with non-template subtrees replaced by holes.
func xafDiscSanitizeInit(nd any, hcnt any) any {
	if alTruthy(xafDiscNonTmplNodeP(nd)) {
		return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
	} else if alEq(alAt(nd, 0), alSym("atom")) {
		return alValues([]any{alSym("atom"), alAt(nd, 1), alAt(nd, 2), -1, -1, -1, alAt(nd, 6)}, hcnt)
	} else if alEq(alAt(nd, 0), alSym("quote")) {
		return alValues(xafDiscStripSpans(nd), hcnt)
	} else if alEq(alAt(nd, 0), alSym("list")) {
		items := alAt(nd, 1)
		if (items == nil) {
			return alValues(xafMkListNode(nil, nil), hcnt)
		} else {
			hn := xafSymLow(xafItemNode(alHead(items)))
			if alEqual(hn, "quote") {
				if ((xafListLen(items) == 2) && alTruthy(xafT2QuoteLiteralOkP(xafItemNode(alHead(alTail(items)))))) {
					return alValues(xafDiscStripSpans(nd), hcnt)
				} else {
					return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
				}
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
				(xafListLen(items) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				okb, b2, hc1 := xafDiscSanitizeLetBnds(alAt(xafItemNode(alHead(alTail(items))), 1), hcnt, nil)
				if (okb == nil) {
					return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
				} else {
					bd2, hc2 := xafDiscSanitizeItems(alTail(alTail(items)), hc1, nil)
					return alValues(xafMkListNode(
						alCons(xafMkItem(nil, xafDiscStripSpans(xafItemNode(alHead(items))), ""), alCons(xafMkItem(nil, xafMkListNode(b2, nil), ""), bd2)),
						nil,
					), hc2)
				}
			} else {
				xs2, hc1 := xafDiscSanitizeItems(items, hcnt, nil)
				return alValues(xafMkListNode(xs2, nil), hc1)
			}
		}
	} else {
		return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
	}
}

// Compute pairwise LGG across two equal-length item lists, aborting if holes exceed 16.
func xafDiscLggItems(aitems any, bitems any, hcnt any, acc any) any {
	if (hcnt > 16) {
		return alValues(nil, nil, hcnt)
	} else if ((aitems == nil) && (bitems == nil)) {
		return alValues(true, reverse(acc), hcnt)
	} else if ((aitems == nil) || (bitems == nil)) {
		return alValues(nil, nil, hcnt)
	} else {
		n2, hc2 := xafDiscLggPair(xafItemNode(alHead(aitems)), xafItemNode(alHead(bitems)), hcnt)
		if (hc2 > 16) {
			return alValues(nil, nil, hc2)
		} else {
			return xafDiscLggItems(alTail(aitems), alTail(bitems), hc2, alCons(xafMkItem(nil, n2, ""), acc))
		}
	}
}

// Compute pairwise LGG across `let`/`let*` bindings, requiring identical binder symbols on the LHS.
func xafDiscLggLetBnds(aitems any, bitems any, hcnt any, acc any) any {
	if (hcnt > 16) {
		return alValues(nil, nil, hcnt)
	} else if ((aitems == nil) && (bitems == nil)) {
		return alValues(true, reverse(acc), hcnt)
	} else if ((aitems == nil) || (bitems == nil)) {
		return alValues(nil, nil, hcnt)
	} else {
		ab := xafItemNode(alHead(aitems))
		bb := xafItemNode(alHead(bitems))
		if ((!(alEq(alAt(ab, 0), alSym("list")))) ||
			(!(alEq(alAt(bb, 0), alSym("list")))) ||
			(!(xafListLen(alAt(ab, 1)) == 2)) ||
			(!(xafListLen(alAt(bb, 1)) == 2))) {
			return alValues(nil, nil, hcnt)
		} else {
			alhs := xafItemNode(alHead(alAt(ab, 1)))
			arhs := xafItemNode(alHead(alTail(alAt(ab, 1))))
			blhs := xafItemNode(alHead(alAt(bb, 1)))
			brhs := xafItemNode(alHead(alTail(alAt(bb, 1))))
			if (!(alEq(alAt(alhs, 0), alSym("atom")) &&
				alEq(alAt(blhs, 0), alSym("atom")) &&
				alEq(xafIsSymNode(alhs), xafIsSymNode(blhs)) &&
				alEqual(alAt(alhs, 1), alAt(blhs, 1)))) {
				return alValues(nil, nil, hcnt)
			} else {
				rhs2, hc2 := xafDiscLggPair(arhs, brhs, hcnt)
				if (hc2 > 16) {
					return alValues(nil, nil, hc2)
				} else {
					nb := xafMkListNode(
						[]any{
							xafMkItem(
								nil,
								[]any{alSym("atom"), alAt(alhs, 1), alAt(alhs, 2), -1, -1, -1, alAt(alhs, 6)},
								"",
							),
							xafMkItem(nil, rhs2, ""),
						},
						nil,
					)
					return xafDiscLggLetBnds(alTail(aitems), alTail(bitems), hc2, alCons(xafMkItem(nil, nb, ""), acc))
				}
			}
		}
	}
}

// Compute pairwise LGG across `cond` clauses of matching length.
func xafDiscLggCondCls(acls any, bcls any, hcnt any, acc any) any {
	if (hcnt > 16) {
		return alValues(nil, nil, hcnt)
	} else if ((acls == nil) && (bcls == nil)) {
		return alValues(true, reverse(acc), hcnt)
	} else if ((acls == nil) || (bcls == nil)) {
		return alValues(nil, nil, hcnt)
	} else {
		ac := xafItemNode(alHead(acls))
		bc := xafItemNode(alHead(bcls))
		if ((!(alEq(alAt(ac, 0), alSym("list")))) ||
			(!(alEq(alAt(bc, 0), alSym("list")))) ||
			(!(xafListLen(alAt(ac, 1)) == xafListLen(alAt(bc, 1))))) {
			return alValues(nil, nil, hcnt)
		} else {
			okc, xs2, hc2 := xafDiscLggItems(alAt(ac, 1), alAt(bc, 1), hcnt, nil)
			if (okc == nil) {
				return alValues(nil, nil, hc2)
			} else {
				return xafDiscLggCondCls(
					alTail(acls),
					alTail(bcls),
					hc2,
					alCons(xafMkItem(nil, xafMkListNode(xs2, nil), ""), acc),
				)
			}
		}
	}
}

// Compute pairwise LGG across `case` clauses, requiring identical datum keys.
func xafDiscLggCaseCls(acls any, bcls any, hcnt any, acc any) any {
	if (hcnt > 16) {
		return alValues(nil, nil, hcnt)
	} else if ((acls == nil) && (bcls == nil)) {
		return alValues(true, reverse(acc), hcnt)
	} else if ((acls == nil) || (bcls == nil)) {
		return alValues(nil, nil, hcnt)
	} else {
		ac := xafItemNode(alHead(acls))
		bc := xafItemNode(alHead(bcls))
		if ((!(alEq(alAt(ac, 0), alSym("list")))) ||
			(!(alEq(alAt(bc, 0), alSym("list")))) ||
			(!(xafListLen(alAt(ac, 1)) == xafListLen(alAt(bc, 1)))) ||
			(alAt(ac, 1) == nil) ||
			(!(alTruthy(xafDiscExactEq(xafItemNode(alHead(alAt(ac, 1))), xafItemNode(alHead(alAt(bc, 1)))))))) {
			return alValues(nil, nil, hcnt)
		} else {
			okb, b2, hc2 := xafDiscLggItems(alTail(alAt(ac, 1)), alTail(alAt(bc, 1)), hcnt, nil)
			if (okb == nil) {
				return alValues(nil, nil, hc2)
			} else {
				nc := xafMkListNode(alCons(alHead(alAt(ac, 1)), b2), nil)
				return xafDiscLggCaseCls(alTail(acls), alTail(bcls), hc2, alCons(xafMkItem(nil, nc, ""), acc))
			}
		}
	}
}

// Compute Plotkin's least general generalization (anti-unification) of two AST nodes with a 16-hole cap.
func xafDiscLggPair(a any, b any, hcnt any) any {
	if alTruthy(xafDiscIsHoleP(a)) {
		return alValues(a, hcnt)
	} else if (alTruthy(xafDiscNonTmplNodeP(a)) || alTruthy(xafDiscNonTmplNodeP(b))) {
		return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
	} else if (!(alEq(alAt(a, 0), alAt(b, 0)))) {
		return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
	} else if alEq(alAt(a, 0), alSym("atom")) {
		if (alEq(xafIsSymNode(a), xafIsSymNode(b)) && alEqual(alAt(a, 1), alAt(b, 1))) {
			return alValues([]any{alSym("atom"), alAt(a, 1), alAt(a, 2), -1, -1, -1, alAt(a, 6)}, hcnt)
		} else {
			return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
		}
	} else if alEq(alAt(a, 0), alSym("quote")) {
		if (alEqual(alAt(a, 1), "'") &&
			alEqual(alAt(b, 1), "'") &&
			alTruthy(xafT2QuoteLiteralOkP(a)) &&
			alTruthy(xafDiscExactEq(a, b))) {
			return alValues(xafDiscStripSpans(a), hcnt)
		} else {
			return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
		}
	} else if alEq(alAt(a, 0), alSym("list")) {
		aitems := alAt(a, 1)
		bitems := alAt(b, 1)
		if ((aitems == nil) && (bitems == nil)) {
			return alValues(xafMkListNode(nil, nil), hcnt)
		} else if ((aitems == nil) || (bitems == nil) || (!(xafListLen(aitems) == xafListLen(bitems)))) {
			return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
		} else {
			ahd := xafItemNode(alHead(aitems))
			bhd := xafItemNode(alHead(bitems))
			ahn := xafSymLow(ahd)
			bhn := xafSymLow(bhd)
			if ((ahn == nil) || (bhn == nil) || (!(alEqual(alAt(ahd, 1), alAt(bhd, 1))))) {
				return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
			} else if alEqual(ahn, "quote") {
				if ((xafListLen(aitems) == 2) &&
					alTruthy(xafT2QuoteLiteralOkP(xafItemNode(alHead(alTail(aitems))))) &&
					alTruthy(xafDiscExactEq(a, b))) {
					return alValues(xafDiscStripSpans(a), hcnt)
				} else {
					return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
				}
			} else if ((alEqual(ahn, "let") || alEqual(ahn, "let*") || alEqual(ahn, "par-let")) &&
				(xafListLen(aitems) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(aitems))), 0), alSym("list")) &&
				alEq(alAt(xafItemNode(alHead(alTail(bitems))), 0), alSym("list"))) {
				okb, b2, hc1 := xafDiscLggLetBnds(
	alAt(xafItemNode(alHead(alTail(aitems))), 1),
	alAt(xafItemNode(alHead(alTail(bitems))), 1),
	hcnt,
	nil,
)
				if (okb == nil) {
					return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
				} else {
					okbd, bd2, hc2 := xafDiscLggItems(alTail(alTail(aitems)), alTail(alTail(bitems)), hc1, nil)
					if (okbd == nil) {
						return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
					} else {
						return alValues(xafMkListNode(
							alCons(xafMkItem(nil, []any{alSym("atom"), alAt(ahd, 1), ahn, -1, -1, -1, true}, ""), alCons(xafMkItem(nil, xafMkListNode(b2, nil), ""), bd2)),
							nil,
						), hc2)
					}
				}
			} else if (alEqual(ahn, "cond") && pairp(alTail(aitems))) {
				okc, c2, hc1 := xafDiscLggCondCls(alTail(aitems), alTail(bitems), hcnt, nil)
				if (okc == nil) {
					return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
				} else {
					return alValues(xafMkListNode(
						alCons(xafMkItem(nil, []any{alSym("atom"), alAt(ahd, 1), ahn, -1, -1, -1, true}, ""), c2),
						nil,
					), hc1)
				}
			} else if (alEqual(ahn, "lambda") &&
				(xafListLen(aitems) >= 3) &&
				alTruthy(xafDiscExactEq(xafItemNode(alHead(alTail(aitems))), xafItemNode(alHead(alTail(bitems)))))) {
				lhdrA, lbodyA := xafSkipLambdaHeader(alTail(alTail(aitems)))
				lhdrB, lbodyB := xafSkipLambdaHeader(alTail(alTail(bitems)))
				if (!(alTruthy(xafDiscExactEqList(lhdrA, lhdrB)))) {
					return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
				} else {
					okbd, bd2, hc1 := xafDiscLggItems(lbodyA, lbodyB, hcnt, nil)
					if (okbd == nil) {
						return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
					} else {
						return alValues(xafMkListNode(
							alCons(xafMkItem(nil, []any{alSym("atom"), alAt(ahd, 1), ahn, -1, -1, -1, true}, ""), alCons(alHead(alTail(aitems)), xafAppend(lhdrA, bd2))),
							nil,
						), hc1)
					}
				}
			} else if ((alEqual(ahn, "mv-let") || alEqual(ahn, "bind")) &&
				(xafListLen(aitems) >= 4) &&
				alTruthy(xafDiscExactEq(xafItemNode(alHead(alTail(aitems))), xafItemNode(alHead(alTail(bitems)))))) {
				p2, hc1 := xafDiscLggPair(xafItemNode(nth(2, aitems)), xafItemNode(nth(2, bitems)), hcnt)
				if (hc1 > 16) {
					return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
				} else {
					okbd, bd2, hc2 := xafDiscLggItems(alTail(alTail(alTail(aitems))), alTail(alTail(alTail(bitems))), hc1, nil)
					if (okbd == nil) {
						return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
					} else {
						return alValues(xafMkListNode(
							alCons(xafMkItem(nil, []any{alSym("atom"), alAt(ahd, 1), ahn, -1, -1, -1, true}, ""), alCons(alHead(alTail(aitems)), alCons(xafMkItem(nil, p2, ""), bd2))),
							nil,
						), hc2)
					}
				}
			} else if ((alEqual(ahn, "case") || alEqual(ahn, "match")) && (xafListLen(aitems) >= 2)) {
				k2, hc1 := xafDiscLggPair(xafItemNode(alHead(alTail(aitems))), xafItemNode(alHead(alTail(bitems))), hcnt)
				if (hc1 > 16) {
					return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
				} else {
					okc, c2, hc2 := xafDiscLggCaseCls(alTail(alTail(aitems)), alTail(alTail(bitems)), hc1, nil)
					if (okc == nil) {
						return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
					} else {
						return alValues(xafMkListNode(
							alCons(xafMkItem(nil, []any{alSym("atom"), alAt(ahd, 1), ahn, -1, -1, -1, true}, ""), alCons(xafMkItem(nil, k2, ""), c2)),
							nil,
						), hc2)
					}
				}
			} else if (alEqual(ahn, "lambda") ||
				alEqual(ahn, "mv-let") ||
				alEqual(ahn, "bind") ||
				alEqual(ahn, "case") ||
				alEqual(ahn, "match") ||
				alEqual(ahn, "recv-match")) {
				return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
			} else {
				oka, as2, hc1 := xafDiscLggItems(alTail(aitems), alTail(bitems), hcnt, nil)
				if (oka == nil) {
					return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
				} else {
					return alValues(xafMkListNode(
						alCons(xafMkItem(nil, []any{alSym("atom"), alAt(ahd, 1), ahn, -1, -1, -1, true}, ""), as2),
						nil,
					), hc1)
				}
			}
		}
	} else {
		return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
	}
}

// Re-index holes in deterministic left-to-right DFS order so hole IDs are contiguous 0..H-1.
func xafDiscReindexHolesItems(items any, hcnt any, acc any) (any, any) {
	if (items == nil) {
		return reverse(acc), hcnt
	} else {
		nd2, hc2 := xafDiscReindexHoles(xafItemNode(alHead(items)), hcnt)
		return xafDiscReindexHolesItems(alTail(items), hc2, alCons(xafMkItem(nil, nd2, ""), acc))
	}
}

// Relabel LGG holes sequentially (0..H-1) in deterministic left-to-right DFS order.
func xafDiscReindexHoles(nd any, hcnt any) any {
	if alTruthy(xafDiscIsHoleP(nd)) {
		return alValues([]any{alSym("hole"), hcnt}, alWrap((hcnt + 1)))
	} else if alEq(alAt(nd, 0), alSym("list")) {
		xs2, hc2 := xafDiscReindexHolesItems(alAt(nd, 1), hcnt, nil)
		return alValues(xafMkListNode(xs2, nil), hc2)
	} else {
		return alValues(nd, hcnt)
	}
}

// Fold pairwise LGG over all instances in a bucket and reindex the resulting holes.
func xafDiscLggFold(cur any, rest any, hcnt any) any {
	if (alTruthy(xafDiscIsHoleP(cur)) || (hcnt > 16)) {
		return alValues(nil, nil, 0)
	} else if (rest == nil) {
		cur2, hc2 := xafDiscReindexHoles(cur, 0)
		if ((hc2 >= 1) && (hc2 <= 16) && alEq(alAt(cur2, 0), alSym("list")) && pairp(alAt(cur2, 1))) {
			return alValues(true, cur2, hc2)
		} else {
			return alValues(nil, nil, 0)
		}
	} else {
		nxt, hc2 := xafDiscLggPair(cur, alAt(alHead(rest), 0), hcnt)
		return xafDiscLggFold(nxt, alTail(rest), hc2)
	}
}

// Generalize a bucket of alpha-normalized instances into a single hole-bearing template.
func xafDiscLggBucket(insts any) any {
	t0, hc0 := xafDiscSanitizeInit(alAt(alHead(insts), 0), 0)
	return xafDiscLggFold(t0, alTail(insts), hc0)
}

// Track enclosing binding dependencies and exact lexical scope for purity checks.
// Extract hole values and track enclosing gensym/lexical scopes across `let`/`let*` bindings.
func xafDiscExtractLetBnds(titems any, nitems any, gsMap any, outerB any, curB any, seqP any, newGs any, hmap any) any {
	if ((titems == nil) && (nitems == nil)) {
		return alValues(true, hmap, func() any { if alTruthy(seqP) { return gsMap }; return newGs }(), curB)
	} else if ((titems == nil) || (nitems == nil)) {
		return alValues(nil, nil, nil, nil)
	} else {
		tb := xafItemNode(alHead(titems))
		nb := xafItemNode(alHead(nitems))
		if ((!(alEq(alAt(tb, 0), alSym("list")))) ||
			(!(alEq(alAt(nb, 0), alSym("list")))) ||
			(!(xafListLen(alAt(tb, 1)) == 2)) ||
			(!(xafListLen(alAt(nb, 1)) == 2))) {
			return alValues(nil, nil, nil, nil)
		} else {
			tlhs := xafItemNode(alHead(alAt(tb, 1)))
			trhs := xafItemNode(alHead(alTail(alAt(tb, 1))))
			nrhs := xafItemNode(alHead(alTail(alAt(nb, 1))))
			evalB := func() any { if alTruthy(seqP) { return curB }; return outerB }()
			bnm := xafBndLhsSym(nb)
			curB2 := func() any { if (bnm == nil) { return curB }; return alPut(curB, bnm, true) }()
			ok1, hm1 := xafDiscExtractHoles(trhs, nrhs, gsMap, evalB, hmap)
			if (ok1 == nil) {
				return alValues(nil, nil, nil, nil)
			} else if alTruthy(xafIsGsNodeP(tlhs)) {
				gs := alAt(tlhs, 2)
				return xafDiscExtractLetBnds(
					alTail(titems),
					alTail(nitems),
					func() any { if alTruthy(seqP) { return alPut(gsMap, gs, true) }; return gsMap }(),
					outerB,
					curB2,
					seqP,
					alPut(newGs, gs, true),
					hm1,
				)
			} else {
				return xafDiscExtractLetBnds(alTail(titems), alTail(nitems), gsMap, outerB, curB2, seqP, newGs, hm1)
			}
		}
	}
}

// Recursively extract concrete hole expressions across parallel template and instance item lists.
func xafDiscExtractItems(titems any, nitems any, gsMap any, curB any, hmap any) any {
	if ((titems == nil) && (nitems == nil)) {
		return alValues(true, hmap)
	} else if ((titems == nil) || (nitems == nil)) {
		return alValues(nil, nil)
	} else {
		ok1, hm1 := xafDiscExtractHoles(xafItemNode(alHead(titems)), xafItemNode(alHead(nitems)), gsMap, curB, hmap)
		if (ok1 == nil) {
			return alValues(nil, nil)
		} else {
			return xafDiscExtractItems(alTail(titems), alTail(nitems), gsMap, curB, hm1)
		}
	}
}

// Record auto-gensym parameter names from a template `lambda`/`bind` header into the active gensym map.
func xafDiscParamGensyms(items any, gsMap any) any {
	if (items == nil) {
		return gsMap
	} else {
		param := xafItemNode(alHead(items))
		return xafDiscParamGensyms(
			alTail(items),
			func() any { if alTruthy(xafIsGsNodeP(param)) { return alPut(gsMap, alAt(param, 2), true) }; return gsMap }(),
		)
	}
}

// Record any enclosing template gensym symbols referenced inside a hole's concrete expression.
func xafDiscNoteCaptures(names any, nd any, captures any) any {
	if (names == nil) {
		return captures
	} else {
		name := alHead(names)
		return xafDiscNoteCaptures(
			alTail(names),
			nd,
			func() any { if (alHas(captures, name) || (!(alTruthy(xafMentionsSym(nd, name))))) { return captures }; return alPut(captures, name, true) }(),
		)
	}
}

// Extract concrete hole expressions across `match` clauses while extending lexical scope with pattern variables.
func xafDiscExtractMatchCls(tcls any, ncls any, gsMap any, curB any, hmap any) any {
	if ((tcls == nil) && (ncls == nil)) {
		return alValues(true, hmap)
	} else if ((tcls == nil) || (ncls == nil)) {
		return alValues(nil, nil)
	} else {
		tc := xafItemNode(alHead(tcls))
		nc := xafItemNode(alHead(ncls))
		if ((!(alEq(alAt(tc, 0), alSym("list")))) ||
			(!(alEq(alAt(nc, 0), alSym("list")))) ||
			(alAt(tc, 1) == nil) ||
			(alAt(nc, 1) == nil) ||
			(!(xafListLen(alAt(tc, 1)) == xafListLen(alAt(nc, 1))))) {
			return alValues(nil, nil)
		} else {
			npat := xafItemNode(alHead(alAt(nc, 1)))
			b2 := xafBindPatVars(npat, curB)
			ok1, hm1 := xafDiscExtractItems(alTail(alAt(tc, 1)), alTail(alAt(nc, 1)), gsMap, b2, hmap)
			if (ok1 == nil) {
				return alValues(nil, nil)
			} else {
				return xafDiscExtractMatchCls(alTail(tcls), alTail(ncls), gsMap, curB, hm1)
			}
		}
	}
}

// Map each template hole ID to its concrete subtree and lexical bound map, recording any captured template gensyms.
func xafDiscExtractHoles(tnd any, nd any, gsMap any, curB any, hmap any) any {
	if alTruthy(xafDiscIsHoleP(tnd)) {
		next := alPut(hmap, alAt(tnd, 1), alCons(nd, curB))
		captures := alGet(hmap, alSym("captures"))
		return alValues(true, func() any { if alTruthy(xafMentionsAny(nd, gsMap)) { return alPut(next, alSym("captures"), xafDiscNoteCaptures(mapKeys(gsMap), nd, captures)) }; return next }())
	} else if (alEq(alAt(tnd, 0), alSym("list")) && alEq(alAt(nd, 0), alSym("list"))) {
		tits := alAt(tnd, 1)
		nits := alAt(nd, 1)
		if ((tits == nil) || (!(xafListLen(tits) == xafListLen(nits)))) {
			if ((tits == nil) && (nits == nil)) {
				return alValues(true, hmap)
			} else {
				return alValues(nil, nil)
			}
		} else {
			thn := xafSymLow(xafItemNode(alHead(tits)))
			if alEqual(thn, "quote") {
				return alValues(true, hmap)
			} else if ((alEqual(thn, "let") || alEqual(thn, "let*") || alEqual(thn, "par-let")) &&
				(xafListLen(tits) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(tits))), 0), alSym("list")) &&
				alEq(alAt(xafItemNode(alHead(alTail(nits))), 0), alSym("list"))) {
				okb, hm1, gs2, b2 := xafDiscExtractLetBnds(
	alAt(xafItemNode(alHead(alTail(tits))), 1),
	alAt(xafItemNode(alHead(alTail(nits))), 1),
	gsMap,
	curB,
	curB,
	alEqual(thn, "let*"),
	gsMap,
	hmap,
)
				if (okb == nil) {
					return alValues(nil, nil)
				} else {
					return xafDiscExtractItems(alTail(alTail(tits)), alTail(alTail(nits)), gs2, b2, hm1)
				}
			} else if (alEqual(thn, "lambda") &&
				(xafListLen(tits) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(nits))), 0), alSym("list"))) {
				b2 := xafBindParamsMap(alAt(xafItemNode(alHead(alTail(nits))), 1), curB)
				gs2 := xafDiscParamGensyms(alAt(xafItemNode(alHead(alTail(tits))), 1), gsMap)
				_lhdrT, lbodyT := xafSkipLambdaHeader(alTail(alTail(tits)))
				_lhdrN, lbodyN := xafSkipLambdaHeader(alTail(alTail(nits)))
				return xafDiscExtractItems(lbodyT, lbodyN, gs2, b2, hmap)
			} else if ((alEqual(thn, "mv-let") || alEqual(thn, "bind")) &&
				(xafListLen(tits) >= 4) &&
				alEq(alAt(xafItemNode(alHead(alTail(nits))), 0), alSym("list"))) {
				okp, hm1 := xafDiscExtractHoles(xafItemNode(nth(2, tits)), xafItemNode(nth(2, nits)), gsMap, curB, hmap)
				if (okp == nil) {
					return alValues(nil, nil)
				} else {
					b2 := xafBindParamsMap(alAt(xafItemNode(alHead(alTail(nits))), 1), curB)
					gs2 := xafDiscParamGensyms(alAt(xafItemNode(alHead(alTail(tits))), 1), gsMap)
					return xafDiscExtractItems(alTail(alTail(alTail(tits))), alTail(alTail(alTail(nits))), gs2, b2, hm1)
				}
			} else if (alEqual(thn, "match") && (xafListLen(tits) >= 2)) {
				ok1, hm1 := xafDiscExtractHoles(
	xafItemNode(alHead(alTail(tits))),
	xafItemNode(alHead(alTail(nits))),
	gsMap,
	curB,
	hmap,
)
				if (ok1 == nil) {
					return alValues(nil, nil)
				} else {
					return xafDiscExtractMatchCls(alTail(alTail(tits)), alTail(alTail(nits)), gsMap, curB, hm1)
				}
			} else {
				return xafDiscExtractItems(tits, nits, gsMap, curB, hmap)
			}
		}
	} else {
		return alValues(true, hmap)
	}
}

// Purity-safe repeated-param collapsing across all instances in the bucket.
// Intersect hole purity flags across instances so only holes pure at every site can be merged.
func xafDiscUpdatePurity(i any, hcnt any, hmap any, fctx any, pmap any) any {
	if (i >= hcnt) {
		return pmap
	} else {
		prev := alGet(pmap, i)
		ent := alGet(hmap, i)
		keep := alAnd(prev, func() any { return xafExprPureP(alHead(ent), alTail(ent), fctx) })
		return xafDiscUpdatePurity(alWrap((i + 1)), hcnt, hmap, fctx, alPut(pmap, i, keep))
	}
}

// Initialize all hole purity flags to `t` before intersecting across bucket instances.
// !unique: pmap: (!map i64 bool), -> (!map i64 bool)
func xafDiscInitPureMap(i int64, hcnt int64, pmap map[int64]bool) map[int64]bool {
	if (i >= hcnt) {
		return pmap
	} else {
		return xafDiscInitPureMap(alWrap((i + 1)), hcnt, alPut(pmap, i, true))
	}
}

// Seed candidate mergeable hole pairs `(i . j)` from the first instance where both holes are pure and identical.
func xafDiscInitPairsInner(i any, j any, hcnt any, hmap any, pmap any, acc any) any {
	if (j >= hcnt) {
		return acc
	} else {
		ok := alAnd(
			alGet(pmap, i),
			func() any {
				return alAnd(
					alGet(pmap, j),
					func() any {
						return xafDiscExactEq(alHead(alGet(hmap, i)), alHead(alGet(hmap, j)))
					},
				)
			},
		)
		return xafDiscInitPairsInner(
			i,
			alWrap((j + 1)),
			hcnt,
			hmap,
			pmap,
			func() any { if alTruthy(ok) { return alCons(alCons(i, j), acc) }; return acc }(),
		)
	}
}

// Collect all initial pure identical hole pairs `(i . j)` across `0 <= i < j < hcnt`.
func xafDiscInitPairsOuter(i any, hcnt any, hmap any, pmap any, acc any) any {
	if (i >= hcnt) {
		return reverse(acc)
	} else {
		return xafDiscInitPairsOuter(
			alWrap((i + 1)),
			hcnt,
			hmap,
			pmap,
			xafDiscInitPairsInner(i, alWrap((i + 1)), hcnt, hmap, pmap, acc),
		)
	}
}

// Retain only hole pairs that remain pure and structurally identical in the current instance.
func xafDiscFilterPairs(pairs any, hmap any, pmap any, acc any) any {
	if (pairs == nil) {
		return reverse(acc)
	} else {
		pr := alHead(pairs)
		h1 := alHead(pr)
		h2 := alTail(pr)
		keep := alAnd(
			alGet(pmap, h1),
			func() any {
				return alAnd(
					alGet(pmap, h2),
					func() any {
						return xafDiscExactEq(alHead(alGet(hmap, h1)), alHead(alGet(hmap, h2)))
					},
				)
			},
		)
		return xafDiscFilterPairs(
			alTail(pairs),
			hmap,
			pmap,
			func() any { if alTruthy(keep) { return alCons(pr, acc) }; return acc }(),
		)
	}
}

// Extract holes across every bucket instance to compute mergeable pure pairs and captured binders.
func xafDiscCheckBucketLoop(tnd any, insts any, hcnt any, firstP any, pmap any, pairs any, captures any, scopedP any) (any, any, any) {
	if (insts == nil) {
		return true, pairs, captures
	} else {
		inst := alHead(insts)
		nd := alAt(inst, 0)
		bound := alAt(inst, 1)
		fctx := alAt(inst, 2)
		ok, hmap := xafDiscExtractHoles(
	tnd,
	nd,
	map[any]any{},
	bound,
	alPut(map[any]any{}, alSym("captures"), captures),
)
		if ((ok == nil) || ((!alTruthy(scopedP)) && (!(mapKeys(alGet(hmap, alSym("captures"))) == nil)))) {
			return nil, nil, nil
		} else {
			pmap2 := xafDiscUpdatePurity(0, hcnt, hmap, fctx, pmap)
			pairs2 := func() any { if alTruthy(firstP) { return xafDiscInitPairsOuter(0, hcnt, hmap, pmap2, nil) }; return xafDiscFilterPairs(pairs, hmap, pmap2, nil) }()
			return xafDiscCheckBucketLoop(
				tnd,
				alTail(insts),
				hcnt,
				nil,
				pmap2,
				pairs2,
				alGet(hmap, alSym("captures")),
				scopedP,
			)
		}
	}
}

// Find the earliest canonical hole ID that a repeated pure hole merges into, or -1 if distinct.
func xafDiscFindMergeParent(h any, pairs any) any {
	if (pairs == nil) {
		return -1
	} else if (alTail(alHead(pairs)) == h) {
		return alHead(alHead(pairs))
	} else {
		return xafDiscFindMergeParent(h, alTail(pairs))
	}
}

// Assign parameter names `p0..p5` to unique/merged holes, rejecting templates outside 1..6 parameters.
func xafDiscAssignParamsLoop(h any, hcnt any, pairs any, hToP any, pcnt any, paramsRev any) (any, any, any) {
	if (h >= hcnt) {
		if ((pcnt >= 1) && (pcnt <= 6)) {
			return true, hToP, reverse(paramsRev)
		} else {
			return nil, nil, nil
		}
	} else {
		par := xafDiscFindMergeParent(h, pairs)
		if (par >= 0) {
			return xafDiscAssignParamsLoop(
				alWrap((h + 1)),
				hcnt,
				pairs,
				alPut(hToP, h, alGet(hToP, par)),
				pcnt,
				paramsRev,
			)
		} else if (pcnt >= 6) {
			return nil, nil, nil
		} else {
			pname := alCat("p", alStr(pcnt))
			return xafDiscAssignParamsLoop(
				alWrap((h + 1)),
				hcnt,
				pairs,
				alPut(hToP, h, pname),
				alWrap((pcnt + 1)),
				alCons(pname, paramsRev),
			)
		}
	}
}

// Expose a binder as a syntax argument only when a hole uses it. The macro
// reuses the caller's binder and splices its dependent fragment verbatim.
func xafDiscBinderParams(names any, idx any, lifted any, params any) (any, any) {
	if (names == nil) {
		return lifted, params
	} else {
		pname := alCat("b", alStr(idx))
		return xafDiscBinderParams(
			alTail(names),
			alWrap((idx + 1)),
			alPut(lifted, alHead(names), pname),
			alCons(pname, params),
		)
	}
}

// Build a synthetic `,param` unquote node for inserting a macro parameter into a quasiquote template.
func xafDiscUnquoteParam(name any) any {
	return []any{alSym("quote"), ",", xafMkSymItem(name), -1, -1, -1}
}

// Replace holes and lifted binders with unquoted parameters across a list of template items.
func xafDiscFillHolesItems(items any, hToP any, lifted any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		nd2 := xafDiscFillHoles(xafItemNode(alHead(items)), hToP, lifted)
		return xafDiscFillHolesItems(alTail(items), hToP, lifted, alCons(xafMkItem(nil, nd2, ""), acc))
	}
}

// Substitute LGG holes and captured scoped binders with `,pN` / `,bN` unquotes to form a macro template.
func xafDiscFillHoles(nd any, hToP any, lifted any) any {
	if alTruthy(xafDiscIsHoleP(nd)) {
		return xafDiscUnquoteParam(alGet(hToP, alAt(nd, 1)))
	} else if (alTruthy(xafIsGsNodeP(nd)) && alHas(lifted, alAt(nd, 2))) {
		return xafDiscUnquoteParam(alGet(lifted, alAt(nd, 2)))
	} else if (alEq(alAt(nd, 0), alSym("list")) && (!(alEqual(xafListHeadLow(nd), "quote")))) {
		return xafMkListNode(xafDiscFillHolesItems(alAt(nd, 1), hToP, lifted, nil), nil)
	} else {
		return nd
	}
}

// Canonical renumbering of surviving auto-gensyms to v0#, v1#, ...
// Renumber surviving auto-gensym binders inside `let`/`let*` headers to canonical `v0#`, `v1#`, ... order.
func xafDiscRenumLetBnds(bitems any, outerRen any, curRen any, gcnt any, seqP any, acc any) (any, any, any) {
	if (bitems == nil) {
		return reverse(acc), curRen, gcnt
	} else {
		bnd := xafItemNode(alHead(bitems))
		if (alEq(alAt(bnd, 0), alSym("list")) && (xafListLen(alAt(bnd, 1)) == 2)) {
			lhs := xafItemNode(alHead(alAt(bnd, 1)))
			rhs := xafItemNode(alHead(alTail(alAt(bnd, 1))))
			evalRen := func() any { if alTruthy(seqP) { return curRen }; return outerRen }()
			rhs2, g1 := xafDiscRenumGs(rhs, evalRen, gcnt)
			if alTruthy(xafIsGsNodeP(lhs)) {
				old := alAt(lhs, 2)
				ngs := alCat("v", alStr(g1), "#")
				lhs2 := []any{alSym("atom"), ngs, ngs, -1, -1, -1, true}
				nb := xafMkListNode([]any{xafMkItem(nil, lhs2, ""), xafMkItem(nil, rhs2, "")}, nil)
				return xafDiscRenumLetBnds(
					alTail(bitems),
					outerRen,
					alPut(curRen, old, ngs),
					alWrap((g1 + 1)),
					seqP,
					alCons(xafMkItem(nil, nb, ""), acc),
				)
			} else {
				nb := xafMkListNode([]any{xafMkItem(nil, lhs, ""), xafMkItem(nil, rhs2, "")}, nil)
				return xafDiscRenumLetBnds(
					alTail(bitems),
					outerRen,
					curRen,
					g1,
					seqP,
					alCons(xafMkItem(nil, nb, ""), acc),
				)
			}
		} else {
			return xafDiscRenumLetBnds(alTail(bitems), outerRen, curRen, gcnt, seqP, alCons(alHead(bitems), acc))
		}
	}
}

// Apply canonical auto-gensym renumbering across a list of template items.
func xafDiscRenumItems(items any, ren any, gcnt any, acc any) (any, any) {
	if (items == nil) {
		return reverse(acc), gcnt
	} else {
		nd2, g1 := xafDiscRenumGs(xafItemNode(alHead(items)), ren, gcnt)
		return xafDiscRenumItems(alTail(items), ren, g1, alCons(xafMkItem(nil, nd2, ""), acc))
	}
}

// Renumber surviving auto-gensym parameters in `lambda`/`bind` headers to canonical `vN#` names.
func xafDiscRenumParams(items any, ren any, gcnt any, acc any) (any, any, any) {
	if (items == nil) {
		return xafMkListNode(reverse(acc), nil), ren, gcnt
	} else {
		param := xafItemNode(alHead(items))
		if alTruthy(xafIsGsNodeP(param)) {
			gs := alCat("v", alStr(gcnt), "#")
			return xafDiscRenumParams(
				alTail(items),
				alPut(ren, alAt(param, 2), gs),
				alWrap((gcnt + 1)),
				alCons(xafMkSymItem(gs), acc),
			)
		} else {
			return xafDiscRenumParams(alTail(items), ren, gcnt, alCons(alHead(items), acc))
		}
	}
}

// Walk a template to canonically renumber remaining auto-gensyms in deterministic DFS order.
func xafDiscRenumGs(nd any, ren any, gcnt any) any {
	if (!(xafUnqInner(nd) == nil)) {
		return alValues(nd, gcnt)
	} else if alEq(alAt(nd, 0), alSym("atom")) {
		if (alTruthy(xafIsGsNodeP(nd)) && alHas(ren, alAt(nd, 2))) {
			ngs := alGet(ren, alAt(nd, 2))
			return alValues([]any{alSym("atom"), ngs, ngs, -1, -1, -1, true}, gcnt)
		} else {
			return alValues(nd, gcnt)
		}
	} else if alEq(alAt(nd, 0), alSym("quote")) {
		return alValues(nd, gcnt)
	} else if alEq(alAt(nd, 0), alSym("list")) {
		items := alAt(nd, 1)
		if (items == nil) {
			return alValues(nd, gcnt)
		} else {
			hn := xafSymLow(xafItemNode(alHead(items)))
			if alEqual(hn, "quote") {
				return alValues(nd, gcnt)
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
				(xafListLen(items) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				b2, ren2, g1 := xafDiscRenumLetBnds(
	alAt(xafItemNode(alHead(alTail(items))), 1),
	ren,
	ren,
	gcnt,
	alEqual(hn, "let*"),
	nil,
)
				bd2, g2 := xafDiscRenumItems(alTail(alTail(items)), ren2, g1, nil)
				return alValues(xafMkListNode(
					alCons(alHead(items), alCons(xafMkItem(nil, xafMkListNode(b2, nil), ""), bd2)),
					nil,
				), g2)
			} else if (alEqual(hn, "lambda") &&
				(xafListLen(items) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				params, ren2, g1 := xafDiscRenumParams(alAt(xafItemNode(alHead(alTail(items))), 1), ren, gcnt, nil)
				lhdr, lbody := xafSkipLambdaHeader(alTail(alTail(items)))
				body, g2 := xafDiscRenumItems(lbody, ren2, g1, nil)
				return alValues(xafMkListNode(
					alCons(alHead(items), alCons(xafMkItem(nil, params, ""), xafAppend(lhdr, body))),
					nil,
				), g2)
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) &&
				(xafListLen(items) >= 4) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				producer, g1 := xafDiscRenumGs(xafItemNode(nth(2, items)), ren, gcnt)
				params, ren2, g2 := xafDiscRenumParams(alAt(xafItemNode(alHead(alTail(items))), 1), ren, g1, nil)
				body, g3 := xafDiscRenumItems(alTail(alTail(alTail(items))), ren2, g2, nil)
				return alValues(xafMkListNode(
					alCons(alHead(items), alCons(xafMkItem(nil, params, ""), alCons(xafMkItem(nil, producer, ""), body))),
					nil,
				), g3)
			} else {
				xs2, g1 := xafDiscRenumItems(items, ren, gcnt, nil)
				return alValues(xafMkListNode(xs2, nil), g1)
			}
		}
	} else {
		return alValues(nd, gcnt)
	}
}

// Build a lookup map of a candidate template's declared parameter names.
func xafDiscMakePset(params any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		return xafDiscMakePset(alTail(params), alPut(acc, alHead(params), true))
	}
}

// Certify a discovered `(params, tmpl)` pair using the same Tier 2 validator used by `--fold-macros`.
func xafDiscValidateCand(params any, tmpl any) any {
	k := xafListLen(params)
	if ((k < 1) ||
		(k > 6) ||
		(!(alEq(alAt(tmpl, 0), alSym("list")))) ||
		(alAt(tmpl, 1) == nil) ||
		alTruthy(xafT2BadTmplHeadP(xafItemNode(alHead(alAt(tmpl, 1)))))) {
		return nil
	} else {
		pset := xafDiscMakePset(params, map[any]any{})
		fctx0 := []any{
			map[any]any{},
			nil,
			map[any]any{},
			map[any]any{},
			nil,
			map[any]any{},
			map[any]any{},
			nil,
			map[any]any{},
		}
		okt, used := xafT2ValidateTmpl(tmpl, pset, nil, map[any]any{}, fctx0)
		return alAnd(okt, func() any { return xafT2AllParamsUsedP(params, used) })
	}
}

// Collect free literal symbols in a candidate template (for non-anaphoric check)
// Collect free literal symbols from `let`/`let*` binding RHSs while adding LHS binders to template-local scope.
func xafDiscTmplFreeLetBnds(bitems any, outerL any, curL any, seqP any, acc any) (any, any) {
	if (bitems == nil) {
		return curL, acc
	} else {
		bnd := xafItemNode(alHead(bitems))
		if (alEq(alAt(bnd, 0), alSym("list")) && (xafListLen(alAt(bnd, 1)) == 2)) {
			lhs := xafItemNode(alHead(alAt(bnd, 1)))
			rhs := xafItemNode(alHead(alTail(alAt(bnd, 1))))
			acc1 := xafDiscTmplFreeSyms(rhs, func() any { if alTruthy(seqP) { return curL }; return outerL }(), acc)
			bnm := xafBndLhsSym(bnd)
			curL2 := func() any { if (bnm == nil) { return curL }; return alPut(curL, bnm, true) }()
			return xafDiscTmplFreeLetBnds(alTail(bitems), outerL, curL2, seqP, acc1)
		} else {
			return xafDiscTmplFreeLetBnds(alTail(bitems), outerL, curL, seqP, acc)
		}
	}
}

// Accumulate free literal symbols across a list of template items.
func xafDiscTmplFreeItems(items any, tloc any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		return xafDiscTmplFreeItems(
			alTail(items),
			tloc,
			xafDiscTmplFreeSyms(xafItemNode(alHead(items)), tloc, acc),
		)
	}
}

// Collect all free literal symbols in a candidate template to filter out anaphoric captures.
func xafDiscTmplFreeSyms(nd any, tloc any, acc any) any {
	if (!(xafUnqInner(nd) == nil)) {
		return acc
	} else if alEq(alAt(nd, 0), alSym("quote")) {
		return acc
	} else if alEq(alAt(nd, 0), alSym("atom")) {
		if (alTruthy(xafIsSymNode(nd)) && (!alTruthy(xafIsGsNodeP(nd)))) {
			low := alAt(nd, 2)
			if (alEqual(low, "nil") ||
				alEqual(low, "t") ||
				(alAt(low, 0) == 58) ||
				(alAt(low, 0) == 33) ||
				alHas(tloc, low)) {
				return acc
			} else {
				return alCons(low, acc)
			}
		} else {
			return acc
		}
	} else if alEq(alAt(nd, 0), alSym("list")) {
		items := alAt(nd, 1)
		if (items == nil) {
			return acc
		} else {
			hn := xafSymLow(xafItemNode(alHead(items)))
			if alEqual(hn, "quote") {
				return acc
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
				(xafListLen(items) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				tloc2, acc1 := xafDiscTmplFreeLetBnds(
	alAt(xafItemNode(alHead(alTail(items))), 1),
	tloc,
	tloc,
	alEqual(hn, "let*"),
	acc,
)
				return xafDiscTmplFreeItems(alTail(alTail(items)), tloc2, acc1)
			} else if (alEqual(hn, "lambda") &&
				(xafListLen(items) >= 3) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				_lhdr, lbody := xafSkipLambdaHeader(alTail(alTail(items)))
				return xafDiscTmplFreeItems(
					lbody,
					xafBindParamsMap(alAt(xafItemNode(alHead(alTail(items))), 1), tloc),
					acc,
				)
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) &&
				(xafListLen(items) >= 4) &&
				alEq(alAt(xafItemNode(alHead(alTail(items))), 0), alSym("list"))) {
				acc1 := xafDiscTmplFreeSyms(xafItemNode(nth(2, items)), tloc, acc)
				return xafDiscTmplFreeItems(
					alTail(alTail(alTail(items))),
					xafBindParamsMap(alAt(xafItemNode(alHead(alTail(items))), 1), tloc),
					acc1,
				)
			} else {
				return xafDiscTmplFreeItems(items, tloc, acc)
			}
		}
	} else {
		return acc
	}
}

// Test whether any free literal symbol in a template is shadowed by a site's lexical bindings.
func xafDiscCapturesBoundP(fsyms any, bound any) any {
	if (fsyms == nil) {
		return nil
	} else if alHas(bound, alHead(fsyms)) {
		return true
	} else {
		return xafDiscCapturesBoundP(alTail(fsyms), bound)
	}
}

// Exact O(1) structural pre-filter on child 1 & child 2 of a template list.
// Returns nil (wildcard) or #(list len head-low) / #(list-len len) / #(atom low).
func xafDiscChildFlt(tc any) any {
	if (!(xafUnqInner(tc) == nil)) {
		return nil
	} else if alEq(alAt(tc, 0), alSym("atom")) {
		if alTruthy(xafIsGsNodeP(tc)) {
			return nil
		} else {
			return []any{alSym("atom"), alAt(tc, 2)}
		}
	} else if alEq(alAt(tc, 0), alSym("list")) {
		its := alAt(tc, 1)
		if (its == nil) {
			return []any{alSym("list-len"), 0}
		} else {
			hd := xafItemNode(alHead(its))
			if ((xafUnqInner(hd) == nil) && alTruthy(xafIsSymNode(hd)) && (!alTruthy(xafIsGsNodeP(hd)))) {
				return []any{alSym("list"), xafListLen(its), alAt(hd, 2)}
			} else {
				return []any{alSym("list-len"), xafListLen(its)}
			}
		}
	} else {
		return nil
	}
}

// Evaluate a precomputed O(1) structural child filter (`'atom`, `'list`, or `'list-len`) against a candidate CST child node.
func xafDiscChildMatchP(flt any, nc any) any {
	if (flt == nil) {
		return true
	} else {
		fk := alAt(flt, 0)
		if alEq(fk, alSym("atom")) {
			return (alEq(alAt(nc, 0), alSym("atom")) && alEqual(alAt(nc, 2), alAt(flt, 1)))
		} else if alEq(fk, alSym("list")) {
			return alAnd(
				alEq(alAt(nc, 0), alSym("list")),
				func() any {
					return func() any {
						its := alAt(nc, 1)
						return alAnd(
							pairp(its),
							func() any {
								return func() any {
									hd := xafItemNode(alHead(its))
									return alAnd(
										xafIsSymNode(hd),
										func() any {
											return (alEqual(alAt(hd, 2), alAt(flt, 2)) && (xafListLen(its) == alAt(flt, 1)))
										},
									)
								}()
							},
						)
					}()
				},
			)
		} else {
			return (alEq(alAt(nc, 0), alSym("list")) && (xafListLen(alAt(nc, 1)) == alAt(flt, 1)))
		}
	}
}

// Apply child-1 and child-2 structural pre-filters to reject non-matching macro sites before running the full Tier 2 matcher.
func xafDiscNodeFltOk(f1 any, f2 any, nd any) any {
	its := alAt(nd, 1)
	return alAnd(
		alOr(
			(f1 == nil),
			func() any {
				return xafDiscChildMatchP(f1, xafItemNode(alHead(alTail(its))))
			},
		),
		func() any {
			return alOr((f2 == nil), func() any { return xafDiscChildMatchP(f2, xafItemNode(nth(2, its))) })
		},
	)
}

// Count non-overlapping Tier 2 foldable matches and exact AST node savings across candidate sites.
func xafDiscCountMatchesLoop(spec any, fsyms any, f1 any, f2 any, sites any, remCnt any, minNeed any, curFile any, skipUntil any, cnt any, savings any) any {
	if (sites == nil) {
		return alValues(cnt, savings)
	} else if (alWrap((cnt + remCnt)) < minNeed) {
		return alValues(0, 0)
	} else {
		s := alHead(sites)
		fidx := alAt(s, 0)
		inId := alAt(s, 1)
		outId := alAt(s, 2)
		nd := alAt(s, 3)
		bound := alAt(s, 4)
		fctx := alAt(s, 5)
		sk := func() any { if (fidx == curFile) { return skipUntil }; return -1 }()
		if ((inId <= sk) ||
			(!(alTruthy(xafDiscNodeFltOk(f1, f2, nd)))) ||
			alTruthy(xafDiscCapturesBoundP(fsyms, bound))) {
			return xafDiscCountMatchesLoop(
				spec,
				fsyms,
				f1,
				f2,
				alTail(sites),
				alWrap((remCnt - 1)),
				minNeed,
				fidx,
				sk,
				cnt,
				savings,
			)
		} else {
			ok, callNd, ncnt := xafTryOneT2Core(spec, nd, bound, fctx, true, alAt(s, 7), alAt(s, 6), alAt(s, 8))
			if alTruthy(ok) {
				oldSz := func() any { if (alAt(s, 8) > 0) { return alAt(s, 8) }; return xafAstNodeCount(nd) }()
				return xafDiscCountMatchesLoop(
					spec,
					fsyms,
					f1,
					f2,
					alTail(sites),
					alWrap((remCnt - 1)),
					minNeed,
					fidx,
					outId,
					alWrap((cnt + 1)),
					alWrap((savings + alWrap((oldSz - ncnt)))),
				)
			} else {
				return xafDiscCountMatchesLoop(
					spec,
					fsyms,
					f1,
					f2,
					alTail(sites),
					alWrap((remCnt - 1)),
					minNeed,
					fidx,
					sk,
					cnt,
					savings,
				)
			}
		}
	}
}

// Build the secondary site-index key (`:A:<atom>` or `:L:<len>:<head>`) from a template's child-1 filter to narrow candidate site lookups.
func xafDiscTmplSubkey(hak any, f1 any) any {
	if (f1 == nil) {
		return nil
	} else if alEq(alAt(f1, 0), alSym("atom")) {
		return alCat(hak, ":A:", alAt(f1, 1))
	} else if alEq(alAt(f1, 0), alSym("list")) {
		return alCat(hak, ":L:", alStr(alAt(f1, 1)), ":", alAt(f1, 2))
	} else {
		return nil
	}
}

// Measure true non-overlapping match count and AST savings for a candidate template using the Tier 2 matcher.
func xafDiscCountMatches(params any, tmpl any, siteIdx any, minNeed any) (any, any) {
	hak := xafDiscHeadArityKey(tmpl)
	tits := alAt(tmpl, 1)
	f1 := func() any { if pairp(alTail(tits)) { return xafDiscChildFlt(xafItemNode(alHead(alTail(tits)))) }; return nil }()
	subk := xafDiscTmplSubkey(hak, f1)
	ent := alGet(siteIdx, func() any { if (subk == nil) { return hak }; return subk }())
	if ((ent == nil) || (alHead(ent) < minNeed) || alTruthy(xafHasInternalSymLoop([]any{tmpl}))) {
		return 0, 0
	} else {
		tot := alHead(ent)
		sites := alTail(ent)
		f1Chk := func() any { if (subk == nil) { return f1 }; return nil }()
		f2 := func() any { if (pairp(alTail(tits)) && pairp(alTail(alTail(tits)))) { return xafDiscChildFlt(xafItemNode(nth(2, tits))) }; return nil }()
		fsyms := xafDiscTmplFreeSyms(tmpl, map[any]any{}, nil)
		spec := []any{"__xaf_disc_cand__", "__xaf_disc_cand__", params, tmpl}
		return xafDiscCountMatchesLoop(spec, fsyms, f1Chk, f2, sites, tot, minNeed, -1, -1, 0, 0)
	}
}

// Validate, deduplicate, and score a candidate template by MDL net node gain (`savings - def_overhead`).
func xafDiscScoreTemplate(params any, tmpl any, siteIdx any, minGain any, scopedP any, seen any, cands any) (any, any) {
	if (!(alTruthy(xafDiscValidateCand(params, tmpl)))) {
		return seen, cands
	} else {
		canon := xafDiscCanonStr(tmpl)
		if alHas(seen, canon) {
			return seen, cands
		} else {
			seen2 := alPut(seen, canon, true)
			arity := xafListLen(params)
			tmplSz := xafAstNodeCount(tmpl)
			unitSavings := alWrap((tmplSz - alWrap((1 + arity))))
			defOv := alWrap((func() any { if alTruthy(scopedP) { return 5 }; return 4 }() + alWrap((arity + tmplSz))))
			if ((!alTruthy(scopedP)) && (unitSavings <= 0)) {
				return seen2, cands
			} else {
				needGain := alWrap((minGain + defOv))
				minNeed := func() any {
					if (alTruthy(scopedP) || (needGain <= 0)) {
						return 3
					} else {
						ceilM := alWrap(alDiv(alWrap((needGain + alWrap((unitSavings - 1)))), unitSavings))
						if (ceilM > 3) {
							return ceilM
						} else {
							return 3
						}
					}
				}()
				matches, savings := xafDiscCountMatches(params, tmpl, siteIdx, minNeed)
				gain := alWrap((func() any { if alTruthy(scopedP) { return savings }; return alWrap((matches * unitSavings)) }() - defOv))
				if ((matches >= 3) && (gain >= minGain)) {
					return seen2, alCons([]any{gain, matches, arity, tmplSz, canon, params, tmpl}, cands)
				} else {
					return seen2, cands
				}
			}
		}
	}
}

// Generalize a family of instances via LGG, collapse pure repeated holes, renumber gensyms, and score the candidate.
func xafDiscEvalFamily(insts any, siteIdx any, minGain any, scopedP any, seen any, cands any) (any, any) {
	okl, tnd, hcnt := xafDiscLggBucket(insts)
	if (okl == nil) {
		return seen, cands
	} else {
		okp, pairs, captures := xafDiscCheckBucketLoop(
	tnd,
	insts,
	hcnt,
	true,
	xafDiscInitPureMap(0, hcnt, map[any]any{}),
	nil,
	map[any]any{},
	scopedP,
)
		if (okp == nil) {
			return seen, cands
		} else {
			oka, hToP, params := xafDiscAssignParamsLoop(0, hcnt, pairs, map[any]any{}, 0, nil)
			if (oka == nil) {
				return seen, cands
			} else {
				lifted, binders := xafDiscBinderParams(mapKeys(captures), 0, map[any]any{}, nil)
				tmpl0 := xafDiscFillHoles(tnd, hToP, lifted)
				allParams := xafRevAppend(binders, params)
				tmpl, gfin := xafDiscRenumGs(tmpl0, map[any]any{}, 0)
				return xafDiscScoreTemplate(allParams, tmpl, siteIdx, minGain, scopedP, seen, cands)
			}
		}
	}
}

// Use at most five evenly spaced seeds, including the endpoints. Each pair
// proposes a template whose support is checked against all eligible sites.
func xafDiscSampleSeeds(insts any, last any, pos any, picked any, acc any) any {
	if (picked == 5) {
		return reverse(acc)
	} else if (pos == alWrap(alDiv(alWrap((last * picked)), 4))) {
		return xafDiscSampleSeeds(
			alTail(insts),
			last,
			alWrap((pos + 1)),
			alWrap((picked + 1)),
			alCons(alHead(insts), acc),
		)
	} else {
		return xafDiscSampleSeeds(alTail(insts), last, alWrap((pos + 1)), picked, acc)
	}
}

// Propose pairwise higher-order templates between one seed and remaining seeds to overcome noisy buckets.
func xafDiscEvalSeedPairs(seed any, rest any, siteIdx any, minGain any, seen any, cands any) (any, any) {
	if (rest == nil) {
		return seen, cands
	} else {
		seen2, cands2 := xafDiscEvalFamily([]any{seed, alHead(rest)}, siteIdx, minGain, true, seen, cands)
		return xafDiscEvalSeedPairs(seed, alTail(rest), siteIdx, minGain, seen2, cands2)
	}
}

// Evaluate all unordered pairs of sampled bucket seeds in higher-order discovery mode.
func xafDiscEvalSeeds(seeds any, siteIdx any, minGain any, seen any, cands any) (any, any) {
	if (alTail(seeds) == nil) {
		return seen, cands
	} else {
		seen2, cands2 := xafDiscEvalSeedPairs(alHead(seeds), alTail(seeds), siteIdx, minGain, seen, cands)
		return xafDiscEvalSeeds(alTail(seeds), siteIdx, minGain, seen2, cands2)
	}
}

// Run template generalization and scoring over every skeleton bucket with at least 3 instances.
func xafDiscEvalBuckets(bkeys any, bmap any, siteIdx any, minGain any, scopedP any, seen any, cands any) any {
	if (bkeys == nil) {
		return cands
	} else {
		rinsts := alGet(bmap, alHead(bkeys))
		if ((rinsts == nil) || (alTail(rinsts) == nil) || (alTail(alTail(rinsts)) == nil)) {
			return xafDiscEvalBuckets(alTail(bkeys), bmap, siteIdx, minGain, scopedP, seen, cands)
		} else {
			insts := reverse(rinsts)
			seen2, cands2 := xafDiscEvalFamily(insts, siteIdx, minGain, scopedP, seen, cands)
			if (alTruthy(scopedP) && pairp(alTail(alTail(alTail(insts))))) {
				size := xafListLen(insts)
				seeds := func() any { if (size <= 5) { return insts }; return xafDiscSampleSeeds(insts, alWrap((size - 1)), 0, 0, nil) }()
				seen3, cands3 := xafDiscEvalSeeds(seeds, siteIdx, minGain, seen2, cands2)
				return xafDiscEvalBuckets(alTail(bkeys), bmap, siteIdx, minGain, scopedP, seen3, cands3)
			} else {
				return xafDiscEvalBuckets(alTail(bkeys), bmap, siteIdx, minGain, scopedP, seen2, cands2)
			}
		}
	}
}

// Total order comparator ranking candidates by MDL gain DESC, match count DESC, then canonical string ASC.
func xafDiscCandBetterP(a []any, b []any) bool {
	ga := alAt(a, 0)
	gb := alAt(b, 0)
	if (ga > gb) {
		return true
	} else if (ga < gb) {
		return nil
	} else {
		ma := alAt(a, 1)
		mb := alAt(b, 1)
		if (ma > mb) {
			return true
		} else if (ma < mb) {
			return nil
		} else {
			return (xafDiscStrCmp(alAt(a, 4), alAt(b, 4)) < 0)
		}
	}
}

// Split a list into two alternating halves for deterministic merge sort.
func xafDiscSplitLoop[A any](xs []A, left []A, right []A, toggle bool) any {
	if (xs == nil) {
		return alValues(left, right)
	} else if alTruthy(toggle) {
		return xafDiscSplitLoop(alTail(xs), alCons(alHead(xs), left), right, nil)
	} else {
		return xafDiscSplitLoop(alTail(xs), left, alCons(alHead(xs), right), true)
	}
}

// Merge two sorted lists under a checked binary comparator.
func xafDiscMergeLoop[A any](xs []A, ys []A, cmp XafCmp[A], acc []A) []A {
	if (xs == nil) {
		return xafRevAppend(acc, ys)
	} else if (ys == nil) {
		return xafRevAppend(acc, xs)
	} else if alTruthy(cmp(alHead(xs), alHead(ys))) {
		return xafDiscMergeLoop(alTail(xs), ys, cmp, alCons(alHead(xs), acc))
	} else {
		return xafDiscMergeLoop(xs, alTail(ys), cmp, alCons(alHead(ys), acc))
	}
}

// Generic deterministic merge sort parameterized by a checked binary comparator.
func xafDiscMergeSort[A any](xs []A, cmp XafCmp[A]) []A {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		l, r := xafDiscSplitLoop(xs, nil, nil, true)
		return xafDiscMergeLoop(xafDiscMergeSort(l, cmp), xafDiscMergeSort(r, cmp), cmp, nil)
	}
}

// Deterministically merge-sort discovered macro candidates.
func xafDiscSortCands(xs [][]any) [][]any {
	return xafDiscMergeSort(xs, xafDiscCandBetterP)
}

// Take the top-N highest-ranked items from a list.
func xafDiscTakeLoop[A any](xs []A, n int64, acc []A) []A {
	if ((xs == nil) || (n <= 0)) {
		return reverse(acc)
	} else {
		return xafDiscTakeLoop(alTail(xs), alWrap((n - 1)), alCons(alHead(xs), acc))
	}
}

// Format a macro parameter list as space-separated names.
func xafDiscJoinParams(params XafStrList, acc XafStrList) string {
	if (params == nil) {
		return bytesConcat(reverse(acc))
	} else {
		acc2 := func() any { if (acc == nil) { return []any{alHead(params)} }; return alCons(alHead(params), alCons(" ", acc)) }()
		return xafDiscJoinParams(alTail(params), acc2)
	}
}

// Allocate the next `<prefix><idx>` macro name unused anywhere in the input files.
func xafDiscNextFreeName(prefix string, idx int64, used XafStrSet) (any, any, any) {
	cand := alCat(prefix, alStr(idx))
	low := stringDowncase(cand)
	if alHas(used, low) {
		return xafDiscNextFreeName(prefix, alWrap((idx + 1)), used)
	} else {
		return cand, alWrap((idx + 1)), alPut(used, low, true)
	}
}

// Pretty-print ranked macro candidates as ready-to-paste `(defmacro ...)` blocks with MDL stats.
func xafDiscFormatCands(cands any, prefix any, rank any, nameIdx any, used any, acc any) any {
	if (cands == nil) {
		return bytesConcat(reverse(acc))
	} else {
		c := alHead(cands)
		gain := alAt(c, 0)
		matches := alAt(c, 1)
		arity := alAt(c, 2)
		tmplSz := alAt(c, 3)
		params := alAt(c, 5)
		tmpl := alAt(c, 6)
		mname, nextIdx, used2 := xafDiscNextFreeName(prefix, nameIdx, used)
		pstr := xafDiscJoinParams(params, nil)
		qqNd := []any{alSym("quote"), "`", xafMkItem(nil, tmpl, ""), -1, -1, -1}
		bodyS := xafEmitNode("", qqNd, 2)
		block := alCat("\n\n;; [", alStr(rank), "] gain=", alStr(gain), " matches=", alStr(matches), " arity=", alStr(arity), " tmpl_nodes=", alStr(tmplSz), "\n(defmacro ", mname, " (", pstr, ")\n  ", bodyS, ")")
		return xafDiscFormatCands(
			alTail(cands),
			prefix,
			alWrap((rank + 1)),
			nextIdx,
			used2,
			alCons(block, acc),
		)
	}
}

// End-to-end macro discovery pipeline over `(path . src)` pairs returning formatted `defmacro` suggestions.
func xafDiscoverSources(srcPairs []struct{ Head string; Tail string }, dcfg []any) (any, any, any) {
	prefix := alVecGetOr(dcfg, 1, "auto-mac-")
	minGain := alVecGetOr(dcfg, 2, 25)
	maxCnt := alVecGetOr(dcfg, 3, 15)
	scopedP := alVecGetOr(dcfg, 4, nil)
	if (!alTruthy(xafDiscValidPrefixP(prefix))) {
		return nil, alCat("alien-fmt: invalid --discover-prefix: ", prefix), nil
	} else {
		ok, sites, used := xafDiscParseAllFiles(srcPairs, 0, nil, map[any]any{})
		if (ok == nil) {
			return nil, sites, nil
		} else {
			siteIdx, bmap, bkeys := xafDiscIndexSites(sites, scopedP, map[any]any{}, map[any]any{}, nil)
			rawCands := xafDiscEvalBuckets(bkeys, bmap, siteIdx, minGain, scopedP, map[any]any{}, nil)
			sorted := xafDiscSortCands(rawCands)
			top := xafDiscTakeLoop(sorted, maxCnt, nil)
			mode := func() any { if alTruthy(scopedP) { return "--discover-higher-order" }; return "--discover-macros" }()
			hdr := alCat(";; alien-fmt ", mode, ": ", alStr(xafListLen(top)), " candidate(s) (files=", alStr(xafListLen(srcPairs)), " min_gain=", alStr(minGain), " max=", alStr(maxCnt), ")")
			out := alCat(hdr, xafDiscFormatCands(top, prefix, 1, 1, used, nil))
			return true, out, top
		}
	}
}

// Read all input file paths into `(path . content)` pairs for multi-file macro discovery.
// !caps: !fs
func xafDiscReadFiles(files XafStrList, acc []struct{ Head string; Tail string }) []struct{ Head string; Tail string } {
	if (files == nil) {
		return reverse(acc)
	} else {
		path := alHead(files)
		src := readFile(path)
		return xafDiscReadFiles(alTail(files), alCons(alCons(path, src), acc))
	}
}

// CLI runner for `--discover-macros` / `--discover-higher-order` that reads files and prints candidates.
// !caps: (!io !fs)
func xafDiscoverFiles(files XafStrList, dcfg []any) int64 {
	srcPairs := xafDiscReadFiles(files, nil)
	ok, out, top := xafDiscoverSources(srcPairs, dcfg)
	if (ok == nil) {
		panic(out)
	} else {
		print(out)
		return 0
	}
}

// Extract every `;` comment outside literals, skipping whole whitespace and atom runs.
// local
func xafCollectCmtsLoop(s string, i int64, n int64, acc XafStrList) XafStrList {
	p := bytesSkipWs(s, i)
	if (p >= n) {
		return reverse(acc)
	} else {
		c := alAt(s, p)
		if (c == 59) {
			nl := bytesFindByte(s, p, 10)
			end := func() any { if (nl < 0) { return n }; return nl }()
			txt := xafTrimRight(alSub(s, p, end))
			nxt := func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }()
			return xafCollectCmtsLoop(s, nxt, n, alCons(txt, acc))
		} else if ((c == 34) || (c == 124)) {
			ok, end, ls := xafSkipLitLoop(s, alWrap((p + 1)), n, c, 0)
			if alTruthy(ok) {
				return xafCollectCmtsLoop(s, end, n, acc)
			} else {
				return reverse(acc)
			}
		} else {
			end := bytesScanAtom(s, p)
			return xafCollectCmtsLoop(
				s,
				func() any { if (p == end) { return alWrap((p + 1)) }; return end }(),
				n,
				acc,
			)
		}
	}
}

// Verify that formatting neither dropped, altered, nor reordered any shebang line or comment.
func xafCheckCommentsPreserved(before string, after string) bool {
	return (alEqual(before, after) ||
		alTruthy(func() any {
			sbB := xafShebangEnd(before)
			sbA := xafShebangEnd(after)
			return (alEqual(alSub(before, 0, sbB), alSub(after, 0, sbA)) &&
				alEqual(xafCollectCmtsLoop(before, sbB, alLen(before), nil), xafCollectCmtsLoop(after, sbA, alLen(after), nil)))
		}()))
}

// Self-test assertion checking exact formatted output, lossless comment preservation, and idempotency.
// !caps: !io
func xafStCase(name string, src string, expected string, flags []any) bool {
	ok, chg, out := xafFormatSource(src, flags)
	if (ok == nil) {
		print(alCat("[FAIL] ", name, ": parse error: ", chg))
		return nil
	} else if (!(alEqual(out, expected))) {
		print(alCat("[FAIL] ", name, "\n  expected:\n", expected, "\n  got:\n", out))
		return nil
	} else if (!(alTruthy(xafCheckCommentsPreserved(src, out)))) {
		print(alCat("[FAIL] ", name, ": comment mismatch"))
		return nil
	} else {
		ok2, chg2, out2 := xafFormatSource(out, flags)
		if ((ok2 == nil) || (!(alEqual(out2, out)))) {
			print(alCat("[FAIL] ", name, ": not idempotent\n", out2))
			return nil
		} else {
			print(alCat("  [PASS] ", name))
			return true
		}
	}
}

// Self-test assertion verifying parse success, comment preservation, and idempotency without pinning exact layout.
// !caps: !io
func xafStCmtOk(name string, src string, flags []any) bool {
	ok, chg, out := xafFormatSource(src, flags)
	if (ok == nil) {
		print(alCat("[FAIL] ", name, ": parse error: ", chg))
		return nil
	} else if (!(alTruthy(xafCheckCommentsPreserved(src, out)))) {
		print(alCat("[FAIL] ", name, ": comment mismatch\n  got:\n", out))
		return nil
	} else {
		ok2, chg2, out2 := xafFormatSource(out, flags)
		if ((ok2 == nil) || (!(alEqual(out2, out)))) {
			print(alCat("[FAIL] ", name, ": not idempotent\n  out1:\n", out, "\n  out2:\n", out2))
			return nil
		} else {
			print(alCat("  [PASS] ", name))
			return true
		}
	}
}

// Self-test assertion verifying that malformed source is cleanly rejected by the parser.
// !caps: !io
func xafStParseErr(name string, src string, flags []any) bool {
	ok, chg, out := xafFormatSource(src, flags)
	if (ok == nil) {
		print(alCat("  [PASS] ", name))
		return true
	} else {
		print(alCat("[FAIL] ", name, ": expected parse error, got ok"))
		return nil
	}
}

// Self-test suite covering Tier 1 (`when`/`unless`/`when-let`/`if-let`) and Tier 2 template macro folding.
// !caps: (!io !fs !exec)
func xafRunFoldSelfTests() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	return xafAllPass(
		xafStCase(
			"fold-t1-when-single",
			"(import macros)\n(def f (x)\n  (if (> x 0)\n    (print x)\n    nil))\n",
			"(import macros)\n(def f (x)\n  (when (> x 0) (print x)))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-when-progn",
			"(import macros)\n(def f (x)\n  (if (> x 0)\n    (progn\n      (a x)\n      (b x))\n    nil))\n",
			"(import macros)\n(def f (x)\n  (when (> x 0)\n    (a x)\n    (b x)))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-unless-single",
			"(import macros)\n(def f (x)\n  (if (= x 0)\n    nil\n    (print x)))\n",
			"(import macros)\n(def f (x)\n  (unless (= x 0) (print x)))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-unless-progn",
			"(import macros)\n(def f (x)\n  (if (= x 0)\n    nil\n    (progn\n      (a x)\n      (b x))))\n",
			"(import macros)\n(def f (x)\n  (unless (= x 0)\n    (a x)\n    (b x)))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-when-let-single",
			"(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (+ v 1)\n      nil)))\n",
			"(import macros)\n(def f (m k)\n  (when-let (v (get m k)) (+ v 1)))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-when-let-progn",
			"(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (progn\n        (print v)\n        (+ v 1))\n      nil)))\n",
			"(import macros)\n(def f (m k)\n  (when-let (v (get m k))\n    (print v)\n    (+ v 1)))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-if-let",
			"(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (+ v 1)\n      0)))\n",
			"(import macros)\n(def f (m k)\n  (if-let (v (get m k))\n    (+ v 1)\n    0))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-qualified-alias",
			"(import macros :as m)\n(def f (a b tbl k)\n  (list\n    (if a (g1) nil)\n    (if b nil (g2))\n    (let ((v (get tbl k)))\n      (if v (+ v 1) nil))\n    (let ((w (get tbl k)))\n      (if w (+ w 2) 0))))\n",
			"(import macros :as m)\n(def f (a b tbl k)\n  (list (m/when a (g1))\n    (m/unless b (g2))\n    (m/when-let (v (get tbl k)) (+ v 1))\n    (m/if-let (w (get tbl k))\n      (+ w 2)\n      0)))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-only-filter",
			"(import macros :only (when))\n(def f (a b m k)\n  (list\n    (if a 1 nil)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n",
			"(import macros :only (when))\n(def f (a b m k)\n  (list (when a 1)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n",
			allFold,
		),
		xafStUnchanged(
			"fold-t1-default-flag-off",
			"(import macros)\n(def f (a m k)\n  (list\n    (if a 1 nil)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n",
			all,
		),
		xafStUnchanged(
			"fold-t1-no-import-macros",
			"(def f (a b m k)\n  (list\n    (if a 1 nil)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) nil))\n    (let ((w (get m k)))\n      (if w (+ w 1) 0))))\n",
			allFold,
		),
		xafStUnchanged(
			"fold-t1-if-let-free-in-else-blocked",
			"(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) (list v))))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-shadowed-blocked",
			"(import macros)\n(def unless (a b) b)\n(def f1 (when x)\n  (if x 1 nil))\n(def f2 (if x)\n  (if x 1 nil))\n(def f3 (let m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) 0)))\n(def f4 (progn x)\n  (if x (progn 1 2) nil))\n(def f5 (x a)\n  (match x\n    ((Mk when) (if a 1 nil))))\n(def f6 (x)\n  (if x nil 42))\n",
			"(import macros)\n(def unless (a b) b)\n(def f1 (when x)\n  (if x 1 nil))\n(def f2 (if x)\n  (if x 1 nil))\n(def f3 (let m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) 0)))\n(def f4 (progn x)\n  (when x (progn 1 2)))\n(def f5 (x a)\n  (match x\n    ((Mk when) (if a 1 nil))))\n(def f6 (x)\n  (if x nil 42))\n",
			allFold,
		),
		xafStUnchanged(
			"fold-t1-skip-quote-contract-defmacro-vec",
			"(import macros)\n(defmacro my-m (c)\n  `(if ,c 1 nil))\n(def f ((x int)) -> int\n  (requires (if (> x 0) t nil))\n  (ensures (if (> result 0) t nil))\n  (list '(if x 1 nil) #((if x 1 nil))))\n",
			allFold,
		),
		xafStUnchanged(
			"fold-t1-comment-in-discarded-wrapper",
			"(import macros)\n(def f (c m k)\n  (list\n    (if c\n      (a)\n      ;; keep-else-cmt\n      nil)\n    (if c (a) nil ; keep-eol\n      )\n    (let ((v (get m k))) ; keep-bnds-eol\n      (if v (+ v 1) 0))))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-nested-compose-idempotent",
			"(import macros)\n(def f (a b)\n  (let ((v (if a 1 nil)))\n    (if v\n      (progn\n        (if b nil 2)\n        (let ((x 1))\n          (let ((y 2))\n            (+ v x y))))\n      nil)))\n",
			"(import macros)\n(def f (a b)\n  (when-let (v (when a 1))\n    (unless b 2)\n    (let* ((x 1)\n           (y 2))\n      (+ v x y))))\n",
			allFold,
		),
		xafStCase(
			"fold-t2-1arg-and-2arg",
			"(defmacro inc1 (x)\n  `(+ ,x 1))\n(defmacro add-mul (a b)\n  `(+ (* ,a 2) ,b))\n(def f (n y)\n  (list (+ n 1) (+ (* n 2) (+ y 1))))\n",
			"(defmacro inc1 (x)\n  `(+ ,x 1))\n(defmacro add-mul (a b)\n  `(+ (* ,a 2) ,b))\n(def f (n y)\n  (list (inc1 n) (add-mul n (inc1 y))))\n",
			allFold,
		),
		xafStCase(
			"fold-t2-repeated-param-pure-vs-impure",
			"(defmacro sq (x)\n  `(* ,x ,x))\n(def f (a)\n  (list (* (+ a 1) (+ a 1)) (* (next-id) (next-id))))\n",
			"(defmacro sq (x)\n  `(* ,x ,x))\n(def f (a)\n  (list (sq (+ a 1)) (* (next-id) (next-id))))\n",
			allFold,
		),
		xafStCase(
			"fold-t2-keeps-typed-binder-arguments",
			"(defmacro bind-some (v init) `(let ((,v ,init)) (+ (* 100 2) 500)))\n(def demo (n) (let (((x i64) n)) (+ (* 100 2) 500)))\n",
			"(defmacro bind-some (v init) `(let ((,v ,init)) (+ (* 100 2) 500)))\n(def demo (n)\n  (bind-some (x i64) n))\n",
			allFold,
		),
		xafStUnchanged(
			"fold-t2-keeps-special-form-head-under-shadowing",
			"(defmacro guarded-lambda (value) `(lambda (fn#) (list (fn# t 120 232) (+ ,value 99) 130)))\n(def demo (n)\n  (lambda (if) (list (if t 120 232) (+ n 99) 130)))\n",
			allFold,
		),
		xafStCase(
			"fold-t2-auto-gensym",
			"(defmacro dbl-let (x)\n  `(let ((tmp# ,x))\n     (+ tmp# tmp#)))\n(def f (y)\n  (let ((v (compute y)))\n    (+ v v)))\n",
			"(defmacro dbl-let (x)\n  `(let ((tmp# ,x))\n     (+ tmp# tmp#)))\n(def f (y)\n  (dbl-let (compute y)))\n",
			allFold,
		),
		xafStCase(
			"fold-t2-auto-gensym-capture-blocked",
			"(defmacro let-plus (x body)\n  `(let ((tmp# ,x))\n     (+ tmp# ,body)))\n(def f (y)\n  (list\n    (let ((v 10))\n      (+ v (+ v 1)))\n    (let ((v 10))\n      (+ v (+ y 1)))))\n",
			"(defmacro let-plus (x body)\n  `(let ((tmp# ,x))\n     (+ tmp# ,body)))\n(def f (y)\n  (list\n    (let ((v 10))\n      (+ v (+ v 1)))\n    (let-plus 10 (+ y 1))))\n",
			allFold,
		),
		xafStUnchanged(
			"fold-t2-shadowed-macro-and-head-blocked",
			"(defmacro inc1 (x)\n  `(+ ,x 1))\n(def f (inc1 n)\n  (+ n 1))\n(def g (+ n)\n  (+ n 1))\n",
			allFold,
		),
		xafStCmtOk(
			"fold-t2-wrapper-comment-preserved",
			"(defmacro inc1 (x)\n  `(+ ,x 1))\n(def f (a b)\n  (list\n    (+ a ; keep-wrapper-cmt\n       1)\n    (+ (* a ; inside-arg\n          b)\n       1)))\n",
			allFold,
		),
		xafStUnchanged(
			"fold-t1-fail-closed-except-and-local-macros",
			"(import macros :except (when))\n(def f (x)\n  (if x 1 nil))\n",
			allFold,
		),
		xafStCase(
			"fold-t1-module-scoping",
			"(import macros)\n(module m1\n  (def f (x)\n    (if x 1 nil)))\n(module m2\n  (import macros :as mm)\n  (def g (x)\n    (if x 1 nil)))\n(def top (x)\n  (if x 1 nil))\n",
			"(import macros)\n(module m1\n  (def f (x)\n    (if x 1 nil)))\n(module m2\n  (import macros :as mm)\n  (def g (x)\n    (mm/when x 1)))\n(def top (x)\n  (when x 1))\n",
			allFold,
		),
		xafStUnchanged(
			"fold-t1-invalid-binders-blocked",
			"(import macros)\n(def f (m k)\n  (list\n    (let (((v int) (get m k)))\n      (if v (+ v 1) 0))\n    (let ((__xa_v (get m k)))\n      (if __xa_v (+ __xa_v 1) 0))))\n",
			allFold,
		),
		xafStCase(
			"fold-t2-gs-bijection-and-literal-collision",
			"(defmacro pair-add (x y)\n  `(let ((a# ,x) (b# ,y))\n     (+ a# b#)))\n(defmacro add-y (x)\n  `(let ((tmp# ,x))\n     (+ tmp# y)))\n(def f (y)\n  (list\n    (let ((u 1) (v 2))\n      (+ u v))\n    (let ((y 10))\n      (+ y y))\n    (let ((v 10))\n      (+ v y))))\n",
			"(defmacro pair-add (x y)\n  `(let ((a# ,x) (b# ,y))\n     (+ a# b#)))\n(defmacro add-y (x)\n  `(let ((tmp# ,x))\n     (+ tmp# y)))\n(def f (y)\n  (list (pair-add 1 2)\n    (let ((y 10))\n      (+ y y))\n    (add-y 10)))\n",
			allFold,
		),
		xafStUnchanged(
			"fold-t2-invalid-templates-and-cmt-reorder-blocked",
			"(defmacro bad-rest (x &rest ys) `(+ ,x 1))\n(defmacro bad-spl (xs) `(list ,@xs))\n(defmacro bad-unused (x y) `(+ ,x 1))\n(defmacro bad-gs (x) `(+ free# ,x))\n(defmacro dup (x) `(+ ,x 1))\n(defmacro dup (x) `(+ ,x 2))\n(defmacro rev-sub (a b) `(- ,b ,a))\n(def f (x y)\n  (list (+ x 1) (+ x 2)\n    (- (+ x ; c1\n          1)\n       (+ y ; c2\n          2))))\n",
			allFold,
		),
	)
}

// Count non-overlapping occurrences of a substring to verify folded macro call counts in tests.
func xafStCountSubstr(hay any, needle any, pos any, acc any) any {
	hit := stringFind(hay, needle, pos)
	if (hit < 0) {
		return acc
	} else {
		return xafStCountSubstr(hay, needle, alWrap((hit + alLen(needle))), alWrap((acc + 1)))
	}
}

// Self-test helper verifying macro discovery, expected match/arity stats, round-trip folding, and idempotency.
// !caps: !io
func xafStDiscRoundtrip(name any, src any, dcfg any, expMatches any, expArity any, reqSubstr any) any {
	ok, out, top := xafDiscoverSources([]any{alCons("test.aln", src)}, dcfg)
	if (ok == nil) {
		print(alCat("[FAIL] ", name, ": discover error: ", out))
		return nil
	} else if (top == nil) {
		print(alCat("[FAIL] ", name, ": no candidates discovered\n", out))
		return nil
	} else {
		c0 := alHead(top)
		gain := alAt(c0, 0)
		matches := alAt(c0, 1)
		arity := alAt(c0, 2)
		pfx := alAt(dcfg, 1)
		mcall := alCat("(", pfx, "1 ")
		combined := alCat(out, "\n\n", src)
		allFold := func() any { if alTruthy(alAt(dcfg, 4)) { return []any{nil, nil, nil, nil, true, true} }; return []any{true, true, true, true, true, nil} }()
		if (!(matches == expMatches)) {
			print(alCat("[FAIL] ", name, ": expected matches=", alStr(expMatches), " got ", alStr(matches), "\n", out))
			return nil
		} else if (!(arity == expArity)) {
			print(alCat("[FAIL] ", name, ": expected arity=", alStr(expArity), " got ", alStr(arity), "\n", out))
			return nil
		} else if (gain <= 0) {
			print(alCat("[FAIL] ", name, ": expected gain>0 got ", alStr(gain)))
			return nil
		} else if ((alLen(reqSubstr) > 0) && (stringFind(out, reqSubstr, 0) < 0)) {
			print(alCat("[FAIL] ", name, ": missing '", reqSubstr, "' in:\n", out))
			return nil
		} else {
			fok, fchg, fout := xafFormatSource(combined, allFold)
			if ((fok == nil) || (fchg == nil)) {
				print(alCat("[FAIL] ", name, ": fold-macros failed or made no change\n", out))
				return nil
			} else if (!(xafStCountSubstr(fout, mcall, 0, 0) == expMatches)) {
				print(alCat("[FAIL] ", name, ": expected ", alStr(expMatches), " folded calls, got:\n", fout))
				return nil
			} else if (!(alTruthy(xafCheckCommentsPreserved(combined, fout)))) {
				print(alCat("[FAIL] ", name, ": comment drift during fold"))
				return nil
			} else {
				fok2, fchg2, fout2 := xafFormatSource(fout, allFold)
				if ((fok2 == nil) || (!(alEqual(fout2, fout)))) {
					print(alCat("[FAIL] ", name, ": fold not idempotent"))
					return nil
				} else {
					print(alCat("  [PASS] ", name))
					return true
				}
			}
		}
	}
}

// Self-test suite covering LGG discovery, purity-safe collapsing, scoped holes, tie-breaking, and guards.
// !caps: (!io !fs !exec)
func xafRunDiscoverSelfTests() any {
	dcfg1 := []any{true, "auto-mac-", 10, 1, nil}
	dcfgLow := []any{true, "auto-mac-", 1, 15, nil}
	higher := []any{true, "auto-mac-", 1, 1, true}
	return xafAllPass(
		xafStDiscRoundtrip(
			"discover-pure-pattern-and-fold",
			"(def f (a b c d)\n  ;; keep-fn-cmt\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))))\n",
			dcfg1,
			4,
			1,
			"(defmacro auto-mac-1 (p0)",
		),
		xafStDiscRoundtrip(
			"discover-auto-gensym-let-and-fold",
			"(def g (x y z w)\n  ;; keep-let-cmt\n  (list\n    (let ((a (f1 x))) (if (null a) 0 (+ a 1)))\n    (let ((b (f2 y))) (if (null b) 0 (+ b 1)))\n    (let ((c (f3 z))) (if (null c) 0 (+ c 1)))\n    (let ((d (f4 w))) (if (null d) 0 (+ d 1)))))\n",
			dcfg1,
			4,
			1,
			"v0#",
		),
		xafStDiscRoundtrip(
			"discover-impure-no-merge",
			"(def h (x y z w)\n  (list\n    (if (eq (tick1 x) 0) (+ (tick1 x) 1) -1)\n    (if (eq (tick2 y) 0) (+ (tick2 y) 1) -1)\n    (if (eq (tick3 z) 0) (+ (tick3 z) 1) -1)\n    (if (eq (tick4 w) 0) (+ (tick4 w) 1) -1)))\n",
			dcfg1,
			4,
			2,
			"(defmacro auto-mac-1 (p0 p1)",
		),
		xafStDiscRoundtrip(
			"discover-pure-repeated-param-merge",
			"(def p (x y z w)\n  (list\n    (if (eq (+ x 1) 0) (* (+ x 1) 2) -1)\n    (if (eq (- y 2) 0) (* (- y 2) 2) -1)\n    (if (eq (* z 3) 0) (* (* z 3) 2) -1)\n    (if (eq (fx+ w 4) 0) (* (fx+ w 4) 2) -1)))\n",
			dcfg1,
			4,
			1,
			"(defmacro auto-mac-1 (p0)",
		),
		xafStDiscRoundtrip(
			"discover-scoped-let-hole",
			"(def demo ()\n  (list\n    (let ((a (list 1 2 3)))\n      (if (and (pairp a) (pairp (cdr a)))\n        (list 'ok (car a) (len a) (+ (len a) 1))\n        (list 'empty nil 0 0)))\n    (let ((b (list 4 5 6)))\n      (if (and (pairp b) (pairp (cdr b)))\n        (list 'ok (car b) (len b) (len (reverse b)))\n        (list 'empty nil 0 0)))\n    (let ((c (list 7 8 9)))\n      (if (and (pairp c) (pairp (cdr c)))\n        (list 'ok (car c) (len c) (* (len c) 2))\n        (list 'empty nil 0 0)))\n    (let ((d (list 10 11 12)))\n      (if (and (pairp d) (pairp (cdr d)))\n        (list 'ok (car d) (len d) (car (reverse d)))\n        (list 'empty nil 0 0)))))\n",
			higher,
			4,
			5,
			"(let ((,b0",
		),
		xafStDiscRoundtrip(
			"discover-scoped-lambda-hole",
			"(def f ()\n  (list\n    (lambda (a) (if (and (pairp a) (pairp (cdr a))) (list 'ok (car a) (len a) (+ (len a) 1)) (list 'empty nil 0 0)))\n    (lambda (b) (if (and (pairp b) (pairp (cdr b))) (list 'ok (car b) (len b) (len (reverse b))) (list 'empty nil 0 0)))\n    (lambda (c) (if (and (pairp c) (pairp (cdr c))) (list 'ok (car c) (len c) (* (len c) 2)) (list 'empty nil 0 0)))\n    (lambda (d) (if (and (pairp d) (pairp (cdr d))) (list 'ok (car d) (len d) (car (reverse d))) (list 'empty nil 0 0)))))\n",
			higher,
			4,
			2,
			"(lambda (,b0)",
		),
		xafStDiscRoundtrip(
			"discover-refine-outlier-bucket",
			"(def demo (x y z w)\n  (list\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr x))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr y))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr z))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (mod w 8) 10) 20) 30) 41)))\n",
			higher,
			3,
			1,
			"(mod (* (+ (fx+ (fx* (len (reverse (cdr ,p0)))",
		),
		xafStDiscRoundtrip(
			"discover-fold-before-formatting",
			"(def demo (a b c d)\n  (list (if (pairp a) (if (pairp (cdr a)) (+ (len a) 1) 0) 0)\n        (if (pairp b) (if (pairp (cdr b)) (+ (len b) 1) 0) 0)\n        (if (pairp c) (if (pairp (cdr c)) (+ (len c) 1) 0) 0)\n        (if (pairp d) (if (pairp (cdr d)) (+ (len d) 1) 0) 0)))\n",
			higher,
			4,
			1,
			"(if (pairp ,p0)",
		),
		xafStDiscRoundtrip(
			"discover-fold-excludes-shadowing",
			"(defvar z 2)\n(def demo (a b c d)\n  (list (if (pairp a) (+ (len a) z) (car (cons z a)))\n        (if (pairp b) (+ (len b) z) (car (cons z b)))\n        (if (pairp c) (+ (len c) z) (car (cons z c)))\n        (let ((z 9))\n          (if (pairp d) (+ (len d) z) (car (cons z d))))))\n",
			higher,
			3,
			1,
			"(+ (len ,p0) z)",
		),
		func() any {
			src := "(import external)\n(def demo (a b c d)\n  (list (if (pairp a) (+ (len a) 2) (car (cons 3 a)))\n        (if (pairp b) (+ (len b) 2) (car (cons 3 b)))\n        (if (pairp c) (+ (len c) 2) (car (cons 3 c)))\n        (if (pairp d) (+ (len d) 2) (car (cons 3 d)))))\n"
			macro := "(defmacro auto-mac-1 (p0) `(if (pairp ,p0) (+ (len ,p0) 2) (car (cons 3 ,p0))))\n"
			ok, out, top := xafDiscoverSources([]any{alCons("test.aln", src)}, higher)
			if (alTruthy(ok) && (top == nil)) {
				return xafStUnchanged(
					"discover-blocks-opaque-import-collision",
					alCat(macro, src),
					[]any{nil, nil, nil, nil, true, true},
				)
			} else {
				print(alCat("[FAIL] discover-blocks-opaque-import-collision:\n", out))
				return nil
			}
		}(),
		func() any {
			srcSkip := "(defmacro m (x) `(if (null ,x) 0 ,x))\n(def f ((a int) (b int)) -> int\n  (requires (if (null a) 0 a))\n  (ensures (if (null b) 0 b))\n  (list\n    '(if (null a) 0 a)\n    #((if (null a) 0 a) (if (null b) 0 b))\n    (if (null a) 0 a)\n    (if (null b) 0 b)\n    (if (null a) ; wrapper-cmt-1\n      0 a)\n    (if (null b) ; wrapper-cmt-2\n      0 b)))\n"
			ok, out, top := xafDiscoverSources([]any{alCons("skip.aln", srcSkip)}, dcfgLow)
			if (alTruthy(ok) && (top == nil)) {
				print("  [PASS] discover-skip-nonexpr-and-wrapper-cmt")
				return true
			} else {
				print(alCat("[FAIL] discover-skip-nonexpr-and-wrapper-cmt: expected 0 cands\n", out))
				return nil
			}
		}(),
		func() any {
			s1 := "(def f1 (a b)\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (+ (* a 2) 3)\n    (+ (* b 2) 3)))\n"
			s2 := "(def f2 (c d)\n  (list\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))\n    (+ (* c 2) 3)\n    (+ (* d 2) 3)))\n"
			pairs := []any{alCons("a.aln", s1), alCons("b.aln", s2)}
			dcfgC := []any{true, "my-mac-", 1, 1, nil}
			ok1, out1, top1 := xafDiscoverSources(pairs, dcfgC)
			ok2, out2, top2 := xafDiscoverSources(pairs, dcfgC)
			if (alTruthy(ok1) &&
				alTruthy(ok2) &&
				alEqual(out1, out2) &&
				(xafListLen(top1) == 1) &&
				(stringFind(out1, "(defmacro my-mac-1 ", 0) >= 0) &&
				(stringFind(out1, "files=2", 0) >= 0)) {
				print("  [PASS] discover-deterministic-multifile-prefix-max")
				return true
			} else {
				print(alCat("[FAIL] discover-deterministic-multifile-prefix-max:\n", out1))
				return nil
			}
		}(),
		func() any {
			srcTie := "(def t1 (a b c d)\n  (list\n    (zb (+ a 1) 2) (zb (+ b 1) 2) (zb (+ c 1) 2) (zb (+ d 1) 2)\n    (za (+ a 1) 2) (za (+ b 1) 2) (za (+ c 1) 2) (za (+ d 1) 2)))\n"
			ok, out, top := xafDiscoverSources([]any{alCons("tie.aln", srcTie)}, dcfgLow)
			if (alTruthy(ok) &&
				(xafListLen(top) == 2) &&
				alEqual(alAt(alHead(top), 4), "(za (+ ,p0 1) 2)") &&
				alEqual(alAt(alHead(alTail(top)), 4), "(zb (+ ,p0 1) 2)")) {
				print("  [PASS] discover-tiebreak-lexicographic")
				return true
			} else {
				print(alCat("[FAIL] discover-tiebreak-lexicographic:\n", out))
				return nil
			}
		}(),
	)
}

// Regression suite locking in adversarial-audit fixes for module scoping, capture, gensym bijection, and `->>` safety.
// !caps: (!io !fs !exec)
func xafRunAuditRegressionTests() any {
	allFold := []any{true, true, true, true, true, nil}
	dcfgLow := []any{true, "auto-mac-", 1, 15, nil}
	return xafAllPass(
		xafStUnchanged(
			"audit-c1-mod-local-t2-blocked",
			"(def helper (x) (+ x 1000))\n(module m (export run)\n  (def helper (x) (+ x 1))\n  (defmacro inc-h (x) `(helper (+ ,x 2)))\n  (def run () (helper (+ 5 2))))\n",
			allFold,
		),
		xafStUnchanged(
			"audit-c1-imported-and-aliased-t2-blocked",
			"(module foo (export bar) (def bar (x) (+ x 10)))\n(import foo)\n(import foo :as f)\n(defmacro m1 (x) `(bar (+ ,x 1)))\n(defmacro m2 (x) `(f/bar (+ ,x 1)))\n(def main () (list (bar (+ 5 1)) (f/bar (+ 5 1))))\n",
			allFold,
		),
		xafStCase(
			"audit-c2-binder-shadows-import-blocked",
			"(import macros)\n(module foo (export bar) (def bar () 999))\n(import foo)\n(defmacro bind-bar (x b) `(let ((bar ,x)) ,b))\n(def main ()\n  (list\n    (let ((when 7)) (if when (+ when 1) nil))\n    (let ((bar 7)) (if bar (+ bar 1) nil))\n    (let ((bar 5)) (+ bar 1))))\n",
			"(import macros)\n(module foo (export bar) (def bar () 999))\n(import foo)\n(defmacro bind-bar (x b) `(let ((bar ,x)) ,b))\n(def main ()\n  (list (let ((when 7)) (if when (+ when 1) nil))\n    (let ((bar 7))\n      (when bar (+ bar 1)))\n    (let ((bar 5)) (+ bar 1))))\n",
			allFold,
		),
		func() any {
			sT2 := "(defmacro m (x) `(list ,x :k#))\n(def main () (list 1 :k#))\n"
			sD := "(def f (a b c d)\n  (list\n    (list (+ a 2) ':tag# 0)\n    (list (+ b 2) ':tag# 0)\n    (list (+ c 2) ':tag# 0)\n    (list (+ d 2) ':tag# 0)))\n"
			ok1 := xafStUnchanged("audit-c3-t2-trailing-hash-blocked", sT2, allFold)
			dok, dout, dtop := xafDiscoverSources([]any{alCons("c3.aln", sD)}, dcfgLow)
			if (alTruthy(ok1) && alTruthy(dok) && (stringFind(dout, ":tag#", 0) < 0)) {
				print("  [PASS] audit-c3-discover-trailing-hash-blocked")
				return true
			} else {
				print(alCat("[FAIL] audit-c3-discover-trailing-hash-blocked:\n", dout))
				return nil
			}
		}(),
		xafStCase(
			"audit-h4-import-source-order",
			"(def f (x) (if x 1 nil))\n(import macros :only (when))\n(def g (x)\n  (list (if x 1 nil) (if x nil 42)))\n(import macros :as m)\n(def h (x)\n  (if x nil 42))\n",
			"(def f (x) (if x 1 nil))\n(import macros :only (when))\n(def g (x)\n  (list (when x 1) (if x nil 42)))\n(import macros :as m)\n(def h (x)\n  (m/unless x 42))\n",
			allFold,
		),
		func() any {
			sT2 := "(defmacro m (x) `(lambda (+) (list ,x ,x 0 0)))\n(def f (a) (lambda (+) (list (+ a) (+ a) 0 0)))\n"
			sD := "(def f (a b c d)\n  (list\n    (lambda (+) (list (+ a) (+ a) 0 0))\n    (lambda (+) (list (+ b) (+ b) 0 0))\n    (lambda (+) (list (+ c) (+ c) 0 0))\n    (lambda (+) (list (+ d) (+ d) 0 0))))\n"
			ok1 := xafStUnchanged("audit-h5-t2-nested-shadowed-purity", sT2, allFold)
			dok, dout, dtop := xafDiscoverSources([]any{alCons("h5.aln", sD)}, dcfgLow)
			if (alTruthy(ok1) && alTruthy(dok) && (stringFind(dout, "(list ,p0 ,p0 0 0)", 0) < 0)) {
				print("  [PASS] audit-h5-discover-nested-shadowed-purity")
				return true
			} else {
				print(alCat("[FAIL] audit-h5-discover-nested-shadowed-purity:\n", dout))
				return nil
			}
		}(),
		func() any {
			sCol := "(def auto-mac-1 (x) (+ x 99))\n(def f (a b c d)\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))))\n"
			dok, dout, dtop := xafDiscoverSources([]any{alCons("h6.aln", sCol)}, []any{true, "auto-mac-", 10, 1, nil})
			if (alTruthy(dok) &&
				(stringFind(dout, "(defmacro auto-mac-2 (p0)", 0) >= 0) &&
				(stringFind(dout, "(defmacro auto-mac-1 ", 0) < 0)) {
				print("  [PASS] audit-h6-discover-collision-free-name")
				return true
			} else {
				print(alCat("[FAIL] audit-h6-discover-collision-free-name:\n", dout))
				return nil
			}
		}(),
		xafStUnchanged(
			"audit-m7-parallel-dup-binder-blocked",
			"(defmacro m (x y) `(let ((a# ,x) (u ,y)) a#))\n(def f () (let ((u 10) (u 20)) u))\n",
			allFold,
		),
		func() any {
			okb, vb := xafDiscParseNonnegInt("999999999999999999999999999")
			if (okb == nil) {
				print("  [PASS] audit-m8-bigint-cli-rejected")
				return true
			} else {
				print("[FAIL] audit-m8-bigint-cli-rejected")
				return nil
			}
		}(),
		func() any {
			sSt := "(import macros)\n(struct when x y)\n(def f (v) (if v 1 nil))\n"
			sAn := "(def f (r0)\n  (list\n    (if (and (not (null r0)) (eq (car r0) 'a)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'b)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'c)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'd)) (cdr r0) nil)))\n"
			ok1 := xafStUnchanged("audit-m9-untyped-struct-shadows-when", sSt, allFold)
			dok, dout, dtop := xafDiscoverSources([]any{alCons("an.aln", sAn)}, dcfgLow)
			if (alTruthy(ok1) && alTruthy(dok) && (dtop == nil)) {
				print("  [PASS] audit-non-anaphoric-r0-filtered")
				return true
			} else {
				print(alCat("[FAIL] audit-non-anaphoric-r0-filtered:\n", dout))
				return nil
			}
		}(),
		xafStUnchanged(
			"audit-r2-h1-anaphoric-mac-t1-blocked",
			"(import macros)\n(defmacro getv () `v)\n(def k2 (v c)\n  (let ((v (car c)))\n    (if v (+ v 1) (getv))))\n",
			allFold,
		),
		xafStUnchanged(
			"audit-r2-h1-anaphoric-mac-t2-blocked",
			"(defmacro getv () `v)\n(defmacro or2 (e d) `(let ((r# ,e)) (if r# r# ,d)))\n(def k3 (v c)\n  (let ((v (car c)))\n    (if v v (list (getv) 0))))\n",
			allFold,
		),
		xafStUnchanged(
			"audit-r2-h2-thread-step-not-folded",
			"(defmacro inc1 (a) `(+ ,a 1))\n(def f () (->> 10 (+ 5 1)))\n",
			allFold,
		),
		func() any {
			sJ := "(defmacro inc1 (a) `(+ ,a 1))\n(def f (x)\n  (let* ((a (g x))\n         (a (+ a 1)))\n    (h a)))\n"
			ok1, c1, o1 := xafFormatSource(sJ, allFold)
			ok2, c2, o2 := xafFormatSource(o1, allFold)
			if (alTruthy(ok1) &&
				alTruthy(ok2) &&
				(c2 == nil) &&
				((stringFind(o1, "->>", 0) < 0) || (stringFind(o1, "(inc1", 0) < 0))) {
				print("  [PASS] audit-r2-h2-thread-then-fold-idempotent")
				return true
			} else {
				print(alCat("[FAIL] audit-r2-h2-thread-then-fold-idempotent:\n", o1, "\n---\n", o2))
				return nil
			}
		}(),
		xafStUnchanged(
			"audit-r2-m3-internal-sym-arg-blocked",
			"(defmacro pair1 (a) `(cons ,a 1))\n(def f () (cons '__xa_mod_top 1))\n",
			allFold,
		),
		xafStUnchanged(
			"audit-r3-h4-template-user-mac-blocked",
			"(defmacro getv () `v)\n(defmacro or3 (e)\n  `(let ((r# ,e))\n     (if r# r# (list (getv) 0))))\n(def k2 (v c)\n  (let ((v (car c)))\n    (if v v (list (getv) 0))))\n",
			allFold,
		),
		xafStUnchanged(
			"audit-r3-m5-shadowed-thread-step-not-folded",
			"(defmacro inc1 (a) `(+ ,a 1))\n(def f (->> x) (->> x (+ 5 1)))\n",
			allFold,
		),
		xafStUnchanged(
			"audit-r3-l6-internal-sym-template-blocked",
			"(defmacro pair1 (a) `(cons ,a '__xa_mod_top))\n(def f () (cons 1 '__xa_mod_top))\n",
			allFold,
		),
		func() any {
			sUp := "(def f1 (a) (+ (+ a 10) (+ __XA_FOO 20)))\n(def f2 (b) (+ (+ b 10) (+ __XA_BAR 20)))\n(def f3 (c) (+ (+ c 10) (+ __XA_BAZ 20)))\n(def f4 (d) (+ (+ d 10) (+ __XA_QUX 20)))\n"
			sBar := "(def f1 (a) (+ (+ a 10) (+ |\\_\\_xa_foo| 20)))\n(def f2 (b) (+ (+ b 10) (+ |\\_\\_xa_bar| 20)))\n(def f3 (c) (+ (+ c 10) (+ |\\_\\_xa_baz| 20)))\n(def f4 (d) (+ (+ d 10) (+ |\\_\\_xa_qux| 20)))\n"
			ok1, _o1, t1 := xafDiscoverSources([]any{alCons("up.aln", sUp)}, dcfgLow)
			ok2, _o2, t2 := xafDiscoverSources([]any{alCons("bar.aln", sBar)}, dcfgLow)
			if (alTruthy(ok1) && alTruthy(ok2) && (t1 == nil) && (t2 == nil)) {
				print("  [PASS] audit-r4-h1-upper-bar-internal-sym-discover-blocked")
				return true
			} else {
				print("[FAIL] audit-r4-h1-upper-bar-internal-sym-discover-blocked")
				return nil
			}
		}(),
		func() any {
			allDef := []any{true, true, true, true, nil, nil}
			return xafAllPass(
				xafStUnchanged(
					"audit-r4-4-cond-bar-t-let-blocked",
					"(def f (a b)\n  (let ((|t| nil))\n    (if a 1 (if b 2 3))))\n",
					allDef,
				),
				xafStUnchanged(
					"audit-r4-4-cond-bar-T-param-blocked",
					"(def f (|T| a b)\n  (if a 1 (if b 2 3)))\n",
					allDef,
				),
				xafStUnchanged(
					"audit-r4-4-cond-bar-t-test-blocked",
					"(def f (a b)\n  (if |t| 1 (if b 2 3)))\n",
					allDef,
				),
				xafStUnchanged(
					"audit-r4-4-fold-iflet-bar-t-blocked",
					"(import macros)\n(def f (x)\n  (let ((|t| x))\n    (if |t| (+ |t| 1) 99)))\n",
					allFold,
				),
				xafStUnchanged(
					"audit-r4-4-fold-iflet-bar-nil-empty-blocked",
					"(import macros)\n(def f (x)\n  (list\n    (let ((|nil| x)) (if |nil| (+ |nil| 1) 99))\n    (let ((|| x)) (if || (+ || 1) 99))))\n",
					allFold,
				),
				xafStCase(
					"audit-rev-h4-bar-pipe-bijective-let",
					"(def f (x)\n  (let ((|\\|12| x) (|12| 99))\n    (let ((z (+ |\\|12| |12|)))\n      z)))\n",
					"(def f (x)\n  (let* ((|\\|12| x)\n         (|12| 99)\n         (z (+ |\\|12| |12|)))\n    z))\n",
					allDef,
				),
				xafStCase(
					"audit-rev-h4-fold-bar-pipe-nil-valid-binder",
					"(import macros)\n(def f (x)\n  (let ((|\\|nil| x))\n    (if |\\|nil| (+ |\\|nil| 1) 99)))\n",
					"(import macros)\n(def f (x)\n  (if-let (|\\|nil| x)\n    (+ |\\|nil| 1)\n    99))\n",
					allFold,
				),
				xafStUnchanged(
					"audit-sol-4-par-let-inner-macro-not-letstar",
					"(defmacro get-x () `x)\n(def main ()\n  (let ((x 10))\n    (let ((x 20) (y (get-x)))\n      (list x y))))\n",
					allDef,
				),
				xafStUnchanged(
					"audit-sol-4-par-let-outer-macro-not-letstar",
					"(defmacro get-x () `x)\n(def main (x)\n  (let ((x 20) (y (get-x)))\n    (let ((z 30))\n      (list x y z))))\n",
					allDef,
				),
			)
		}(),
	)
}

// Regression: the in-place writer must refuse hard-linked and read-only files and leave them untouched.
// !caps: (!io !fs !exec)
func xafStAtomicGuards() any {
	d0 := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/xaf_st.XXXXXX\") && printf %s \"$d\"",
		},
		"",
	)
	d := nth(1, d0)
	setup := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; cd \"$1\" && printf old > plain && printf old > hl && ln hl hl2 && printf old > ro && chmod 444 ro",
			"_",
			d,
		},
		"",
	)
	rPlain := sysExec([]any{"/bin/sh", "-c", xafAtomicScript(), "_", alCat(d, "/plain")}, "new")
	rHl := sysExec([]any{"/bin/sh", "-c", xafAtomicScript(), "_", alCat(d, "/hl")}, "new")
	rRo := sysExec([]any{"/bin/sh", "-c", xafAtomicScript(), "_", alCat(d, "/ro")}, "new")
	chk := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; cd \"$1\" && [ \"$(cat plain)\" = new ] && [ \"$(cat hl)\" = old ] && [ \"$(cat hl2)\" = old ] && [ \"$(cat ro)\" = old ]",
			"_",
			d,
		},
		"",
	)
	_rm := sysExec(
		[]any{"/bin/sh", "-c", "PATH=/usr/bin:/bin; chmod -R -- u+w \"$1\"; rm -rf -- \"$1\"", "_", d},
		"",
	)
	ok := ((nth(0, setup) == 0) &&
		(nth(0, rPlain) == 0) &&
		(nth(0, rHl) == 1) &&
		(nth(0, rRo) == 1) &&
		(nth(0, chk) == 0))
	if alTruthy(ok) {
		print("  [PASS] in-place writer refuses hard-linked and read-only files")
		return true
	} else {
		print("[FAIL] in-place writer guards (hard link / read-only)")
		return nil
	}
}

// Regression (Sol #1 + Rev-H1): CLI stdout preserves EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair, and separates multi-file stdout.
// !caps: (!io !fs !exec !try)
func xafStShebangEofStdout() any {
	d0 := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/xaf_sb.XXXXXX\") && printf %s \"$d\"",
		},
		"",
	)
	d := nth(1, d0)
	selfR := xaTry(
		func() any {
			return sysReadlink("/proc/self/exe")
		},
	)
	selfExe := func() any { if (alEq(alAt(selfR, 0), alSym("ok")) && stringp(alAt(selfR, 1)) && (alLen(alAt(selfR, 1)) > 0)) { return alAt(selfR, 1) }; return alHead(sysArgv()) }()
	fSb := alCat(d, "/shebang.aln")
	fOk := alCat(d, "/ok.aln")
	fOut := alCat(d, "/out.bin")
	fCmp := alCat(d, "/cmp.bin")
	uDir := alCat(d, "/u")
	_w1 := writeFile(fSb, "#!")
	_w2 := writeFile(fOk, "(def f () 1)\n")
	_mu := sysMkdir(uDir)
	rPipe := sysExec([]any{selfExe, fSb}, "")
	rFile := sysExec([]any{"/bin/sh", "-c", "\"$1\" \"$2\" > \"$3\"", "_", selfExe, fSb, fOut}, "")
	fileBytes := func() any { if (nth(0, rFile) == 0) { return readFile(fOut) }; return "" }()
	rCmp := sysExec(
		[]any{"/bin/sh", "-c", "(\"$1\" \"$2\"; printf 'AFTER\\n') > \"$3\"", "_", selfExe, fSb, fCmp},
		"",
	)
	cmpBytes := func() any { if (nth(0, rCmp) == 0) { return readFile(fCmp) }; return "" }()
	rUnlk := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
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
			"if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
			"_",
			selfExe,
			fSb,
		},
		"",
	)
	rMulti := sysExec([]any{selfExe, fSb, fOk}, "")
	_rm := sysExec([]any{"/bin/sh", "-c", "PATH=/usr/bin:/bin; rm -rf -- \"$1\"", "_", d}, "")
	ok := ((nth(0, d0) == 0) &&
		(nth(0, rPipe) == 0) &&
		alEqual(nth(1, rPipe), "#!") &&
		(nth(0, rFile) == 0) &&
		alEqual(fileBytes, "#!") &&
		(nth(0, rCmp) == 0) &&
		alEqual(cmpBytes, "#!AFTER\n") &&
		(nth(0, rUnlk) == 0) &&
		alEqual(nth(1, rUnlk), "#!") &&
		(uEntries == nil) &&
		(nth(0, rSock) == 0) &&
		(nth(0, rMulti) == 0) &&
		alEqual(nth(1, rMulti), "#!\n(def f () 1)\n"))
	if alTruthy(ok) {
		print("  [PASS] cli-stdout-preserves-eof-only-shebang")
		return true
	} else {
		print(alCat("[FAIL] cli-stdout-preserves-eof-only-shebang (pipe=", formatSexp(nth(1, rPipe)), " file=", formatSexp(fileBytes), " cmp=", formatSexp(cmpBytes), " unlk=", formatSexp(nth(1, rUnlk)), " u-ent=", formatSexp(uEntries), " sock-rc=", alStr(nth(0, rSock)), " multi=", formatSexp(nth(1, rMulti)), ")"))
		return nil
	}
}

// Self-test suite verifying Wave 2 Haskell-style typing parity: type aliases, explicit fn type params, and checked `(fn ...)` types.
// !caps: (!io !fs !exec)
func xafRunWave2TypingSelfTests() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	dcfgLow := []any{true, "auto-mac-", 1, 15, nil}
	return xafAllPass(
		xafStUnchanged(
			"wave2-type-aliases-top-level",
			";; Map variable names to integers.\n(type Env (map str i64))\n\n;; Parameterized table alias.\n(type (Table v) (map str v))\n",
			all,
		),
		xafStUnchanged(
			"wave2-type-aliases-skip-fold",
			"(defmacro mk-map (k v) `(map ,k ,v))\n(type Env (map str i64))\n(type (Table v) (map str v))\n(type Pred (fn (i64 str) bool))\n",
			allFold,
		),
		func() any {
			sDisc := "(type T1 (map str (list i64)))\n(type T2 (map str (list i64)))\n(type T3 (map str (list i64)))\n(type T4 (map str (list i64)))\n"
			ok, out, top := xafDiscoverSources([]any{alCons("w2.aln", sDisc)}, dcfgLow)
			if (alTruthy(ok) && (top == nil)) {
				print("  [PASS] wave2-type-aliases-skip-discover")
				return true
			} else {
				print(alCat("[FAIL] wave2-type-aliases-skip-discover:\n", out))
				return nil
			}
		}(),
		xafStUnchanged(
			"wave2-def-tparams-swap-unchanged",
			";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n",
			all,
		),
		xafStCase(
			"wave2-def-tparams-swap-letstar",
			";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a)\n  (let ((x (car p)))\n    (let ((y (cdr p)))\n      (cons y x))))\n",
			";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a)\n  (let* ((x (car p))\n         (y (cdr p)))\n    (cons y x)))\n",
			all,
		),
		xafStUnchanged("wave2-def-local-tparams-id-unchanged", "(def- (id a) ((x a)) -> a x)\n", all),
		xafStCase(
			"wave2-def-local-tparams-thread",
			"(def- (pipe-id a) ((x a)) -> a\n  (let* ((y (f1 x))\n         (z (f2 y)))\n    (f3 z)))\n",
			"(def- (pipe-id a) ((x a)) -> a\n  (->> x\n    f1\n    f2\n    f3))\n",
			all,
		),
		xafStCase(
			"wave2-defun-and-defun-local-tparams",
			"(defun (const-fn a b) ((x a) (y b)) -> a\n  (let ((r x))\n    (let ((out r))\n      out)))\n\n(defun-local (apply-fn a b) ((f (fn (a) b)) (x a)) -> b !io\n  (if (null x)\n    (funcall f x)\n    (if (pairp x)\n      (funcall f x)\n      (funcall f x))))\n",
			"(defun (const-fn a b) ((x a) (y b)) -> a\n  (let* ((r x)\n         (out r))\n    out))\n\n(defun-local (apply-fn a b) ((f (fn (a) b)) (x a)) -> b !io\n  (cond\n    ((null x) (funcall f x))\n    ((pairp x) (funcall f x))\n    (t (funcall f x))))\n",
			all,
		),
		xafStCase(
			"wave2-checked-fn-types-all-positions",
			"(type Thunk (fn () i64))\n(type Pred (fn (i64 str) bool))\n(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n\n(def run-thunk ((f (fn () i64))) -> i64\n  (let ((v (funcall f)))\n    (let ((w (+ v 1)))\n      w)))\n\n(def (make-mapper a b) ()\n  -> (fn ((list a)\n          (fn (a) b))\n       (list b))\n  (lambda ((xs (list a)) (f (fn (a) b)))\n    (let (((p (fn (i64 str) bool)) (lambda ((n i64) (s str)) (> n 0))))\n      (let ((ys (map-impl xs f)))\n        ys))))\n",
			"(type Thunk (fn () i64))\n(type Pred (fn (i64 str) bool))\n(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n\n(def run-thunk ((f (fn () i64))) -> i64\n  (let* ((v (funcall f))\n         (w (+ v 1)))\n    w))\n\n(def (make-mapper a b) ()\n  -> (fn ((list a)\n          (fn (a) b))\n       (list b))\n  (lambda ((xs (list a)) (f (fn (a) b)))\n    (let* (((p (fn (i64 str) bool)) (lambda ((n i64) (s str)) (> n 0)))\n           (ys (map-impl xs f)))\n      ys)))\n",
			all,
		),
		xafStCase(
			"wave2-module-types-and-generic-defs",
			"(module w2\n  (export Env Table swap)\n\n  ;; Environment alias.\n  (type Env (map str i64))\n\n  ;; Table alias.\n  (type (Table v) (map str v))\n\n  ;; Swap pair.\n  (def (swap a b) ((p (pair a b))) -> (pair b a)\n    (let ((x (car p)))\n      (let ((y (cdr p)))\n        (cons y x))))\n\n  ;; Internal thunk helper.\n  (defun-local (call0 a) ((f (fn () i64)) (x a)) -> i64\n    (funcall f)))\n",
			"(module w2\n  (export Env Table swap)\n\n  ;; Environment alias.\n  (type Env (map str i64))\n\n  ;; Table alias.\n  (type (Table v) (map str v))\n\n  ;; Swap pair.\n  (def (swap a b) ((p (pair a b))) -> (pair b a)\n    (let* ((x (car p))\n           (y (cdr p)))\n      (cons y x)))\n\n  ;; Internal thunk helper.\n  (defun-local (call0 a) ((f (fn () i64)) (x a)) -> i64\n    (funcall f)))\n",
			all,
		),
		xafStUnchanged(
			"wave2-generic-def-shadows-tier1-macro",
			"(import macros)\n(def (when a) ((x a)) -> a x)\n(def f (c)\n  (if c 1 nil))\n",
			allFold,
		),
		xafStCase(
			"wave2-generic-def-registers-local-def",
			"(import extmod)\n(def (step a) ((x a)) -> a x)\n(def f (acc)\n  (let* ((b (step acc))\n         (c (step b)))\n    (step c)))\n",
			"(import extmod)\n(def (step a) ((x a)) -> a x)\n(def f (acc)\n  (->> acc\n    step\n    step\n    step))\n",
			all,
		),
		xafStUnchanged(
			"wave2-ext-import-type-blocks-letstar",
			"(import ext)\n(def f (a)\n  (let ((x 1) (y (type a)))\n    (let ((z 3))\n      (list x y z))))\n",
			all,
		),
		xafStUnchanged(
			"wave2-ext-import-type-blocks-if-let",
			"(import macros)\n(import ext)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) (type))))\n",
			allFold,
		),
		xafStCase(
			"wave2-expr-type-call-formatted-and-folded",
			"(type Env (map str i64))\n(def type (x) (+ x 1))\n(defmacro inc-type (x) `(type (+ ,x 1)))\n(def f (x)\n  (list\n    (type (let ((a x)) (let ((b (+ a 1))) b)))\n    (type (+ x 1))))\n",
			"(type Env (map str i64))\n(def type (x) (+ x 1))\n(defmacro inc-type (x) `(type (+ ,x 1)))\n(def f (x)\n  (list\n    (type\n      (let* ((a x)\n             (b (+ a 1)))\n        b))\n    (inc-type x)))\n",
			allFold,
		),
		xafStDiscRoundtrip(
			"wave2-expr-type-call-discovered",
			"(def type (x) (+ x 1))\n(def f (a b c d)\n  (list\n    (type (+ a 1))\n    (type (+ b 1))\n    (type (+ c 1))\n    (type (+ d 1))))\n",
			[]any{true, "auto-mac-", 1, 15, nil},
			4,
			1,
			"(defmacro auto-mac-1 (p0)",
		),
		xafStCase(
			"wave2-multiline-generic-hdr-and-params",
			"(def (swap a\n           b) ((p (pair a b))\n               (q (pair b a))) -> (pair b a)\n  (let ((x (car p)))\n    (let ((y (cdr p)))\n      (cons y x))))\n\n(module m\n  (def (swap2 a\n              b)\n    ((p (pair a b))\n     (q (pair b a))) -> (pair b a)\n    (let ((x (car p)))\n      (let ((y (cdr p)))\n        (cons y x)))))\n",
			"(def (swap a\n           b)\n  ((p (pair a b))\n   (q (pair b a))) -> (pair b a)\n  (let* ((x (car p))\n         (y (cdr p)))\n    (cons y x)))\n\n(module m\n  (def (swap2 a\n              b)\n    ((p (pair a b))\n     (q (pair b a))) -> (pair b a)\n    (let* ((x (car p))\n           (y (cdr p)))\n      (cons y x))))\n",
			all,
		),
	)
}

// Self-test suite covering N-08 (->> init peeling borrow/uniqueness order and type alias resolution) and N-09 (bar-quoted symbol vs literal distinction).
// !caps: (!io !fs !exec)
func xafRunN08N09SelfTests() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	return xafAllPass(
		xafStCase(
			"n08-no-peel-alias-borrow-order",
			"(type U (!vec i64))\n(def step1 ((n i64) (v U)) -> U (vec-set v 0 n))\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def good-before-fmt ((v U)) -> (vec i64)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n",
			"(type U (!vec i64))\n(def step1 ((n i64) (v U)) -> U (vec-set v 0 n))\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def good-before-fmt ((v U)) -> (vec i64)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n",
			all,
		),
		xafStCase(
			"n08-no-peel-untyped-mid-mentions-sym",
			"(def f (v)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n",
			"(def f (v)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n",
			all,
		),
		xafStCase(
			"n08-no-peel-imported-alias-borrow-and-consume",
			"(import ext_types)\n(def step1 ((n i64) (v U)) -> U v)\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def- consume ((v U)) -> U v)\n(def f1 ((v U)) -> (vec i64)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n(def- f2 ((v U)) -> (vec i64)\n  (let* ((a (consume v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n",
			"(import ext_types)\n(def step1 ((n i64) (v U)) -> U v)\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def- consume ((v U)) -> U v)\n(def f1 ((v U)) -> (vec i64)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n(def- f2 ((v U)) -> (vec i64)\n  (->> (consume v)\n    (step2 10)\n    (step3 20)))\n",
			all,
		),
		xafStCase(
			"n08-no-peel-transitive-and-param-uniq-aliases",
			"(type A (!vec i64))\n(type B A)\n(type (U a) (!vec a))\n(def- consume1 ((v B)) -> B v)\n(def- consume2 ((v (U i64))) -> (U i64) v)\n(def- use-b ((v B))\n  (let* ((a (consume1 v))\n         (b (g a)))\n    (h b)))\n(def- use-u ((v (U i64)))\n  (let* ((a (consume2 v))\n         (b (g a)))\n    (h b)))\n(def- use-let ()\n  (let* (((w B) (vec 1 2 3))\n         (a (consume1 w))\n         (b (g a)))\n    (h b)))\n",
			"(type A (!vec i64))\n(type B A)\n(type (U a) (!vec a))\n(def- consume1 ((v B)) -> B v)\n(def- consume2 ((v (U i64))) -> (U i64) v)\n(def- use-b ((v B))\n  (->> (consume1 v)\n    g\n    h))\n(def- use-u ((v (U i64)))\n  (->> (consume2 v)\n    g\n    h))\n(def- use-let ()\n  (let (((w B) (vec 1 2 3)))\n    (->> (consume1 w)\n      g\n      h)))\n",
			all,
		),
		xafStCase(
			"n08-no-peel-module-scoped-uniq-aliases",
			"(module m\n  (export U)\n  (type Priv (!vec i64))\n  (type U Priv)\n  (def- consume ((v U)) -> U v)\n  (def- f1 ((v U))\n    (let* ((a (consume v))\n           (b (g a)))\n      (h b)))\n  (def- f2 ((p Priv))\n    (let* ((a (consume p))\n           (b (g a)))\n      (h b))))\n(import m :as mm)\n(def- consume-top ((v mm/U)) -> mm/U v)\n(def- f3 ((v mm/U))\n  (let* ((a (consume-top v))\n         (b (g a)))\n    (h b)))\n",
			"(module m\n  (export U)\n  (type Priv (!vec i64))\n  (type U Priv)\n  (def- consume ((v U)) -> U v)\n  (def- f1 ((v U))\n    (->> (consume v)\n      g\n      h))\n  (def- f2 ((p Priv))\n    (->> (consume p)\n      g\n      h)))\n(import m :as mm)\n(def- consume-top ((v mm/U)) -> mm/U v)\n(def- f3 ((v mm/U))\n  (->> (consume-top v)\n    g\n    h))\n",
			all,
		),
		xafStCase(
			"n08-cyclic-alias-safe-and-tparam-shadows-alias",
			"(type CycA CycB)\n(type CycB CycA)\n(type a (!vec i64))\n(def f-cyc ((x CycA))\n  (let* ((p (g1 x))\n         (q (g2 p)))\n    (g3 q)))\n(def (f-gen a) ((x a)) -> a\n  (let* ((p (g1 x))\n         (q (g2 p)))\n    (g3 q)))\n",
			"(type CycA CycB)\n(type CycB CycA)\n(type a (!vec i64))\n(def f-cyc ((x CycA))\n  (->> x\n    g1\n    g2\n    g3))\n(def (f-gen a) ((x a)) -> a\n  (->> x\n    g1\n    g2\n    g3))\n",
			all,
		),
		xafStUnchanged(
			"n09-no-fold-bar-quoted-str-sym-vs-str",
			"(def f ((c1 bool) (c2 bool))\n  (let ((|\"foo\"| 999))\n    (if c1\n      (if c2\n        42\n        |\"foo\"|)\n      \"foo\")))\n",
			all,
		),
		xafStUnchanged(
			"n09-no-fold-bar-num-sym-vs-num",
			"(def f ((c1 bool) (c2 bool))\n  (let ((|123| 999))\n    (if c1\n      (if c2\n        42\n        |123|)\n      123)))\n",
			all,
		),
		xafStUnchanged(
			"n09-no-fold-quoted-bar-str-and-bar-nil",
			"(def f (c1 c2)\n  (list\n    (if c1 (if c2 42 '|\"foo\"|) '\"foo\")\n    (if c1 (if c2 42 '|123|) '123)\n    (if c1 (if c2 42 |nil|) nil)))\n",
			all,
		),
		xafStUnchanged(
			"n09-no-fold-t2-macro-bar-str-vs-str",
			"(defmacro dup (x) `(list ,x ,x))\n(def f ()\n  (let ((|\"foo\"| 999))\n    (list \"foo\" |\"foo\"|)))\n",
			allFold,
		),
		xafStCase(
			"n09-fold-same-str-and-same-bar-sym-literals",
			"(def f (c1 c2)\n  (list\n    (if c1\n      (if c2\n        42\n        \"foo\")\n      \"foo\")\n    (if c1\n      (if c2\n        42\n        '|x|)\n      'x)\n    (if c1\n      (if c2\n        42\n        |t|)\n      t)))\n",
			"(def f (c1 c2)\n  (list\n    (if (and c1 c2)\n      42\n      \"foo\")\n    (if (and c1 c2)\n      42\n      'x)\n    (if (and c1 c2)\n      42\n      t)))\n",
			all,
		),
		alAnd(
			xafStUnchanged(
				"n09-nonliteral-bar-x-if-unchanged",
				"(def f (c1 c2 x)\n  (if c1\n    (if c2\n      42\n      |x|)\n    x))\n",
				all,
			),
			func() any {
				return func() any {
					ok, its, _tr := xafParseCst("\"foo\" |\"foo\"| |\"FOO\"| 123 |123| nil |nil| x |x|")
					a0 := xafItemNode(nth(0, its))
					a1 := xafItemNode(nth(1, its))
					a2 := xafItemNode(nth(2, its))
					a3 := xafItemNode(nth(3, its))
					a4 := xafItemNode(nth(4, its))
					a5 := xafItemNode(nth(5, its))
					a6 := xafItemNode(nth(6, its))
					a7 := xafItemNode(nth(7, its))
					a8 := xafItemNode(nth(8, its))
					chk := alAnd(
						ok,
						func() any {
							return alAnd(
								(!(alTruthy(xafNodeStructEq(a0, a1)))),
								func() any {
									return alAnd(
										xafNodeStructEq(a1, a2),
										func() any {
											return alAnd(
												(!(alTruthy(xafNodeStructEq(a3, a4)))),
												func() any {
													return alAnd((!(alTruthy(xafNodeStructEq(a5, a6)))), func() any { return xafNodeStructEq(a7, a8) })
												},
											)
										},
									)
								},
							)
						},
					)
					print(alCat(func() any { if alTruthy(chk) { return "  [PASS] " }; return "[FAIL] " }(), "n09-struct-eq-atom-kinds"))
					return chk
				}()
			},
		),
	)
}

// Self-test suite covering Wave-T7 typing & effect enhancements: typed `lambda` with `-> RetType`,
// typed `bind`/`mv-let`, effect-polymorphic `(def (f a !e) ... !e)`, `(? T)`, `(tuple ...)`, `(future T)`,
// `(values ...)`, and 3-arg `(fn ... eff)` across flattening, folding, and macro discovery.
// !caps: (!io !fs !exec)
func xafRunWaveT7SelfTests() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	dcfgLow := []any{true, "auto-mac-", 1, 15, nil}
	return xafAllPass(
		xafStUnchanged(
			"t7-typed-lambda-unchanged",
			"(def make-fn () -> (fn (i64 any) (? i64))\n  (lambda ((x i64) y) -> (? i64)\n    (if (null y) nil (+ x y))))\n",
			all,
		),
		xafStCase(
			"t7-typed-lambda-letstar-and-header",
			"(def mk ()\n  (lambda ((x i64) y) -> (tuple i64 str)\n    (let ((a (+ x 1)))\n      (let ((b (* a 2)))\n        #(b \"ok\")))))\n",
			"(def mk ()\n  (lambda ((x i64) y) -> (tuple i64 str)\n    (let* ((a (+ x 1))\n           (b (* a 2)))\n      #(b \"ok\"))))\n",
			all,
		),
		xafStCase(
			"t7-typed-lambda-shadowing-safe",
			"(def f (a b)\n  (list\n    (lambda ((t i64) (x str)) -> i64\n      (if a 1 (if b 2 t)))\n    (lambda ((x t)) -> i64\n      (if a 1 (if b 2 3)))))\n",
			"(def f (a b)\n  (list\n    (lambda ((t i64) (x str)) -> i64\n      (if a 1 (if b 2 t)))\n    (lambda ((x t)) -> i64\n      (cond\n        (a 1)\n        (b 2)\n        (t 3)))))\n",
			all,
		),
		xafStCase(
			"t7-typed-bind-and-mvlet-flatten",
			"(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"hi\")\n    (mv-let ((c (? i64)) d) (values a (len b))\n      (let ((x (+ c 1)))\n        (let ((y (+ x d)))\n          y)))))\n",
			"(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"hi\")\n    (mv-let ((c (? i64)) d) (values a (len b))\n      (let* ((x (+ c 1))\n             (y (+ x d)))\n        y))))\n",
			all,
		),
		xafStCase(
			"t7-typed-bind-shadowing-safe",
			"(def f (a b)\n  (list\n    (bind ((t i64) (x str)) (values 1 \"a\")\n      (if a 1 (if b 2 t)))\n    (bind ((x t) (y i64)) (values 1 2)\n      (if a 1 (if b 2 3)))))\n",
			"(def f (a b)\n  (list\n    (bind ((t i64) (x str)) (values 1 \"a\")\n      (if a 1 (if b 2 t)))\n    (bind ((x t) (y i64)) (values 1 2)\n      (cond\n        (a 1)\n        (b 2)\n        (t 3)))))\n",
			all,
		),
		xafStCase(
			"t7-effect-poly-def-and-3arg-fn",
			"(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n  (let ((x o))\n    (let ((y x))\n      (match y\n        (None None)\n        ((Some v) (Some (funcall f v)))))))\n\n(def (with-io a !e) ((f (fn (a) a (!io !e))) (g (fn () i64 ())) (x a)) -> a (!io !e)\n  (funcall f x))\n",
			"(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n  (let* ((x o)\n         (y x))\n    (match y\n      (None None)\n      ((Some v) (Some (funcall f v))))))\n\n(def (with-io a !e) ((f (fn (a) a (!io !e))) (g (fn () i64 ())) (x a)) -> a (!io !e)\n  (funcall f x))\n",
			all,
		),
		xafStUnchanged(
			"t7-new-types-no-false-fold",
			"(defmacro mk-tup (a b) `(tuple ,a ,b))\n(type MaybeInt (? i64))\n(type Triple (tuple i64 str bool))\n(type IntFut (future i64))\n(type AnyFut future)\n(type Cb (fn (i64) str !io))\n(type PureCb (fn () i64 ()))\n(type Ret (values i64 str))\n(def f ((x (? i64))) -> (tuple i64 str)\n  (funcall (lambda ((a (? i64))) -> (tuple i64 str) #(1 \"ok\")) x))\n",
			allFold,
		),
		func() any {
			sDisc := alCat("(def f ()\n", "  (list\n", "    (lambda ((a i64)) -> (tuple i64 str) #(a \"a\"))\n", "    (lambda ((b str)) -> (tuple i64 str) #(1 b))\n", "    (lambda ((c i64) (d str)) -> (tuple i64 str) #(c d))\n", "    (lambda () -> (tuple i64 str) #(0 \"\"))))\n")
			ok, out, top := xafDiscoverSources([]any{alCons("t7.aln", sDisc)}, dcfgLow)
			if (alTruthy(ok) && (top == nil)) {
				print("  [PASS] t7-typed-lambda-skip-discover")
				return true
			} else {
				print(alCat("[FAIL] t7-typed-lambda-skip-discover:\n", out))
				return nil
			}
		}(),
		xafStCase(
			"t7-ext-import-new-types-thread",
			"(import ext)\n(def step1 ((x (? i64))) -> (? i64) x)\n(def step2 ((x (? i64))) -> (? i64) x)\n(def step3 ((x (? i64))) -> (? i64) x)\n(def f ((x (? i64)) (y (tuple i64 str)) (z (future i64))) -> (? i64)\n  (let* ((a (step1 x))\n         (b (step2 a)))\n    (step3 b)))\n",
			"(import ext)\n(def step1 ((x (? i64))) -> (? i64) x)\n(def step2 ((x (? i64))) -> (? i64) x)\n(def step3 ((x (? i64))) -> (? i64) x)\n(def f ((x (? i64)) (y (tuple i64 str)) (z (future i64))) -> (? i64)\n  (->> x\n    step1\n    step2\n    step3))\n",
			all,
		),
		xafStCase(
			"t7-typed-lambda-and-bind-thread",
			"(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"ok\")\n    (funcall\n      (lambda ((x i64) y) -> i64\n        (let* ((p (g1 x))\n               (q (g2 p)))\n          (g3 q)))\n      a\n      b)))\n",
			"(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"ok\")\n    (funcall\n      (lambda ((x i64) y) -> i64\n        (->> x\n          g1\n          g2\n          g3))\n      a\n      b)))\n",
			all,
		),
		xafStUnchanged(
			"t7-t2-reject-unquote-in-lambda-ret-type",
			"(defmacro m-splice (k) `(lambda (x) -> (tuple ,@k) (+ x ,k)))\n(def f () (lambda (x) -> (tuple ,@k) (+ x 10)))\n",
			allFold,
		),
		xafStUnchanged(
			"w8-fmt1-lambda-ret-mod-local-struct-no-fold",
			"(module m\n  (export run)\n  (struct Box (v str))\n  (defmacro mk (a b)\n    `(lambda (x#) -> Box (if (> x# 0) ,a ,b)))\n  (def (run Box) ((p Box) (q Box)) -> Box\n    (funcall (lambda (x) -> Box (if (> x 0) p q)) 1)))\n",
			allFold,
		),
		xafStUnchanged(
			"w8-fmt1-lambda-ret-compound-mod-local-no-fold",
			"(module m\n  (export run)\n  (struct Box (v str))\n  (defmacro mk (a b)\n    `(lambda (x#) -> (? (list Box)) (if (> x# 0) ,a ,b)))\n  (def (run Box) ((p (? (list Box))) (q (? (list Box)))) -> (? (list Box))\n    (funcall (lambda (x) -> (? (list Box)) (if (> x 0) p q)) 1)))\n",
			allFold,
		),
		xafStUnchanged(
			"w8-fmt2-type-alias-mod-local-no-fold",
			"(module m\n  (export run)\n  (type MyTy str)\n  (defmacro mk (b)\n    `(lambda ((x MyTy)) (if (null x) ,b x)))\n  (def (run MyTy) ((p MyTy) (q MyTy)) -> MyTy\n    (funcall (lambda ((x MyTy)) (if (null x) q x)) p)))\n",
			allFold,
		),
		xafStUnchanged(
			"w8-fmt2-generic-type-alias-mod-local-no-fold",
			"(module m\n  (export run)\n  (type (MyBox a) (list a))\n  (defmacro mk (b)\n    `(lambda ((x (MyBox i64))) (if (null x) ,b x)))\n  (def (run MyBox) ((p (MyBox i64)) (q (MyBox i64))) -> (MyBox i64)\n    (funcall (lambda ((x (MyBox i64))) (if (null x) q x)) p)))\n",
			allFold,
		),
		xafStUnchanged(
			"ffi-extern-c-export-c-cap-preserve",
			"(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> f64)\n(def my-norm ((x f64) (y f64)) -> f64 !ffi\n  (c-hypot x y))\n(def pure-add ((a i64) (b i64)) -> i64\n  (+ a b))\n(export-c \"exact_add\" pure-add ((a i64) (b i64)) -> i64)\n",
			allFold,
		),
		xafStUnchanged(
			"ffi-v2-c-fn-ffi-callback-preserve",
			"(extern-c c-apply \"c_apply\" ((f (c-fn ((a i64) (b i64)) -> i64)) (x i64)) -> i64)\n(def add2 ((a i64) (b i64)) -> i64\n  (+ a b))\n(def run ((x i64)) -> i64 !ffi\n  (let* ((cb (ffi-callback add2 ((a i64) (b i64)) -> i64))\n         (r (c-apply cb x)))\n    (c-apply (ffi-callback add2 ((a i64) (b i64)) -> i64) r)))\n",
			allFold,
		),
	)
}

// Pad a fixture by joining identical lines without hand-unrolling the concatenation.
// local
func xafStRepeat(n int64, line string, acc XafStrList) string {
	if (n <= 0) {
		return bytesConcat(acc)
	} else {
		return xafStRepeat(alWrap((n - 1)), line, alCons(line, acc))
	}
}

// Keep byte-exact fixture prefixes shared without using the formatter to build expected output.
// local
// !caps: !io
func xafStCaseWithPrefix(name string, prefix string, src string, expected string, flags []any) bool {
	return xafStCase(name, alCat(prefix, src), alCat(prefix, expected), flags)
}

// Both discovery modes must leave repeated type syntax out of their candidate sets.
// local
// !caps: !io
func xafStNoTypeCandidates(name string, path string, src string, low []any, ho []any) bool {
	inputs := []any{alCons(path, src)}
	ok1, out1, top1 := xafDiscoverSources(inputs, low)
	ok2, out2, top2 := xafDiscoverSources(inputs, ho)
	if (alTruthy(ok1) && (top1 == nil) && alTruthy(ok2) && (top2 == nil)) {
		print(alCat("  [PASS] ", name))
		return true
	} else {
		print(alCat("[FAIL] ", name, ":\n", out1, "\n", out2))
		return nil
	}
}

// Render a controlled three-step pipeline fixture independent of the formatter under test.
// Rows are (header input first-binding second-binding keep-first); `keep-first` is true for unpeeled inputs.
// macro
func xafStThreadTyping(name any, flags any, prelude any, defs ...any) any {
	steps := "(def step1 (x) x)\n(def step2 (x) x)\n(def step3 (x) x)\n"
	build := func(self any, rows any, src any, expected any) any {
		if (rows == nil) {
			return []any{src, expected}
		} else {
			row := alHead(rows)
			header := alHead(row)
			input := alHead(alTail(row))
			binders := alTail(alTail(row))
			b1 := alHead(binders)
			b2 := alHead(alTail(binders))
			keepFirst := alHead(alTail(alTail(binders)))
			before := alCat(header, "\n  (let* ((", b1, " (step1 ", input, ")) (", b2, " (step2 ", b1, "))) (step3 ", b2, ")))\n")
			after := alCat(header, "\n  (->> ", func() any { if alTruthy(keepFirst) { return alCat("(step1 ", input, ")") }; return alCat(input, "\n    step1") }(), "\n    step2\n    step3))\n")
			return self(self, alTail(rows), alCat(src, before), alCat(expected, after))
		}
	}
	parts := build(build, defs, "", "")
	return alQuasiquote(alList(alSym("xaf-st-case-with-prefix"), alUnquote(name), alList(alSym("cat"), alUnquote(prelude), alUnquote(steps)), alUnquote(alHead(parts)), alUnquote(alHead(alTail(parts))), alUnquote(flags)))
}

// Self-test suite covering Wave-T9A typing features: closed unions `(or ...)`, typed actors `(pid M)`,
// and typed `&rest` parameters across idempotent formatting, folding, discovery, and Tier-2 safety.
// !caps: (!io !fs !exec)
func xafRunWaveT9aSelfTests() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	foldDisc := []any{nil, nil, nil, nil, true, true}
	dcfgLow := []any{true, "auto-mac-", 1, 15, nil}
	dcfgHo := []any{true, "auto-mac-", 1, 15, true}
	return xafAllPass(
		xafStCmtOk(
			"t9a-idempotent-unions-pids-rest",
			alCat(";; Leading doc for union type\n", "(type IntOrStr (or i64 str))\n", "(type NestedUnion (or i64 ; int arm\n", "                      (or str bool) ; nested arm\n", "                      (pid (or i64 str))))\n", "(type ComplexU (list (map str (? (fn ((pid (or i64 str))) (or bool str))))))\n", "(def tell ((p (pid i64)) (n i64)) -> bool !actors\n", "  (pidp p))\n", "(def sum-all\n", "  ((a i64) ; first param\n", "   ;; rest marker\n", "   &rest ; eol on rest\n", "   (xs (list (or i64 (or str bool))))) ; eol on rest param\n", "  ;; lead before arrow\n", "  -> (or i64\n", "         (or str (pid (or i64 bool))))\n", "  (let ((x a))\n", "    (let ((y (len xs)))\n", "      (or x (or y 0)))))\n", "(def- priv-rest ((x (or i64 str)) &rest (xs (list (pid (or i64 str))))) -> (pid (or i64 str))\n", "  (car xs))\n", "(defun old-rest ((a i64) &rest (xs (list i64))) -> i64\n", "  (let ((s a)) (let ((n (len xs))) (+ s n))))\n", "(defun-local old-local ((p (pid (or i64 str))) &rest (rs (list (or i64 str)))) -> (or i64 str)\n", "  (funcall (lambda ((k (or i64 (or str bool))) &rest (ys (list i64))) -> (or i64 str)\n", "             (or k (or (car ys) 0)))\n", "    (car rs)))\n", "(defmacro with-rest (a &rest body)\n", "  `(let ((x# ,a)) ,@body))\n"),
			all,
		),
		xafStCase(
			"t9a-or-type-preserved-vs-value-flattened",
			alCat("(type NestedU (or i64 (or str bool)))\n", "(struct Box (v (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n", "(data Msg (Ping (v (or i64 (or str bool)))))\n", "(def f ((x (or i64 (or str bool))) &rest (xs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n", "  (let (((y (or i64 (or str bool))) (or x (or 1 2))))\n", "    (par-let (((z (or i64 (or str bool))) (or y (or 3 4))))\n", "      (bind ((w (or i64 (or str bool))) (p (pid (or i64 (or str bool))))) (values z (self))\n", "        (funcall\n", "          (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n", "            (or k (or w (car rs))))\n", "          w)))))\n"),
			alCat("(type NestedU (or i64 (or str bool)))\n", "(struct Box (v (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n", "(data Msg (Ping (v (or i64 (or str bool)))))\n", "(def f ((x (or i64 (or str bool))) &rest (xs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n", "  (let (((y (or i64 (or str bool))) (or x 1 2)))\n", "    (par-let (((z (or i64 (or str bool))) (or y 3 4)))\n", "      (bind ((w (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n", "        (values z (self))\n", "        (funcall\n", "          (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n", "            (or k w (car rs)))\n", "          w)))))\n"),
			all,
		),
		xafStCaseWithPrefix(
			"t9a-no-false-fold-macros",
			alCat("(defmacro wrap-or (x) `(or ,x str bool))\n", "(defmacro wrap-pid (m) `(pid (or ,m str)))\n", "(defmacro wrap-list (ty) `(list (or ,ty str)))\n", "(type U1 (or i64 str bool))\n", "(type P1 (pid (or i64 str)))\n", "(type L1 (list (or i64 str)))\n", "(def f ((x (or i64 str bool)) (p (pid (or i64 str))) &rest (xs (list (or i64 str)))) -> (or i64 str bool)\n", "  (let (((y (or i64 str bool)) x))\n", "    (bind ((z (or i64 str bool)) (q (pid (or i64 str)))) (values y p)\n", "      (funcall\n", "        (lambda ((k (or i64 str bool)) &rest (rs (list (or i64 str)))) -> (pid (or i64 str))\n"),
			"          (or k str bool))\n        z))))\n",
			"          (wrap-or k))\n        z))))\n",
			allFold,
		),
		xafStUnchanged(
			"t9a-no-false-fold-discovered",
			alCat("(defmacro wrap-or (x) `(or ,x (or str bool)))\n", "(defmacro wrap-pid (m) `(pid (or ,m str)))\n", "(defmacro wrap-list (ty) `(list (or ,ty str)))\n", "(type U1 (or i64 (or str bool)))\n", "(type P1 (pid (or i64 str)))\n", "(def f ((x (or i64 (or str bool))) (p (pid (or i64 str))) &rest (xs (list (or i64 str)))) -> (or i64 (or str bool))\n", "  (let (((y (or i64 (or str bool))) x))\n", "    (bind ((z (or i64 (or str bool))) (q (pid (or i64 str)))) (values y p)\n", "      (funcall\n", "        (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 str)))) -> (pid (or i64 str))\n", "          q)\n", "        z))))\n"),
			foldDisc,
		),
		func() any {
			sDisc := alCat("(type U1 (or i64 (or str (pid (or bool i64)))))\n", "(type U2 (or i64 (or str (pid (or bool i64)))))\n", "(type U3 (or i64 (or str (pid (or bool i64)))))\n", "(type U4 (or i64 (or str (pid (or bool i64)))))\n", "(def f1 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n", "(def f2 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n", "(def f3 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n", "(def f4 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n", "(def g (p)\n", "  (list\n", "    (lambda ((a (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) a)\n", "    (lambda ((b (or i64 (or str (pid bool)))) &rest (ys (list (or i64 str)))) -> (or i64 (pid str)) b)\n", "    (lambda ((c (or i64 (or str (pid bool)))) &rest (zs (list (or i64 str)))) -> (or i64 (pid str)) c)\n", "    (lambda ((d (or i64 (or str (pid bool)))) &rest (ws (list (or i64 str)))) -> (or i64 (pid str)) d)\n", "    (let (((a (or i64 (or str (pid bool)))) 1)) a)\n", "    (let (((b (or i64 (or str (pid bool)))) 2)) b)\n", "    (let (((c (or i64 (or str (pid bool)))) 3)) c)\n", "    (let (((d (or i64 (or str (pid bool)))) 4)) d)\n", "    (par-let (((x (or i64 str)) 1) ((y (pid i64)) 2)) (+ x 10))\n", "    (par-let (((x (or i64 bool)) 1) ((y (pid i64)) 2)) (+ x 10))\n", "    (par-let (((x (or i64 f64)) 1) ((y (pid i64)) 2)) (+ x 10))\n", "    (par-let (((x (or i64 sym)) 1) ((y (pid i64)) 2)) (+ x 10))\n", "    (bind ((a (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 1 p) a)\n", "    (bind ((b (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 2 p) b)\n", "    (bind ((c (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 3 p) c)\n", "    (bind ((d (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 4 p) d)))\n")
			return xafStNoTypeCandidates("t9a-no-false-discover-macros-and-ho", "t9a.aln", sDisc, dcfgLow, dcfgHo)
		}(),
		xafStUnchanged(
			"t9a-t2-reject-unquoted-and-modlocal-types",
			alCat("(module m\n", "  (export run)\n", "  (type MyTy str)\n", "  (defmacro m-unq-param (ty v) `(lambda ((x (or i64 ,ty))) (+ (+ x 1) (+ ,v 2))))\n", "  (defmacro m-unq-let (ty v) `(let (((x (or i64 ,ty)) ,v)) (+ (+ x 1) 2)))\n", "  (defmacro m-unq-rest (ty v) `(lambda ((a i64) &rest (xs (list ,ty))) (+ (+ a (len xs)) (+ ,v 2))))\n", "  (defmacro m-unq-ret-or (ty v) `(lambda (x) -> (or i64 ,ty) (+ (+ x 1) (+ ,v 2))))\n", "  (defmacro m-unq-ret-pid (ty v) `(lambda (x) -> (pid ,ty) (+ (+ x 1) (+ ,v 2))))\n", "  (defmacro m-mod-or (v) `(lambda ((x (or MyTy i64))) (+ (+ x 1) (+ ,v 2))))\n", "  (defmacro m-mod-pid (v) `(lambda ((p (pid MyTy))) (+ (+ (pidp p) 1) (+ ,v 2))))\n", "  (defmacro m-mod-rest (v) `(lambda ((a i64) &rest (xs (list MyTy))) (+ (+ a (len xs)) (+ ,v 2))))\n", "  (def (run MyTy) ((p MyTy)) -> i64\n", "    (list\n", "      (lambda ((x (or i64 MyTy))) (+ (+ x 1) (+ 9 2)))\n", "      (let (((x (or i64 MyTy)) 10)) (+ (+ x 1) 2))\n", "      (lambda ((a i64) &rest (xs (list MyTy))) (+ (+ a (len xs)) (+ 9 2)))\n", "      (lambda (x) -> (or i64 MyTy) (+ (+ x 1) (+ 9 2)))\n", "      (lambda (x) -> (pid MyTy) (+ (+ x 1) (+ 9 2)))\n", "      (lambda ((x (or MyTy i64))) (+ (+ x 1) (+ 9 2)))\n", "      (lambda ((p (pid MyTy))) (+ (+ (pidp p) 1) (+ 9 2))))))\n"),
			allFold,
		),
		xafStUnchanged(
			"t9a-t2-reject-invalid-rest-positions",
			alCat("(defmacro m-bind-rest (v) `(bind ((a i64) &rest (xs (list i64))) (values 1 2) (+ (+ a (len xs)) (+ ,v 2))))\n", "(defmacro m-bad-rest-pos (v) `(lambda (&rest (xs (list i64)) (a i64)) (+ (+ a (len xs)) (+ ,v 2))))\n", "(defmacro m-dangling-rest (v) `(lambda ((a i64) &rest) (+ (+ a 1) (+ ,v 2))))\n", "(defmacro m-unq-match-rest (r v) `(lambda ((a i64) ,r) (+ (+ a 1) (+ ,v 2))))\n", "(def f ()\n", "  (list\n", "    (bind ((a i64) &rest (xs (list i64))) (values 1 2) (+ (+ a (len xs)) (+ 9 2)))\n", "    (lambda (&rest (xs (list i64)) (a i64)) (+ (+ a (len xs)) (+ 9 2)))\n", "    (lambda ((a i64) &rest) (+ (+ a 1) (+ 9 2)))\n", "    (lambda ((a i64) &rest) (+ (+ a 1) (+ 8 2)))))\n"),
			allFold,
		),
		xafStCase(
			"t9a-t2-allow-valid-static-union-pid-rest",
			alCat("(defmacro mk-or (v) `(lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ ,v 2))))\n", "(defmacro mk-pid (v) `(lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p ,v)))\n", "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n", "(def f (or pid q)\n", "  (list\n", "    (lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ 9 2)))\n", "    (lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p q))\n", "    (lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ 9 2)))))\n"),
			alCat("(defmacro mk-or (v) `(lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ ,v 2))))\n", "(defmacro mk-pid (v) `(lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p ,v)))\n", "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n", "(def f (or pid q)\n", "  (list (mk-or 9) (mk-pid q) (mk-rest 9)))\n"),
			allFold,
		),
		xafStThreadTyping(
			"t9a-ext-import-union-pid-rest-thread",
			all,
			"(import ext)\n(type (OrStr a) (or a str))\n",
			("(def f-or ((x (or i64 str))) -> (or i64 str)")("x", "a", "b", nil),
			("(def f-or-ext ((x (or ExtU str))) -> (or ExtU str)")("x", "a", "b", true),
			("(def f-or-alias-ext ((x (OrStr ExtU))) -> (OrStr ExtU)")("x", "a", "b", true),
			("(def f-or-uniq ((x (or (!vec i64) str))) -> (or (!vec i64) str)")("x", "a", "b", true),
			("(def f-pid ((p (pid i64))) -> (pid i64)")("p", "a", "b", nil),
			("(def f-rest ((a i64) &rest (xs (list i64))) -> (list i64)")("xs", "p", "q", nil),
		),
		xafStUnchanged(
			"t9a-typed-rest-shadowing-safe",
			alCat("(def f-t ((a i64) &rest (t (list i64))) -> i64\n", "  (if (= a 1) 10 (if (= a 2) 20 (len t))))\n", "(def f-or ((a i64) &rest (or (list i64))) -> i64\n", "  (or a (or 1 2)))\n", "(def f-lam (a b)\n", "  (lambda ((x i64) &rest (t (list i64))) -> i64\n", "    (if a 1 (if b 2 (len t)))))\n"),
			all,
		),
	)
}

// Self-test suite covering Wave-T9B typing features: effect-parameterized `struct`/`data`/`type`
// headers and their `!io` applications, plus length-indexed vectors `(vec T N)` and
// `(f64-vec N)`..`(u8-vec N)`, across idempotent formatting, folding, discovery, and Tier-2 safety.
// !caps: (!io !fs !exec)
func xafRunWaveT9bSelfTests() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	foldDisc := []any{nil, nil, nil, nil, true, true}
	dcfgLow := []any{true, "auto-mac-", 1, 15, nil}
	dcfgHo := []any{true, "auto-mac-", 1, 15, true}
	return xafAllPass(
		xafStCmtOk(
			"t9b-idempotent-effect-params-sized-vecs",
			alCat(";; Effect-parameterized router and its length-indexed buffers.\n", "(struct (Router !e) (id i64)) ; eol on struct\n", "(struct (Route v w !e) ; eol on generic header\n", "  (k v)\n", "  (val w))\n", "(data (Res a !e) (Ok (v a)) (Err (m str)))\n", "(type (RouteOf a !e) (Route a i64 !e))\n", "(type RouterIo (Router !io))\n", "(type Cells (f64-vec 4)) ; four doubles\n", ";; grid of pairs\n", "(type Grid (vec (vec i64 2) 3))\n", "(type Mask (u8-vec 8))\n", "(type Counts (i64-vec 5))\n", "(type Mixf (f32-vec 6))\n", "(type Idx (i32-vec 7))\n", "(struct Board\n", "  ;; lead on field\n", "  (cells (f64-vec 4))\n", "  (tags (vec str 3))) ; eol on last field\n", "(def t9b-sum\n", "  ((b Board) ; the board\n", "   (r (Router !io))\n", "   &rest ; eol on rest\n", "   (cs (list (f64-vec 4)))) ; eol on rest param\n", "  ;; lead before arrow\n", "  -> (vec str 3)\n", "  (let (((xs (vec str 3)) (Board-tags b)))\n", "    xs))\n", "(defmacro with-cells (b &rest body)\n", "  `(let (((cs (f64-vec 4)) (Board-cells ,b))) ,@body))\n"),
			all,
		),
		xafStCase(
			"t9b-sized-vec-types-preserved-vs-values-flattened",
			alCat("(struct (Router !e) (id i64))\n", "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n", "(def f ((b Board) (r (Router !io)) (g (vec (vec i64 2) 3))) -> i64\n", "  (let (((cs (f64-vec 4)) (Board-cells b)))\n", "    (let (((n (i64-vec 5)) (make-counts cs)))\n", "      (or (len n) (or (len g) 0)))))\n"),
			alCat("(struct (Router !e) (id i64))\n", "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n", "(def f ((b Board) (r (Router !io)) (g (vec (vec i64 2) 3))) -> i64\n", "  (let* (((cs (f64-vec 4)) (Board-cells b))\n", "         ((n (i64-vec 5)) (make-counts cs)))\n", "    (or (len n) (len g) 0)))\n"),
			all,
		),
		xafStCase(
			"t9b-no-false-fold-macros",
			alCat("(defmacro wrap-cells (x) `(vec ,x 3))\n", "(defmacro mk-sized (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n", "(type Cells (f64-vec 4))\n", "(type Tags (vec str 3))\n", "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n", "  (let (((a (f64-vec 4)) cs))\n", "    (bind ((b (f64-vec 4)) (q (vec str 3))) (values a ts)\n", "      (funcall\n", "        (lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ 9 2)))\n", "        b))))\n"),
			alCat("(defmacro wrap-cells (x) `(vec ,x 3))\n", "(defmacro mk-sized (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n", "(type Cells (f64-vec 4))\n", "(type Tags (vec str 3))\n", "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n", "  (let (((a (f64-vec 4)) cs))\n", "    (bind ((b (f64-vec 4)) (q (vec str 3))) (values a ts)\n", "      (funcall (mk-sized 9) b))))\n"),
			allFold,
		),
		xafStUnchanged(
			"t9b-no-false-fold-discovered",
			alCat("(defmacro wrap-cells (x) `(vec ,x 3))\n", "(defmacro wrap-f64 (n) `(f64-vec ,n))\n", "(defmacro wrap-eff (e) `(Router ,e))\n", "(struct (Router !e) (id i64))\n", "(type Cells (f64-vec 4))\n", "(type Tags (vec str 3))\n", "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n", "  (let (((a (f64-vec 4)) cs))\n", "    (+ (len a) (len ts))))\n"),
			foldDisc,
		),
		func() any {
			sDisc := alCat("(struct (Router !e) (id i64))\n", "(type (RouteOf a !e) (Route a i64 !e))\n", "(type U1 (vec (f64-vec 4) 3))\n", "(type U2 (vec (f64-vec 4) 3))\n", "(type U3 (vec (f64-vec 4) 3))\n", "(type U4 (vec (f64-vec 4) 3))\n", "(def f1 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n", "(def f2 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n", "(def f3 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n", "(def f4 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n", "(def g (p)\n", "  (list\n", "    (lambda ((a (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at a 0))\n", "    (lambda ((b (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at b 0))\n", "    (lambda ((c (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at c 0))\n", "    (lambda ((d (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at d 0))))\n")
			return xafStNoTypeCandidates("t9b-no-false-discover-macros-and-ho", "t9b.aln", sDisc, dcfgLow, dcfgHo)
		}(),
		xafStCaseWithPrefix(
			"t9b-t2-allow-valid-static-sized-vec-effect-arg",
			alCat("(struct (Router !e) (id i64))\n", "(struct Board (cells (f64-vec 4)))\n", "(defmacro mk-cells (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n", "(defmacro mk-tags (v) `(lambda ((ts (vec str 3))) -> (vec str 3) (if (len ts) ts ,v)))\n", "(defmacro mk-grid (v) `(lambda ((g (vec (vec i64 2) 3))) -> i64 (+ (len g) (+ ,v 2))))\n", "(defmacro mk-let (v) `(let (((cs (f64-vec 4)) (Board-cells ,v))) (len cs)))\n", "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list (u8-vec 8)))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n", "(defmacro mk-eff (v) `(lambda ((r (Router !io))) -> (Router !io) (if ,v r r)))\n", "(defmacro mk-evar (v) `(lambda ((r (Router !e))) -> i64 (+ (Router-id r) (+ ,v 2))))\n", "(def f (b q)\n"),
			alCat("  (list\n", "    (lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ 9 2)))\n", "    (lambda ((ts (vec str 3))) -> (vec str 3) (if (len ts) ts q))\n", "    (lambda ((g (vec (vec i64 2) 3))) -> i64 (+ (len g) (+ 9 2)))\n", "    (let (((cs (f64-vec 4)) (Board-cells b))) (len cs))\n", "    (lambda ((a i64) &rest (xs (list (u8-vec 8)))) -> i64 (+ (+ a (len xs)) (+ 9 2)))\n", "    (lambda ((r (Router !io))) -> (Router !io) (if q r r))\n", "    (lambda ((r (Router !e))) -> i64 (+ (Router-id r) (+ 9 2)))))\n"),
			alCat("  (list (mk-cells 9)\n", "    (mk-tags q)\n", "    (mk-grid 9)\n", "    (mk-let b)\n", "    (mk-rest 9)\n", "    (mk-eff q)\n", "    (mk-evar 9)))\n"),
			allFold,
		),
		xafStUnchanged(
			"t9b-t2-reject-unquoted-length-and-modlocal",
			alCat("(module m\n", "  (export run)\n", "  (type MyTy str)\n", "  (defmacro m-unq-len (n v) `(lambda ((xs (vec i64 ,n))) (+ (+ (len xs) 1) (+ ,v 2))))\n", "  (defmacro m-unq-elem (ty v) `(lambda ((xs (vec ,ty 3))) (+ (+ (len xs) 1) (+ ,v 2))))\n", "  (defmacro m-mod-vec (v) `(lambda ((xs (vec MyTy 3))) (+ (+ (len xs) 1) (+ ,v 2))))\n", "  (defmacro m-mod-cells (v) `(let (((cs (f64-vec 4)) (make-cells MyTy))) (+ (len cs) (+ ,v 2))))\n", "  (def (run MyTy) ((p MyTy)) -> i64\n", "    (list\n", "      (lambda ((xs (vec i64 3))) (+ (+ (len xs) 1) (+ 9 2)))\n", "      (lambda ((xs (vec MyTy 3))) (+ (+ (len xs) 1) (+ 9 2)))\n", "      (let (((cs (f64-vec 4)) (make-cells MyTy))) (+ (len cs) (+ 9 2))))))\n"),
			allFold,
		),
		xafStThreadTyping(
			"t9b-effect-var-arg-not-unique-thread",
			all,
			alCat("(struct (Router !e) (id i64))\n", "(type (RouteOf a !e) (Route a i64 !e))\n", "(struct (Route v w !e) (k v) (val w))\n"),
			("(def f-cells ((c (f64-vec 4))) -> (f64-vec 4)")("c", "a", "b", nil),
			("(def f-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3)")("g", "a", "b", nil),
			("(def f-router ((r (Router !io))) -> (Router !io)")("r", "a", "b", nil),
			("(def f-alias ((r (RouteOf str !io))) -> (RouteOf str !io)")("r", "a", "b", nil),
			("(def f-uniq ((v (!vec i64))) -> (!vec i64)")("v", "a", "b", true),
		),
	)
}

// Wave T9C self-tests: `trait`/`impl` declarations and constrained generic headers stay byte-exact,
// lay out one member per line when rebuilt, and are never folded or discovered as macro call sites.
// !caps: (!io !fs !exec)
func xafRunWaveT9cSelfTests() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	foldDisc := []any{nil, nil, nil, nil, true, true}
	dcfgLow := []any{true, "auto-mac-", 1, 15, nil}
	dcfgHo := []any{true, "auto-mac-", 1, 15, true}
	sCanon := alCat(";; Total ordering over one type.\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "\n", ";; Machine integers order by value.\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64\n", "    (cond\n", "      ((fx< x y) -1)\n", "      ((fx> x y) 1)\n", "      (t 0)))\n", "  (def- eqv ((x i64) (y i64)) -> bool (fx= x y)))\n", "\n", ";; Pick the larger of two ordered values, tagging the comparison.\n", "(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n", "  (if (fx> (cmp x y) 0) x y))\n", "\n", ";; Equality over one constrained type variable.\n", "(def (same (a Eq)) ((x a) (y a)) -> bool\n", "  (eqv x y))\n")
	sMessyImpl := alCat("(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "\n", "(impl (Ord i64)\n", "       (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n", "    (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n")
	sMessyImplOut := alCat("(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64\n", "    (cond\n", "      ((fx< x y) -1)\n", "      ((fx> x y) 1)\n", "      (t 0)))\n", "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n")
	sTraitImplMacros := alCat("(defmacro cmp-sig (r)\n", "  `(cmp ((x a) (y a)) -> ,r))\n", "(defmacro ord-of (k)\n", "  `(Ord (map ,k i64)))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "(impl (Ord (map str i64))\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(def mirror (f)\n", "  (list (f (cmp ((x a) (y a)) -> i64)) (f (Ord (map str i64)))))\n")
	sTraitImplMacrosOut := alCat("(defmacro cmp-sig (r)\n", "  `(cmp ((x a) (y a)) -> ,r))\n", "(defmacro ord-of (k)\n", "  `(Ord (map ,k i64)))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "(impl (Ord (map str i64))\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(def mirror (f)\n", "  (list (f (cmp-sig i64)) (f (ord-of str))))\n")
	sDiscTrait := alCat("(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "(trait (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "(impl (Ord i64)\n", "  (def c1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n", "  (def c2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n")
	sDiscDef := alCat("(def c1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n", "(def c2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n")
	return xafAllPass(
		xafStUnchanged("t9c-trait-impl-constrained-headers-stable", sCanon, all),
		xafStUnchanged("t9c-trait-impl-constrained-headers-stable-fold", sCanon, allFold),
		xafStCase("t9c-impl-members-reindent-one-per-line", sMessyImpl, sMessyImplOut, all),
		xafStCase(
			"t9c-trait-member-never-collapsed-inline",
			"(trait (Sh a) (def shw ((x a)) -> str (let ((p (pre x))) (let ((q (post p))) (str q)))))\n",
			alCat("(trait (Sh a)\n", "  (def shw ((x a)) -> str\n", "    (->> x\n", "      pre\n", "      post\n", "      str)))\n"),
			all,
		),
		xafStCase(
			"t9c-long-trait-impl-header-stays-on-head-line",
			alCat("(impl (Ordering (map str (vec (pair i64 i64) 32)) (list str) i64 bool f64)\n", "       (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0))))\n", "(trait (Ordering (vvvvvvvvvvvvvvvvvvvvvvvvvvvv a) (wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww b) c)\n", "    (def cmp ((x a) (y b)) -> i64 (let ((p (pre x))) (let ((q (post p))) (fin q)))))\n"),
			alCat("(impl (Ordering (map str (vec (pair i64 i64) 32)) (list str) i64 bool f64)\n", "  (def cmp ((x i64) (y i64)) -> i64\n", "    (cond\n", "      ((fx< x y) -1)\n", "      ((fx> x y) 1)\n", "      (t 0))))\n", "(trait (Ordering (vvvvvvvvvvvvvvvvvvvvvvvvvvvv a) (wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww b) c)\n", "  (def cmp ((x a) (y b)) -> i64\n", "    (->> x\n", "      pre\n", "      post\n", "      fin)))\n"),
			all,
		),
		xafStCase(
			"t9c-constrained-header-kept-on-def-line",
			alCat("(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n", "  (let ((c (cmp x y)))\n", "    (let ((d (sign c)))\n", "      (if (fx> d 0) x y))))\n", "(def (same (a Eq)) ((x a) (y a)) -> bool\n", "  (let ((u (norm x)))\n", "    (let ((v (norm y)))\n", "      (eqv u v))))\n"),
			alCat("(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n", "  (let* ((c (cmp x y))\n", "         (d (sign c)))\n", "    (if (fx> d 0) x y)))\n", "(def (same (a Eq)) ((x a) (y a)) -> bool\n", "  (let* ((u (norm x))\n", "         (v (norm y)))\n", "    (eqv u v)))\n"),
			all,
		),
		func() any {
			okf1, chgf1, outf1 := xafFormatSource(sMessyImpl, all)
			okf2, chgf2, outf2 := xafFormatSource(outf1, all)
			okf3, chgf3, outf3 := xafFormatSource(outf2, all)
			if (alTruthy(okf1) &&
				alTruthy(okf2) &&
				alTruthy(okf3) &&
				(!(alEqual(outf1, sMessyImpl))) &&
				alEqual(outf2, outf1) &&
				alEqual(outf3, outf1)) {
				print("  [PASS] t9c-format-twice-equals-once")
				return true
			} else {
				print(alCat("[FAIL] t9c-format-twice-equals-once:\n", outf1, "\n--\n", outf2))
				return nil
			}
		}(),
		xafStCase("t9c-no-false-fold-macros-trait-impl", sTraitImplMacros, sTraitImplMacrosOut, allFold),
		xafStCase(
			"t9c-no-false-fold-discovered-trait-impl",
			sTraitImplMacros,
			sTraitImplMacrosOut,
			foldDisc,
		),
		xafStUnchanged(
			"t9c-no-fold-whole-trait-impl-form",
			alCat("(defmacro mk-impl (b)\n", "  `(impl (Ord i64)\n", "     (def cmp ((x i64) (y i64)) -> i64 ,b)))\n", "(defmacro mk-trait (nm)\n", "  `(trait (,nm a)\n", "     (cmp ((x a) (y a)) -> i64)\n", "     (eqv ((x a) (y a)) -> bool)))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n"),
			allFold,
		),
		xafStCase(
			"t9c-tier2-still-folds-impl-member-body",
			alCat("(defmacro inc1 (x)\n", "  `(+ (* ,x 2) 1))\n", "(def top-use ((n i64)) -> i64\n", "  (+ (* n 2) 1))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64\n", "    (+ (* x 2) 1)))\n"),
			alCat("(defmacro inc1 (x)\n", "  `(+ (* ,x 2) 1))\n", "(def top-use ((n i64)) -> i64\n", "  (inc1 n))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64\n", "    (inc1 x)))\n"),
			allFold,
		),
		func() any {
			okd1, outd1, topd1 := xafDiscoverSources([]any{alCons("t9c-trait.aln", sDiscTrait)}, dcfgLow)
			okd2, outd2, topd2 := xafDiscoverSources([]any{alCons("t9c-trait.aln", sDiscTrait)}, dcfgHo)
			okd3, outd3, topd3 := xafDiscoverSources([]any{alCons("t9c-def.aln", sDiscDef)}, dcfgLow)
			if (alTruthy(okd1) &&
				(topd1 == nil) &&
				alTruthy(okd2) &&
				(topd2 == nil) &&
				alTruthy(okd3) &&
				(xafListLen(topd3) == 1)) {
				print("  [PASS] t9c-no-false-discover-macros-and-ho")
				return true
			} else {
				print(alCat("[FAIL] t9c-no-false-discover-macros-and-ho:\n", outd1, "\n", outd2, "\n", outd3))
				return nil
			}
		}(),
		xafStThreadTyping(
			"t9c-constrained-tparam-is-not-unique",
			all,
			"(import other/mod)\n",
			("(def (f-plain a) ((c a)) -> a")("c", "p", "q", nil),
			("(def (f-constrained (a Ord Eq) !e) ((c a)) -> a !e")("c", "p", "q", nil),
		),
		xafStCase(
			"t9c-no-fold-t1-shadowed-by-trait-method",
			alCat("(import macros)\n", "(trait (Guard a) (when ((x a)) -> a))\n", "(impl (Guard i64) (def when ((x i64)) -> i64 x))\n", "(def (use-it (a Guard)) ((x a)) -> a\n", "  (if (fx> 1 0) (when x) nil))\n", "(def (other (a Guard)) ((x a)) -> a\n", "  (let ((v (lookup x)))\n", "    (if v (+ v 1) 0)))\n"),
			alCat("(import macros)\n", "(trait (Guard a) (when ((x a)) -> a))\n", "(impl (Guard i64) (def when ((x i64)) -> i64 x))\n", "(def (use-it (a Guard)) ((x a)) -> a\n", "  (if (fx> 1 0) (when x) nil))\n", "(def (other (a Guard)) ((x a)) -> a\n", "  (if-let (v (lookup x))\n", "    (+ v 1)\n", "    0))\n"),
			allFold,
		),
		xafStCase(
			"t9c-fold-t1-when-no-trait-shadow",
			alCat("(import macros)\n", "(trait (Guard a) (grd ((x a)) -> a))\n", "(impl (Guard i64) (def grd ((x i64)) -> i64 x))\n", "(def (use-it (a Guard)) ((x a)) -> a\n", "  (if (fx> 1 0) (grd x) nil))\n"),
			alCat("(import macros)\n", "(trait (Guard a) (grd ((x a)) -> a))\n", "(impl (Guard i64) (def grd ((x i64)) -> i64 x))\n", "(def (use-it (a Guard)) ((x a)) -> a\n", "  (when (fx> 1 0) (grd x)))\n"),
			allFold,
		),
		xafStCaseWithPrefix(
			"t9c-no-fold-t2-macro-shadowed-by-impl-method",
			alCat("(defmacro cmp (x y)\n", "  `(+ (* ,x 2) ,y))\n", "(defmacro inc1 (x)\n", "  `(+ (* ,x 3) 1))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(def (use-it (a Ord)) ((x i64) (y i64)) -> i64\n"),
			"  (list (+ (* x 2) y) (+ (* y 3) 1)))\n",
			"  (list (+ (* x 2) y) (inc1 y)))\n",
			allFold,
		),
		xafStUnchanged(
			"t9c-no-fold-t2-shadowed-by-module-trait-method",
			alCat("(defmacro cmp (x y)\n", "  `(+ (* ,x 2) ,y))\n", "(module m\n", "  (trait (Ord a)\n", "    (cmp ((x a) (y a)) -> i64))\n", "  (def use-m ((x i64) (y i64)) -> i64\n", "    (+ (* x 2) y)))\n", "(def use-top ((x i64) (y i64)) -> i64\n", "  (+ (* x 2) y))\n"),
			allFold,
		),
		xafStCase(
			"t9c-lexically-bound-trait-impl-names-still-formatted",
			alCat("(def uses-trait-var () -> i64\n", "  (let ((trait (lambda (x y) (fx+ x y)))\n", "        (impl (lambda (x y) (fx* x y))))\n", "    (let ((a (trait 1 (if (fx> 2 1) 3 (if (fx> 1 0) 4 5)))))\n", "      (impl a 2))))\n"),
			alCat("(def uses-trait-var () -> i64\n", "  (let* ((trait (lambda (x y) (fx+ x y)))\n", "         (impl (lambda (x y) (fx* x y)))\n", "         (a\n", "           (trait 1\n", "             (cond\n", "               ((fx> 2 1) 3)\n", "               ((fx> 1 0) 4)\n", "               (t 5)))))\n", "    (impl a 2)))\n"),
			all,
		),
		xafStCase(
			"t9c-impl-member-spellings-and-rest-params",
			alCat("(impl (Ex i64)\n", "  (def m1 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n", "  (def- m2 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n", "  (defun m3 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n", "  (defun-local m4 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n", "  (def m5 args (let ((p (f1 args))) (let ((q (f2 p))) (f3 q)))))\n"),
			alCat("(impl (Ex i64)\n", "  (def m1 ((x i64)) -> i64\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3))\n", "  (def- m2 ((x i64)) -> i64\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3))\n", "  (defun m3 ((x i64)) -> i64\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3))\n", "  (defun-local m4 ((x i64)) -> i64\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3))\n", "  (def m5 args\n", "    (->> args\n", "      f1\n", "      f2\n", "      f3)))\n"),
			all,
		),
		xafStCase(
			"t9c-impl-member-effect-var-not-unique",
			alCat("(def step1 (x) x)\n", "(def step2 (x) x)\n", "(def step3 (x) x)\n", "(impl (Ord i64)\n", "  (def (cmp !e) ((r (Box !e))) -> (Box !e) !e\n", "    (let* ((p (step1 r)) (q (step2 p))) (step3 q))))\n"),
			alCat("(def step1 (x) x)\n", "(def step2 (x) x)\n", "(def step3 (x) x)\n", "(impl (Ord i64)\n", "  (def (cmp !e) ((r (Box !e))) -> (Box !e) !e\n", "    (->> r\n", "      step1\n", "      step2\n", "      step3)))\n"),
			all,
		),
		xafStUnchanged(
			"w10-def-nil-params-preserves-return-type-and-contracts",
			alCat("(defmacro my-vec (a) `(or ,a (vec ,a 4)))\n", "(def f nil -> (or i64 (vec i64 4))\n", "  (ensures (if (> result 0) t (if (= result 0) t nil)))\n", "  (vec 1 2 3 4))\n", "(def g () -> (fn () (or i64 (vec i64 4)))\n", "  (lambda nil -> (or i64 (vec i64 4))\n", "    (vec 1 2 3 4)))\n"),
			allFold,
		),
		xafStCaseWithPrefix(
			"w10-def-nil-params-still-formats-body",
			"(def f nil -> (or i64 (or str bool))\n  (requires (and (> 1 0) (and (> 2 0) t)))\n",
			"  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n",
			"  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n",
			all,
		),
		func() any {
			_ok, items, _tr := xafParseCst("(a b . c)")
			dotNd := xafDiscStripSpans(xafItemNode(alHead(items)))
			emitted := xafEmitNode("", dotNd, 0)
			ok := alEqual(emitted, "(a b . c)")
			if alTruthy(ok) {
				print("  [PASS] w10-emit-synthetic-dot-node")
				return true
			} else {
				print(alCat("[FAIL] w10-emit-synthetic-dot-node: got=", emitted))
				return nil
			}
		}(),
		xafStThreadTyping(
			"w10-stream-prescan-def-evar-parity",
			all,
			xafStRepeat(
				60,
				";; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n",
				nil,
			),
			("(def (run-e !e) ((r (fn () i64 !e))) -> i64 !e")("r", "p", "q", nil),
		),
	)
}

// Wave T11 self-tests: `int`/`num` types, `:super` supertraits, default `def` trait methods,
// and parameterized `impl` headers stay clean, idempotent, and free of false folding or discovery.
// !caps: (!io !fs !exec)
func xafRunWaveT11SelfTests() any {
	return xafAllPass(
		xafStT11Types(),
		xafStT11Supertraits(),
		xafStT11ParamImpls(),
		xafStT11Headers(),
		xafStT11Idempotence(),
		xafStT11ImplMembers(),
	)
}

// Wave T11 part 1: `int` and `num` in every type position stay byte-identical, call positions still format
// and thread, and neither macro folding nor type discovery fires on repeated type syntax.
// !caps: (!io !fs !exec)
func xafStT11Types() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	dcfgLow := []any{true, "auto-mac-", 1, 15, nil}
	dcfgHo := []any{true, "auto-mac-", 1, 15, true}
	sIntNumTypes := alCat("(type BigInt int)\n", "(type Qty num)\n", "(type OptInt (? int))\n", "(type IntOrStr (or int str))\n", "(type NumFn (fn (int) num))\n", "(type IntNumTup (tuple int num))\n", "(type IntNumVals (values int num))\n", "(type Containers (pair (list int) (pair (vec num) (pair (map str int) (pvec int)))))\n", "(struct Ledger (id int) (bal num) (tags (map str int)))\n", "(struct Counter (val num))\n", "(data Measure\n", "  (Exact (n int))\n", "  (Approx (v num))\n", "  (Batch (xs (vec num)) (ys (pvec int))))\n", "(def f1 ((a int) (b num) (c (? int)) (d (or int str))) -> (values int num)\n", "  (let* (((x int) a)\n", "         ((y num) b))\n", "    (values x y)))\n", "(def- f2 ((xs (list int)) (vs (vec num)) (m (map str int)) (p (pvec int)) (g (fn (int) num))) -> (tuple int num)\n", "  (bind ((k int) (v num)) (f1 (car xs) (at vs 0) nil (car xs))\n", "    (mv-let ((u int) (w num)) (values k (funcall g k))\n", "      (list u w (len m) (len p)))))\n", "(defun f3 ((x int) &rest (rs (list int))) -> (or int str)\n", "  (let (((n int) (len rs)))\n", "    (+ x n)))\n", "(defun-local f4 ((f (fn (int) num))) -> (fn (int) num)\n", "  (lambda ((z int)) -> num\n", "    (funcall f z)))\n", "(def f5 () -> (fn () int)\n", "  (lambda nil -> int 0))\n")
	return xafAllPass(
		xafStUnchanged("t11-int-num-all-type-positions-unchanged", sIntNumTypes, all),
		xafStCase(
			"t11-int-call-position-still-formatted-and-threaded",
			alCat("(import other/mod)\n", "(def to-int-chain ((x num)) -> int\n", "  (let ((a (str x)))\n", "    (let ((b (int a)))\n", "      (str b))))\n", "(def parse-pair ((s str) (n int)) -> (values int num)\n", "  (let (((v int) (int s)))\n", "    (let (((w num) (+ v n)))\n", "      (values v w))))\n"),
			alCat("(import other/mod)\n", "(def to-int-chain ((x num)) -> int\n", "  (->> x\n", "    str\n", "    int\n", "    str))\n", "(def parse-pair ((s str) (n int)) -> (values int num)\n", "  (let* (((v int) (int s))\n", "         ((w num) (+ v n)))\n", "    (values v w)))\n"),
			all,
		),
		xafStCaseWithPrefix(
			"t11-int-num-no-false-fold-macros",
			alCat("(defmacro wrap-list (x) `(list (list ,x)))\n", "(defmacro wrap-vec (x) `(vec (vec ,x)))\n", "(defmacro wrap-or (x) `(or ,x str bool))\n", "(defmacro to-int-inc (x) `(+ (int ,x) 1))\n", "(type IntList (list (list int)))\n", "(type NumVec (vec (vec num)))\n", "(type IntOrStr (or int str bool))\n", "(struct Box (xs (list (list int))) (vs (vec (vec num))) (u (or int str bool)))\n", "(data Val (IV (n int)) (NV (v num)) (LV (xs (list (list int)))))\n", "(def f ((a (list (list int))) (b (vec (vec num))) (c (or int str bool)) &rest (rs (list (list int)))) -> (fn (int) num)\n", "  (let (((y (or int str bool)) c))\n", "    (bind ((p (list (list int))) (q (vec (vec num)))) (values a b)\n", "      (lambda ((z int)) -> num\n"),
			"        (list (+ (int z) 1) (or y str bool))))))\n",
			"        (list (to-int-inc z) (wrap-or y))))))\n",
			allFold,
		),
		func() any {
			sDisc := alCat("(type T1 (list int))\n", "(type T2 (list int))\n", "(type T3 (vec num))\n", "(type T4 (vec num))\n", "(type T5 (or int str))\n", "(type T6 (or int str))\n", "(type T7 (fn (int) num))\n", "(type T8 (fn (int) num))\n", "(def f1 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 1 2))\n", "(def f2 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 3 4))\n", "(def f3 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 5 6))\n", "(def f4 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 7 8))\n", "(def g ()\n", "  (list\n", "    (lambda nil -> (list int) nil)\n", "    (lambda nil -> (list int) nil)\n", "    (lambda nil -> (vec num) (vec))\n", "    (lambda nil -> (vec num) (vec))))\n")
			return xafStNoTypeCandidates(
				"t11-int-num-no-false-discover-macros-and-ho",
				"t11-types.aln",
				sDisc,
				dcfgLow,
				dcfgHo,
			)
		}(),
	)
}

// Wave T11 part 2: single and multiple `:super` supertrait headers stay unchanged, default trait-method
// bodies still flatten, header comments survive, and a default method never shadows a macro of the same name.
// !caps: (!io !fs !exec)
func xafStT11Supertraits() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	sSuperCanon := alCat("(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def lt ((x a) (y a)) -> bool\n", "    (fx< (cmp x y) 0)))\n", "\n", "(trait (PrettyOrd a) :super ((Eq a) (Show a))\n", "  (pord ((x a) (y a)) -> i64)\n", "  (def show-cmp ((x a) (y a)) -> str\n", "    (str (pord x y))))\n")
	return xafAllPass(
		xafStUnchanged("t11-supertrait-single-and-multi-unchanged", sSuperCanon, all),
		xafStCase(
			"t11-supertrait-default-method-flattened-bodyless-kept",
			alCat("(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n", "  (def lt ((x a) (y a)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r)))\n", "  (def sign ((x a) (y a)) -> i64 (if (fx< (cmp x y) 0) -1 (if (fx> (cmp x y) 0) 1 0))))\n", "(trait (RichOrd a) :super ((Eq a) (Show a))\n", "  (rcmp ((x a) (y a)) -> i64)\n", "  (def pipe ((x a)) -> str (let ((p (f1 x))) (let ((q (f2 p))) (f3 q)))))\n"),
			alCat("(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n", "  (def lt ((x a) (y a)) -> bool\n", "    (let* ((c (cmp x y))\n", "           (r (fx< c 0)))\n", "      r))\n", "  (def sign ((x a) (y a)) -> i64\n", "    (cond\n", "      ((fx< (cmp x y) 0) -1)\n", "      ((fx> (cmp x y) 0) 1)\n", "      (t 0))))\n", "(trait (RichOrd a) :super ((Eq a) (Show a))\n", "  (rcmp ((x a) (y a)) -> i64)\n", "  (def pipe ((x a)) -> str\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3)))\n"),
			all,
		),
		xafStCase(
			"t11-supertrait-header-comments-preserved",
			alCat("(trait (Ord a) :super (Eq a) ; extends Eq\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def lt ((x a) (y a)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r))))\n", "(trait (ShowOrd a)\n", "  ;; requires both Eq and Show\n", "  :super ((Eq a) (Show a))\n", "  (def tag ((x a)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q)))))\n"),
			alCat("(trait (Ord a) :super (Eq a) ; extends Eq\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def lt ((x a) (y a)) -> bool\n", "    (let* ((c (cmp x y))\n", "           (r (fx< c 0)))\n", "      r)))\n", "(trait (ShowOrd a)\n", "  ;; requires both Eq and Show\n", "  :super ((Eq a) (Show a))\n", "  (def tag ((x a)) -> i64\n", "    (->> x\n", "      f1\n", "      f2\n", "      f3)))\n"),
			all,
		),
		xafStCase(
			"t11-default-trait-method-shadows-t1-and-t2-not-super",
			alCat("(import macros)\n", "(defmacro lt (a b) `(< (* ,a 2) ,b))\n", "(defmacro clone (x) `(+ (* ,x 3) 1))\n", "(trait (Guard a) :super (Clone a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def when ((x a)) -> a x)\n", "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n", "(def use-sites ((x i64) (y i64)) -> (list any)\n", "  (list\n", "    (if (fx> x 0) (when x) nil)\n", "    (let ((v (lookup x)))\n", "      (if v (+ v 1) 0))\n", "    (< (* x 2) y)\n", "    (+ (* x 3) 1)))\n"),
			alCat("(import macros)\n", "(defmacro lt (a b) `(< (* ,a 2) ,b))\n", "(defmacro clone (x) `(+ (* ,x 3) 1))\n", "(trait (Guard a) :super (Clone a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def when ((x a)) -> a x)\n", "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n", "(def use-sites ((x i64) (y i64)) -> (list any)\n", "  (list (if (fx> x 0) (when x) nil)\n", "    (if-let (v (lookup x))\n", "      (+ v 1)\n", "      0)\n", "    (< (* x 2) y)\n", "    (clone x)))\n"),
			allFold,
		),
	)
}

// Wave T11 part 3: parameterized `impl` headers stay unchanged while their member bodies transform, an empty
// parameterized impl is kept, and no trait or impl name is mistaken for a macro or a type parameter.
// !caps: (!io !fs !exec)
func xafStT11ParamImpls() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	return xafAllPass(
		xafStCase(
			"t11-param-impl-headers-unchanged-bodies-transformed",
			alCat("(struct (Box a) (val a))\n", "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (if (null xs) -1 (if (null ys) 1 0))))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 (let ((u (f1 p1))) (let ((v (f2 u))) (f3 v)))))\n", "(impl ((a Ord)) (Ord (Box a))\n", "  (def cmp ((x (Box a)) (y (Box a))) -> i64 (let ((vx (Box-val x))) (let ((vy (Box-val y))) (cmp vx vy)))))\n", "(impl (a) (Show (Tree a))\n", "  (def show ((t (Tree a))) -> str (let ((s (to-str t))) (let ((r (wrap s))) r))))\n"),
			alCat("(struct (Box a) (val a))\n", "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n", "    (cond\n", "      ((null xs) -1)\n", "      ((null ys) 1)\n", "      (t 0))))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n", "    (->> p1\n", "      f1\n", "      f2\n", "      f3)))\n", "(impl ((a Ord)) (Ord (Box a))\n", "  (def cmp ((x (Box a)) (y (Box a))) -> i64\n", "    (let* ((vx (Box-val x))\n", "           (vy (Box-val y)))\n", "      (cmp vx vy))))\n", "(impl (a) (Show (Tree a))\n", "  (def show ((t (Tree a))) -> str\n", "    (let* ((s (to-str t))\n", "           (r (wrap s)))\n", "      r)))\n"),
			all,
		),
		xafStCase(
			"t11-param-impl-empty-and-no-false-trait-shadow",
			alCat("(struct Counter (val num))\n", "(defmacro ord (x) `(+ (* ,x 2) 1))\n", "(defmacro cmp (x y) `(- (* ,x 3) ,y))\n", "(defmacro Counter-num (x) `(+ ,x 99))\n", "(impl ((a Ord)) (Ord (list a)))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n", "(def f ((x i64) (y i64)) -> (list i64)\n", "  (list (+ (* x 2) 1) (- (* x 3) y) (+ x 99)))\n"),
			alCat("(struct Counter (val num))\n", "(defmacro ord (x) `(+ (* ,x 2) 1))\n", "(defmacro cmp (x y) `(- (* ,x 3) ,y))\n", "(defmacro Counter-num (x) `(+ ,x 99))\n", "(impl ((a Ord)) (Ord (list a)))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n", "(def f ((x i64) (y i64)) -> (list i64)\n", "  (list (ord x) (- (* x 3) y) (Counter-num x)))\n"),
			allFold,
		),
		xafStCase(
			"t11-tparam-in-trait-default-and-param-impl-not-unique",
			alCat("(import other/mod)\n", "(def step1 (x) x)\n", "(def step2 (x) x)\n", "(def step3 (x) x)\n", "(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def norm ((x a)) -> a\n", "    (let* ((p (step1 x)) (q (step2 p))) (step3 q))))\n", "(impl ((a Ord)) (Ord (Box a))\n", "  (def cmp ((x a) (y a)) -> i64\n", "    (let* ((p (step1 x)) (q (step2 p))) (step3 q))))\n"),
			alCat("(import other/mod)\n", "(def step1 (x) x)\n", "(def step2 (x) x)\n", "(def step3 (x) x)\n", "(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def norm ((x a)) -> a\n", "    (->> x\n", "      step1\n", "      step2\n", "      step3)))\n", "(impl ((a Ord)) (Ord (Box a))\n", "  (def cmp ((x a) (y a)) -> i64\n", "    (->> x\n", "      step1\n", "      step2\n", "      step3)))\n"),
			all,
		),
	)
}

// Wave T11 part 4: macro folding inside trait and parameterized impl headers folds only real call sites, and
// neither discovery mode proposes a candidate from a repeated supertrait header or default-method body.
// !caps: (!io !fs !exec)
func xafStT11Headers() any {
	allFold := []any{true, true, true, true, true, nil}
	foldDisc := []any{nil, nil, nil, nil, true, true}
	dcfgLow := []any{true, "auto-mac-", 1, 15, nil}
	dcfgHo := []any{true, "auto-mac-", 1, 15, true}
	return xafAllPass(
		func() any {
			sHdrFold := alCat("(defmacro super-eq (a) `(Eq (list ,a)))\n", "(defmacro ord-list (a) `(Ord (list ,a)))\n", "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n", "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n", "(trait (Ord a) :super (Eq (list a))\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def bump ((x i64)) -> i64 (+ (* x 2) 1)))\n", "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n", "  (rcmp ((x a) (y a)) -> i64))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (+ (* (len xs) 2) 1)))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n", "(def mirror (f)\n", "  (list (f (Eq (list a))) (f (Ord (list a))) (f (Ord (pair a b)))))\n")
			sHdrFoldOut := alCat("(defmacro super-eq (a) `(Eq (list ,a)))\n", "(defmacro ord-list (a) `(Ord (list ,a)))\n", "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n", "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n", "(trait (Ord a) :super (Eq (list a))\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def bump ((x i64)) -> i64\n", "    (inc1 x)))\n", "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n", "  (rcmp ((x a) (y a)) -> i64))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n", "    (inc1 (len xs))))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n", "(def mirror (f)\n", "  (list (f (super-eq a)) (f (ord-list a)) (f (ord-pair a b))))\n")
			sHdrDiscOut := alCat("(defmacro super-eq (a) `(Eq (list ,a)))\n", "(defmacro ord-list (a) `(Ord (list ,a)))\n", "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n", "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n", "(trait (Ord a) :super (Eq (list a))\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def bump ((x i64)) -> i64 (+ (* x 2) 1)))\n", "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n", "  (rcmp ((x a) (y a)) -> i64))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (+ (* (len xs) 2) 1)))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n", "(def mirror (f)\n", "  (list (f (super-eq a)) (f (ord-list a)) (f (ord-pair a b))))\n")
			ok1, _c1, out1 := xafFormatSource(sHdrFold, allFold)
			ok2, _c2, out2 := xafFormatSource(sHdrFold, foldDisc)
			if (alTruthy(ok1) && alEqual(out1, sHdrFoldOut) && alTruthy(ok2) && alEqual(out2, sHdrDiscOut)) {
				print("  [PASS] t11-no-false-fold-macros-and-discovered-new-headers")
				return true
			} else {
				print(alCat("[FAIL] t11-no-false-fold-macros-and-discovered-new-headers:\n", out1, "\n--\n", out2))
				return nil
			}
		}(),
		func() any {
			sDiscHdrs := alCat("(trait (Ord1 a) :super (Eq a)\n", "  (c1 ((x a) (y a)) -> i64)\n", "  (def d1 ((x a) (y a)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n", "(trait (Ord2 a) :super ((Eq a) (Show a))\n", "  (c2 ((x a) (y a)) -> i64)\n", "  (def d2 ((x a) (y a)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def m1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def m2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n")
			return xafStNoTypeCandidates(
				"t11-no-false-discover-new-headers-and-defaults",
				"t11-hdrs.aln",
				sDiscHdrs,
				dcfgLow,
				dcfgHo,
			)
		}(),
	)
}

// Wave T11 part 5: formatting every construct of the wave twice equals formatting it once, with and without
// folding, and stream mode over a padded source agrees byte for byte with the whole-file run.
// !caps: (!io !fs !exec)
func xafStT11Idempotence() any {
	all := []any{true, true, true, true, nil, nil}
	allFold := []any{true, true, true, true, true, nil}
	sIdempAll := alCat("(type Qty num)\n", "(type IntPair (tuple int num))\n", "(struct (Box a) (val a) (cnt int) (wt num))\n", "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n", "(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n", "  (def lt ((x a) (y a)) -> bool\n", "    (let ((c (cmp x y)))\n", "      (let ((r (fx< c 0)))\n", "        r))))\n", "(trait (RichOrd a) :super ((Eq a) (Show a))\n", "  (rcmp ((x a) (y a)) -> int)\n", "  (def rtag ((x a) (y a)) -> int\n", "    (if (fx< (rcmp x y) 0) -1 (if (fx> (rcmp x y) 0) 1 0))))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n", "    (let ((n (len xs)))\n", "      (let ((m (len ys)))\n", "        (fx- n m)))))\n", "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n", "    (let ((a1 (step1 p1)))\n", "      (let ((a2 (step2 a1)))\n", "        (step3 a2)))))\n", "(impl ((a Ord)) (Ord (Box a))\n", "  (def cmp ((x (Box a)) (y (Box a))) -> i64\n", "    (let ((vx (Box-val x)))\n", "      (let ((vy (Box-val y)))\n", "        (cmp vx vy)))))\n", "(def parse-num ((s str) (k num)) -> int\n", "  (let ((n (int s)))\n", "    (let ((m (+ n k)))\n", "      (int m))))\n")
	return xafAllPass(
		func() any {
			ok1, _c1, out1 := xafFormatSource(sIdempAll, all)
			ok2, chg2, out2 := xafFormatSource(out1, all)
			ok3, chg3, out3 := xafFormatSource(out2, all)
			okf1, _cf1, outf1 := xafFormatSource(sIdempAll, allFold)
			okf2, chgf2, outf2 := xafFormatSource(outf1, allFold)
			if (alTruthy(ok1) &&
				alTruthy(ok2) &&
				alTruthy(ok3) &&
				alTruthy(okf1) &&
				alTruthy(okf2) &&
				(!(alEqual(out1, sIdempAll))) &&
				(!alTruthy(chg2)) &&
				alEqual(out2, out1) &&
				(!alTruthy(chg3)) &&
				alEqual(out3, out1) &&
				(!alTruthy(chgf2)) &&
				alEqual(outf2, outf1)) {
				print("  [PASS] t11-idempotent-twice-equals-once-all-constructs")
				return true
			} else {
				print(alCat("[FAIL] t11-idempotent-twice-equals-once-all-constructs:\n", out1, "\n--\n", out2))
				return nil
			}
		}(),
		func() any {
			pad := xafStRepeat(
				60,
				";; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n",
				nil,
			)
			bigSrc := alCat(pad, sIdempAll)
			ok1, chg1, out1 := xafFormatSource(bigSrc, all)
			ok2, chg2, out2 := xafFormatSource(out1, all)
			okSm, _cs, outSm := xafFormatSource(sIdempAll, all)
			if (alTruthy(ok1) &&
				alTruthy(chg1) &&
				alTruthy(ok2) &&
				(!alTruthy(chg2)) &&
				alTruthy(okSm) &&
				alEqual(out1, alCat(pad, outSm)) &&
				alEqual(out2, out1)) {
				print("  [PASS] t11-stream-mode-parity-all-constructs")
				return true
			} else {
				print(alCat("[FAIL] t11-stream-mode-parity-all-constructs:\n", out1))
				return nil
			}
		}(),
	)
}

// Wave T11 part 6: a macro call or a non-`def` form as an impl's first member stays a member rather than
// becoming a header item, and every parameterized impl cons shape is classified the same way on a reformat.
// !caps: (!io !fs !exec)
func xafStT11ImplMembers() any {
	all := []any{true, true, true, true, nil, nil}
	return xafAllPass(
		func() any {
			sIn := alCat("(defmacro gen-cmp (x) `(def cmp ((a i64) (b i64)) -> i64 ,x))\n", "(impl (Ord i64)\n", "  (gen-cmp (let ((u (f1 1))) (let ((v (f2 u))) (f3 v))))\n", "  (def lt ((x i64) (y i64)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r))))\n")
			sOut := alCat("(defmacro gen-cmp (x) `(def cmp ((a i64) (b i64)) -> i64 ,x))\n", "(impl (Ord i64)\n", "  (gen-cmp (let ((u (f1 1))) (let ((v (f2 u))) (f3 v))))\n", "  (def lt ((x i64) (y i64)) -> bool\n", "    (let* ((c (cmp x y))\n", "           (r (fx< c 0)))\n", "      r)))\n")
			ok1, chg1, out1 := xafFormatSource(sIn, all)
			ok2, chg2, out2 := xafFormatSource(out1, all)
			if (alTruthy(ok1) &&
				alTruthy(chg1) &&
				alEqual(out1, sOut) &&
				alTruthy(ok2) &&
				(!alTruthy(chg2)) &&
				alEqual(out2, out1)) {
				print("  [PASS] t11-concrete-impl-macro-first-member-stays-member")
				return true
			} else {
				print(alCat("[FAIL] t11-concrete-impl-macro-first-member-stays-member:\n", out1))
				return nil
			}
		}(),
		func() any {
			sIn := alCat("(impl (Ord Pt)\n", "  (with-defaults (cmp eqv))\n", "  (def lt ((x Pt) (y Pt)) -> bool (if (fx< (cmp x y) 0) t (if (fx> (cmp x y) 0) nil nil))))\n", "(impl (Ord (Box i64))\n", "  (note-impl \"box\")\n", "  (def cmp ((x (Box i64)) (y (Box i64))) -> i64 (let ((a (Box-val x))) (let ((b (Box-val y))) (fx- a b)))))\n")
			sOut := alCat("(impl (Ord Pt)\n", "  (with-defaults (cmp eqv))\n", "  (def lt ((x Pt) (y Pt)) -> bool\n", "    (cond\n", "      ((fx< (cmp x y) 0) t)\n", "      ((fx> (cmp x y) 0) nil)\n", "      (t nil))))\n", "(impl (Ord (Box i64))\n", "  (note-impl \"box\")\n", "  (def cmp ((x (Box i64)) (y (Box i64))) -> i64\n", "    (let* ((a (Box-val x))\n", "           (b (Box-val y)))\n", "      (fx- a b))))\n")
			ok1, chg1, out1 := xafFormatSource(sIn, all)
			ok2, chg2, out2 := xafFormatSource(out1, all)
			if (alTruthy(ok1) &&
				alTruthy(chg1) &&
				alEqual(out1, sOut) &&
				alTruthy(ok2) &&
				(!alTruthy(chg2)) &&
				alEqual(out2, out1)) {
				print("  [PASS] t11-concrete-impl-nondef-first-member-stays-member")
				return true
			} else {
				print(alCat("[FAIL] t11-concrete-impl-nondef-first-member-stays-member:\n", out1))
				return nil
			}
		}(),
		func() any {
			sIn := alCat("(defmacro gen-eq (x) `(def eqv ((a (list t)) (b (list t))) -> bool ,x))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (gen-eq t)\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (let ((n (len xs))) (let ((m (len ys))) (fx- n m)))))\n", "(impl ((a m/Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 (let ((u (f1 p1))) (let ((v (f2 u))) (f3 v)))))\n", "(impl ((a)) (Show (Box a))\n", "  (def show ((x (Box a))) -> str (let ((s (to-str x))) (let ((r (wrap s))) r))))\n", "(impl (a) (Show (Tree a))\n", "  (def show ((t (Tree a))) -> str (let ((s (to-str t))) (let ((r (wrap s))) r))))\n")
			sOut := alCat("(defmacro gen-eq (x) `(def eqv ((a (list t)) (b (list t))) -> bool ,x))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (gen-eq t)\n", "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n", "    (let* ((n (len xs))\n", "           (m (len ys)))\n", "      (fx- n m))))\n", "(impl ((a m/Ord) (b Ord)) (Ord (pair a b))\n", "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n", "    (->> p1\n", "      f1\n", "      f2\n", "      f3)))\n", "(impl ((a)) (Show (Box a))\n", "  (def show ((x (Box a))) -> str\n", "    (let* ((s (to-str x))\n", "           (r (wrap s)))\n", "      r)))\n", "(impl (a) (Show (Tree a))\n", "  (def show ((t (Tree a))) -> str\n", "    (let* ((s (to-str t))\n", "           (r (wrap s)))\n", "      r)))\n")
			ok1, chg1, out1 := xafFormatSource(sIn, all)
			ok2, chg2, out2 := xafFormatSource(out1, all)
			if (alTruthy(ok1) &&
				alTruthy(chg1) &&
				alEqual(out1, sOut) &&
				alTruthy(ok2) &&
				(!alTruthy(chg2)) &&
				alEqual(out2, out1)) {
				print("  [PASS] t11-param-impl-cons-shape-classified-and-idempotent")
				return true
			} else {
				print(alCat("[FAIL] t11-param-impl-cons-shape-classified-and-idempotent:\n", out1))
				return nil
			}
		}(),
	)
}

// Master `--self-test` suite exercising flattening, comment preservation, reader parity, atomic writes, folding, and discovery.
// !caps: (!io !fs !exec !try)
func xafRunSelfTest() any {
	all := []any{true, true, true, true, nil, nil}
	ok := xafAllPass(
		xafStCase(
			"nested-let-to-letstar",
			"(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n",
			"(def f (x)\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (+ a b)))\n",
			all,
		),
		xafStCase(
			"buf-chain-to-thread",
			"(def emit (acc)\n  (let ((buf (xa-op1 \"label\" \"L1\" acc)))\n    (let ((buf (xa-op2 \"and-ri\" 1 31 buf)))\n      (xa-rt-epi-onto buf))))\n",
			"(def emit (acc)\n  (->> acc\n    (xa-op1 \"label\" \"L1\")\n    (xa-op2 \"and-ri\" 1 31)\n    xa-rt-epi-onto))\n",
			all,
		),
		xafStCase(
			"linear-renamed-chain-to-thread",
			"(def emit2 (mod)\n  (let ((m1 (xa-cmod-emit (list 1 11 0) mod)))\n    (let ((m2 (xa-cmod-emit (list 2 10 4 0) m1)))\n      (xa-cmod-emit (list 3 4 0 2) m2))))\n",
			"(def emit2 (mod)\n  (->> mod\n    (xa-cmod-emit (list 1 11 0))\n    (xa-cmod-emit (list 2 10 4 0))\n    (xa-cmod-emit (list 3 4 0 2))))\n",
			all,
		),
		xafStCase(
			"preserve-comments-in-thread",
			"(def emitc (acc)\n  ;; start\n  (let ((buf (xa-op1 \"label\" \"L1\" acc)))\n    ;; middle\n    (let ((buf (xa-op2 \"and-ri\" 1 31 buf)))\n      ;; end\n      (xa-op1 \"jmp\" \"done\" buf))))\n",
			"(def emitc (acc)\n  ;; start\n  (->> acc\n    (xa-op1 \"label\" \"L1\")\n    ;; middle\n    (xa-op2 \"and-ri\" 1 31)\n    ;; end\n    (xa-op1 \"jmp\" \"done\")))\n",
			all,
		),
		xafStCase(
			"elseif-to-cond",
			"(def g (x)\n  (if (= x 1)\n    10\n    (if (= x 2)\n      20\n      30)))\n",
			"(def g (x)\n  (cond\n    ((= x 1) 10)\n    ((= x 2) 20)\n    (t 30)))\n",
			all,
		),
		xafStCase(
			"then-guard-to-and",
			"(def h (a b)\n  (if a\n    (if b\n      42\n      nil)\n    nil))\n",
			"(def h (a b)\n  (if (and a b)\n    42\n    nil))\n",
			all,
		),
		xafStUnchanged(
			"no-corrupt-par-let-shadow",
			"(def s (a)\n  (let ((a 1) (b a))\n    (let ((c (+ a b)))\n      c)))\n",
			all,
		),
		xafStUnchanged(
			"no-cond-when-t-shadowed",
			"(def st (t x)\n  (if (= x 1)\n    10\n    (if (= x 2)\n      20\n      t)))\n",
			all,
		),
		xafStCase(
			"no-thread-when-double-use",
			"(def dbl (acc)\n  (let ((b (f acc)))\n    (let ((b (g b b)))\n      (h b))))\n",
			"(def dbl (acc)\n  (let* ((b (f acc))\n         (b (g b b)))\n    (h b)))\n",
			all,
		),
		xafStUnchanged(
			"skip-quoted-code",
			"(def q ()\n  '(let ((a 1)) (let ((b 2)) (if a (if b 1 2) 3))))\n",
			all,
		),
		xafStCase(
			"no-peel-impure-init-order",
			"(def ord (a)\n  (let ((b (f (err1 a) (err2 a))))\n    (let ((b (g b)))\n      (h b))))\n",
			"(def ord (a)\n  (->> (f (err1 a) (err2 a))\n    g\n    h))\n",
			all,
		),
		xafStCase(
			"nested-call-unwrap-in-thread",
			"(def nest (acc)\n  (let ((buf (xa-rt-data-q \"a\" 0 acc)))\n    (let ((buf (xa-rt-data-q \"c\" 0 (xa-rt-data-q \"b\" 0 buf))))\n      (xa-rt-data-q \"d\" 0 buf))))\n",
			"(def nest (acc)\n  (->> acc\n    (xa-rt-data-q \"a\" 0)\n    (xa-rt-data-q \"b\" 0)\n    (xa-rt-data-q \"c\" 0)\n    (xa-rt-data-q \"d\" 0)))\n",
			all,
		),
		xafStCase(
			"flatten-nested-and-or",
			"(def ao (a b c d)\n  (and a (and b (or c (or d nil)))))\n",
			"(def ao (a b c d)\n  (and a b (or c d nil)))\n",
			all,
		),
		xafStUnchanged("no-splice-empty-and", "(def ea (a)\n  (and a (and)))\n", all),
		xafStUnchanged(
			"quote-delim-after-atom",
			"(def q2 (a)\n  (list a'(if c1 (if c2 1 2) 3)))\n",
			all,
		),
		xafStCmtOk(
			"head-item-comment-preserved",
			"(def ; head-cmt\n  f (x)\n  (let ((a x))\n    (let ((b a))\n      b)))\n",
			all,
		),
		xafStCmtOk(
			"elseif-els-eol-and-trail-order",
			"(def f (x)\n  (if (= x 1)\n    10 ; thn1\n    (if (= x 2)\n      20\n      30 ; inner-els\n      ; inner-trail\n      ) ; els-eol\n    ; outer-trail\n    ))\n",
			all,
		),
		xafStCmtOk(
			"let-bnds-eol-and-trail-order",
			"(def f (x)\n  (let ((a x)) ; outer-bnds-eol\n    (let ((b a)) ; inner-bnds-eol\n      (+ a b)\n      ; inner-trail\n      )\n    ; outer-trail\n    ))\n",
			all,
		),
		xafStCmtOk(
			"thread-bnds-eol-and-trail-preserved",
			"(def f (acc)\n  (let ((buf (g1 acc))) ; b1-eol\n    (let ((buf (g2 buf))) ; b2-eol\n      (g3 buf)\n      ; t-inner\n      )\n    ; t-outer\n    ))\n",
			all,
		),
		xafStCmtOk(
			"if-and-andor-comments-preserved",
			"(def f (a b c)\n  (list\n    (if a ; tst1-eol\n      (if b ; tst2-eol\n        42\n        nil)\n      nil)\n    (and a (and ; spliced-hd\n      b c ; inner-trail\n      ) ; outer-trail\n      )))\n",
			all,
		),
		xafAllPass(
			xafStCmtOk("nested-quote-comment", "(def nq ()\n  ' ; q1\n  'a)\n", all),
			xafStParseErr("reject-dotted-vec", "(def dv () #(1 . 2))\n", all),
		),
		xafStCmtOk(
			"cond-test-leading-comment",
			"(def f (x)\n  (if\n    ;; tst-lead\n    (= x 1)\n    10\n    (if (= x 2) 20 30)))\n",
			all,
		),
		xafStUnchanged(
			"skip-const-vec-literal",
			"(def main ()\n  #((let ((a 1)) (let ((b 2)) (+ a b))) (if a 1 (if b 2 3))))\n",
			all,
		),
		xafStCase(
			"preserve-contracts-no-cond",
			"(def f ((x int)) -> int\n  (ensures (if (> x 0) (> result 0) (if (< x 0) (< result 0) (= result 0))))\n  (let ((a x))\n    (let ((b a))\n      b)))\n",
			"(def f ((x int)) -> int\n  (ensures (if (> x 0) (> result 0) (if (< x 0) (< result 0) (= result 0))))\n  (let* ((a x)\n         (b a))\n    b))\n",
			all,
		),
		xafStCase(
			"no-peel-unique-producer",
			"(def- consume ((v !vec)) -> !vec v)\n(def main ()\n  (let* ((a (consume (vec 1 2 3)))\n         (b (g a)))\n    (h b)))\n",
			"(def- consume ((v !vec)) -> !vec v)\n(def main ()\n  (->> (consume (vec 1 2 3))\n    g\n    h))\n",
			all,
		),
		xafStCase(
			"no-peel-unique-param",
			"(def- consume ((v !vec)) -> !vec v)\n(def use-v ((v !vec))\n  (let* ((a (consume v))\n         (b (g a)))\n    (h b)))\n",
			"(def- consume ((v !vec)) -> !vec v)\n(def use-v ((v !vec))\n  (->> (consume v)\n    g\n    h))\n",
			all,
		),
		xafStCase(
			"no-thread-when-shadowed",
			"(def f ((->> i64) (x i64)) -> i64\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (- b 3))))\n(def g (x)\n  (let* ((->> 1)\n         (a (g1 x))\n         (b (g2 a)))\n    (g3 b)))\n",
			"(def f ((->> i64) (x i64)) -> i64\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (- b 3)))\n(def g (x)\n  (let* ((->> 1)\n         (a (g1 x))\n         (b (g2 a)))\n    (g3 b)))\n",
			all,
		),
		xafStUnchanged(
			"no-letstar-when-shadowed",
			"(def f (let* x)\n  (let ((a x))\n    (let ((b a))\n      (+ a b))))\n",
			all,
		),
		xafStUnchanged(
			"no-cond-and-thread-in-match-shadow",
			"(def g (x a b y)\n  (list\n    (match x\n      ((Mk cond) (if a 1 (if b 2 3))))\n    (match x\n      ((Mk and) (if a (if b 1 nil) nil)))\n    (match x\n      ((Mk ->>) (let* ((p (g1 y)) (q (g2 p))) (g3 q))))))\n",
			all,
		),
		xafStCase(
			"preserve-quasiquote-unquote-splice",
			"(def qq (x xs)\n  (let ((a x))\n    (let ((b `(1 ,a ,@xs)))\n      b)))\n",
			"(def qq (x xs)\n  (let* ((a x)\n         (b `(1 ,a ,@xs)))\n    b))\n",
			all,
		),
		xafStUnchanged(
			"preserve-defmacro-and-calls",
			"(defmacro my-let-ok (bnds &rest body)\n  `(let ((r# ,(car bnds))) (if r# (progn ,@body) nil)))\n(def f (x)\n  (my-let-ok (x) (let ((a 1)) (let ((b 2)) (+ a b)))))\n",
			all,
		),
		xafStUnchanged(
			"no-thread-user-macro-call",
			"(defmacro mstep (x) `(+ ,x 1))\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (mstep b)))\n    (g2 b)))\n",
			all,
		),
		xafStUnchanged(
			"no-thread-mod-qualified-and-aliased-macro",
			"(module mm (export mstep) (defmacro mstep (x) `(+ ,x 1)))\n(import mm :as a)\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (mm/mstep b)))\n    (g2 b)))\n(def g (acc)\n  (let* ((b (g1 acc))\n         (b (a/mstep b)))\n    (g2 b)))\n",
			all,
		),
		xafStUnchanged(
			"no-thread-external-import-call",
			"(import extmod)\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (extmod/mstep b)))\n    (g2 b)))\n",
			all,
		),
		xafStCase(
			"mod-private-macro-does-not-leak",
			"(module mm (defmacro step (x) `(+ ,x 1)))\n(def step (x) (+ x 1))\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (step b)))\n    (g2 b)))\n",
			"(module mm (defmacro step (x) `(+ ,x 1)))\n(def step (x) (+ x 1))\n(def f (acc)\n  (->> acc\n    g1\n    step\n    g2))\n",
			all,
		),
		xafStCase(
			"bar-symbols-with-delimiters-kept-verbatim",
			"(def f (x)\n  (let ((a |x ; y|))\n    (let ((b (g |)| |\"| a)))\n      (+ a b))))\n",
			"(def f (x)\n  (let* ((a |x ; y|)\n         (b (g |)| |\"| a)))\n    (+ a b)))\n",
			all,
		),
		xafStCase(
			"bar-symbol-mentions-its-plain-name",
			"(def f (x)\n  (let* ((a (f1 x))\n         (b (g1 |a| a)))\n    (h b)))\n",
			"(def f (x)\n  (let* ((a (f1 x))\n         (b (g1 |a| a)))\n    (h b)))\n",
			all,
		),
		xafStCase(
			"multiline-bar-symbol-never-reindented",
			"(def f (x)\n  (let ((a |p;\n  q|))\n    (let ((b a))\n      (+ a b))))\n",
			"(def f (x)\n  (let* ((a |p;\n  q|)\n         (b a))\n    (+ a b)))\n",
			all,
		),
		alAnd(
			xafStCmtOk("comment-after-bar-with-quote", "(def f (x)\n  (list |a\"b| x)) ; real\n", all),
			func() any {
				return alAnd(
					func() any {
						s := " \t\r\npre|mid ; first  \r\n|escaped\\|;inside| ; second\n\"escaped\\\";inside\nnext\" ; third\n"
						ok := alEqual(xafCollectCmtsLoop(s, 0, alLen(s), nil), []any{"; first", "; second", "; third"})
						if alTruthy(ok) {
							return true
						} else {
							print("[FAIL] comment scanner token boundaries")
							return nil
						}
					}(),
					func() any {
						return alAnd(
							xafStParseErr("reject-unterminated-bar", "(def f () |abc)\n", all),
							func() any {
								return xafStParseErr("reject-dotted-vec-after-bar", "(def f () #(|a| . 2))\n", all)
							},
						)
					},
				)
			},
		),
		alAnd(
			xafStCase(
				"dot-is-ordinary-unless-penultimate-in-list",
				"(def f () (list '(. a) '(a . b c) #(. 1) '(a . b) '|.| '.))\n",
				"(def f () (list '(. a) '(a . b c) #(. 1) '(a . b) '|.| '.))\n",
				all,
			),
			func() any {
				return xafStCmtOk("comment-between-dot-and-tail", "(def f () '(a . ; c\n b))\n", all)
			},
		),
		func() any {
			ok := alAnd(
				xafAtomIsNumP("1.5"),
				func() any {
					return alAnd(
						xafAtomIsNumP("+1.5"),
						func() any {
							return alAnd(
								xafAtomIsNumP("-0.0"),
								func() any {
									return alAnd(
										xafAtomIsNumP("1e5"),
										func() any {
											return alAnd(
												xafAtomIsNumP("2E-3"),
												func() any {
													return alAnd(
														xafAtomIsNumP("-5"),
														func() any {
															return alAnd(
																xafAtomIsNumP("5"),
																func() any {
																	return ((!alTruthy(xafAtomIsNumP("+5"))) &&
																		(!alTruthy(xafAtomIsNumP("1."))) &&
																		(!alTruthy(xafAtomIsNumP(".5"))) &&
																		(!alTruthy(xafAtomIsNumP("1abc"))) &&
																		(!alTruthy(xafAtomIsNumP("-"))) &&
																		(!alTruthy(xafAtomIsNumP("1e"))) &&
																		(!alTruthy(xafAtomIsNumP("1.2.3"))) &&
																		(!alTruthy(xafAtomIsNumP("0x1f"))) &&
																		(!alTruthy(xafAtomIsNumP("1e+"))))
																},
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
			print(alCat(func() any { if alTruthy(ok) { return "  [PASS] " }; return "[FAIL] " }(), "number-grammar-matches-reader"))
			return ok
		}(),
		func() any {
			ok := (alEqual(xafBarLow("|X|"), "x") &&
				alEqual(xafBarLow("|nil|"), "|nil") &&
				alEqual(xafBarLow("|T|"), "t") &&
				alEqual(xafBarLow("|12|"), "|12") &&
				alEqual(xafBarLow("||"), "|") &&
				alEqual(xafBarLow("|.|"), "|.") &&
				alEqual(xafBarLow("|\\|12|"), "||12") &&
				alEqual(xafBarLow("|\\|nil|"), "||nil") &&
				alEqual(xafBarLow("|\\|.|"), "||.") &&
				alEqual(xafBarLow("|\\||"), "||") &&
				alEqual(xafBarLow("|\"foo\"|"), "|\"foo\"") &&
				alEqual(xafBarLow("|\\|\"foo\"|"), "||\"foo\"") &&
				alEqual(xafBarLow("|\"|"), "|\"") &&
				alEqual(xafBarLow("|a\\|b|"), "a|b") &&
				alEqual(xafBarLow("|a\\nb|"), "a\nb"))
			print(alCat(func() any { if alTruthy(ok) { return "  [PASS] " }; return "[FAIL] " }(), "bar-symbol-keys"))
			return ok
		}(),
		xafStCase(
			"no-thread-kw-macro-and-compiler-macros",
			"(def f (ctx x)\n  (let* ((mx (g1 x))\n         (nctx (xa-fnctx-upd ctx :slot 1 :maxslot mx)))\n    (cons 0 nctx)))\n(def g (obj x)\n  (let* ((v (h1 x))\n         (o2 (ext-upd obj :field v)))\n    (h2 o2)))\n",
			"(def f (ctx x)\n  (let* ((mx (g1 x))\n         (nctx (xa-fnctx-upd ctx :slot 1 :maxslot mx)))\n    (cons 0 nctx)))\n(def g (obj x)\n  (let* ((v (h1 x))\n         (o2 (ext-upd obj :field v)))\n    (h2 o2)))\n",
			all,
		),
		alAnd(
			xafStCase(
				"no-capture-quasiquote-quote-unquote-let",
				"(def f (a)\n  (let ((a 1) (b `',a))\n    (let ((c (+ a b)))\n      c)))\n",
				"(def f (a)\n  (let ((a 1) (b `',a))\n    (let ((c (+ a b)))\n      c)))\n",
				all,
			),
			func() any {
				return alAnd(
					xafStCase(
						"no-capture-nested-quasiquote-quote-unquote",
						"(def f (a)\n  (let ((a 1) (b ``',,a))\n    (let ((c (+ a b)))\n      c)))\n",
						"(def f (a)\n  (let ((a 1) (b ``',,a))\n    (let ((c (+ a b)))\n      c)))\n",
						all,
					),
					func() any {
						return xafStCase(
							"no-capture-explicit-quasiquote-quote-unquote",
							"(def f (a)\n  (let ((a 1) (b (quasiquote (quote (unquote a)))))\n    (let ((c (+ a b)))\n      c)))\n",
							"(def f (a)\n  (let ((a 1) (b (quasiquote (quote (unquote a)))))\n    (let ((c (+ a b)))\n      c)))\n",
							all,
						)
					},
				)
			},
		),
		alAnd(
			xafStCase(
				"no-thread-quasiquote-quote-unquote",
				"(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 `',a b)))\n",
				"(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 `',a b)))\n",
				all,
			),
			func() any {
				return xafStCase(
					"no-thread-nested-quasiquote-quote-unquote",
					"(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 ``',,a b)))\n",
					"(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 ``',,a b)))\n",
					all,
				)
			},
		),
		xafStCase(
			"param-uniq-containers-no-thread",
			"(def f ((v (!vec i64)) (m (!map str i64)) (p (pvec i64))) -> (!vec i64)\n  (let* (((u (!vec i64)) (vec-set v 0 (map-get-or m \"a\" 0)))\n         (x (pvec-get-or p 0 (vec-get-or u 0 (list-head-or nil 1)))))\n    (vec-set u 0 x)))\n",
			"(def f ((v (!vec i64)) (m (!map str i64)) (p (pvec i64))) -> (!vec i64)\n  (let* (((u (!vec i64)) (vec-set v 0 (map-get-or m \"a\" 0)))\n         (x (pvec-get-or p 0 (vec-get-or u 0 (list-head-or nil 1)))))\n    (vec-set u 0 x)))\n",
			all,
		),
		xafStCase(
			"stdlib-helpers-and-macros-exports",
			"(import macros)\n(def f (s m)\n  (let-result ((forms (parse-lisp-result s)))\n    (let-some ((v (map-get-opt m \"k\")))\n      (cons v forms))))\n",
			"(import macros)\n(def f (s m)\n  (let-result ((forms (parse-lisp-result s)))\n    (let-some ((v (map-get-opt m \"k\")))\n      (cons v forms))))\n",
			all,
		),
		alAnd(
			xafStCase(
				"preserve-shebang-line-on-rewrite",
				"#!/usr/bin/env alien-run\n;; doc\n(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n",
				"#!/usr/bin/env alien-run\n;; doc\n(def f (x)\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (+ a b)))\n",
				all,
			),
			func() any {
				return alAnd(
					xafStCase(
						"preserve-shebang-blank-and-weird-chars",
						"#!/usr/bin/env -S alien-run ; \"quote |bar\n\n; real comment\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n",
						"#!/usr/bin/env -S alien-run ; \"quote |bar\n\n; real comment\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n",
						all,
					),
					func() any {
						return alAnd(
							xafStCase(
								"preserve-shebang-only-no-newline",
								"#!/usr/bin/env alien-run",
								"#!/usr/bin/env alien-run",
								all,
							),
							func() any {
								return alAnd(
									xafStCase(
										"no-promote-leading-space-hashbang-atom",
										" #!/bin/sh\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n",
										"|#!/bin/sh|\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n",
										all,
									),
									func() any {
										return alAnd(
											xafStCase(
												"no-promote-leading-nl-hashbang-atom-with-bar-bs",
												"\n#!a|b\\c ; note\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n",
												"|#!a\\|b\\\\c| ; note\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n",
												all,
											),
											func() any {
												return xafStParseErr("reject-shebang-after-space-with-unclosed", " #!/bin/sh (\n(def f () 1)\n", all)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		),
		xafStAtomicGuards(),
		xafStShebangEofStdout(),
		xafStCliDiscoveryModes(),
		xafRunFoldSelfTests(),
		xafRunDiscoverSelfTests(),
		xafRunAuditRegressionTests(),
		xafRunWave2TypingSelfTests(),
		xafRunN08N09SelfTests(),
		xafRunWaveT7SelfTests(),
		xafRunWaveT9aSelfTests(),
		xafRunWaveT9bSelfTests(),
		xafRunWaveT9cSelfTests(),
		xafRunWaveT11SelfTests(),
	)
	if alTruthy(ok) {
		print("[PASS] alien-fmt self-test: 242/242 cases passed")
		return 0
	} else {
		print("[FAIL] alien-fmt self-test failed")
		panic("alien-fmt self-test failed")
	}
}

// Write formatted source bytes directly to stdout (fd 1) without appending an extraneous trailing newline.
// !caps: !io
func xafWriteStdout(s string) any {
	if (alLen(s) == 0) {
		return nil
	} else {
		return writeStdout(s)
	}
}

// Check via shell test whether a path is a symlink or non-regular file so `-i` refuses to clobber it.
// !caps: !exec
func xafNotRegularP(path string) bool {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"if [ -L \"$1\" ] || [ ! -f \"$1\" ]; then exit 0; else exit 1; fi",
			"_",
			path,
		},
		"",
	)
	return (nth(0, ex) == 0)
}

// POSIX shell prelude shared with alien/alien-run (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
// runs GNU `stat -c FMT` or the BSD `stat -f` translation, `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`),
// and `cp_mode` copies a mode (`chmod --reference`); the other helpers are unused here.
func xafShPortableFns() string {
	return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "
}

// Return the POSIX shell script that safely writes via temp-file + chmod + atomic rename with symlink/hardlink/RO guards.
func xafAtomicScript() string {
	return alCat("PATH=/usr/bin:/bin; ", xafShPortableFns(), "if [ -L \"$1\" ] || [ ! -f \"$1\" ]; then echo \"alien-fmt: refusing to overwrite symlink or non-regular file: $1\" >&2; exit 1; fi; if [ \"$(st %h -- \"$1\")\" != 1 ]; then echo \"alien-fmt: refusing to rewrite a file with multiple hard links (rename would break the link): $1\" >&2; exit 1; fi; case \"$(st %A -- \"$1\")\" in ??w*) ;; *) echo \"alien-fmt: refusing to overwrite a read-only file: $1\" >&2; exit 1;; esac; d=$(dirname -- \"$1\"); b=$(basename -- \"$1\"); t=$(mktemp -- \"$d/.${b}.fmt.XXXXXX\") || exit 1; cat > \"$t\" && cp_mode \"$1\" \"$t\" && mv_t \"$t\" \"$1\" || { rm -f -- \"$t\"; exit 1; }")
}

// Atomically replace a regular file in place with formatted output via `xaf-atomic-script`.
// !caps: (!fs !exec)
func xafWriteAtomic(path string, out string) bool {
	ex := sysExec([]any{"/bin/sh", "-c", xafAtomicScript(), "_", path}, out)
	rc := nth(0, ex)
	if (rc == 0) {
		return true
	} else {
		panic(alCat("alien-fmt write error for ", path, ": ", xafTrimRight(nth(2, ex))))
	}
}

// Format, check, or atomically rewrite each CLI input file while enforcing comment preservation.
// !caps: (!io !fs !exec)
func xafProcessFiles(files XafStrList, inPlace any, checkOnly any, flags []any, changedCnt int64) int64 {
	if (files == nil) {
		if (alTruthy(checkOnly) && (changedCnt > 0)) {
			panic(alCat("alien-fmt --check: ", alStr(changedCnt), " file(s) need formatting"))
		} else {
			return 0
		}
	} else {
		path := alHead(files)
		if (alTruthy(inPlace) && alTruthy(xafNotRegularP(path))) {
			panic(alCat("alien-fmt: refusing to format symlink or non-regular file in place: ", path))
		} else {
			src := readFile(path)
			ok, chg, out := xafFormatSource(src, flags)
			if (ok == nil) {
				panic(alCat("alien-fmt parse error in ", path, ": ", chg))
			} else if ((!(alEq(src, out))) && (!(alTruthy(xafCheckCommentsPreserved(src, out))))) {
				panic(alCat("alien-fmt internal error: comment drift in ", path))
			} else if alTruthy(checkOnly) {
				if alTruthy(chg) {
					print(alCat("[DIFF] ", path))
					return xafProcessFiles(alTail(files), inPlace, checkOnly, flags, alWrap((changedCnt + 1)))
				} else {
					return xafProcessFiles(alTail(files), inPlace, checkOnly, flags, changedCnt)
				}
			} else if alTruthy(inPlace) {
				if alTruthy(chg) {
					xafWriteAtomic(path, out)
					print(alCat("[FMT] ", path, " (", alStr(alLen(src)), " -> ", alStr(alLen(out)), " B)"))
					return xafProcessFiles(alTail(files), inPlace, checkOnly, flags, alWrap((changedCnt + 1)))
				} else {
					return xafProcessFiles(alTail(files), inPlace, checkOnly, flags, changedCnt)
				}
			} else {
				hasMore := (!(alTail(files) == nil))
				if (alTruthy(hasMore) && (alLen(out) > 0) && (!(alAt(out, -1) == 10))) {
					xafWriteStdout(alCat(out, "\n"))
				} else {
					xafWriteStdout(out)
				}
				return xafProcessFiles(alTail(files), inPlace, checkOnly, flags, changedCnt)
			}
		}
	}
}

// Collect all remaining arguments after `--` as literal file paths.
func xafParseCliFiles(args XafStrList, files XafStrList) XafStrList {
	if (args == nil) {
		return reverse(files)
	} else {
		return xafParseCliFiles(alTail(args), alCons(alHead(args), files))
	}
}

// Treat a following option as a missing discovery value, not as a prefix or number.
func xafDiscValueMissingP(args any) any {
	if (alTail(args) == nil) {
		return true
	} else {
		next := alHead(alTail(args))
		return (alEqual(next, "-i") ||
			alEqual(next, "-h") ||
			((alLen(next) >= 2) && (alAt(next, 0) == 45) && (alAt(next, 1) == 45)))
	}
}

// Parse CLI flags (`-i`, `--check`, `--self-test`, `--no-*`, `--fold-*`, `--discover-*`) and file arguments.
// Slot 6 of dcfg records explicit tuning (slots 4/5 track higher-order vs standard discovery), independently of the tuning values or the discovery mode.
func xafParseCli(args any, inPlace any, checkOnly any, selfTest any, flags any, dcfg any, files any) any {
	if (args == nil) {
		return []any{inPlace, checkOnly, selfTest, flags, reverse(files), dcfg}
	} else {
		a := alHead(args)
		if alEqual(a, "--") {
			return []any{inPlace, checkOnly, selfTest, flags, xafParseCliFiles(alTail(args), files), dcfg}
		} else if (alEqual(a, "-h") || alEqual(a, "--help")) {
			return []any{alSym("help"), nil, nil, flags, nil, dcfg}
		} else if (alEqual(a, "-i") || alEqual(a, "--in-place")) {
			return xafParseCli(alTail(args), true, checkOnly, selfTest, flags, dcfg, files)
		} else if alEqual(a, "--check") {
			return xafParseCli(alTail(args), inPlace, true, selfTest, flags, dcfg, files)
		} else if alEqual(a, "--self-test") {
			return xafParseCli(alTail(args), inPlace, checkOnly, true, flags, dcfg, files)
		} else if alEqual(a, "--no-letstar") {
			return xafParseCli(alTail(args), inPlace, checkOnly, selfTest, alPut(flags, 0, nil), dcfg, files)
		} else if alEqual(a, "--no-thread") {
			return xafParseCli(alTail(args), inPlace, checkOnly, selfTest, alPut(flags, 1, nil), dcfg, files)
		} else if alEqual(a, "--no-cond") {
			return xafParseCli(alTail(args), inPlace, checkOnly, selfTest, alPut(flags, 2, nil), dcfg, files)
		} else if alEqual(a, "--no-and") {
			return xafParseCli(alTail(args), inPlace, checkOnly, selfTest, alPut(flags, 3, nil), dcfg, files)
		} else if alEqual(a, "--fold-macros") {
			return xafParseCli(alTail(args), inPlace, checkOnly, selfTest, alPut(flags, 4, true), dcfg, files)
		} else if alEqual(a, "--fold-discovered") {
			return xafParseCli(
				alTail(args),
				inPlace,
				checkOnly,
				selfTest,
				[]any{nil, nil, nil, nil, true, true},
				dcfg,
				files,
			)
		} else if alEqual(a, "--discover-macros") {
			return xafParseCli(
				alTail(args),
				inPlace,
				checkOnly,
				selfTest,
				flags,
				alPut(alPut(dcfg, 0, true), 5, true),
				files,
			)
		} else if alEqual(a, "--discover-higher-order") {
			return xafParseCli(
				alTail(args),
				inPlace,
				checkOnly,
				selfTest,
				flags,
				alPut(alPut(dcfg, 0, true), 4, true),
				files,
			)
		} else if alEqual(a, "--discover-prefix") {
			if alTruthy(xafDiscValueMissingP(args)) {
				return []any{alSym("usage-error"), "--discover-prefix requires an argument", nil, flags, nil, dcfg}
			} else {
				pfx := alHead(alTail(args))
				if (!alTruthy(xafDiscValidPrefixP(pfx))) {
					return []any{alSym("usage-error"), alCat("invalid --discover-prefix: ", pfx), nil, flags, nil, dcfg}
				} else {
					return xafParseCli(
						alTail(alTail(args)),
						inPlace,
						checkOnly,
						selfTest,
						flags,
						alPut(alPut(dcfg, 1, pfx), 6, true),
						files,
					)
				}
			}
		} else if (alEqual(a, "--discover-min-gain") || alEqual(a, "--discover-max")) {
			if alTruthy(xafDiscValueMissingP(args)) {
				return []any{alSym("usage-error"), alCat(a, " requires an argument"), nil, flags, nil, dcfg}
			} else {
				ok, v := xafDiscParseNonnegInt(alHead(alTail(args)))
				if (ok == nil) {
					return []any{
						alSym("usage-error"),
						alCat("invalid ", a, ": ", alHead(alTail(args))),
						nil,
						flags,
						nil,
						dcfg,
					}
				} else {
					slot := func() any { if alEqual(a, "--discover-min-gain") { return 2 }; return 3 }()
					return xafParseCli(
						alTail(alTail(args)),
						inPlace,
						checkOnly,
						selfTest,
						flags,
						alPut(alPut(dcfg, slot, v), 6, true),
						files,
					)
				}
			}
		} else if ((alLen(a) > 1) && (alAt(a, 0) == 45)) {
			return []any{alSym("usage-error"), alCat("unknown option: ", a), nil, flags, nil, dcfg}
		} else {
			return xafParseCli(alTail(args), inPlace, checkOnly, selfTest, flags, dcfg, alCons(a, files))
		}
	}
}

// Return the one-line CLI usage summary for `alien-fmt`.
func xafUsageLine() string {
	return "Usage: alien-fmt [--self-test | -i | --check | --discover-macros | --discover-higher-order] [--no-letstar] [--no-thread] [--no-cond] [--no-and] [--fold-macros | --fold-discovered] [--discover-prefix <pfx>] [--discover-min-gain <n>] [--discover-max <n>] [--] <file.aln ...>"
}

// Print full CLI help text describing formatting, folding, and discovery options.
// !caps: !io
func xafPrintHelp() int64 {
	print(xafUsageLine())
	print("  -i, --in-place   Rewrite files in place (atomic rename; refuses symlinks, non-regular files,")
	print("                   read-only files and files with more than one hard link)")
	print("  --check          Report files that need formatting; exit 1 if any")
	print("  --self-test      Run the built-in self-test")
	print("  --fold-macros    Fold repeated shapes into lib/macros.aln (Tier 1) and in-file macros (Tier 2) calls")
	print("  --fold-discovered  Fold the macros defined at the top of the input (see --discover-macros) back into the code")
	print("  --discover-macros / --discover-higher-order  Choose one; cannot combine with -i, --check, or formatting flags")
	print("  --discover-prefix <pfx>, --discover-min-gain <n>, --discover-max <n>  Tune macro discovery")
	print("  --help, -h       Show this help message")
	return 0
}

// Reports CLI usage errors without a Lisp backtrace.
// !caps: !io
func xafCliError(msg string) int64 {
	printErr(alCat("alien-fmt: ", msg, " (try --help)"))
	return 2
}

// Parse argv using shared CLI defaults; discovery tracks explicit mode/tuning even when values equal defaults.
func xafCliConfig(args any) any {
	return xafParseCli(
		args,
		nil,
		nil,
		nil,
		[]any{true, true, true, true, nil, nil},
		[]any{nil, "auto-mac-", 25, 15, nil, nil, nil},
		nil,
	)
}

// Reject combinations that would silently ignore a requested CLI action or setting.
func xafCliModeError(inPlace any, checkOnly any, selfTest any, flags any, dcfg any, files any) any {
	formatting := alOr(
		(!(alTruthy(alAt(flags, 0)))),
		func() any {
			return alOr(
				(!(alTruthy(alAt(flags, 1)))),
				func() any {
					return alOr(
						(!(alTruthy(alAt(flags, 2)))),
						func() any {
							return alOr((!(alTruthy(alAt(flags, 3)))), func() any { return alAt(flags, 4) })
						},
					)
				},
			)
		},
	)
	discovery := alAt(dcfg, 0)
	tuning := alAt(dcfg, 6)
	if (alTruthy(selfTest) &&
		(alTruthy(inPlace) ||
			alTruthy(checkOnly) ||
			alTruthy(discovery) ||
			alTruthy(tuning) ||
			alTruthy(formatting) ||
			(!(files == nil)))) {
		return "--self-test cannot be combined with formatting, discovery, or file arguments"
	} else if (alTruthy(inPlace) && alTruthy(checkOnly)) {
		return "-i/--in-place and --check are mutually exclusive"
	} else if (alTruthy(alAt(dcfg, 4)) && alTruthy(alAt(dcfg, 5))) {
		return "--discover-macros and --discover-higher-order are mutually exclusive"
	} else if (alTruthy(tuning) && (!alTruthy(discovery))) {
		return "discovery tuning requires --discover-macros or --discover-higher-order"
	} else if (alTruthy(discovery) && (alTruthy(inPlace) || alTruthy(checkOnly) || alTruthy(formatting))) {
		return "macro discovery cannot be combined with -i/--in-place, --check, or formatting flags"
	} else if ((files == nil) &&
		(alTruthy(inPlace) || alTruthy(checkOnly) || alTruthy(discovery) || alTruthy(formatting))) {
		return "at least one input file is required"
	} else {
		return nil
	}
}

// Check self-test conflicts at the parser boundary to avoid recursively invoking the self-test on failure.
func xafStSelfTestConflictP(args any) any {
	cfg := xafCliConfig(alCons("--self-test", args))
	return alEqual(xafCliModeError(
		alAt(cfg, 0),
		alAt(cfg, 1),
		alAt(cfg, 2),
		alAt(cfg, 3),
		alAt(cfg, 5),
		alAt(cfg, 4),
	), "--self-test cannot be combined with formatting, discovery, or file arguments")
}

// Checks that discovery cannot mask a conflicting check, rewrite, fold, or self-test request.
// !caps: (!io !fs-ro !exec)
func xafStCliDiscoveryModes() any {
	self := sysReadlink("/proc/self/exe")
	rCheck := sysExec([]any{self, "--check", "--discover-macros", "unused.aln"}, "")
	rWrite := sysExec([]any{self, "-i", "--discover-higher-order", "unused.aln"}, "")
	rFold := sysExec([]any{self, "--fold-discovered", "--discover-macros", "unused.aln"}, "")
	rBoth := sysExec([]any{self, "--discover-macros", "--discover-higher-order", "unused.aln"}, "")
	rReversed := sysExec([]any{self, "--discover-higher-order", "--discover-macros", "unused.aln"}, "")
	rTuning := sysExec([]any{self, "--discover-prefix", "foo", "unused.aln"}, "")
	rEmpty := sysExec([]any{self, "--check"}, "")
	ok := alAnd(
		(nth(0, rCheck) == 2),
		func() any {
			return alAnd(
				(stringFind(nth(2, rCheck), "macro discovery cannot be combined", 0) >= 0),
				func() any {
					return alAnd(
						(nth(0, rWrite) == 2),
						func() any {
							return alAnd(
								(stringFind(nth(2, rWrite), "macro discovery cannot be combined", 0) >= 0),
								func() any {
									return alAnd(
										(nth(0, rFold) == 2),
										func() any {
											return alAnd(
												(stringFind(nth(2, rFold), "macro discovery cannot be combined", 0) >= 0),
												func() any {
													return alAnd(
														(nth(0, rBoth) == 2),
														func() any {
															return alAnd(
																(stringFind(nth(2, rBoth), "mutually exclusive", 0) >= 0),
																func() any {
																	return alAnd(
																		(nth(0, rReversed) == 2),
																		func() any {
																			return alAnd(
																				alEqual(nth(2, rReversed), nth(2, rBoth)),
																				func() any {
																					return alAnd(
																						(nth(0, rTuning) == 2),
																						func() any {
																							return alAnd(
																								(stringFind(nth(2, rTuning), "discovery tuning requires", 0) >= 0),
																								func() any {
																									return alAnd(
																										xafStSelfTestConflictP([]any{"--discover-macros"}),
																										func() any {
																											return alAnd(
																												xafStSelfTestConflictP([]any{"--no-letstar"}),
																												func() any {
																													return alAnd(
																														xafStSelfTestConflictP([]any{"--discover-prefix", "foo"}),
																														func() any {
																															return alAnd(
																																xafStSelfTestConflictP([]any{"--discover-min-gain", "25"}),
																																func() any {
																																	return ((nth(0, rEmpty) == 2) &&
																																		(stringFind(nth(2, rEmpty), "at least one input file is required", 0) >= 0))
																																},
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
	print(alCat(func() any { if alTruthy(ok) { return "  [PASS] " }; return "[FAIL] " }(), "cli-discovery-modes-and-empty-check"))
	return ok
}

// Top-level `alien-fmt` CLI entrypoint dispatching help, self-test, macro discovery, and file formatting.
// !caps: (!io !fs !exec !try)
func xaCliMain() int64 {
	argv := sysArgv()
	args := func() any { if (argv == nil) { return nil }; return alTail(argv) }()
	cfg := xafCliConfig(args)
	inPlace := alAt(cfg, 0)
	checkOnly := alAt(cfg, 1)
	selfTest := alAt(cfg, 2)
	flags := alAt(cfg, 3)
	files := alAt(cfg, 4)
	dcfg := alAt(cfg, 5)
	if alEq(inPlace, alSym("help")) {
		return xafPrintHelp()
	} else if alEq(inPlace, alSym("usage-error")) {
		return xafCliError(checkOnly)
	} else {
		err := xafCliModeError(inPlace, checkOnly, selfTest, flags, dcfg, files)
		if alTruthy(err) {
			return xafCliError(err)
		} else if alTruthy(selfTest) {
			return xafRunSelfTest()
		} else if (files == nil) {
			print(xafUsageLine())
			return 0
		} else if alTruthy(alAt(dcfg, 0)) {
			return xafDiscoverFiles(files, dcfg)
		} else {
			return xafProcessFiles(files, inPlace, checkOnly, flags, 0)
		}
	}
}

