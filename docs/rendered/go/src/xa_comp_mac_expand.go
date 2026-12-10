// [Alien pure view (go) | 180 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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

// Tests whether a quasiquote-lowered expression is a compile-time constant eligible for `quote` folding.
func xaQqConstP(e any) any {
	return ((e == nil) ||
		alEq(e, true) ||
		numberp(e) ||
		stringp(e) ||
		(pairp(e) && alEq(alHead(e), alSym("quote")) && pairp(alTail(e)) && (alTail(alTail(e)) == nil)))
}

// Extracts the runtime datum from a `quote` form or self-evaluating literal during quasiquote folding.
func xaQqConstVal(e any) any {
	if (pairp(e) && alEq(alHead(e), alSym("quote"))) {
		return nth(1, e)
	} else {
		return e
	}
}

// Smart quasiquote list constructor folding constant pairs into `quote` and coalescing into `list` (<=64
// args) or `append`.
func xaQqMkCons(a any, b any) any {
	if (alTruthy(xaQqConstP(a)) && alTruthy(xaQqConstP(b))) {
		return []any{alSym("quote"), alCons(xaQqConstVal(a), xaQqConstVal(b))}
	} else if (b == nil) {
		return []any{alSym("list"), a}
	} else if (pairp(b) && alEq(alHead(b), alSym("list")) && (xaListLen(alTail(b)) < 64)) {
		return alCons(alSym("list"), alCons(a, alTail(b)))
	} else if (pairp(b) && alEq(alHead(b), alSym("list"))) {
		return []any{alSym("append"), []any{alSym("list"), a}, b}
	} else if (pairp(b) &&
		alEq(alHead(b), alSym("append")) &&
		pairp(alTail(b)) &&
		pairp(alTail(alTail(b))) &&
		(alTail(alTail(alTail(b))) == nil) &&
		pairp(nth(1, b)) &&
		alEq(alHead(nth(1, b)), alSym("list"))) {
		if (xaListLen(alTail(nth(1, b))) < 64) {
			return []any{alSym("append"), alCons(alSym("list"), alCons(a, alTail(nth(1, b)))), nth(2, b)}
		} else {
			return []any{alSym("append"), []any{alSym("list"), a}, b}
		}
	} else if (pairp(b) && alEq(alHead(b), alSym("append"))) {
		return []any{alSym("append"), []any{alSym("list"), a}, b}
	} else if (pairp(b) &&
		alEq(alHead(b), alSym("quote")) &&
		pairp(alTail(b)) &&
		(alTail(alTail(b)) == nil) &&
		alTruthy(xaProperListP(nth(1, b)))) {
		return []any{alSym("append"), []any{alSym("list"), a}, b}
	} else {
		return []any{alSym("cons"), a, b}
	}
}

// Checks that `quasiquote`, `unquote`, or `unquote-splicing` carries exactly one operand.
func xaQqOneArgP(tl any) any {
	return (pairp(tl) && (alTail(tl) == nil))
}

// Converts a raw vector into a list of its elements for quasiquote lowering.
func xaQqVecToList(v any, i any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaQqVecToList(v, (i - 1), alCons(alVecRef(v, i), acc))
	}
}

// Explicit-stack quasiquote element walker for `__xa_vec_lit` templates; handles depth-0 `,@` splicing
// element-by-element without misinterpreting tail sublists as dotted unquote/quasiquote forms.
func xaQqVecEval(elems any, depth any, kstk any) any {
	if (elems == nil) {
		return xaQqCont(nil, kstk)
	} else {
		el := alHead(elems)
		rest := alTail(elems)
		if (alEqual(depth, 0) &&
			pairp(el) &&
			symbolp(alHead(el)) &&
			alEqual(stringDowncase(alStr(alHead(el))), "unquote-splicing")) {
			if (xaQqOneArgP(alTail(el)) == nil) {
				panic("Malformed unquote-splicing: expects 1 argument")
			} else {
				return xaQqVecEval(rest, 0, alCons([]any{2, nth(1, el)}, kstk))
			}
		} else {
			return xaQqEval(el, depth, alCons([]any{5, rest, depth}, kstk))
		}
	}
}

// Explicit-stack quasiquote compiler tracking nesting depth and lowering `,`, `,@`, and `__xa_vec_lit` templates.
func xaQqEval(form any, depth any, kstk any) any {
	if vecp(form) {
		return xaQqVecEval(xaQqVecToList(form, (alLen(form) - 1), nil), depth, alCons([]any{4, nil}, kstk))
	} else if (pairp(form) == nil) {
		lit := func() any { if ((form == nil) || alEq(form, true) || numberp(form) || stringp(form)) { return form }; return []any{alSym("quote"), form} }()
		return xaQqCont(lit, kstk)
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
			if (xaProperListP(tl) == nil) {
				panic("Malformed vector literal")
			} else {
				return xaQqVecEval(tl, depth, alCons([]any{4, nil}, kstk))
			}
		} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "unquote")) {
			if (xaQqOneArgP(tl) == nil) {
				panic("Malformed unquote: expects 1 argument")
			} else if alEqual(depth, 0) {
				return xaQqCont(alHead(tl), kstk)
			} else {
				return xaQqEval(alHead(tl), (depth - 1), alCons([]any{3, alSym("unquote")}, kstk))
			}
		} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) {
			if (xaQqOneArgP(tl) == nil) {
				panic("Malformed unquote-splicing: expects 1 argument")
			} else if alEqual(depth, 0) {
				panic("unquote-splicing (,@) only valid inside list quasiquote")
			} else {
				return xaQqEval(alHead(tl), (depth - 1), alCons([]any{3, alSym("unquote-splicing")}, kstk))
			}
		} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "quasiquote")) {
			if (xaQqOneArgP(tl) == nil) {
				panic("Malformed quasiquote: expects 1 argument")
			} else {
				return xaQqEval(alHead(tl), (depth + 1), alCons([]any{3, alSym("quasiquote")}, kstk))
			}
		} else if (alEqual(depth, 0) &&
			pairp(hd) &&
			symbolp(alHead(hd)) &&
			alEqual(stringDowncase(alStr(alHead(hd))), "unquote-splicing")) {
			if (xaQqOneArgP(alTail(hd)) == nil) {
				panic("Malformed unquote-splicing: expects 1 argument")
			} else {
				return xaQqEval(tl, 0, alCons([]any{2, nth(1, hd)}, kstk))
			}
		} else {
			return xaQqEval(hd, depth, alCons([]any{0, tl, depth}, kstk))
		}
	}
}

// Continuation handler for `xa-qq-eval` assembling folded cons/list/append trees, splice checks, and vector builds.
func xaQqCont(val any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			return xaQqEval(nth(1, fr), nth(2, fr), alCons([]any{1, val}, rem))
		} else if alEqual(kind, 1) {
			return xaQqCont(xaQqMkCons(nth(1, fr), val), rem)
		} else if alEqual(kind, 2) {
			spl := xaQqSpliceChk(nth(1, fr))
			return xaQqCont(
				func() any { if (val == nil) { return spl }; return []any{alSym("append"), spl, val} }(),
				rem,
			)
		} else if alEqual(kind, 4) {
			vres := func() any { if alTruthy(xaQqConstP(val)) { return alCons(alSym("__xa_vec_lit"), xaQqConstVal(val)) }; return []any{alSym("apply"), alSym("vec"), val} }()
			return xaQqCont(vres, rem)
		} else if alEqual(kind, 5) {
			return xaQqVecEval(nth(1, fr), nth(2, fr), alCons([]any{1, val}, rem))
		} else {
			return xaQqCont(xaQqMkCons([]any{alSym("quote"), nth(1, fr)}, xaQqMkCons(val, nil)), rem)
		}
	}
}

// run-time check of a ,@ operand: one non-allocating pass over the list (xa-std-proper-list-p), same error text as alien-eval
func xaQqSpliceChk(x any) any {
	return []any{
		alSym("let"),
		[]any{[]any{alSym("__xa_qs"), x}},
		[]any{
			alSym("if"),
			[]any{alSym("xa-std-proper-list-p"), alSym("__xa_qs")},
			alSym("__xa_qs"),
			[]any{
				alSym("error"),
				[]any{
					alSym("cat"),
					"unquote-splicing: expected proper list, got ",
					[]any{alSym("format-sexp"), alSym("__xa_qs")},
				},
			},
		},
	}
}

// Entry point validating 1-arg `quasiquote` and lowering its template via `xa-qq-eval`.
func xaQqExpandArgs(args any) any {
	if (xaQqOneArgP(args) == nil) {
		panic("Malformed quasiquote: expects 1 argument")
	} else {
		return xaQqEval(alHead(args), 0, nil)
	}
}

// Expands a `quasiquote` form, checks sandbox size limits, and recursively macro-expands the lowered AST.
func xaMacRwQq(args any, kstk any, stbl any, gid any) any {
	form := xaQqExpandArgs(args)
	_sbx := xaMacSbxChk(form, stbl)
	return xaMacRwEval(form, kstk, stbl, gid)
}

// Main explicit-stack macro-expansion evaluator dispatching special forms, `match`, `recv-match`,
// `par-let`, `->>`, and `map`.
func xaMacRwEval(expr any, kstk any, stbl any, gid any) any {
	if (pairp(expr) == nil) {
		return xaMacRwCont(expr, kstk, stbl, gid)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaMacRwList(expr, kstk, stbl, gid)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaMacRwCont(expr, kstk, stbl, gid)
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				return xaMacRwLet(hd, args, kstk, stbl, gid)
			} else if alEqual(hn, "par-let") {
				return xaMacRwParLet(args, kstk, stbl, gid)
			} else if alEqual(hn, "future") {
				return xaMacRwFuture(args, kstk, stbl, gid)
			} else if alEqual(hn, "->>") {
				return xaMacRwThread(args, kstk, stbl, gid)
			} else if alEqual(hn, "quasiquote") {
				return xaMacRwQq(args, kstk, stbl, gid)
			} else if alEqual(hn, "unquote") {
				panic("Syntax error: unquote outside quasiquote")
			} else if alEqual(hn, "unquote-splicing") {
				panic("Syntax error: unquote-splicing outside quasiquote")
			} else if alEqual(hn, "cond") {
				return xaMacRwCond(hd, args, kstk, stbl, gid)
			} else if alEqual(hn, "lambda") {
				lh := xaParseLambdaHdr(args)
				pfx := func() any { if alTruthy(nth(2, lh)) { return []any{hd, nth(0, lh), alSym("->"), nth(3, lh)} }; return []any{hd, nth(0, lh)} }()
				return xaMacRwList(nth(4, lh), alCons([]any{1, pfx}, kstk), stbl, gid)
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				nhd := func() any { if alEqual(hn, "bind") { return alSym("mv-let") }; return hd }()
				return xaMacRwList(alTail(args), alCons([]any{1, []any{nhd, alHead(args)}}, kstk), stbl, gid)
			} else if alEqual(hn, "__xa_setq") {
				return xaMacRwList(alTail(args), alCons([]any{1, []any{hd, alHead(args)}}, kstk), stbl, gid)
			} else if alEqual(hn, "case") {
				return xaMacRwEval(alHead(args), alCons([]any{5, hd, alTail(args)}, kstk), stbl, gid)
			} else if alEqual(hn, "match") {
				return xaMacRwEval(alHead(args), alCons([]any{6, alTail(args)}, kstk), stbl, gid)
			} else if alTruthy(xaStrIn(hn, "if-some", "when-some", "if-match", "when-match")) {
				bf := xaMpatBindingForm(hn, args, gid)
				return xaMacRwEval(alHead(bf), kstk, stbl, alTail(bf))
			} else if alEqual(hn, "recv-match") {
				parsed := xaMacParseRecvRaw(args, nil, nil, nil)
				return xaMacRwClauses(xaMacRecvToClauses(parsed), alCons([]any{9}, kstk), stbl, gid)
			} else if (alEqual(hn, "map") && alTruthy(xaMacEvenLenP(args))) {
				if (args == nil) {
					return xaMacRwCont([]any{alSym("make-map")}, kstk, stbl, gid)
				} else {
					return xaMacRwList(args, alCons([]any{8}, kstk), stbl, gid)
				}
			} else {
				return xaMacRwList(args, alCons([]any{1, []any{hd}}, kstk), stbl, gid)
			}
		}
	}
}

// Continuation machine for `xa-mac-rw-eval` rebuilding rewritten forms, `__xa_uniq` tags, match trees, and
// parallel thunks.
func xaMacRwCont(val any, kstk any, stbl any, gid any) any {
	if (kstk == nil) {
		return alCons(val, gid)
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaMacRwCont(reverse(ndone), rem, stbl, gid)
			} else {
				return xaMacRwEval(alHead(todo), alCons([]any{0, ndone, alTail(todo)}, rem), stbl, gid)
			}
		} else if alEqual(kind, 1) {
			return xaMacRwCont(xaAppendFast(nth(1, fr), val), rem, stbl, gid)
		} else if alEqual(kind, 2) {
			hd := nth(1, fr)
			tinfo := nth(6, fr)
			bval := func() any { if (tinfo == nil) { return val }; return []any{alSym("__xa_uniq"), alHead(tinfo), val, []any{alSym("quote"), alTail(tinfo)}} }()
			ndone := alCons([]any{nth(5, fr), bval}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			if (btodo == nil) {
				return xaMacRwList(body, alCons([]any{1, []any{hd, reverse(ndone)}}, rem), stbl, gid)
			} else {
				bn := alHead(btodo)
				return xaMacRwEval(
					nth(1, bn),
					alCons([]any{2, hd, ndone, alTail(btodo), body, xaMacBndVar(bn), xaMacRwBndTypeIn(bn, stbl)}, rem),
					stbl,
					gid,
				)
			}
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaMacRwCont(reverse(ndone), rem, stbl, gid)
			} else {
				return xaMacRwList(alHead(todo), alCons([]any{3, ndone, alTail(todo)}, rem), stbl, gid)
			}
		} else if alEqual(kind, 4) {
			ncl := alCons(nth(3, fr), val)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaMacRwCont(reverse(ndone), rem, stbl, gid)
			} else {
				nxt := alHead(todo)
				return xaMacRwList(alTail(nxt), alCons([]any{4, ndone, alTail(todo), alHead(nxt)}, rem), stbl, gid)
			}
		} else if alEqual(kind, 5) {
			return xaMacRwClauses(nth(2, fr), alCons([]any{1, []any{nth(1, fr), val}}, rem), stbl, gid)
		} else if alEqual(kind, 6) {
			return xaMacRwClauses(nth(1, fr), alCons([]any{7, val}, rem), stbl, gid)
		} else if alEqual(kind, 7) {
			mr := xaMacExpandMatch(nth(1, fr), val, stbl, gid)
			return xaMacRwCont(alHead(mr), rem, stbl, alTail(mr))
		} else if alEqual(kind, 8) {
			return xaMacRwCont(xaMacBuildMapPut(val, []any{alSym("make-map")}), rem, stbl, gid)
		} else if alEqual(kind, 9) {
			mr := xaMacExpandRecvMatch(val, stbl, gid)
			return xaMacRwCont(alHead(mr), rem, stbl, alTail(mr))
		} else if alEqual(kind, 10) {
			form := []any{alSym("__xa_future"), []any{alSym("lambda"), nil, val}}
			_chk := xaMacSbxChk(form, stbl)
			return xaMacRwCont(form, rem, stbl, gid)
		} else if alEqual(kind, 11) {
			ndone := alCons(val, nth(1, fr))
			btodo := nth(2, fr)
			lhss := nth(3, fr)
			body := nth(4, fr)
			if (btodo == nil) {
				return xaMacRwList(body, alCons([]any{12, reverse(lhss), reverse(ndone)}, rem), stbl, gid)
			} else {
				bn := alHead(btodo)
				return xaMacRwEval(
					nth(1, bn),
					alCons([]any{11, ndone, alTail(btodo), alCons(alHead(bn), lhss), body}, rem),
					stbl,
					gid,
				)
			}
		} else {
			lhss := nth(1, fr)
			vals := nth(2, fr)
			if (lhss == nil) {
				form := alCons(alSym("let"), alCons(nil, val))
				_chk := xaMacSbxChk(form, stbl)
				return xaMacRwCont(form, rem, stbl, gid)
			} else {
				gs := xaMacGensymPfx("__pl_", gid)
				gsym := alHead(gs)
				gid1 := alTail(gs)
				thunks := xaMacParBuildThunks(lhss, vals, stbl, nil)
				extbnds := xaMacParBuildExtracts(lhss, gsym, 0, stbl, nil)
				inner := alCons(alSym("let"), alCons(extbnds, val))
				form := []any{
					alSym("let"),
					[]any{[]any{gsym, []any{alSym("__xa_par_run"), alCons(alSym("__xa_par_vec"), thunks)}}},
					inner,
				}
				_chk := xaMacSbxChk(form, stbl)
				return xaMacRwCont(form, rem, stbl, gid1)
			}
		}
	}
}

// Macro-expands any refinement predicate expressions attached to typed `defun` parameters.
func xaMacRwParamPreds(ps any, stbl any, gid any, acc any) any {
	if (ps == nil) {
		return alCons(reverse(acc), gid)
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
			pred := nth(2, p)
			if alTruthy(xaMacHasMatchLoop([]any{pred})) {
				rw := xaMacRwEval(pred, nil, stbl, gid)
				return xaMacRwParamPreds(
					alTail(ps),
					stbl,
					alTail(rw),
					alCons([]any{nth(0, p), nth(1, p), alHead(rw)}, acc),
				)
			} else {
				return xaMacRwParamPreds(alTail(ps), stbl, gid, alCons(p, acc))
			}
		} else {
			return xaMacRwParamPreds(alTail(ps), stbl, gid, alCons(p, acc))
		}
	}
}

// Macro-expands the parameter and return refinement predicates of the helpers a `struct` / `data` expansion just
// emitted, the forms of `nacc` ahead of `prev`, as the definition arm does for a written `def`. A field invariant
// holding a typed `let`, `bind`, `match` or other sugar reached the generated constructor, accessor and updater
// contracts raw, and `-O2` rejected them ("Malformed let form"). Returns `(forms . gid)`.
func xaMacRwGenPreds(nacc any, prev any, stbl any, gid any, racc any) any {
	if (alEq(nacc, prev) || (pairp(nacc) == nil)) {
		return alCons(xaRevPrepend(racc, nacc), gid)
	} else {
		r := xaMacRwGenDefun(alHead(nacc), stbl, gid)
		return xaMacRwGenPreds(alTail(nacc), prev, stbl, alTail(r), alCons(alHead(r), racc))
	}
}

// One generated helper `(defun hdr params -> ret body)` with its parameter and return predicates macro-expanded under
// the helper's own type parameters, or the form itself when none needs it. Returns `(form . gid)`.
func xaMacRwGenDefun(f any, stbl any, gid any) any {
	if ((pairp(f) &&
		symbolp(alHead(f)) &&
		alEqual(alStr(alHead(f)), "defun") &&
		pairp(alTail(f)) &&
		pairp(alTail(alTail(f)))) == nil) {
		return alCons(f, gid)
	} else {
		sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
		hasret := nth(0, sig)
		if ((xaMacParamsNeedP(nth(2, f)) == nil) && (xaMacRetNeedsP(hasret, nth(1, sig)) == nil)) {
			return alCons(f, gid)
		} else {
			hdr := nth(1, f)
			tps := func() any { if pairp(hdr) { return nth(2, xaParseFnHdr(hdr, "Function error")) }; return nil }()
			fnstbl := func() any { if pairp(hdr) { return xaAvlPut("__fn_tparams", xaStrListToAvl(tps, nil), stbl) }; return stbl }()
			rwp := xaMacRwParamPreds(nth(2, f), fnstbl, gid, nil)
			rwr := xaMacRwRetPred(hasret, nth(1, sig), fnstbl, alTail(rwp))
			withcap := func() any { if alTruthy(nth(2, sig)) { return alCons(nth(3, sig), nth(4, sig)) }; return nth(4, sig) }()
			nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(alHead(rwr), withcap)) }; return withcap }()
			return alCons(alCons(alHead(f), alCons(hdr, alCons(alHead(rwp), nrest))), alTail(rwr))
		}
	}
}

// Macro-expands an optional return-type refinement predicate while leaving plain/generic return types untouched.
func xaMacRwRetPred(hasret any, rawret any, stbl any, gid any) any {
	if (hasret == nil) {
		return alCons(rawret, gid)
	} else {
		fntp := func() any {
			if (stbl == nil) {
				return nil
			} else {
				h := xaAvlGet("__fn_tparams", stbl)
				if (h == nil) {
					return nil
				} else {
					return alTail(h)
				}
			}
		}()
		sp := xaSplitRetRefinementTp(rawret, stbl, nil, fntp)
		if (alTail(sp) == nil) {
			return alCons(rawret, gid)
		} else if alTruthy(xaMacHasMatchLoop([]any{alTail(sp)})) {
			rw := xaMacRwEval(alTail(sp), nil, stbl, gid)
			return alCons([]any{alHead(sp), alHead(rw)}, alTail(rw))
		} else {
			return alCons(rawret, gid)
		}
	}
}

