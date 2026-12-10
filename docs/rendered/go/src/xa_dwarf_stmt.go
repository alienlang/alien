// [Alien pure view (go) | 57 fns, 0 structs | 2 effectful]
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

// Pack a file index and a 1-based line into a source position.
func xaDwsSrc(file any, line any) any {
	return alWrap((alWrap((file * 16777216)) + line))
}

// File index of a source position.
func xaDwsSrcFile(src any) any {
	return alShr(src, 24)
}

// Line of a source position.
func xaDwsSrcLine(src any) any {
	return (src & 16777215)
}

// Number of elements of the proper part of a list.
func xaDwsPlen(xs any, n any) any {
	if pairp(xs) {
		return xaDwsPlen(alTail(xs), alWrap((n + 1)))
	} else {
		return n
	}
}

// Bucket key of a list form: `(head-name length signature)`, head-name "" for a non-symbol head, the signature
// summarizing its first four arguments (symbols by name, numbers, a marker for anything else), so the structurally
// equal forms the lookup needs share a key while unrelated forms of one shape (a deep `(fx+ (fx+ ...) v)` chain)
// mostly do not.
func xaDwsKey(form any) any {
	return []any{
		func() any { if symbolp(alHead(form)) { return alStr(alHead(form)) }; return "" }(),
		xaDwsPlen(form, 0),
		xaDwsSig(alTail(form), 4, nil),
	}
}

// Signature string of up to `k` elements of `xs`.
func xaDwsSig(xs any, k any, acc any) any {
	if ((k <= 0) || (!pairp(xs))) {
		return xaDwJoin(reverse(acc))
	} else {
		x := alHead(xs)
		return xaDwsSig(
			alTail(xs),
			alWrap((k - 1)),
			alCons(func() any {
				if symbolp(x) {
					return alCat(alStr(x), " ")
				} else if numberp(x) {
					return alCat(alStr(x), " ")
				} else if pairp(x) {
					return "( "
				} else if (x == nil) {
					return "n "
				} else {
					return "? "
				}
			}(), acc),
		)
	}
}

// True when forms `a` and `b` are structurally equal, compared level by level (the atoms of a list before its
// sublists, so unrelated deep chains differ at once) with an explicit worklist and at most 4096 compared nodes
// (nil beyond that: such a form keeps the enclosing position). Never recurses on the depth of the forms.
func xaDwsSameP(a any, b any) any {
	return xaDwsSameLoop([]any{alCons(a, b)}, 4096)
}

// Compare the pairs of the worklist `wl` within `budget` nodes.
func xaDwsSameLoop(wl any, budget any) any {
	if (wl == nil) {
		return true
	} else if (budget <= 0) {
		return nil
	} else {
		x := alHead(alHead(wl))
		y := alTail(alHead(wl))
		if alEq(x, y) {
			return xaDwsSameLoop(alTail(wl), alWrap((budget - 1)))
		} else if (pairp(x) && pairp(y)) {
			r := xaDwsSameLevel(x, y, alTail(wl), alWrap((budget - 1)))
			if (r == nil) {
				return nil
			} else {
				return xaDwsSameLoop(alHead(r), alTail(r))
			}
		} else if (pairp(x) || pairp(y) || vecp(x) || vecp(y)) {
			return nil
		} else if alEqual(x, y) {
			return xaDwsSameLoop(alTail(wl), alWrap((budget - 1)))
		} else {
			return nil
		}
	}
}

// Match the elements of lists `x` and `y` one level deep: atoms now, sublist pairs queued onto `wl`. Returns
// `(worklist . budget)`, or nil on a mismatch (different lengths, an atom against a list, unequal atoms).
func xaDwsSameLevel(x any, y any, wl any, budget any) any {
	if (budget < 0) {
		return nil
	} else if (pairp(x) && pairp(y)) {
		a := alHead(x)
		b := alHead(y)
		if (pairp(a) && pairp(b)) {
			return xaDwsSameLevel(alTail(x), alTail(y), alCons(alCons(a, b), wl), alWrap((budget - 1)))
		} else if (pairp(a) || pairp(b) || vecp(a) || vecp(b)) {
			if (vecp(a) && vecp(b) && alEqual(a, b)) {
				return xaDwsSameLevel(alTail(x), alTail(y), wl, alWrap((budget - 1)))
			} else {
				return nil
			}
		} else if (alEq(a, b) || alEqual(a, b)) {
			return xaDwsSameLevel(alTail(x), alTail(y), wl, alWrap((budget - 1)))
		} else {
			return nil
		}
	} else if (pairp(x) || pairp(y)) {
		return nil
	} else if (alEq(x, y) || alEqual(x, y)) {
		return alCons(wl, budget)
	} else {
		return nil
	}
}

