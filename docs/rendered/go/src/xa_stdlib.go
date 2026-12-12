// [Alien pure view (go) | 161 fns, 0 structs | 0 effectful]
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
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case int:
		return int64(v)
	case float64:
		return int64(v)
	case string:
		var n int64
		neg := false
		i := 0
		if i < len(v) && v[i] == '-' { neg = true; i++ }
		for ; i < len(v) && v[i] >= '0' && v[i] <= '9'; i++ { n = n*10 + int64(v[i]-'0') }
		if neg { return -n }
		return n
	default:
		return 0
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
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alApply(fn any, args any) any { _ = args; return fn }

// Derives a literal "(" without embedding raw unbalanced parens in Stage-0 source strings.
func xaStdLparen() any {
	return stringRef("()", 0)
}

// Derives a literal ")" without embedding raw unbalanced parens in Stage-0 source strings.
func xaStdRparen() any {
	return stringRef("()", 1)
}

// Merges adjacent string pairs in one pass for O(N log N) balanced-tree string concatenation.
func xaStdJoinPass(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (alTail(xs) == nil) {
		return reverse(alCons(alHead(xs), acc))
	} else {
		m := alCat(alHead(xs), nth(1, xs))
		return xaStdJoinPass(alTail(alTail(xs)), alCons(m, acc))
	}
}

// Joins a list of string chunks in one linear O(N) pass via native string-join.
func xaStdJoinChunks(xs any) any {
	return stringJoin(xs, "")
}

// Reverses an accumulated chunk list and joins it in one linear O(N) pass via native string-join.
func xaStdJoinRev(rxs any) any {
	return stringJoin(reverse(rxs), "")
}

// Builds an indentation string in 8-space chunks then single spaces to minimize conses.
func xaStdSpacesLoop(n any, acc any) any {
	if (n <= 0) {
		return xaStdJoinRev(acc)
	} else if (n >= 8) {
		return xaStdSpacesLoop((n - 8), alCons("        ", acc))
	} else {
		return xaStdSpacesLoop((n - 1), alCons(" ", acc))
	}
}

// Returns a string of n ASCII spaces for pretty-printer indentation.
func xaStdSpaces(n any) any {
	return xaStdSpacesLoop(n, nil)
}

// Tail-recursively counts list elements for pretty-printer arity dispatch.
func xaStdListLenLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaStdListLenLoop(alTail(xs), (acc + 1))
	}
}

// Checks whether a value is nil-terminated so dotted pairs are formatted flat instead of as special forms.
func xaStdProperListP(v any) any {
	if (v == nil) {
		return true
	} else if pairp(v) {
		return xaStdProperListP(alTail(v))
	} else {
		return nil
	}
}

// Maps backslash, quote, newline, tab, and CR byte codes to Lisp string escapes; passes others through.
func xaStdEscChar(cc any, ch any) any {
	if alEqual(cc, 92) {
		return "\\\\"
	} else if alEqual(cc, 34) {
		return "\\\""
	} else if alEqual(cc, 10) {
		return "\\n"
	} else if alEqual(cc, 9) {
		return "\\t"
	} else if alEqual(cc, 13) {
		return "\\r"
	} else {
		return ch
	}
}

// Scans ahead to the next byte needing string escaping so plain runs can be sliced verbatim.
func xaStdEscRun(s any, idx any, lim any) any {
	if (idx >= lim) {
		return idx
	} else {
		cc := alAt(s, idx)
		if ((cc == 92) || (cc == 34) || (cc == 10) || (cc == 9) || (cc == 13)) {
			return idx
		} else {
			return xaStdEscRun(s, alWrap((idx + 1)), lim)
		}
	}
}

// Alternates raw string slices with escaped characters and appends the closing quote at lim.
func xaStdEscLoop(s any, idx any, lim any, acc any) any {
	e := xaStdEscRun(s, idx, lim)
	acc2 := func() any { if (e > idx) { return alCons(alSub(s, idx, e), acc) }; return acc }()
	if (e >= lim) {
		return xaStdJoinRev(alCons("\"", acc2))
	} else {
		return xaStdEscLoop(s, alWrap((e + 1)), lim, alCons(xaStdEscChar(alAt(s, e), nil), acc2))
	}
}

// Formats a string as a double-quoted, backslash-escaped Lisp literal.
func xaStdEscapeStr(s any) any {
	return xaStdEscLoop(s, 0, alLen(s), []any{"\""})
}

// Recognizes 2-element (quote x) lists so the formatter prints them concisely as 'x.
func xaStdIsQuoteForm(v any) any {
	if (pairp(v) == nil) {
		return nil
	} else {
		hd := alHead(v)
		if (!(alEqual(hd, alSym("quote")))) {
			return nil
		} else {
			tl := alTail(v)
			if (pairp(tl) == nil) {
				return nil
			} else {
				return (alTail(tl) == nil)
			}
		}
	}
}

// Splits a proper or improper list into (values reversed-elements final-tail) iteratively.
func xaStdCollectList(cur any, acc []any) ([]any, any) {
	if pairp(cur) {
		return xaStdCollectList(alTail(cur), alCons(alHead(cur), acc))
	} else {
		return acc, cur
	}
}

// Pushes formatter jobs in print order; tag 2 emits a leading space before its datum.
func xaStdPushRevElems(relems any, stk any) any {
	if (relems == nil) {
		return stk
	} else {
		itm := alHead(relems)
		nxt := alTail(relems)
		if (nxt == nil) {
			return alCons(alCons(1, itm), stk)
		} else {
			return xaStdPushRevElems(nxt, alCons(alCons(2, itm), stk))
		}
	}
}

// Formats a cons cell as 'x for quote forms or schedules its parenthesized/dotted elements on the worklist.
func xaStdFmtPair(item any, stk any, out any, lp any, rp any) any {
	if alTruthy(xaStdIsQuoteForm(item)) {
		return xaStdFmtLoop(alCons(alCons(1, nth(1, item)), stk), alCons("'", out), lp, rp)
	} else {
		relems, tail := xaStdCollectList(item, nil)
		s1 := alCons(alCons(0, rp), stk)
		s2 := xaStdFmtPairTail(tail, s1)
		s3 := xaStdPushRevElems(relems, s2)
		return xaStdFmtLoop(s3, alCons(lp, out), lp, rp)
	}
}

// Pushes " . " and a non-nil dotted tail onto the formatter worklist before the closing paren.
func xaStdFmtPairTail(tail any, stk any) any {
	if (tail == nil) {
		return stk
	} else {
		s1 := alCons(alCons(1, tail), stk)
		return alCons(alCons(0, " . "), s1)
	}
}

// Iterative formatter worklist: raw text (0), datum (1), or space then datum (2).
// Unknown runtime handles use builtin format-sexp.
func xaStdFmtLoop(stk any, out any, lp any, rp any) any {
	if (stk == nil) {
		return xaStdJoinRev(out)
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		tag := alHead(top)
		item := alTail(top)
		out1 := func() any { if (tag == 2) { return alCons(" ", out) }; return out }()
		if (tag == 0) {
			return xaStdFmtLoop(rem, alCons(item, out1), lp, rp)
		} else if (item == nil) {
			return xaStdFmtLoop(rem, alCons("nil", out1), lp, rp)
		} else if symbolp(item) {
			return xaStdFmtLoop(rem, alCons(xaStdSymRepr(alStr(item)), out1), lp, rp)
		} else if numberp(item) {
			return xaStdFmtLoop(rem, alCons(alStr(item), out1), lp, rp)
		} else if stringp(item) {
			return xaStdFmtLoop(rem, alCons(xaStdEscapeStr(item), out1), lp, rp)
		} else if pairp(item) {
			return xaStdFmtPair(item, rem, out1, lp, rp)
		} else {
			return xaStdFmtLoop(rem, alCons(formatSexp(item), out1), lp, rp)
		}
	}
}

// Tail-recursive single-line S-expression serializer safe on arbitrarily deep structures.
func xaStdFormatSexp(val any) any {
	lp := xaStdLparen()
	rp := xaStdRparen()
	job := alCons(1, val)
	return xaStdFmtLoop([]any{job}, nil, lp, rp)
}

// Pushes reversed subforms onto the pretty-printer stack with a shared column indent and separator.
func xaStdPushPrettyRev(ritems any, ind any, sep any, stk any) any {
	if (ritems == nil) {
		return stk
	} else {
		itm := alHead(ritems)
		__th_1 := stk
		__th_2 := alCons([]any{1, itm, ind}, __th_1)
		__th_3 := alCons([]any{0, sep, 0}, __th_2)
		return xaStdPushPrettyRev(alTail(ritems), ind, sep, __th_3)
	}
}

// Joins single-line representations of a defun body with spaces to test whether it fits in 88 columns.
func xaStdFmtDefunFlat(xs any, acc any) any {
	if (xs == nil) {
		return xaStdJoinRev(acc)
	} else {
		s := xaStdFormatSexp(alHead(xs))
		nxt := alTail(xs)
		if (nxt == nil) {
			return xaStdJoinRev(alCons(s, acc))
		} else {
			return xaStdFmtDefunFlat(nxt, alCons(" ", alCons(s, acc)))
		}
	}
}

// Formats (defun ...) flat when within 88 columns, otherwise breaks body forms at ind + 2.
func xaStdPrDefun(val any, ind any, stk any, out any, lp any, rp any) any {
	nm := xaStdFormatSexp(nth(1, val))
	ps := nth(2, val)
	body := alTail(alTail(alTail(val)))
	pstr := xaStdPrParams(ps, lp, rp)
	hdr := alCat(lp, alCat("defun ", alCat(nm, alCat(" ", pstr))))
	bflat := xaStdFmtDefunFlat(body, nil)
	flat := alCat(hdr, alCat(" ", alCat(bflat, rp)))
	totlen := (alLen(flat) + ind)
	if (totlen <= 88) {
		return xaStdPrLoop(stk, alCons(flat, out), lp, rp)
	} else {
		nind := (ind + 2)
		pad := alCat("\n", xaStdSpaces(nind))
		s1 := alCons([]any{0, rp, 0}, stk)
		s2 := xaStdPushPrettyRev(reverse(body), nind, pad, s1)
		return xaStdPrLoop(s2, alCons(hdr, out), lp, rp)
	}
}

// Formats a defun parameter list as () when empty instead of nil.
func xaStdPrParams(ps any, lp any, rp any) any {
	if (ps == nil) {
		return alCat(lp, rp)
	} else {
		return xaStdFormatSexp(ps)
	}
}

// Multi-line layout for let aligning bindings at ind + 6 and body forms at ind + 2.
func xaStdPrLet(val any, ind any, stk any, out any, lp any, rp any) any {
	bnds := nth(1, val)
	body := alTail(alTail(val))
	bindind := (ind + 6)
	bodyind := (ind + 2)
	bpad := alCat("\n", xaStdSpaces(bindind))
	pad := alCat("\n", xaStdSpaces(bodyind))
	s1 := alCons([]any{0, rp, 0}, stk)
	s2 := xaStdPushPrettyRev(reverse(body), bodyind, pad, s1)
	s3 := alCons([]any{0, rp, 0}, s2)
	s4 := xaStdPushPrettyRev(reverse(alTail(bnds)), bindind, bpad, s3)
	s5 := alCons([]any{1, alHead(bnds), bindind}, s4)
	open := alCat(lp, alCat("let ", lp))
	return xaStdPrLoop(s5, alCons(open, out), lp, rp)
}

// Multi-line layout for if placing the test at ind + 4 and then/else branches at ind + 2.
func xaStdPrIf(val any, ind any, stk any, out any, lp any, rp any) any {
	tst := nth(1, val)
	thn := nth(2, val)
	r3 := alTail(alTail(alTail(val)))
	pad := alCat("\n", xaStdSpaces((ind + 2)))
	s1 := alCons([]any{0, rp, 0}, stk)
	s2 := xaStdPrIfAlt(r3, (ind + 2), pad, s1)
	s3 := alCons([]any{1, thn, (ind + 2)}, s2)
	s4 := alCons([]any{0, pad, 0}, s3)
	s5 := alCons([]any{1, tst, (ind + 4)}, s4)
	open := alCat(lp, "if ")
	return xaStdPrLoop(s5, alCons(open, out), lp, rp)
}