// Adds the names bound by a parameter list (bare symbols and `(name T ...)` entries) to an AVL set.
func xaMacParamNamesAvl(ps any, acc any) any {
	if (pairp(ps) == nil) {
		if (symbolp(ps) && (!(ps == nil))) {
			return xaAvlPut(stringDowncase(alStr(ps)), true, acc)
		} else {
			return acc
		}
	} else {
		p := alHead(ps)
		return xaMacParamNamesAvl(
			alTail(ps),
			func() any {
				if (symbolp(p) && (!(p == nil))) {
					return xaAvlPut(stringDowncase(alStr(p)), true, acc)
				} else if (pairp(p) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
					return xaAvlPut(stringDowncase(alStr(alHead(p))), true, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Adds the binder names of a `let`/`let*`/`par-let` binding list (plain or typed binders) to an AVL set.
func xaMacBndNamesAvl(bnds any, acc any) any {
	if (pairp(bnds) == nil) {
		return acc
	} else {
		b := alHead(bnds)
		v := func() any {
			if symbolp(b) {
				return b
			} else if pairp(b) {
				return xaMacBndVar(b)
			} else {
				return nil
			}
		}()
		return xaMacBndNamesAvl(
			alTail(bnds),
			func() any { if (symbolp(v) && (!(v == nil))) { return xaAvlPut(stringDowncase(alStr(v)), true, acc) }; return acc }(),
		)
	}
}

// Adds every symbol of a pattern (any of them may be a pattern variable, including `:kw` puns) to an AVL set.
func xaMacPatSymsAvl(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		p := alHead(stk)
		if pairp(p) {
			return xaMacPatSymsAvl(alCons(alHead(p), alCons(alTail(p), alTail(stk))), acc)
		} else if (symbolp(p) && (!(p == nil))) {
			s := stringDowncase(alStr(p))
			acc1 := xaAvlPut(s, true, acc)
			acc2 := func() any { if ((alLen(s) >= 2) && alEqual(alAt(s, 0), 58)) { return xaAvlPut(alSub(s, 1, alLen(s)), true, acc1) }; return acc1 }()
			return xaMacPatSymsAvl(alTail(stk), acc2)
		} else {
			return xaMacPatSymsAvl(alTail(stk), acc)
		}
	}
}

// Adds the pattern symbols of every `match`/`recv-match` clause to an AVL set.
func xaMacClsPatSymsAvl(cls any, acc any) any {
	if (pairp(cls) == nil) {
		return acc
	} else if pairp(alHead(cls)) {
		return xaMacClsPatSymsAvl(alTail(cls), xaMacPatSymsAvl([]any{alHead(alHead(cls))}, acc))
	} else {
		return xaMacClsPatSymsAvl(alTail(cls), acc)
	}
}

// Explicit-stack scan collecting every name a definition body may rebind or assign: let/lambda/bind binders,
// nested definition names and parameters, match/recv-match pattern symbols, and setq/defvar targets.
func xaMacBodyBinders(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) == nil) {
			return xaMacBodyBinders(rem, acc)
		} else {
			hd := alHead(e)
			args := alTail(e)
			hn := func() any { if (symbolp(hd) && (!(hd == nil))) { return stringDowncase(alStr(hd)) }; return "" }()
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaMacBodyBinders(rem, acc)
			} else {
				nacc := func() any {
					if (pairp(args) == nil) {
						return acc
					} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
						return xaMacBndNamesAvl(alHead(args), acc)
					} else if (alEqual(hn, "lambda") || alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
						return xaMacParamNamesAvl(alHead(args), acc)
					} else if (alEqual(hn, "def") ||
						alEqual(hn, "defun") ||
						alEqual(hn, "def-") ||
						alEqual(hn, "defun-local") ||
						alEqual(hn, "defmacro")) {
						return xaMacParamNamesAvl(
							func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }(),
							xaMacParamNamesAvl([]any{alHead(args)}, acc),
						)
					} else if (alEqual(hn, "setq") || alEqual(hn, "__xa_setq") || alEqual(hn, "defvar")) {
						return xaMacParamNamesAvl([]any{alHead(args)}, acc)
					} else if (alEqual(hn, "if-some") ||
						alEqual(hn, "when-some") ||
						alEqual(hn, "if-match") ||
						alEqual(hn, "when-match") ||
						alEqual(hn, "for") ||
						alEqual(hn, "dotimes") ||
						alEqual(hn, "dolist")) {
						return xaMacPatSymsAvl([]any{alHead(args)}, acc)
					} else if alEqual(hn, "match") {
						return xaMacClsPatSymsAvl(alTail(args), acc)
					} else if alEqual(hn, "recv-match") {
						return xaMacClsPatSymsAvl(args, acc)
					} else {
						return acc
					}
				}()
				return xaMacBodyBinders(xaModPushAny(e, rem), nacc)
			}
		}
	}
}

// Collects `name -> raw type` for the typed parameters `(name T ...)` that the body never rebinds.
func xaMacTypedParams(params any, rebound any, acc any) any {
	if (pairp(params) == nil) {
		return acc
	} else {
		p := alHead(params)
		nacc := func() any {
			if (pairp(p) &&
				symbolp(alHead(p)) &&
				(!(alHead(p) == nil)) &&
				pairp(alTail(p)) &&
				(xaSbHasP(stringDowncase(alStr(alHead(p))), rebound) == nil)) {
				return xaAvlPut(stringDowncase(alStr(alHead(p))), nth(1, p), acc)
			} else {
				return acc
			}
		}()
		return xaMacTypedParams(alTail(params), rebound, nacc)
	}
}

// Scopes a definition body's macro table with typed parameters that are never rebound. Untyped definitions
// cannot contribute an ADT type argument, so they do not need a whole-body binder scan.
func xaMacDefScopeStbl(params any, body any, stbl any) any {
	typed := xaMacTypedParams(params, nil, nil)
	scoped := func() any {
		if (typed == nil) {
			return nil
		} else {
			rebound := xaMacBodyBinders(body, nil)
			if (rebound == nil) {
				return typed
			} else {
				return xaMacTypedParams(params, rebound, nil)
			}
		}
	}()
	return xaAvlPut(" ?mtparams", scoped, stbl)
}

// Count only the new output spine cells and their forms. Its unchanged suffix is already counted.
func xaMacTopCountNew(acc any, prev any, cnt any, lim any) any {
	if (cnt > lim) {
		panic("Sandbox error: expanded expression too large")
	} else if alEq(acc, prev) {
		return cnt
	} else {
		return xaMacTopCountNew(alTail(acc), prev, xaMacCountNodesSpine(alHead(acc), nil, (cnt + 1), lim), lim)
	}
}

// Scopes `stbl` with `__fn_tparams` when a `__xa_mod_top` form wraps a generic `def`/`defun`, so `let` binder
// validation inside module-scoped generics sees the function's type parameters.
func xaMacModTopStbl(inner any, stbl any) any {
	if (pairp(inner) &&
		symbolp(alHead(inner)) &&
		pairp(alTail(inner)) &&
		pairp(nth(1, inner)) &&
		alTruthy(xaStrIn(stringDowncase(alStr(alHead(inner))), "def", "def-", "defun", "defun-local"))) {
		hi := xaParseFnHdr(nth(1, inner), "Function error")
		return xaAvlPut("__fn_tparams", xaStrListToAvl(nth(2, hi), nil), stbl)
	} else {
		return stbl
	}
}

// Check the size of newly emitted forms before expanding the next top-level form.
func xaMacTopNext(forms any, stbl any, gid any, acc any, prev any, lim any, cnt any) any {
	n := func() any { if (lim == nil) { return cnt }; return xaMacTopCountNew(acc, prev, cnt, lim) }()
	return xaMacExpandTopCounted(forms, stbl, gid, acc, lim, n)
}

// Iterate the top-level expansion, retaining the sandbox node count across steps.
func xaMacExpandTopCounted(forms any, stbl any, gid any, acc any, lim any, cnt any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := alStr(alHead(f))
			if alTruthy(xaNtCarrierP(f)) {
				r := xaMacRwGenPreds(xaNtExpandDecl(f, stbl, acc), acc, stbl, gid, nil)
				return xaMacTopNext(rem, stbl, alTail(r), alHead(r), acc, lim, cnt)
			} else if (alEqual(hn, "defstruct") || alEqual(hn, "struct")) {
				r := xaMacRwGenPreds(xaMacExpandDefstruct(f, stbl, acc), acc, stbl, gid, nil)
				return xaMacTopNext(rem, stbl, alTail(r), alHead(r), acc, lim, cnt)
			} else if alEqual(hn, "data") {
				r := xaMacRwGenPreds(xaMacExpandData(f, stbl, acc), acc, stbl, gid, nil)
				return xaMacTopNext(rem, stbl, alTail(r), alHead(r), acc, lim, cnt)
			} else if (alEqual(hn, "export") ||
				alEqual(hn, "extern-c") ||
				alEqual(hn, "export-c") ||
				alEqual(hn, "__xa_mod_priv_meta") ||
				alEqual(hn, "__xa_struct_meta") ||
				alEqual(hn, "__xa_data_meta") ||
				alEqual(hn, "__xa_type_meta") ||
				alEqual(hn, "__xa_newtype_meta")) {
				return xaMacTopNext(rem, stbl, gid, alCons(f, acc), acc, lim, cnt)
			} else if alEqual(hn, "__xa_mod_top") {
				inner := nth(2, f)
				if (xaMacHasMatchLoop([]any{inner}) == nil) {
					return xaMacTopNext(rem, stbl, gid, alCons(f, acc), acc, lim, cnt)
				} else {
					rw := xaMacRwEval(inner, nil, xaMacModTopStbl(inner, stbl), gid)
					return xaMacTopNext(
						rem,
						stbl,
						alTail(rw),
						alCons([]any{alSym("__xa_mod_top"), nth(1, f), alHead(rw)}, acc),
						acc,
						lim,
						cnt,
					)
				}
			} else if (alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "def") ||
				alEqual(hn, "def-")) {
				normhd := func() any { if (alEqual(hn, "def") || alEqual(hn, "defun")) { return alSym("defun") }; return alSym("defun-local") }()
				hdr := nth(1, f)
				fnstbl := func() any {
					if pairp(hdr) {
						hi := xaParseFnHdr(hdr, "Function error")
						return xaAvlPut("__fn_tparams", xaStrListToAvl(nth(2, hi), nil), stbl)
					} else {
						return stbl
					}
				}()
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				hasret := nth(0, sig)
				rawret := nth(1, sig)
				hascap := nth(2, sig)
				rawcap := nth(3, sig)
				body := nth(4, sig)
				bodyNeeds := xaMacHasMatchLoop(body)
				if ((bodyNeeds == nil) &&
					(xaMacParamsNeedP(nth(2, f)) == nil) &&
					(xaMacRetNeedsP(hasret, rawret) == nil)) {
					nf := func() any { if (alEqual(hn, "def") || alEqual(hn, "def-")) { return alCons(normhd, alTail(f)) }; return f }()
					return xaMacTopNext(rem, stbl, gid, alCons(nf, acc), acc, lim, cnt)
				} else {
					rwp := xaMacRwParamPreds(nth(2, f), fnstbl, gid, nil)
					rwr := xaMacRwRetPred(hasret, rawret, fnstbl, alTail(rwp))
					rw := func() any { if alTruthy(bodyNeeds) { return xaMacRwList(body, nil, xaMacDefScopeStbl(nth(2, f), body, fnstbl), alTail(rwr)) }; return alCons(body, alTail(rwr)) }()
					withcap := func() any { if alTruthy(hascap) { return alCons(rawcap, alHead(rw)) }; return alHead(rw) }()
					nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(alHead(rwr), withcap)) }; return withcap }()
					nf := alCons(normhd, alCons(hdr, alCons(alHead(rwp), nrest)))
					return xaMacTopNext(rem, stbl, alTail(rw), alCons(nf, acc), acc, lim, cnt)
				}
			} else if (xaMacHasMatchLoop([]any{f}) == nil) {
				return xaMacTopNext(rem, stbl, gid, alCons(f, acc), acc, lim, cnt)
			} else {
				rw := xaMacRwEval(f, nil, stbl, gid)
				return xaMacTopNext(rem, stbl, alTail(rw), alCons(alHead(rw), acc), acc, lim, cnt)
			}
		} else if (xaMacHasMatchLoop([]any{f}) == nil) {
			return xaMacTopNext(rem, stbl, gid, alCons(f, acc), acc, lim, cnt)
		} else {
			rw := xaMacRwEval(f, nil, stbl, gid)
			return xaMacTopNext(rem, stbl, alTail(rw), alCons(alHead(rw), acc), acc, lim, cnt)
		}
	}
}

// Lower top-level sugar and enforce the same size bound after each step, without rescanning prior output.
func xaMacExpandTopLoop(forms any, stbl any, gid any, acc any) any {
	hit := xaAvlGet("__sbx_nodelim", stbl)
	lim := alTail(hit)
	cnt := func() any { if (hit == nil) { return 0 }; return xaMacCountNodesSpine(acc, nil, 0, lim) }()
	if (alTruthy(hit) && (cnt > lim)) {
		panic("Sandbox error: expanded expression too large")
	} else {
		return xaMacExpandTopCounted(forms, stbl, gid, acc, lim, cnt)
	}
}

// Whitelist of compiler-synthesized `__xa_*` internal ops forbidden in raw user source code.
func xaInternalOpNameP(hn any) any {
	return xaStrIn(
		hn,
		"__xa_raw_f64_struct",
		"__xa_raw_f64_ref",
		"__xa_raw_i64_struct",
		"__xa_raw_i64_ref",
		"__xa_raw_f64_struct_p",
		"__xa_raw_i64_struct_p",
		"__xa_plain_vec_p",
		"__xa_lam_ret",
		"__xa_recv_stash_take",
		"__xa_recv_stash_put",
		"__xa_recv_deadline",
		"__xa_recv_mbox_raw",
		"__xa_uniq",
		"__xa_while",
		"__xa_setq",
		"__xa_str_range_to_sym",
		"__xa_map_get_str_range",
		"__xa_mod_priv_meta",
		"__xa_mod_meta",
		"__xa_mod_top",
		"__xa_contract_fail",
		"__xa_contract_nonnegative",
		"__xa_contract_assert",
		"__xa_contract_check",
		"__xa_str_range_eq",
		"__xa_str_range_to_str",
		"__xa_slice_chk",
		"__xa_struct_meta",
		"__xa_data_meta",
		"__xa_type_meta",
		"__xa_par_run",
		"__xa_future",
		"__xa_par_vec",
		"__xa_par_ref",
		"__xa_ffi_cb",
		"__xa_ntbase",
		"__xa_ntu",
		"__xa_ntb",
		"__xa_ntwrap",
		"__xa_ntunwrap",
		"__xa_newtype_meta",
	)
}

// Tests whether an identifier uses the `__xa_licm_` prefix exempted for compiler-hoisted LICM bindings.
func xaChkLicmPfxP(s any) any {
	return ((alLen(s) >= 10) &&
		(alAt(s, 0) == 95) &&
		(alAt(s, 1) == 95) &&
		alEqual(alSub(stringDowncase(s), 0, 10), "__xa_licm_"))
}

// Rejects binding `quote`, `__xa_vec_lit`, internal compiler ops, or reserved `__xa_` names (optionally
// allowing `__xa_licm_`).
func xaChkBadBindP(s any, allowLicm any) any {
	n := alLen(s)
	if (n < 5) {
		return nil
	} else {
		c0 := alAt(s, 0)
		if (c0 == 95) {
			if (alAt(s, 1) == 95) {
				low := stringDowncase(s)
				if alEqual(low, "__xa_vec_lit") {
					return true
				} else if alTruthy(xaInternalOpNameP(low)) {
					return true
				} else if alEqual(alSub(low, 0, 5), "__xa_") {
					if alTruthy(allowLicm) {
						return (xaChkLicmPfxP(low) == nil)
					} else {
						return true
					}
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if ((n == 5) && ((c0 == 113) || (c0 == 81))) {
			return alEqual(stringDowncase(s), "quote")
		} else {
			return nil
		}
	}
}

// Rejects value-position references to internal compiler ops or reserved `__xa_` symbols outside LICM temps.
func xaChkBadValSymP(s any) any {
	if ((alLen(s) >= 5) && (alAt(s, 0) == 95) && (alAt(s, 1) == 95)) {
		low := stringDowncase(s)
		if (alEqual(low, "__xa_vec_lit") || alTruthy(xaInternalOpNameP(low))) {
			return true
		} else {
			return (alEqual(alSub(low, 0, 5), "__xa_") && (xaChkLicmPfxP(low) == nil))
		}
	} else {
		return nil
	}
}

// Recognizes unshadowable control/effectful builtins that module macro templates shield via `__xa_b_*`
// aliases (`error` plus every non-internal capability-bearing builtin in `xa-op-required-cap`).
func xaMtpShieldedBiP(nm any) any {
	return (alEqual(nm, "error") ||
		((!((alLen(nm) >= 5) && alEqual(alSub(nm, 0, 5), "__xa_"))) && (!(xaOpRequiredCap(nm) == nil))))
}

// Rejects call-head uses of internal compiler ops or reserved `__xa_` symbols (allowing reader-generated
// `__xa_vec_lit`, shielded hygienic macro builtin aliases, and stash hooks only in trusted evaluator builds).
func xaChkBadOpHeadOpts(s any, allowStash any) any {
	if ((alLen(s) >= 5) && (alAt(s, 0) == 95) && (alAt(s, 1) == 95)) {
		low := stringDowncase(s)
		if (alTruthy(allowStash) &&
			(alEqual(low, "__xa_recv_stash_take") || alEqual(low, "__xa_recv_stash_put"))) {
			return nil
		} else if alTruthy(xaInternalOpNameP(low)) {
			return true
		} else if alEqual(low, "__xa_vec_lit") {
			return nil
		} else if ((alLen(low) > 7) &&
			alEqual(alSub(low, 0, 7), "__xa_b_") &&
			alTruthy(xaMtpShieldedBiP(alSub(low, 7, alLen(low))))) {
			return nil
		} else {
			return alEqual(alSub(low, 0, 5), "__xa_")
		}
	} else {
		return nil
	}
}

// Pushes all elements (including any improper dotted tail) of a list onto an explicit validation worklist.
func xaChkPushList(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaChkPushList(alTail(xs), alCons(alHead(xs), acc))
	} else {
		return alCons(xs, acc)
	}
}

// Pushes expressions tagged with top-level flag onto the internal-op preflight validation stack.
func xaChkPushExprs(xs any, istop any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaChkPushExprs(alTail(xs), istop, alCons(alCons(alHead(xs), istop), acc))
	} else {
		return alCons(alCons(xs, istop), acc)
	}
}

// Pushes all elements of a proper expression list onto the validation worklist, rejecting dotted tails.
func xaChkPushProperList(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaChkPushProperList(alTail(xs), alCons(alHead(xs), acc))
	} else {
		panic("Malformed expression: improper argument list")
	}
}

// Pushes expressions of a proper list tagged with top-level flag onto the validation stack, rejecting dotted tails.
func xaChkPushProperExprs(xs any, istop any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaChkPushProperExprs(alTail(xs), istop, alCons(alCons(alHead(xs), istop), acc))
	} else {
		panic("Malformed expression: improper argument list")
	}
}

// Explicit-stack check ensuring struct/data/type declarations contain no forbidden internal compiler symbols. A
// `#(...)` vector literal in a refinement predicate (the `__xa_vec_lit` form, or a vector object from the daemon's
// reader) has only its elements checked: data, and the holes of a quasiquoted template.
func xaChkDeclLoop(dstk any) any {
	if (dstk == nil) {
		return true
	} else {
		d := alHead(dstk)
		rem := alTail(dstk)
		if symbolp(d) {
			dn := alStr(d)
			if alTruthy(xaChkBadBindP(dn, nil)) {
				panic(alCat("Forbidden internal compiler op in user code: ", dn))
			} else {
				return xaChkDeclLoop(rem)
			}
		} else if alTruthy(xaSymTypeQuoteP(d)) {
			return xaChkDeclLoop(rem)
		} else if (pairp(d) && symbolp(alHead(d)) && alEqual(alStr(alHead(d)), "__xa_vec_lit")) {
			return xaChkDeclLoop(xaChkPushList(alTail(d), rem))
		} else if vecp(d) {
			return xaChkDeclLoop(xaAppendFast(xaQqVecToList(d, (alLen(d) - 1), nil), rem))
		} else if pairp(d) {
			return xaChkDeclLoop(xaChkPushList(d, rem))
		} else {
			return xaChkDeclLoop(rem)
		}
	}
}

// Validates `let`/`let*`/`par-let` binding names and type specs against reserved internal ops while
// queueing RHS expressions.
func xaChkLetBnds(bnds any, acc any) any {
	if (bnds == nil) {
		return acc
	} else if (pairp(bnds) == nil) {
		return alCons(alCons(bnds, nil), acc)
	} else {
		b := alHead(bnds)
		if pairp(b) {
			v := alHead(b)
			_ok := func() any {
				if symbolp(v) {
					if alTruthy(xaChkBadBindP(alStr(v), true)) {
						panic(alCat("Forbidden internal compiler op in user code: ", alStr(v)))
					} else {
						return true
					}
				} else if pairp(v) {
					vn := alHead(v)
					if symbolp(vn) {
						_vok := func() any { if alTruthy(xaChkBadBindP(alStr(vn), true)) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(vn))) }() }; return true }()
						return xaChkDeclLoop(xaChkPushList(alTail(v), nil))
					} else {
						return xaChkDeclLoop([]any{v})
					}
				} else {
					return true
				}
			}()
			return xaChkLetBnds(alTail(bnds), xaChkPushExprs(alTail(b), nil, acc))
		} else {
			_ok := func() any { if (symbolp(b) && alTruthy(xaChkBadBindP(alStr(b), true))) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(b))) }() }; return true }()
			return xaChkLetBnds(alTail(bnds), acc)
		}
	}
}

// Queues all test and body subexpressions of `cond` clauses for internal-op and shape validation.
func xaChkCondCls(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else if (pairp(cls) == nil) {
		return alCons(alCons(cls, nil), acc)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaChkCondCls(alTail(cls), xaChkPushExprs(cl, nil, acc))
		} else {
			return xaChkCondCls(alTail(cls), alCons(alCons(cl, nil), acc))
		}
	}
}

// Queues `case` clause bodies for validation while skipping literal datum key lists.
func xaChkCaseCls(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else if (pairp(cls) == nil) {
		return alCons(alCons(cls, nil), acc)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaChkCaseCls(alTail(cls), xaChkPushExprs(alTail(cl), nil, acc))
		} else {
			return xaChkCaseCls(alTail(cls), alCons(alCons(cl, nil), acc))
		}
	}
}

// Explicit-stack validator rejecting forbidden `__xa_*` binders or op heads inside `match`/`recv-match` patterns.
func xaChkPatLoop(pstk any) any {
	if (pstk == nil) {
		return true
	} else {
		p := alHead(pstk)
		rem := alTail(pstk)
		if symbolp(p) {
			pn := alStr(p)
			if alTruthy(xaChkBadBindP(pn, nil)) {
				panic(alCat("Forbidden internal compiler op in user code: ", pn))
			} else {
				return xaChkPatLoop(rem)
			}
		} else if (pairp(p) == nil) {
			return xaChkPatLoop(rem)
		} else {
			hd := alHead(p)
			if symbolp(hd) {
				hn := stringDowncase(alStr(hd))
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaChkPatLoop(rem)
				} else if alTruthy(xaChkBadBindP(hn, nil)) {
					panic(alCat("Forbidden internal compiler op in user code: ", alStr(hd)))
				} else {
					return xaChkPatLoop(xaChkPushList(alTail(p), rem))
				}
			} else {
				return xaChkPatLoop(xaChkPushList(p, rem))
			}
		}
	}
}

// Validates patterns and queues guard/body expressions for every clause of a `match` form.
func xaChkMatchCls(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else if (pairp(cls) == nil) {
		return alCons(alCons(cls, nil), acc)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			_pok := xaChkPatLoop([]any{alHead(cl)})
			return xaChkMatchCls(alTail(cls), xaChkPushExprs(alTail(cl), nil, acc))
		} else {
			return xaChkMatchCls(alTail(cls), alCons(alCons(cl, nil), acc))
		}
	}
}

// Validates `recv-match` patterns, `:when` guards, bodies, and `:after` timeout clauses against internal compiler ops.
func xaChkRecvCls(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else if (pairp(cls) == nil) {
		return alCons(alCons(cls, nil), acc)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaChkRecvCls(alTail(cls), alCons(alCons(cl, nil), acc))
		} else {
			pat := alHead(cl)
			if (pairp(pat) && symbolp(alHead(pat)) && alEqual(stringDowncase(alStr(alHead(pat))), ":after")) {
				return xaChkRecvCls(
					alTail(cls),
					xaChkPushExprs(alTail(cl), nil, xaChkPushExprs(alTail(pat), nil, acc)),
				)
			} else {
				_pok := xaChkPatLoop([]any{pat})
				rest := alTail(cl)
				exprs := func() any { if (pairp(rest) && symbolp(alHead(rest)) && alEqual(stringDowncase(alStr(alHead(rest))), ":when")) { return alTail(rest) }; return rest }()
				return xaChkRecvCls(alTail(cls), xaChkPushExprs(exprs, nil, acc))
			}
		}
	}
}

