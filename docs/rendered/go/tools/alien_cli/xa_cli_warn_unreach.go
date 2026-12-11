// [Alien pure view (go) | 56 fns, 0 structs | 3 effectful]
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

// True when byte `c` is a Lisp delimiter matching `xa-std-is-delim` in `src/xa_stdlib.aln`.
// local
func xacWuDelimP(c int64) bool {
	return ((c == 9) ||
		(c == 10) ||
		(c == 13) ||
		(c == 32) ||
		(c == 34) ||
		(c == 39) ||
		(c == 40) ||
		(c == 41) ||
		(c == 44) ||
		(c == 59) ||
		(c == 96))
}

// Advance to the end of a bare atom starting at `i` in `s`, matching `xa-std-scan-atom`.
// local
func xacWuTokEnd(s string, i int64, n int64) int64 {
	if ((i < n) && (!(alTruthy(xacWuDelimP(alAt(s, i)))))) {
		return xacWuTokEnd(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Skip a double-quoted string literal starting right after `"`, returning `(vec next-i next-ln next-ls)` or nil on EOF.
// local
func xacWuSkipStr(s string, i int64, n int64, ln int64, ls int64) any {
	if (i >= n) {
		return nil
	} else if (alAt(s, i) == 92) {
		if (alWrap((i + 1)) >= n) {
			return nil
		} else {
			nc := alAt(s, alWrap((i + 1)))
			return xacWuSkipStr(
				s,
				alWrap((i + 2)),
				n,
				func() any { if (nc == 10) { return alWrap((ln + 1)) }; return ln }(),
				func() any { if (nc == 10) { return alWrap((i + 2)) }; return ls }(),
			)
		}
	} else if (alAt(s, i) == 34) {
		return []any{alWrap((i + 1)), ln, ls}
	} else if (alAt(s, i) == 10) {
		return xacWuSkipStr(s, alWrap((i + 1)), n, alWrap((ln + 1)), alWrap((i + 1)))
	} else {
		return xacWuSkipStr(s, alWrap((i + 1)), n, ln, ls)
	}
}

// Decode a single backslash escape character inside a `|...|` bar-quoted symbol, matching `xa-std-unesc`.
// local
func xacWuUnesc(c int64) string {
	if (c == 110) {
		return "\n"
	} else if (c == 116) {
		return "\t"
	} else if (c == 114) {
		return "\r"
	} else if (c == 34) {
		return "\""
	} else if (c == 92) {
		return "\\"
	} else {
		return bytesByte(c)
	}
}

// Scan a `|...|` bar-quoted symbol starting right after `|`, returning `(vec next-i next-ln next-ls text)` or nil on EOF.
// local
func xacWuReadBar(s string, i int64, n int64, ln int64, ls int64, acc XacStrlist) any {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if (c == 92) {
			if (alWrap((i + 1)) >= n) {
				return nil
			} else {
				nc := alAt(s, alWrap((i + 1)))
				nln := func() any { if (nc == 10) { return alWrap((ln + 1)) }; return ln }()
				nls := func() any { if (nc == 10) { return alWrap((i + 2)) }; return ls }()
				return xacWuReadBar(s, alWrap((i + 2)), n, nln, nls, alCons(xacWuUnesc(nc), acc))
			}
		} else if (c == 124) {
			return []any{alWrap((i + 1)), ln, ls, bytesConcat(reverse(acc))}
		} else if (c == 10) {
			return xacWuReadBar(s, alWrap((i + 1)), n, alWrap((ln + 1)), alWrap((i + 1)), alCons("\n", acc))
		} else {
			return xacWuReadBar(s, alWrap((i + 1)), n, ln, ls, alCons(bytesByte(c), acc))
		}
	}
}

// Advance past contiguous ASCII decimal digits in `s` starting at `i`.
// local
func xacWuScanDigits(s string, i int64, n int64) int64 {
	if ((i < n) && (alAt(s, i) >= 48) && (alAt(s, i) <= 57)) {
		return xacWuScanDigits(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// True when bare token `tok` matches Alien's base-10 integer or f64 literal grammar (`xa-std-parse-atom`).
// local
func xacWuNumTokP(tok string) bool {
	n := alLen(tok)
	if (n == 0) {
		return nil
	} else {
		c0 := alAt(tok, 0)
		signed := ((c0 == 45) || (c0 == 43))
		i1 := func() any { if alTruthy(signed) { return 1 }; return 0 }()
		e1 := xacWuScanDigits(tok, i1, n)
		if (e1 == i1) {
			return nil
		} else if (e1 == n) {
			return (!(c0 == 43))
		} else {
			dot := ((e1 < n) && (alAt(tok, e1) == 46))
			e2 := func() any { if alTruthy(dot) { return xacWuScanDigits(tok, alWrap((e1 + 1)), n) }; return e1 }()
			if (alTruthy(dot) && (e2 == alWrap((e1 + 1)))) {
				return nil
			} else {
				e3 := func() any {
					if ((e2 < n) && ((alAt(tok, e2) == 101) || (alAt(tok, e2) == 69))) {
						j := func() any {
							if ((alWrap((e2 + 1)) < n) &&
								((alAt(tok, alWrap((e2 + 1))) == 45) || (alAt(tok, alWrap((e2 + 1))) == 43))) {
								return alWrap((e2 + 2))
							} else {
								return alWrap((e2 + 1))
							}
						}()
						k := xacWuScanDigits(tok, j, n)
						if (k == j) {
							return -1
						} else {
							return k
						}
					} else {
						return e2
					}
				}()
				return ((e3 == n) && (alTruthy(dot) || (e3 > e2)))
			}
		}
	}
}

// Convert any stray `'dot` marker node back to an ordinary `'sym` `"."` node.
// local
func xacWuUndot(nd []any) []any {
	if alEq(alAt(nd, 0), alSym("dot")) {
		return []any{alSym("sym"), ".", alAt(nd, 2), alAt(nd, 3), alAt(nd, 4), alAt(nd, 5)}
	} else {
		return nd
	}
}

// Reverse accumulated frame elements while normalizing any stray `'dot` markers to `'sym` `"."`.
// local
func xacWuFixDots(rxs [][]any, acc [][]any) [][]any {
	if (rxs == nil) {
		return acc
	} else {
		return xacWuFixDots(alTail(rxs), alCons(xacWuUndot(alHead(rxs)), acc))
	}
}

// True when reversed frame elements `rxs` have a bare `'dot` marker in penultimate position.
// local
func xacWuDotPenultP(rxs [][]any) bool {
	return (pairp(rxs) &&
		pairp(alTail(rxs)) &&
		pairp(alTail(alTail(rxs))) &&
		alEq(alAt(nth(1, rxs), 0), alSym("dot")))
}

// Attach finished spanned node `nd` onto pending prefix frames and the enclosing list/vector or top-level list.
// local
func xacWuAttach(nd []any, open [][]any, tops [][]any) struct{ Head [][]any; Tail [][]any } {
	if (open == nil) {
		return struct{ Head [][]any; Tail [][]any }{Head: nil, Tail: alCons(nd, tops)}
	} else if alEq(alAt(alHead(open), 0), alSym("pfx")) {
		pf := alHead(open)
		return xacWuAttach(
			[]any{alAt(pf, 1), nd, alAt(pf, 2), alAt(pf, 3), alAt(pf, 4), alAt(nd, 5)},
			alTail(open),
			tops,
		)
	} else {
		fr := alHead(open)
		return struct{ Head [][]any; Tail [][]any }{Head: alCons([]any{alAt(fr, 0), alCons(nd, alAt(fr, 1)), alAt(fr, 2), alAt(fr, 3), alAt(fr, 4)}, alTail(open)), Tail: tops}
	}
}

// Close the active `'list` or `'vec` frame on `)` at byte `i`, returning `(cons open tops)` or nil on syntax error.
// local
func xacWuCloseParen(i int64, open [][]any, tops [][]any) any {
	if ((open == nil) || alEq(alAt(alHead(open), 0), alSym("pfx"))) {
		return nil
	} else {
		fr := alHead(open)
		fkind := alAt(fr, 0)
		ritems := alAt(fr, 1)
		ln := alAt(fr, 2)
		col := alAt(fr, 3)
		s0 := alAt(fr, 4)
		if alEq(fkind, alSym("vec")) {
			if alTruthy(xacWuDotPenultP(ritems)) {
				return nil
			} else {
				return xacWuAttach(
					[]any{alSym("vec"), xacWuFixDots(ritems, nil), ln, col, s0, alWrap((i + 1))},
					alTail(open),
					tops,
				)
			}
		} else if alTruthy(xacWuDotPenultP(ritems)) {
			nd := []any{
				alSym("dlist"),
				alCons(xacWuFixDots(alTail(alTail(ritems)), nil), xacWuUndot(alHead(ritems))),
				ln,
				col,
				s0,
				alWrap((i + 1)),
			}
			return xacWuAttach(nd, alTail(open), tops)
		} else {
			return xacWuAttach(
				[]any{alSym("list"), xacWuFixDots(ritems, nil), ln, col, s0, alWrap((i + 1))},
				alTail(open),
				tops,
			)
		}
	}
}

// Explicit-stack spanned S-expression reader matching `xa-std-parse-lisp` (shebang, `#(...)`, `|...|`, dotted pairs).
// local
func xacWuParseLoop(s string, i int64, n int64, ln int64, ls int64, open [][]any, tops [][]any) [][]any {
	if (i >= n) {
		if (open == nil) {
			return xacWuFixDots(tops, nil)
		} else {
			panic("non-exhaustive")
		}
	} else {
		c := alAt(s, i)
		if ((i == 0) && (c == 35) && (1 < n) && (alAt(s, 1) == 33)) {
			nl := stringFind(s, "\n", 0)
			if (nl < 0) {
				return nil
			} else {
				return xacWuParseLoop(s, alWrap((nl + 1)), n, 2, alWrap((nl + 1)), open, tops)
			}
		} else if (c == 10) {
			return xacWuParseLoop(s, alWrap((i + 1)), n, alWrap((ln + 1)), alWrap((i + 1)), open, tops)
		} else if ((c == 32) || (c == 9) || (c == 13)) {
			return xacWuParseLoop(s, alWrap((i + 1)), n, ln, ls, open, tops)
		} else if (c == 59) {
			nl := stringFind(s, "\n", i)
			if (nl < 0) {
				if (open == nil) {
					return xacWuFixDots(tops, nil)
				} else {
					panic("non-exhaustive")
				}
			} else {
				return xacWuParseLoop(s, alWrap((nl + 1)), n, alWrap((ln + 1)), alWrap((nl + 1)), open, tops)
			}
		} else if (c == 40) {
			return xacWuParseLoop(
				s,
				alWrap((i + 1)),
				n,
				ln,
				ls,
				alCons([]any{alSym("list"), nil, ln, alWrap((alWrap((i - ls)) + 1)), i}, open),
				tops,
			)
		} else if ((c == 35) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 40)) {
			return xacWuParseLoop(
				s,
				alWrap((i + 2)),
				n,
				ln,
				ls,
				alCons([]any{alSym("vec"), nil, ln, alWrap((alWrap((i - ls)) + 1)), i}, open),
				tops,
			)
		} else if (c == 41) {
			atR := xacWuCloseParen(i, open, tops)
			if (atR == nil) {
				return nil
			} else {
				return xacWuParseLoop(s, alWrap((i + 1)), n, ln, ls, alHead(atR), alTail(atR))
			}
		} else if (c == 39) {
			return xacWuParseLoop(
				s,
				alWrap((i + 1)),
				n,
				ln,
				ls,
				alCons([]any{alSym("pfx"), alSym("quote"), ln, alWrap((alWrap((i - ls)) + 1)), i}, open),
				tops,
			)
		} else if (c == 96) {
			return xacWuParseLoop(
				s,
				alWrap((i + 1)),
				n,
				ln,
				ls,
				alCons([]any{alSym("pfx"), alSym("qq"), ln, alWrap((alWrap((i - ls)) + 1)), i}, open),
				tops,
			)
		} else if (c == 44) {
			sp := ((alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 64))
			return xacWuParseLoop(
				s,
				alWrap((i + func() any { if alTruthy(sp) { return 2 }; return 1 }())),
				n,
				ln,
				ls,
				alCons([]any{
					alSym("pfx"),
					func() any { if alTruthy(sp) { return alSym("unqs") }; return alSym("unq") }(),
					ln,
					alWrap((alWrap((i - ls)) + 1)),
					i,
				}, open),
				tops,
			)
		} else if (c == 34) {
			r := xacWuSkipStr(s, alWrap((i + 1)), n, ln, ls)
			if (r == nil) {
				return nil
			} else {
				atR := xacWuAttach(
					[]any{alSym("str"), "", ln, alWrap((alWrap((i - ls)) + 1)), i, alAt(r, 0)},
					open,
					tops,
				)
				return xacWuParseLoop(s, alAt(r, 0), n, alAt(r, 1), alAt(r, 2), alHead(atR), alTail(atR))
			}
		} else if (c == 124) {
			r := xacWuReadBar(s, alWrap((i + 1)), n, ln, ls, nil)
			if (r == nil) {
				return nil
			} else {
				atR := xacWuAttach(
					[]any{alSym("bsym"), alAt(r, 3), ln, alWrap((alWrap((i - ls)) + 1)), i, alAt(r, 0)},
					open,
					tops,
				)
				return xacWuParseLoop(s, alAt(r, 0), n, alAt(r, 1), alAt(r, 2), alHead(atR), alTail(atR))
			}
		} else {
			e := xacWuTokEnd(s, alWrap((i + 1)), n)
			tok := alSub(s, i, e)
			pfxP := (pairp(open) && alEq(alAt(alHead(open), 0), alSym("pfx")))
			kind := func() any {
				if ((!alTruthy(pfxP)) && alEqual(tok, ".")) {
					return alSym("dot")
				} else if alTruthy(xacWuNumTokP(tok)) {
					return alSym("num")
				} else {
					return alSym("sym")
				}
			}()
			atR := xacWuAttach([]any{kind, tok, ln, alWrap((alWrap((i - ls)) + 1)), i, e}, open, tops)
			return xacWuParseLoop(s, e, n, ln, ls, alHead(atR), alTail(atR))
		}
	}
}

// Push paired `(cons span-elem real-elem)` entries for a proper list, returning updated worklist or nil on mismatch.
// local
func xacWuPairList(ses [][]any, r any, stk []any) any {
	if (ses == nil) {
		if (r == nil) {
			return alCons(true, stk)
		} else {
			return nil
		}
	} else if (!pairp(r)) {
		return nil
	} else {
		return xacWuPairList(alTail(ses), alTail(r), alCons(alCons(alHead(ses), alHead(r)), stk))
	}
}

// Push paired `(cons span-elem real-elem)` entries for a dotted list, returning `(cons t stk)` or nil on mismatch.
// local
func xacWuPairDlist(ses [][]any, tl []any, r any, stk []any) any {
	if (ses == nil) {
		return alCons(true, alCons(alCons(tl, r), stk))
	} else if (!pairp(r)) {
		return nil
	} else {
		return xacWuPairDlist(alTail(ses), tl, alTail(r), alCons(alCons(alHead(ses), alHead(r)), stk))
	}
}

// Push paired `(cons span-elem real-elem)` entries for a vector literal, returning `(cons t stk)` or nil on mismatch.
// local
func xacWuPairVec(ses [][]any, rv any, idx int64, stk []any) any {
	if (ses == nil) {
		return alCons(true, stk)
	} else {
		return xacWuPairVec(
			alTail(ses),
			rv,
			alWrap((idx + 1)),
			alCons(alCons(alHead(ses), alVecRef(rv, idx)), stk),
		)
	}
}

// Iterative fail-closed structural parity check verifying a spanned AST matches `xa-std-parse-lisp` output exactly.
// local
func xacWuParityStk(stk []any) bool {
	if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		nd := alHead(it)
		r := alTail(it)
		rest := alTail(stk)
		k := alAt(nd, 0)
		if alEq(k, alSym("sym")) {
			low := stringDowncase(alAt(nd, 1))
			if alEqual(low, "nil") {
				return ((r == nil) && alTruthy(xacWuParityStk(rest)))
			} else {
				return (symbolp(r) && (!(r == nil)) && alEqual(alStr(r), low) && alTruthy(xacWuParityStk(rest)))
			}
		} else if alEq(k, alSym("bsym")) {
			low := stringDowncase(alAt(nd, 1))
			return (symbolp(r) && (!(r == nil)) && alEqual(alStr(r), low) && alTruthy(xacWuParityStk(rest)))
		} else if alEq(k, alSym("str")) {
			return (stringp(r) && alTruthy(xacWuParityStk(rest)))
		} else if alEq(k, alSym("num")) {
			return ((numberp(r) || f64p(r)) && alTruthy(xacWuParityStk(rest)))
		} else if (alEq(k, alSym("quote")) ||
			alEq(k, alSym("qq")) ||
			alEq(k, alSym("unq")) ||
			alEq(k, alSym("unqs"))) {
			qsym := func() any {
				if alEq(k, alSym("quote")) {
					return alSym("quote")
				} else if alEq(k, alSym("qq")) {
					return alSym("quasiquote")
				} else if alEq(k, alSym("unq")) {
					return alSym("unquote")
				} else {
					return alSym("unquote-splicing")
				}
			}()
			return (pairp(r) &&
				alEq(alHead(r), qsym) &&
				pairp(alTail(r)) &&
				(alTail(alTail(r)) == nil) &&
				alTruthy(xacWuParityStk(alCons(alCons(alAt(nd, 1), nth(1, r)), rest))))
		} else if alEq(k, alSym("vec")) {
			return (vecp(r) &&
				(alLen(alAt(nd, 1)) == alLen(r)) &&
				alTruthy(func() any {
					pr := xacWuPairVec(alAt(nd, 1), r, 0, rest)
					return alAnd((!(pr == nil)), func() any { return xacWuParityStk(alTail(pr)) })
				}()))
		} else if alEq(k, alSym("list")) {
			pr := xacWuPairList(alAt(nd, 1), r, rest)
			return ((!(pr == nil)) && alTruthy(xacWuParityStk(alTail(pr))))
		} else if alEq(k, alSym("dlist")) {
			pr := xacWuPairDlist(alHead(alAt(nd, 1)), alTail(alAt(nd, 1)), r, rest)
			return ((!(pr == nil)) && alTruthy(xacWuParityStk(alTail(pr))))
		} else {
			return nil
		}
	}
}

// Keep only top-level spanned forms whose structure agrees 100% with the corresponding `xa-std-parse-lisp` form.
// local
func xacWuFilterParity(sfs [][]any, rfs []any, acc [][]any) [][]any {
	if ((sfs == nil) && (rfs == nil)) {
		return reverse(acc)
	} else if ((sfs == nil) || (rfs == nil)) {
		return nil
	} else if alTruthy(xacWuParityStk([]any{alCons(alHead(sfs), alHead(rfs))})) {
		return xacWuFilterParity(alTail(sfs), alTail(rfs), alCons(alHead(sfs), acc))
	} else {
		return xacWuFilterParity(alTail(sfs), alTail(rfs), acc)
	}
}

// Back up byte index `e` past any UTF-8 continuation bytes (`0x80..0xBF`) so truncation never splits a character.
// local
func xacWuTrimUtf8(src string, s0 int64, e int64) int64 {
	if ((e > s0) && (alAt(src, e) >= 128) && (alAt(src, e) < 192)) {
		return xacWuTrimUtf8(src, s0, alWrap((e - 1)))
	} else {
		return e
	}
}

// Extract a UTF-8-safe single-line source snippet (at most 64 bytes) for spanned node `nd`.
// local
func xacWuSnippet(src string, nd []any) string {
	s0 := alAt(nd, 4)
	e0 := alAt(nd, 5)
	nl := stringFind(src, "\n", s0)
	e1 := func() any { if ((nl >= 0) && (nl < e0)) { return nl }; return e0 }()
	e2 := func() any { if ((e1 > s0) && (alAt(src, alWrap((e1 - 1))) == 13)) { return alWrap((e1 - 1)) }; return e1 }()
	e3 := func() any { if (alWrap((e2 - s0)) > 64) { return xacWuTrimUtf8(src, s0, alWrap((s0 + 64))) }; return e2 }()
	if (e3 > s0) {
		return alSub(src, s0, e3)
	} else {
		return ""
	}
}

// Lowercased symbol name of spanned node `nd`, or "" if not a `'sym` or `'bsym` node.
// local
func xacWuSymLow(nd []any) string {
	if (alEq(alAt(nd, 0), alSym("sym")) || alEq(alAt(nd, 0), alSym("bsym"))) {
		return stringDowncase(alAt(nd, 1))
	} else {
		return ""
	}
}

// Lowercased head symbol of spanned `'list` node `nd`, or "".
// local
func xacWuHead(nd []any) string {
	if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
		return xacWuSymLow(alHead(alAt(nd, 1)))
	} else {
		return ""
	}
}

// Extract lowercased binder name from a spanned parameter or let-binding LHS node.
// local
func xacWuBinderName(nd []any) string {
	if (alEq(alAt(nd, 0), alSym("sym")) || alEq(alAt(nd, 0), alSym("bsym"))) {
		return stringDowncase(alAt(nd, 1))
	} else if (alEq(alAt(nd, 0), alSym("list")) && pairp(alAt(nd, 1))) {
		return xacWuSymLow(alHead(alAt(nd, 1)))
	} else {
		return ""
	}
}

// Bind all parameter names of a spanned parameter list node into `env`.
// local
func xacWuBindParams(ps any, env XacStrset) XacStrset {
	if (!pairp(ps)) {
		return env
	} else {
		nm := xacWuBinderName(alHead(ps))
		return xacWuBindParams(
			alTail(ps),
			func() any { if (alEqual(nm, "") || alEqual(nm, "_")) { return env }; return alPut(env, nm, true) }(),
		)
	}
}

// Skip optional `-> Type` and effect tag clauses at the start of a spanned body list.
// local
func xacWuSkipRetEff(body [][]any) [][]any {
	b1 := func() any { if (pairp(body) && alEqual(xacWuSymLow(alHead(body)), "->") && pairp(alTail(body))) { return alTail(alTail(body)) }; return body }()
	h := func() any { if pairp(b1) { return alHead(b1) }; return nil }()
	hs := func() any { if alTruthy(h) { return xacWuSymLow(h) }; return "" }()
	hcs := func() any { if alTruthy(h) { return xacWuHead(h) }; return "" }()
	if (pairp(b1) &&
		pairp(alTail(b1)) &&
		(alTruthy(xacStartsWithP(hs, "!")) || alTruthy(xacStartsWithP(hcs, "!")))) {
		return alTail(b1)
	} else {
		return b1
	}
}

// Insert variant constructor names from one `(data ...)` variant list into `acc`.
// local
func xacWuAddDataVariants(vs [][]any, acc XacStrset) XacStrset {
	if (vs == nil) {
		return acc
	} else {
		v := alHead(vs)
		nm := func() any {
			if (alEq(alAt(v, 0), alSym("sym")) || alEq(alAt(v, 0), alSym("bsym"))) {
				return stringDowncase(alAt(v, 1))
			} else if (alEq(alAt(v, 0), alSym("list")) && pairp(alAt(v, 1))) {
				return xacWuSymLow(alHead(alAt(v, 1)))
			} else {
				return ""
			}
		}()
		return xacWuAddDataVariants(
			alTail(vs),
			func() any { if alEqual(nm, "") { return acc }; return alPut(acc, nm, true) }(),
		)
	}
}

// Insert symbol names from an `(import mod :only (...))` list into `acc`.
// local
func xacWuAddOnlySyms(xs [][]any, acc XacStrset) XacStrset {
	if (xs == nil) {
		return acc
	} else {
		nm := xacWuSymLow(alHead(xs))
		return xacWuAddOnlySyms(
			alTail(xs),
			func() any { if alEqual(nm, "") { return acc }; return alPut(acc, nm, true) }(),
		)
	}
}

// Scan `(import mod opts...)` clauses, adding `:only` names to `dvars` and flagging unqualified imports.
// local
func xacWuScanImportOpts(opts [][]any, dvars XacStrset, hasAs bool, hasOnly bool) struct{ Head XacStrset; Tail bool } {
	if (opts == nil) {
		return struct{ Head XacStrset; Tail bool }{Head: dvars, Tail: (!(alTruthy(hasAs) || alTruthy(hasOnly)))}
	} else {
		kw := xacWuSymLow(alHead(opts))
		if (alEqual(kw, ":as") && pairp(alTail(opts))) {
			return xacWuScanImportOpts(alTail(alTail(opts)), dvars, true, hasOnly)
		} else if (alEqual(kw, ":only") && pairp(alTail(opts)) && alEq(alAt(nth(1, opts), 0), alSym("list"))) {
			return xacWuScanImportOpts(
				alTail(alTail(opts)),
				xacWuAddOnlySyms(alAt(nth(1, opts), 1), dvars),
				hasAs,
				true,
			)
		} else {
			return struct{ Head XacStrset; Tail bool }{Head: dvars, Tail: true}
		}
	}
}

// Collect `(vec dvars has-unqual-imp macs)` across top-level and `(module ...)` forms.
// local
func xacWuCollectTopInfo(forms [][]any, dvars XacStrset, unqual bool, macs XacStrset) []any {
	if (forms == nil) {
		return []any{dvars, unqual, macs}
	} else {
		f := alHead(forms)
		h := xacWuHead(f)
		if (alEqual(h, "module") && pairp(alAt(f, 1)) && pairp(alTail(alAt(f, 1)))) {
			return xacWuCollectTopInfo(append(alTail(alTail(alAt(f, 1))), alTail(forms)), dvars, unqual, macs)
		} else if (alEqual(h, "data") && pairp(alAt(f, 1)) && pairp(alTail(alAt(f, 1)))) {
			return xacWuCollectTopInfo(
				alTail(forms),
				xacWuAddDataVariants(alTail(alTail(alAt(f, 1))), dvars),
				unqual,
				macs,
			)
		} else if (alEqual(h, "import") && pairp(alAt(f, 1)) && pairp(alTail(alAt(f, 1)))) {
			ir := xacWuScanImportOpts(alTail(alTail(alAt(f, 1))), dvars, nil, nil)
			return xacWuCollectTopInfo(
				alTail(forms),
				alHead(ir),
				alOr(unqual, func() any { return alTail(ir) }),
				macs,
			)
		} else if (alEqual(h, "defmacro") && pairp(alAt(f, 1)) && pairp(alTail(alAt(f, 1)))) {
			mn := xacWuSymLow(nth(1, alAt(f, 1)))
			return xacWuCollectTopInfo(
				alTail(forms),
				dvars,
				unqual,
				func() any { if alEqual(mn, "") { return macs }; return alPut(macs, mn, true) }(),
			)
		} else {
			return xacWuCollectTopInfo(alTail(forms), dvars, unqual, macs)
		}
	}
}

// Bind pattern variables from a spanned `match` pattern (list, dotted pair, or vector) into `env`.
// local
func xacWuBindPatStk(stk [][]any, env XacStrset) XacStrset {
	if (stk == nil) {
		return env
	} else {
		p := alHead(stk)
		rest := alTail(stk)
		if (alEq(alAt(p, 0), alSym("sym")) || alEq(alAt(p, 0), alSym("bsym"))) {
			nm := stringDowncase(alAt(p, 1))
			return xacWuBindPatStk(
				rest,
				func() any {
					if (alEqual(nm, "_") ||
						alEqual(nm, "nil") ||
						alEqual(nm, "t") ||
						alEqual(nm, ".") ||
						alTruthy(xacStartsWithP(nm, ":"))) {
						return env
					} else {
						return alPut(env, nm, true)
					}
				}(),
			)
		} else if alEq(alAt(p, 0), alSym("list")) {
			h := xacWuHead(p)
			if (alEqual(h, "quote") || alEqual(h, "quasiquote")) {
				return xacWuBindPatStk(rest, env)
			} else {
				return xacWuBindPatStk(
					func() any { if pairp(alAt(p, 1)) { return append(alTail(alAt(p, 1)), rest) }; return rest }(),
					env,
				)
			}
		} else if alEq(alAt(p, 0), alSym("dlist")) {
			return xacWuBindPatStk(append(alHead(alAt(p, 1)), alCons(alTail(alAt(p, 1)), rest)), env)
		} else if alEq(alAt(p, 0), alSym("vec")) {
			return xacWuBindPatStk(append(alAt(p, 1), rest), env)
		} else {
			return xacWuBindPatStk(rest, env)
		}
	}
}

// True when spanned `cond` test node `tst` is an unshadowed unconditional catch-all (`t`, `else`, or `otherwise`).
// local
func xacWuCondCatchallP(tst []any, env XacStrset) bool {
	if (!(alEq(alAt(tst, 0), alSym("sym")) || alEq(alAt(tst, 0), alSym("bsym")))) {
		return nil
	} else {
		nm := stringDowncase(alAt(tst, 1))
		return ((alEqual(nm, "t") || alEqual(nm, "else") || alEqual(nm, "otherwise")) && (!(alHas(env, nm))))
	}
}

// True when a spanned `match` pattern is an unconditional catch-all (`_`, `else`, safe bare variable, or `or` with one).
// local
func xacWuMatchCatchallP(pat []any, dvars XacStrset, unqual bool) bool {
	if (alEq(alAt(pat, 0), alSym("sym")) || alEq(alAt(pat, 0), alSym("bsym"))) {
		raw := alAt(pat, 1)
		low := stringDowncase(raw)
		c0 := func() any { if (alLen(raw) > 0) { return alAt(raw, 0) }; return 0 }()
		if (alEqual(low, "_") || alEqual(low, "else")) {
			return true
		} else if (alEqual(low, "nil") || alEqual(low, "t") || alEqual(low, ".")) {
			return nil
		} else if (alTruthy(xacStartsWithP(low, ":")) || (stringFind(raw, "/", 0) >= 0)) {
			return nil
		} else if alHas(dvars, low) {
			return nil
		} else if ((c0 >= 65) && (c0 <= 90)) {
			return nil
		} else if alTruthy(unqual) {
			return nil
		} else {
			return true
		}
	} else if (alEq(alAt(pat, 0), alSym("list")) && alEqual(xacWuHead(pat), "or")) {
		return xacWuAnyCatchallP(alTail(alAt(pat, 1)), dvars, unqual)
	} else {
		return nil
	}
}

// True when any pattern in `ps` is an unconditional catch-all.
// local
func xacWuAnyCatchallP(ps [][]any, dvars XacStrset, unqual bool) bool {
	if (ps == nil) {
		return nil
	} else if alTruthy(xacWuMatchCatchallP(alHead(ps), dvars, unqual)) {
		return true
	} else {
		return xacWuAnyCatchallP(alTail(ps), dvars, unqual)
	}
}

// Push `(vec node env qq)` frames for reversed spanned nodes `rxs` onto `stk`.
// local
func xacWuPushNodesRev(rxs [][]any, env XacStrset, qq int64, stk [][]any) [][]any {
	if (rxs == nil) {
		return stk
	} else {
		return xacWuPushNodesRev(alTail(rxs), env, qq, alCons([]any{alHead(rxs), env, qq}, stk))
	}
}

// Push `(vec node env qq)` frames for spanned nodes `xs` onto `stk` preserving source order.
// local
func xacWuPushNodes(xs [][]any, env XacStrset, qq int64, stk [][]any) [][]any {
	return xacWuPushNodesRev(reverse(xs), env, qq, stk)
}

// Check `cond` clauses for arms after an unconditional catch-all, pushing reachable arms onto `stk`.
// local
func xacWuCheckCond(cls [][]any, seen bool, src string, env XacStrset, stk [][]any, ws [][]any) []any {
	if (cls == nil) {
		return []any{stk, ws}
	} else {
		cl := alHead(cls)
		if alTruthy(seen) {
			w := []any{
				"unreachable",
				xacWuSnippet(src, cl),
				"unreachable cond arm after unconditional catch-all",
				alAt(cl, 2),
				alAt(cl, 3),
			}
			return xacWuCheckCond(alTail(cls), true, src, env, stk, alCons(w, ws))
		} else if (alEq(alAt(cl, 0), alSym("list")) && pairp(alAt(cl, 1))) {
			elems := alAt(cl, 1)
			tst := alHead(elems)
			ca := xacWuCondCatchallP(tst, env)
			stk2 := xacWuPushNodes(elems, env, 0, stk)
			return xacWuCheckCond(alTail(cls), ca, src, env, stk2, ws)
		} else {
			return xacWuCheckCond(alTail(cls), nil, src, env, stk, ws)
		}
	}
}

// Check `match` clauses for arms after an unguarded catch-all, pushing reachable guards/bodies onto `stk`.
// local
func xacWuCheckMatch(cls [][]any, seen bool, src string, env XacStrset, dvars XacStrset, unqual bool, stk [][]any, ws [][]any) []any {
	if (cls == nil) {
		return []any{stk, ws}
	} else {
		cl := alHead(cls)
		if alTruthy(seen) {
			w := []any{
				"unreachable",
				xacWuSnippet(src, cl),
				"unreachable match arm after unguarded catch-all pattern",
				alAt(cl, 2),
				alAt(cl, 3),
			}
			return xacWuCheckMatch(alTail(cls), true, src, env, dvars, unqual, stk, alCons(w, ws))
		} else if (alEq(alAt(cl, 0), alSym("list")) && pairp(alAt(cl, 1))) {
			elems := alAt(cl, 1)
			pat := alHead(elems)
			crest := alTail(elems)
			guarded := (pairp(crest) && alEqual(xacWuSymLow(alHead(crest)), ":when"))
			env2 := func() any { if alEqual(xacWuSymLow(pat), "else") { return env }; return xacWuBindPatStk([]any{pat}, env) }()
			bodyNodes := func() any { if alTruthy(guarded) { return alTail(crest) }; return crest }()
			stk2 := xacWuPushNodes(bodyNodes, env2, 0, stk)
			ca := alAnd((!alTruthy(guarded)), func() any { return xacWuMatchCatchallP(pat, dvars, unqual) })
			return xacWuCheckMatch(alTail(cls), ca, src, env, dvars, unqual, stk2, ws)
		} else {
			return xacWuCheckMatch(alTail(cls), nil, src, env, dvars, unqual, stk, ws)
		}
	}
}

// Check `(if test then [else])` for constant `nil`/`t` conditions with dead branches.
// local
func xacWuCheckIf(args [][]any, src string, env XacStrset, stk [][]any, ws [][]any) []any {
	if ((args == nil) || (alTail(args) == nil)) {
		return []any{xacWuPushNodes(args, env, 0, stk), ws}
	} else {
		tst := alHead(args)
		thn := nth(1, args)
		hasEls := pairp(alTail(alTail(args)))
		els := func() any { if alTruthy(hasEls) { return nth(2, args) }; return nil }()
		tlow := xacWuSymLow(tst)
		if (alEq(alAt(tst, 0), alSym("sym")) && alEqual(tlow, "nil") && (!(alHas(env, "nil")))) {
			w := []any{
				"unreachable",
				xacWuSnippet(src, thn),
				"dead then-branch in constant (if nil ...)",
				alAt(thn, 2),
				alAt(thn, 3),
			}
			return []any{
				func() any { if alTruthy(hasEls) { return alCons([]any{els, env, 0}, stk) }; return stk }(),
				alCons(w, ws),
			}
		} else if ((alEq(alAt(tst, 0), alSym("sym")) || alEq(alAt(tst, 0), alSym("bsym"))) &&
			alEqual(tlow, "t") &&
			(!(alHas(env, "t")))) {
			stk2 := alCons([]any{thn, env, 0}, stk)
			if alTruthy(hasEls) {
				return []any{
					stk2,
					alCons([]any{
						"unreachable",
						xacWuSnippet(src, els),
						"dead else-branch in constant (if t ...)",
						alAt(els, 2),
						alAt(els, 3),
					}, ws),
				}
			} else {
				return []any{stk2, ws}
			}
		} else {
			return []any{xacWuPushNodes(args, env, 0, stk), ws}
		}
	}
}

// Push `let` binding init expressions and body onto `stk` with bound names added to `benv`.
// local
func xacWuPushLet(bnds [][]any, body [][]any, env XacStrset, benv XacStrset, stk [][]any) [][]any {
	if (bnds == nil) {
		return xacWuPushNodes(body, benv, 0, stk)
	} else {
		b := alHead(bnds)
		if (alEq(alAt(b, 0), alSym("list")) && pairp(alAt(b, 1)) && pairp(alTail(alAt(b, 1)))) {
			nm := xacWuBinderName(alHead(alAt(b, 1)))
			benv2 := func() any { if (alEqual(nm, "") || alEqual(nm, "_")) { return benv }; return alPut(benv, nm, true) }()
			return xacWuPushLet(alTail(bnds), body, env, benv2, alCons([]any{nth(1, alAt(b, 1)), env, 0}, stk))
		} else {
			return xacWuPushLet(alTail(bnds), body, env, benv, stk)
		}
	}
}

// Push `let*` (or `let-some`/`let-result`) binding init expressions sequentially and body onto `stk`.
// local
func xacWuPushLetstar(bnds [][]any, body [][]any, env XacStrset, stk [][]any) [][]any {
	if (bnds == nil) {
		return xacWuPushNodes(body, env, 0, stk)
	} else {
		b := alHead(bnds)
		if (alEq(alAt(b, 0), alSym("list")) && pairp(alAt(b, 1)) && pairp(alTail(alAt(b, 1)))) {
			nm := xacWuBinderName(alHead(alAt(b, 1)))
			env2 := func() any { if (alEqual(nm, "") || alEqual(nm, "_")) { return env }; return alPut(env, nm, true) }()
			return xacWuPushLetstar(alTail(bnds), body, env2, alCons([]any{nth(1, alAt(b, 1)), env, 0}, stk))
		} else {
			return xacWuPushLetstar(alTail(bnds), body, env, stk)
		}
	}
}

// Dispatch one live (`qq == 0`) spanned `'list` node for unreachable-branch analysis.
// local
func xacWuStepList(nd []any, src string, env XacStrset, info []any, rest [][]any, ws [][]any) []any {
	elems := alAt(nd, 1)
	h := func() any { if pairp(elems) { return xacWuSymLow(alHead(elems)) }; return "" }()
	args := func() any { if pairp(elems) { return alTail(elems) }; return nil }()
	dvars := alAt(info, 0)
	unqual := alAt(info, 1)
	macs := alAt(info, 2)
	if (alEqual(h, "quote") ||
		alEqual(h, "type") ||
		alEqual(h, "struct") ||
		alEqual(h, "data") ||
		alEqual(h, "import") ||
		alEqual(h, "export") ||
		alEqual(h, "trait") ||
		alHas(macs, h)) {
		return []any{rest, ws}
	} else if alEqual(h, "quasiquote") {
		return []any{xacWuPushNodes(args, env, 1, rest), ws}
	} else if alEqual(h, "cond") {
		return xacWuCheckCond(args, nil, src, env, rest, ws)
	} else if (alEqual(h, "match") && pairp(args)) {
		return xacWuCheckMatch(
			alTail(args),
			nil,
			src,
			env,
			dvars,
			unqual,
			alCons([]any{alHead(args), env, 0}, rest),
			ws,
		)
	} else if alEqual(h, "if") {
		return xacWuCheckIf(args, src, env, rest, ws)
	} else if (alEqual(h, "module") && pairp(args)) {
		return []any{xacWuPushNodes(alTail(args), env, 0, rest), ws}
	} else if (alEqual(h, "impl") && pairp(args)) {
		return []any{xacWuPushNodes(alTail(args), env, 0, rest), ws}
	} else if ((alEqual(h, "def") ||
			alEqual(h, "def-") ||
			alEqual(h, "defun") ||
			alEqual(h, "defun-local") ||
			alEqual(h, "defmacro")) &&
		pairp(args) &&
		pairp(alTail(args)) &&
		alEq(alAt(nth(1, args), 0), alSym("list"))) {
		env2 := xacWuBindParams(alAt(nth(1, args), 1), map[any]any{})
		body := xacWuSkipRetEff(alTail(alTail(args)))
		return []any{xacWuPushNodes(body, env2, 0, rest), ws}
	} else if (alEqual(h, "lambda") && pairp(args) && alEq(alAt(alHead(args), 0), alSym("list"))) {
		env2 := xacWuBindParams(alAt(alHead(args), 1), env)
		body := xacWuSkipRetEff(alTail(args))
		return []any{xacWuPushNodes(body, env2, 0, rest), ws}
	} else if (alEqual(h, "let") && pairp(args)) {
		named := ((alEq(alAt(alHead(args), 0), alSym("sym")) || alEq(alAt(alHead(args), 0), alSym("bsym"))) &&
			pairp(alTail(args)) &&
			alEq(alAt(nth(1, args), 0), alSym("list")))
		bndsNd := func() any { if alTruthy(named) { return nth(1, args) }; return alHead(args) }()
		body := func() any { if alTruthy(named) { return alTail(alTail(args)) }; return alTail(args) }()
		benv0 := func() any { if alTruthy(named) { return alPut(env, xacWuSymLow(alHead(args)), true) }; return env }()
		if alEq(alAt(bndsNd, 0), alSym("list")) {
			return []any{xacWuPushLet(alAt(bndsNd, 1), body, env, benv0, rest), ws}
		} else {
			return []any{xacWuPushNodes(args, env, 0, rest), ws}
		}
	} else if ((alEqual(h, "let*") || alEqual(h, "and-let*")) &&
		pairp(args) &&
		alEq(alAt(alHead(args), 0), alSym("list"))) {
		return []any{xacWuPushLetstar(alAt(alHead(args), 1), alTail(args), env, rest), ws}
	} else if ((alEqual(h, "let-some") || alEqual(h, "let-result")) &&
		pairp(args) &&
		alEq(alAt(alHead(args), 0), alSym("list"))) {
		a0 := alAt(alHead(args), 1)
		hasCtors := (pairp(a0) &&
			(!(alEq(alAt(alHead(a0), 0), alSym("list")))) &&
			pairp(alTail(args)) &&
			alEq(alAt(nth(1, args), 0), alSym("list")))
		bnds := func() any { if alTruthy(hasCtors) { return alAt(nth(1, args), 1) }; return a0 }()
		body := func() any { if alTruthy(hasCtors) { return alTail(alTail(args)) }; return alTail(args) }()
		return []any{xacWuPushLetstar(bnds, body, env, rest), ws}
	} else if ((alEqual(h, "if-some") || alEqual(h, "if-let") || alEqual(h, "when-let")) &&
		pairp(args) &&
		pairp(alTail(args)) &&
		alEq(alAt(alHead(args), 0), alSym("list")) &&
		pairp(alAt(alHead(args), 1)) &&
		pairp(alTail(alAt(alHead(args), 1)))) {
		spec := alAt(alHead(args), 1)
		nm := xacWuBinderName(alHead(spec))
		env2 := func() any { if (alEqual(nm, "") || alEqual(nm, "_")) { return env }; return alPut(env, nm, true) }()
		s1 := func() any { if pairp(alTail(alTail(args))) { return alCons([]any{nth(2, args), env, 0}, rest) }; return rest }()
		return []any{alCons([]any{nth(1, spec), env, 0}, alCons([]any{nth(1, args), env2, 0}, s1)), ws}
	} else if ((alEqual(h, "dolist") || alEqual(h, "dotimes")) &&
		pairp(args) &&
		alEq(alAt(alHead(args), 0), alSym("list")) &&
		pairp(alAt(alHead(args), 1)) &&
		pairp(alTail(alAt(alHead(args), 1)))) {
		spec := alAt(alHead(args), 1)
		nm := xacWuBinderName(alHead(spec))
		env2 := func() any { if (alEqual(nm, "") || alEqual(nm, "_")) { return env }; return alPut(env, nm, true) }()
		return []any{alCons([]any{nth(1, spec), env, 0}, xacWuPushNodes(alTail(args), env2, 0, rest)), ws}
	} else if ((alEqual(h, "bind") || alEqual(h, "mv-let")) &&
		pairp(args) &&
		pairp(alTail(args)) &&
		alEq(alAt(alHead(args), 0), alSym("list"))) {
		env2 := xacWuBindParams(alAt(alHead(args), 1), env)
		return []any{
			alCons([]any{nth(1, args), env, 0}, xacWuPushNodes(alTail(alTail(args)), env2, 0, rest)),
			ws,
		}
	} else {
		return []any{xacWuPushNodes(elems, env, 0, rest), ws}
	}
}

// Explicit-stack walker collecting located unreachable warnings across spanned AST nodes.
// local
func xacWuWalk(stk [][]any, src string, info []any, ws [][]any) [][]any {
	if (stk == nil) {
		return reverse(ws)
	} else {
		fr := alHead(stk)
		nd := alAt(fr, 0)
		env := alAt(fr, 1)
		qq := alAt(fr, 2)
		rest := alTail(stk)
		k := alAt(nd, 0)
		if (alEq(k, alSym("sym")) ||
			alEq(k, alSym("bsym")) ||
			alEq(k, alSym("str")) ||
			alEq(k, alSym("num")) ||
			alEq(k, alSym("quote"))) {
			return xacWuWalk(rest, src, info, ws)
		} else if alEq(k, alSym("vec")) {
			if (qq > 0) {
				return xacWuWalk(xacWuPushNodes(alAt(nd, 1), env, qq, rest), src, info, ws)
			} else {
				return xacWuWalk(rest, src, info, ws)
			}
		} else if alEq(k, alSym("dlist")) {
			if (qq > 0) {
				return xacWuWalk(
					xacWuPushNodes(alHead(alAt(nd, 1)), env, qq, alCons([]any{alTail(alAt(nd, 1)), env, qq}, rest)),
					src,
					info,
					ws,
				)
			} else {
				return xacWuWalk(rest, src, info, ws)
			}
		} else if alEq(k, alSym("qq")) {
			return xacWuWalk(alCons([]any{alAt(nd, 1), env, alWrap((qq + 1))}, rest), src, info, ws)
		} else if (alEq(k, alSym("unq")) || alEq(k, alSym("unqs"))) {
			if (qq > 0) {
				return xacWuWalk(alCons([]any{alAt(nd, 1), env, alWrap((qq - 1))}, rest), src, info, ws)
			} else {
				return xacWuWalk(rest, src, info, ws)
			}
		} else if (qq > 0) {
			h := xacWuHead(nd)
			if alEqual(h, "quasiquote") {
				return xacWuWalk(xacWuPushNodes(alTail(alAt(nd, 1)), env, alWrap((qq + 1)), rest), src, info, ws)
			} else if (alEqual(h, "unquote") || alEqual(h, "unquote-splicing")) {
				return xacWuWalk(xacWuPushNodes(alTail(alAt(nd, 1)), env, alWrap((qq - 1)), rest), src, info, ws)
			} else {
				return xacWuWalk(xacWuPushNodes(alAt(nd, 1), env, qq, rest), src, info, ws)
			}
		} else {
			r := xacWuStepList(nd, src, env, info, rest, ws)
			return xacWuWalk(alAt(r, 0), src, info, alAt(r, 1))
		}
	}
}

// Run `--warn=unreachable` analysis directly on user source `src` with fail-closed `xa-std-parse-lisp` parity checking.
// !caps: !try
func xacWarnAnalyzeUnreachable(src string) [][]any {
	pr := xaTry(
		func() any {
			return xaStdParseLisp(src)
		},
	)
	if (!(alEq(alAt(pr, 0), alSym("ok")))) {
		return nil
	} else {
		rtops := alAt(pr, 1)
		stops := xacWuParseLoop(src, 0, alLen(src), 1, 0, nil, nil)
		verified := func() any { if ((stops == nil) || (!(alLen(stops) == alLen(rtops)))) { return nil }; return xacWuFilterParity(stops, rtops, nil) }()
		if (verified == nil) {
			return nil
		} else {
			info := xacWuCollectTopInfo(stops, map[any]any{}, nil, map[any]any{})
			return xacWuWalk(xacWuPushNodes(verified, map[any]any{}, 0, nil), src, info, nil)
		}
	}
}

// Extract constructor names from the variant clauses of a `(data TypeName (Ctor ...) ...)` spanned node,
// skipping `:keyword` option pairs (e.g. `:derive (...)`).
// local
func xacWneDataCtors(vs [][]any, acc []string) []string {
	if (vs == nil) {
		return reverse(acc)
	} else {
		v := alHead(vs)
		k := alAt(v, 0)
		if (alEq(k, alSym("sym")) && (alLen(alAt(v, 1)) > 0) && (alAt(alAt(v, 1), 0) == 58)) {
			return xacWneDataCtors(
				func() any { if pairp(alTail(vs)) { return alTail(alTail(vs)) }; return nil }(),
				acc,
			)
		} else if (alEq(k, alSym("list")) &&
			pairp(alAt(v, 1)) &&
			alEq(alAt(alHead(alAt(v, 1)), 0), alSym("sym")) &&
			(alLen(alAt(alHead(alAt(v, 1)), 1)) > 0) &&
			(alAt(alAt(alHead(alAt(v, 1)), 1), 0) == 58)) {
			return xacWneDataCtors(alTail(vs), acc)
		} else {
			cn := func() any {
				if alEq(k, alSym("sym")) {
					return alAt(v, 1)
				} else if (alEq(k, alSym("list")) && pairp(alAt(v, 1)) && alEq(alAt(alHead(alAt(v, 1)), 0), alSym("sym"))) {
					return alAt(alHead(alAt(v, 1)), 1)
				} else {
					return ""
				}
			}()
			return xacWneDataCtors(
				alTail(vs),
				func() any { if (alLen(cn) > 0) { return alCons(cn, acc) }; return acc }(),
			)
		}
	}
}

// Register constructors `ctors` for `tname` into `ctor-adt` (marking collisions across ADTs as `""`).
// local
func xacWneRegCtors(ctors []string, tname string, m map[any]any) map[any]any {
	if (ctors == nil) {
		return m
	} else {
		c := alHead(ctors)
		prev := alGet(m, c)
		val := func() any {
			if (prev == nil) {
				return tname
			} else if alEqual(prev, tname) {
				return tname
			} else {
				return ""
			}
		}()
		return xacWneRegCtors(alTail(ctors), tname, alPut(m, c, val))
	}
}

// Collect `(cons adt-ctors ctor-adt)` from top-level `(data ...)` forms (descending into `(module ...)` bodies);
// duplicate ADT type names across modules are marked ambiguous (`nil`) to prevent cross-module false positives.
// local
func xacWneCollectAdts(forms [][]any, adtM map[any]any, c2a map[any]any) struct{ Head map[any]any; Tail map[any]any } {
	if (forms == nil) {
		return struct{ Head map[any]any; Tail map[any]any }{Head: adtM, Tail: c2a}
	} else {
		nd := alHead(forms)
		h := xacWuHead(nd)
		if (alEqual(h, "module") && alEq(alAt(nd, 0), alSym("list")) && pairp(alTail(alAt(nd, 1)))) {
			sub := xacWneCollectAdts(alTail(alTail(alAt(nd, 1))), adtM, c2a)
			return xacWneCollectAdts(alTail(forms), alHead(sub), alTail(sub))
		} else if (alEqual(h, "data") &&
			alEq(alAt(nd, 0), alSym("list")) &&
			pairp(alTail(alAt(nd, 1))) &&
			pairp(alTail(alTail(alAt(nd, 1))))) {
			tnNd := nth(1, alAt(nd, 1))
			tname := func() any {
				if alEq(alAt(tnNd, 0), alSym("sym")) {
					return alAt(tnNd, 1)
				} else if (alEq(alAt(tnNd, 0), alSym("list")) &&
					pairp(alAt(tnNd, 1)) &&
					alEq(alAt(alHead(alAt(tnNd, 1)), 0), alSym("sym"))) {
					return alAt(alHead(alAt(tnNd, 1)), 1)
				} else {
					return ""
				}
			}()
			ctors := xacWneDataCtors(alTail(alTail(alAt(nd, 1))), nil)
			if ((alLen(tname) > 0) && pairp(ctors)) {
				dup := alHas(adtM, tname)
				return xacWneCollectAdts(
					alTail(forms),
					alPut(adtM, tname, func() any { if alTruthy(dup) { return nil }; return ctors }()),
					xacWneRegCtors(ctors, func() any { if alTruthy(dup) { return "" }; return tname }(), c2a),
				)
			} else {
				return xacWneCollectAdts(alTail(forms), adtM, c2a)
			}
		} else {
			return xacWneCollectAdts(alTail(forms), adtM, c2a)
		}
	}
}

// True when match arm `elems` carries a `:when` guard keyword at position 1.
// local
func xacWneGuardedP(elems [][]any) bool {
	return (pairp(alTail(elems)) &&
		alEq(alAt(nth(1, elems), 0), alSym("sym")) &&
		alEqual(alAt(nth(1, elems), 1), ":when"))
}

// Fold one unguarded pattern worklist `pats` (expanding `(or p1 p2 ...)` subpatterns) into `(cons wild seen)`.
// local
func xacWneScanPats(pats [][]any, c2a map[any]any, wild bool, seen map[any]any) struct{ Head bool; Tail map[any]any } {
	if ((pats == nil) || alTruthy(wild)) {
		return struct{ Head bool; Tail map[any]any }{Head: wild, Tail: seen}
	} else {
		pat := alHead(pats)
		pk := alAt(pat, 0)
		if alEq(pk, alSym("sym")) {
			nm := alAt(pat, 1)
			if (alEqual(nm, "_") || alEqual(nm, "else") || alEqual(nm, "otherwise")) {
				return xacWneScanPats(alTail(pats), c2a, true, seen)
			} else if (!(alGet(c2a, nm) == nil)) {
				return xacWneScanPats(alTail(pats), c2a, wild, alPut(seen, nm, true))
			} else if (alEqual(nm, "nil") ||
				alEqual(nm, "t") ||
				alEqual(nm, "true") ||
				alEqual(nm, "false") ||
				((alLen(nm) > 0) && (alAt(nm, 0) == 58))) {
				return xacWneScanPats(alTail(pats), c2a, wild, seen)
			} else {
				return xacWneScanPats(alTail(pats), c2a, true, seen)
			}
		} else if (alEq(pk, alSym("list")) &&
			pairp(alAt(pat, 1)) &&
			alEq(alAt(alHead(alAt(pat, 1)), 0), alSym("sym"))) {
			cn := alAt(alHead(alAt(pat, 1)), 1)
			if alEqual(cn, "or") {
				return xacWneScanPats(append(alTail(alAt(pat, 1)), alTail(pats)), c2a, wild, seen)
			} else {
				return xacWneScanPats(
					alTail(pats),
					c2a,
					wild,
					func() any { if (!(alGet(c2a, cn) == nil)) { return alPut(seen, cn, true) }; return seen }(),
				)
			}
		} else {
			return xacWneScanPats(alTail(pats), c2a, wild, seen)
		}
	}
}

// Scan match arms `(pat body...)` returning `(cons has-catchall matched-ctor-set)`.
// local
func xacWneScanArms(arms [][]any, c2a map[any]any, wild bool, seen map[any]any) struct{ Head bool; Tail map[any]any } {
	if ((arms == nil) || alTruthy(wild)) {
		return struct{ Head bool; Tail map[any]any }{Head: wild, Tail: seen}
	} else {
		arm := alHead(arms)
		if ((!(alEq(alAt(arm, 0), alSym("list")))) || (alAt(arm, 1) == nil)) {
			return xacWneScanArms(alTail(arms), c2a, wild, seen)
		} else {
			elems := alAt(arm, 1)
			pat := alHead(elems)
			if alTruthy(xacWneGuardedP(elems)) {
				return xacWneScanArms(alTail(arms), c2a, wild, seen)
			} else {
				pr := xacWneScanPats([]any{pat}, c2a, wild, seen)
				return xacWneScanArms(alTail(arms), c2a, alHead(pr), alTail(pr))
			}
		}
	}
}

// Resolve matched constructor keys to a single unambiguous ADT type name, or "".
// local
func xacWneMatchAdt(ks []string, c2a map[any]any, cur string) string {
	if (ks == nil) {
		return cur
	} else {
		tn := alMapGetOr(c2a, alHead(ks), "")
		if alEqual(tn, "") {
			return ""
		} else if alEqual(cur, "") {
			return xacWneMatchAdt(alTail(ks), c2a, tn)
		} else if alEqual(cur, tn) {
			return xacWneMatchAdt(alTail(ks), c2a, cur)
		} else {
			return ""
		}
	}
}

// Filter `ctors` keeping those absent from `seen`.
// local
func xacWneMissing(ctors []string, seen map[any]any, acc []string) []string {
	if (ctors == nil) {
		return reverse(acc)
	} else {
		return xacWneMissing(
			alTail(ctors),
			seen,
			func() any { if (alGet(seen, alHead(ctors)) == nil) { return alCons(alHead(ctors), acc) }; return acc }(),
		)
	}
}

// Walk spanned AST stack checking `(match ...)` forms for non-exhaustive ADT coverage (skipping quoted/macro bodies).
// local
func xacWneWalk(stk [][]any, adtM map[any]any, c2a map[any]any, ws [][]any) [][]any {
	if (stk == nil) {
		return reverse(ws)
	} else {
		nd := alHead(stk)
		rest := alTail(stk)
		k := alAt(nd, 0)
		if (!(alEq(k, alSym("list")))) {
			return xacWneWalk(rest, adtM, c2a, ws)
		} else {
			elems := alAt(nd, 1)
			h := xacWuHead(nd)
			if (alEqual(h, "quote") || alEqual(h, "quasiquote") || alEqual(h, "defmacro")) {
				return xacWneWalk(rest, adtM, c2a, ws)
			} else {
				ws1 := func() any {
					if (alEqual(h, "match") && pairp(alTail(elems)) && pairp(alTail(alTail(elems)))) {
						sr := xacWneScanArms(alTail(alTail(elems)), c2a, nil, map[any]any{})
						tname := func() any { if alTruthy(alHead(sr)) { return "" }; return xacWneMatchAdt(mapKeys(alTail(sr)), c2a, "") }()
						ctors := func() any { if alEqual(tname, "") { return nil }; return alMapGetOr(adtM, tname, nil) }()
						miss := func() any { if (ctors == nil) { return nil }; return xacWneMissing(ctors, alTail(sr), nil) }()
						if pairp(miss) {
							return alCons([]any{
								"non-exhaustive",
								tname,
								alCat("non-exhaustive match on ", tname, ": missing ", stringJoin(miss, ", ")),
								alAt(nd, 2),
								alAt(nd, 3),
							}, ws)
						} else {
							return ws
						}
					} else {
						return ws
					}
				}()
				return xacWneWalk(append(elems, rest), adtM, c2a, ws1)
			}
		}
	}
}

// Run `--warn=non-exhaustive` static ADT match exhaustiveness check on user source `src`.
// !caps: !try
func xacWarnAnalyzeNonExhaustive(src string) [][]any {
	pr := xaTry(
		func() any {
			return xaStdParseLisp(src)
		},
	)
	if (!(alEq(alAt(pr, 0), alSym("ok")))) {
		return nil
	} else {
		rtops := alAt(pr, 1)
		stops := xacWuParseLoop(src, 0, alLen(src), 1, 0, nil, nil)
		verified := func() any { if ((stops == nil) || (!(alLen(stops) == alLen(rtops)))) { return nil }; return xacWuFilterParity(stops, rtops, nil) }()
		if (verified == nil) {
			return nil
		} else {
			adts := xacWneCollectAdts(verified, map[any]any{}, map[any]any{})
			if (alLen(alHead(adts)) == 0) {
				return nil
			} else {
				return xacWneWalk(verified, alHead(adts), alTail(adts), nil)
			}
		}
	}
}

// Check parameter list `ps` of function `fname` for untyped or explicit `any` parameters.
// local
func xacWiaParams(ps [][]any, fname string, ws [][]any) [][]any {
	if (ps == nil) {
		return ws
	} else {
		p := alHead(ps)
		pk := alAt(p, 0)
		if alEq(pk, alSym("sym")) {
			nm := alAt(p, 1)
			if (alEqual(nm, "&rest") ||
				alEqual(nm, "&optional") ||
				alEqual(nm, "&key") ||
				alEqual(nm, "&body") ||
				((alLen(nm) > 0) && (alAt(nm, 0) == 95))) {
				return xacWiaParams(alTail(ps), fname, ws)
			} else {
				return xacWiaParams(
					alTail(ps),
					fname,
					alCons([]any{
						"implicit-any",
						nm,
						alCat("parameter '", nm, "' in '", fname, "' has implicit any type"),
						alAt(p, 2),
						alAt(p, 3),
					}, ws),
				)
			}
		} else if (alEq(pk, alSym("list")) &&
			pairp(alAt(p, 1)) &&
			pairp(alTail(alAt(p, 1))) &&
			alEq(alAt(alHead(alAt(p, 1)), 0), alSym("sym"))) {
			nm := alAt(alHead(alAt(p, 1)), 1)
			ty := nth(1, alAt(p, 1))
			isAny := (alEq(alAt(ty, 0), alSym("sym")) && alEqual(alAt(ty, 1), "any"))
			return xacWiaParams(
				alTail(ps),
				fname,
				func() any {
					if alTruthy(isAny) {
						return alCons([]any{
							"implicit-any",
							nm,
							alCat("parameter '", nm, "' in '", fname, "' has explicit any type"),
							alAt(ty, 2),
							alAt(ty, 3),
						}, ws)
					} else {
						return ws
					}
				}(),
			)
		} else {
			return xacWiaParams(alTail(ps), fname, ws)
		}
	}
}

// Check top-level `def`/`def-` forms (descending into `(module ...)` bodies) for implicit/explicit `any` signatures.
// local
func xacWiaWalk(forms [][]any, ws [][]any) [][]any {
	if (forms == nil) {
		return reverse(ws)
	} else {
		nd := alHead(forms)
		h := xacWuHead(nd)
		if (alEqual(h, "module") && alEq(alAt(nd, 0), alSym("list")) && pairp(alTail(alAt(nd, 1)))) {
			return xacWiaWalk(append(alTail(alTail(alAt(nd, 1))), alTail(forms)), ws)
		} else if ((alEqual(h, "def") || alEqual(h, "def-")) &&
			alEq(alAt(nd, 0), alSym("list")) &&
			pairp(alTail(alAt(nd, 1))) &&
			pairp(alTail(alTail(alAt(nd, 1))))) {
			elems := alAt(nd, 1)
			nmNd := nth(1, elems)
			fname := func() any {
				if alEq(alAt(nmNd, 0), alSym("sym")) {
					return alAt(nmNd, 1)
				} else if (alEq(alAt(nmNd, 0), alSym("list")) &&
					pairp(alAt(nmNd, 1)) &&
					alEq(alAt(alHead(alAt(nmNd, 1)), 0), alSym("sym"))) {
					return alAt(alHead(alAt(nmNd, 1)), 1)
				} else {
					return ""
				}
			}()
			pNd := nth(2, elems)
			after := alTail(alTail(alTail(elems)))
			if (alEqual(fname, "") || (alAt(fname, 0) == 95) || (!(alEq(alAt(pNd, 0), alSym("list"))))) {
				return xacWiaWalk(alTail(forms), ws)
			} else {
				ws1 := xacWiaParams(alAt(pNd, 1), fname, ws)
				hasArrow := (pairp(after) &&
					pairp(alTail(after)) &&
					alEq(alAt(alHead(after), 0), alSym("sym")) &&
					alEqual(alAt(alHead(after), 1), "->"))
				retAny := alAnd(
					hasArrow,
					func() any {
						return (alEq(alAt(nth(1, after), 0), alSym("sym")) && alEqual(alAt(nth(1, after), 1), "any"))
					},
				)
				ws2 := func() any {
					if (!alTruthy(hasArrow)) {
						return alCons([]any{
							"implicit-any",
							fname,
							alCat("function '", fname, "' omits return type annotation (implicit any)"),
							alAt(nd, 2),
							alAt(nd, 3),
						}, ws1)
					} else if alTruthy(retAny) {
						return alCons([]any{
							"implicit-any",
							fname,
							alCat("function '", fname, "' returns explicit any"),
							alAt(nth(1, after), 2),
							alAt(nth(1, after), 3),
						}, ws1)
					} else {
						return ws1
					}
				}()
				return xacWiaWalk(alTail(forms), ws2)
			}
		} else {
			return xacWiaWalk(alTail(forms), ws)
		}
	}
}

// Run `--warn=implicit-any` static check on user source `src` with fail-closed `xa-std-parse-lisp` parity checking.
// !caps: !try
func xacWarnAnalyzeImplicitAny(src string) [][]any {
	pr := xaTry(
		func() any {
			return xaStdParseLisp(src)
		},
	)
	if (!(alEq(alAt(pr, 0), alSym("ok")))) {
		return nil
	} else {
		rtops := alAt(pr, 1)
		stops := xacWuParseLoop(src, 0, alLen(src), 1, 0, nil, nil)
		verified := func() any { if ((stops == nil) || (!(alLen(stops) == alLen(rtops)))) { return nil }; return xacWuFilterParity(stops, rtops, nil) }()
		if (verified == nil) {
			return nil
		} else {
			return xacWiaWalk(verified, nil)
		}
	}
}