// Pushes the optional else branch of an if form onto the pretty-printer worklist when present.
func xaStdPrIfAlt(r3 any, ind any, pad any, stk any) any {
	if (r3 == nil) {
		return stk
	} else {
		s1 := alCons([]any{1, alHead(r3), ind}, stk)
		return alCons([]any{0, pad, 0}, s1)
	}
}

// Generic multi-line layout placing each argument of a head form (progn/list/and/or/catch-return) at ind + 2.
func xaStdPrBlock(name any, items any, ind any, stk any, out any, lp any, rp any) any {
	nind := (ind + 2)
	pad := alCat("\n", xaStdSpaces(nind))
	s1 := alCons([]any{0, rp, 0}, stk)
	s2 := xaStdPushPrettyRev(reverse(items), nind, pad, s1)
	open := alCat(lp, name)
	return xaStdPrLoop(s2, alCons(open, out), lp, rp)
}

// Multi-line layout for while keeping the condition inline at ind + 7 and indenting body forms at ind + 2.
func xaStdPrWhile(val any, ind any, stk any, out any, lp any, rp any) any {
	cond := nth(1, val)
	body := alTail(alTail(val))
	nind := (ind + 2)
	pad := alCat("\n", xaStdSpaces(nind))
	s1 := alCons([]any{0, rp, 0}, stk)
	s2 := xaStdPushPrettyRev(reverse(body), nind, pad, s1)
	s3 := alCons([]any{1, cond, (ind + 7)}, s2)
	open := alCat(lp, "while ")
	return xaStdPrLoop(s3, alCons(open, out), lp, rp)
}

// Chooses between 88-column single-line output and form-specific multi-line layouts.
func xaStdPrDispatch(val any, ind any, stk any, out any, lp any, rp any) any {
	hd := alHead(val)
	n := xaStdListLenLoop(val, 0)
	if (alEqual(hd, alSym("defun")) && (n >= 4)) {
		return xaStdPrDefun(val, ind, stk, out, lp, rp)
	} else {
		flat := xaStdFormatSexp(val)
		totlen := (alLen(flat) + ind)
		if (totlen <= 88) {
			return xaStdPrLoop(stk, alCons(flat, out), lp, rp)
		} else if (alEqual(hd, alSym("let")) && (n >= 3) && pairp(nth(1, val))) {
			return xaStdPrLet(val, ind, stk, out, lp, rp)
		} else if (alEqual(hd, alSym("if")) && alEqual(n, 3)) {
			return xaStdPrIf(val, ind, stk, out, lp, rp)
		} else if (alEqual(hd, alSym("if")) && alEqual(n, 4)) {
			return xaStdPrIf(val, ind, stk, out, lp, rp)
		} else if (alEqual(hd, alSym("list")) && (n >= 4)) {
			return xaStdPrBlock("list", alTail(val), ind, stk, out, lp, rp)
		} else if (alEqual(hd, alSym("catch-return")) && (n >= 2)) {
			return xaStdPrBlock("catch-return", alTail(val), ind, stk, out, lp, rp)
		} else if (alEqual(hd, alSym("while")) && (n >= 3)) {
			return xaStdPrWhile(val, ind, stk, out, lp, rp)
		} else if (alEqual(hd, alSym("progn")) && (n >= 2)) {
			return xaStdPrBlock("progn", alTail(val), ind, stk, out, lp, rp)
		} else if (alEqual(hd, alSym("and")) && (n >= 3)) {
			return xaStdPrBlock("and", alTail(val), ind, stk, out, lp, rp)
		} else if (alEqual(hd, alSym("or")) && (n >= 3)) {
			return xaStdPrBlock("or", alTail(val), ind, stk, out, lp, rp)
		} else {
			return xaStdPrLoop(stk, alCons(flat, out), lp, rp)
		}
	}
}

// Iterative worklist driver (tag 0 = raw text, tag 1 = form + indent) for 88-column pretty-printing.
func xaStdPrLoop(stk any, out any, lp any, rp any) any {
	if (stk == nil) {
		return xaStdJoinRev(out)
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		tag := alHead(top)
		val := nth(1, top)
		ind := nth(2, top)
		if alEqual(tag, 0) {
			return xaStdPrLoop(rem, alCons(val, out), lp, rp)
		} else if (pairp(val) == nil) {
			return xaStdPrLoop(rem, alCons(xaStdFormatSexp(val), out), lp, rp)
		} else if (xaStdProperListP(val) == nil) {
			return xaStdPrLoop(rem, alCons(xaStdFormatSexp(val), out), lp, rp)
		} else {
			return xaStdPrDispatch(val, ind, rem, out, lp, rp)
		}
	}
}

// Pretty-prints top-level forms separated by blank lines with a single trailing newline.
func xaStdFormatProgLoop(forms any, acc any, lp any, rp any) any {
	if (forms == nil) {
		return xaStdJoinRev(alCons("\n", acc))
	} else {
		job := []any{1, alHead(forms), 0}
		fstr := xaStdPrLoop([]any{job}, nil, lp, rp)
		nxt := alTail(forms)
		if (nxt == nil) {
			return xaStdFormatProgLoop(nxt, alCons(fstr, acc), lp, rp)
		} else {
			return xaStdFormatProgLoop(nxt, alCons("\n\n", alCons(fstr, acc)), lp, rp)
		}
	}
}

// Formats a list of top-level forms into an 88-column program string, or "" when empty.
func xaStdFormatProgram(forms any) any {
	if (forms == nil) {
		return ""
	} else {
		lp := xaStdLparen()
		rp := xaStdRparen()
		return xaStdFormatProgLoop(forms, nil, lp, rp)
	}
}

// Recognizes ASCII whitespace bytes (space, LF, tab, CR) for the Lisp tokenizer.
func xaStdIsWs(cc any) any {
	return ((cc == 32) || (cc == 10) || (cc == 9) || (cc == 13))
}

// Advances past contiguous ASCII whitespace in a tight 3-argument loop (Stage-0 compliant).
func xaStdSkipWs(s string, idx int64, n int64) int64 {
	if (idx >= n) {
		return idx
	} else {
		cc := alAt(s, idx)
		if ((cc == 32) || (cc == 10) || (cc == 9) || (cc == 13)) {
			return xaStdSkipWs(s, alWrap((idx + 1)), n)
		} else {
			return idx
		}
	}
}

// Recognizes whitespace and punctuation that terminate a bare atom. The mask marks bytes
// 9, 10, 13, 32, 34, 39, 40, 41, 44, 59; backtick (96) is outside fixnum-mask range.
func xaStdIsDelim(cc any) any {
	return (((cc < 60) && (!((alShr(576482214255011328, cc) & 1) == 0))) || (cc == 96))
}

// Advances past a ';' line comment up to (without consuming) the terminating LF or EOF.
func xaStdSkipComment(s any, idx any, n any) any {
	end := stringFind(s, "\n", idx)
	if (end < 0) {
		return n
	} else {
		return end
	}
}

// Scans from after a bare atom's first byte to its delimiter or EOF, with inlined delimiter test.
func xaStdScanAtom(s string, idx int64, n int64) int64 {
	if (idx >= n) {
		return idx
	} else {
		cc := alAt(s, idx)
		if (cc > 96) {
			return xaStdScanAtom(s, alWrap((idx + 1)), n)
		} else if (cc >= 60) {
			if (cc == 96) {
				return idx
			} else {
				return xaStdScanAtom(s, alWrap((idx + 1)), n)
			}
		} else if ((alShr(576482214255011328, cc) & 1) == 0) {
			return xaStdScanAtom(s, alWrap((idx + 1)), n)
		} else {
			return idx
		}
	}
}

// Decodes single-character escape codes (n, t, r, ", \), passing unrecognized escaped chars literally.
func xaStdUnesc(ch any) any {
	if alEqual(ch, "n") {
		return "\n"
	} else if alEqual(ch, "t") {
		return "\t"
	} else if alEqual(ch, "r") {
		return "\r"
	} else if alEqual(ch, "\"") {
		return "\""
	} else if alEqual(ch, "\\") {
		return "\\"
	} else {
		return ch
	}
}

// Scans a string or |symbol| body up to its closing delimiter or backslash without allocating slices.
func xaStdScanRun(s any, idx any, n any, term any) any {
	if (idx >= n) {
		return idx
	} else {
		cc := alAt(s, idx)
		if ((cc == term) || (cc == 92)) {
			return idx
		} else {
			return xaStdScanRun(s, alWrap((idx + 1)), n, term)
		}
	}
}

// Scans a delimited string (34) or |symbol| (124) into (values next-idx text), or (values nil msg) if unterminated.
func xaStdScanStr(s string, idx int64, n int64, acc []any, term int64) (*int64, string) {
	e := xaStdScanRun(s, idx, n, term)
	acc2 := func() any { if (e > idx) { return alCons(alSub(s, idx, e), acc) }; return acc }()
	if (alWrap((e + 1)) >= n) {
		if ((e < n) && (alAt(s, e) == term)) {
			return alWrap((e + 1)), xaStdJoinRev(acc2)
		} else {
			return xaStdUnclosedToken(term)
		}
	} else if (alAt(s, e) == term) {
		return alWrap((e + 1)), xaStdJoinRev(acc2)
	} else {
		return xaStdScanStr(
			s,
			alWrap((e + 2)),
			n,
			alCons(xaStdUnesc(stringRef(s, alWrap((e + 1)))), acc2),
			term,
		)
	}
}

// Consumes one backslash-escaped character; kept for bootstrap stdlib parity (xa-std-scan-str is self-tail-recursive).
func xaStdScanStrEsc(s string, idx int64, n int64, acc []any, term int64) (*int64, string) {
	return xaStdScanStr(
		s,
		alWrap((idx + 2)),
		n,
		alCons(xaStdUnesc(stringRef(s, alWrap((idx + 1)))), acc),
		term,
	)
}

// Slices one delimited token with no temporary chunk list on the common unescaped path.
func xaStdReadDelimited(s string, idx int64, n int64, term int64) (*int64, string) {
	end := xaStdScanRun(s, idx, n, term)
	if (end >= n) {
		return xaStdUnclosedToken(term)
	} else if (alAt(s, end) == term) {
		return alWrap((end + 1)), alSub(s, idx, end)
	} else if (alWrap((end + 1)) >= n) {
		return xaStdUnclosedToken(term)
	} else {
		return xaStdScanStr(
			s,
			alWrap((end + 2)),
			n,
			alCons(xaStdUnesc(stringRef(s, alWrap((end + 1)))), func() any { if (end > idx) { return []any{alSub(s, idx, end)} }; return nil }()),
			term,
		)
	}
}

// Reads one string token, preserving its case and bytes.
func xaStdTokStr(s string, idx int64, n int64) (*int64, string) {
	return xaStdReadDelimited(s, idx, n, 34)
}

// Reads one bar symbol token; the caller interns the text after a successful read.
func xaStdTokBar(s string, idx int64, n int64) (*int64, string) {
	return xaStdReadDelimited(s, idx, n, 124)
}

// Advances from the start of a comment's body to EOF or the next line.
func xaStdTokComment(s string, idx int64, n int64) int64 {
	end := xaStdSkipComment(s, idx, n)
	if (end < n) {
		return alWrap((end + 1))
	} else {
		return n
	}
}

// Selects the same diagnostic at EOF whether or not the token contained escapes.
func xaStdUnclosedToken(term int64) (*int64, string) {
	return nil, func() any { if (term == 34) { return "Unterminated string literal" }; return "Unterminated |symbol|" }()
}