// Validates symbol elements as non-internal binders and queues any compound elements for expression checking.
func xaChkSymsOrExprs(xs any, allowLicm any, rem any) any {
	if (xs == nil) {
		return rem
	} else if (pairp(xs) == nil) {
		if symbolp(xs) {
			if alTruthy(xaChkBadBindP(alStr(xs), allowLicm)) {
				panic(alCat("Forbidden internal compiler op in user code: ", alStr(xs)))
			} else {
				return rem
			}
		} else {
			return alCons(alCons(xs, nil), rem)
		}
	} else {
		x := alHead(xs)
		if symbolp(x) {
			if alTruthy(xaChkBadBindP(alStr(x), allowLicm)) {
				panic(alCat("Forbidden internal compiler op in user code: ", alStr(x)))
			} else {
				return xaChkSymsOrExprs(alTail(xs), allowLicm, rem)
			}
		} else {
			return xaChkSymsOrExprs(alTail(xs), allowLicm, alCons(alCons(x, nil), rem))
		}
	}
}

// Checks whether a `defun` parameter list consists exclusively of symbols or `(name type ...)` specs
// (an inline refinement spec `(x i64 (> x 0))` included), so parameter and `&rest` validation still runs
// on a signature whose earlier parameters carry refinements.
func xaChkParamListP(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return nil
	} else {
		p := alHead(ps)
		if symbolp(p) {
			return xaChkParamListP(alTail(ps))
		} else if (pairp(p) && symbolp(alHead(p)) && alTruthy(xaProperListP(p)) && pairp(alTail(p))) {
			return xaChkParamListP(alTail(ps))
		} else {
			return nil
		}
	}
}

// Recognizes the `&rest` variadic marker in a `defun`/`lambda` parameter list. Every reader and
// `string-to-symbol` fold ASCII case on interning, so `&REST` and `|&Rest|` are this very symbol and one
// identity test replaces the per-symbol string copies the whole-program `&rest` scans used to pay.
func xaRestMarkerP(p any) any {
	return alEq(p, alSym("&rest"))
}

// Returns the 0-based position of the `&rest` marker in a parameter list (names or specs), or `-1`.
func xaRestMarkerIdx(ps any, i any) any {
	if (pairp(ps) == nil) {
		return -1
	} else if alTruthy(xaRestMarkerP(alHead(ps))) {
		return i
	} else {
		return xaRestMarkerIdx(alTail(ps), (i + 1))
	}
}

// Tests whether a raw `&rest` annotation denotes a list type (`list` or `(list T)`); a missing annotation
// stays gradual and is accepted.
func xaRestListTypeP(rawt any) any {
	if (rawt == nil) {
		return true
	} else if symbolp(rawt) {
		return alEqual(stringDowncase(alStr(rawt)), "list")
	} else if (pairp(rawt) && symbolp(alHead(rawt))) {
		return alEqual(stringDowncase(alStr(alHead(rawt))), "list")
	} else {
		return nil
	}
}

// Validates a `&rest` annotation that has already been through type-alias expansion: a list type is
// required and `!unique` is rejected.
func xaChkRestType(rawt any) any {
	if alTruthy(xaTypeIsUniqueP(rawt)) {
		panic("Type error: &rest parameter cannot be unique")
	} else if alTruthy(xaBorTypeP(rawt)) {
		panic(xaBorPosMsg())
	} else if alTruthy(xaRestListTypeP(rawt)) {
		return true
	} else {
		panic("Type error: &rest parameter annotation must be a list type")
	}
}

// Validates the raw annotation of the rest parameter following a `&rest` marker, if any.
func xaChkRestTailType(rest any) any {
	if (pairp(rest) && pairp(alHead(rest)) && pairp(alTail(alHead(rest)))) {
		return xaChkRestType(nth(1, alHead(rest)))
	} else {
		return true
	}
}

// Validates the shape of a parameter list after `&rest`: exactly one rest parameter, bare or `(name T)`,
// and never `!unique` (the list-type requirement is enforced after type-alias expansion).
func xaChkRestTail(rest any) any {
	if (pairp(rest) == nil) {
		panic("Type error: &rest must be followed by a rest parameter")
	} else if (!(alTail(rest) == nil)) {
		panic("Type error: no parameters may follow &rest")
	} else if symbolp(alHead(rest)) {
		if alTruthy(xaChkBadBindP(alStr(alHead(rest)), nil)) {
			panic(alCat("Forbidden internal compiler op in user code: ", alStr(alHead(rest))))
		} else {
			return true
		}
	} else if (pairp(alHead(rest)) &&
		alTruthy(xaProperListP(alHead(rest))) &&
		symbolp(alHead(alHead(rest))) &&
		pairp(alTail(alHead(rest))) &&
		(alTail(alTail(alHead(rest))) == nil)) {
		if alTruthy(xaChkBadBindP(alStr(alHead(alHead(rest))), nil)) {
			panic(alCat("Forbidden internal compiler op in user code: ", alStr(alHead(alHead(rest)))))
		} else if alTruthy(xaTypeIsUniqueP(nth(1, alHead(rest)))) {
			panic("Type error: &rest parameter cannot be unique")
		} else {
			return xaChkDeclLoop([]any{alHead(rest)})
		}
	} else {
		panic("Type error: invalid &rest parameter specification")
	}
}

// Validates typed `defun`/`lambda` parameter specs, rejecting internal compiler ops and malformed `&rest` tails.
func xaChkTypedParams(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		if (symbolp(ps) && alTruthy(xaChkBadBindP(alStr(ps), nil))) {
			panic(alCat("Forbidden internal compiler op in user code: ", alStr(ps)))
		} else {
			return true
		}
	} else {
		p := alHead(ps)
		if alTruthy(xaRestMarkerP(p)) {
			return xaChkRestTail(alTail(ps))
		} else if symbolp(p) {
			if alTruthy(xaChkBadBindP(alStr(p), nil)) {
				panic(alCat("Forbidden internal compiler op in user code: ", alStr(p)))
			} else {
				return xaChkTypedParams(alTail(ps))
			}
		} else if pairp(p) {
			_ok := xaChkDeclLoop([]any{p})
			return xaChkTypedParams(alTail(ps))
		} else {
			return xaChkTypedParams(alTail(ps))
		}
	}
}

// Duplicate binder / case-key checks (run on the raw user forms before expansion).
// Extracts the bound symbol from a bare binder or typed `(name ...)` binder spec for duplicate checking.
func xaChkBinderName(b any) any {
	if symbolp(b) {
		return b
	} else if (pairp(b) && symbolp(alHead(b))) {
		return alHead(b)
	} else {
		return nil
	}
}

// Rejects case-insensitive duplicate parameter or variable names in `defun`, `lambda`, `bind`, and `mv-let`.
func xaChkDupBinders(xs any, seen any, what any, ctx any) any {
	if (pairp(xs) == nil) {
		return true
	} else {
		nm := xaChkBinderName(alHead(xs))
		if (nm == nil) {
			return xaChkDupBinders(alTail(xs), seen, what, ctx)
		} else {
			key := stringDowncase(alStr(nm))
			if ((xaSbHasP(key, seen) == nil) == nil) {
				panic(alCat("Duplicate ", alCat(what, alCat(" ", alCat(alStr(nm), alCat(" in ", ctx))))))
			} else {
				return xaChkDupBinders(alTail(xs), xaAvlPut(key, true, seen), what, ctx)
			}
		}
	}
}

// Rejects duplicate variable bindings within parallel `let` and `par-let` binding lists.
func xaChkDupLetBnds(bnds any, seen any, hn any) any {
	if (pairp(bnds) == nil) {
		return true
	} else {
		b := alHead(bnds)
		nm := func() any { if pairp(b) { return xaChkBinderName(alHead(b)) }; return xaChkBinderName(b) }()
		if (nm == nil) {
			return xaChkDupLetBnds(alTail(bnds), seen, hn)
		} else {
			key := stringDowncase(alStr(nm))
			if ((xaSbHasP(key, seen) == nil) == nil) {
				panic(alCat("Duplicate binding ", alCat(alStr(nm), alCat(" in ", hn))))
			} else {
				return xaChkDupLetBnds(alTail(bnds), xaAvlPut(key, true, seen), hn)
			}
		}
	}
}

// Encodes a `case` key datum with a type prefix (`y:`, `n:`, `s:`, `o:`) so distinct types never falsely collide.
func xaChkCaseKeyTag(k any) any {
	if (k == nil) {
		return "o:nil"
	} else if symbolp(k) {
		return alCat("y:", stringDowncase(alStr(k)))
	} else if numberp(k) {
		return alCat("n:", alStr(k))
	} else if stringp(k) {
		return alCat("s:", k)
	} else {
		return alCat("o:", alStr(k))
	}
}

// Inserts `case` clause keys into an AVL set and raises on any duplicate key across arms.
func xaChkCaseKeys(ks any, seen any) any {
	if (pairp(ks) == nil) {
		return seen
	} else {
		tag := xaChkCaseKeyTag(alHead(ks))
		if ((xaSbHasP(tag, seen) == nil) == nil) {
			panic(alCat("Duplicate case key ", func() any { if (alHead(ks) == nil) { return "nil" }; return alStr(alHead(ks)) }()))
		} else {
			return xaChkCaseKeys(alTail(ks), xaAvlPut(tag, true, seen))
		}
	}
}

// Walks all non-default `case` arms to enforce uniqueness of every match key before lowering.
func xaChkCaseDups(cls any, seen any) any {
	if (pairp(cls) == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (pairp(cl) && (xaCaseIsDefHeadP(alHead(cl)) == nil)) {
			hd := alHead(cl)
			return xaChkCaseDups(
				alTail(cls),
				xaChkCaseKeys(
					func() any {
						if pairp(hd) {
							return hd
						} else if (hd == nil) {
							return nil
						} else {
							return []any{hd}
						}
					}(),
					seen,
				),
			)
		} else {
			return xaChkCaseDups(alTail(cls), seen)
		}
	}
}

// Dispatches pre-expansion duplicate-binder and duplicate-case-key checks by special-form head.
func xaChkDupForm(hn any, args any) any {
	if (alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local")) {
		fn0 := func() any { if pairp(args) { return xaDefHdrName(alHead(args)) }; return nil }()
		if ((!(fn0 == nil)) && pairp(alTail(args))) {
			return xaChkDupBinders(nth(1, args), nil, "parameter", alStr(fn0))
		} else {
			return true
		}
	} else if alEqual(hn, "lambda") {
		if pairp(args) {
			return xaChkDupBinders(alHead(args), nil, "parameter", "lambda")
		} else {
			return true
		}
	} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
		if pairp(args) {
			return xaChkDupBinders(alHead(args), nil, "variable", hn)
		} else {
			return true
		}
	} else if (alEqual(hn, "let") || alEqual(hn, "par-let")) {
		if pairp(args) {
			return xaChkDupLetBnds(alHead(args), nil, hn)
		} else {
			return true
		}
	} else if (alEqual(hn, "case") && pairp(args)) {
		return xaChkCaseDups(alTail(args), nil)
	} else {
		return true
	}
}

// Special-form shape checks (run on the raw user forms, so every pipeline -- AOT, JIT, sandbox, --eval-fast -- rejects
// malformed special forms with a clear message instead of silently compiling them to nil / the first argument).
// The messages mirror the reference evaluator's.
// Computes the length of a proper list or returns `-1` if the list is improper (dotted).
func xaChkPlen(xs any, n any) any {
	if pairp(xs) {
		return xaChkPlen(alTail(xs), (n + 1))
	} else if (xs == nil) {
		return n
	} else {
		return -1
	}
}

// Identifies special forms whose argument list shape and arity are strictly checked before expansion.
func xaChkShapeSpecialP(hn any) any {
	return xaStrIn(
		hn,
		"if",
		"let",
		"par-let",
		"let*",
		"quote",
		"setq",
		"while",
		"lambda",
		"bind",
		"mv-let",
		"case",
		"cond",
		"defvar",
		"match",
		"recv-match",
		"def",
		"defun",
		"def-",
		"defun-local",
		"return-val",
		"progn",
		"and",
		"or",
		"with-arena",
		"catch-return",
		"values",
		"future",
		"->>",
		"quasiquote",
		"unquote",
		"unquote-splicing",
	)
}

// Validates that a `let`/`let*`/`par-let` binding list is a proper list of 2-element `(binder init)` pairs.
func xaChkShapeLetBnds(bnds any, hn any) any {
	if (bnds == nil) {
		return true
	} else if (pairp(bnds) == nil) {
		panic(alCat("Malformed ", alCat(hn, " bindings list")))
	} else {
		b := alHead(bnds)
		n := func() any { if pairp(b) { return xaChkPlen(b, 0) }; return -1 }()
		if (alEqual(n, 2) &&
			((alHead(b) == nil) == nil) &&
			(symbolp(alHead(b)) || (pairp(alHead(b)) && symbolp(alHead(alHead(b)))))) {
			return xaChkShapeLetBnds(alTail(bnds), hn)
		} else {
			panic(alCat("Invalid ", alCat(hn, alCat(" binding: ", formatSexp(b)))))
		}
	}
}

// Validates that a parameter list is a proper list of non-nil symbols or `(symbol ...)` typed specs.
func xaChkShapeParams(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		panic("Malformed argument list")
	} else {
		p := alHead(ps)
		if ((symbolp(p) && ((p == nil) == nil)) || (pairp(p) && symbolp(alHead(p)))) {
			return xaChkShapeParams(alTail(ps))
		} else {
			panic("Malformed argument list")
		}
	}
}

// Validates that a `lambda`/`bind`/`mv-let` parameter list contains only non-nil symbols or 2-element `(sym Type)` pairs without `!` unique types.
func xaChkShapeLamBindParams(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		panic("Malformed argument list")
	} else {
		p := alHead(ps)
		if (symbolp(p) && ((p == nil) == nil)) {
			return xaChkShapeLamBindParams(alTail(ps))
		} else if (pairp(p) && alEqual(xaChkPlen(p, 0), 2) && symbolp(alHead(p)) && ((alHead(p) == nil) == nil)) {
			if alTruthy(xaTypeIsUniqueP(nth(1, p))) {
				panic("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
			} else {
				_b := xaBorChkLambdaParam(nth(1, p))
				return xaChkShapeLamBindParams(alTail(ps))
			}
		} else {
			panic("Malformed argument list")
		}
	}
}

// Validates `case` clause syntax, rejecting improper datum lists and duplicate `else`/`t` default arms.
func xaChkShapeCaseCls(cls any, seen any) any {
	if (cls == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			panic("Malformed case clauses")
		} else if (xaChkPlen(cl, 0) < 1) {
			panic("Malformed case clauses")
		} else if (pairp(alHead(cl)) && (xaChkPlen(alHead(cl), 0) < 0)) {
			panic("Malformed case datum list")
		} else if alTruthy(xaCaseIsDefHeadP(alHead(cl))) {
			if alTruthy(seen) {
				panic("Duplicate else clause in case")
			} else {
				return xaChkShapeCaseCls(alTail(cls), true)
			}
		} else {
			return xaChkShapeCaseCls(alTail(cls), seen)
		}
	}
}

// Validates that every `cond` clause is a non-empty proper list.
func xaChkShapeCondCls(cls any) any {
	if (cls == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (cl == nil) {
			panic("Empty cond clause")
		} else if (xaChkPlen(cl, 0) < 1) {
			panic("Malformed cond clauses")
		} else {
			return xaChkShapeCondCls(alTail(cls))
		}
	}
}

// Validates that every `match` clause is a non-empty proper list.
func xaChkShapeMatchCls(cls any) any {
	if (cls == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (xaChkPlen(cl, 0) < 1) {
			panic("Malformed match clauses")
		} else {
			return xaChkShapeMatchCls(alTail(cls))
		}
	}
}

// Second half of special-form shape validation covering `case`, `cond`, `defvar`, `match`, `def*`,
// `return-val`, `future`, and `->>`.
func xaChkShapeFormB(hn any, args any, n any) any {
	if alEqual(hn, "case") {
		if (n < 1) {
			panic("case requires a key expression")
		} else {
			return xaChkShapeCaseCls(alTail(args), nil)
		}
	} else if alEqual(hn, "cond") {
		return xaChkShapeCondCls(args)
	} else if alEqual(hn, "defvar") {
		if (alEqual(n, 2) && symbolp(alHead(args)) && ((alHead(args) == nil) == nil)) {
			return true
		} else {
			panic("defvar requires name and value")
		}
	} else if alEqual(hn, "match") {
		if (n < 1) {
			panic("match requires a scrutinee expression")
		} else {
			return xaChkShapeMatchCls(alTail(args))
		}
	} else if alEqual(hn, "recv-match") {
		if (n < 1) {
			panic("recv-match: expected at least one clause")
		} else {
			return xaChkShapeMatchCls(args)
		}
	} else if (alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local")) {
		if ((n >= 3) && symbolp(alHead(args)) && ((alHead(args) == nil) == nil)) {
			return xaChkShapeParams(nth(1, args))
		} else if ((n >= 3) &&
			pairp(alHead(args)) &&
			alTruthy(xaProperListP(alHead(args))) &&
			symbolp(alHead(alHead(args))) &&
			((alHead(alHead(args)) == nil) == nil)) {
			hi := xaParseFnHdr(alHead(args), "Function error")
			_rl := xaVecnChkSigRoles(hi, args)
			return xaChkShapeParams(nth(1, args))
		} else {
			panic("defun requires name, params, and body")
		}
	} else if alEqual(hn, "return-val") {
		if (n > 1) {
			panic("return-val expects at most 1 arg")
		} else {
			return true
		}
	} else if alEqual(hn, "future") {
		if alEqual(n, 1) {
			return true
		} else {
			panic("future expects 1 arg")
		}
	} else if alEqual(hn, "->>") {
		if (n < 1) {
			panic("Syntax error: ->> requires at least 1 argument")
		} else {
			return xaChkShapeThreadSteps(alTail(args))
		}
	} else {
		return true
	}
}

// Reports whether a lambda return type (or any slot of `(values ...)`) contains an unsupported `!` uniqueness annotation;
// a dotted `(values i64 . str)` tail is no slot, so it is left to type validation's clean error.
func xaLamRetHasUniqListP(xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xaTypeIsUniqueP(alHead(xs))) {
		return true
	} else {
		return xaLamRetHasUniqListP(alTail(xs))
	}
}

// Reports whether a lambda `-> RetType` annotation uses `!` uniqueness (including inside `(values ...)`).
func xaLamRetHasUniqP(rt any) any {
	if alTruthy(xaTypeIsUniqueP(rt)) {
		return true
	} else if (pairp(rt) &&
		symbolp(alHead(rt)) &&
		alEqual(stringDowncase(alStr(alHead(rt))), "values") &&
		pairp(alTail(rt))) {
		return xaLamRetHasUniqListP(alTail(rt))
	} else {
		return nil
	}
}

// First half of special-form shape validation covering `if`, `let*`, quote/quasiquote forms, `setq`,
// `while`, `lambda`, and `mv-let`.
func xaChkShapeFormA(hn any, args any, n any) any {
	if alEqual(hn, "if") {
		if ((n < 2) || (n > 3)) {
			panic("Malformed if")
		} else {
			return true
		}
	} else if (alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) {
		if (n < 2) {
			panic(alCat("Malformed ", hn))
		} else {
			return xaChkShapeLetBnds(alHead(args), hn)
		}
	} else if alEqual(hn, "quote") {
		if alEqual(n, 1) {
			return true
		} else {
			panic("quote expects 1 arg")
		}
	} else if alEqual(hn, "quasiquote") {
		if alEqual(n, 1) {
			return true
		} else {
			panic("quasiquote expects 1 arg")
		}
	} else if alEqual(hn, "unquote") {
		if alEqual(n, 1) {
			return true
		} else {
			panic("unquote expects 1 arg")
		}
	} else if alEqual(hn, "unquote-splicing") {
		if alEqual(n, 1) {
			return true
		} else {
			panic("unquote-splicing expects 1 arg")
		}
	} else if alEqual(hn, "setq") {
		if (alEqual(n, 2) == nil) {
			panic("Malformed setq")
		} else if (symbolp(alHead(args)) && ((alHead(args) == nil) == nil)) {
			return true
		} else {
			panic(alCat("setq target must be symbol: ", formatSexp(alHead(args))))
		}
	} else if alEqual(hn, "while") {
		if (n < 1) {
			panic("Malformed while")
		} else {
			return true
		}
	} else if alEqual(hn, "lambda") {
		if (n < 2) {
			panic("lambda requires params and body")
		} else if (pairp(alTail(args)) && symbolp(nth(1, args)) && alEqual(alStr(nth(1, args)), "->") && (n < 4)) {
			panic("Malformed lambda: -> return type requires a body")
		} else if (pairp(alTail(args)) &&
			symbolp(nth(1, args)) &&
			alEqual(alStr(nth(1, args)), "->") &&
			alTruthy(xaLamRetHasUniqP(nth(2, args)))) {
			panic("Type error: uniqueness annotation ! is not supported in lambda return type")
		} else {
			return xaChkShapeLamBindParams(xaRefLamStripPreds(alHead(args)))
		}
	} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
		if (n < 3) {
			panic("mv-let requires vars, producer, and body")
		} else {
			return xaChkShapeLamBindParams(alHead(args))
		}
	} else {
		return xaChkShapeFormB(hn, args, n)
	}
}

// Enforces proper argument list and arity/shape invariants for all recognized special forms before expansion.
func xaChkShapeForm(hn any, args any) any {
	if alTruthy(xaChkShapeSpecialP(hn)) {
		n := xaChkPlen(args, 0)
		if (n < 0) {
			panic(alCat("Malformed ", alCat(hn, ": improper argument list")))
		} else {
			return xaChkShapeFormA(hn, args, n)
		}
	} else {
		return true
	}
}

// Runs shape, duplicate-binder, and internal-op checks on a compound user form before macro expansion.
func xaChkInternalForm(hd any, hn any, args any, istop any, rem any, allowStash any) any {
	_shape := xaChkShapeForm(hn, args)
	if alEqual(hn, "quote") {
		return xaCheckInternalLoop(rem, allowStash)
	} else if alEqual(hn, "__xa_vec_lit") {
		if (xaChkPlen(args, 0) < 0) {
			panic("Malformed vector literal: improper argument list")
		} else {
			return xaCheckInternalLoop(rem, allowStash)
		}
	} else {
		_dup := xaChkDupForm(hn, args)
		return xaChkInternalFormB(hd, hn, args, istop, rem, allowStash)
	}
}

// Pushes each element of a quasiquoted vector's element list onto a `(expr . depth)` worklist.
func xaChkPushQqList(xs any, d any, stk any) any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xaChkPushQqList(alTail(xs), d, alCons(alCons(alHead(xs), d), stk))
	} else {
		return alCons(alCons(xs, d), stk)
	}
}

// Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto the top-level-tagged
// check stack.
func xaChkPushQqUnq(stk any, out any) any {
	if (stk == nil) {
		return out
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		d := alTail(it)
		if (pairp(e) == nil) {
			return xaChkPushQqUnq(rem, out)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
				return xaChkPushQqUnq(xaChkPushQqList(tl, d, rem), out)
			} else if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "unquote") ||
					alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if alEqual(d, 0) {
					return xaChkPushQqUnq(rem, alCons(alCons(alHead(tl), nil), out))
				} else {
					return xaChkPushQqUnq(alCons(alCons(alHead(tl), (d - 1)), rem), out)
				}
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				return xaChkPushQqUnq(alCons(alCons(alHead(tl), (d + 1)), rem), out)
			} else {
				return xaChkPushQqUnq(alCons(alCons(hd, d), alCons(alCons(tl, d), rem)), out)
			}
		}
	}
}

// Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto a flat symbol-check stack.
func xaChkPushQqUnqRaw(stk any, out any) any {
	if (stk == nil) {
		return out
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		d := alTail(it)
		if (pairp(e) == nil) {
			return xaChkPushQqUnqRaw(rem, out)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
				return xaChkPushQqUnqRaw(xaChkPushQqList(tl, d, rem), out)
			} else if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "unquote") ||
					alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if alEqual(d, 0) {
					return xaChkPushQqUnqRaw(rem, alCons(alHead(tl), out))
				} else {
					return xaChkPushQqUnqRaw(alCons(alCons(alHead(tl), (d - 1)), rem), out)
				}
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				return xaChkPushQqUnqRaw(alCons(alCons(alHead(tl), (d + 1)), rem), out)
			} else {
				return xaChkPushQqUnqRaw(alCons(alCons(hd, d), alCons(alCons(tl, d), rem)), out)
			}
		}
	}
}

// Validates `defmacro` parameter lists (including dotted rest params) against forbidden internal compiler names.
func xaChkDefmacroParamsBad(ps any) any {
	if (ps == nil) {
		return true
	} else if symbolp(ps) {
		if alTruthy(xaChkBadBindP(alStr(ps), nil)) {
			panic(alCat("Forbidden internal compiler op in user code: ", alStr(ps)))
		} else {
			return true
		}
	} else if pairp(ps) {
		p := alHead(ps)
		_ok := func() any { if (symbolp(p) && alTruthy(xaChkBadBindP(alStr(p), nil))) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(p))) }() }; return true }()
		return xaChkDefmacroParamsBad(alTail(ps))
	} else {
		return true
	}
}

// Dispatches per-special-form traversal rules for the pre-expansion internal-op security and hygiene check; a top-level
// `module` body is walked as top-level forms (as in the frontend scan), so its definitions get definition rules.
func xaChkInternalFormB(hd any, hn any, args any, istop any, rem any, allowStash any) any {
	if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
		return xaCheckInternalLoop(rem, allowStash)
	} else if alEqual(hn, "quasiquote") {
		if (pairp(args) && (alTail(args) == nil)) {
			return xaCheckInternalLoop(xaChkPushQqUnq([]any{alCons(alHead(args), 0)}, rem), allowStash)
		} else {
			return xaCheckInternalLoop(rem, allowStash)
		}
	} else if (alTruthy(istop) && alEqual(hn, "defmacro")) {
		if (pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
			_mok := func() any { if (symbolp(alHead(args)) && alTruthy(xaChkBadBindP(alStr(alHead(args)), nil))) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(alHead(args)))) }() }; return true }()
			_pok := xaChkDefmacroParamsBad(nth(1, args))
			return xaCheckInternalLoop(xaChkPushExprs(alTail(alTail(args)), nil, rem), allowStash)
		} else {
			return xaCheckInternalLoop(rem, allowStash)
		}
	} else if alTruthy(xaChkBadOpHeadOpts(hn, allowStash)) {
		panic(alCat("Forbidden internal compiler op in user code: ", alStr(hd)))
	} else if (alTruthy(istop) && alEqual(hn, "trait")) {
		return xaCheckInternalLoop(xaChkTraitArgs(args, rem), allowStash)
	} else if (alTruthy(istop) && alEqual(hn, "impl")) {
		if pairp(args) {
			_dok := xaChkDeclLoop([]any{alHead(args)})
			return xaCheckInternalLoop(xaChkPushExprs(alTail(args), true, rem), allowStash)
		} else {
			return xaCheckInternalLoop(rem, allowStash)
		}
	} else if (alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) {
		if pairp(args) {
			return xaCheckInternalLoop(
				xaChkPushExprs(alTail(args), nil, xaChkLetBnds(alHead(args), rem)),
				allowStash,
			)
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if alEqual(hn, "cond") {
		return xaCheckInternalLoop(xaChkCondCls(args, rem), allowStash)
	} else if alEqual(hn, "case") {
		if pairp(args) {
			return xaCheckInternalLoop(
				alCons(alCons(alHead(args), nil), xaChkCaseCls(alTail(args), rem)),
				allowStash,
			)
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if alEqual(hn, "match") {
		if pairp(args) {
			return xaCheckInternalLoop(
				alCons(alCons(alHead(args), nil), xaChkMatchCls(alTail(args), rem)),
				allowStash,
			)
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if alEqual(hn, "recv-match") {
		return xaCheckInternalLoop(xaChkRecvCls(args, rem), allowStash)
	} else if alEqual(hn, "lambda") {
		if pairp(args) {
			_pok := xaChkTypedParams(alHead(args))
			lh := xaParseLambdaHdr(args)
			_rok := func() any { if alTruthy(nth(2, lh)) { return xaChkDeclLoop([]any{nth(3, lh)}) }; return true }()
			return xaCheckInternalLoop(xaChkPushExprs(nth(4, lh), nil, rem), allowStash)
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
		if pairp(args) {
			_pok := xaChkTypedParams(alHead(args))
			return xaCheckInternalLoop(xaChkPushExprs(alTail(args), nil, rem), allowStash)
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if (alEqual(hn, "setq") || alEqual(hn, "defvar")) {
		if pairp(args) {
			vn := alHead(args)
			if symbolp(vn) {
				if alTruthy(xaChkBadBindP(alStr(vn), alEqual(hn, "setq"))) {
					panic(alCat("Forbidden internal compiler op in user code: ", alStr(vn)))
				} else {
					return xaCheckInternalLoop(xaChkPushExprs(alTail(args), nil, rem), allowStash)
				}
			} else {
				return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
			}
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if (alTruthy(istop) &&
		(alEqual(hn, "defun") ||
			alEqual(hn, "def") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun-local"))) {
		fn := func() any { if pairp(args) { return xaDefHdrName(alHead(args)) }; return nil }()
		if ((!(fn == nil)) && pairp(alTail(args)) && alTruthy(xaChkParamListP(nth(1, args)))) {
			_fnok := func() any { if alTruthy(xaChkBadBindP(alStr(fn), nil)) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(fn))) }() }; return true }()
			_hdok := func() any { if pairp(alHead(args)) { return xaChkDeclLoop([]any{alHead(args)}) }; return true }()
			_pok := xaChkTypedParams(nth(1, args))
			rest := alTail(alTail(args))
			if alTruthy(xaDefunHasRetP(rest)) {
				_rok := xaChkDeclLoop([]any{nth(1, rest)})
				return xaCheckInternalLoop(xaChkPushExprs(alTail(alTail(rest)), nil, rem), allowStash)
			} else {
				return xaCheckInternalLoop(xaChkPushExprs(rest, nil, rem), allowStash)
			}
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if (alTruthy(istop) &&
		(alEqual(hn, "defstruct") ||
			alEqual(hn, "struct") ||
			alEqual(hn, "data") ||
			alEqual(hn, "type"))) {
		_dok := xaChkDeclLoop(xaChkPushList(xaNtDeclArgs(hn, args), nil))
		return xaCheckInternalLoop(rem, allowStash)
	} else if (alTruthy(istop) && alEqual(hn, "export")) {
		return xaCheckInternalLoop(xaChkSymsOrExprs(args, nil, rem), allowStash)
	} else if (alTruthy(istop) && (alEqual(hn, "extern-c") || alEqual(hn, "export-c"))) {
		_dok := xaChkDeclLoop(xaChkPushList(args, nil))
		return xaCheckInternalLoop(rem, allowStash)
	} else if (alTruthy(istop) && alEqual(hn, "module") && pairp(args) && alTruthy(xaProperListP(args))) {
		return xaCheckInternalLoop(
			alCons(alCons(alHead(args), nil), xaChkPushExprs(alTail(args), true, rem)),
			allowStash,
		)
	} else {
		return xaCheckInternalLoop(xaChkPushProperExprs(args, nil, rem), allowStash)
	}
}

// Explicit-stack driver checking all user forms for malformed special forms, duplicate binders, and
// forbidden `__xa_*` ops.
func xaCheckInternalLoop(stk any, allowStash any) any {
	if (stk == nil) {
		return true
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		istop := alTail(top)
		if symbolp(expr) {
			sn := alStr(expr)
			if alTruthy(xaChkBadValSymP(sn)) {
				panic(alCat("Forbidden internal compiler op in user code: ", sn))
			} else {
				return xaCheckInternalLoop(rem, allowStash)
			}
		} else if (pairp(expr) == nil) {
			return xaCheckInternalLoop(rem, allowStash)
		} else {
			hd := alHead(expr)
			if symbolp(hd) {
				return xaChkInternalForm(hd, stringDowncase(alStr(hd)), alTail(expr), istop, rem, allowStash)
			} else {
				return xaCheckInternalLoop(xaChkPushProperExprs(expr, nil, rem), allowStash)
			}
		}
	}
}

// Preflight gate ensuring forms contain no malformed special forms, duplicate binders, or internal ops
// (optionally allowing host stash ops in trusted evaluator builds).
func xaCheckNoInternalOpsOpts(forms any, allowStash any) any {
	return xaCheckInternalLoop(xaChkPushExprs(forms, true, nil), allowStash)
}

// Preflight gate ensuring raw user code contains no malformed special forms, duplicate binders, or internal
// `__xa_*` ops.
func xaCheckNoInternalOps(forms any) any {
	return xaCheckNoInternalOpsOpts(forms, nil)
}

// Zero-alloc spine walker for `xa-chk-int-syms-loop`, walking list tails in place and filtering heads by identity
// and first byte before calling `string-downcase`.
// local
func xaChkIntSymsSpine(xs any, rem any, allowStash any) any {
	if pairp(xs) {
		e := alHead(xs)
		tl := alTail(xs)
		if pairp(e) {
			return xaChkIntSymsLoop(
				alCons(e, func() any { if (tl == nil) { return rem }; return alCons(alCons(0, tl), rem) }()),
				allowStash,
			)
		} else if symbolp(e) {
			sn := alStr(e)
			if alTruthy(xaChkBadValSymP(sn)) {
				panic(alCat("Forbidden internal compiler op in user code: ", sn))
			} else {
				return xaChkIntSymsSpine(tl, rem, allowStash)
			}
		} else {
			return xaChkIntSymsSpine(tl, rem, allowStash)
		}
	} else if symbolp(xs) {
		sn := alStr(xs)
		if alTruthy(xaChkBadValSymP(sn)) {
			panic(alCat("Forbidden internal compiler op in user code: ", sn))
		} else {
			return xaChkIntSymsLoop(rem, allowStash)
		}
	} else {
		return xaChkIntSymsLoop(rem, allowStash)
	}
}

// Lightweight explicit-stack scan rejecting forbidden `__xa_*` symbols without re-running full special-form
// shape checks.
func xaChkIntSymsLoop(stk any, allowStash any) any {
	if (stk == nil) {
		return true
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			sn := alStr(e)
			if alTruthy(xaChkBadValSymP(sn)) {
				panic(alCat("Forbidden internal compiler op in user code: ", sn))
			} else {
				return xaChkIntSymsLoop(rem, allowStash)
			}
		} else if (pairp(e) == nil) {
			return xaChkIntSymsLoop(rem, allowStash)
		} else if alEq(alHead(e), 0) {
			return xaChkIntSymsSpine(alTail(e), rem, allowStash)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit"))) {
				return xaChkIntSymsLoop(rem, allowStash)
			} else if alEq(hd, alSym("quasiquote")) {
				if (pairp(tl) && (alTail(tl) == nil)) {
					return xaChkIntSymsLoop(xaChkPushQqUnqRaw([]any{alCons(alHead(tl), 0)}, rem), allowStash)
				} else {
					return xaChkIntSymsLoop(rem, allowStash)
				}
			} else if symbolp(hd) {
				raw := alStr(hd)
				n := alLen(raw)
				c0 := func() any { if (n > 0) { return alAt(raw, 0) }; return 0 }()
				if (((n >= 5) && (c0 == 95) && (alAt(raw, 1) == 95)) ||
					(((n == 5) || (n == 10)) && ((c0 == 113) || (c0 == 81))) ||
					((n == 6) && ((c0 == 115) || (c0 == 83))) ||
					((n == 9) && ((c0 == 100) || (c0 == 68)))) {
					hn := stringDowncase(raw)
					if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
						return xaChkIntSymsLoop(rem, allowStash)
					} else if alEqual(hn, "quasiquote") {
						if (pairp(tl) && (alTail(tl) == nil)) {
							return xaChkIntSymsLoop(xaChkPushQqUnqRaw([]any{alCons(alHead(tl), 0)}, rem), allowStash)
						} else {
							return xaChkIntSymsLoop(rem, allowStash)
						}
					} else if alTruthy(xaChkBadOpHeadOpts(hn, allowStash)) {
						panic(alCat("Forbidden internal compiler op in user code: ", alStr(hd)))
					} else {
						return xaChkIntSymsSpine(xaNtDeclArgs(hn, tl), rem, allowStash)
					}
				} else {
					return xaChkIntSymsSpine(tl, rem, allowStash)
				}
			} else {
				return xaChkIntSymsSpine(e, rem, allowStash)
			}
		}
	}
}

// Post-module/macro guard ensuring expanded code introduces no forbidden `__xa_*` references
// (optionally allowing host stash ops in trusted evaluator builds).
func xaCheckNoInternalSymsOnlyOpts(forms any, allowStash any) any {
	return xaChkIntSymsLoop(xaChkPushList(forms, nil), allowStash)
}

// Post-module/macro guard ensuring expanded code introduces no forbidden user-facing `__xa_*` symbol references.
func xaCheckNoInternalSymsOnly(forms any) any {
	return xaCheckNoInternalSymsOnlyOpts(forms, nil)
}

// Recognizes reserved `xa-std-*`, `xa-pvec-*`, and `__xa_*` internal names that sandboxed code may not redefine.
func xaSbStdOrIntNameP(s any) any {
	low := stringDowncase(s)
	return (((alLen(low) >= 7) && alEqual(alSub(low, 0, 7), "xa-std-")) ||
		((alLen(low) >= 8) && alEqual(alSub(low, 0, 8), "xa-pvec-")) ||
		((alLen(low) >= 5) && alEqual(alSub(low, 0, 5), "__xa_")))
}

// Sandbox preflight rejecting top-level definitions that attempt to shadow `xa-std-*` or `__xa_*` names.
func xaSbCheckNoStdRedef(forms any) any {
	if (forms == nil) {
		return true
	} else {
		f0 := alHead(forms)
		f := func() any { if (pairp(f0) && alEqual(alHead(f0), alSym("__xa_mod_top")) && pairp(alTail(alTail(f0)))) { return nth(2, f0) }; return f0 }()
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defvar")) {
				nm := func() any { if pairp(alTail(f)) { return xaDefHdrName(nth(1, f)) }; return nil }()
				if ((!(nm == nil)) && alTruthy(xaSbStdOrIntNameP(alStr(nm)))) {
					panic("Sandbox forbids redefining stdlib/internal functions")
				} else {
					return xaSbCheckNoStdRedef(alTail(forms))
				}
			} else {
				return xaSbCheckNoStdRedef(alTail(forms))
			}
		} else {
			return xaSbCheckNoStdRedef(alTail(forms))
		}
	}
}

// Verifies a list is proper and bounded by `lim` elements under sandbox AST resource limits.
func xaSbCheckProperList(xs any, lim any) any {
	if (xs == nil) {
		return true
	} else if (lim <= 0) {
		panic("Sandbox quoted literal too large")
	} else if pairp(xs) {
		return xaSbCheckProperList(alTail(xs), (lim - 1))
	} else {
		panic("Sandbox improper list in code position")
	}
}

// Explicit-stack quota checker bounding quoted-datum size (<=4096 conses) and nesting depth (<=128) in sandbox mode.
func xaSbCheckQuotedLoop(qstk any, qcnt any) any {
	if (qcnt > 4096) {
		panic("Sandbox quoted literal too large")
	} else if (qstk == nil) {
		return qcnt
	} else {
		top := alHead(qstk)
		rem := alTail(qstk)
		val := alHead(top)
		d := alTail(top)
		if (d > 128) {
			panic("Sandbox AST depth limit exceeded")
		} else if pairp(val) {
			s1 := alCons(alCons(alTail(val), d), rem)
			return xaSbCheckQuotedLoop(alCons(alCons(alHead(val), (d + 1)), s1), (qcnt + 1))
		} else {
			return xaSbCheckQuotedLoop(rem, qcnt)
		}
	}
}

// Validates a quoted literal against sandbox depth/size caps and charges its nodes to the 32,768 total AST budget.
func xaSbCheckQuoted(datum any, depth any, nodes any) any {
	qcnt := xaSbCheckQuotedLoop([]any{alCons(datum, depth)}, 0)
	nn := (nodes + (qcnt + 1))
	if (nn > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else {
		return nn
	}
}

// Walks a quasiquoted `__xa_vec_lit` element list under sandbox quotas, queueing depth-0 `,@` splices as code
// and other elements individually without treating tail sublists as dotted unquote/quasiquote forms.
func xaSbCheckQqVec(xs any, d any, qqd any, qstk any, astk any, nodes any, qcnt any) any {
	if (qcnt > 4096) {
		panic("Sandbox quoted literal too large")
	} else if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (xs == nil) {
		return xaSbCheckQqLoop(qstk, astk, nodes, qcnt)
	} else if (pairp(xs) == nil) {
		panic("Malformed vector literal")
	} else {
		el := alHead(xs)
		rest := alTail(xs)
		if (alEqual(qqd, 0) &&
			pairp(el) &&
			symbolp(alHead(el)) &&
			alEqual(stringDowncase(alStr(alHead(el))), "unquote-splicing")) {
			if (xaQqOneArgP(alTail(el)) == nil) {
				panic("Sandbox improper list in code position")
			} else {
				return xaSbCheckQqVec(
					rest,
					d,
					qqd,
					qstk,
					alCons(alCons(nth(1, el), (d + 1)), astk),
					(nodes + 2),
					(qcnt + 1),
				)
			}
		} else {
			return xaSbCheckQqVec(
				rest,
				d,
				qqd,
				alCons([]any{el, (d + 1), qqd}, qstk),
				astk,
				(nodes + 1),
				(qcnt + 1),
			)
		}
	}
}

// Sandbox AST quota validator for `quasiquote` templates that bounds literal nodes while queueing depth-0 unquotes.
func xaSbCheckQqLoop(qstk any, astk any, nodes any, qcnt any) any {
	if (qcnt > 4096) {
		panic("Sandbox quoted literal too large")
	} else if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (qstk == nil) {
		return alCons(astk, nodes)
	} else {
		top := alHead(qstk)
		rem := alTail(qstk)
		val := nth(0, top)
		d := nth(1, top)
		qqd := nth(2, top)
		if (d > 128) {
			panic("Sandbox AST depth limit exceeded")
		} else if (pairp(val) == nil) {
			return xaSbCheckQqLoop(rem, astk, (nodes + 1), qcnt)
		} else {
			hd := alHead(val)
			tl := alTail(val)
			if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
				return xaSbCheckQqVec(tl, d, qqd, rem, astk, (nodes + 1), (qcnt + 1))
			} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "unquote")) {
				if (xaQqOneArgP(tl) == nil) {
					panic("Sandbox improper list in code position")
				} else if alEqual(qqd, 0) {
					return xaSbCheckQqLoop(rem, alCons(alCons(alHead(tl), (d + 1)), astk), (nodes + 2), qcnt)
				} else {
					return xaSbCheckQqLoop(
						alCons([]any{alHead(tl), (d + 1), (qqd - 1)}, rem),
						astk,
						(nodes + 1),
						(qcnt + 1),
					)
				}
			} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) {
				if (xaQqOneArgP(tl) == nil) {
					panic("Sandbox improper list in code position")
				} else if alEqual(qqd, 0) {
					panic("unquote-splicing (,@) only valid inside list quasiquote")
				} else {
					return xaSbCheckQqLoop(
						alCons([]any{alHead(tl), (d + 1), (qqd - 1)}, rem),
						astk,
						(nodes + 1),
						(qcnt + 1),
					)
				}
			} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "quasiquote")) {
				if (xaQqOneArgP(tl) == nil) {
					panic("Sandbox improper list in code position")
				} else {
					return xaSbCheckQqLoop(
						alCons([]any{alHead(tl), (d + 1), (qqd + 1)}, rem),
						astk,
						(nodes + 1),
						(qcnt + 1),
					)
				}
			} else if (alEqual(qqd, 0) &&
				pairp(hd) &&
				symbolp(alHead(hd)) &&
				alEqual(stringDowncase(alStr(alHead(hd))), "unquote-splicing")) {
				if (xaQqOneArgP(alTail(hd)) == nil) {
					panic("Sandbox improper list in code position")
				} else {
					return xaSbCheckQqLoop(
						alCons([]any{tl, d, 0}, rem),
						alCons(alCons(nth(1, hd), (d + 1)), astk),
						(nodes + 2),
						(qcnt + 1),
					)
				}
			} else {
				s1 := alCons([]any{tl, d, qqd}, rem)
				return xaSbCheckQqLoop(alCons([]any{hd, (d + 1), qqd}, s1), astk, (nodes + 1), (qcnt + 1))
			}
		}
	}
}

// Pushes a proper list's elements onto the sandbox AST check stack while enforcing the 32,768-node budget.
func xaSbPushListChecked(xs any, depth any, stk any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (xs == nil) {
		return alCons(stk, nodes)
	} else if (pairp(xs) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		return xaSbPushListChecked(alTail(xs), depth, alCons(alCons(alHead(xs), depth), stk), (nodes + 1))
	}
}

// Validates type/struct declaration subtrees against sandbox proper-list, depth (<=128), and total node limits.
func xaSbCheckDeclLoop(dstk any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (dstk == nil) {
		return nodes
	} else {
		top := alHead(dstk)
		rem := alTail(dstk)
		node := alHead(top)
		d := alTail(top)
		if (d > 128) {
			panic("Sandbox AST depth limit exceeded")
		} else if (pairp(node) == nil) {
			return xaSbCheckDeclLoop(rem, (nodes + 1))
		} else {
			pr := xaSbPushListChecked(node, (d + 1), rem, (nodes + 1))
			return xaSbCheckDeclLoop(alHead(pr), alTail(pr))
		}
	}
}

// Validates `let`/`let*` bindings and optional type annotations under sandbox AST depth and node caps.
func xaSbCheckLetBnds(bnds any, depth any, stk any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (bnds == nil) {
		return alCons(stk, nodes)
	} else if (pairp(bnds) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (pairp(alTail(b)) == nil) || (!(alTail(alTail(b)) == nil))) {
			panic("Sandbox improper list in code position")
		} else {
			lhs := alHead(b)
			rhs := nth(1, b)
			if symbolp(lhs) {
				return xaSbCheckLetBnds(alTail(bnds), depth, alCons(alCons(rhs, (depth + 2)), stk), (nodes + 2))
			} else if (pairp(lhs) && symbolp(alHead(lhs)) && pairp(alTail(lhs)) && (alTail(alTail(lhs)) == nil)) {
				nn := xaSbCheckDeclLoop([]any{alCons(nth(1, lhs), (depth + 2))}, (nodes + 2))
				return xaSbCheckLetBnds(alTail(bnds), depth, alCons(alCons(rhs, (depth + 2)), stk), nn)
			} else {
				panic("Sandbox improper list in code position")
			}
		}
	}
}

// Validates `cond` clause shapes and charges their subexpressions to the sandbox AST node budget.
func xaSbCheckCondCls(cls any, depth any, stk any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (cls == nil) {
		return alCons(stk, nodes)
	} else if (pairp(cls) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			pr := xaSbPushListChecked(cl, (depth + 2), stk, (nodes + 1))
			return xaSbCheckCondCls(alTail(cls), depth, alHead(pr), alTail(pr))
		}
	}
}