// Line of offset `to` given that offset `from` is on line `line` (counts the newlines in between).
func xaDwsLineAt(s any, from any, to any, line any) any {
	nl := stringFind(s, "\n", from)
	if ((nl < 0) || (nl >= to)) {
		return line
	} else {
		return xaDwsLineAt(s, alWrap((nl + 1)), to, alWrap((line + 1)))
	}
}

// Lowercased name of a symbol, or nil.
func xaDwsSymName(x any) any {
	if symbolp(x) {
		return stringDowncase(alStr(x))
	} else {
		return nil
	}
}

// The defined name of a `def`-like form: its plain symbol, or the first symbol of a generic header list.
func xaDwsDefName(form any) any {
	h := func() any { if pairp(alTail(form)) { return alHead(alTail(form)) }; return nil }()
	if symbolp(h) {
		return xaDwsSymName(h)
	} else if pairp(h) {
		return xaDwsSymName(alHead(h))
	} else {
		return nil
	}
}

// Context for the elements of list form `form` met in context `ctx`: inside a function (a name string) everything
// stays in it; at top level, or in a module or impl body (`#(mod pfx)` / `#(impl tr ty)`), a definition opens its
// function, `module` and `impl` forms open their bodies, and anything else records nothing.
func xaDwsChildCtx(form any, ctx any) any {
	hd := xaDwsSymName(alHead(form))
	if stringp(ctx) {
		return ctx
	} else if (hd == nil) {
		return nil
	} else if alTruthy(xaDwDefHeadP(hd)) {
		nm := xaDwsDefName(form)
		if (nm == nil) {
			return nil
		} else if (ctx == nil) {
			return nm
		} else if alEq(alAt(ctx, 0), alSym("mod")) {
			return alCat(alAt(ctx, 1), nm)
		} else {
			return xaTrImplName(alAt(ctx, 1), alAt(ctx, 2), nm)
		}
	} else if (alEqual(hd, "module") && (ctx == nil)) {
		m := xaDwsDefName(form)
		if (m == nil) {
			return nil
		} else {
			return []any{alSym("mod"), alCat(m, "/")}
		}
	} else if (alEqual(hd, "impl") &&
		pairp(alTail(form)) &&
		pairp(alHead(alTail(form))) &&
		pairp(alTail(alHead(alTail(form))))) {
		tr := xaDwsSymName(alHead(alHead(alTail(form))))
		ty := xaDwsSymName(alHead(alTail(alHead(alTail(form)))))
		if (alTruthy(tr) && alTruthy(ty)) {
			return []any{alSym("impl"), tr, ty}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when `form` is the reader's expansion of the quote prefix at `q` (`'x`, backquote, `,x`, `,@x`).
func xaDwsQuoteP(form any, c any) any {
	hd := xaDwsSymName(alHead(form))
	return (pairp(alTail(form)) &&
		(alTail(alTail(form)) == nil) &&
		(((c == 39) && alEqual(hd, "quote")) ||
			((c == 96) && alEqual(hd, "quasiquote")) ||
			((c == 44) && (alEqual(hd, "unquote") || alEqual(hd, "unquote-splicing")))))
}

// Visit datum `form` of context `ctx` whose text starts at or after `p` (`stk` the open frames, `lp`/`ln` the last
// offset whose line is known, `acc` the reversed records `(owner form src)`, a def's own record having form nil).
// Returns `#(end lp ln acc)` once the frames close, or nil when the text and the forms disagree.
func xaDwsVisit(form any, ctx any, s any, n any, fi any, p any, stk any, lp any, ln any, acc any) any {
	q := xaDwSkipWs(s, p, n)
	if (q >= n) {
		return nil
	} else {
		c := alAt(s, q)
		if (!pairp(form)) {
			return xaDwsStep(s, n, fi, xaDwSkipDatum(s, q, n, 0), stk, lp, ln, acc)
		} else if (c == 40) {
			ln2 := xaDwsLineAt(s, lp, q, ln)
			src := xaDwsSrc(fi, ln2)
			cctx := xaDwsChildCtx(form, ctx)
			acc1 := func() any { if stringp(ctx) { return alCons([]any{ctx, form, src}, acc) }; return acc }()
			acc2 := func() any { if (stringp(cctx) && (!stringp(ctx))) { return alCons([]any{cctx, nil, src}, acc1) }; return acc1 }()
			return xaDwsStep(s, n, fi, alWrap((q + 1)), alCons([]any{0, form, cctx}, stk), q, ln2, acc2)
		} else if alTruthy(xaDwsQuoteP(form, c)) {
			ln2 := xaDwsLineAt(s, lp, q, ln)
			acc1 := func() any { if stringp(ctx) { return alCons([]any{ctx, form, xaDwsSrc(fi, ln2)}, acc) }; return acc }()
			w := func() any { if ((c == 44) && (alWrap((q + 1)) < n) && (alAt(s, alWrap((q + 1))) == 64)) { return 2 }; return 1 }()
			return xaDwsVisit(
				alHead(alTail(form)),
				ctx,
				s,
				n,
				fi,
				alWrap((q + w)),
				alCons([]any{1, nil, ctx}, stk),
				q,
				ln2,
				acc1,
			)
		} else {
			return nil
		}
	}
}

// Continue the walk after a datum ends at `p`: the next element of the innermost open list, its closing
// parenthesis, the dotted tail before it, or the end of a quote wrapper. A bare `.` is checked first: the reader
// folds `(a . nil)` into `(a)`, `(a . (b c))` into `(a b c)` and `(a . ,x)` into `(a unquote x)`, so the datum after
// the dot is the whole remaining list (or atom), whatever shape it now has.
func xaDwsStep(s any, n any, fi any, p any, stk any, lp any, ln any, acc any) any {
	if (stk == nil) {
		return []any{p, lp, ln, acc}
	} else {
		fr := alHead(stk)
		if (alAt(fr, 0) == 1) {
			return xaDwsStep(s, n, fi, p, alTail(stk), lp, ln, acc)
		} else {
			rest := alAt(fr, 1)
			q := xaDwSkipWs(s, p, n)
			if (q >= n) {
				return nil
			} else if alTruthy(xaDwsBareDotP(s, q, n)) {
				return xaDwsVisit(
					rest,
					alAt(fr, 2),
					s,
					n,
					fi,
					alWrap((q + 1)),
					alCons([]any{0, nil, alAt(fr, 2)}, alTail(stk)),
					lp,
					ln,
					acc,
				)
			} else if pairp(rest) {
				return xaDwsVisit(
					alHead(rest),
					alAt(fr, 2),
					s,
					n,
					fi,
					p,
					alCons([]any{0, alTail(rest), alAt(fr, 2)}, alTail(stk)),
					lp,
					ln,
					acc,
				)
			} else if (rest == nil) {
				if (alAt(s, q) == 41) {
					return xaDwsStep(s, n, fi, alWrap((q + 1)), alTail(stk), lp, ln, acc)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// True when the token at `q` is a bare `.` (the dotted-pair marker): a dot followed by a delimiter or the end.
func xaDwsBareDotP(s any, q any, n any) any {
	return alAnd(
		(alAt(s, q) == 46),
		func() any {
			return alOr(
				(alWrap((q + 1)) >= n),
				func() any {
					return func() any {
						c := alAt(s, alWrap((q + 1)))
						return ((c <= 32) ||
							(c == 40) ||
							(c == 41) ||
							(c == 34) ||
							(c == 59) ||
							(c == 39) ||
							(c == 96) ||
							(c == 44))
					}()
				},
			)
		},
	)
}

// Walk the top-level forms of one source text from offset `p`; the reversed records. A top-level form the walk
// cannot follow keeps no records of its own and the text is skipped one datum ahead, so the other forms keep theirs.
func xaDwsWalkTop(forms any, s any, n any, fi any, p any, lp any, ln any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		r := xaDwsVisit(alHead(forms), nil, s, n, fi, p, nil, lp, ln, acc)
		if (r == nil) {
			q := xaDwSkipWs(s, p, n)
			if (q >= n) {
				return acc
			} else {
				return xaDwsWalkTop(alTail(forms), s, n, fi, xaDwSkipDatum(s, q, n, 0), lp, ln, acc)
			}
		} else {
			return xaDwsWalkTop(alTail(forms), s, n, fi, alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3))
		}
	}
}

// Position records of source text `s` (file index `fi`): reversed `(owner form src)`, nil when unreadable.
func xaDwsSourceRecs(s any, fi any) any {
	n := alLen(s)
	start := func() any { if ((n >= 2) && alTruthy(stringEqAt(s, 0, "#!"))) { return xaStdTokComment(s, 2, n) }; return 0 }()
	pr := xaStdParseLispTry(s)
	if (!(alEq(alVecRef(pr, 0), alSym("ok")))) {
		return nil
	} else {
		return xaDwsWalkTop(alVecRef(pr, 1), s, n, fi, start, 0, 1, nil)
	}
}

// Add the records `recs` (latest first) to the tables `tb`: a def record sets the function's def position (the
// earliest record wins, i.e. the later definition, as the compiler keeps it), a form record joins its bucket.
func xaDwsAddRecs(recs any, tb any) any {
	if (recs == nil) {
		return tb
	} else {
		r := alHead(recs)
		owner := alHead(r)
		form := alHead(alTail(r))
		src := nth(2, r)
		cur := alGet(tb, owner)
		dsrc := func() any { if (cur == nil) { return nil }; return alAt(cur, 0) }()
		km := func() any { if (cur == nil) { return map[any]any{} }; return alAt(cur, 1) }()
		return xaDwsAddRecs(
			alTail(recs),
			alPut(tb, owner, func() any {
				if (form == nil) {
					return []any{func() any { if (dsrc == nil) { return src }; return dsrc }(), km}
				} else {
					k := xaDwsKey(form)
					return []any{dsrc, alPut(km, k, alCons(alCons(form, src), alGet(km, k)))}
				}
			}()),
		)
	}
}

// Read every program source of `paths` (file indices from 1) into the function -> `#(def-src keymap)` tables.
// !caps: (!fs-ro !try)
func xaDwsTables(paths any, fi any, tb any) any {
	if (paths == nil) {
		return tb
	} else {
		r := xaTry(
			func() any {
				return readFile(alHead(paths))
			},
		)
		txt := func() any { if (alEq(alAt(r, 0), alSym("ok")) && stringp(alAt(r, 1))) { return alAt(r, 1) }; return nil }()
		return xaDwsTables(
			alTail(paths),
			alWrap((fi + 1)),
			func() any { if (txt == nil) { return tb }; return xaDwsAddRecs(xaDwsSourceRecs(txt, fi), tb) }(),
		)
	}
}

// The `-g` debug context stored on the compiler module: `#(xa-dwarf tables checkpoints)` for program sources `paths`.
// !caps: (!fs-ro !try)
func xaDwsCtx(paths any) any {
	return []any{alSym("xa-dwarf"), xaDwsTables(paths, 1, map[any]any{}), nil}
}

// Debug info of definition `fname` under `-g`: its own table, else that of its source owner (lambda owner or generic
// function of a trait specialization); nil without `-g` or when the function has no table.
func xaDwsDefInfo(fname any, cmod any) any {
	d := xaCmodXcmdbg(cmod)
	if (!vecp(d)) {
		return nil
	} else {
		hit := alGet(alAt(d, 1), fname)
		if (hit == nil) {
			return alGet(alAt(d, 1), xaDwLineKey(fname))
		} else {
			return hit
		}
	}
}

// Definition record `def` with field 13 set to the `-g` debug info of `fname` (unchanged when there is none).
func xaDwsDefWithInfo(def any, fname any, cmod any) any {
	info := xaDwsDefInfo(fname, cmod)
	if ((info == nil) || (alAt(info, 0) == nil)) {
		return def
	} else {
		return append(def, []any{info})
	}
}

// Rebuilt definition record `nd` with the debug field 13 of the original record `d` carried over (fields up to 12
// padded with nil), for the passes that keep only the first fields.
func xaDwsDefKeep(d any, nd any) any {
	if (xaListLen(d) > 13) {
		return xaDwsPad13(nd, 0, nth(13, d), nil)
	} else {
		return nd
	}
}

// The first 13 fields of `xs` (nil-padded) followed by `info`.
func xaDwsPad13(xs any, i any, info any, acc any) any {
	if (i >= 13) {
		return reverse(alCons(info, acc))
	} else {
		return xaDwsPad13(
			func() any { if pairp(xs) { return alTail(xs) }; return nil }(),
			alWrap((i + 1)),
			info,
			alCons(func() any { if pairp(xs) { return alHead(xs) }; return nil }(), acc),
		)
	}
}

// Best candidate position of `form` among `cs`: the nearest at or after the current position `cur`, else the
// nearest before it; nil when no candidate is structurally equal.
func xaDwsPick(cs any, form any, cur any, after any, before any) any {
	if (cs == nil) {
		if (after == nil) {
			return before
		} else {
			return after
		}
	} else {
		c := alHead(cs)
		if (!(alTruthy(xaDwsSameP(alHead(c), form)))) {
			return xaDwsPick(alTail(cs), form, cur, after, before)
		} else {
			s := alTail(c)
			if (s >= cur) {
				return xaDwsPick(
					alTail(cs),
					form,
					cur,
					func() any { if ((after == nil) || (s < after)) { return s }; return after }(),
					before,
				)
			} else {
				return xaDwsPick(
					alTail(cs),
					form,
					cur,
					after,
					func() any { if ((before == nil) || (s > before)) { return s }; return before }(),
				)
			}
		}
	}
}

// Source position of list form `form` for the debug slot `d`, or nil when it has no different known line.
func xaDwsLSrc(form any, d any) any {
	cs := alGet(alAt(d, 1), xaDwsKey(form))
	s := func() any { if (cs == nil) { return nil }; return xaDwsPick(cs, form, alAt(d, 0), nil, nil) }()
	if ((s == nil) || (s == alAt(d, 0))) {
		return nil
	} else {
		return s
	}
}

// `-g` twin of the list arm of `xa-air-l-eval`: lower `expr` at its own line when it has one.
func xaDwsLEvalCall(expr any, env any, inTail any, wantMv any, kstk any, st any) any {
	d := xaAirLStDbg(st)
	s := xaDwsLSrc(expr, d)
	if (s == nil) {
		return xaAirLEvalCall(expr, env, inTail, wantMv, kstk, st)
	} else {
		return xaAirLEvalCall(
			expr,
			env,
			inTail,
			wantMv,
			alCons([]any{alSym("dbg-src"), alAt(d, 0)}, kstk),
			xaAirLStSetDbg(st, []any{s, alAt(d, 1)}),
		)
	}
}

// `-g` twin of `xa-air-l-eval-cond`: lower a branch condition at its own line when it has one.
func xaDwsLEvalCond(test any, env any, trueBlk any, falseBlk any, allowT any, allowF any, kstk any, st any) any {
	d := xaAirLStDbg(st)
	s := func() any { if pairp(test) { return xaDwsLSrc(test, d) }; return nil }()
	if (s == nil) {
		return xaAirLEvalCondAt(test, env, trueBlk, falseBlk, allowT, allowF, kstk, st)
	} else {
		return xaAirLEvalCondAt(
			test,
			env,
			trueBlk,
			falseBlk,
			allowT,
			allowF,
			alCons([]any{alSym("dbg-src"), alAt(d, 0)}, kstk),
			xaAirLStSetDbg(st, []any{s, alAt(d, 1)}),
		)
	}
}

// Restore the current source position `src` saved by a `dbg-src` frame.
func xaDwsLRestore(st any, src any) any {
	d := xaAirLStDbg(st)
	if (d == nil) {
		return st
	} else {
		return xaAirLStSetDbg(st, []any{src, alAt(d, 1)})
	}
}

// Instruction `ins` stamped with the current position of debug slot `d` when it has no `src` yet.
func xaDwsLStamp(ins any, d any) any {
	isInst := func() any { if vecp(ins) { return alEq(alVecRef(ins, 0), alSym("air-inst")) }; return (pairp(ins) && alEq(alHead(ins), alSym("air-inst"))) }()
	if ((!alTruthy(isInst)) || (alAt(d, 0) == nil) || (!(xaAirInstSrc(ins) == nil))) {
		return ins
	} else {
		return xaAirMkInst(
			xaAirInstDsts(ins),
			xaAirInstOp(ins),
			xaAirInstArgs(ins),
			xaAirInstFacts(ins),
			alAt(d, 0),
			xaAirInstAttrs(ins),
		)
	}
}

// Terminator `term` stamped with the current position of debug slot `d` when it has no `src` yet.
func xaDwsLStampTerm(term any, d any) any {
	isTerm := func() any { if vecp(term) { return alEq(alVecRef(term, 0), alSym("air-term")) }; return (pairp(term) && alEq(alHead(term), alSym("air-term"))) }()
	if ((!alTruthy(isTerm)) || (alAt(d, 0) == nil) || (!(xaAirTermSrc(term) == nil))) {
		return term
	} else {
		return xaAirMkTerm(xaAirTermOp(term), xaAirTermArgs(term), alAt(d, 0), xaAirTermAttrs(term))
	}
}

// Compiler module `cmod` with an empty checkpoint list (unchanged when `-g` is off or the list is empty).
func xaDwsX64Reset(cmod any) any {
	d := xaCmodXcmdbg(cmod)
	if ((!vecp(d)) || (alAt(d, 2) == nil)) {
		return cmod
	} else {
		return xaCmodUpd(cmod, _dbg, []any{alAt(d, 0), alAt(d, 1), nil})
	}
}

// Codegen state `st` with a checkpoint for AIR-L instruction `i` of `insts` (unchanged without `-g` or position).
func xaDwsX64CkptAt(insts any, i any, st any) any {
	d := xaCmodXcmdbg(nth(2, st))
	if (!vecp(d)) {
		return st
	} else {
		src := xaAirInstSrc(xaAirVInstAt(insts, i))
		if (src == nil) {
			return st
		} else {
			return []any{
				nth(0, st),
				nth(1, st),
				xaCmodUpd(
					nth(2, st),
					_dbg,
					[]any{alAt(d, 0), alAt(d, 1), alCons([]any{nth(0, st), nth(1, st), src}, alAt(d, 2))},
				),
			}
		}
	}
}

// Checkpoint at the end of a block's separately lowered instructions: the first instruction fused into the
// terminator, when there is one.
func xaDwsX64CkptEnd(insts any, n any, st any) any {
	if ((!(vecp(xaCmodXcmdbg(nth(2, st))))) || (n >= xaAirVNinsts(insts))) {
		return st
	} else {
		return xaDwsX64CkptAt(insts, n, st)
	}
}

// `(instruction . src)` pairs of the reversed IR list `pos`, split by the checkpoints `ks` (latest first) whose
// list `w` (0 hot, 1 cold) marks where each one began; prepended to `acc` in program order.
func xaDwsX64Assign(pos any, ks any, w any, acc any) any {
	if ((ks == nil) || (!pairp(pos))) {
		return acc
	} else if alEq(pos, nth(w, alHead(ks))) {
		return xaDwsX64Assign(pos, alTail(ks), w, acc)
	} else {
		return xaDwsX64Assign(alTail(pos), ks, w, alCons(alCons(alHead(pos), nth(2, alHead(ks))), acc))
	}
}

// Bucket the `(instruction . src)` pairs `rev` (reverse program order) by instruction content.
func xaDwsX64Bucket(rev any, m any) any {
	if (rev == nil) {
		return m
	} else {
		ins := alHead(alHead(rev))
		return xaDwsX64Bucket(alTail(rev), alPut(m, ins, alCons(alHead(rev), alGet(m, ins))))
	}
}

// The content -> `(object . src)` map of one function's freshly lowered IR `st3`, or nil without `-g`.
func xaDwsX64Map(st3 any) any {
	d := xaCmodXcmdbg(nth(2, st3))
	if ((!vecp(d)) || (alAt(d, 2) == nil)) {
		return nil
	} else {
		hot := xaDwsX64Assign(nth(0, st3), alAt(d, 2), 0, nil)
		cold := xaDwsX64Assign(nth(1, st3), alAt(d, 2), 1, nil)
		return xaDwsX64Bucket(reverse(append(hot, cold)), map[any]any{})
	}
}

// Remove the entry for object `ins` from bucket `es`: `(src . remaining)`, or nil when absent.
func xaDwsTakeEq(es any, ins any, pre any) any {
	if (es == nil) {
		return nil
	} else if alEq(alHead(alHead(es)), ins) {
		return alCons(alTail(alHead(es)), xaRevPrepend(pre, alTail(es)))
	} else {
		return xaDwsTakeEq(alTail(es), ins, alCons(alHead(es), pre))
	}
}

// Final IR `ir` of function `fn-lbl` with its `xdbg_*` labels and, right after the entry label, the marker label
// `xdbg_<fn>_m` that tells the production peephole to look past them (`ir` unchanged when `dm` is nil).
func xaDwsX64Label(ir any, dm any, fnLbl any) any {
	if ((dm == nil) || (!pairp(ir))) {
		return ir
	} else {
		fl := func() any { if stringp(fnLbl) { return fnLbl }; return formatSexp(fnLbl) }()
		out := xaDwsX64LabelLoop(alTail(ir), dm, fl, nil, 0, nil)
		return alCons(alHead(ir), alCons([]any{0, xaDwJoin([]any{"xdbg_", fl, "_m"})}, out))
	}
}

// Walk the final IR, inserting a label wherever the instruction's position differs from `cur`. Never before a
// tail-call store (op 150): the encoder fuses it with the instruction before it unless a label intervenes.
func xaDwsX64LabelLoop(xs any, dm any, fl any, cur any, k any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		if ((!pairp(ins)) || alEq(alHead(ins), 0) || alEq(alHead(ins), 150)) {
			return xaDwsX64LabelLoop(alTail(xs), dm, fl, cur, k, alCons(ins, acc))
		} else {
			hit := xaDwsTakeEq(alGet(dm, ins), ins, nil)
			src := func() any { if (hit == nil) { return nil }; return alHead(hit) }()
			dm1 := func() any { if (hit == nil) { return dm }; return alPut(dm, ins, alTail(hit)) }()
			if ((src == nil) || alEq(src, cur)) {
				return xaDwsX64LabelLoop(alTail(xs), dm1, fl, cur, k, alCons(ins, acc))
			} else {
				return xaDwsX64LabelLoop(
					alTail(xs),
					dm1,
					fl,
					src,
					alWrap((k + 1)),
					alCons(ins, alCons([]any{0, xaDwJoin([]any{"xdbg_", fl, "_", alStr(k), "_", alStr(src)})}, acc)),
				)
			}
		}
	}
}

// True for a `-g` statement or marker label instruction.
func xaDwsDbgLabelP(ins any) any {
	return alAnd(
		pairp(ins),
		func() any {
			return alAnd(
				alEq(alHead(ins), 0),
				func() any {
					return alAnd(
						pairp(alTail(ins)),
						func() any {
							return alAnd(
								stringp(alHead(alTail(ins))),
								func() any {
									return xaDwPrefixP(alHead(alTail(ins)), "xdbg_")
								},
							)
						},
					)
				},
			)
		},
	)
}

// True when function IR `insts` carries `-g` statement labels (the marker label right after its entry label, which
// may follow an entry align16/align32).
func xaDwsIrMarkedP(insts any) any {
	if (pairp(insts) &&
		pairp(alHead(insts)) &&
		(alEqual(alHead(insts), []any{51}) || alEqual(alHead(insts), []any{191}))) {
		return xaDwsIrMarkedP(alTail(insts))
	} else {
		return alAnd(
			pairp(insts),
			func() any {
				return alAnd(pairp(alTail(insts)), func() any { return xaDwsDbgLabelP(alHead(alTail(insts))) })
			},
		)
	}
}

// Remove the statement labels of `xs`: `(stripped . anchors)`, anchors mapping instruction content to the
// `(object . labels)` entries (program order) of the instructions they preceded.
func xaDwsSplit(xs any, pend any, acc any, m any) any {
	if (xs == nil) {
		return alCons(reverse(acc), m)
	} else if alTruthy(xaDwsDbgLabelP(alHead(xs))) {
		return xaDwsSplit(alTail(xs), alCons(alHead(xs), pend), acc, m)
	} else if ((pend == nil) || (!pairp(alHead(xs))) || alEq(alHead(alHead(xs)), 0)) {
		return xaDwsSplit(alTail(xs), pend, alCons(alHead(xs), acc), m)
	} else {
		ins := alHead(xs)
		return xaDwsSplit(
			alTail(xs),
			nil,
			alCons(ins, acc),
			alPut(m, ins, append(alGet(m, ins), []any{alCons(ins, reverse(pend))})),
		)
	}
}

// Put the anchored labels of `m` back before their instruction objects in the peephole output `xs`.
func xaDwsMerge(xs any, m any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		if ((!pairp(ins)) || alEq(alHead(ins), 0)) {
			return xaDwsMerge(alTail(xs), m, alCons(ins, acc))
		} else {
			hit := xaDwsTakeEq(alGet(m, ins), ins, nil)
			if (hit == nil) {
				return xaDwsMerge(alTail(xs), m, alCons(ins, acc))
			} else {
				return xaDwsMerge(alTail(xs), alPut(m, ins, alTail(hit)), alCons(ins, xaRevPrepend(alHead(hit), acc)))
			}
		}
	}
}

// The `-O2` (`o2` true) or `-O1` production peephole of marked IR `insts`, statement labels kept in place.
func xaDwsPeep(insts any, o2 any) any {
	sp := xaDwsSplit(alTail(alTail(insts)), nil, nil, map[any]any{})
	plain := alCons(alHead(insts), alHead(sp))
	res := func() any { if alTruthy(o2) { return xaPeepholeO2(plain) }; return xaPeephole(plain) }()
	if pairp(res) {
		return alCons(alHead(res), alCons(alHead(alTail(insts)), xaDwsMerge(alTail(res), alTail(sp), nil)))
	} else {
		return res
	}
}

// Checkpoint at the end of an AArch64 block's separately lowered instructions: the first instruction fused into the
// terminator when present, else the terminator's own position.
func xaDwsA64CkptEnd(insts any, n any, term any, st any) any {
	d := xaCmodXcmdbg(nth(2, st))
	if (!vecp(d)) {
		return st
	} else {
		src := func() any {
			if ((n < xaAirVNinsts(insts)) && (!(xaAirInstSrc(xaAirVInstAt(insts, n)) == nil))) {
				return xaAirInstSrc(xaAirVInstAt(insts, n))
			} else if ((!(term == nil)) && (!(xaAirTermSrc(term) == nil))) {
				return xaAirTermSrc(term)
			} else {
				return nil
			}
		}()
		if (src == nil) {
			return st
		} else {
			return []any{
				nth(0, st),
				nth(1, st),
				xaCmodUpd(
					nth(2, st),
					_dbg,
					[]any{alAt(d, 0), alAt(d, 1), alCons([]any{nth(0, st), nth(1, st), src}, alAt(d, 2))},
				),
			}
		}
	}
}

// Store the freshly lowered AArch64 instruction -> position map `dm` in slot 2 of `cmod`'s `:dbg` vector so the
// post-peephole pass can attach `xdbg_*` labels without changing `xa-be-a64-emit-fn-body-ex`'s return shape.
func xaDwsA64SaveMap(cmod any, dm any) any {
	d := xaCmodXcmdbg(cmod)
	if (!vecp(d)) {
		return cmod
	} else {
		return xaCmodUpd(cmod, _dbg, []any{alAt(d, 0), alAt(d, 1), dm})
	}
}

// True for an AArch64 IR entry that is a label, alignment directive or inline data word rather than an instruction.
func xaDwsA64NonInsP(ins any) any {
	return alOr(
		(!pairp(ins)),
		func() any {
			return func() any {
				op := alHead(ins)
				return (alEq(op, alSym("lbl")) ||
					alEq(op, alSym("align8")) ||
					alEq(op, alSym("align16")) ||
					alEq(op, alSym("align32")) ||
					alEq(op, alSym("zeros")) ||
					alEq(op, alSym("u64")) ||
					alEq(op, alSym("u64-lbl")) ||
					alEq(op, alSym("bytes")) ||
					alEq(op, alSym("air-mark")))
			}()
		},
	)
}

// Final AArch64 IR `ir` of function `fn-lbl` with its zero-size `(lbl "xdbg_<fn>_<k>_<src>")` statement labels
// (`ir` unchanged when `-g` is off or `cmod` holds no instruction position map).
func xaDwsA64Label(ir any, cmod any, fnLbl any) any {
	d := xaCmodXcmdbg(cmod)
	if ((!vecp(d)) || (!(mapp(alAt(d, 2)))) || (!pairp(ir))) {
		return ir
	} else {
		fl := func() any { if stringp(fnLbl) { return fnLbl }; return formatSexp(fnLbl) }()
		return alCons(alHead(ir), xaDwsA64LabelLoop(alTail(ir), alAt(d, 2), fl, nil, 0, nil))
	}
}

// Walk final AArch64 IR, inserting `(lbl "xdbg_<fn>_<k>_<src>")` wherever the instruction's position changes.
func xaDwsA64LabelLoop(xs any, dm any, fl any, cur any, k any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		if alTruthy(xaDwsA64NonInsP(ins)) {
			return xaDwsA64LabelLoop(alTail(xs), dm, fl, cur, k, alCons(ins, acc))
		} else {
			hit := xaDwsTakeEq(alGet(dm, ins), ins, nil)
			src := func() any { if (hit == nil) { return nil }; return alHead(hit) }()
			dm1 := func() any { if (hit == nil) { return dm }; return alPut(dm, ins, alTail(hit)) }()
			if ((src == nil) || alEq(src, cur)) {
				return xaDwsA64LabelLoop(alTail(xs), dm1, fl, cur, k, alCons(ins, acc))
			} else {
				return xaDwsA64LabelLoop(
					alTail(xs),
					dm1,
					fl,
					src,
					alWrap((k + 1)),
					alCons(ins, alCons([]any{alSym("lbl"), xaDwJoin([]any{"xdbg_", fl, "_", alStr(k), "_", alStr(src)})}, acc)),
				)
			}
		}
	}
}

// Parse `xdbg_<fn>_<k>_<src>`: `(k . src)`, or nil for any other label.
func xaDwsParseLabel(l any) any {
	if (!(stringp(l) && alTruthy(xaDwPrefixP(l, "xdbg_")))) {
		return nil
	} else {
		u2 := xaDwsLastUs(l, alWrap((alLen(l) - 1)))
		u1 := func() any { if (u2 > 0) { return xaDwsLastUs(l, alWrap((u2 - 1))) }; return -1 }()
		if (u1 < 5) {
			return nil
		} else {
			k := xaDwDigits(alSub(l, alWrap((u1 + 1)), u2), 0)
			src := xaDwDigits(l, alWrap((u2 + 1)))
			if ((k == nil) || (src == nil)) {
				return nil
			} else {
				return alCons(k, src)
			}
		}
	}
}

// Index of the last `_` at or before `i`, or -1.
func xaDwsLastUs(s any, i any) any {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 95) {
		return i
	} else {
		return xaDwsLastUs(s, alWrap((i - 1)))
	}
}

// Address -> `(k . src)` map of the `xdbg_*` labels of `lbls` in `[lo, hi)`; at one address the label with the
// larger k (the later one, which the following bytes belong to) wins.
func xaDwsLabelMap(lbls any, tbl any, lo any, hi any, m any) any {
	if (lbls == nil) {
		return m
	} else {
		l := alHead(lbls)
		ks := xaDwsParseLabel(l)
		a := func() any { if (ks == nil) { return nil }; return xaDwLblAddr(alGet(tbl, l)) }()
		old := func() any { if numberp(a) { return alGet(m, a) }; return nil }()
		return xaDwsLabelMap(
			alTail(lbls),
			tbl,
			lo,
			hi,
			func() any { if (numberp(a) && (a >= lo) && (a < hi) && ((old == nil) || (alHead(ks) > alHead(old)))) { return alPut(m, a, ks) }; return m }(),
		)
	}
}

// Ascending `(addr . src)` statement rows from the final label table `tbl`, code range `[lo, hi)`.
func xaDwsLabelRows(tbl any, lo any, hi any) any {
	m := xaDwsLabelMap(mapKeys(tbl), tbl, lo, hi, map[any]any{})
	return xaDwsRowsOf(xaDwcIsort(mapKeys(m)), m, nil)
}

// `(addr . src)` of the ascending addresses `as` from the address -> `(k . src)` map `m`.
func xaDwsRowsOf(as any, m any, acc any) any {
	if (as == nil) {
		return reverse(acc)
	} else {
		return xaDwsRowsOf(alTail(as), m, alCons(alCons(alHead(as), alTail(alGet(m, alHead(as)))), acc))
	}
}