// Checks the suffix for lexical errors, which take precedence over an earlier structural error.
// Kept under the tokenizer's name so an older compiler can bootstrap this stdlib.
func xaStdTokLoop(s string, idx int64, n int64, msg string) []any {
	if (idx >= n) {
		return []any{alSym("err"), msg}
	} else {
		cc := alAt(s, idx)
		next := alWrap((idx + 1))
		if (cc == 59) {
			return xaStdTokLoop(s, xaStdSkipComment(s, next, n), n, msg)
		} else if ((cc == 34) || (cc == 124)) {
			nidx, sv := xaStdReadDelimited(s, next, n, cc)
			if (nidx == nil) {
				return []any{alSym("err"), sv}
			} else {
				return xaStdTokLoop(s, nidx, n, msg)
			}
		} else if ((cc == 44) && (next < n) && (alAt(s, next) == 64)) {
			return xaStdTokLoop(s, alWrap((next + 1)), n, msg)
		} else if alTruthy(xaStdIsDelim(cc)) {
			return xaStdTokLoop(s, next, n, msg)
		} else {
			return xaStdTokLoop(s, xaStdScanAtom(s, next, n), n, msg)
		}
	}
}

// Checks that every byte in [idx, n) is an ASCII decimal digit '0'..'9'.
func xaStdAllDigits(s string, idx int64, n int64) bool {
	if (idx >= n) {
		return true
	} else {
		cc := alAt(s, idx)
		if ((cc < 48) || (cc > 57)) {
			return nil
		} else {
			return xaStdAllDigits(s, alWrap((idx + 1)), n)
		}
	}
}

// Recognizes base-10 integer literals (optional leading '-' followed by one or more digits).
func xaStdIsIntStr(s string) bool {
	n := alLen(s)
	return ((n > 0) &&
		alTruthy(xaStdAllDigits(s, func() any { if ((n > 1) && (alAt(s, 0) == 45)) { return 1 }; return 0 }(), n)))
}

// ---- f64 literal syntax ----
// An atom token is an f64 literal iff it is  [+-]? DIGITS ( "." DIGITS )? ( [eE] [+-]? DIGITS )?  with at least one of
// the fraction / the exponent present and nothing left over (1.5  -0.5  1e5  1.0e+22  2E-3).  "1." ".5" "1e" "e5"
// "1.2.3" "0x1f" "a.b" "1/2" stay symbols; inf / nan have no literal.  Value: xa-std-f64-parse (correctly rounded).
// Validates an optional [eE][+-]?DIGITS exponent suffix, returning -1 if malformed or i unchanged if absent.
func xaStdFlExpEnd(s any, i any, n any) any {
	if ((i < n) && (alEqual(alAt(s, i), 101) || alEqual(alAt(s, i), 69))) {
		j := func() any { if (((i + 1) < n) && (alEqual(alAt(s, (i + 1)), 45) || alEqual(alAt(s, (i + 1)), 43))) { return (i + 2) }; return (i + 1) }()
		k := xaStdF64ScanDigits(s, j, n)
		if alEqual(k, j) {
			return -1
		} else {
			return k
		}
	} else {
		return i
	}
}

// Tests whether an atom matches the exact f64 literal grammar (digits with fraction and/or exponent).
func xaStdFlLitP(s any) any {
	n := alLen(s)
	c0 := func() any { if (n > 0) { return alAt(s, 0) }; return 0 }()
	i1 := func() any { if (alEqual(c0, 45) || alEqual(c0, 43)) { return 1 }; return 0 }()
	e1 := xaStdF64ScanDigits(s, i1, n)
	if alEqual(e1, i1) {
		return nil
	} else {
		dot := ((e1 < n) && alEqual(alAt(s, e1), 46))
		e2 := func() any { if alTruthy(dot) { return xaStdF64ScanDigits(s, (e1 + 1), n) }; return e1 }()
		if (alTruthy(dot) && alEqual(e2, (e1 + 1))) {
			return nil
		} else {
			e3 := xaStdFlExpEnd(s, e2, n)
			return alAnd(alEqual(e3, n), func() any { return alOr(dot, func() any { return (e3 > e2) }) })
		}
	}
}

// Folds up to 18 ASCII decimal digits directly from s[idx..end) without slicing; returns -1 on any non-digit.
func xaStdParseFixnum(s string, idx int64, end int64, acc int64) int64 {
	if (idx >= end) {
		return acc
	} else {
		d := alWrap((alAt(s, idx) - 48))
		if ((d >= 0) && (d <= 9)) {
			return xaStdParseFixnum(s, alWrap((idx + 1)), end, alWrap((alWrap((acc * 10)) + d)))
		} else {
			return -1
		}
	}
}

// Converts an atom span with zero heap allocation for t, nil, +, -, and <=18-digit fixnums.
func xaStdParseAtom(s any, idx any, end any, cc any) any {
	n := alWrap((end - idx))
	if ((cc >= 48) && (cc <= 57)) {
		if (n == 1) {
			return alWrap((cc - 48))
		} else if (n <= 18) {
			v := xaStdParseFixnum(s, alWrap((idx + 1)), end, alWrap((cc - 48)))
			if (v >= 0) {
				return v
			} else {
				text := alSub(s, idx, end)
				if alTruthy(xaStdFlLitP(text)) {
					return xaStdF64Parse(text)
				} else {
					return alSym(text)
				}
			}
		} else {
			text := alSub(s, idx, end)
			if alTruthy(xaStdIsIntStr(text)) {
				return alInt(text)
			} else if alTruthy(xaStdFlLitP(text)) {
				return xaStdF64Parse(text)
			} else {
				return alSym(text)
			}
		}
	} else if (cc == 45) {
		if (n == 1) {
			return alSym("-")
		} else if (n <= 19) {
			v := xaStdParseFixnum(s, alWrap((idx + 1)), end, 0)
			if (v >= 0) {
				return alWrap((0 - v))
			} else {
				text := alSub(s, idx, end)
				if alTruthy(xaStdFlLitP(text)) {
					return xaStdF64Parse(text)
				} else {
					return alSym(text)
				}
			}
		} else {
			text := alSub(s, idx, end)
			if alTruthy(xaStdIsIntStr(text)) {
				return alInt(text)
			} else if alTruthy(xaStdFlLitP(text)) {
				return xaStdF64Parse(text)
			} else {
				return alSym(text)
			}
		}
	} else if ((n == 1) && ((cc == 116) || (cc == 84))) {
		return true
	} else if ((n == 3) &&
		((cc == 110) || (cc == 78)) &&
		alTruthy(func() any {
			c1 := alAt(s, alWrap((idx + 1)))
			c2 := alAt(s, alWrap((idx + 2)))
			return (((c1 == 105) || (c1 == 73)) && ((c2 == 108) || (c2 == 76)))
		}())) {
		return nil
	} else if (cc == 43) {
		if (n == 1) {
			return alSym("+")
		} else {
			text := alSub(s, idx, end)
			if alTruthy(xaStdFlLitP(text)) {
				return xaStdF64Parse(text)
			} else {
				return alSym(text)
			}
		}
	} else if ((n == 1) && (cc == 46)) {
		return xaStdDotMarker()
	} else {
		return alSym(alSub(s, idx, end))
	}
}

// Wraps a datum in accumulated reader-prefix symbols (quote/quasiquote/unquote*) from innermost out.
func xaStdWrapQuotes(val any, pfxs any) any {
	if (pfxs == nil) {
		return val
	} else {
		return xaStdWrapQuotes([]any{alHead(pfxs), val}, alTail(pfxs))
	}
}

// A bare unescaped "." token is read as the dotted-pair marker: an f64 NaN, a value no other token can produce (there is
// no NaN literal). Where it is not the penultimate item of a list it turns back into the symbol '.; the quoted token
// |.| and (quote .) are ordinary symbols and never mark a dot.
func xaStdDotMarker() any {
	return (f64(0) / f64(0))
}

// Identifies the NaN dotted-pair sentinel via x != x (unique because NaN has no reader literal).
func xaStdDotP(x any) any {
	if f64p(x) {
		return (!(x == x))
	} else {
		return nil
	}
}

// Restores a dotted-pair sentinel to the ordinary symbol '. when not acting as a cons separator.
func xaStdUndot(x any) any {
	if alTruthy(xaStdDotP(x)) {
		return alSym(".")
	} else {
		return x
	}
}

// Reverses accumulated frame elements into forward order while turning any stray dot sentinels into '.
func xaStdFixDots(ritems any, acc any) any {
	if (ritems == nil) {
		return acc
	} else {
		return xaStdFixDots(alTail(ritems), alCons(xaStdUndot(alHead(ritems)), acc))
	}
}

// Folds reversed head items onto an explicit dotted tail while normalizing any stray dot sentinels.
func xaStdBuildListRev(ritems any, acc any) any {
	if (ritems == nil) {
		return acc
	} else {
		return xaStdBuildListRev(alTail(ritems), alCons(xaStdUndot(alHead(ritems)), acc))
	}
}

// Checks whether a reversed frame has >= 3 items with a bare dot sentinel in penultimate position.
func xaStdDotPenultP(ritems any) any {
	return alAnd(
		pairp(ritems),
		func() any {
			return alAnd(
				pairp(alTail(ritems)),
				func() any {
					return alAnd(pairp(alTail(alTail(ritems))), func() any { return xaStdDotP(nth(1, ritems)) })
				},
			)
		},
	)
}

// Closes a (...) frame into a dotted pair list when penultimate is a bare dot, else a proper list.
func xaStdCloseList(ritems any) any {
	if alTruthy(xaStdDotPenultP(ritems)) {
		return xaStdBuildListRev(alTail(alTail(ritems)), xaStdUndot(alHead(ritems)))
	} else {
		return xaStdFixDots(ritems, nil)
	}
}

// Closes a vector after the caller has rejected dotted-pair syntax.
func xaStdCloseVec(items []any) any {
	return alApply(vec, xaStdFixDots(items, nil))
}

// Constructs the active frame's value: dot-free frames use native reverse directly without scanning for sentinels.
func xaStdCloseFrame(kind int64, items []any) any {
	if (kind == 1) {
		return reverse(items)
	} else if (kind == 2) {
		return alApply(vec, reverse(items))
	} else if (kind == 5) {
		return xaStdCloseList(items)
	} else {
		return xaStdCloseVec(items)
	}
}

// Finalizes the top-level frame or reports an unmatched opening delimiter or prefix.
func xaStdParseEnd(items any, pfx any, parents any) []any {
	if ((!(parents == nil)) || (!(pfx == nil))) {
		return []any{alSym("err"), "Unclosed '(' or '#(' or dangling quote"}
	} else {
		return []any{alSym("ok"), xaStdFixDots(items, nil)}
	}
}

// Wraps pending prefixes and adds a non-dot value to the current frame (kept for bootstrap stdlib parity).
func xaStdAttach(val any, s string, idx int64, n int64, items any, pfx any, kind int64, parents any) []any {
	v := func() any { if (pfx == nil) { return val }; return xaStdWrapQuotes(val, pfx) }()
	return xaStdParseLoop(s, idx, n, alCons(v, items), nil, kind, parents)
}

// Closes the active frame (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack).
func xaStdParseRparen(s string, idx int64, n int64, items any, pfx any, kind int64, parents any) []any {
	if (parents == nil) {
		return xaStdTokLoop(s, idx, n, "Unexpected ')'")
	} else if (!(pfx == nil)) {
		return xaStdTokLoop(s, idx, n, "Dangling quote before ')'")
	} else if ((kind == 6) && alTruthy(xaStdDotPenultP(items))) {
		return xaStdTokLoop(s, idx, n, "Dotted pair syntax not allowed inside vector literal")
	} else {
		val := xaStdCloseFrame(kind, items)
		parent := alHead(parents)
		head := alHead(parent)
		ppfx := alTail(parent)
		v := func() any { if (ppfx == nil) { return val }; return xaStdWrapQuotes(val, ppfx) }()
		return xaStdParseLoop(s, idx, n, alCons(v, alTail(head)), nil, alHead(head), alTail(parents))
	}
}