// Validates `case` key datums as quoted literals and queues clause bodies under sandbox AST caps.
func xaSbCheckCaseCls(cls any, depth any, stk any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (cls == nil) {
		return alCons(stk, nodes)
	} else if (pairp(cls) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			nn := xaSbCheckQuoted(alHead(cl), (depth + 2), (nodes + 1))
			pr := xaSbPushListChecked(alTail(cl), (depth + 2), stk, nn)
			return xaSbCheckCaseCls(alTail(cls), depth, alHead(pr), alTail(pr))
		}
	}
}

// Pushes pattern constructor arguments onto the sandbox pattern-complexity stack while counting `or` arity.
func xaSbPushPatArgs(xs any, depth any, ordepth any, pstk any, nodes any, arms any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (xs == nil) {
		return []any{pstk, nodes, arms}
	} else if (pairp(xs) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		return xaSbPushPatArgs(
			alTail(xs),
			depth,
			ordepth,
			alCons([]any{alHead(xs), depth, ordepth}, pstk),
			(nodes + 1),
			(arms + 1),
		)
	}
}

// Enforces sandbox limits on match patterns: depth <=128, `or` arity <=16, `or` nesting <=4, and Cartesian
// product <=64.
func xaSbCheckPatLoop(pstk any, nodes any, orprod any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (pstk == nil) {
		return alCons(nodes, orprod)
	} else {
		top := alHead(pstk)
		rem := alTail(pstk)
		pat := nth(0, top)
		d := nth(1, top)
		od := nth(2, top)
		if (d > 128) {
			panic("Sandbox AST depth limit exceeded")
		} else if (pairp(pat) == nil) {
			return xaSbCheckPatLoop(rem, (nodes + 1), orprod)
		} else {
			hd := alHead(pat)
			if symbolp(hd) {
				hn := stringDowncase(alStr(hd))
				if alEqual(hn, "quote") {
					if ((pairp(alTail(pat)) == nil) || (!(alTail(alTail(pat)) == nil))) {
						panic("Sandbox improper list in code position")
					} else {
						nn := xaSbCheckQuoted(nth(1, pat), (d + 1), (nodes + 1))
						return xaSbCheckPatLoop(rem, nn, orprod)
					}
				} else if alEqual(hn, "__xa_vec_lit") {
					_ok := xaSbCheckProperList(alTail(pat), 4096)
					nn := xaSbCheckQuoted(alTail(pat), (d + 1), (nodes + 1))
					return xaSbCheckPatLoop(rem, nn, orprod)
				} else if alEqual(hn, "or") {
					nod := (od + 1)
					pr := xaSbPushPatArgs(alTail(pat), (d + 1), nod, rem, (nodes + 1), 0)
					arms := nth(2, pr)
					mult := func() any { if (arms > 1) { return arms }; return 1 }()
					nprod := (orprod * mult)
					if ((arms > 16) || (nod > 4) || (nprod > 64)) {
						panic("Sandbox match complexity limit exceeded: pattern or-expansion limit exceeded")
					} else {
						return xaSbCheckPatLoop(alHead(pr), nth(1, pr), nprod)
					}
				} else {
					pr := xaSbPushPatArgs(alTail(pat), (d + 1), od, rem, (nodes + 1), 0)
					return xaSbCheckPatLoop(alHead(pr), nth(1, pr), orprod)
				}
			} else {
				pr := xaSbPushPatArgs(pat, (d + 1), od, rem, (nodes + 1), 0)
				return xaSbCheckPatLoop(alHead(pr), nth(1, pr), orprod)
			}
		}
	}
}

// Validates all `match` clauses under sandbox pattern-expansion (total product <=256) and AST node caps.
func xaSbCheckMatchCls(cls any, depth any, stk any, nodes any, ormult any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (cls == nil) {
		return []any{stk, nodes, ormult}
	} else if (pairp(cls) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			ppr := xaSbCheckPatLoop([]any{[]any{alHead(cl), (depth + 2), 0}}, (nodes + 1), 1)
			nn := alHead(ppr)
			nm := func() any { if (alTail(ppr) > 1) { return (ormult + alTail(ppr)) }; return ormult }()
			if (nm > 256) {
				panic("Sandbox match complexity limit exceeded")
			} else {
				pr := xaSbPushListChecked(alTail(cl), (depth + 2), stk, nn)
				return xaSbCheckMatchCls(alTail(cls), depth, alHead(pr), alTail(pr), nm)
			}
		}
	}
}

// Validates `recv-match` patterns, `:when` guards, bodies, and `:after` arms under sandbox complexity limits.
func xaSbCheckRecvCls(cls any, depth any, stk any, nodes any, ormult any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (cls == nil) {
		return []any{stk, nodes, ormult}
	} else if (pairp(cls) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			pat := alHead(cl)
			if (pairp(pat) && symbolp(alHead(pat)) && alEqual(stringDowncase(alStr(alHead(pat))), ":after")) {
				pr1 := xaSbPushListChecked(alTail(pat), (depth + 2), stk, (nodes + 1))
				pr2 := xaSbPushListChecked(alTail(cl), (depth + 2), alHead(pr1), alTail(pr1))
				return xaSbCheckRecvCls(alTail(cls), depth, alHead(pr2), alTail(pr2), ormult)
			} else {
				ppr := xaSbCheckPatLoop([]any{[]any{pat, (depth + 2), 0}}, (nodes + 1), 1)
				nn := alHead(ppr)
				nm := func() any { if (alTail(ppr) > 1) { return (ormult + alTail(ppr)) }; return ormult }()
				if (nm > 256) {
					panic("Sandbox match complexity limit exceeded")
				} else {
					rest := alTail(cl)
					exprs := func() any { if (pairp(rest) && symbolp(alHead(rest)) && alEqual(stringDowncase(alStr(alHead(rest))), ":when")) { return alTail(rest) }; return rest }()
					pr := xaSbPushListChecked(exprs, (depth + 2), stk, nn)
					return xaSbCheckRecvCls(alTail(cls), depth, alHead(pr), alTail(pr), nm)
				}
			}
		}
	}
}

// Validates typed `lambda`/`bind`/`mv-let` binders (bare symbols or 2-element `(sym Type)` pairs) under sandbox AST limits.
func xaSbCheckLamParams(ps any, depth any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (ps == nil) {
		return nodes
	} else if (pairp(ps) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		p := alHead(ps)
		if symbolp(p) {
			return xaSbCheckLamParams(alTail(ps), depth, (nodes + 1))
		} else if (pairp(p) && symbolp(alHead(p)) && pairp(alTail(p)) && (alTail(alTail(p)) == nil)) {
			nn := xaSbCheckDeclLoop([]any{alCons(nth(1, p), (depth + 2))}, (nodes + 1))
			return xaSbCheckLamParams(alTail(ps), depth, nn)
		} else {
			panic("Sandbox improper list in code position")
		}
	}
}

// Validates typed `defun` parameters (including optional type expressions and refinement predicates) under
// sandbox caps.
func xaSbCheckTypedParams(ps any, depth any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (ps == nil) {
		return nodes
	} else if (pairp(ps) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		p := alHead(ps)
		if symbolp(p) {
			return xaSbCheckTypedParams(alTail(ps), depth, (nodes + 1))
		} else if (pairp(p) && symbolp(alHead(p)) && pairp(alTail(p))) {
			if (alTail(alTail(p)) == nil) {
				nn := xaSbCheckDeclLoop([]any{alCons(nth(1, p), (depth + 2))}, (nodes + 1))
				return xaSbCheckTypedParams(alTail(ps), depth, nn)
			} else if (alTail(alTail(alTail(p))) == nil) {
				nn := xaSbCheckDeclLoop([]any{alCons(nth(1, p), (depth + 2))}, (nodes + 1))
				nn2 := xaSbAstLoop([]any{alCons(nth(2, p), (depth + 2))}, nn, 0)
				return xaSbCheckTypedParams(alTail(ps), depth, nn2)
			} else {
				panic("Sandbox improper list in code position")
			}
		} else {
			panic("Sandbox improper list in code position")
		}
	}
}

// Ensures sandboxed `data` declarations do not define ADT variants shadowing `xa-std-*` or `__xa_*` names.
func xaSbCheckDataVars(vs any) any {
	if (vs == nil) {
		return true
	} else if (pairp(vs) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		v := alHead(vs)
		vn := func() any {
			if symbolp(v) {
				return alStr(v)
			} else if (pairp(v) && symbolp(alHead(v))) {
				return alStr(alHead(v))
			} else {
				return ""
			}
		}()
		if ((alLen(vn) > 0) && alTruthy(xaSbStdOrIntNameP(vn))) {
			panic("Sandbox forbids redefining stdlib/internal functions")
		} else {
			return xaSbCheckDataVars(alTail(vs))
		}
	}
}

// Per-special-form sandbox AST validator checking proper-list shapes, stdlib redefinition bans, and complexity caps.
func xaSbAstForm(hd any, hn any, args any, depth any, rem any, nodes any, ormult any) any {
	if alEqual(hn, "quote") {
		if ((pairp(args) == nil) || (!(alTail(args) == nil))) {
			panic("Sandbox improper list in code position")
		} else {
			nn := xaSbCheckQuoted(alHead(args), (depth + 1), nodes)
			return xaSbAstLoop(rem, nn, ormult)
		}
	} else if alEqual(hn, "quasiquote") {
		if ((pairp(args) == nil) || (!(alTail(args) == nil))) {
			panic("Sandbox improper list in code position")
		} else {
			qpr := xaSbCheckQqLoop([]any{[]any{alHead(args), (depth + 1), 0}}, rem, (nodes + 1), 0)
			return xaSbAstLoop(alHead(qpr), alTail(qpr), ormult)
		}
	} else if alEqual(hn, "__xa_vec_lit") {
		_ok := xaSbCheckProperList(args, 4096)
		nn := xaSbCheckQuoted(args, (depth + 1), nodes)
		return xaSbAstLoop(rem, nn, ormult)
	} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
		if (pairp(args) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			bpr := xaSbCheckLetBnds(alHead(args), depth, rem, nodes)
			pr := xaSbPushListChecked(alTail(args), (depth + 1), alHead(bpr), alTail(bpr))
			return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
		}
	} else if alEqual(hn, "cond") {
		pr := xaSbCheckCondCls(args, depth, rem, nodes)
		return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
	} else if alEqual(hn, "case") {
		if (pairp(args) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			cpr := xaSbCheckCaseCls(
				alTail(args),
				depth,
				alCons(alCons(alHead(args), (depth + 1)), rem),
				(nodes + 1),
			)
			return xaSbAstLoop(alHead(cpr), alTail(cpr), ormult)
		}
	} else if alEqual(hn, "match") {
		if (pairp(args) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			mpr := xaSbCheckMatchCls(
				alTail(args),
				depth,
				alCons(alCons(alHead(args), (depth + 1)), rem),
				(nodes + 1),
				ormult,
			)
			return xaSbAstLoop(nth(0, mpr), nth(1, mpr), nth(2, mpr))
		}
	} else if alEqual(hn, "recv-match") {
		rpr := xaSbCheckRecvCls(args, depth, rem, (nodes + 1), ormult)
		return xaSbAstLoop(nth(0, rpr), nth(1, rpr), nth(2, rpr))
	} else if alEqual(hn, "lambda") {
		if (pairp(args) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			nn := xaSbCheckLamParams(alHead(args), depth, nodes)
			lh := xaParseLambdaHdr(args)
			rn := func() any { if alTruthy(nth(2, lh)) { return xaSbCheckDeclLoop([]any{alCons(nth(3, lh), (depth + 1))}, nn) }; return nn }()
			pr := xaSbPushListChecked(nth(4, lh), (depth + 1), rem, rn)
			return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
		}
	} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
		if (pairp(args) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			nn := xaSbCheckLamParams(alHead(args), depth, nodes)
			pr := xaSbPushListChecked(alTail(args), (depth + 1), rem, nn)
			return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
		}
	} else if (alEqual(hn, "defun") ||
		alEqual(hn, "def") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local")) {
		fn0 := func() any { if pairp(args) { return xaDefHdrName(alHead(args)) }; return nil }()
		if ((pairp(args) == nil) || (fn0 == nil) || (pairp(alTail(args)) == nil)) {
			panic("Sandbox improper list in code position")
		} else if alTruthy(xaSbStdOrIntNameP(alStr(fn0))) {
			panic("Sandbox forbids redefining stdlib/internal functions")
		} else {
			hn0 := func() any { if pairp(alHead(args)) { return xaSbCheckDeclLoop([]any{alCons(alHead(args), (depth + 1))}, (nodes + 1)) }; return (nodes + 1) }()
			pn := xaSbCheckTypedParams(nth(1, args), depth, hn0)
			rest := alTail(alTail(args))
			if alTruthy(xaDefunHasRetP(rest)) {
				rn := xaSbCheckDeclLoop([]any{alCons(nth(1, rest), (depth + 1))}, pn)
				pr := xaSbPushListChecked(alTail(alTail(rest)), (depth + 1), rem, rn)
				return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
			} else {
				pr := xaSbPushListChecked(rest, (depth + 1), rem, pn)
				return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
			}
		}
	} else if alEqual(hn, "defvar") {
		if ((pairp(args) == nil) || (symbolp(alHead(args)) == nil)) {
			panic("Sandbox improper list in code position")
		} else if alTruthy(xaSbStdOrIntNameP(alStr(alHead(args)))) {
			panic("Sandbox forbids redefining stdlib/internal functions")
		} else {
			pr := xaSbPushListChecked(alTail(args), (depth + 1), rem, (nodes + 1))
			return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
		}
	} else if (alEqual(hn, "defstruct") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "type")) {
		if ((pairp(args) == nil) ||
			((symbolp(alHead(args)) == nil) && (!(pairp(alHead(args)) && symbolp(alHead(alHead(args))))))) {
			panic("Sandbox improper list in code position")
		} else {
			tn0 := func() any { if symbolp(alHead(args)) { return alHead(args) }; return alHead(alHead(args)) }()
			if alTruthy(xaSbStdOrIntNameP(alStr(tn0))) {
				panic("Sandbox forbids redefining stdlib/internal functions")
			} else {
				_dok := func() any { if alEqual(hn, "data") { return xaSbCheckDataVars(alTail(args)) }; return true }()
				dpr := xaSbPushListChecked(
					func() any { if pairp(alHead(args)) { return args }; return alTail(args) }(),
					(depth + 1),
					nil,
					(nodes + 1),
				)
				nn := xaSbCheckDeclLoop(alHead(dpr), alTail(dpr))
				return xaSbAstLoop(rem, nn, ormult)
			}
		}
	} else {
		pr := xaSbPushListChecked(args, (depth + 1), rem, nodes)
		return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
	}
}

// Explicit-stack sandbox AST validation driver enforcing max depth (128), max nodes (32,768), and match expansion caps.
func xaSbAstLoop(stk any, nodes any, ormult any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (stk == nil) {
		return nodes
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		node := alHead(top)
		depth := alTail(top)
		if (depth > 128) {
			panic("Sandbox AST depth limit exceeded")
		} else if (pairp(node) == nil) {
			return xaSbAstLoop(rem, nodes, ormult)
		} else {
			hd := alHead(node)
			if symbolp(hd) {
				return xaSbAstForm(hd, stringDowncase(alStr(hd)), alTail(node), depth, rem, nodes, ormult)
			} else {
				pr := xaSbPushListChecked(node, (depth + 1), rem, nodes)
				return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
			}
		}
	}
}

// Entry point validating raw user forms against all sandbox AST resource and redefinition invariants.
func xaSbValidateAst(forms any) any {
	init := xaSbPushListChecked(forms, 0, nil, 0)
	return xaSbAstLoop(alHead(init), alTail(init), 0)
}

// Pushes expressions tagged with lexical bound-var set and top-level flag onto the `--pure` syntax check stack.
func xaPurePushItems(xs any, bnd any, istop any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaPurePushItems(alTail(xs), bnd, istop, alCons([]any{alHead(xs), bnd, istop}, stk))
	}
}

// Extracts parameter symbol names (from bare or typed specs) to extend lexical scope during `--pure` checking.
func xaPureParamNames(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		sym0 := func() any { if pairp(p) { return alHead(p) }; return p }()
		nacc := func() any { if symbolp(sym0) { return alCons(sym0, acc) }; return acc }()
		return xaPureParamNames(alTail(ps), nacc)
	}
}

// Queues parameter refinement predicates onto the `--pure` syntax check stack under the function's parameter scope.
func xaPurePushParamPreds(ps any, bnd any, stk any) any {
	if (ps == nil) {
		return stk
	} else {
		p := alHead(ps)
		ns := func() any { if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) { return alCons([]any{nth(2, p), bnd, nil}, stk) }; return stk }()
		return xaPurePushParamPreds(alTail(ps), bnd, ns)
	}
}

// Queues `let`/`par-let` initializer RHSs under outer scope and body forms under the extended lexical scope.
func xaPurePushLet(bnds any, bnd any, body any, stk any, acc any) any {
	if (bnds == nil) {
		return xaPurePushItems(body, xaSymSetAddList(acc, bnd), nil, stk)
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			bv := xaMacBndVar(b)
			nacc := func() any { if symbolp(bv) { return alCons(bv, acc) }; return acc }()
			return xaPurePushLet(alTail(bnds), bnd, body, alCons([]any{nth(1, b), bnd, nil}, stk), nacc)
		} else {
			return xaPurePushLet(alTail(bnds), bnd, body, stk, acc)
		}
	}
}

// Queues `let*` initializer RHSs sequentially with incrementally extended lexical scope before checking the body.
func xaPurePushLetstar(bnds any, bnd any, body any, stk any) any {
	if (bnds == nil) {
		return xaPurePushItems(body, bnd, nil, stk)
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			bv := xaMacBndVar(b)
			nbnd := func() any { if symbolp(bv) { return xaAvlPut(alStr(bv), true, bnd) }; return bnd }()
			return xaPurePushLetstar(alTail(bnds), nbnd, body, alCons([]any{nth(1, b), bnd, nil}, stk))
		} else {
			return xaPurePushLetstar(alTail(bnds), bnd, body, stk)
		}
	}
}

// Queues all test and body subforms of `cond` clauses onto the `--pure` syntax check stack.
func xaPurePushCond(cls any, bnd any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		ns := func() any { if pairp(cl) { return xaPurePushItems(cl, bnd, nil, stk) }; return stk }()
		return xaPurePushCond(alTail(cls), bnd, ns)
	}
}

// Queues `case` clause body expressions for `--pure` syntax checking while skipping datum keys.
func xaPurePushCase(cls any, bnd any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		ns := func() any { if pairp(cl) { return xaPurePushItems(alTail(cl), bnd, nil, stk) }; return stk }()
		return xaPurePushCase(alTail(cls), bnd, ns)
	}
}

// Queues `match`/`recv-match` clause guards, bodies, and `:after` timeouts with pattern-bound variables in scope.
func xaPurePushMatch(cls any, bnd any, isrecv any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaPurePushMatch(alTail(cls), bnd, isrecv, stk)
		} else {
			pat := alHead(cl)
			crest := alTail(cl)
			if (alTruthy(isrecv) &&
				pairp(pat) &&
				symbolp(alHead(pat)) &&
				alEqual(stringDowncase(alStr(alHead(pat))), ":after")) {
				s1 := func() any { if pairp(alTail(pat)) { return alCons([]any{nth(1, pat), bnd, nil}, stk) }; return stk }()
				return xaPurePushMatch(alTail(cls), bnd, isrecv, xaPurePushItems(crest, bnd, nil, s1))
			} else {
				pvs := xaMacAvlValsStk([]any{xaMacPatFlatVarsLoop([]any{pat}, nil, nil, nil)}, nil)
				pbnd := xaSymSetAddList(pvs, bnd)
				exprs := func() any {
					if (pairp(crest) &&
						symbolp(alHead(crest)) &&
						alEqual(stringDowncase(alStr(alHead(crest))), ":when")) {
						return alTail(crest)
					} else {
						return crest
					}
				}()
				return xaPurePushMatch(alTail(cls), bnd, isrecv, xaPurePushItems(exprs, pbnd, nil, stk))
			}
		}
	}
}

// Recognizes declarative top-level forms (`import`, `export`, `struct`, `data`, internal metas) skipped by
// `--pure` checking.
func xaPureTopSkipP(hn any) any {
	return (alEqual(hn, "import") ||
		alEqual(hn, "export") ||
		alEqual(hn, "extern-c") ||
		alEqual(hn, "export-c") ||
		alEqual(hn, "defstruct") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "type") ||
		alEqual(hn, "__xa_struct_meta") ||
		alEqual(hn, "__xa_data_meta") ||
		alEqual(hn, "__xa_type_meta") ||
		alEqual(hn, "__xa_newtype_meta") ||
		alEqual(hn, "__xa_mod_priv_meta"))
}

// Explicit-stack `--pure` syntax gate rejecting imperative forms (`defvar`, `setq`, `while`) and typed
// `lambda`/`bind` params.
func xaPureSyntaxLoop(stk any) any {
	if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, it)
		bnd := nth(1, it)
		istop := nth(2, it)
		if (pairp(expr) == nil) {
			return xaPureSyntaxLoop(rem)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaPureSyntaxLoop(xaPurePushItems(expr, bnd, nil, rem))
			} else {
				raw := alStr(hd)
				hn := stringDowncase(raw)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaPureSyntaxLoop(rem)
				} else if alEqual(hn, "quasiquote") {
					if (pairp(args) && (alTail(args) == nil)) {
						return xaPureSyntaxLoop(alCons([]any{xaQqExpandArgs(args), bnd, nil}, rem))
					} else {
						return xaPureSyntaxLoop(rem)
					}
				} else if (alTruthy(istop) && alEqual(hn, "defmacro")) {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
						return xaPureSyntaxLoop(rem)
					} else {
						return xaPureSyntaxLoop(xaPurePushItems(alTail(alTail(args)), bnd, nil, rem))
					}
				} else if (alTruthy(istop) && alEqual(hn, "module")) {
					if (pairp(args) && pairp(alTail(args))) {
						return xaPureSyntaxLoop(xaPurePushItems(alTail(args), bnd, true, rem))
					} else {
						return xaPureSyntaxLoop(rem)
					}
				} else if (alTruthy(istop) && alEqual(hn, "__xa_mod_top")) {
					if (pairp(args) && pairp(alTail(args))) {
						return xaPureSyntaxLoop(alCons([]any{nth(1, args), bnd, true}, rem))
					} else {
						return xaPureSyntaxLoop(rem)
					}
				} else if (alTruthy(istop) && alTruthy(xaPureTopSkipP(hn))) {
					return xaPureSyntaxLoop(rem)
				} else if alEqual(hn, "defvar") {
					panic("Pure error: Alien is strictly pure; defvar is not supported")
				} else if alEqual(hn, "setq") {
					panic("Pure error: Alien is strictly pure; setq is not supported")
				} else if alEqual(hn, "while") {
					panic("Pure error: Alien is strictly pure; while is not supported")
				} else if (alEqual(hn, "defun") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "def") ||
					alEqual(hn, "def-")) {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
						return xaPureSyntaxLoop(rem)
					} else {
						ps := nth(1, args)
						fntps := func() any { if pairp(alHead(args)) { return xaStrListToAvl(nth(2, xaParseFnHdr(alHead(args), "Function error")), nil) }; return nil }()
						nbnd := xaSymSetAddList(xaPureParamNames(ps, nil), bnd)
						sig := xaSplitDefunSig(alTail(alTail(args)))
						s1 := xaPurePushItems(nth(4, sig), nbnd, nil, xaPurePushParamPreds(ps, nbnd, rem))
						sp := func() any { if (alTruthy(alHead(sig)) && pairp(nth(1, sig))) { return xaSplitRetRefinementTp(nth(1, sig), nil, nil, fntps) }; return alCons(nil, nil) }()
						s2 := func() any { if (alTail(sp) == nil) { return s1 }; return alCons([]any{alTail(sp), xaAvlPut("result", true, nbnd), nil}, s1) }()
						return xaPureSyntaxLoop(s2)
					}
				} else if (alEqual(hn, "let") || alEqual(hn, "par-let")) {
					if (pairp(args) == nil) {
						return xaPureSyntaxLoop(rem)
					} else if alTruthy(xaProperListP(alHead(args))) {
						return xaPureSyntaxLoop(xaPurePushLet(alHead(args), bnd, alTail(args), rem, nil))
					} else {
						return xaPureSyntaxLoop(xaPurePushItems(args, bnd, nil, rem))
					}
				} else if alEqual(hn, "let*") {
					if (pairp(args) == nil) {
						return xaPureSyntaxLoop(rem)
					} else {
						return xaPureSyntaxLoop(xaPurePushLetstar(alHead(args), bnd, alTail(args), rem))
					}
				} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaPureSyntaxLoop(rem)
					} else {
						nbnd := xaSymSetAddList(xaPureParamNames(xaPureIdChk(alHead(args)), nil), bnd)
						return xaPureSyntaxLoop(alCons([]any{nth(1, args), bnd, nil}, xaPurePushItems(alTail(alTail(args)), nbnd, nil, rem)))
					}
				} else if alEqual(hn, "lambda") {
					if (pairp(args) == nil) {
						return xaPureSyntaxLoop(rem)
					} else {
						_idok := xaPureIdChk(xaRefLamStripPreds(alHead(args)))
						lh := xaParseLambdaHdr(args)
						_retok := func() any { if (alTruthy(nth(2, lh)) && alTruthy(xaLamRetHasUniqP(nth(3, lh)))) { return func() any { panic("Type error: uniqueness annotation ! is not supported in lambda return type") }() }; return true }()
						nbnd := xaSymSetAddList(nth(1, lh), bnd)
						return xaPureSyntaxLoop(xaPurePushItems(nth(4, lh), nbnd, nil, rem))
					}
				} else if alEqual(hn, "cond") {
					return xaPureSyntaxLoop(xaPurePushCond(args, bnd, rem))
				} else if alEqual(hn, "case") {
					if (pairp(args) == nil) {
						return xaPureSyntaxLoop(rem)
					} else {
						return xaPureSyntaxLoop(alCons([]any{alHead(args), bnd, nil}, xaPurePushCase(alTail(args), bnd, rem)))
					}
				} else if alEqual(hn, "match") {
					if (pairp(args) == nil) {
						return xaPureSyntaxLoop(rem)
					} else {
						return xaPureSyntaxLoop(alCons([]any{alHead(args), bnd, nil}, xaPurePushMatch(alTail(args), bnd, nil, rem)))
					}
				} else if alEqual(hn, "recv-match") {
					return xaPureSyntaxLoop(xaPurePushMatch(args, bnd, true, rem))
				} else {
					return xaPureSyntaxLoop(xaPurePushItems(args, bnd, nil, rem))
				}
			}
		}
	}
}

// Reports whether any binder in a `lambda`/`bind`/`mv-let` binder list carries a `(var Type)` annotation.
func xaPureTypedBinderP(ps any) any {
	if pairp(ps) {
		if pairp(alHead(ps)) {
			return true
		} else {
			return xaPureTypedBinderP(alTail(ps))
		}
	} else {
		return nil
	}
}

// Tail-recursive validator for `lambda`/`bind`/`mv-let` binder lists accepting bare non-nil symbols or 2-elem `(sym Type)` without `!` unique types.
func xaPureIdChkLoop(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		panic("Malformed lambda/bind parameter specification")
	} else {
		p := alHead(ps)
		if (symbolp(p) && ((p == nil) == nil)) {
			return xaPureIdChkLoop(alTail(ps))
		} else if (pairp(p) &&
			alTruthy(xaProperListP(p)) &&
			symbolp(alHead(p)) &&
			((alHead(p) == nil) == nil) &&
			pairp(alTail(p)) &&
			(alTail(alTail(p)) == nil)) {
			if alTruthy(xaTypeIsUniqueP(nth(1, p))) {
				panic("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
			} else {
				_b := xaBorChkLambdaParam(nth(1, p))
				return xaPureIdChkLoop(alTail(ps))
			}
		} else {
			panic("Malformed lambda/bind parameter specification")
		}
	}
}

// Validates `lambda`/`bind`/`mv-let` binder lists, allowing optional 2-elem `(var Type)` annotations while rejecting `!` unique types and malformed binders.
func xaPureIdChk(ps any) any {
	_ok := xaPureIdChkLoop(ps)
	return ps
}

// Post-alias-expansion twin of the `!` check in `xa-pure-id-chk-loop` for `lambda`/`bind`/`mv-let` binders, so a binder
// typed through `(type UV (!vec i64))` is rejected at every optimization level (and on every target) with the same message.
func xaChkBinderUniqLoop(ps any) any {
	if (pairp(ps) == nil) {
		return true
	} else if (pairp(alHead(ps)) &&
		pairp(alTail(alHead(ps))) &&
		alTruthy(xaTypeIsUniqueP(nth(1, alHead(ps))))) {
		panic("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
	} else if (pairp(alHead(ps)) && pairp(alTail(alHead(ps)))) {
		_b := xaBorChkLambdaParam(nth(1, alHead(ps)))
		return xaChkBinderUniqLoop(alTail(ps))
	} else {
		return xaChkBinderUniqLoop(alTail(ps))
	}
}

// Post-alias-expansion check rejecting `(values ...)` annotations on `lambda`/`bind`/`mv-let` binders even under
// `--no-typecheck`.
func xaChkBinderNotValuesLoop(ps any) any {
	if (pairp(ps) == nil) {
		return true
	} else if (pairp(alHead(ps)) && pairp(alTail(alHead(ps)))) {
		_ok := xaChkNotValuesType(nth(1, alHead(ps)))
		return xaChkBinderNotValuesLoop(alTail(ps))
	} else {
		return xaChkBinderNotValuesLoop(alTail(ps))
	}
}

// Post-alias-expansion validation for `lambda` headers: rejects `!` unique parameter or return annotations and
// `(values ...)` parameter annotations uniformly across optimization levels and `--no-typecheck`.
func xaChkLamHdrTypes(lh any) any {
	ps := nth(0, lh)
	_uq := xaChkBinderUniqLoop(ps)
	_nv := xaChkBinderNotValuesLoop(ps)
	if (alTruthy(nth(2, lh)) && alTruthy(xaLamRetHasUniqP(nth(3, lh)))) {
		panic("Type error: uniqueness annotation ! is not supported in lambda/bind")
	} else if alTruthy(nth(2, lh)) {
		return xaBorChkNotHere(nth(3, lh))
	} else {
		return true
	}
}

// Entry point verifying that all user forms obey Alien's pure-functional syntax subset (`--pure`).
func xaCheckPureSyntax(forms any) any {
	return xaPureSyntaxLoop(xaPurePushItems(forms, nil, true, nil))
}

// True when raw AST worklist `stk` contains a vector object or `__xa_vec_lit` symbol (failing closed to sandbox
// so quoted vector literals `'#(1 2)` compile as true vectors rather than lists).
// local
func xaFevHasVeclitP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if vecp(x) {
			return true
		} else if symbolp(x) {
			if alEqual(stringDowncase(alStr(x)), "__xa_vec_lit") {
				return true
			} else {
				return xaFevHasVeclitP(rem)
			}
		} else if pairp(x) {
			return xaFevHasVeclitP(alCons(alHead(x), alCons(alTail(x), rem)))
		} else {
			return xaFevHasVeclitP(rem)
		}
	}
}

// Verify a quasiquote template is structurally valid (and contains no vector literals) before calling `xa-qq-expand-args`.
// local
func xaFevQqOkP(stk any) any {
	if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		d := alTail(it)
		if vecp(e) {
			return nil
		} else if (!pairp(e)) {
			return xaFevQqOkP(rem)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
				return nil
			} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "unquote")) {
				if (pairp(tl) && (alTail(tl) == nil)) {
					if (d == 0) {
						return xaFevQqOkP(rem)
					} else {
						return xaFevQqOkP(alCons(alCons(alHead(tl), alWrap((d - 1))), rem))
					}
				} else {
					return nil
				}
			} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) {
				if (pairp(tl) && (alTail(tl) == nil) && (d > 0)) {
					return xaFevQqOkP(alCons(alCons(alHead(tl), alWrap((d - 1))), rem))
				} else {
					return nil
				}
			} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "quasiquote")) {
				if (pairp(tl) && (alTail(tl) == nil)) {
					return xaFevQqOkP(alCons(alCons(alHead(tl), alWrap((d + 1))), rem))
				} else {
					return nil
				}
			} else if ((d == 0) &&
				pairp(hd) &&
				symbolp(alHead(hd)) &&
				alEqual(stringDowncase(alStr(alHead(hd))), "unquote-splicing")) {
				if (pairp(alTail(hd)) && (alTail(alTail(hd)) == nil)) {
					return xaFevQqOkP(alCons(alCons(tl, 0), rem))
				} else {
					return nil
				}
			} else {
				return xaFevQqOkP(alCons(alCons(hd, d), alCons(alCons(tl, d), rem)))
			}
		}
	}
}

// Lower a `->>` pipeline `(x step1 ...)` into nested calls; returns `(t . lowered)` or `nil` on malformed step.
// local
func xaFevThreadLoop(cur any, steps any) any {
	if (steps == nil) {
		return alCons(true, cur)
	} else {
		st := alHead(steps)
		if (symbolp(st) && (!(st == nil)) && (!(alEq(st, true)))) {
			return xaFevThreadLoop([]any{st, cur}, alTail(steps))
		} else if (pairp(st) && (xaFevPlen(st, 0) >= 1)) {
			return xaFevThreadLoop(xaAppendFast(st, []any{cur}), alTail(steps))
		} else {
			return nil
		}
	}
}

// True when `hn` is a supported direct-host builtin and `argc` matches its exact arity.
// local
func xaFevBiArityOkP(hn any, argc any) any {
	if alTruthy(xaStrIn(hn, "list", "append", "cat", "string-append")) {
		return true
	} else if alTruthy(xaStrIn(
		hn,
		"car",
		"cdr",
		"caar",
		"cadr",
		"cdar",
		"cddr",
		"reverse",
		"null",
		"not",
		"pairp",
		"symbolp",
		"stringp",
		"numberp",
		"f64p",
		"vecp",
		"str",
		"sym",
		"string-to-symbol",
		"string-downcase",
		"len",
		"length",
		"string-length",
		"format-sexp",
		"error",
		"__xam_spl",
		"xa-std-proper-list-p",
	)) {
		return (argc == 1)
	} else if alTruthy(xaStrIn(
		hn,
		"cons",
		"nth",
		"eq",
		"equal",
		"member",
		"assoc",
		"char-code-at",
		"at",
		"byte",
		"fx+",
		"fx-",
		"fx*",
		"fx/",
		"fxmod",
		"fx=",
		"fx<",
		"fx>",
		"fx<=",
		"fx>=",
		"+",
		"-",
		"*",
		"/",
		"mod",
		"=",
		"<",
		">",
		"<=",
		">=",
		"__xam_mg",
		"__xam_len",
		"__xam_drop",
	)) {
		return (argc == 2)
	} else if alTruthy(xaStrIn(hn, "sub", "substring", "string-find", "string-eq-at")) {
		return (argc == 3)
	} else {
		return nil
	}
}

// True when every binding in a `let`/`let*` header is a plain `(sym init)` form (rejecting duplicate binders in `let`).
// local
func xaFevLetBndsOkP(bs any, isStar any, seen any) any {
	if (bs == nil) {
		return true
	} else if (pairp(bs) &&
		pairp(alHead(bs)) &&
		(xaFevPlen(alHead(bs), 0) == 2) &&
		symbolp(alHead(alHead(bs))) &&
		(!(alHead(alHead(bs)) == nil)) &&
		(!(alEq(alHead(alHead(bs)), true)))) {
		bn := stringDowncase(alStr(alHead(alHead(bs))))
		if (alTruthy(xaChkBadBindP(bn, nil)) || ((!alTruthy(isStar)) && alHas(seen, bn))) {
			return nil
		} else {
			return xaFevLetBndsOkP(
				alTail(bs),
				isStar,
				func() any { if alTruthy(isStar) { return seen }; return alPut(seen, bn, true) }(),
			)
		}
	} else {
		return nil
	}
}

// Insert a list of lowercase variable names into lexical scope map `lex`, returning `nil` on duplicates.
// local
func xaFevPutNames(xs any, lex any) any {
	if (xs == nil) {
		return lex
	} else if alHas(lex, alHead(xs)) {
		return nil
	} else {
		return xaFevPutNames(alTail(xs), alPut(lex, alHead(xs), true))
	}
}

// Record one atomic `case` datum key into `seen`, returning `nil` on duplicate or unsupported key so the sandbox handles it.
// local
func xaFevCaseAddAtom(k any, seen any) any {
	if ((k == nil) || pairp(k) || vecp(k)) {
		return nil
	} else if (symbolp(k) || numberp(k) || f64p(k) || stringp(k)) {
		nk := func() any { if symbolp(k) { return alSym(stringDowncase(alStr(k))) }; return k }()
		if alHas(seen, nk) {
			return nil
		} else {
			return alPut(seen, nk, true)
		}
	} else {
		return nil
	}
}

// Record a list of `case` datum keys into `seen`, returning updated `seen` or `nil` on duplicate/malformed key.
// local
func xaFevCaseAddList(ks any, seen any) any {
	if (ks == nil) {
		return seen
	} else if (!pairp(ks)) {
		return nil
	} else {
		s1 := xaFevCaseAddAtom(alHead(ks), seen)
		if (s1 == nil) {
			return nil
		} else {
			return xaFevCaseAddList(alTail(ks), s1)
		}
	}
}

// Validate one `case` clause key spec (atom, proper key list, or last-only `t`/`else`) and update duplicate-key set `seen`.
// local
func xaFevCaseKeyAdd(k any, isLast any, seen any) any {
	if (k == nil) {
		return seen
	} else if (symbolp(k) && (alEq(k, true) || alEqual(stringDowncase(alStr(k)), "else"))) {
		if alTruthy(isLast) {
			return seen
		} else {
			return nil
		}
	} else if pairp(k) {
		return xaFevCaseAddList(k, seen)
	} else {
		return xaFevCaseAddAtom(k, seen)
	}
}

// Pre-pass one expression for the direct host macro evaluator, lowering `quasiquote` and `->>`, checking static lexical
// bindings, shadowed builtin/helper call heads, duplicate `let`/`case` keys, and exact call arities; returns `(t . expr)` or `nil`.
// local
func xaFevPrepEv(e any, lex any, harity any, kstk any) any {
	if ((e == nil) || alEq(e, true) || numberp(e) || f64p(e) || stringp(e)) {
		return xaFevPrepCo(e, harity, kstk)
	} else if symbolp(e) {
		if alHas(lex, stringDowncase(alStr(e))) {
			return xaFevPrepCo(e, harity, kstk)
		} else {
			return nil
		}
	} else if (!pairp(e)) {
		return nil
	} else if ((!symbolp(alHead(e))) || (alHead(e) == nil) || (xaFevPlen(e, 0) < 1)) {
		return nil
	} else {
		hd := alHead(e)
		args := alTail(e)
		hn := stringDowncase(alStr(alHead(e)))
		if alEqual(hn, "quote") {
			if (pairp(args) && (alTail(args) == nil) && (!alTruthy(xaFevHasVeclitP([]any{alHead(args)})))) {
				return xaFevPrepCo(e, harity, kstk)
			} else {
				return nil
			}
		} else if alEqual(hn, "quasiquote") {
			if (pairp(args) && (alTail(args) == nil) && alTruthy(xaFevQqOkP([]any{alCons(alHead(args), 0)}))) {
				return xaFevPrepEv(xaQqExpandArgs(args), lex, harity, kstk)
			} else {
				return nil
			}
		} else if alEqual(hn, "->>") {
			if pairp(args) {
				th := xaFevThreadLoop(alHead(args), alTail(args))
				if (th == nil) {
					return nil
				} else {
					return xaFevPrepEv(alTail(th), lex, harity, kstk)
				}
			} else {
				return nil
			}
		} else if alEqual(hn, "if") {
			n := xaFevPlen(args, 0)
			if ((n == 2) || (n == 3)) {
				return xaFevPrepList(args, lex, harity, alCons([]any{1, hd}, kstk))
			} else {
				return nil
			}
		} else if (alEqual(hn, "and") || alEqual(hn, "or") || alEqual(hn, "progn")) {
			return xaFevPrepList(args, lex, harity, alCons([]any{1, hd}, kstk))
		} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
			isSt := alEqual(hn, "let*")
			if (pairp(args) &&
				pairp(alTail(args)) &&
				alTruthy(xaFevLetBndsOkP(alHead(args), isSt, map[any]any{}))) {
				return xaFevPrepBnds(alHead(args), nil, alTail(args), hd, lex, lex, isSt, harity, kstk)
			} else {
				return nil
			}
		} else if alEqual(hn, "cond") {
			return xaFevPrepCond(args, nil, hd, lex, harity, kstk)
		} else if alEqual(hn, "case") {
			if pairp(args) {
				return xaFevPrepEv(alHead(args), lex, harity, alCons([]any{4, hd, alTail(args), lex}, kstk))
			} else {
				return nil
			}
		} else if alHas(lex, hn) {
			return nil
		} else if alHas(harity, hn) {
			if (xaFevPlen(args, 0) == alGet(harity, hn)) {
				return xaFevPrepList(args, lex, harity, alCons([]any{1, hd}, kstk))
			} else {
				return nil
			}
		} else if alTruthy(xaFevBiArityOkP(hn, xaFevPlen(args, 0))) {
			return xaFevPrepList(args, lex, harity, alCons([]any{1, hd}, kstk))
		} else {
			return nil
		}
	}
}

// Pre-pass a list of argument/body expressions under `lex` onto continuation stack `kstk`.
// local
func xaFevPrepList(xs any, lex any, harity any, kstk any) any {
	if (xs == nil) {
		return xaFevPrepCo(nil, harity, kstk)
	} else {
		return xaFevPrepEv(alHead(xs), lex, harity, alCons([]any{0, nil, alTail(xs), lex}, kstk))
	}
}

// Pre-pass `let`/`let*` binding initializers then body expressions tracking static lexical bindings.
// local
func xaFevPrepBnds(bs any, done any, body any, hd any, olex any, blex any, isSt any, harity any, kstk any) any {
	if (bs == nil) {
		return xaFevPrepList(body, blex, harity, alCons([]any{2, hd, reverse(done)}, kstk))
	} else {
		b := alHead(bs)
		bn := stringDowncase(alStr(alHead(b)))
		ilev := func() any { if alTruthy(isSt) { return blex }; return olex }()
		return xaFevPrepEv(
			nth(1, b),
			ilev,
			harity,
			alCons([]any{3, hd, alHead(b), done, alTail(bs), body, olex, alPut(blex, bn, true), isSt}, kstk),
		)
	}
}

// Pre-pass `cond` clauses validating non-empty clauses and honoring lexical shadowing of `else`.
// local
func xaFevPrepCond(cls any, done any, hd any, lex any, harity any, kstk any) any {
	if (cls == nil) {
		return xaFevPrepCo(alCons(hd, reverse(done)), harity, kstk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) && (xaFevPlen(cl, 0) >= 1)) {
			ct := alHead(cl)
			if (symbolp(ct) && alEqual(stringDowncase(alStr(ct)), "else") && (!(alHas(lex, "else")))) {
				if (alTail(cl) == nil) {
					return nil
				} else {
					return xaFevPrepList(
						alTail(cl),
						lex,
						harity,
						alCons([]any{1, ct}, alCons([]any{5, hd, done, alTail(cls), lex}, kstk)),
					)
				}
			} else {
				return xaFevPrepList(cl, lex, harity, alCons([]any{5, hd, done, alTail(cls), lex}, kstk))
			}
		} else {
			return nil
		}
	}
}

// Pre-pass `case` clauses validating key specs (rejecting duplicates) and pre-passing clause body forms under `lex`.
// local
func xaFevPrepCase(cls any, done any, hd any, scrut any, lex any, harity any, seen any, kstk any) any {
	if (cls == nil) {
		return xaFevPrepCo(alCons(hd, alCons(scrut, reverse(done))), harity, kstk)
	} else {
		cl := alHead(cls)
		rest := alTail(cls)
		if (pairp(cl) && (xaFevPlen(cl, 0) >= 2)) {
			s1 := xaFevCaseKeyAdd(alHead(cl), (rest == nil), seen)
			if (s1 == nil) {
				return nil
			} else {
				return xaFevPrepList(
					alTail(cl),
					lex,
					harity,
					alCons([]any{6, hd, scrut, alHead(cl), done, rest, lex, s1}, kstk),
				)
			}
		} else {
			return nil
		}
	}
}

// Continuation dispatcher for `xa-fev-prep-ev`.
// local
func xaFevPrepCo(val any, harity any, kstk any) any {
	if (kstk == nil) {
		return alCons(true, val)
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		k := alHead(fr)
		if (k == 0) {
			nd := alCons(val, nth(1, fr))
			td := nth(2, fr)
			if (td == nil) {
				return xaFevPrepCo(reverse(nd), harity, rem)
			} else {
				return xaFevPrepEv(alHead(td), nth(3, fr), harity, alCons([]any{0, nd, alTail(td), nth(3, fr)}, rem))
			}
		} else if (k == 1) {
			return xaFevPrepCo(alCons(nth(1, fr), val), harity, rem)
		} else if (k == 2) {
			return xaFevPrepCo(alCons(nth(1, fr), alCons(nth(2, fr), val)), harity, rem)
		} else if (k == 3) {
			return xaFevPrepBnds(
				nth(4, fr),
				alCons([]any{nth(2, fr), val}, nth(3, fr)),
				nth(5, fr),
				nth(1, fr),
				nth(6, fr),
				nth(7, fr),
				nth(8, fr),
				harity,
				rem,
			)
		} else if (k == 4) {
			return xaFevPrepCase(nth(2, fr), nil, nth(1, fr), val, nth(3, fr), harity, map[any]any{}, rem)
		} else if (k == 5) {
			return xaFevPrepCond(nth(3, fr), alCons(val, nth(2, fr)), nth(1, fr), nth(4, fr), harity, rem)
		} else {
			return xaFevPrepCase(
				nth(5, fr),
				alCons(alCons(nth(3, fr), val), nth(4, fr)),
				nth(1, fr),
				nth(2, fr),
				nth(6, fr),
				harity,
				nth(7, fr),
				rem,
			)
		}
	}
}