// Reads an escaped string or symbol (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack).
func xaStdParseDelimited(s string, idx int64, n int64, items any, pfx any, kind int64, parents any, cc int64) []any {
	nidx, sv := xaStdReadDelimited(s, idx, n, cc)
	if (nidx == nil) {
		return []any{alSym("err"), sv}
	} else {
		val := func() any { if (cc == 124) { return alSym(sv) }; return sv }()
		v := func() any { if (pfx == nil) { return val }; return xaStdWrapQuotes(val, pfx) }()
		return xaStdParseLoop(s, nidx, n, alCons(v, items), nil, kind, parents)
	}
}

// Reads directly into reversed frame elements; bit 2 of kind marks frames containing a bare '.' sentinel.
// Strictly self-tail-recursive so Wasm32 `--wasm-no-tail-call` parses arbitrarily large inputs in O(1) stack.
func xaStdParseLoop(s string, idx int64, n int64, items any, pfx any, kind int64, parents any) []any {
	idx_2 := xaStdSkipWs(s, idx, n)
	if (idx_2 >= n) {
		if ((parents == nil) && (pfx == nil) && (kind == 0)) {
			return []any{alSym("ok"), reverse(items)}
		} else {
			return xaStdParseEnd(items, pfx, parents)
		}
	} else {
		cc := alAt(s, idx_2)
		next := alWrap((idx_2 + 1))
		if (cc == 40) {
			return xaStdParseLoop(s, next, n, nil, nil, 1, alCons(alCons(alCons(kind, items), pfx), parents))
		} else if (cc == 41) {
			if (parents == nil) {
				return xaStdTokLoop(s, next, n, "Unexpected ')'")
			} else if (!(pfx == nil)) {
				return xaStdTokLoop(s, next, n, "Dangling quote before ')'")
			} else if ((kind == 6) && alTruthy(xaStdDotPenultP(items))) {
				return xaStdTokLoop(s, next, n, "Dotted pair syntax not allowed inside vector literal")
			} else {
				val := xaStdCloseFrame(kind, items)
				parent := alHead(parents)
				head := alHead(parent)
				ppfx := alTail(parent)
				v := func() any { if (ppfx == nil) { return val }; return xaStdWrapQuotes(val, ppfx) }()
				return xaStdParseLoop(s, next, n, alCons(v, alTail(head)), nil, alHead(head), alTail(parents))
			}
		} else if (cc == 59) {
			return xaStdParseLoop(s, xaStdSkipComment(s, next, n), n, items, pfx, kind, parents)
		} else if ((cc == 35) && (next < n) && (alAt(s, next) == 40)) {
			return xaStdParseLoop(
				s,
				alWrap((next + 1)),
				n,
				nil,
				nil,
				2,
				alCons(alCons(alCons(kind, items), pfx), parents),
			)
		} else if (cc == 39) {
			return xaStdParseLoop(s, next, n, items, alCons(alSym("quote"), pfx), kind, parents)
		} else if (cc == 96) {
			return xaStdParseLoop(s, next, n, items, alCons(alSym("quasiquote"), pfx), kind, parents)
		} else if (cc == 44) {
			if ((next < n) && (alAt(s, next) == 64)) {
				return xaStdParseLoop(
					s,
					alWrap((next + 1)),
					n,
					items,
					alCons(alSym("unquote-splicing"), pfx),
					kind,
					parents,
				)
			} else {
				return xaStdParseLoop(s, next, n, items, alCons(alSym("unquote"), pfx), kind, parents)
			}
		} else if ((cc == 34) || (cc == 124)) {
			nidx, sv := xaStdReadDelimited(s, next, n, cc)
			if (nidx == nil) {
				return []any{alSym("err"), sv}
			} else {
				val := func() any { if (cc == 124) { return alSym(sv) }; return sv }()
				v := func() any { if (pfx == nil) { return val }; return xaStdWrapQuotes(val, pfx) }()
				return xaStdParseLoop(s, nidx, n, alCons(v, items), nil, kind, parents)
			}
		} else {
			end := xaStdScanAtom(s, next, n)
			if ((end == next) && (cc == 46)) {
				if (pfx == nil) {
					return xaStdParseLoop(s, end, n, alCons(xaStdDotMarker(), items), nil, (kind | 4), parents)
				} else {
					return xaStdParseLoop(s, end, n, alCons(xaStdWrapQuotes(alSym("."), pfx), items), nil, kind, parents)
				}
			} else {
				val := xaStdParseAtom(s, idx_2, end, cc)
				v := func() any { if (pfx == nil) { return val }; return xaStdWrapQuotes(val, pfx) }()
				return xaStdParseLoop(s, end, n, alCons(v, items), nil, kind, parents)
			}
		}
	}
}

// Pure shared reader core, skipping a line-0 shebang and returning #(ok forms) or #(err msg).
func xaStdParseLispTry(src any) []any {
	n := alLen(src)
	start := func() any { if ((n >= 2) && alTruthy(stringEqAt(src, 0, "#!"))) { return xaStdTokComment(src, 2, n) }; return 0 }()
	return xaStdParseLoop(src, start, n, nil, nil, 0, nil)
}

// Tail-recursive Lisp reader that raises the shared reader's syntax diagnostic.
func xaStdParseLisp(src any) []any {
	r := xaStdParseLispTry(src)
	if alEq(alVecRef(r, 0), alSym("ok")) {
		return alVecRef(r, 1)
	} else {
		panic(alVecRef(r, 1))
	}
}

// ---- Symbol printing: |bars| only when the plain name would not read back as the same symbol ----
// A plain symbol prints as its name. A name that is empty, "nil", integer-like (xa-std-is-int-str), float-like (xa-std-fl-lit-p), ".",
// starts with "#", or contains whitespace / ( ) ; ' " ` , | \ prints as |name| with "|" and "\" escaped
// as \| and \\ (every other byte raw). Both readers read |...| (at the start of a token) as that symbol.
// Tests whether a byte requires bar quoting, using the same delimiter set as the reader.
func xaStdSymBadChar(cc any) any {
	return alOr(xaStdIsDelim(cc), func() any { return ((cc == 124) || (cc == 92)) })
}

// Scans a symbol's bytes to detect any character that forces |...| bar-quoting.
func xaStdSymScan(s any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaStdSymBadChar(alAt(s, i))) {
		return true
	} else {
		return xaStdSymScan(s, (i + 1), n)
	}
}