// Normalize a simple scalar/list type annotation (`i64`, `str`, `bool`, `sym`, `any`, `list`) to a tag, else `nil`.
// local
func xaFevScalarTy(rawt any) any {
	if (symbolp(rawt) && (!(rawt == nil))) {
		s := stringDowncase(alStr(rawt))
		if (alEqual(s, "i64") ||
			alEqual(s, "str") ||
			alEqual(s, "bool") ||
			alEqual(s, "sym") ||
			alEqual(s, "any") ||
			alEqual(s, "list")) {
			return s
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Parse helper parameter specs (bare symbols or 2-elem `(sym ScalarType)`) into `(names . tys)`, else `nil`.
// local
func xaFevParseHparams(ps any, nacc any, tacc any) any {
	if (ps == nil) {
		return alCons(reverse(nacc), reverse(tacc))
	} else if (!pairp(ps)) {
		return nil
	} else {
		p := alHead(ps)
		if (symbolp(p) &&
			(!(p == nil)) &&
			(!(alEq(p, true))) &&
			(!(alEqual(stringDowncase(alStr(p)), "&rest")))) {
			bn := stringDowncase(alStr(p))
			if alTruthy(xaChkBadBindP(bn, nil)) {
				return nil
			} else {
				return xaFevParseHparams(alTail(ps), alCons(bn, nacc), alCons(nil, tacc))
			}
		} else if (pairp(p) &&
			(xaFevPlen(p, 0) == 2) &&
			symbolp(alHead(p)) &&
			(!(alHead(p) == nil)) &&
			(!(alEq(alHead(p), true)))) {
			bn := stringDowncase(alStr(alHead(p)))
			ty := xaFevScalarTy(nth(1, p))
			if ((ty == nil) || alTruthy(xaChkBadBindP(bn, nil))) {
				return nil
			} else {
				return xaFevParseHparams(alTail(ps), alCons(bn, nacc), alCons(ty, tacc))
			}
		} else {
			return nil
		}
	}
}

// True when helper form head `hhd` is a type/data/struct declaration ignored unless its ops are actually called.
// local
func xaFevTypeDeclP(hhd any) any {
	return (alEqual(hhd, "struct") ||
		alEqual(hhd, "defstruct") ||
		alEqual(hhd, "data") ||
		alEqual(hhd, "type"))
}

// Collect eligible helper names and exact arities into `harity`, recording struct/data generated ops as `-1`
// (so any call fails closed to sandbox) and returning `nil` on duplicate or malformed helpers.
// local
func xaFevCollectHnames(helpers any, harity any) any {
	if ((helpers == nil) || (harity == nil)) {
		return harity
	} else {
		hf := alHead(helpers)
		if (pairp(hf) && symbolp(alHead(hf))) {
			hhd := stringDowncase(alStr(alHead(hf)))
			if alTruthy(xaFevTypeDeclP(hhd)) {
				return xaFevCollectHnames(alTail(helpers), xaUmacFevAddTdecl(hhd, hf, harity))
			} else if ((xaFevPlen(hf, 0) >= 4) &&
				symbolp(nth(1, hf)) &&
				(!(nth(1, hf) == nil)) &&
				(alEqual(hhd, "def") ||
					alEqual(hhd, "defun") ||
					alEqual(hhd, "def-") ||
					alEqual(hhd, "defun-local"))) {
				hnm := stringDowncase(alStr(nth(1, hf)))
				np := xaFevPlen(nth(2, hf), 0)
				if ((np < 0) || alHas(harity, hnm)) {
					return nil
				} else {
					return xaFevCollectHnames(alTail(helpers), alPut(harity, hnm, np))
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// True when any helper parameter type list contains an explicit non-nil type annotation.
// local
func xaFevAnyTyP(tys any) any {
	if (tys == nil) {
		return nil
	} else if (!(alHead(tys) == nil)) {
		return true
	} else {
		return xaFevAnyTyP(alTail(tys))
	}
}

// Index eligible pure helpers into `(fn-map . has-typed-p)`, checking lexical scope, arity, and rejecting vector literals.
// local
func xaFevIndexHelpers(helpers any, harity any, fnMap any, typedP any) any {
	if (helpers == nil) {
		return alCons(fnMap, typedP)
	} else {
		hf := alHead(helpers)
		hhd := stringDowncase(alStr(alHead(hf)))
		if alTruthy(xaFevTypeDeclP(hhd)) {
			return xaFevIndexHelpers(alTail(helpers), harity, fnMap, typedP)
		} else {
			hnm := stringDowncase(alStr(nth(1, hf)))
			pinfo := xaFevParseHparams(nth(2, hf), nil, nil)
			lex0 := func() any { if (pinfo == nil) { return nil }; return xaFevPutNames(alHead(pinfo), map[any]any{}) }()
			sig := xaSplitDefunSig(alTail(alTail(alTail(hf))))
			cs := xaSplitDefunContracts(nth(4, sig), nil, nil, nil)
			rty := func() any { if alTruthy(alHead(sig)) { return xaFevScalarTy(nth(1, sig)) }; return alSym("none") }()
			body := nth(4, sig)
			if ((lex0 == nil) ||
				(rty == nil) ||
				alTruthy(nth(2, sig)) ||
				alTruthy(xaFevHasVeclitP(body)) ||
				(!(nth(0, cs) == nil)) ||
				(!(nth(1, cs) == nil)) ||
				(!(nth(2, cs) == nil)) ||
				(body == nil)) {
				return nil
			} else {
				b0 := func() any { if (alTail(body) == nil) { return alHead(body) }; return alCons(alSym("progn"), body) }()
				bp := xaFevPrepEv(b0, lex0, harity, nil)
				if (bp == nil) {
					return nil
				} else {
					rty1 := func() any { if alEq(rty, alSym("none")) { return nil }; return rty }()
					return xaFevIndexHelpers(
						alTail(helpers),
						harity,
						alPut(fnMap, hnm, []any{alHead(pinfo), alTail(pinfo), rty1, alTail(bp)}),
						alOr(
							typedP,
							func() any {
								return alOr((!(rty1 == nil)), func() any { return xaFevAnyTyP(alTail(pinfo)) })
							},
						),
					)
				}
			}
		}
	}
}

// Lower symbolic names in a `defmacro` fixed parameter list to lowercase strings.
// local
func xaFevSymNames(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaFevSymNames(alTail(xs), alCons(stringDowncase(alStr(alHead(xs))), acc))
	}
}

// Index eligible ready `defmacro` definitions into `mac-map`, rejecting empty macro names and vector literals.
// local
func xaFevIndexMacros(ready any, harity any, macMap any) any {
	if (ready == nil) {
		return macMap
	} else {
		mf := alHead(ready)
		mname := stringDowncase(alStr(nth(1, mf)))
		ps := xaUmacParseParamsLoop(nth(2, mf), nil, nil, mname)
		fixed := xaFevSymNames(alHead(ps), nil)
		rname := func() any { if (alTail(ps) == nil) { return nil }; return stringDowncase(alStr(alTail(ps))) }()
		lex0 := xaFevPutNames(
			fixed,
			func() any { if (rname == nil) { return alPut(map[any]any{}, "__xam_mid", true) }; return alPut(alPut(map[any]any{}, "__xam_mid", true), rname, true) }(),
		)
		rawBody := alTail(alTail(alTail(mf)))
		b0 := func() any { if (alTail(rawBody) == nil) { return alHead(rawBody) }; return alCons(alSym("progn"), rawBody) }()
		b1 := xaUmacRwGsEval(b0, nil, 0, nil)
		bp := func() any { if ((alLen(mname) == 0) || (lex0 == nil) || alTruthy(xaFevHasVeclitP(rawBody))) { return nil }; return xaFevPrepEv(b1, lex0, harity, nil) }()
		if (bp == nil) {
			return nil
		} else {
			return xaFevIndexMacros(
				alTail(ready),
				harity,
				alPut(macMap, mname, []any{fixed, rname, xaFevPlen(fixed, 0), alTail(bp)}),
			)
		}
	}
}

// True when static type `act` is compatible with declared target type `exp` under Alien gradual typing.
// local
func xaFevTyCompatP(act any, exp any) any {
	if ((exp == nil) ||
		alEqual(exp, "any") ||
		alEqual(act, "any") ||
		alEqual(act, "bot") ||
		alEqual(act, exp)) {
		return true
	} else if (alEqual(act, "nil") && (alEqual(exp, "bool") || alEqual(exp, "list"))) {
		return true
	} else if (alEqual(act, "pair") && alEqual(exp, "list")) {
		return true
	} else {
		return nil
	}
}

// Join two branch static types conservatively.
// local
func xaFevTyJoin(t1 any, t2 any) any {
	if alEqual(t1, "bot") {
		return t2
	} else if alEqual(t2, "bot") {
		return t1
	} else if alEqual(t1, t2) {
		return t1
	} else if (alEqual(t1, "unk") || alEqual(t2, "unk")) {
		return "unk"
	} else if ((alEqual(t1, "pair") || alEqual(t1, "list")) && (alEqual(t2, "pair") || alEqual(t2, "list"))) {
		return "list"
	} else if (alEqual(t1, "nil") && (alEqual(t2, "bool") || alEqual(t2, "list"))) {
		return t2
	} else if (alEqual(t2, "nil") && (alEqual(t1, "bool") || alEqual(t1, "list"))) {
		return t1
	} else {
		return "any"
	}
}

// Join a list of branch static types conservatively into `acc`.
// local
func xaFevTyJoinAll(ts any, acc any) any {
	if (ts == nil) {
		return acc
	} else {
		return xaFevTyJoinAll(alTail(ts), xaFevTyJoin(acc, alHead(ts)))
	}
}

// Check every argument type in `atys` against helper parameter types `ptys`.
// local
func xaFevTchkArgsP(atys any, ptys any) any {
	if ((atys == nil) && (ptys == nil)) {
		return true
	} else if ((atys == nil) || (ptys == nil)) {
		return nil
	} else if alTruthy(xaFevTyCompatP(alHead(atys), alHead(ptys))) {
		return xaFevTchkArgsP(alTail(atys), alTail(ptys))
	} else {
		return nil
	}
}

// Check every argument type in `atys` against a uniform expected type `exp`.
// local
func xaFevTchkAllP(atys any, exp any) any {
	if (atys == nil) {
		return true
	} else if alTruthy(xaFevTyCompatP(alHead(atys), exp)) {
		return xaFevTchkAllP(alTail(atys), exp)
	} else {
		return nil
	}
}

// Static type check + result type for builtin `hn` applied to `atys`; returns type string or `nil` on mismatch.
// local
func xaFevBiTchk(hn any, atys any) any {
	if alEqual(hn, "error") {
		return "bot"
	} else if alTruthy(xaStrIn(hn, "cat", "string-append", "string-downcase")) {
		if alTruthy(xaFevTchkAllP(atys, "str")) {
			return "str"
		} else {
			return nil
		}
	} else if alTruthy(xaStrIn(hn, "sub", "substring")) {
		if alTruthy(xaFevTchkArgsP(atys, []any{"str", "i64", "i64"})) {
			return "str"
		} else {
			return nil
		}
	} else if alEqual(hn, "string-find") {
		if alTruthy(xaFevTchkArgsP(atys, []any{"str", "str", "i64"})) {
			return "i64"
		} else {
			return nil
		}
	} else if alEqual(hn, "string-eq-at") {
		if alTruthy(xaFevTchkArgsP(atys, []any{"str", "i64", "str"})) {
			return "bool"
		} else {
			return nil
		}
	} else if alTruthy(xaStrIn(hn, "char-code-at", "byte")) {
		if alTruthy(xaFevTchkArgsP(atys, []any{"str", "i64"})) {
			return "i64"
		} else {
			return nil
		}
	} else if alEqual(hn, "string-length") {
		if alTruthy(xaFevTchkArgsP(atys, []any{"str"})) {
			return "i64"
		} else {
			return nil
		}
	} else if alTruthy(xaStrIn(hn, "len", "length")) {
		return "i64"
	} else if alEqual(hn, "at") {
		if alTruthy(xaFevTyCompatP(nth(1, atys), "i64")) {
			if alEqual(alHead(atys), "str") {
				return "i64"
			} else if alEqual(alHead(atys), "unk") {
				return "unk"
			} else {
				return "any"
			}
		} else {
			return nil
		}
	} else if alTruthy(xaStrIn(hn, "str", "format-sexp")) {
		return "str"
	} else if alTruthy(xaStrIn(hn, "sym", "string-to-symbol")) {
		return "sym"
	} else if alTruthy(xaStrIn(hn, "fx+", "fx-", "fx*", "fx/", "fxmod", "+", "-", "*", "/", "mod")) {
		if alTruthy(xaFevTchkArgsP(atys, []any{"i64", "i64"})) {
			return "i64"
		} else {
			return nil
		}
	} else if alTruthy(xaStrIn(hn, "fx=", "fx<", "fx>", "fx<=", "fx>=", "=", "<", ">", "<=", ">=")) {
		if alTruthy(xaFevTchkArgsP(atys, []any{"i64", "i64"})) {
			return "bool"
		} else {
			return nil
		}
	} else if alTruthy(xaStrIn(
		hn,
		"null",
		"not",
		"pairp",
		"symbolp",
		"stringp",
		"numberp",
		"f64p",
		"vecp",
		"eq",
		"equal",
		"xa-std-proper-list-p",
	)) {
		return "bool"
	} else if alEqual(hn, "nth") {
		if alTruthy(xaFevTyCompatP(alHead(atys), "i64")) {
			return "any"
		} else {
			return nil
		}
	} else if alEqual(hn, "__xam_mg") {
		if alTruthy(xaFevTchkArgsP(atys, []any{"i64", "str"})) {
			return "sym"
		} else {
			return nil
		}
	} else if alEqual(hn, "__xam_len") {
		if alTruthy(xaFevTyCompatP(nth(1, atys), "i64")) {
			return "i64"
		} else {
			return nil
		}
	} else if alEqual(hn, "__xam_drop") {
		if alTruthy(xaFevTyCompatP(alHead(atys), "i64")) {
			return "any"
		} else {
			return nil
		}
	} else if alTruthy(xaStrIn(hn, "list", "reverse")) {
		return "list"
	} else if alEqual(hn, "cons") {
		return "pair"
	} else {
		return "any"
	}
}

// Tail-recursive conservative static type checker over pre-passed expressions (invoked only when typed helpers exist
// so dead-branch call/return mismatches fall back cleanly to the sandbox compiler).
// local
func xaFevTchkEv(e any, tenv any, fnMap any, req any, kstk any) any {
	if (e == nil) {
		return xaFevTchkCo("nil", fnMap, req, kstk)
	} else if alEq(e, true) {
		return xaFevTchkCo("bool", fnMap, req, kstk)
	} else if f64p(e) {
		return xaFevTchkCo("f64", fnMap, req, kstk)
	} else if numberp(e) {
		return xaFevTchkCo(
			func() any {
				d := xaTypIntLitType(e)
				if alEqual(d, 1) {
					return "i64"
				} else if alEqual(d, 0) {
					return "any"
				} else {
					return "int"
				}
			}(),
			fnMap,
			req,
			kstk,
		)
	} else if stringp(e) {
		return xaFevTchkCo("str", fnMap, req, kstk)
	} else if symbolp(e) {
		return xaFevTchkCo(
			func() any {
				v := alGet(tenv, stringDowncase(alStr(e)))
				if (v == nil) {
					return "any"
				} else {
					return v
				}
			}(),
			fnMap,
			req,
			kstk,
		)
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		args := alTail(e)
		if alEqual(hn, "quote") {
			q := alHead(args)
			return xaFevTchkCo(
				func() any {
					if (q == nil) {
						return "nil"
					} else if alEq(q, true) {
						return "bool"
					} else if symbolp(q) {
						return "sym"
					} else if stringp(q) {
						return "str"
					} else if f64p(q) {
						return "f64"
					} else if numberp(q) {
						d := xaTypIntLitType(q)
						if alEqual(d, 1) {
							return "i64"
						} else if alEqual(d, 0) {
							return "any"
						} else {
							return "int"
						}
					} else if pairp(q) {
						return "list"
					} else {
						return "any"
					}
				}(),
				fnMap,
				req,
				kstk,
			)
		} else if alEqual(hn, "if") {
			return xaFevTchkEv(
				alHead(args),
				tenv,
				fnMap,
				nil,
				alCons([]any{
					0,
					nth(1, args),
					func() any { if pairp(alTail(alTail(args))) { return nth(2, args) }; return nil }(),
					tenv,
					req,
				}, kstk),
			)
		} else if alEqual(hn, "progn") {
			return xaFevTchkSeq(args, tenv, fnMap, req, kstk)
		} else if (alEqual(hn, "and") || alEqual(hn, "or")) {
			if (args == nil) {
				return xaFevTchkCo("bool", fnMap, req, kstk)
			} else {
				return xaFevTchkList(args, tenv, fnMap, alCons([]any{7, alEqual(hn, "or"), req}, kstk))
			}
		} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
			bs := alHead(args)
			body := alTail(args)
			if (bs == nil) {
				return xaFevTchkSeq(body, tenv, fnMap, req, kstk)
			} else {
				return xaFevTchkEv(
					nth(1, alHead(bs)),
					tenv,
					fnMap,
					nil,
					alCons([]any{
						2,
						stringDowncase(alStr(alHead(alHead(bs)))),
						alTail(bs),
						body,
						tenv,
						tenv,
						alEqual(hn, "let*"),
						req,
					}, kstk),
				)
			}
		} else if alEqual(hn, "cond") {
			if (args == nil) {
				return xaFevTchkCo("nil", fnMap, req, kstk)
			} else {
				return xaFevTchkCond(args, "bot", nil, tenv, fnMap, req, kstk)
			}
		} else if alEqual(hn, "case") {
			return xaFevTchkEv(alHead(args), tenv, fnMap, nil, alCons([]any{4, alTail(args), tenv, req}, kstk))
		} else if (args == nil) {
			return xaFevTchkCall(hn, nil, fnMap, req, kstk)
		} else {
			return xaFevTchkList(args, tenv, fnMap, alCons([]any{6, hn, req}, kstk))
		}
	}
}

// Type-check a sequence of body expressions, enforcing `req` only on the tail expression.
// local
func xaFevTchkSeq(xs any, tenv any, fnMap any, req any, kstk any) any {
	if (xs == nil) {
		return xaFevTchkCo("nil", fnMap, req, kstk)
	} else if (alTail(xs) == nil) {
		return xaFevTchkEv(alHead(xs), tenv, fnMap, req, kstk)
	} else {
		return xaFevTchkEv(alHead(xs), tenv, fnMap, nil, alCons([]any{8, alTail(xs), tenv, req}, kstk))
	}
}

// Type-check a list of expressions under `tenv`, delivering reversed types to `kstk`.
// local
func xaFevTchkList(xs any, tenv any, fnMap any, kstk any) any {
	if (xs == nil) {
		return xaFevTchkCo(nil, fnMap, nil, kstk)
	} else {
		return xaFevTchkEv(alHead(xs), tenv, fnMap, nil, alCons([]any{5, nil, alTail(xs), tenv}, kstk))
	}
}

// Type-check `cond` clauses, checking each clause body against `req` and accounting for implicit nil fallthrough.
// local
func xaFevTchkCond(cls any, accTy any, hasDef any, tenv any, fnMap any, req any, kstk any) any {
	if (cls == nil) {
		if ((!alTruthy(hasDef)) && (!(req == nil)) && (!(alTruthy(xaFevTyCompatP("nil", req))))) {
			return nil
		} else {
			return xaFevTchkCo(
				func() any { if alTruthy(hasDef) { return func() any { if alEqual(accTy, "bot") { return "nil" }; return accTy }() }; return xaFevTyJoin(accTy, "nil") }(),
				fnMap,
				req,
				kstk,
			)
		}
	} else {
		cl := alHead(cls)
		ct := alHead(cl)
		cb := alTail(cl)
		if (symbolp(ct) && alEqual(stringDowncase(alStr(ct)), "else") && (!(alHas(tenv, "else")))) {
			return xaFevTchkSeq(cb, tenv, fnMap, req, alCons([]any{3, alTail(cls), accTy, true, tenv, req}, kstk))
		} else {
			return xaFevTchkEv(
				ct,
				tenv,
				fnMap,
				nil,
				alCons([]any{9, cb, alTail(cls), accTy, alOr(hasDef, func() any { return alEq(ct, true) }), tenv, req}, kstk),
			)
		}
	}
}

// Type-check `case` clause bodies against `req` and account for implicit nil fallthrough when no default clause exists.
// local
func xaFevTchkCase(cls any, accTy any, hasDef any, tenv any, fnMap any, req any, kstk any) any {
	if (cls == nil) {
		if ((!alTruthy(hasDef)) && (!(req == nil)) && (!(alTruthy(xaFevTyCompatP("nil", req))))) {
			return nil
		} else {
			return xaFevTchkCo(
				func() any { if alTruthy(hasDef) { return func() any { if alEqual(accTy, "bot") { return "nil" }; return accTy }() }; return xaFevTyJoin(accTy, "nil") }(),
				fnMap,
				req,
				kstk,
			)
		}
	} else {
		cl := alHead(cls)
		ck := alHead(cl)
		defP := alOr(
			hasDef,
			func() any {
				return (symbolp(ck) && (alEq(ck, true) || alEqual(stringDowncase(alStr(ck)), "else")))
			},
		)
		return xaFevTchkSeq(
			alTail(cl),
			tenv,
			fnMap,
			req,
			alCons([]any{10, alTail(cls), accTy, defP, tenv, req}, kstk),
		)
	}
}

// Verify call `(hn . atys)` against helper signature or builtin table.
// local
func xaFevTchkCall(hn any, atys any, fnMap any, req any, kstk any) any {
	if alHas(fnMap, hn) {
		hf := alGet(fnMap, hn)
		if alTruthy(xaFevTchkArgsP(atys, nth(1, hf))) {
			return xaFevTchkCo(
				func() any {
					rt := nth(2, hf)
					if (rt == nil) {
						it := nth(4, hf)
						if (it == nil) {
							return "bot"
						} else {
							return it
						}
					} else {
						return rt
					}
				}(),
				fnMap,
				req,
				kstk,
			)
		} else {
			return nil
		}
	} else {
		rt := xaFevBiTchk(hn, atys)
		if (rt == nil) {
			return nil
		} else {
			return xaFevTchkCo(rt, fnMap, req, kstk)
		}
	}
}

// Continuation dispatcher for `xa-fev-tchk-ev`, failing closed (`nil`) on any type mismatch against `req`.
// local
func xaFevTchkCo(ty any, fnMap any, req any, kstk any) any {
	if ((!(req == nil)) && (!(alTruthy(xaFevTyCompatP(ty, req))))) {
		return nil
	} else if (kstk == nil) {
		return ty
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		k := alHead(fr)
		if (k == 0) {
			return xaFevTchkEv(
				nth(1, fr),
				nth(3, fr),
				fnMap,
				nth(4, fr),
				alCons([]any{1, nth(2, fr), nth(3, fr), nth(4, fr)}, rem),
			)
		} else if (k == 1) {
			return xaFevTchkEv(nth(1, fr), nth(2, fr), fnMap, nth(3, fr), alCons([]any{11, ty, nth(3, fr)}, rem))
		} else if (k == 2) {
			isSt := nth(6, fr)
			td := nth(2, fr)
			nenv := alPut(nth(5, fr), nth(1, fr), ty)
			if (td == nil) {
				return xaFevTchkSeq(nth(3, fr), nenv, fnMap, nth(7, fr), rem)
			} else {
				return xaFevTchkEv(
					nth(1, alHead(td)),
					func() any { if alTruthy(isSt) { return nenv }; return nth(4, fr) }(),
					fnMap,
					nil,
					alCons([]any{
						2,
						stringDowncase(alStr(alHead(alHead(td)))),
						alTail(td),
						nth(3, fr),
						nth(4, fr),
						nenv,
						isSt,
						nth(7, fr),
					}, rem),
				)
			}
		} else if (k == 3) {
			return xaFevTchkCond(
				nth(1, fr),
				xaFevTyJoin(nth(2, fr), ty),
				nth(3, fr),
				nth(4, fr),
				fnMap,
				nth(5, fr),
				rem,
			)
		} else if (k == 4) {
			return xaFevTchkCase(nth(1, fr), "bot", nil, nth(2, fr), fnMap, nth(3, fr), rem)
		} else if (k == 5) {
			nd := alCons(ty, nth(1, fr))
			td := nth(2, fr)
			if (td == nil) {
				return xaFevTchkCo(reverse(nd), fnMap, nil, rem)
			} else {
				return xaFevTchkEv(
					alHead(td),
					nth(3, fr),
					fnMap,
					nil,
					alCons([]any{5, nd, alTail(td), nth(3, fr)}, rem),
				)
			}
		} else if (k == 6) {
			return xaFevTchkCall(nth(1, fr), ty, fnMap, nth(2, fr), rem)
		} else if (k == 7) {
			return xaFevTchkCo(
				func() any {
					if alTruthy(nth(1, fr)) {
						return xaFevTyJoinAll(ty, "bot")
					} else if alEqual(alHead(reverse(ty)), "bool") {
						return "bool"
					} else {
						return "any"
					}
				}(),
				fnMap,
				nth(2, fr),
				rem,
			)
		} else if (k == 8) {
			return xaFevTchkSeq(nth(1, fr), nth(2, fr), fnMap, nth(3, fr), rem)
		} else if (k == 9) {
			if (nth(1, fr) == nil) {
				return xaFevTchkCond(
					nth(2, fr),
					xaFevTyJoin(nth(3, fr), ty),
					nth(4, fr),
					nth(5, fr),
					fnMap,
					nth(6, fr),
					rem,
				)
			} else {
				return xaFevTchkSeq(
					nth(1, fr),
					nth(5, fr),
					fnMap,
					nth(6, fr),
					alCons([]any{3, nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), nth(6, fr)}, rem),
				)
			}
		} else if (k == 10) {
			return xaFevTchkCase(
				nth(1, fr),
				xaFevTyJoin(nth(2, fr), ty),
				nth(3, fr),
				nth(4, fr),
				fnMap,
				nth(5, fr),
				rem,
			)
		} else {
			return xaFevTchkCo(xaFevTyJoin(nth(1, fr), ty), fnMap, nth(2, fr), rem)
		}
	}
}

// Build initial parameter type map for `xa-fev-tchk-ev`.
// local
func xaFevTchkPenv(pnames any, ptys any, env any) any {
	if (pnames == nil) {
		return env
	} else {
		return xaFevTchkPenv(
			alTail(pnames),
			func() any { if (ptys == nil) { return nil }; return alTail(ptys) }(),
			alPut(env, alHead(pnames), func() any { if ((ptys == nil) || (alHead(ptys) == nil)) { return "any" }; return alHead(ptys) }()),
		)
	}
}

// Type-check every indexed helper body in `fn-map`.
// local
func xaFevTchkHelpers(ks any, fnMap any) any {
	if (ks == nil) {
		return true
	} else {
		hf := alGet(fnMap, alHead(ks))
		tenv := xaFevTchkPenv(nth(0, hf), nth(1, hf), map[any]any{})
		if (xaFevTchkEv(nth(3, hf), tenv, fnMap, nth(2, hf), nil) == nil) {
			return nil
		} else {
			return xaFevTchkHelpers(alTail(ks), fnMap)
		}
	}
}

// Type-check every indexed macro body in `mac-map` against `fn-map`.
// local
func xaFevTchkMacros(ks any, macMap any, fnMap any) any {
	if (ks == nil) {
		return true
	} else {
		mf := alGet(macMap, alHead(ks))
		t0 := alPut(map[any]any{}, "__xam_mid", "i64")
		t1 := func() any { if (nth(1, mf) == nil) { return t0 }; return alPut(t0, nth(1, mf), "list") }()
		tenv := xaFevTchkPenv(nth(0, mf), nil, t1)
		if (xaFevTchkEv(nth(3, mf), tenv, fnMap, nil, nil) == nil) {
			return nil
		} else {
			return xaFevTchkMacros(alTail(ks), macMap, fnMap)
		}
	}
}

// One untyped-helper inference pass: slot 4 := body type under `src` (`unk` on error; uninferred callees read `bot`).
// local
func xaFevInferPass(ks any, src any, fm any, chg any) any {
	if (ks == nil) {
		return alCons(fm, chg)
	} else {
		hf := alGet(src, alHead(ks))
		ty := func() any { if (nth(2, hf) == nil) { return xaFevTchkEv(nth(3, hf), xaFevTchkPenv(nth(0, hf), nth(1, hf), map[any]any{}), src, nil, nil) }; return true }()
		it := func() any { if (ty == nil) { return "unk" }; return ty }()
		if alEq(ty, true) {
			return xaFevInferPass(alTail(ks), src, fm, chg)
		} else {
			return xaFevInferPass(
				alTail(ks),
				src,
				alPut(fm, alHead(ks), []any{nth(0, hf), nth(1, hf), nil, nth(3, hf), it}),
				alOr(chg, func() any { return (!(alEqual(it, nth(4, hf)))) }),
			)
		}
	}
}

// Infer untyped helper result types (the sandbox compiler infers them) to a fixpoint within `n` passes, else `nil`.
// local
func xaFevInferRtys(fm any, n any) any {
	r := xaFevInferPass(mapKeys(fm), fm, fm, nil)
	if (!alTruthy(alTail(r))) {
		return alHead(r)
	} else if (n > 0) {
		return xaFevInferRtys(alHead(r), alWrap((n - 1)))
	} else {
		return nil
	}
}

// Build `(fn-map . mac-map)` for direct host macro evaluation when no builtins are shadowed, all ready macros and
// helpers lie inside the pure Stage-0 subset, and static checks pass; returns `nil` to fall back to sandbox JIT.
func xaFevBuildEnv(ready any, helpers any, forms any) any {
	if (!(xaPrepShadowNames(forms, nil) == nil)) {
		return nil
	} else {
		hset := xaFevCollectHnames(helpers, map[any]any{})
		if (hset == nil) {
			return nil
		} else {
			hres := xaFevIndexHelpers(helpers, hset, map[any]any{}, nil)
			if (hres == nil) {
				return nil
			} else {
				typedP := alTail(hres)
				fnMap := func() any { if alTruthy(typedP) { return xaFevInferRtys(alHead(hres), 6) }; return alHead(hres) }()
				macMap := xaFevIndexMacros(ready, hset, map[any]any{})
				if ((fnMap == nil) || (macMap == nil)) {
					return nil
				} else if (alTruthy(typedP) &&
					((xaFevTchkHelpers(mapKeys(fnMap), fnMap) == nil) ||
						(xaFevTchkMacros(mapKeys(macMap), macMap, fnMap) == nil))) {
					return nil
				} else {
					return alCons(fnMap, macMap)
				}
			}
		}
	}
}

// Check whether runtime value `v` satisfies scalar/list guard `ty`, charging fuel on `list` checks; returns remaining fuel or -1.
// local
func xaFevValTyFuel(v any, ty any, fuel any) any {
	if ((ty == nil) || alEqual(ty, "any")) {
		return fuel
	} else if alEqual(ty, "bool") {
		if ((v == nil) || alEq(v, true)) {
			return fuel
		} else {
			return -1
		}
	} else if alEqual(ty, "i64") {
		if (numberp(v) && (!f64p(v)) && alTruthy(xaFixnumFits(v))) {
			return fuel
		} else {
			return -1
		}
	} else if alEqual(ty, "str") {
		if stringp(v) {
			return fuel
		} else {
			return -1
		}
	} else if alEqual(ty, "sym") {
		if symbolp(v) {
			return fuel
		} else {
			return -1
		}
	} else if alEqual(ty, "list") {
		pl := xaFevPlenLim(v, 0, fuel)
		if (pl >= 0) {
			return alWrap((fuel - alWrap((pl + 1))))
		} else {
			return -1
		}
	} else {
		return -1
	}
}

// Bind helper arguments `vals` to `pnames` checking scalar/list guards and charging fuel; returns `(cons env rem-fuel)` or `nil`.
// local
func xaFevBindHargs(pnames any, ptys any, vals any, env any, fuel any) any {
	if ((pnames == nil) && (vals == nil)) {
		return alCons(env, fuel)
	} else if ((pnames == nil) || (vals == nil)) {
		return nil
	} else {
		f1 := xaFevValTyFuel(alHead(vals), alHead(ptys), fuel)
		if (f1 <= 0) {
			return nil
		} else {
			return xaFevBindHargs(
				alTail(pnames),
				alTail(ptys),
				alTail(vals),
				alPut(env, alHead(pnames), alHead(vals)),
				f1,
			)
		}
	}
}

// Bind macro call arguments `args` against `(fixed-names rest-name)` plus `__xam_mid`, returning env or `nil` on arity error.
// local
func xaFevBindMargs(fixed any, restName any, args any, env any) any {
	if (fixed == nil) {
		if (!(restName == nil)) {
			return alPut(env, restName, args)
		} else if (args == nil) {
			return env
		} else {
			return nil
		}
	} else if (pairp(args) == nil) {
		return nil
	} else {
		return xaFevBindMargs(alTail(fixed), restName, alTail(args), alPut(env, alHead(fixed), alHead(args)))
	}
}

// Fuel-charged `case` key match: returns `(list t matched-bool rem-fuel)` or `nil` on fuel exhaustion (NEVER silently returns miss!).
// local
func xaFevCaseMatch(k any, v any, fuel any) any {
	if (fuel <= 0) {
		return nil
	} else if (k == nil) {
		return []any{true, nil, alWrap((fuel - 1))}
	} else if (symbolp(k) && (alEq(k, true) || alEqual(stringDowncase(alStr(k)), "else"))) {
		return []any{true, true, alWrap((fuel - 1))}
	} else if pairp(k) {
		m := xaFevSafeMember(v, k, fuel)
		if (m == nil) {
			return nil
		} else {
			return []any{true, (!(nth(1, m) == nil)), nth(2, m)}
		}
	} else {
		return xaFevSafeEqual([]any{alCons(k, v)}, fuel)
	}
}

// Dispatch a `case` scrutinee value `v` against `clauses` in the CESK evaluator, bailing to sandbox on fuel exhaustion.
// local
func xaFevCaseStep(v any, cls any, env any, fnMap any, fuel any, mem any, depth any, kstk any) any {
	if (cls == nil) {
		return xaFevCo(nil, fnMap, fuel, mem, depth, kstk)
	} else {
		cl := alHead(cls)
		mr := xaFevCaseMatch(alHead(cl), v, fuel)
		if (mr == nil) {
			return nil
		} else if alTruthy(nth(1, mr)) {
			return xaFevEvalSeq(alTail(cl), env, fnMap, nth(2, mr), mem, depth, kstk)
		} else {
			return xaFevCaseStep(v, alTail(cls), env, fnMap, nth(2, mr), mem, depth, kstk)
		}
	}
}

// Evaluate a non-empty sequence of body expressions in tail position (only the last expression is in tail position).
// local
func xaFevEvalSeq(xs any, env any, fnMap any, fuel any, mem any, depth any, kstk any) any {
	if (xs == nil) {
		return xaFevCo(nil, fnMap, fuel, mem, depth, kstk)
	} else if (alTail(xs) == nil) {
		return xaFevEval(alHead(xs), env, fnMap, fuel, mem, depth, kstk)
	} else {
		return xaFevEval(alHead(xs), env, fnMap, fuel, mem, depth, alCons([]any{4, alTail(xs), env}, kstk))
	}
}

// Tail-recursive fuel- and memory-bounded CESK expression evaluator for pure Stage-0 macro bodies and helpers.
// local
func xaFevEval(e any, env any, fnMap any, fuel any, mem any, depth any, kstk any) any {
	if ((fuel <= 0) || (mem <= 0)) {
		return nil
	} else {
		f1 := alWrap((fuel - 1))
		if ((e == nil) || alEq(e, true) || numberp(e) || f64p(e) || stringp(e)) {
			return xaFevCo(e, fnMap, f1, mem, depth, kstk)
		} else if symbolp(e) {
			nm := stringDowncase(alStr(e))
			if alHas(env, nm) {
				return xaFevCo(alGet(env, nm), fnMap, f1, mem, depth, kstk)
			} else {
				return nil
			}
		} else if (!pairp(e)) {
			return nil
		} else {
			hn := stringDowncase(alStr(alHead(e)))
			args := alTail(e)
			if alEqual(hn, "quote") {
				return xaFevCo(alHead(args), fnMap, f1, mem, depth, kstk)
			} else if alEqual(hn, "if") {
				return xaFevEval(
					alHead(args),
					env,
					fnMap,
					f1,
					mem,
					depth,
					alCons([]any{
						0,
						nth(1, args),
						func() any { if pairp(alTail(alTail(args))) { return nth(2, args) }; return nil }(),
						env,
					}, kstk),
				)
			} else if alEqual(hn, "cond") {
				if (args == nil) {
					return xaFevCo(nil, fnMap, f1, mem, depth, kstk)
				} else {
					ct := alHead(alHead(args))
					cb := alTail(alHead(args))
					if (symbolp(ct) && alEqual(stringDowncase(alStr(ct)), "else") && (!(alHas(env, "else")))) {
						return xaFevEvalSeq(cb, env, fnMap, f1, mem, depth, kstk)
					} else {
						return xaFevEval(ct, env, fnMap, f1, mem, depth, alCons([]any{1, cb, alTail(args), env}, kstk))
					}
				}
			} else if alEqual(hn, "and") {
				if (args == nil) {
					return xaFevCo(true, fnMap, f1, mem, depth, kstk)
				} else if (alTail(args) == nil) {
					return xaFevEval(alHead(args), env, fnMap, f1, mem, depth, kstk)
				} else {
					return xaFevEval(alHead(args), env, fnMap, f1, mem, depth, alCons([]any{2, alTail(args), env}, kstk))
				}
			} else if alEqual(hn, "or") {
				if (args == nil) {
					return xaFevCo(nil, fnMap, f1, mem, depth, kstk)
				} else if (alTail(args) == nil) {
					return xaFevEval(alHead(args), env, fnMap, f1, mem, depth, kstk)
				} else {
					return xaFevEval(alHead(args), env, fnMap, f1, mem, depth, alCons([]any{3, alTail(args), env}, kstk))
				}
			} else if alEqual(hn, "progn") {
				return xaFevEvalSeq(args, env, fnMap, f1, mem, depth, kstk)
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				bs := alHead(args)
				body := alTail(args)
				if (bs == nil) {
					return xaFevEvalSeq(body, env, fnMap, f1, mem, depth, kstk)
				} else {
					return xaFevEval(
						nth(1, alHead(bs)),
						env,
						fnMap,
						f1,
						alWrap((mem - 64)),
						depth,
						alCons([]any{
							5,
							stringDowncase(alStr(alHead(alHead(bs)))),
							nil,
							alTail(bs),
							body,
							env,
							env,
							alEqual(hn, "let*"),
						}, kstk),
					)
				}
			} else if alEqual(hn, "case") {
				return xaFevEval(alHead(args), env, fnMap, f1, mem, depth, alCons([]any{6, alTail(args), env}, kstk))
			} else if (args == nil) {
				return xaFevApplyCall(hn, nil, fnMap, f1, mem, depth, kstk)
			} else {
				return xaFevEval(
					alHead(args),
					env,
					fnMap,
					f1,
					mem,
					depth,
					alCons([]any{7, hn, nil, alTail(args), env}, kstk),
				)
			}
		}
	}
}

// Bind parallel `let` results `(name . val)` onto `env`.
// local
func xaFevBindPairs(ps any, env any) any {
	if (ps == nil) {
		return env
	} else {
		return xaFevBindPairs(alTail(ps), alPut(env, alHead(alHead(ps)), alTail(alHead(ps))))
	}
}

// Apply evaluated call `(hn . vals)` to a pure builtin or helper in `fn-map` with tail-call frame reuse.
// local
func xaFevApplyCall(hn any, vals any, fnMap any, fuel any, mem any, depth any, kstk any) any {
	if alHas(fnMap, hn) {
		hf := alGet(fnMap, hn)
		br := xaFevBindHargs(nth(0, hf), nth(1, hf), vals, map[any]any{}, fuel)
		if (br == nil) {
			return nil
		} else {
			nenv := alHead(br)
			f1 := alTail(br)
			m1 := alWrap((mem - 64))
			rty := nth(2, hf)
			tailOk := ((rty == nil) ||
				(pairp(kstk) && (alHead(alHead(kstk)) == 8) && alEqual(nth(1, alHead(kstk)), rty)))
			if (m1 <= 0) {
				return nil
			} else if (alTruthy(tailOk) && ((kstk == nil) || (alHead(alHead(kstk)) == 8))) {
				return xaFevEval(nth(3, hf), nenv, fnMap, f1, m1, depth, kstk)
			} else if (depth >= 64) {
				return nil
			} else {
				return xaFevEval(
					nth(3, hf),
					nenv,
					fnMap,
					f1,
					m1,
					alWrap((depth + 1)),
					alCons([]any{8, rty, depth}, kstk),
				)
			}
		}
	} else {
		r := xaFevApplyBi(hn, vals, fuel, mem)
		if (r == nil) {
			return nil
		} else {
			return xaFevCo(nth(1, r), fnMap, nth(2, r), nth(3, r), depth, kstk)
		}
	}
}

// Continuation dispatcher for `xa-fev-eval`; returns `(list t val rem-fuel rem-mem)` on success or `nil` on fallback.
// local
func xaFevCo(val any, fnMap any, fuel any, mem any, depth any, kstk any) any {
	if (kstk == nil) {
		return []any{true, val, fuel, mem}
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		k := alHead(fr)
		if (k == 0) {
			return xaFevEval(
				func() any { if (val == nil) { return nth(2, fr) }; return nth(1, fr) }(),
				nth(3, fr),
				fnMap,
				fuel,
				mem,
				depth,
				rem,
			)
		} else if (k == 1) {
			if (!(val == nil)) {
				cb := nth(1, fr)
				if (cb == nil) {
					return xaFevCo(val, fnMap, fuel, mem, depth, rem)
				} else {
					return xaFevEvalSeq(cb, nth(3, fr), fnMap, fuel, mem, depth, rem)
				}
			} else {
				rc := nth(2, fr)
				if (rc == nil) {
					return xaFevCo(nil, fnMap, fuel, mem, depth, rem)
				} else {
					ct := alHead(alHead(rc))
					cb := alTail(alHead(rc))
					if (symbolp(ct) && alEqual(stringDowncase(alStr(ct)), "else") && (!(alHas(nth(3, fr), "else")))) {
						return xaFevEvalSeq(cb, nth(3, fr), fnMap, fuel, mem, depth, rem)
					} else {
						return xaFevEval(
							ct,
							nth(3, fr),
							fnMap,
							fuel,
							mem,
							depth,
							alCons([]any{1, cb, alTail(rc), nth(3, fr)}, rem),
						)
					}
				}
			}
		} else if (k == 2) {
			if (val == nil) {
				return xaFevCo(nil, fnMap, fuel, mem, depth, rem)
			} else {
				rs := nth(1, fr)
				if (alTail(rs) == nil) {
					return xaFevEval(alHead(rs), nth(2, fr), fnMap, fuel, mem, depth, rem)
				} else {
					return xaFevEval(
						alHead(rs),
						nth(2, fr),
						fnMap,
						fuel,
						mem,
						depth,
						alCons([]any{2, alTail(rs), nth(2, fr)}, rem),
					)
				}
			}
		} else if (k == 3) {
			if (!(val == nil)) {
				return xaFevCo(val, fnMap, fuel, mem, depth, rem)
			} else {
				rs := nth(1, fr)
				if (alTail(rs) == nil) {
					return xaFevEval(alHead(rs), nth(2, fr), fnMap, fuel, mem, depth, rem)
				} else {
					return xaFevEval(
						alHead(rs),
						nth(2, fr),
						fnMap,
						fuel,
						mem,
						depth,
						alCons([]any{3, alTail(rs), nth(2, fr)}, rem),
					)
				}
			}
		} else if (k == 4) {
			return xaFevEvalSeq(nth(1, fr), nth(2, fr), fnMap, fuel, mem, depth, rem)
		} else if (k == 5) {
			isSt := nth(7, fr)
			td := nth(3, fr)
			nenv := func() any { if alTruthy(isSt) { return alPut(nth(6, fr), nth(1, fr), val) }; return nth(6, fr) }()
			nd := func() any { if alTruthy(isSt) { return nil }; return alCons(alCons(nth(1, fr), val), nth(2, fr)) }()
			if (td == nil) {
				return xaFevEvalSeq(
					nth(4, fr),
					func() any { if alTruthy(isSt) { return nenv }; return xaFevBindPairs(reverse(nd), nth(5, fr)) }(),
					fnMap,
					fuel,
					mem,
					depth,
					rem,
				)
			} else {
				b := alHead(td)
				return xaFevEval(
					nth(1, b),
					func() any { if alTruthy(isSt) { return nenv }; return nth(5, fr) }(),
					fnMap,
					fuel,
					mem,
					depth,
					alCons([]any{5, stringDowncase(alStr(alHead(b))), nd, alTail(td), nth(4, fr), nth(5, fr), nenv, isSt}, rem),
				)
			}
		} else if (k == 6) {
			return xaFevCaseStep(val, nth(1, fr), nth(2, fr), fnMap, fuel, mem, depth, rem)
		} else if (k == 7) {
			nd := alCons(val, nth(2, fr))
			td := nth(3, fr)
			if (td == nil) {
				return xaFevApplyCall(nth(1, fr), reverse(nd), fnMap, fuel, mem, depth, rem)
			} else {
				return xaFevEval(
					alHead(td),
					nth(4, fr),
					fnMap,
					fuel,
					mem,
					depth,
					alCons([]any{7, nth(1, fr), nd, alTail(td), nth(4, fr)}, rem),
				)
			}
		} else {
			f1 := xaFevValTyFuel(val, nth(1, fr), fuel)
			if (f1 <= 0) {
				return nil
			} else {
				return xaFevCo(val, fnMap, f1, mem, nth(2, fr), rem)
			}
		}
	}
}

// Invoke macro `mname` directly on raw unevaluated `args` at gensym id `mid` under step budget `fuel` and allocation
// byte cap `mem`; returns `(list t expanded-form rem-fuel rem-mem)` on success or `nil` to fall back to sandbox JIT.
func xaFevCallMacro(mname any, args any, mid any, fenv any, fuel any, mem any) any {
	fnMap := alHead(fenv)
	macMap := alTail(fenv)
	mspec := alGet(macMap, mname)
	if (mspec == nil) {
		return nil
	} else {
		menv := xaFevBindMargs(nth(0, mspec), nth(1, mspec), args, alPut(map[any]any{}, "__xam_mid", mid))
		if (menv == nil) {
			return nil
		} else {
			return xaFevEval(nth(3, mspec), menv, fnMap, fuel, mem, 0, nil)
		}
	}
}