// Decides whether a symbol must print with bars to round-trip as a symbol.
func xaStdSymNeedsBar(s any) any {
	n := alLen(s)
	cc := func() any { if (n == 0) { return 0 }; return alAt(s, 0) }()
	return alOr(
		(n == 0),
		func() any {
			return alOr(
				(cc == 35),
				func() any {
					return alOr(
						((cc == 46) && (n == 1)),
						func() any {
							return alOr(
								alEqual(s, "nil"),
								func() any {
									return alOr(
										alAnd(
											((cc == 45) || (cc == 43) || ((cc >= 48) && (cc <= 57))),
											func() any {
												return alOr(xaStdIsIntStr(s), func() any { return xaStdFlLitP(s) })
											},
										),
										func() any {
											return xaStdSymScan(s, 0, n)
										},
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

// Scans ahead inside a bar-quoted symbol name to the next '|' or '\' requiring a backslash escape.
func xaStdSymBarRun(s any, i any, n any) any {
	if (i >= n) {
		return i
	} else {
		cc := alAt(s, i)
		if (alEqual(cc, 124) || alEqual(cc, 92)) {
			return i
		} else {
			return xaStdSymBarRun(s, (i + 1), n)
		}
	}
}

// Wraps a symbol name in |...| while escaping only '|' and '\' and slicing plain spans verbatim.
func xaStdSymBarEsc(s any, i any, n any, acc any) any {
	e := xaStdSymBarRun(s, i, n)
	acc2 := func() any { if (e > i) { return alCons(alSub(s, i, e), acc) }; return acc }()
	if (e >= n) {
		return xaStdJoinRev(alCons("|", acc2))
	} else {
		return xaStdSymBarEsc(
			s,
			(e + 1),
			n,
			alCons(func() any { if alEqual(alAt(s, e), 124) { return "\\|" }; return "\\\\" }(), acc2),
		)
	}
}

// Returns a symbol's round-trip-safe printed form, bar-quoting only when plain syntax would misparse.
func xaStdSymRepr(s any) any {
	if alTruthy(xaStdSymNeedsBar(s)) {
		return xaStdSymBarEsc(s, 0, alLen(s), []any{"|"})
	} else {
		return s
	}
}

// ---- exact big-integer helper for the f64 parser fallback (f64 -> text is native: Ryu in the runtime, rt_ryu) ----
// Tail-recursive exponentiation by squaring for exact BigInt powers of 2 and 10.
func xaStdPow(b any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else if alEqual(alMod(n, 2), 1) {
		return xaStdPow((b * b), alDiv(n, 2), (acc * b))
	} else {
		return xaStdPow((b * b), alDiv(n, 2), acc)
	}
}

// Returns exact 2^64 as an f64 for 64-bit exponent steps in xa-std-f64-ldexp.
func xaStdFTwo64() any {
	return (f64(4294967296) * f64(4294967296))
}

// ---- string -> f64, correctly rounded (nearest, ties to even): the exact fallback of the f64 parser. The runtime's fast
// path handles <= 15 digits with |exponent| <= 22; everything else goes to the native Eisel-Lemire (rt_el_scan), which
// hands the rare undecided cases (subnormals, values within rounding distance of a halfway point) here through the
// hook xfn___xa_f64_parse ----
// Computes the bit-length of a positive integer one bit at a time once below 2^64.
func xaStdBitlenLo(n any, acc any) any {
	if (n < 1) {
		return acc
	} else {
		return xaStdBitlenLo(alDiv(n, 2), (acc + 1))
	}
}

// Computes exact BigInt bit-length in 64-bit chunks before falling through to xa-std-bitlen-lo.
func xaStdBitlen(n any, acc any, p64 any) any {
	if (n >= p64) {
		return xaStdBitlen(alDiv(n, p64), (acc + 64), p64)
	} else {
		return xaStdBitlenLo(n, acc)
	}
}

// Scales an exact ratio (num/den) by 2^k, shifting numerator for k >= 0 or denominator for k < 0.
func xaStdNdScaled(num any, den any, k int64) (any, any) {
	if (k >= 0) {
		return (num * xaStdPow(2, k, 1)), den
	} else {
		return num, (den * xaStdPow(2, (0 - k), 1))
	}
}

// Multiplies an f64 by 2^(-k) using exact power-of-two steps (2^64 and 2) without introducing rounding error.
func xaStdF64Ldexp(x any, k any) any {
	if (k >= 64) {
		return xaStdF64Ldexp((x / xaStdFTwo64()), (k - 64))
	} else if (k >= 1) {
		return xaStdF64Ldexp((x / f64(2)), (k - 1))
	} else if (k <= -64) {
		return xaStdF64Ldexp((x * xaStdFTwo64()), (k + 64))
	} else if (k <= -1) {
		return xaStdF64Ldexp((x * f64(2)), (k + 1))
	} else {
		return x
	}
}

// Scales the rounded 53-bit significand q by 2^(-k) and applies sign, overflowing to +-inf past 2^1024.
func xaStdF64Build(q any, k any, neg any) any {
	x := func() any { if ((xaStdBitlenLo(q, 0) - k) > 1024) { return f64("inf") }; return xaStdF64Ldexp(f64(q), k) }()
	if alTruthy(neg) {
		return (x * f64(-1))
	} else {
		return x
	}
}

// Rounds exact scaled ratio (num/den)*2^k via IEEE-754 nearest-even before assembling the f64.
func xaStdF64Round(num any, den any, k int64, neg any) any {
	nn, dd := xaStdNdScaled(num, den, k)
	q := alDiv(nn, dd)
	r2 := (alMod(nn, dd) * 2)
	return xaStdF64Build(
		func() any {
			if (r2 > dd) {
				return (q + 1)
			} else if (r2 < dd) {
				return q
			} else if alEqual(alMod(q, 2), 1) {
				return (q + 1)
			} else {
				return q
			}
		}(),
		k,
		neg,
	)
}

// Picks the binary shift placing num/den into the 53-bit normal significand band (clamping at subnormal 1074).
func xaStdF64FromRatio(num any, den any, neg any) any {
	p64 := xaStdPow(2, 64, 1)
	k0 := (52 - (xaStdBitlen(num, 0, p64) - xaStdBitlen(den, 0, p64)))
	nn, dd := xaStdNdScaled(num, den, k0)
	k1 := func() any { if (alDiv(nn, dd) < 4503599627370496) { return (k0 + 1) }; return k0 }()
	return xaStdF64Round(num, den, func() any { if (k1 > 1074) { return 1074 }; return k1 }(), neg)
}

// Converts decimal d * 10^e to f64, short-circuiting guaranteed overflow/underflow before exact BigInt scaling.
func xaStdF64Conv(d any, e any, l any, neg any) any {
	if (((l - 1) + e) >= 309) {
		if alTruthy(neg) {
			return f64("-inf")
		} else {
			return f64("inf")
		}
	} else if ((l + e) <= -326) {
		if alTruthy(neg) {
			return (f64(0) * f64(-1))
		} else {
			return f64(0)
		}
	} else if (e >= 0) {
		return xaStdF64FromRatio((d * xaStdPow(10, e, 1)), 1, neg)
	} else {
		return xaStdF64FromRatio(d, xaStdPow(10, (0 - e), 1), neg)
	}
}

// Advances past leading ASCII whitespace before parsing an f64 string.
func xaStdF64Skipws(s any, i any, n any) any {
	if (i >= n) {
		return i
	} else {
		c := alAt(s, i)
		if (alEqual(c, 32) || alEqual(c, 9) || alEqual(c, 10) || alEqual(c, 13)) {
			return xaStdF64Skipws(s, (i + 1), n)
		} else {
			return i
		}
	}
}

// Scans a maximal contiguous run of ASCII decimal digits and returns the stopping index.
func xaStdF64ScanDigits(s any, i any, n any) any {
	if (i >= n) {
		return i
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xaStdF64ScanDigits(s, (i + 1), n)
		} else {
			return i
		}
	}
}

// Parses an unsigned exponent, saturating past 10^14 to avoid huge BigInt exponents while preserving overflow/underflow.
func xaStdF64ExpVal(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xaStdF64ExpVal(
				s,
				(i + 1),
				n,
				func() any { if (acc > 100000000000000) { return acc }; return ((acc * 10) + (c - 48)) }(),
			)
		} else {
			return acc
		}
	}
}

// Parses an optional signed [eE][+-]?DIGITS exponent suffix, returning 0 if absent.
func xaStdF64Exp(s any, i any, n any) any {
	if ((i < n) && (alEqual(alAt(s, i), 101) || alEqual(alAt(s, i), 69))) {
		c := func() any { if ((i + 1) < n) { return alAt(s, (i + 1)) }; return 0 }()
		if alEqual(c, 45) {
			return (0 - xaStdF64ExpVal(s, (i + 2), n, 0))
		} else if alEqual(c, 43) {
			return xaStdF64ExpVal(s, (i + 2), n, 0)
		} else {
			return xaStdF64ExpVal(s, (i + 1), n, 0)
		}
	} else {
		return 0
	}
}

// Advances past leading '0' characters in the concatenated decimal significand.
func xaStdF64Lead0(s any, i any, n any) any {
	if ((i < n) && alEqual(alAt(s, i), 48)) {
		return xaStdF64Lead0(s, (i + 1), n)
	} else {
		return i
	}
}

// Checks whether any truncated trailing digit is nonzero to compute the sticky rounding digit.
func xaStdF64AnyNz(s any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alEqual(alAt(s, i), 48) {
		return xaStdF64AnyNz(s, (i + 1), n)
	} else {
		return true
	}
}

// Normalizes decimal significand digits (preserving -0.0) and truncates past 800 digits with a sticky digit.
func xaStdF64FromDigits(all any, f any, ex any, neg any) any {
	nl := alLen(all)
	z := xaStdF64Lead0(all, 0, nl)
	if (z >= nl) {
		if alTruthy(neg) {
			return (f64(0) * f64(-1))
		} else {
			return f64(0)
		}
	} else {
		sig := (nl - z)
		if (sig > 800) {
			d := alInt(alCat(alSub(all, z, (z + 800)), func() any { if alTruthy(xaStdF64AnyNz(all, (z + 800), nl)) { return "1" }; return "0" }()))
			return xaStdF64Conv(d, ((ex - f) + (sig - 801)), 801, neg)
		} else {
			return xaStdF64Conv(alInt(alSub(all, z, nl)), (ex - f), sig, neg)
		}
	}
}

// Exact round-to-nearest-even decimal string to f64 parser backing parse-lisp and runtime hook xfn___xa_f64_parse.
func xaStdF64Parse(s any) any {
	n := alLen(s)
	i0 := xaStdF64Skipws(s, 0, n)
	c0 := func() any { if (i0 < n) { return alAt(s, i0) }; return 0 }()
	i1 := func() any { if (alEqual(c0, 45) || alEqual(c0, 43)) { return (i0 + 1) }; return i0 }()
	e1 := xaStdF64ScanDigits(s, i1, n)
	dot := ((e1 < n) && alEqual(alAt(s, e1), 46))
	e2 := func() any { if alTruthy(dot) { return xaStdF64ScanDigits(s, (e1 + 1), n) }; return e1 }()
	fs := func() any { if alTruthy(dot) { return alSub(s, (e1 + 1), e2) }; return "" }()
	return xaStdF64FromDigits(
		alCat(alSub(s, i1, e1), fs),
		alLen(fs),
		xaStdF64Exp(s, e2, n),
		(alEqual(c0, 45) && ((e1 > i1) || (e2 > (e1 + 1)))),
	)
}

// Maps a 4-bit nibble (0..15) to its lowercase hex digit for JSON \u00xx escapes.
func xaStdJxHex(d any) any {
	return alSub("0123456789abcdef", d, alWrap((d + 1)))
}

// Encodes a single byte as a JSON \u00xx escape sequence.
func xaStdJxU00(c any) any {
	return alCat("\\u00", alCat(xaStdJxHex(alShr(c, 4)), xaStdJxHex((c & 15))))
}

// Tests whether byte i is a valid UTF-8 continuation byte (0x80..0xBF).
func xaStdJxCont(s any, i any, n any) any {
	if (i < n) {
		b := alAt(s, i)
		return ((b >= 128) && (b < 192))
	} else {
		return nil
	}
}

// Checks that byte i is in bounds and within [lo, hi] for UTF-8 boundary validation.
func xaStdJxIn(s any, i any, n any, lo any, hi any) any {
	if (i < n) {
		b := alAt(s, i)
		return ((b >= lo) && (b <= hi))
	} else {
		return nil
	}
}

// Validates a 4-byte UTF-8 sequence (0xF0..0xF4), rejecting overlong encodings and > U+10FFFF.
func xaStdJxSeq4(s any, i any, n any, c any) any {
	return alAnd(
		func() any {
			if (c == 240) {
				return xaStdJxIn(s, alWrap((i + 1)), n, 144, 191)
			} else if (c == 244) {
				return xaStdJxIn(s, alWrap((i + 1)), n, 128, 143)
			} else {
				return xaStdJxCont(s, alWrap((i + 1)), n)
			}
		}(),
		func() any {
			return alAnd(
				xaStdJxCont(s, alWrap((i + 2)), n),
				func() any {
					return xaStdJxCont(s, alWrap((i + 3)), n)
				},
			)
		},
	)
}

// Validates a 3-byte UTF-8 sequence (0xE0..0xEF), rejecting overlong encodings and UTF-16 surrogates.
func xaStdJxSeq3(s any, i any, n any, c any) any {
	if (c == 224) {
		return alAnd(
			xaStdJxIn(s, alWrap((i + 1)), n, 160, 191),
			func() any {
				return xaStdJxCont(s, alWrap((i + 2)), n)
			},
		)
	} else if (c == 237) {
		return alAnd(
			xaStdJxIn(s, alWrap((i + 1)), n, 128, 159),
			func() any {
				return xaStdJxCont(s, alWrap((i + 2)), n)
			},
		)
	} else {
		return alAnd(
			xaStdJxCont(s, alWrap((i + 1)), n),
			func() any {
				return xaStdJxCont(s, alWrap((i + 2)), n)
			},
		)
	}
}

// Returns the byte width (2, 3, or 4) of a valid multi-byte UTF-8 sequence at i, or 0 if invalid.
func xaStdJxSeq(s any, i any, n any, c any) any {
	if ((c >= 194) && (c <= 223)) {
		if alTruthy(xaStdJxCont(s, alWrap((i + 1)), n)) {
			return 2
		} else {
			return 0
		}
	} else if ((c >= 224) && (c <= 239)) {
		if alTruthy(xaStdJxSeq3(s, i, n, c)) {
			return 3
		} else {
			return 0
		}
	} else if ((c >= 240) && (c <= 244) && alTruthy(xaStdJxSeq4(s, i, n, c))) {
		return 4
	} else {
		return 0
	}
}

// Escapes JSON-special ASCII bytes and control characters (< 0x20) while passing printable ASCII raw.
func xaStdJxAscii(s any, i any, c any) any {
	if (c == 34) {
		return "\\\""
	} else if (c == 92) {
		return "\\\\"
	} else if (c == 10) {
		return "\\n"
	} else if (c == 13) {
		return "\\r"
	} else if (c == 9) {
		return "\\t"
	} else if (c < 32) {
		return xaStdJxU00(c)
	} else {
		return alSub(s, i, alWrap((i + 1)))
	}
}

// Scans a run of ordinary ASCII for the compiler's JSON writer, outside the embedded stdlib interface.
func xaJsonAsciiEnd(s string, i int64, n int64) int64 {
	if (i >= n) {
		return i
	} else {
		c := alAt(s, i)
		if ((c < 32) || (c >= 128) || (c == 34) || (c == 92)) {
			return i
		} else {
			return xaJsonAsciiEnd(s, alWrap((i + 1)), n)
		}
	}
}

// Walks string bytes, preserving valid multi-byte UTF-8 and escaping control or invalid bytes as \u00xx.
func xaStdJxLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return xaStdJoinRev(acc)
	} else {
		c := alAt(s, i)
		if ((c >= 32) && (c < 128) && (!(c == 34)) && (!(c == 92))) {
			end := xaJsonAsciiEnd(s, alWrap((i + 1)), n)
			return xaStdJxLoop(s, end, n, alCons(alSub(s, i, end), acc))
		} else if (c < 128) {
			return xaStdJxLoop(s, alWrap((i + 1)), n, alCons(xaStdJxAscii(s, i, c), acc))
		} else {
			k := xaStdJxSeq(s, i, n, c)
			if (k > 0) {
				return xaStdJxLoop(s, alWrap((i + k)), n, alCons(alSub(s, i, alWrap((i + k))), acc))
			} else {
				return xaStdJxLoop(s, alWrap((i + 1)), n, alCons(xaStdJxU00(c), acc))
			}
		}
	}
}

// Serializes an Alien string as a double-quoted, UTF-8-safe JSON string literal.
func xaStdJsonStr(s any) any {
	return alCat("\"", alCat(xaStdJxLoop(s, 0, alLen(s), nil), "\""))
}

// --- map-keys canonical order -------------------------------------------------------------------------------------
// (map-keys m) hands the raw HAMT key list (whose order depends on the per-process hash seed) to xa-std-sort-keys
// through the runtime hook xfn___xa_sort_keys. Canonical order: integers (fixnum/BigInt, numeric), f64 (numeric,
// -0.0 before +0.0, NaN last), strings (bytewise), symbols (by name, bytewise), nil, pairs (car then cdr), vectors
// (length, then elements), maps (size, then sorted key list, then values in that key order), slices (bytes), i64-vecs
// (length, then elements), f64-vecs (11), f32-vecs (12), i32-vecs (13), u8-vecs (14) by kind rank, length, then
// elements, and every other handle (pids, futures, closures) at rank 10 by printed form. Note: pure Lisp here has no
// f64->bits builtin, so distinct NaN payloads and closures with identical printed forms tie; Stage-0 VM orders f64/NaN
// ties by raw IEEE bits and handle ties by stable per-object ID.
// Identifies an f64-vec by its "#<f64-vec:" printed prefix where no dedicated Lisp predicate exists.
func xaStdF64vNameP(s any) any {
	if (alLen(s) >= 10) {
		return alEqual(alSub(s, 0, 10), "#<f64-vec:")
	} else {
		return nil
	}
}

// Classifies remaining types without fast predicates (slices, packed typed vectors, handles, f64) via format-sexp.
func xaStdKrTail(v any) any {
	s := formatSexp(v)
	c := alAt(s, 0)
	n := alLen(s)
	if (c == 34) {
		return 8
	} else if (c == 35) {
		if alTruthy(xaStdF64vNameP(s)) {
			return 11
		} else if ((n >= 10) && alEqual(alSub(s, 0, 10), "#<f32-vec:")) {
			return 12
		} else if ((n >= 10) && alEqual(alSub(s, 0, 10), "#<i32-vec:")) {
			return 13
		} else if ((n >= 9) && alEqual(alSub(s, 0, 9), "#<u8-vec:")) {
			return 14
		} else {
			return 10
		}
	} else {
		return 1
	}
}

// Assigns each Alien value its canonical type rank (0..14) for deterministic map-keys ordering.
func xaStdKr(v any) any {
	if stringp(v) {
		return 2
	} else if numberp(v) {
		return 0
	} else if symbolp(v) {
		return 3
	} else if (v == nil) {
		return 4
	} else if pairp(v) {
		return 5
	} else if vecp(v) {
		return 6
	} else if mapp(v) {
		return 7
	} else if i64Vecp(v) {
		return 9
	} else {
		return xaStdKrTail(v)
	}
}

// Three-way numeric comparator (-1, 0, 1) for exact integers (fixnums and BigInts).
func xaStdCmpNum(a any, b any) any {
	if (a < b) {
		return -1
	} else if (a > b) {
		return 1
	} else {
		return 0
	}
}

// Total three-way f64 order placing -0.0 before +0.0 (via reciprocal sign) and NaN last.
func xaStdCmpF64(a any, b any) any {
	if (a < b) {
		return -1
	} else if (a > b) {
		return 1
	} else if (a == b) {
		if (a == f64(0)) {
			ra := (f64(1) / a)
			rb := (f64(1) / b)
			if (ra < rb) {
				return -1
			} else if (ra > rb) {
				return 1
			} else {
				return 0
			}
		} else {
			return 0
		}
	} else if (a == a) {
		return -1
	} else if (b == b) {
		return 1
	} else {
		return 0
	}
}

// Tail-recursive unsigned bytewise comparison over [i, lim), returning -1, 1, or 0 on tie.
func xaStdCmpStrLoop(a any, b any, i any, lim any) any {
	if (i >= lim) {
		return 0
	} else {
		d := alWrap((alAt(a, i) - alAt(b, i)))
		if (d == 0) {
			return xaStdCmpStrLoop(a, b, alWrap((i + 1)), lim)
		} else if (d < 0) {
			return -1
		} else {
			return 1
		}
	}
}

// Stage-0 prefix comparator stub delegating to bytewise xa-std-cmp-str-loop (embedded stdlib uses bytes-u32-at).
func xaStdCmpStrU32(a any, b any, i any, lim any) any {
	return xaStdCmpStrLoop(a, b, i, lim)
}

// Unsigned bytewise three-way string comparator with eq and byte-0 fast paths.
func xaStdCmpStr(a any, b any) any {
	if alEq(a, b) {
		return 0
	} else {
		na := alLen(a)
		nb := alLen(b)
		if (na > 0) {
			if (nb > 0) {
				d0 := alWrap((alAt(a, 0) - alAt(b, 0)))
				if (d0 == 0) {
					lim := func() any { if (na < nb) { return na }; return nb }()
					c := func() any { if (lim >= 5) { return xaStdCmpStrU32(a, b, 1, lim) }; return xaStdCmpStrLoop(a, b, 1, lim) }()
					if (c == 0) {
						if (na < nb) {
							return -1
						} else if (na > nb) {
							return 1
						} else {
							return 0
						}
					} else {
						return c
					}
				} else if (d0 < 0) {
					return -1
				} else {
					return 1
				}
			} else {
				return 1
			}
		} else if (nb == 0) {
			return 0
		} else {
			return -1
		}
	}
}

// Element-wise integer comparator for equal-length packed integer vectors (i64/i32/u8-vec).
func xaStdPkLoop(r any, a any, b any, i any, n any) any {
	if (i >= n) {
		return 0
	} else {
		va := func() any { if (r == 9) { return alVecRef(a, i) }; return alAt(a, i) }()
		vb := func() any { if (r == 9) { return alVecRef(b, i) }; return alAt(b, i) }()
		c := xaStdCmpNum(va, vb)
		if (c == 0) {
			return xaStdPkLoop(r, a, b, alWrap((i + 1)), n)
		} else {
			return c
		}
	}
}

// Compares packed integer vectors by length first, then element-wise.
func xaStdPkCmp(r any, a any, b any) any {
	la := func() any { if (r == 9) { return alLen(a) }; return alLen(a) }()
	lb := func() any { if (r == 9) { return alLen(b) }; return alLen(b) }()
	if (la < lb) {
		return -1
	} else if (la > lb) {
		return 1
	} else {
		return xaStdPkLoop(r, a, b, 0, la)
	}
}

// Dispatches same-rank comparisons for atomic ranks (int, f64, str, symbol name, nil).
func xaStdAtomCmp(r any, a any, b any) any {
	if (r == 2) {
		return xaStdCmpStr(a, b)
	} else if (r == 0) {
		return xaStdCmpNum(a, b)
	} else if (r == 3) {
		return xaStdCmpStr(alStr(a), alStr(b))
	} else if (r == 1) {
		return xaStdCmpF64(a, b)
	} else {
		return 0
	}
}

// Pushes paired vector elements in reverse index order onto the worklist so index 0 compares first.
func xaStdPushElems(a any, b any, i any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaStdPushElems(a, b, alWrap((i - 1)), alCons(alCons(alVecRef(a, i), alVecRef(b, i)), acc))
	}
}

// Collects map values aligned with its sorted key list for canonical map-to-map comparison.
func xaStdMapVals(m any, ks any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		return xaStdMapVals(m, alTail(ks), alCons(alGet(m, alHead(ks)), acc))
	}
}

// Compares two vectors by length first, then schedules element pairs on the comparison stack.
func xaStdKcmpVec(a any, b any, la any, lb any, rest any) any {
	if (la < lb) {
		return -1
	} else if (la > lb) {
		return 1
	} else {
		return xaStdKcmpLoop(xaStdPushElems(a, b, alWrap((la - 1)), rest))
	}
}

// Compares two maps by size, then by sorted key lists, then by values in that canonical key order.
func xaStdKcmpMap(a any, b any, rest any) any {
	la := alLen(a)
	lb := alLen(b)
	if (la < lb) {
		return -1
	} else if (la > lb) {
		return 1
	} else {
		ka := mapKeys(a)
		kb := mapKeys(b)
		return xaStdKcmpLoop(alCons(alCons(ka, kb), alCons(alCons(xaStdMapVals(a, ka, nil), xaStdMapVals(b, kb, nil)), rest)))
	}
}

// Element-wise total f64 comparator for equal-length packed float vectors (f64/f32-vec).
func xaStdFvLoop(r any, a any, b any, i any, n any) any {
	if (i >= n) {
		return 0
	} else {
		va := func() any { if (r == 11) { return alVecRef(a, i) }; return alAt(a, i) }()
		vb := func() any { if (r == 11) { return alVecRef(b, i) }; return alAt(b, i) }()
		c := xaStdCmpF64(va, vb)
		if (c == 0) {
			return xaStdFvLoop(r, a, b, alWrap((i + 1)), n)
		} else {
			return c
		}
	}
}

// Compares packed float vectors by length first, then element-wise via xa-std-cmp-f64.
func xaStdFvCmp(r any, a any, b any) any {
	la := func() any { if (r == 11) { return alLen(a) }; return alLen(a) }()
	lb := func() any { if (r == 11) { return alLen(b) }; return alLen(b) }()
	if (la < lb) {
		return -1
	} else if (la > lb) {
		return 1
	} else {
		return xaStdFvLoop(r, a, b, 0, la)
	}
}

// Compares packed numeric vectors, slices, and opaque handles, continuing the stack on ties.
func xaStdKcmpRaw(r any, a any, b any, rest any) any {
	c := func() any {
		if ((r == 9) || (r == 13) || (r == 14)) {
			return xaStdPkCmp(r, a, b)
		} else if ((r == 11) || (r == 12)) {
			return xaStdFvCmp(r, a, b)
		} else {
			return xaStdCmpStr(alStr(a), alStr(b))
		}
	}()
	if (c == 0) {
		return xaStdKcmpLoop(rest)
	} else {
		return c
	}
}

// Expands same-rank compound keys (pair, vec, map) onto the worklist or delegates to xa-std-kcmp-raw.
func xaStdKcmpStep(r any, a any, b any, rest any) any {
	if (r == 5) {
		return xaStdKcmpLoop(alCons(alCons(alHead(a), alHead(b)), alCons(alCons(alTail(a), alTail(b)), rest)))
	} else if (r == 6) {
		return xaStdKcmpVec(a, b, alLen(a), alLen(b), rest)
	} else if (r == 7) {
		return xaStdKcmpMap(a, b, rest)
	} else {
		return xaStdKcmpRaw(r, a, b, rest)
	}
}

// Iterative worklist comparator over (a . b) pairs preventing stack overflow on deeply nested keys.
func xaStdKcmpLoop(stk any) any {
	if (stk == nil) {
		return 0
	} else {
		pr := alHead(stk)
		a := alHead(pr)
		b := alTail(pr)
		if (stringp(a) && stringp(b)) {
			c := xaStdCmpStr(a, b)
			if (c == 0) {
				return xaStdKcmpLoop(alTail(stk))
			} else {
				return c
			}
		} else {
			ra := xaStdKr(a)
			rb := xaStdKr(b)
			if (ra < rb) {
				return -1
			} else if (ra > rb) {
				return 1
			} else if (ra < 5) {
				c := xaStdAtomCmp(ra, a, b)
				if (c == 0) {
					return xaStdKcmpLoop(alTail(stk))
				} else {
					return c
				}
			} else {
				return xaStdKcmpStep(ra, a, b, alTail(stk))
			}
		}
	}
}

// Each key is classified once (decorated as (rank aux . key), aux = the printed/raw bytes or the number to compare) so the
// merge sort never re-classifies or re-prints a key; only nested elements of compound keys go through xa-std-kr.
func xaStdDeco(k any) any {
	r := xaStdKr(k)
	return alCons(r, alCons(func() any {
		if (r == 3) {
			return alStr(k)
		} else if (r == 8) {
			return alStr(k)
		} else if (r == 10) {
			return alStr(k)
		} else {
			return k
		}
	}(), k))
}

// Dispatches using the ranks already computed when decorating the keys.
func xaStdDcmpAux(r int64, x any, y any) int64 {
	a := alHead(alTail(x))
	b := alHead(alTail(y))
	if ((r == 2) || (r == 3) || (r == 8) || (r == 10)) {
		return xaStdCmpStr(a, b)
	} else if (r == 0) {
		return xaStdCmpNum(a, b)
	} else if (r == 1) {
		return xaStdCmpF64(a, b)
	} else if (r == 4) {
		return 0
	} else {
		return xaStdKcmpStep(r, a, b, nil)
	}
}

// Three-way comparator on (rank aux . key) tuples comparing rank before delegating to xa-std-dcmp-aux.
func xaStdDcmp(x any, y any) any {
	rx := alHead(x)
	ry := alHead(y)
	if (rx < ry) {
		return -1
	} else if (rx > ry) {
		return 1
	} else {
		return xaStdDcmpAux(rx, x, y)
	}
}

// Bottom-up merge sort over runs. Runs alternate direction every pass: merging ascending runs while consing yields
// descending runs and vice versa, so no per-pass reverse is needed (dir is 1 for ascending runs, -1 for descending).
// Tail-recursively reverses the remaining elements of a merge run onto the accumulator.
func xaStdMsRevOnto(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaStdMsRevOnto(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Merges two sorted runs of direction dir (1 asc / -1 desc) into one reversed-direction run without extra reversing.
func xaStdMsMerge(a any, b any, acc any, dir any) any {
	if (a == nil) {
		return xaStdMsRevOnto(b, acc)
	} else if (b == nil) {
		return xaStdMsRevOnto(a, acc)
	} else if alTruthy(func() any {
		c := xaStdDcmp(alHead(a), alHead(b))
		if (dir == 1) {
			return (c <= 0)
		} else {
			return (c >= 0)
		}
	}()) {
		return xaStdMsMerge(alTail(a), b, alCons(alHead(a), acc), dir)
	} else {
		return xaStdMsMerge(a, alTail(b), alCons(alHead(b), acc), dir)
	}
}

// Merges adjacent pairs of runs in one bottom-up pass, reversing any odd trailing run to match the flipped direction.
func xaStdMsPass(runs any, dir any, acc any) any {
	if (runs == nil) {
		return acc
	} else if (alTail(runs) == nil) {
		return alCons(reverse(alHead(runs)), acc)
	} else {
		return xaStdMsPass(
			alTail(alTail(runs)),
			dir,
			alCons(xaStdMsMerge(alHead(runs), alHead(alTail(runs)), nil, dir), acc),
		)
	}
}

// Strips (rank aux . key) decoration while reversing a descending run into final ascending order.
func xaStdUndecoRev(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaStdUndecoRev(alTail(xs), alCons(alTail(alTail(alHead(xs))), acc))
	}
}

// Iterates alternating-direction bottom-up merge passes until one run remains, then undecorates to ascending order.
func xaStdMsLoop(runs any, dir any) any {
	if (alTail(runs) == nil) {
		return xaStdUndecoRev(
			func() any { if (dir == 1) { return reverse(alHead(runs)) }; return alHead(runs) }(),
			nil,
		)
	} else {
		return xaStdMsLoop(xaStdMsPass(runs, dir, nil), alWrap((0 - dir)))
	}
}

// Initializes tiny decorated sorts with singleton runs in the original reversed order.
func xaStdMsSingles(ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaStdMsSingles(alTail(ks), alCons(alCons(xaStdDeco(alHead(ks)), nil), acc))
	}
}

// Seeds the decorated sort after its first merge pass, preserving that pass's tie order.
func xaStdMsPairs(ks any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		tail := alTail(ks)
		a := xaStdDeco(alHead(ks))
		b := xaStdDeco(alHead(tail))
		run := func() any { if (xaStdDcmp(b, a) <= 0) { return []any{a, b} }; return []any{b, a} }()
		return xaStdMsPairs(alTail(tail), alCons(run, acc))
	}
}

// With an odd count, the first merge pass would leave the original first key as a singleton.
func xaStdSortDecorated(ks any) any {
	runs := func() any { if ((alLen(ks) & 1) == 0) { return xaStdMsPairs(ks, nil) }; return xaStdMsPairs(alTail(ks), []any{[]any{xaStdDeco(alHead(ks))}}) }()
	return xaStdMsLoop(runs, -1)
}

// Tests whether every key in ks is a string so map-keys can use the undecorated string fast path.
func xaStdAllStrP(xs any) any {
	if (xs == nil) {
		return true
	} else if stringp(alHead(xs)) {
		return xaStdAllStrP(alTail(xs))
	} else {
		return nil
	}
}

// Sorts a 2-key list directly with zero allocations when already ordered and no decoration overhead.
func xaStdSort2(a any, b any, ks any) any {
	if (stringp(a) && stringp(b)) {
		if (xaStdCmpStr(a, b) <= 0) {
			return ks
		} else {
			return alCons(b, alCons(a, nil))
		}
	} else if (numberp(a) && numberp(b)) {
		if (a <= b) {
			return ks
		} else {
			return alCons(b, alCons(a, nil))
		}
	} else if (xaStdKcmpLoop(alCons(alCons(a, b), nil)) <= 0) {
		return ks
	} else {
		return alCons(b, alCons(a, nil))
	}
}

// Sorts 3 string keys ascending with 2-3 comparisons; returns ks unallocated when already sorted.
func xaStdSort3Str(a any, b any, c any, ks any) any {
	if (xaStdCmpStr(a, b) <= 0) {
		if (xaStdCmpStr(b, c) <= 0) {
			return ks
		} else if (xaStdCmpStr(a, c) <= 0) {
			return alCons(a, alCons(c, alCons(b, nil)))
		} else {
			return alCons(c, alCons(a, alCons(b, nil)))
		}
	} else if (xaStdCmpStr(a, c) <= 0) {
		return alCons(b, alCons(a, alCons(c, nil)))
	} else if (xaStdCmpStr(b, c) <= 0) {
		return alCons(b, alCons(c, alCons(a, nil)))
	} else {
		return alCons(c, alCons(b, alCons(a, nil)))
	}
}

// Sorts 3 string keys descending into 3 cons cells for zero-reverse merge in the 7-key fast path.
func xaStdSort3StrDesc(a any, b any, c any) any {
	if (xaStdCmpStr(a, b) <= 0) {
		if (xaStdCmpStr(b, c) <= 0) {
			return alCons(c, alCons(b, alCons(a, nil)))
		} else if (xaStdCmpStr(a, c) <= 0) {
			return alCons(b, alCons(c, alCons(a, nil)))
		} else {
			return alCons(b, alCons(a, alCons(c, nil)))
		}
	} else if (xaStdCmpStr(a, c) <= 0) {
		return alCons(c, alCons(a, alCons(b, nil)))
	} else if (xaStdCmpStr(b, c) <= 0) {
		return alCons(a, alCons(c, alCons(b, nil)))
	} else {
		return alCons(a, alCons(b, alCons(c, nil)))
	}
}

// Sorts 4 string keys ascending with 4-5 comparisons and exactly 4 cons cells.
func xaStdSort4Str(a any, b any, c any, d any) any {
	ab := (xaStdCmpStr(a, b) <= 0)
	lo1 := func() any { if alTruthy(ab) { return a }; return b }()
	hi1 := func() any { if alTruthy(ab) { return b }; return a }()
	cd := (xaStdCmpStr(c, d) <= 0)
	lo2 := func() any { if alTruthy(cd) { return c }; return d }()
	hi2 := func() any { if alTruthy(cd) { return d }; return c }()
	if (xaStdCmpStr(lo1, lo2) <= 0) {
		if (xaStdCmpStr(hi1, lo2) <= 0) {
			return alCons(lo1, alCons(hi1, alCons(lo2, alCons(hi2, nil))))
		} else if (xaStdCmpStr(hi1, hi2) <= 0) {
			return alCons(lo1, alCons(lo2, alCons(hi1, alCons(hi2, nil))))
		} else {
			return alCons(lo1, alCons(lo2, alCons(hi2, alCons(hi1, nil))))
		}
	} else if (xaStdCmpStr(hi2, lo1) <= 0) {
		return alCons(lo2, alCons(hi2, alCons(lo1, alCons(hi1, nil))))
	} else if (xaStdCmpStr(hi2, hi1) <= 0) {
		return alCons(lo2, alCons(lo1, alCons(hi2, alCons(hi1, nil))))
	} else {
		return alCons(lo2, alCons(lo1, alCons(hi1, alCons(hi2, nil))))
	}
}

// Sorts 4 string keys descending so merging two descending runs yields ascending order with zero reverse.
func xaStdSort4StrDesc(a any, b any, c any, d any) any {
	ab := (xaStdCmpStr(a, b) <= 0)
	lo1 := func() any { if alTruthy(ab) { return a }; return b }()
	hi1 := func() any { if alTruthy(ab) { return b }; return a }()
	cd := (xaStdCmpStr(c, d) <= 0)
	lo2 := func() any { if alTruthy(cd) { return c }; return d }()
	hi2 := func() any { if alTruthy(cd) { return d }; return c }()
	if (xaStdCmpStr(lo1, lo2) <= 0) {
		if (xaStdCmpStr(hi1, lo2) <= 0) {
			return alCons(hi2, alCons(lo2, alCons(hi1, alCons(lo1, nil))))
		} else if (xaStdCmpStr(hi1, hi2) <= 0) {
			return alCons(hi2, alCons(hi1, alCons(lo2, alCons(lo1, nil))))
		} else {
			return alCons(hi1, alCons(hi2, alCons(lo2, alCons(lo1, nil))))
		}
	} else if (xaStdCmpStr(hi2, lo1) <= 0) {
		return alCons(hi1, alCons(lo1, alCons(hi2, alCons(lo2, nil))))
	} else if (xaStdCmpStr(hi2, hi1) <= 0) {
		return alCons(hi1, alCons(hi2, alCons(lo1, alCons(lo2, nil))))
	} else {
		return alCons(hi2, alCons(hi1, alCons(lo1, alCons(lo2, nil))))
	}
}

// Merges two ascending string runs into one descending run onto acc without decoration.
func xaStdSmsMergeAsc(a any, b any, acc any) any {
	if (a == nil) {
		return xaStdMsRevOnto(b, acc)
	} else if (b == nil) {
		return xaStdMsRevOnto(a, acc)
	} else if (xaStdCmpStr(alHead(a), alHead(b)) <= 0) {
		return xaStdSmsMergeAsc(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaStdSmsMergeAsc(a, alTail(b), alCons(alHead(b), acc))
	}
}

// Merges two descending string runs into one ascending run onto acc without decoration or final reverse.
func xaStdSmsMergeDesc(a any, b any, acc any) any {
	if (a == nil) {
		return xaStdMsRevOnto(b, acc)
	} else if (b == nil) {
		return xaStdMsRevOnto(a, acc)
	} else if (xaStdCmpStr(alHead(a), alHead(b)) >= 0) {
		return xaStdSmsMergeDesc(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaStdSmsMergeDesc(a, alTail(b), alCons(alHead(b), acc))
	}
}

// Merges adjacent pairs of ascending string runs into descending runs in one bottom-up pass.
func xaStdSmsPassAsc(runs any, acc any) any {
	if (runs == nil) {
		return acc
	} else if (alTail(runs) == nil) {
		return alCons(reverse(alHead(runs)), acc)
	} else {
		return xaStdSmsPassAsc(
			alTail(alTail(runs)),
			alCons(xaStdSmsMergeAsc(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Merges adjacent pairs of descending string runs into ascending runs in one bottom-up pass.
func xaStdSmsPassDesc(runs any, acc any) any {
	if (runs == nil) {
		return acc
	} else if (alTail(runs) == nil) {
		return alCons(reverse(alHead(runs)), acc)
	} else {
		return xaStdSmsPassDesc(
			alTail(alTail(runs)),
			alCons(xaStdSmsMergeDesc(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Alternates ascending and descending undecorated string merge passes until one ascending run remains.
func xaStdSmsLoop(runs any, asc any) any {
	if (alTail(runs) == nil) {
		if alTruthy(asc) {
			return alHead(runs)
		} else {
			return reverse(alHead(runs))
		}
	} else if alTruthy(asc) {
		return xaStdSmsLoop(xaStdSmsPassAsc(runs, nil), nil)
	} else {
		return xaStdSmsLoop(xaStdSmsPassDesc(runs, nil), true)
	}
}

// Chunks a string key list into pre-sorted ascending 4-element runs to skip the first two merge passes.
func xaStdSmsRuns4(ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		a := alHead(ks)
		t1 := alTail(ks)
		if (t1 == nil) {
			return alCons(ks, acc)
		} else {
			b := alHead(t1)
			t2 := alTail(t1)
			if (t2 == nil) {
				return alCons(func() any { if (xaStdCmpStr(a, b) <= 0) { return ks }; return alCons(b, alCons(a, nil)) }(), acc)
			} else {
				c := alHead(t2)
				t3 := alTail(t2)
				if (t3 == nil) {
					return alCons(xaStdSort3Str(a, b, c, ks), acc)
				} else {
					return xaStdSmsRuns4(alTail(t3), alCons(xaStdSort4Str(a, b, c, alHead(t3)), acc))
				}
			}
		}
	}
}

// Sorts an all-string key list of length >= 5 using zero-reverse 2-run merge for 5..8 keys and 4-run merge sort above.
func xaStdSortStrKeys(a any, b any, c any, d any, r4 any) any {
	e := alHead(r4)
	t5 := alTail(r4)
	if (t5 == nil) {
		return xaStdSmsMergeDesc(xaStdSort4StrDesc(a, b, c, d), r4, nil)
	} else {
		f := alHead(t5)
		t6 := alTail(t5)
		if (t6 == nil) {
			return xaStdSmsMergeDesc(
				xaStdSort4StrDesc(a, b, c, d),
				func() any { if (xaStdCmpStr(e, f) >= 0) { return r4 }; return alCons(f, alCons(e, nil)) }(),
				nil,
			)
		} else {
			g := alHead(t6)
			t7 := alTail(t6)
			if (t7 == nil) {
				return xaStdSmsMergeDesc(xaStdSort4StrDesc(a, b, c, d), xaStdSort3StrDesc(e, f, g), nil)
			} else if (alTail(t7) == nil) {
				return xaStdSmsMergeDesc(xaStdSort4StrDesc(a, b, c, d), xaStdSort4StrDesc(e, f, g, alHead(t7)), nil)
			} else {
				return xaStdSmsLoop(xaStdSmsRuns4(r4, alCons(xaStdSort4Str(a, b, c, d), nil)), true)
			}
		}
	}
}

// Compares two pairs directly with eq and string fast paths before falling back to the iterative worklist.
func xaStdCmpPair(a any, b any) any {
	if alEq(a, b) {
		return 0
	} else {
		ah := alHead(a)
		bh := alHead(b)
		if alEq(ah, bh) {
			at := alTail(a)
			bt := alTail(b)
			if alEq(at, bt) {
				return 0
			} else if (stringp(at) && stringp(bt)) {
				return xaStdCmpStr(at, bt)
			} else {
				return xaStdKcmpLoop(alCons(alCons(at, bt), nil))
			}
		} else if (stringp(ah) && stringp(bh)) {
			c := xaStdCmpStr(ah, bh)
			if (c == 0) {
				return xaStdKcmpLoop(alCons(alCons(alTail(a), alTail(b)), nil))
			} else {
				return c
			}
		} else {
			return xaStdKcmpLoop(alCons(alCons(ah, bh), alCons(alCons(alTail(a), alTail(b)), nil)))
		}
	}
}

// Compares equal-length vectors from index i with eq and string fast paths, falling back to the iterative worklist.
func xaStdCmpVecAt(a any, b any, i any, n any) any {
	if (i >= n) {
		return 0
	} else {
		av := alVecRef(a, i)
		bv := alVecRef(b, i)
		next := alWrap((i + 1))
		if alEq(av, bv) {
			return xaStdCmpVecAt(a, b, next, n)
		} else if (stringp(av) && stringp(bv)) {
			c := xaStdCmpStr(av, bv)
			if (c == 0) {
				return xaStdCmpVecAt(a, b, next, n)
			} else {
				return c
			}
		} else {
			return xaStdKcmpLoop(xaStdPushElems(a, b, alWrap((n - 1)), nil))
		}
	}
}

// Compares two vectors directly by length then elements without rank decoration overhead.
func xaStdCmpVec(a any, b any) any {
	if alEq(a, b) {
		return 0
	} else {
		la := alLen(a)
		lb := alLen(b)
		if (la < lb) {
			return -1
		} else if (la > lb) {
			return 1
		} else {
			return xaStdCmpVecAt(a, b, 0, la)
		}
	}
}

// Merges two same-rank undecorated runs of direction dir (1 asc / -1 desc) into a reversed-direction run.
func xaStdRmsMerge(r any, a any, b any, acc any, dir any) any {
	if (a == nil) {
		return xaStdMsRevOnto(b, acc)
	} else if (b == nil) {
		return xaStdMsRevOnto(a, acc)
	} else if alTruthy(func() any {
		c := func() any {
			if (r == 5) {
				return xaStdCmpPair(alHead(a), alHead(b))
			} else if (r == 6) {
				return xaStdCmpVec(alHead(a), alHead(b))
			} else if (r == 0) {
				return xaStdCmpNum(alHead(a), alHead(b))
			} else {
				return xaStdCmpF64(alHead(a), alHead(b))
			}
		}()
		if (dir == 1) {
			return (c <= 0)
		} else {
			return (c >= 0)
		}
	}()) {
		return xaStdRmsMerge(r, alTail(a), b, alCons(alHead(a), acc), dir)
	} else {
		return xaStdRmsMerge(r, a, alTail(b), alCons(alHead(b), acc), dir)
	}
}

// Merges adjacent pairs of undecorated same-rank runs in one bottom-up pass.
func xaStdRmsPass(r any, runs any, dir any, acc any) any {
	if (runs == nil) {
		return acc
	} else if (alTail(runs) == nil) {
		return alCons(reverse(alHead(runs)), acc)
	} else {
		return xaStdRmsPass(
			r,
			alTail(alTail(runs)),
			dir,
			alCons(xaStdRmsMerge(r, alHead(runs), alHead(alTail(runs)), nil, dir), acc),
		)
	}
}

// Alternates bottom-up merge passes over same-rank runs until one ascending list remains.
func xaStdRmsLoop(r any, runs any, dir any) any {
	if (alTail(runs) == nil) {
		if (dir == 1) {
			return alHead(runs)
		} else {
			return reverse(alHead(runs))
		}
	} else {
		return xaStdRmsLoop(r, xaStdRmsPass(r, runs, dir, nil), alWrap((0 - dir)))
	}
}

// Pairs raw keys into descending 2-element runs to skip pass 1 of undecorated same-rank merge sort.
func xaStdRmsPairs(r any, ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		a := alHead(ks)
		t1 := alTail(ks)
		if (t1 == nil) {
			return alCons(ks, acc)
		} else {
			b := alHead(t1)
			c := func() any {
				if (r == 5) {
					return xaStdCmpPair(a, b)
				} else if (r == 6) {
					return xaStdCmpVec(a, b)
				} else if (r == 0) {
					return xaStdCmpNum(a, b)
				} else {
					return xaStdCmpF64(a, b)
				}
			}()
			return xaStdRmsPairs(
				r,
				alTail(t1),
				alCons(func() any { if (c <= 0) { return []any{b, a} }; return []any{a, b} }(), acc),
			)
		}
	}
}

// Sorts a homogeneous same-rank bucket without allocating decoration tuples.
func xaStdSortRank(r any, ks any) any {
	if ((ks == nil) || (alTail(ks) == nil)) {
		return ks
	} else {
		return xaStdRmsLoop(r, xaStdRmsPairs(r, ks, nil), -1)
	}
}

// Concatenates two sorted rank buckets without copying when either side is empty.
func xaStdCatBucket(a any, b any) any {
	if (a == nil) {
		return b
	} else if (b == nil) {
		return a
	} else {
		return append(a, b)
	}
}

// Partitions mixed keys by canonical type rank in one pass, sorts each non-empty bucket undecorated, and joins them.
func xaStdBucketLoop(ks any, b0 any, b1 any, b2 any, b3 any, b4 any, b5 any, b6 any, b7 any) any {
	if (ks == nil) {
		__th_1 := func() any { if ((b7 == nil) || (alTail(b7) == nil)) { return b7 }; return xaStdSortDecorated(b7) }()
		__th_2 := xaStdCatBucket(xaStdSortRank(6, b6), __th_1)
		__th_3 := xaStdCatBucket(xaStdSortRank(5, b5), __th_2)
		__th_4 := xaStdCatBucket(b4, __th_3)
		__th_5 := xaStdCatBucket(
			func() any { if ((b3 == nil) || (alTail(b3) == nil)) { return b3 }; return xaStdSortDecorated(b3) }(),
			__th_4,
		)
		__th_6 := xaStdCatBucket(xaStdSortKeys(b2), __th_5)
		__th_7 := xaStdCatBucket(xaStdSortRank(1, b1), __th_6)
		return xaStdCatBucket(xaStdSortRank(0, b0), __th_7)
	} else {
		k := alHead(ks)
		rest := alTail(ks)
		if stringp(k) {
			return xaStdBucketLoop(rest, b0, b1, alCons(k, b2), b3, b4, b5, b6, b7)
		} else if numberp(k) {
			return xaStdBucketLoop(rest, alCons(k, b0), b1, b2, b3, b4, b5, b6, b7)
		} else if symbolp(k) {
			return xaStdBucketLoop(rest, b0, b1, b2, alCons(k, b3), b4, b5, b6, b7)
		} else if pairp(k) {
			return xaStdBucketLoop(rest, b0, b1, b2, b3, b4, alCons(k, b5), b6, b7)
		} else if vecp(k) {
			return xaStdBucketLoop(rest, b0, b1, b2, b3, b4, b5, alCons(k, b6), b7)
		} else if (k == nil) {
			return xaStdBucketLoop(rest, b0, b1, b2, b3, alCons(k, b4), b5, b6, b7)
		} else if f64p(k) {
			return xaStdBucketLoop(rest, b0, alCons(k, b1), b2, b3, b4, b5, b6, b7)
		} else {
			return xaStdBucketLoop(rest, b0, b1, b2, b3, b4, b5, b6, alCons(k, b7))
		}
	}
}

// Runtime hook (xfn___xa_sort_keys) sorting raw HAMT map-keys into deterministic canonical order.
func xaStdSortKeys(ks any) any {
	if (ks == nil) {
		return nil
	} else {
		t1 := alTail(ks)
		if (t1 == nil) {
			return ks
		} else {
			a := alHead(ks)
			b := alHead(t1)
			t2 := alTail(t1)
			if (t2 == nil) {
				return xaStdSort2(a, b, ks)
			} else {
				c := alHead(t2)
				t3 := alTail(t2)
				if (t3 == nil) {
					if (stringp(a) && stringp(b) && stringp(c)) {
						return xaStdSort3Str(a, b, c, ks)
					} else {
						return xaStdBucketLoop(ks, nil, nil, nil, nil, nil, nil, nil, nil)
					}
				} else {
					d := alHead(t3)
					t4 := alTail(t3)
					if (t4 == nil) {
						if (stringp(a) && stringp(b) && stringp(c) && stringp(d)) {
							return xaStdSort4Str(a, b, c, d)
						} else {
							return xaStdBucketLoop(ks, nil, nil, nil, nil, nil, nil, nil, nil)
						}
					} else if (stringp(a) && stringp(b) && stringp(c) && stringp(d) && alTruthy(xaStdAllStrP(t4))) {
						return xaStdSortStrKeys(a, b, c, d, t4)
					} else {
						return xaStdBucketLoop(ks, nil, nil, nil, nil, nil, nil, nil, nil)
					}
				}
			}
		}
	}
}

