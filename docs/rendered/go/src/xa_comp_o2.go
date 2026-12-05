// [Alien pure view (go) | 487 fns, 0 structs | 0 effectful]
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
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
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

// Pushes `case` clause bodies onto the lexical-aware variable-use stack while skipping datum keys.
func xaEuvPushCase(cls any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		return xaEuvPushCase(alTail(cls), xaRevPrepend(alTail(cl), stk))
	}
}

// Checks whether a variable name appears in a binder symbol list (`mv-let`/`lambda`) so shadowing stops search.
func xaEuvSymInListP(syms any, vname any) any {
	if (syms == nil) {
		return nil
	} else if alEqual(alStr(alHead(syms)), vname) {
		return true
	} else {
		return xaEuvSymInListP(alTail(syms), vname)
	}
}

// Checks whether a `let` binding list shadows `vname` in its body.
func xaEuvBndsHasP(bnds any, vname any) any {
	if (bnds == nil) {
		return nil
	} else {
		b := alHead(bnds)
		if (pairp(b) && alEqual(alStr(xaMacBndVar(b)), vname)) {
			return true
		} else {
			return xaEuvBndsHasP(alTail(bnds), vname)
		}
	}
}

// Queues `let*` initializer RHSs and body onto the variable-use stack, stopping once a binding shadows `vname`.
func xaEuvPushLetstar(bnds any, body any, stk any, vname any) any {
	if (bnds == nil) {
		return xaRevPrepend(body, stk)
	} else {
		b := alHead(bnds)
		s1 := alCons(nth(1, b), stk)
		if (pairp(b) && alEqual(alStr(xaMacBndVar(b)), vname)) {
			return s1
		} else {
			return xaEuvPushLetstar(alTail(bnds), body, s1, vname)
		}
	}
}

// Lexical-scope-aware explicit-stack scan testing whether `vname` occurs free in any queued expression.
func xaEuvLoop(stk any, vname any) any {
	if (stk == nil) {
		return nil
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if symbolp(expr) {
			if alEqual(alStr(expr), vname) {
				return true
			} else {
				return xaEuvLoop(rem, vname)
			}
		} else if (pairp(expr) == nil) {
			return xaEuvLoop(rem, vname)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaEuvLoop(xaRevPrepend(expr, rem), vname)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaEuvLoop(rem, vname)
				} else if alEqual(hn, "let") {
					bnds := alHead(args)
					s1 := xaPushMcRhss(bnds, rem)
					if alTruthy(xaEuvBndsHasP(bnds, vname)) {
						return xaEuvLoop(s1, vname)
					} else {
						return xaEuvLoop(xaRevPrepend(alTail(args), s1), vname)
					}
				} else if alEqual(hn, "let*") {
					return xaEuvLoop(xaEuvPushLetstar(alHead(args), alTail(args), rem, vname), vname)
				} else if alEqual(hn, "mv-let") {
					s1 := alCons(nth(1, args), rem)
					if alTruthy(xaEuvSymInListP(alHead(args), vname)) {
						return xaEuvLoop(s1, vname)
					} else {
						return xaEuvLoop(xaRevPrepend(alTail(alTail(args)), s1), vname)
					}
				} else if alEqual(hn, "lambda") {
					if alTruthy(xaEuvSymInListP(alHead(args), vname)) {
						return xaEuvLoop(rem, vname)
					} else {
						return xaEuvLoop(xaRevPrepend(alTail(args), rem), vname)
					}
				} else if alEqual(hn, "case") {
					return xaEuvLoop(alCons(alHead(args), xaEuvPushCase(alTail(args), rem)), vname)
				} else if alEqual(hn, "cond") {
					return xaEuvLoop(xaLeafCondPush(args, rem), vname)
				} else if alEqual(hn, "__xa_setq") {
					if alEqual(alStr(alHead(args)), vname) {
						return true
					} else {
						return xaEuvLoop(alCons(nth(1, args), rem), vname)
					}
				} else if alEqual(hn, "__xa_uniq") {
					return xaEuvLoop(
						func() any { if pairp(alTail(args)) { return alCons(nth(1, args), rem) }; return rem }(),
						vname,
					)
				} else if (alEqual(hn, "if") ||
					alEqual(hn, "and") ||
					alEqual(hn, "or") ||
					alEqual(hn, "progn") ||
					alEqual(hn, "__xa_while") ||
					alEqual(hn, "catch-return") ||
					alEqual(hn, "return-val") ||
					alEqual(hn, "values") ||
					alEqual(hn, "with-arena")) {
					return xaEuvLoop(xaRevPrepend(args, rem), vname)
				} else if alEqual(hn, vname) {
					return true
				} else {
					return xaEuvLoop(xaRevPrepend(args, rem), vname)
				}
			}
		}
	}
}

// Entry point testing whether `vname` is referenced free anywhere in an expression list (respecting shadowing).
func xaExprsUseVarP(exprs any, vname any) any {
	return xaEuvLoop(exprs, vname)
}

// Queues `let*` initializers with incrementally extended shadowing sets during parameter-use counting.
func xaO2OrdPushLetstar(bnds any, shad any, stk any) any {
	if (bnds == nil) {
		return alCons(shad, stk)
	} else {
		b := alHead(bnds)
		s1 := alCons(alCons(nth(1, b), shad), stk)
		nshad := func() any { if pairp(b) { return xaAvlPut(alStr(xaMacBndVar(b)), true, shad) }; return shad }()
		return xaO2OrdPushLetstar(alTail(bnds), nshad, s1)
	}
}

// Extracts the ordered list of initializer RHS expressions from a `let` binding list.
func xaO2CollectRhss(bnds any, acc any) any {
	if (bnds == nil) {
		return reverse(acc)
	} else {
		return xaO2CollectRhss(alTail(bnds), alCons(nth(1, alHead(bnds)), acc))
	}
}

// Control-flow and dynamic-call heads (`lambda`, `__xa_setq`, `__xa_while`, `with-arena`, `catch-return`,
// `funcall`) barred from `-O2` inlining.
func xaO2InlineBannedHeadP(hname any) any {
	if (alEqual(hname, "lambda") ||
		alEqual(hname, "__xa_setq") ||
		alEqual(hname, "__xa_while") ||
		alEqual(hname, "with-arena")) {
		return true
	} else {
		return (alEqual(hname, "catch-return") || alEqual(hname, "return-val") || alEqual(hname, "funcall"))
	}
}

// Bounded explicit-stack analyzer counting AST nodes (<=95), self-calls, and user calls for `-O2` inline heuristics.
func xaO2InlineAstLoop(stk any, fname any, funs any, nodes any, selfcnt any, ucnt any) any {
	if (nodes > 95) {
		return nil
	} else if (stk == nil) {
		return []any{nodes, selfcnt, ucnt}
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		nn := (nodes + 1)
		if (nn > 95) {
			return nil
		} else if symbolp(expr) {
			if alEqual(alStr(expr), fname) {
				return nil
			} else {
				return xaO2InlineAstLoop(rem, fname, funs, nn, selfcnt, ucnt)
			}
		} else if (pairp(expr) == nil) {
			return xaO2InlineAstLoop(rem, fname, funs, nn, selfcnt, ucnt)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2InlineAstLoop(xaRevPrepend(expr, rem), fname, funs, nn, selfcnt, ucnt)
			} else {
				hname := alStr(hd)
				if alEqual(hname, fname) {
					return xaO2InlineAstLoop(xaRevPrepend(args, rem), fname, funs, nn, (selfcnt + 1), ucnt)
				} else if alEqual(hname, "__xa_vec_lit") {
					return nil
				} else if alEqual(hname, "quote") {
					if alTruthy(xaInlineCompoundQuoteP(args)) {
						return nil
					} else {
						return xaO2InlineAstLoop(rem, fname, funs, nn, selfcnt, ucnt)
					}
				} else if alTruthy(xaO2InlineBannedHeadP(hname)) {
					return nil
				} else if (alEqual(hname, "let") || alEqual(hname, "let*")) {
					s1 := xaPushMcRhss(alHead(args), rem)
					return xaO2InlineAstLoop(xaRevPrepend(alTail(args), s1), fname, funs, nn, selfcnt, ucnt)
				} else if alEqual(hname, "case") {
					return xaO2InlineAstLoop(
						alCons(alHead(args), xaRefScanPushCase(alTail(args), rem)),
						fname,
						funs,
						nn,
						selfcnt,
						ucnt,
					)
				} else if alEqual(hname, "mv-let") {
					return xaO2InlineAstLoop(xaRevPrepend(alTail(args), rem), fname, funs, nn, selfcnt, ucnt)
				} else if alEqual(hname, "cond") {
					return xaO2InlineAstLoop(xaLeafCondPush(args, rem), fname, funs, nn, selfcnt, ucnt)
				} else {
					nuc := func() any { if (xaSbGet(hname, funs) == nil) { return ucnt }; return (ucnt + 1) }()
					return xaO2InlineAstLoop(xaRevPrepend(args, rem), fname, funs, nn, selfcnt, nuc)
				}
			}
		}
	}
}

// Increments a function's external (non-self) call-site count in the `-O2` inline cost table.
func xaO2CcInc(nm any, cnts any) any {
	hit := xaSbGetVal(nm, cnts)
	return xaSbPut(nm, func() any { if (hit == nil) { return 1 }; return (hit + 1) }(), cnts)
}

// Reads a function's tallied external call-site count (defaulting to 0).
func xaO2CcGet(nm any, cnts any) any {
	hit := xaSbGetVal(nm, cnts)
	if (hit == nil) {
		return 0
	} else {
		return hit
	}
}

// Explicit-stack call-site counter tallying non-self direct calls to every user function for `-O2` inline budgeting.
func xaO2CcScan(stk any, curfn any, funs any, cnts any) any {
	if (stk == nil) {
		return cnts
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if (pairp(expr) == nil) {
			return xaO2CcScan(rem, curfn, funs, cnts)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2CcScan(xaRevPrepend(expr, rem), curfn, funs, cnts)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2CcScan(rem, curfn, funs, cnts)
				} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
					s1 := xaPushMcRhss(alHead(args), rem)
					return xaO2CcScan(xaRevPrepend(alTail(args), s1), curfn, funs, cnts)
				} else if alEqual(hn, "case") {
					return xaO2CcScan(alCons(alHead(args), xaRefScanPushCase(alTail(args), rem)), curfn, funs, cnts)
				} else if alEqual(hn, "mv-let") {
					return xaO2CcScan(xaRevPrepend(alTail(args), rem), curfn, funs, cnts)
				} else if alEqual(hn, "cond") {
					return xaO2CcScan(xaLeafCondPush(args, rem), curfn, funs, cnts)
				} else if alEqual(hn, "lambda") {
					return xaO2CcScan(xaRevPrepend(alTail(args), rem), curfn, funs, cnts)
				} else {
					ncnts := func() any { if ((!(alEqual(hn, curfn))) && alTruthy(xaSbHasP(hn, funs))) { return xaO2CcInc(hn, cnts) }; return cnts }()
					return xaO2CcScan(xaRevPrepend(args, rem), curfn, funs, ncnts)
				}
			}
		}
	}
}

// Aggregates external call-site counts across all functions in the module.
func xaO2CcDefuns(names any, funs any, cnts any) any {
	if (names == nil) {
		return cnts
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		ncnts := xaO2CcScan(nth(3, frec), fn, funs, cnts)
		return xaO2CcDefuns(alTail(names), funs, ncnts)
	}
}

// Predicate checking whether an AST node is a symbol matching `vname`.
func xaO2IsVarP(expr any, vname any) any {
	return (symbolp(expr) && alEqual(alStr(expr), vname))
}

// Recognizes a 3-argument `(slice s i j)` call and returns its argument list for slice deforestation analysis.
func xaO2SliceCallP(expr any) any {
	if (pairp(expr) == nil) {
		return nil
	} else {
		hd := alHead(expr)
		if (symbolp(hd) && alEqual(alStr(hd), "slice") && alEqual(xaListLen(alTail(expr)), 3)) {
			return alTail(expr)
		} else {
			return nil
		}
	}
}

// Verifies a slice operand is a number or an unmutated, non-global lexical variable safe to sink across code.
func xaO2SimpleImmP(x any, slname any, mset any, globs any, lex any) any {
	if numberp(x) {
		return true
	} else if symbolp(x) {
		nm := alStr(x)
		if (alEqual(nm, slname) || alEqual(nm, "t") || alEqual(nm, "nil")) {
			return nil
		} else {
			return (((xaSbHasP(nm, lex) == nil) == nil) &&
				(xaSbHasP(nm, mset) == nil) &&
				(xaSbHasP(stringDowncase(nm), globs) == nil))
		}
	} else {
		return nil
	}
}

// Extracts the string name of a symbol operand (or nil for numeric immediates) for shadowing checks.
func xaO2ImmName(x any) any {
	if symbolp(x) {
		return alStr(x)
	} else {
		return nil
	}
}

// Tests whether any of the slice's base string or index variables `(sn in jn)` has been shadowed in `shad`.
func xaO2AnyShadP(shad any, sn any, in any, jn any) any {
	if (alTruthy(sn) && (!(xaSbHasP(sn, shad) == nil))) {
		return true
	} else if (alTruthy(in) && (!(xaSbHasP(in, shad) == nil))) {
		return true
	} else {
		return alAnd(jn, func() any { return (!(xaSbHasP(jn, shad) == nil)) })
	}
}

// Adds one newly bound variable name to both the immediate-shadow and op-shadow sets of slice escape analysis.
func xaO2ScAddOne(nm any, shads any) any {
	return alCons(xaAvlPut(nm, true, alHead(shads)), xaAvlPut(nm, true, alTail(shads)))
}

// Adds a list of bound variable symbols to both shadow sets of slice escape analysis.
func xaO2ScAddList(syms any, shads any) any {
	return alCons(xaSymSetAddList(syms, alHead(shads)), xaSymSetAddList(syms, alTail(shads)))
}

// Verifies all elements of a binder list are bare symbols before slice escape traversal.
func xaO2ScAllSymsP(xs any) any {
	if (xs == nil) {
		return true
	} else if symbolp(alHead(xs)) {
		return xaO2ScAllSymsP(alTail(xs))
	} else {
		return nil
	}
}

// Verifies every `let` binding pair is well-formed with a symbol binder during slice escape analysis.
func xaO2ScLetBndsOkP(bnds any) any {
	if (bnds == nil) {
		return true
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b)) && symbolp(xaMacBndVar(b))) {
			return xaO2ScLetBndsOkP(alTail(bnds))
		} else {
			return nil
		}
	}
}

// Sequentially combines two `(escape-count . must-check-mode)` results, rejecting if escaping uses exceed 1.
func xaO2ScSeqComb(r1 any, r2 any) any {
	if ((r1 == nil) || (r2 == nil)) {
		return nil
	} else {
		cnt := (alHead(r1) + alHead(r2))
		if (cnt > 1) {
			return nil
		} else {
			m1 := alTail(r1)
			return alCons(cnt, func() any {
				if alEqual(m1, 2) {
					return 2
				} else if alEqual(m1, 1) {
					return alTail(r2)
				} else {
					return 0
				}
			}())
		}
	}
}

// Branch-joins two slice escape results taking max escape count and min must-check guarantee (`0`=may-skip,
// `1`=not-checked, `2`=must-check).
func xaO2ScBrComb(r1 any, r2 any) any {
	if ((r1 == nil) || (r2 == nil)) {
		return nil
	} else {
		c1 := alHead(r1)
		c2 := alHead(r2)
		m1 := alTail(r1)
		m2 := alTail(r2)
		return alCons(func() any { if (c1 > c2) { return c1 }; return c2 }(), func() any { if (m1 < m2) { return m1 }; return m2 }())
	}
}

// Evaluates a sequence of subexpressions in slice escape analysis, downgrading must-check mode on non-trap-free calls.
func xaO2ScSeq(xs any, acc any, shads any, inLam any, isCall any, isTf any, kstk any, slname any, sn any, in any, jn any) any {
	if (xs == nil) {
		res := func() any {
			if alTruthy(isCall) {
				return alCons(alHead(acc), func() any {
					if alEqual(alTail(acc), 2) {
						return 2
					} else if (alEqual(alTail(acc), 1) && alTruthy(isTf)) {
						return 1
					} else {
						return 0
					}
				}())
			} else {
				return acc
			}
		}()
		return xaO2ScCont(res, kstk, slname, sn, in, jn)
	} else {
		return xaO2ScEval(
			alHead(xs),
			shads,
			inLam,
			alCons([]any{0, acc, alTail(xs), shads, inLam, isCall, isTf}, kstk),
			slname,
			sn,
			in,
			jn,
		)
	}
}

// Slice escape analysis dispatcher for `cond`, tracking default-clause presence to preserve must-check soundness.
func xaO2ScCond(cls any, shads any, inLam any, kstk any, slname any, sn any, in any, jn any) any {
	if (cls == nil) {
		return xaO2ScCont(alCons(0, 1), kstk, slname, sn, in, jn)
	} else {
		cl0 := alHead(cls)
		if (pairp(cl0) == nil) {
			return nil
		} else {
			isdef := alAnd(
				(alTail(cls) == nil),
				func() any {
					return xaCondIsDefaultP(alHead(cl0), xaAvlGet("t", alTail(shads)))
				},
			)
			return xaO2ScEval(
				alHead(cl0),
				shads,
				inLam,
				alCons([]any{7, alTail(cl0), alTail(cls), isdef, shads, inLam}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		}
	}
}

// Joins slice escape results across `case` arms, combining with `(0 . 1)` when no default arm guarantees coverage.
func xaO2ScCaseCls(cls any, acc any, hasdef any, shads any, inLam any, kstk any, slname any, sn any, in any, jn any) any {
	if (cls == nil) {
		res := func() any {
			if (acc == nil) {
				return alCons(0, 1)
			} else if alTruthy(hasdef) {
				return acc
			} else {
				return xaO2ScBrComb(acc, alCons(0, 1))
			}
		}()
		return xaO2ScCont(res, kstk, slname, sn, in, jn)
	} else {
		cl0 := alHead(cls)
		if ((pairp(cl0) == nil) || (pairp(alTail(cl0)) == nil)) {
			return nil
		} else {
			nd := alOr(hasdef, func() any { return xaCaseIsDefHeadP(alHead(cl0)) })
			return xaO2ScSeq(
				alTail(cl0),
				alCons(0, 1),
				shads,
				inLam,
				nil,
				nil,
				alCons([]any{10, acc, alTail(cls), nd, shads, inLam}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		}
	}
}

// Threads sequential binding shadowing and escape counts across `let*` bindings and body during slice analysis.
func xaO2ScLetstar(acc any, bnds any, body any, shads any, inLam any, kstk any, slname any, sn any, in any, jn any) any {
	if (bnds == nil) {
		return xaO2ScSeq(
			body,
			alCons(0, 1),
			shads,
			inLam,
			nil,
			nil,
			alCons([]any{4, acc}, kstk),
			slname,
			sn,
			in,
			jn,
		)
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (pairp(alTail(b0)) == nil) || (symbolp(xaMacBndVar(b0)) == nil)) {
			return nil
		} else {
			nshads := xaO2ScAddOne(alStr(xaMacBndVar(b0)), shads)
			return xaO2ScEval(
				nth(1, b0),
				shads,
				inLam,
				alCons([]any{11, acc, alTail(bnds), body, nshads, inLam}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		}
	}
}

// Recognizes deforestable slice consumers (`slice-to-symbol`, `slice-to-string`, `sym`, `str`,
// `map-get`/`get` key, `slice-eq`).
func xaO2ScConsumerP(hn any, args any, slname any, immShad any, opShad any) any {
	if ((!(xaO2ShadowedP(hn, opShad) == nil)) || (!(xaSbHasP(slname, immShad) == nil))) {
		return nil
	} else {
		argc := xaListLen(args)
		if (alEqual(argc, 1) &&
			(alEqual(hn, "slice-to-symbol") ||
				alEqual(hn, "slice-to-string") ||
				alEqual(hn, "sym") ||
				alEqual(hn, "str"))) {
			return xaO2IsVarP(alHead(args), slname)
		} else if (alEqual(argc, 2) && (alEqual(hn, "map-get") || alEqual(hn, "get"))) {
			return xaO2IsVarP(nth(1, args), slname)
		} else if (alEqual(argc, 2) && alEqual(hn, "slice-eq")) {
			return alOr(xaO2IsVarP(alHead(args), slname), func() any { return xaO2IsVarP(nth(1, args), slname) })
		} else {
			return nil
		}
	}
}

// Analyzes a deforestable slice consumer, ensuring `sn`/`in`/`jn` are unshadowed and marking guaranteed
// bounds-check (`mode=2`).
func xaO2ScConsumer(hn any, args any, shads any, inLam any, kstk any, slname any, sn any, in any, jn any) any {
	immShad := alHead(shads)
	if (alTruthy(inLam) || alTruthy(xaO2AnyShadP(immShad, sn, in, jn))) {
		return nil
	} else if (alEqual(hn, "slice-to-symbol") ||
		alEqual(hn, "slice-to-string") ||
		alEqual(hn, "sym") ||
		alEqual(hn, "str")) {
		return xaO2ScCont(alCons(0, 2), kstk, slname, sn, in, jn)
	} else if (alEqual(hn, "map-get") || alEqual(hn, "get")) {
		return xaO2ScEval(alHead(args), shads, inLam, alCons([]any{12}, kstk), slname, sn, in, jn)
	} else if alTruthy(xaO2IsVarP(alHead(args), slname)) {
		return xaO2ScEval(nth(1, args), shads, inLam, alCons([]any{12}, kstk), slname, sn, in, jn)
	} else {
		return xaO2ScEval(alHead(args), shads, inLam, alCons([]any{12}, kstk), slname, sn, in, jn)
	}
}

// Explicit-stack slice escape analyzer determining whether a `(slice s i j)` binding can be deforested or
// sunk to <=1 escaping use.
func xaO2ScEval(expr any, shads any, inLam any, kstk any, slname any, sn any, in any, jn any) any {
	immShad := alHead(shads)
	opShad := alTail(shads)
	if symbolp(expr) {
		if (alEqual(alStr(expr), slname) && (xaSbHasP(slname, immShad) == nil)) {
			if (alTruthy(inLam) ||
				alTruthy(xaO2AnyShadP(immShad, sn, in, jn)) ||
				(!(xaO2ShadowedP("slice", opShad) == nil))) {
				return nil
			} else {
				return xaO2ScCont(alCons(1, 2), kstk, slname, sn, in, jn)
			}
		} else {
			return xaO2ScCont(alCons(0, 1), kstk, slname, sn, in, jn)
		}
	} else if (pairp(expr) == nil) {
		return xaO2ScCont(alCons(0, 1), kstk, slname, sn, in, jn)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaO2ScSeq(expr, alCons(0, 1), shads, inLam, true, nil, kstk, slname, sn, in, jn)
		} else {
			hn := alStr(hd)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaO2ScCont(alCons(0, 1), kstk, slname, sn, in, jn)
			} else if (alEqual(hn, slname) && (xaSbHasP(slname, immShad) == nil)) {
				return nil
			} else if alTruthy(xaO2ScConsumerP(hn, args, slname, immShad, opShad)) {
				return xaO2ScConsumer(hn, args, shads, inLam, kstk, slname, sn, in, jn)
			} else {
				return xaO2ScForm(hn, args, shads, inLam, kstk, slname, sn, in, jn)
			}
		}
	}
}

// Special-form dispatcher for `-O2` slice escape analysis across branches, `let*`, `mv-let`, `lambda`, and calls.
func xaO2ScForm(hn any, args any, shads any, inLam any, kstk any, slname any, sn any, in any, jn any) any {
	immShad := alHead(shads)
	opShad := alTail(shads)
	if alEqual(hn, "if") {
		argc := xaListLen(args)
		if alEqual(argc, 2) {
			return xaO2ScEval(
				alHead(args),
				shads,
				inLam,
				alCons([]any{1, nth(1, args), nil, nil, shads, inLam}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		} else if alEqual(argc, 3) {
			return xaO2ScEval(
				alHead(args),
				shads,
				inLam,
				alCons([]any{1, nth(1, args), nth(2, args), true, shads, inLam}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		} else {
			return nil
		}
	} else if alEqual(hn, "progn") {
		return xaO2ScSeq(args, alCons(0, 1), shads, inLam, nil, nil, kstk, slname, sn, in, jn)
	} else if (alEqual(hn, "and") || alEqual(hn, "or")) {
		if (args == nil) {
			return xaO2ScCont(alCons(0, 1), kstk, slname, sn, in, jn)
		} else if (alTail(args) == nil) {
			return xaO2ScEval(alHead(args), shads, inLam, kstk, slname, sn, in, jn)
		} else {
			return xaO2ScEval(
				alHead(args),
				shads,
				inLam,
				alCons([]any{6, alCons(alSym(hn), alTail(args)), shads, inLam}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		}
	} else if alEqual(hn, "cond") {
		return xaO2ScCond(args, shads, inLam, kstk, slname, sn, in, jn)
	} else if alEqual(hn, "case") {
		if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
			return nil
		} else {
			return xaO2ScEval(
				alHead(args),
				shads,
				inLam,
				alCons([]any{9, alTail(args), shads, inLam}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		}
	} else if alEqual(hn, "let") {
		if ((pairp(args) == nil) ||
			(pairp(alTail(args)) == nil) ||
			(xaO2ScLetBndsOkP(alHead(args)) == nil)) {
			return nil
		} else {
			bnds := alHead(args)
			nshads := xaO2ScAddList(xaO2LetBndNames(bnds, nil), shads)
			return xaO2ScSeq(
				xaO2CollectRhss(bnds, nil),
				alCons(0, 1),
				shads,
				inLam,
				nil,
				nil,
				alCons([]any{5, alTail(args), nshads, inLam}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		}
	} else if alEqual(hn, "let*") {
		if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
			return nil
		} else {
			return xaO2ScLetstar(alCons(0, 1), alHead(args), alTail(args), shads, inLam, kstk, slname, sn, in, jn)
		}
	} else if alEqual(hn, "mv-let") {
		if ((pairp(args) == nil) ||
			(pairp(alTail(args)) == nil) ||
			(pairp(alTail(alTail(args))) == nil) ||
			(xaO2ScAllSymsP(alHead(args)) == nil)) {
			return nil
		} else {
			nshads := xaO2ScAddList(alHead(args), shads)
			return xaO2ScEval(
				nth(1, args),
				shads,
				inLam,
				alCons([]any{5, alTail(alTail(args)), nshads, inLam}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		}
	} else if alEqual(hn, "lambda") {
		if ((pairp(args) == nil) || (xaO2ScAllSymsP(alHead(args)) == nil)) {
			return nil
		} else {
			nshads := xaO2ScAddList(alHead(args), shads)
			return xaO2ScSeq(
				alTail(args),
				alCons(0, 1),
				nshads,
				true,
				nil,
				nil,
				alCons([]any{13}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		}
	} else if (alEqual(hn, "__xa_while") || alEqual(hn, "with-arena")) {
		return nil
	} else if alEqual(hn, "__xa_uniq") {
		if pairp(alTail(args)) {
			return xaO2ScEval(nth(1, args), shads, inLam, kstk, slname, sn, in, jn)
		} else {
			return nil
		}
	} else if (alEqual(hn, "catch-return") || alEqual(hn, "return-val")) {
		if (pairp(args) == nil) {
			return nil
		} else {
			return xaO2ScSeq(
				alTail(args),
				alCons(0, 1),
				shads,
				true,
				nil,
				nil,
				alCons([]any{14}, kstk),
				slname,
				sn,
				in,
				jn,
			)
		}
	} else if alEqual(hn, "__xa_setq") {
		if ((pairp(args) == nil) || (symbolp(alHead(args)) == nil) || (pairp(alTail(args)) == nil)) {
			return nil
		} else if (alEqual(alStr(alHead(args)), slname) && (xaSbHasP(slname, immShad) == nil)) {
			return nil
		} else {
			return xaO2ScSeq(alTail(args), alCons(0, 1), shads, inLam, true, nil, kstk, slname, sn, in, jn)
		}
	} else if alEqual(hn, "values") {
		return xaO2ScSeq(args, alCons(0, 1), shads, inLam, true, true, kstk, slname, sn, in, jn)
	} else {
		istf := alAnd(
			(xaO2ShadowedP(hn, opShad) == nil),
			func() any {
				return xaO2TrapfreeOpP(hn, xaListLen(args))
			},
		)
		return xaO2ScSeq(args, alCons(0, 1), shads, inLam, true, istf, kstk, slname, sn, in, jn)
	}
}

// Continuation machine for `xa-o2-sc-eval` combining sequential and branch `(escape-count . must-check)` summaries.
func xaO2ScCont(val any, kstk any, slname any, sn any, in any, jn any) any {
	if (val == nil) {
		return nil
	} else if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			nacc := xaO2ScSeqComb(nth(1, fr), val)
			if (nacc == nil) {
				return nil
			} else {
				todo := nth(2, fr)
				if (todo == nil) {
					res := func() any {
						if alTruthy(nth(5, fr)) {
							return alCons(alHead(nacc), func() any {
								if alEqual(alTail(nacc), 2) {
									return 2
								} else if (alEqual(alTail(nacc), 1) && alTruthy(nth(6, fr))) {
									return 1
								} else {
									return 0
								}
							}())
						} else {
							return nacc
						}
					}()
					return xaO2ScCont(res, rem, slname, sn, in, jn)
				} else {
					return xaO2ScEval(
						alHead(todo),
						nth(3, fr),
						nth(4, fr),
						alCons([]any{0, nacc, alTail(todo), nth(3, fr), nth(4, fr), nth(5, fr), nth(6, fr)}, rem),
						slname,
						sn,
						in,
						jn,
					)
				}
			}
		} else if alEqual(kind, 1) {
			if (nth(3, fr) == nil) {
				return xaO2ScEval(nth(1, fr), nth(4, fr), nth(5, fr), alCons([]any{15, val}, rem), slname, sn, in, jn)
			} else {
				return xaO2ScEval(
					nth(1, fr),
					nth(4, fr),
					nth(5, fr),
					alCons([]any{2, val, nth(2, fr), nth(4, fr), nth(5, fr)}, rem),
					slname,
					sn,
					in,
					jn,
				)
			}
		} else if alEqual(kind, 2) {
			return xaO2ScEval(
				nth(2, fr),
				nth(3, fr),
				nth(4, fr),
				alCons([]any{3, nth(1, fr), val}, rem),
				slname,
				sn,
				in,
				jn,
			)
		} else if alEqual(kind, 3) {
			return xaO2ScCont(xaO2ScSeqComb(nth(1, fr), xaO2ScBrComb(nth(2, fr), val)), rem, slname, sn, in, jn)
		} else if alEqual(kind, 4) {
			return xaO2ScCont(xaO2ScSeqComb(nth(1, fr), val), rem, slname, sn, in, jn)
		} else if alEqual(kind, 5) {
			return xaO2ScSeq(
				nth(1, fr),
				alCons(0, 1),
				nth(2, fr),
				nth(3, fr),
				nil,
				nil,
				alCons([]any{4, val}, rem),
				slname,
				sn,
				in,
				jn,
			)
		} else if alEqual(kind, 6) {
			return xaO2ScEval(nth(1, fr), nth(2, fr), nth(3, fr), alCons([]any{15, val}, rem), slname, sn, in, jn)
		} else if alEqual(kind, 7) {
			if alTruthy(nth(3, fr)) {
				return xaO2ScSeq(
					nth(1, fr),
					alCons(0, 1),
					nth(4, fr),
					nth(5, fr),
					nil,
					nil,
					alCons([]any{4, val}, rem),
					slname,
					sn,
					in,
					jn,
				)
			} else {
				return xaO2ScSeq(
					nth(1, fr),
					alCons(0, 1),
					nth(4, fr),
					nth(5, fr),
					nil,
					nil,
					alCons([]any{8, val, nth(2, fr), nth(4, fr), nth(5, fr)}, rem),
					slname,
					sn,
					in,
					jn,
				)
			}
		} else if alEqual(kind, 8) {
			return xaO2ScCond(
				nth(2, fr),
				nth(3, fr),
				nth(4, fr),
				alCons([]any{3, nth(1, fr), val}, rem),
				slname,
				sn,
				in,
				jn,
			)
		} else if alEqual(kind, 9) {
			return xaO2ScCaseCls(
				nth(1, fr),
				nil,
				nil,
				nth(2, fr),
				nth(3, fr),
				alCons([]any{4, val}, rem),
				slname,
				sn,
				in,
				jn,
			)
		} else if alEqual(kind, 10) {
			nacc := func() any { if (nth(1, fr) == nil) { return val }; return xaO2ScBrComb(nth(1, fr), val) }()
			if (nacc == nil) {
				return nil
			} else {
				return xaO2ScCaseCls(nth(2, fr), nacc, nth(3, fr), nth(4, fr), nth(5, fr), rem, slname, sn, in, jn)
			}
		} else if alEqual(kind, 11) {
			nacc := xaO2ScSeqComb(nth(1, fr), val)
			if (nacc == nil) {
				return nil
			} else {
				return xaO2ScLetstar(nacc, nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), rem, slname, sn, in, jn)
			}
		} else if alEqual(kind, 12) {
			return xaO2ScCont(xaO2ScSeqComb(val, alCons(0, 2)), rem, slname, sn, in, jn)
		} else if alEqual(kind, 13) {
			return xaO2ScCont(alCons(alHead(val), 1), rem, slname, sn, in, jn)
		} else if alEqual(kind, 14) {
			return xaO2ScCont(alCons(alHead(val), 0), rem, slname, sn, in, jn)
		} else {
			return xaO2ScCont(xaO2ScSeqComb(nth(1, fr), xaO2ScBrComb(val, alCons(0, 1))), rem, slname, sn, in, jn)
		}
	}
}

// Explicit-stack list rewriter used during `-O2` slice deforestation and slice sinking.
func xaO2SrwList(xs any, shads any, kstk any, slname any, s any, i any, j any) any {
	if (xs == nil) {
		return xaO2SrwCont(nil, kstk, slname, s, i, j)
	} else {
		return xaO2SrwEval(alHead(xs), shads, alCons([]any{0, nil, alTail(xs), shads}, kstk), slname, s, i, j)
	}
}

// Explicit-stack rewriter substituting slice consumers across `case` clause bodies.
func xaO2SrwClauses(cls any, shads any, kstk any, slname any, s any, i any, j any) any {
	if (cls == nil) {
		return xaO2SrwCont(nil, kstk, slname, s, i, j)
	} else {
		cl0 := alHead(cls)
		return xaO2SrwList(
			alTail(cl0),
			shads,
			alCons([]any{4, nil, alTail(cls), alHead(cl0), shads}, kstk),
			slname,
			s,
			i,
			j,
		)
	}
}

// Explicit-stack slice rewriter for `let*` threading sequential shadowing across bindings and body.
func xaO2SrwLetstar(bnds any, body any, shads any, kstk any, slname any, s any, i any, j any) any {
	if (bnds == nil) {
		return xaO2SrwList(body, shads, alCons([]any{1, []any{alSym("let*"), nil}}, kstk), slname, s, i, j)
	} else {
		b0 := alHead(bnds)
		return xaO2SrwEval(
			nth(1, b0),
			shads,
			alCons([]any{2, alSym("let*"), nil, alTail(bnds), body, alHead(b0), shads, true}, kstk),
			slname,
			s,
			i,
			j,
		)
	}
}

// Explicit-stack `-O2` slice rewriter replacing escaping refs with `(slice s i j)` and consumers with
// zero-alloc range ops.
func xaO2SrwEval(expr any, shads any, kstk any, slname any, s any, i any, j any) any {
	immShad := alHead(shads)
	opShad := alTail(shads)
	if symbolp(expr) {
		if (alEqual(alStr(expr), slname) && (xaSbHasP(slname, immShad) == nil)) {
			return xaO2SrwCont([]any{alSym("slice"), s, i, j}, kstk, slname, s, i, j)
		} else {
			return xaO2SrwCont(expr, kstk, slname, s, i, j)
		}
	} else if (pairp(expr) == nil) {
		return xaO2SrwCont(expr, kstk, slname, s, i, j)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaO2SrwList(expr, shads, kstk, slname, s, i, j)
		} else {
			hn := alStr(hd)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaO2SrwCont(expr, kstk, slname, s, i, j)
			} else if alTruthy(xaO2ScConsumerP(hn, args, slname, immShad, opShad)) {
				return xaO2SrwConsumer(hn, args, shads, kstk, slname, s, i, j)
			} else {
				return xaO2SrwForm(hd, hn, args, shads, kstk, slname, s, i, j)
			}
		}
	}
}

// Rewrites a deforestable slice consumer into `__xa_str_range_to_sym`, `__xa_str_range_to_str`,
// `__xa_map_get_str_range`, or `__xa_str_range_eq`.
func xaO2SrwConsumer(hn any, args any, shads any, kstk any, slname any, s any, i any, j any) any {
	if (alEqual(hn, "slice-to-symbol") || alEqual(hn, "sym")) {
		return xaO2SrwCont([]any{alSym("__xa_str_range_to_sym"), s, i, j}, kstk, slname, s, i, j)
	} else if (alEqual(hn, "slice-to-string") || alEqual(hn, "str")) {
		return xaO2SrwCont([]any{alSym("__xa_str_range_to_str"), s, i, j}, kstk, slname, s, i, j)
	} else if (alEqual(hn, "map-get") || alEqual(hn, "get")) {
		return xaO2SrwEval(alHead(args), shads, alCons([]any{6, s, i, j}, kstk), slname, s, i, j)
	} else if alTruthy(xaO2IsVarP(alHead(args), slname)) {
		return xaO2SrwEval(nth(1, args), shads, alCons([]any{7, s, i, j}, kstk), slname, s, i, j)
	} else {
		return xaO2SrwEval(alHead(args), shads, alCons([]any{7, s, i, j}, kstk), slname, s, i, j)
	}
}

// Special-form dispatcher for `-O2` slice sinking/deforestation preserving lexical shadowing across `let*`,
// `mv-let`, and `lambda`.
func xaO2SrwForm(hd any, hn any, args any, shads any, kstk any, slname any, s any, i any, j any) any {
	if alEqual(hn, "let") {
		bnds := alHead(args)
		if (bnds == nil) {
			return xaO2SrwList(alTail(args), shads, alCons([]any{1, []any{hd, nil}}, kstk), slname, s, i, j)
		} else {
			b0 := alHead(bnds)
			return xaO2SrwEval(
				nth(1, b0),
				shads,
				alCons([]any{2, hd, nil, alTail(bnds), alTail(args), alHead(b0), shads, nil}, kstk),
				slname,
				s,
				i,
				j,
			)
		}
	} else if alEqual(hn, "let*") {
		return xaO2SrwLetstar(alHead(args), alTail(args), shads, kstk, slname, s, i, j)
	} else if alEqual(hn, "cond") {
		if (args == nil) {
			return xaO2SrwCont([]any{hd}, kstk, slname, s, i, j)
		} else {
			return xaO2SrwList(
				alHead(args),
				shads,
				alCons([]any{3, nil, alTail(args), shads}, alCons([]any{1, []any{hd}}, kstk)),
				slname,
				s,
				i,
				j,
			)
		}
	} else if alEqual(hn, "case") {
		return xaO2SrwEval(
			alHead(args),
			shads,
			alCons([]any{5, hd, alTail(args), shads}, kstk),
			slname,
			s,
			i,
			j,
		)
	} else if alEqual(hn, "mv-let") {
		vars := alHead(args)
		nshads := xaO2ScAddList(vars, shads)
		return xaO2SrwEval(
			nth(1, args),
			shads,
			alCons([]any{8, vars, alTail(alTail(args)), nshads}, kstk),
			slname,
			s,
			i,
			j,
		)
	} else if alEqual(hn, "lambda") {
		nshads := xaO2ScAddList(alHead(args), shads)
		return xaO2SrwList(
			alTail(args),
			nshads,
			alCons([]any{1, []any{hd, alHead(args)}}, kstk),
			slname,
			s,
			i,
			j,
		)
	} else if (alEqual(hn, "__xa_setq") || alEqual(hn, "__xa_uniq")) {
		return xaO2SrwList(
			alTail(args),
			shads,
			alCons([]any{1, []any{hd, alHead(args)}}, kstk),
			slname,
			s,
			i,
			j,
		)
	} else {
		return xaO2SrwList(args, shads, alCons([]any{1, []any{hd}}, kstk), slname, s, i, j)
	}
}

// Continuation handler for `xa-o2-srw-eval` rebuilding rewritten forms and range-specialized
// `map-get`/`slice-eq` calls.
func xaO2SrwCont(val any, kstk any, slname any, s any, i any, j any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2SrwCont(reverse(ndone), rem, slname, s, i, j)
			} else {
				return xaO2SrwEval(
					alHead(todo),
					nth(3, fr),
					alCons([]any{0, ndone, alTail(todo), nth(3, fr)}, rem),
					slname,
					s,
					i,
					j,
				)
			}
		} else if alEqual(kind, 1) {
			return xaO2SrwCont(xaAppendFast(nth(1, fr), val), rem, slname, s, i, j)
		} else if alEqual(kind, 2) {
			hd := nth(1, fr)
			vsym := nth(5, fr)
			ndone := alCons([]any{vsym, val}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			cshads := nth(6, fr)
			isstar := nth(7, fr)
			bname := alStr(xaMacBndVar([]any{vsym, nil}))
			nshads := func() any { if alTruthy(isstar) { return xaO2ScAddOne(bname, cshads) }; return cshads }()
			if (btodo == nil) {
				rbnds := reverse(ndone)
				fshads := func() any { if alTruthy(isstar) { return nshads }; return xaO2ScAddList(xaO2LetBndNames(rbnds, nil), cshads) }()
				return xaO2SrwList(body, fshads, alCons([]any{1, []any{hd, rbnds}}, rem), slname, s, i, j)
			} else {
				bn := alHead(btodo)
				return xaO2SrwEval(
					nth(1, bn),
					nshads,
					alCons([]any{2, hd, ndone, alTail(btodo), body, alHead(bn), nshads, isstar}, rem),
					slname,
					s,
					i,
					j,
				)
			}
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2SrwCont(reverse(ndone), rem, slname, s, i, j)
			} else {
				return xaO2SrwList(
					alHead(todo),
					nth(3, fr),
					alCons([]any{3, ndone, alTail(todo), nth(3, fr)}, rem),
					slname,
					s,
					i,
					j,
				)
			}
		} else if alEqual(kind, 4) {
			ncl := alCons(nth(3, fr), val)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2SrwCont(reverse(ndone), rem, slname, s, i, j)
			} else {
				nxt := alHead(todo)
				return xaO2SrwList(
					alTail(nxt),
					nth(4, fr),
					alCons([]any{4, ndone, alTail(todo), alHead(nxt), nth(4, fr)}, rem),
					slname,
					s,
					i,
					j,
				)
			}
		} else if alEqual(kind, 5) {
			return xaO2SrwClauses(
				nth(2, fr),
				nth(3, fr),
				alCons([]any{1, []any{nth(1, fr), val}}, rem),
				slname,
				s,
				i,
				j,
			)
		} else if alEqual(kind, 6) {
			return xaO2SrwCont(
				[]any{alSym("__xa_map_get_str_range"), val, nth(1, fr), nth(2, fr), nth(3, fr)},
				rem,
				slname,
				s,
				i,
				j,
			)
		} else if alEqual(kind, 7) {
			return xaO2SrwCont(
				[]any{alSym("__xa_str_range_eq"), nth(1, fr), nth(2, fr), nth(3, fr), val},
				rem,
				slname,
				s,
				i,
				j,
			)
		} else {
			return xaO2SrwList(
				nth(2, fr),
				nth(3, fr),
				alCons([]any{1, []any{alSym("mv-let"), nth(1, fr), val}}, rem),
				slname,
				s,
				i,
				j,
			)
		}
	}
}

// Tests whether an AST expression is statically falsy (`nil` or `'nil`).
func xaO2IsFalseLitP(x any) any {
	if (x == nil) {
		return true
	} else {
		return (pairp(x) && symbolp(alHead(x)) && alEqual(alStr(alHead(x)), "quote") && (nth(1, x) == nil))
	}
}

// Recognizes syntactically pure atomic expressions (literals, symbols, `quote`, and `__xa_vec_lit`).
func xaO2PureAtomP(e any) any {
	return ((e == nil) ||
		numberp(e) ||
		stringp(e) ||
		symbolp(e) ||
		(pairp(e) &&
			symbolp(alHead(e)) &&
			(alEqual(alStr(alHead(e)), "quote") || alEqual(alStr(alHead(e)), "__xa_vec_lit"))))
}

// Verifies an atomic expression is pure and (if a symbol) lexically bound or `t`, avoiding unbound-variable traps.
func xaO2PureAtomLexP(e any, lex any) any {
	if symbolp(e) {
		nm := alStr(e)
		return (alEqual(nm, "t") || (!(xaSbHasP(nm, lex) == nil)))
	} else {
		return xaO2PureAtomP(e)
	}
}

// Checks that every element in an argument list satisfies `xa-o2-pure-atom-lex-p`.
func xaO2AllPureLexP(xs any, lex any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xaO2PureAtomLexP(alHead(xs), lex)) {
		return xaO2AllPureLexP(alTail(xs), lex)
	} else {
		return nil
	}
}

// Tests whether an AST literal is an integer fitting in Alien's 61-bit tagged fixnum range.
func xaO2FixnumLitP(x any) any {
	return alAnd(numberp(x), func() any { return xaFixnumFits(x) })
}

// Extracts the inner operand of an unshadowed 1-arg `(not x)` or `(null x)` call for `if` branch inversion.
func xaO2NotCallArg(c any, shad any) any {
	if (pairp(c) && symbolp(alHead(c)) && pairp(alTail(c)) && (alTail(alTail(c)) == nil)) {
		hn := alStr(alHead(c))
		if ((alEqual(hn, "not") || alEqual(hn, "null")) && (xaO2ShadowedP(hn, shad) == nil)) {
			return alTail(c)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Tests whether an AST expression is statically truthy (unshadowed `t`, number, string, vector lit, or non-nil quote).
func xaO2IsTrueLitP(x any, shad any) any {
	if (((xaSbHasP("t", shad) == nil) && alEq(x, true)) || numberp(x) || stringp(x)) {
		return true
	} else {
		return (pairp(x) &&
			symbolp(alHead(x)) &&
			(alEqual(alStr(alHead(x)), "__xa_vec_lit") ||
				(alEqual(alStr(alHead(x)), "quote") && (!(nth(1, x) == nil)))))
	}
}

// Bottom-up `-O2` `if` simplifier folding constant conditions and eliminating `(not ...)`/`(null ...)` by
// swapping branches.
func xaO2SimplifyIf(hd any, args any, argc any, shad any) any {
	if alEqual(argc, 2) {
		tst := alHead(args)
		thn := nth(1, args)
		if alTruthy(xaO2IsTrueLitP(tst, shad)) {
			return thn
		} else if alTruthy(xaO2IsFalseLitP(tst)) {
			return nil
		} else {
			na := xaO2NotCallArg(tst, shad)
			if (na == nil) {
				return alCons(hd, args)
			} else {
				x := alHead(na)
				if alTruthy(xaO2IsTrueLitP(x, shad)) {
					return nil
				} else if alTruthy(xaO2IsFalseLitP(x)) {
					return thn
				} else {
					return []any{alSym("if"), x, nil, thn}
				}
			}
		}
	} else if alEqual(argc, 3) {
		tst := alHead(args)
		thn := nth(1, args)
		els := nth(2, args)
		if alTruthy(xaO2IsTrueLitP(tst, shad)) {
			return thn
		} else if alTruthy(xaO2IsFalseLitP(tst)) {
			return els
		} else {
			na := xaO2NotCallArg(tst, shad)
			if (na == nil) {
				return alCons(hd, args)
			} else {
				x := alHead(na)
				if alTruthy(xaO2IsTrueLitP(x, shad)) {
					return els
				} else if alTruthy(xaO2IsFalseLitP(x)) {
					return thn
				} else {
					return []any{alSym("if"), x, els, thn}
				}
			}
		}
	} else {
		return alCons(hd, args)
	}
}

// Bottom-up `-O2` constant folder for 2-arg `fx*` arithmetic, comparisons, bitwise ops, and overflow-checked shifts.
func xaO2SimplifyFx2(hd any, hn any, a any, b any, shad any) any {
	if (alEqual(hn, "fx+") || alEqual(hn, "fx-") || alEqual(hn, "fx*")) {
		if (alTruthy(xaO2FixnumLitP(a)) && alTruthy(xaO2FixnumLitP(b))) {
			r := func() any {
				if alEqual(hn, "fx+") {
					return (a + b)
				} else if alEqual(hn, "fx-") {
					return (a - b)
				} else {
					return (a * b)
				}
			}()
			if alTruthy(xaFixnumFits(r)) {
				return r
			} else {
				return []any{hd, a, b}
			}
		} else {
			return []any{hd, a, b}
		}
	} else if (alEqual(hn, "fx<") ||
		alEqual(hn, "fx>") ||
		alEqual(hn, "fx<=") ||
		alEqual(hn, "fx>=") ||
		alEqual(hn, "fx=")) {
		if (alTruthy(xaO2FixnumLitP(a)) && alTruthy(xaO2FixnumLitP(b))) {
			if alEqual(hn, "fx<") {
				if (a < b) {
					return []any{alSym("quote"), true}
				} else {
					return nil
				}
			} else if alEqual(hn, "fx>") {
				if (a > b) {
					return []any{alSym("quote"), true}
				} else {
					return nil
				}
			} else if alEqual(hn, "fx<=") {
				if (a <= b) {
					return []any{alSym("quote"), true}
				} else {
					return nil
				}
			} else if alEqual(hn, "fx>=") {
				if (a >= b) {
					return []any{alSym("quote"), true}
				} else {
					return nil
				}
			} else if (a == b) {
				return []any{alSym("quote"), true}
			} else {
				return nil
			}
		} else {
			return []any{hd, a, b}
		}
	} else if (alEqual(hn, "fxand") || alEqual(hn, "fxor") || alEqual(hn, "fxxor")) {
		if (alTruthy(xaO2FixnumLitP(a)) && alTruthy(xaO2FixnumLitP(b))) {
			r := func() any {
				if alEqual(hn, "fxand") {
					return (a & b)
				} else if alEqual(hn, "fxor") {
					return (a | b)
				} else {
					return (a ^ b)
				}
			}()
			if alTruthy(xaFixnumFits(r)) {
				return r
			} else {
				return []any{hd, a, b}
			}
		} else {
			return []any{hd, a, b}
		}
	} else if (alEqual(hn, "fxshl") || alEqual(hn, "fxshr")) {
		if (alTruthy(xaO2FixnumLitP(a)) && alTruthy(xaO2FixnumLitP(b)) && (b >= 0) && (b <= 60)) {
			if alEqual(hn, "fxshl") {
				r := alWrap(alShl(a, b))
				if (alTruthy(xaFixnumFits(r)) && alEqual(alShr(r, b), a)) {
					return r
				} else {
					return []any{hd, a, b}
				}
			} else {
				r := alShr(a, b)
				if alTruthy(xaFixnumFits(r)) {
					return r
				} else {
					return []any{hd, a, b}
				}
			}
		} else {
			return []any{hd, a, b}
		}
	} else {
		return []any{hd, a, b}
	}
}

// Bottom-up `-O2` scalar replacement (SRA): folds `car`/`cdr` of `cons`, `vec-ref`/`at`/raw-ref of
// constructors, and `vec-len`/`len` when discarded args are pure.
func xaO2SimplifySra(hd any, hn any, args any, argc any, shad any) any {
	if (alEqual(argc, 1) && (alEqual(hn, "car") || alEqual(hn, "cdr"))) {
		inner := alHead(args)
		if (pairp(inner) &&
			symbolp(alHead(inner)) &&
			(xaO2ShadowedP(alStr(alHead(inner)), shad) == nil) &&
			alEqual(alStr(alHead(inner)), "cons") &&
			alEqual(xaListLen(alTail(inner)), 2)) {
			a := nth(1, inner)
			b := nth(2, inner)
			if alEqual(hn, "car") {
				if alTruthy(xaO2PureAtomLexP(b, shad)) {
					return a
				} else {
					return alCons(hd, args)
				}
			} else if alTruthy(xaO2PureAtomLexP(a, shad)) {
				return b
			} else {
				return alCons(hd, args)
			}
		} else {
			return alCons(hd, args)
		}
	} else if (alEqual(argc, 2) &&
		(alEqual(hn, "vec-ref") ||
			alEqual(hn, "at") ||
			alEqual(hn, "__xa_raw_f64_ref") ||
			alEqual(hn, "__xa_raw_i64_ref"))) {
		varg := alHead(args)
		idx := nth(1, args)
		if (pairp(varg) &&
			symbolp(alHead(varg)) &&
			(xaO2ShadowedP(alStr(alHead(varg)), shad) == nil) &&
			alTruthy(func() any {
				if alEqual(hn, "__xa_raw_f64_ref") {
					return alEqual(alStr(alHead(varg)), "__xa_raw_f64_struct")
				} else if alEqual(hn, "__xa_raw_i64_ref") {
					return alEqual(alStr(alHead(varg)), "__xa_raw_i64_struct")
				} else {
					return alEqual(alStr(alHead(varg)), "vec")
				}
			}())) {
			vargs := alTail(varg)
			minidx := func() any { if (alEqual(hn, "__xa_raw_f64_ref") || alEqual(hn, "__xa_raw_i64_ref")) { return 1 }; return 0 }()
			if (numberp(idx) &&
				(idx >= minidx) &&
				(idx < xaListLen(vargs)) &&
				alTruthy(xaO2AllPureLexP(vargs, shad))) {
				return nth(idx, vargs)
			} else {
				return alCons(hd, args)
			}
		} else {
			return alCons(hd, args)
		}
	} else if (alEqual(argc, 1) && (alEqual(hn, "vec-len") || alEqual(hn, "len"))) {
		varg := alHead(args)
		if (pairp(varg) &&
			symbolp(alHead(varg)) &&
			(xaO2ShadowedP(alStr(alHead(varg)), shad) == nil) &&
			(alEqual(alStr(alHead(varg)), "vec") ||
				alEqual(alStr(alHead(varg)), "__xa_raw_f64_struct") ||
				alEqual(alStr(alHead(varg)), "__xa_raw_i64_struct"))) {
			vargs := alTail(varg)
			if alTruthy(xaO2AllPureLexP(vargs, shad)) {
				return xaListLen(vargs)
			} else {
				return alCons(hd, args)
			}
		} else {
			return alCons(hd, args)
		}
	} else {
		return alCons(hd, args)
	}
}

// Recognizes compile-time constant atomic expressions (nil, numbers, strings, `quote`, `__xa_vec_lit`).
func xaO2ConstAtomP(e any) any {
	return ((e == nil) ||
		numberp(e) ||
		stringp(e) ||
		(pairp(e) &&
			symbolp(alHead(e)) &&
			(alEqual(alStr(alHead(e)), "quote") || alEqual(alStr(alHead(e)), "__xa_vec_lit"))))
}

// Checks whether a builtin/special name is shadowed either lexically (`hn`) or flow-insensitively (`" b:<hn>"`).
func xaO2ShadowedP(hn any, shad any) any {
	return ((!(xaSbHasP(hn, shad) == nil)) || (!(xaSbHasP(alCat(" b:", hn), shad) == nil)))
}

// Builtin-name shadowing, flow-insensitive per function: every parameter / let / let* / mv-let / lambda binder
// named like a builtin and every user function named like a builtin is recorded under " b:<name>", so no
// -O2 rewrite or analysis keyed on a builtin name fires where a local or user definition wins (Lisp-1).
// Marks a builtin name under `" b:<name>"` in the flow-insensitive shadow set if it matches an entry in
// `xa-builtin-info`.
func xaO2BshadPut(nm any, acc any) any {
	if (xaBuiltinInfo(nm) == nil) {
		return acc
	} else {
		return xaAvlPut(alCat(" b:", nm), true, acc)
	}
}

// Records any parameter or binder names that shadow builtins into the `" b:"` shadow set.
func xaO2BshadNames(nms any, acc any) any {
	if (nms == nil) {
		return acc
	} else {
		p := alHead(nms)
		return xaO2BshadNames(
			alTail(nms),
			xaO2BshadPut(alStr(func() any { if pairp(p) { return alHead(p) }; return p }()), acc),
		)
	}
}

// Records any `let`/`let*` binding variable names that shadow builtins into the `" b:"` shadow set.
func xaO2BshadBnds(bnds any, acc any) any {
	if (bnds == nil) {
		return acc
	} else {
		return xaO2BshadBnds(alTail(bnds), xaO2BshadPut(alStr(xaMacBndVar(alHead(bnds))), acc))
	}
}

// Records all top-level user function names that shadow builtins into the `" b:"` shadow set.
func xaO2BshadFns(fnames any, acc any) any {
	if (fnames == nil) {
		return acc
	} else {
		return xaO2BshadFns(alTail(fnames), xaO2BshadPut(alStr(alHead(fnames)), acc))
	}
}

// Explicit-stack scan collecting every local binder in a function body that shadows a builtin name (Lisp-1 hygiene).
func xaO2BshadLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if (pairp(expr) == nil) {
			return xaO2BshadLoop(rem, acc)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2BshadLoop(xaRevPrepend(expr, rem), acc)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2BshadLoop(rem, acc)
				} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
					return xaO2BshadLoop(
						xaRevPrepend(alTail(args), xaPushMcRhss(alHead(args), rem)),
						xaO2BshadBnds(alHead(args), acc),
					)
				} else if alEqual(hn, "mv-let") {
					return xaO2BshadLoop(
						alCons(nth(1, args), xaRevPrepend(alTail(alTail(args)), rem)),
						xaO2BshadNames(alHead(args), acc),
					)
				} else if alEqual(hn, "lambda") {
					return xaO2BshadLoop(xaRevPrepend(alTail(args), rem), xaO2BshadNames(alHead(args), acc))
				} else if alEqual(hn, "cond") {
					return xaO2BshadLoop(xaLeafCondPush(args, rem), acc)
				} else if alEqual(hn, "case") {
					return xaO2BshadLoop(alCons(alHead(args), xaEuvPushCase(alTail(args), rem)), acc)
				} else {
					return xaO2BshadLoop(xaRevPrepend(args, rem), acc)
				}
			}
		}
	}
}

// Matches a 3-arg `(slice s i j)` subexpression only when neither the consumer op nor `slice` is shadowed.
func xaO2SliceCallSh(expr any, hn any, shad any) any {
	if (alTruthy(xaO2ShadowedP(hn, shad)) || alTruthy(xaO2ShadowedP("slice", shad))) {
		return nil
	} else {
		return xaO2SliceCallP(expr)
	}
}

// Fuses immediate `(consumer (slice s i j))` calls directly into zero-allocation `__xa_str_range_*` /
// `__xa_map_get_str_range` ops.
func xaO2SimplifySliceCall(hd any, hn any, args any, argc any, shad any) any {
	if (alEqual(argc, 1) && (alEqual(hn, "slice-to-symbol") || alEqual(hn, "sym"))) {
		sl := xaO2SliceCallSh(alHead(args), hn, shad)
		if (sl == nil) {
			return alCons(hd, args)
		} else {
			return alCons(alSym("__xa_str_range_to_sym"), sl)
		}
	} else if (alEqual(argc, 1) && (alEqual(hn, "slice-to-string") || alEqual(hn, "str"))) {
		sl := xaO2SliceCallSh(alHead(args), hn, shad)
		if (sl == nil) {
			return alCons(hd, args)
		} else {
			return alCons(alSym("__xa_str_range_to_str"), sl)
		}
	} else if (alEqual(argc, 2) && (alEqual(hn, "map-get") || alEqual(hn, "get"))) {
		sl := xaO2SliceCallSh(nth(1, args), hn, shad)
		if (sl == nil) {
			return alCons(hd, args)
		} else {
			return alCons(alSym("__xa_map_get_str_range"), alCons(alHead(args), sl))
		}
	} else if (alEqual(argc, 2) && alEqual(hn, "slice-eq")) {
		sl1 := xaO2SliceCallSh(alHead(args), hn, shad)
		if (((sl1 == nil) == nil) && alTruthy(xaO2TrapfreePureP(nth(1, args), shad))) {
			return xaAppendFast(alCons(alSym("__xa_str_range_eq"), sl1), []any{nth(1, args)})
		} else {
			sl2 := xaO2SliceCallSh(nth(1, args), hn, shad)
			if (((sl2 == nil) == nil) && alTruthy(xaO2ConstAtomP(alHead(args)))) {
				return xaAppendFast(alCons(alSym("__xa_str_range_eq"), sl2), []any{alHead(args)})
			} else {
				return alCons(hd, args)
			}
		}
	} else {
		return alCons(hd, args)
	}
}

// Extracts the quoted symbol from a 1-arg `(quote sym)` expression, or nil otherwise.
func xaO2EqSymQ(e any) any {
	if (pairp(e) &&
		symbolp(alHead(e)) &&
		alEqual(alStr(alHead(e)), "quote") &&
		pairp(alTail(e)) &&
		(alTail(alTail(e)) == nil) &&
		symbolp(nth(1, e))) {
		return nth(1, e)
	} else {
		return nil
	}
}

// Normalizes an `eq`-comparable constant (`nil`, unshadowed `t`, fixnum, or quoted nil/symbol/fixnum) into
// a tagged key.
func xaO2ConstEqKey(e any, shad any) any {
	if (e == nil) {
		return alCons(nil, 0)
	} else if (alEq(e, true) && (xaSbHasP("t", shad) == nil)) {
		return alCons(alSym("sym"), "t")
	} else if (numberp(e) && alTruthy(xaFixnumFits(e))) {
		return alCons(alSym("fix"), e)
	} else if (pairp(e) &&
		symbolp(alHead(e)) &&
		alEqual(alStr(alHead(e)), "quote") &&
		pairp(alTail(e)) &&
		(alTail(alTail(e)) == nil)) {
		qv := nth(1, e)
		if (qv == nil) {
			return alCons(nil, 0)
		} else if symbolp(qv) {
			return alCons(alSym("sym"), stringDowncase(alStr(qv)))
		} else if (numberp(qv) && alTruthy(xaFixnumFits(qv))) {
			return alCons(alSym("fix"), qv)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Constant-folds `(eq k1 k2)` when both operands normalize to constant `eq` keys.
func xaO2SimplifyEq(hd any, args any, argc any, shad any) any {
	if (!(alEqual(argc, 2))) {
		return alCons(hd, args)
	} else {
		k1 := xaO2ConstEqKey(alHead(args), shad)
		if (k1 == nil) {
			return alCons(hd, args)
		} else {
			k2 := xaO2ConstEqKey(nth(1, args), shad)
			if (k2 == nil) {
				return alCons(hd, args)
			} else if alEqual(k1, k2) {
				return []any{alSym("quote"), true}
			} else {
				return nil
			}
		}
	}
}

// Simplifies `and` operands by dropping constant truthy prefixes and truncating at the first constant `nil`.
func xaO2SimplifyAndLoop(xs any, acc any, shad any) any {
	if (xs == nil) {
		return []any{alSym("quote"), true}
	} else {
		x := alHead(xs)
		if (alTail(xs) == nil) {
			if (acc == nil) {
				return x
			} else {
				return alCons(alSym("and"), reverse(alCons(x, acc)))
			}
		} else if alTruthy(xaO2IsTrueLitP(x, shad)) {
			return xaO2SimplifyAndLoop(alTail(xs), acc, shad)
		} else if alTruthy(xaO2IsFalseLitP(x)) {
			if (acc == nil) {
				return nil
			} else {
				return alCons(alSym("and"), reverse(alCons(nil, acc)))
			}
		} else {
			return xaO2SimplifyAndLoop(alTail(xs), alCons(x, acc), shad)
		}
	}
}

// Bottom-up `-O2` short-circuit simplifier for `(and ...)`.
func xaO2SimplifyAnd(args any, shad any) any {
	return xaO2SimplifyAndLoop(args, nil, shad)
}

// Simplifies `or` operands by dropping constant `nil` prefixes and truncating at the first constant truthy literal.
func xaO2SimplifyOrLoop(xs any, acc any, shad any) any {
	if (xs == nil) {
		return nil
	} else {
		x := alHead(xs)
		if (alTail(xs) == nil) {
			if (acc == nil) {
				return x
			} else {
				return alCons(alSym("or"), reverse(alCons(x, acc)))
			}
		} else if alTruthy(xaO2IsFalseLitP(x)) {
			return xaO2SimplifyOrLoop(alTail(xs), acc, shad)
		} else if alTruthy(xaO2IsTrueLitP(x, shad)) {
			if (acc == nil) {
				return x
			} else {
				return alCons(alSym("or"), reverse(alCons(x, acc)))
			}
		} else {
			return xaO2SimplifyOrLoop(alTail(xs), alCons(x, acc), shad)
		}
	}
}

// Bottom-up `-O2` short-circuit simplifier for `(or ...)`.
func xaO2SimplifyOr(args any, shad any) any {
	return xaO2SimplifyOrLoop(args, nil, shad)
}

// Encodes a `case` clause key datum (nil, fixnum, symbol) into the same tagged key space as `xa-o2-const-eq-key`.
func xaO2CaseDatumKey(d any) any {
	if (d == nil) {
		return alCons(nil, 0)
	} else if (numberp(d) && alTruthy(xaFixnumFits(d))) {
		return alCons(alSym("fix"), d)
	} else if symbolp(d) {
		return alCons(alSym("sym"), stringDowncase(alStr(d)))
	} else {
		return nil
	}
}

// Checks whether a constant scrutinee key matches any datum in a `case` arm's key list (bailing on unanalyzable keys).
func xaO2CaseDatumsMatch(k any, ds any) any {
	if (ds == nil) {
		return alCons(true, nil)
	} else {
		dk := xaO2CaseDatumKey(alHead(ds))
		if (dk == nil) {
			return nil
		} else if alEqual(k, dk) {
			return alCons(true, true)
		} else {
			return xaO2CaseDatumsMatch(k, alTail(ds))
		}
	}
}

// Resolves a constant `case` scrutinee against clauses in order to select the matching arm or `else`/`t` default.
func xaO2CaseFindLoop(k any, cls any) any {
	if (cls == nil) {
		return alCons(true, []any{nil})
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return nil
		} else {
			hd := alHead(cl)
			body := alTail(cl)
			if (symbolp(hd) && (alEqual(alStr(hd), "else") || alEqual(alStr(hd), "t"))) {
				return alCons(true, body)
			} else {
				ds := func() any {
					if (hd == nil) {
						return nil
					} else if pairp(hd) {
						return hd
					} else {
						return []any{hd}
					}
				}()
				mr := xaO2CaseDatumsMatch(k, ds)
				if (mr == nil) {
					return nil
				} else if alTruthy(alTail(mr)) {
					return alCons(true, body)
				} else {
					return xaO2CaseFindLoop(k, alTail(cls))
				}
			}
		}
	}
}

// Constant-folds `(case const-key ...)` into the selected clause body when `case` is unshadowed and keys
// are analyzable.
func xaO2SimplifyCase(hd any, keye any, cls any, shad any) any {
	if ((cls == nil) || (!(xaO2ShadowedP("case", shad) == nil))) {
		return alCons(hd, alCons(keye, cls))
	} else {
		k := xaO2ConstEqKey(keye, shad)
		if (k == nil) {
			return alCons(hd, alCons(keye, cls))
		} else {
			hit := xaO2CaseFindLoop(k, cls)
			if (hit == nil) {
				return alCons(hd, alCons(keye, cls))
			} else {
				return xaO2WrapBodyExprs(alTail(hit))
			}
		}
	}
}

// Entry point for `-O2` bottom-up call simplification, bypassing non-special calls when the head is shadowed.
func xaO2SimplifyCall(hd any, args any, shad any) any {
	hn := alStr(hd)
	if ((alEqual(hn, "if") == nil) &&
		(alEqual(hn, "and") == nil) &&
		(alEqual(hn, "or") == nil) &&
		alTruthy(xaO2ShadowedP(hn, shad))) {
		return alCons(hd, args)
	} else {
		return xaO2SimplifyCallCore(hd, args, shad)
	}
}

// Dispatches bottom-up `-O2` simplifications across `if`, `and`, `or`, `eq`, `fx*` folding, SRA, and slice fusion.
func xaO2SimplifyCallCore(hd any, args any, shad any) any {
	hn := alStr(hd)
	argc := xaListLen(args)
	if alEqual(hn, "if") {
		return xaO2SimplifyIf(hd, args, argc, shad)
	} else if alEqual(hn, "and") {
		return xaO2SimplifyAnd(args, shad)
	} else if alEqual(hn, "or") {
		return xaO2SimplifyOr(args, shad)
	} else if alTruthy(xaAvlGet(hn, shad)) {
		return alCons(hd, args)
	} else if alEqual(hn, "eq") {
		return xaO2SimplifyEq(hd, args, argc, shad)
	} else if (alEqual(argc, 2) &&
		(alEqual(hn, "fx+") ||
			alEqual(hn, "fx-") ||
			alEqual(hn, "fx*") ||
			alEqual(hn, "fx<") ||
			alEqual(hn, "fx>") ||
			alEqual(hn, "fx<=") ||
			alEqual(hn, "fx>=") ||
			alEqual(hn, "fx=") ||
			alEqual(hn, "fxand") ||
			alEqual(hn, "fxor") ||
			alEqual(hn, "fxxor") ||
			alEqual(hn, "fxshl") ||
			alEqual(hn, "fxshr"))) {
		return xaO2SimplifyFx2(hd, hn, alHead(args), nth(1, args), shad)
	} else if (alEqual(hn, "car") ||
		alEqual(hn, "cdr") ||
		alEqual(hn, "vec-ref") ||
		alEqual(hn, "at") ||
		alEqual(hn, "vec-len") ||
		alEqual(hn, "len") ||
		alEqual(hn, "__xa_raw_f64_ref") ||
		alEqual(hn, "__xa_raw_i64_ref")) {
		return xaO2SimplifySra(hd, hn, args, argc, shad)
	} else {
		return xaO2SimplifySliceCall(hd, hn, args, argc, shad)
	}
}

// Zips variable names and value expressions into `let` binding pairs for `(mv-let vars (values ...) ...)` lowering.
func xaO2ZipBnds(vars any, exprs any, acc any) any {
	if (vars == nil) {
		return reverse(acc)
	} else {
		return xaO2ZipBnds(alTail(vars), alTail(exprs), alCons([]any{alHead(vars), alHead(exprs)}, acc))
	}
}

// Lowers `(mv-let (v1 ... vn) (values e1 ... en) body...)` with matching arity directly into a plain `let`.
func xaO2SimplifyMvlet(vars any, prod any, body any) any {
	if (pairp(prod) && symbolp(alHead(prod)) && alEqual(alStr(alHead(prod)), "values")) {
		if alEqual(xaListLen(vars), xaListLen(alTail(prod))) {
			return alCons(alSym("let"), alCons(xaO2ZipBnds(vars, alTail(prod), nil), body))
		} else {
			return alCons(alSym("mv-let"), alCons(vars, alCons(prod, body)))
		}
	} else {
		return alCons(alSym("mv-let"), alCons(vars, alCons(prod, body)))
	}
}

// Wraps a list of body forms into `nil`, the lone expression, or `(progn ...)`.
func xaO2WrapBodyExprs(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return alCons(alSym("progn"), xs)
	}
}

// Checks whether any sibling `let` binding other than index `idx` binds `nm` (guarding against
// duplicate-binder hazards).
func xaO2LetOtherBindsP(bnds any, idx any, cur any, nm any) any {
	if (nm == nil) {
		return nil
	} else if (bnds == nil) {
		return nil
	} else if alEqual(cur, idx) {
		return xaO2LetOtherBindsP(alTail(bnds), idx, (cur + 1), nm)
	} else if alEqual(alStr(xaMacBndVar(alHead(bnds))), nm) {
		return true
	} else {
		return xaO2LetOtherBindsP(alTail(bnds), idx, (cur + 1), nm)
	}
}

// Builtins (`list`, `vec`, `cons`, `eq`, type predicates) guaranteed never to raise a runtime error
// regardless of operand values.
func xaO2TrapfreeOpP(hn any, argc any) any {
	if alTruthy(xaStrIn(hn, "list", "vec")) {
		return true
	} else if alEqual(argc, 1) {
		return xaStrIn(
			hn,
			"null",
			"not",
			"pairp",
			"symbolp",
			"stringp",
			"numberp",
			"vecp",
			"__xa_plain_vec_p",
			"mapp",
			"f64p",
			"slicep",
			"pidp",
			"futurep",
		)
	} else if alEqual(argc, 3) {
		return xaStrIn(hn, "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p")
	} else {
		return alAnd(alEqual(argc, 2), func() any { return xaStrIn(hn, "cons", "eq") })
	}
}

// Checks whether an expression is a trap-free pure atom or single-level trap-free builtin call over pure lexical atoms.
func xaO2TrapfreePureP(expr any, lex any) any {
	if alTruthy(xaO2PureAtomLexP(expr, lex)) {
		return true
	} else if (pairp(expr) && symbolp(alHead(expr))) {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		return alAnd(
			(xaO2ShadowedP(hn, lex) == nil),
			func() any {
				return alAnd(xaO2TrapfreeOpP(hn, xaListLen(args)), func() any { return xaO2AllPureLexP(args, lex) })
			},
		)
	} else {
		return nil
	}
}

// Shared user-function purity check (fid > 0, non-nil body, untraced, cmask = 0, no fncaps, not !dyn).
func xaO2FunsPureRawP(fname any, funs any, fncaps any, globs any, tfn any) any {
	if ((fname == nil) || alEqual(alLen(fname), 0)) {
		return nil
	} else if alTruthy(xaTraceMatchesP(tfn, fname)) {
		return nil
	} else {
		frec := xaSbGetVal(fname, funs)
		if (frec == nil) {
			return nil
		} else if ((alHead(frec) <= 0) || (nth(3, frec) == nil)) {
			return nil
		} else {
			chit := xaSbGet(fname, fncaps)
			cspec := func() any { if ((chit == nil) || (alTail(chit) == nil)) { return nil }; return alTail(chit) }()
			dcaps := func() any { if (cspec == nil) { return nil }; return alHead(cspec) }()
			if (!(dcaps == nil)) {
				return nil
			} else {
				xhit := func() any { if (globs == nil) { return nil }; return xaSbGet(alCat(" ?xf ", stringDowncase(fname)), globs) }()
				if (xhit == nil) {
					return true
				} else {
					return (numberp(alTail(xhit)) && alEqual(alTail(xhit), 0))
				}
			}
		}
	}
}

// Verifies an inferred argument type satisfies a callee parameter type without risking a runtime type trap.
func xaO2TfTypMatchP(arg any, atyp any, pt any, stypes any) any {
	if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
		return true
	} else if alEqual(atyp, pt) {
		return true
	} else if (alEqual(pt, "vec") &&
		alTruthy(xaTypIsStructP(atyp)) &&
		(!(xaTypStypesRec(atyp, stypes) == nil))) {
		return true
	} else {
		return (alEqual(pt, "list") && (alEqual(atyp, "pair") || (arg == nil)))
	}
}

// Checks whether a type denotes a non-generic 1–6 field all-`i64` raw struct (whose fields can hold full
// 64-bit ints, not just 61-bit fixnums).
func xaO2RawI64StructP(tp any, stypes any) any {
	if ((stringp(tp) == nil) || (stypes == nil) || alTruthy(xaTypStypesGenericP(tp, stypes))) {
		return nil
	} else {
		rec := xaTypStypesRec(tp, stypes)
		if ((rec == nil) || (alHead(rec) < 0)) {
			return nil
		} else {
			nf := alHead(rec)
			return alAnd(
				(nf >= 1),
				func() any {
					return alAnd((nf <= 6), func() any { return xaTypAllI64FieldsP(alTail(rec)) })
				},
			)
		}
	}
}

// Detects pre-`-O2` generated constructors/updaters of raw-i64 structs whose `i64` parameters may legitimately
// receive full 64-bit bigints.
func xaO2RawI64CtorBodyP(fname any, body any, typtbl any) any {
	if ((typtbl == nil) || alEqual(alLen(fname), 0)) {
		return nil
	} else {
		ftypes := alHead(typtbl)
		stypes := alHead(alTail(typtbl))
		fhit := xaSbGetVal(fname, ftypes)
		rt := func() any { if (fhit == nil) { return 0 }; return alTail(fhit) }()
		return alAnd(
			(!(xaO2RawI64StructP(rt, stypes) == nil)),
			func() any {
				return xaTypStypesHasRi64CtorP(fname, body, stypes)
			},
		)
	}
}

// Seeds the strict-61-bit-fixnum environment (`sfenv`) from unmutated `i64` parameters (disabled for
// raw-i64 struct ctors).
func xaO2SfenvInitParams(params any, ptypes any, allowbig any, mset any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		pn := alStr(alHead(params))
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		ok := ((allowbig == nil) && (xaSbHasP(pn, mset) == nil) && alEqual(pt, 1))
		return xaO2SfenvInitParams(
			alTail(params),
			rpt,
			allowbig,
			mset,
			xaAvlPut(pn, func() any { if alTruthy(ok) { return true }; return nil }(), acc),
		)
	}
}

// Clears strict-fixnum knowledge for newly bound local variables (`mv-let`) in `sfenv`.
func xaO2SfenvShadow(syms any, sfenv any) any {
	if ((syms == nil) || (pairp(syms) == nil)) {
		return sfenv
	} else {
		s := alHead(syms)
		nsf := func() any {
			if symbolp(s) {
				return xaAvlPut(alStr(s), nil, sfenv)
			} else if stringp(s) {
				return xaAvlPut(s, nil, sfenv)
			} else {
				return sfenv
			}
		}()
		return xaO2SfenvShadow(alTail(syms), nsf)
	}
}

// Length builtins guaranteed to return a non-negative 61-bit fixnum whenever their argument has the
// matching container type.
func xaO2SfLenOpP(hn any) any {
	return xaStrIn(
		hn,
		"len",
		"string-length",
		"vec-len",
		"map-len",
		"slice-len",
		"i64-vec-len",
		"f64-vec-len",
		"f32-vec-len",
		"i32-vec-len",
		"u8-vec-len",
	)
}

// Fixnum arithmetic/bitwise ops whose outputs remain strict 61-bit fixnums when all operands are strict fixnums.
func xaO2SfFxOpP(hn any, argc any) any {
	if alEqual(hn, "fx-") {
		return (alEqual(argc, 1) || alEqual(argc, 2))
	} else {
		return alAnd(
			alEqual(argc, 2),
			func() any {
				return xaStrIn(hn, "fx+", "fx*", "fxand", "fxor", "fxxor", "fxshl", "fxshr")
			},
		)
	}
}

// Small-integer element/char-code builtins whose results always fit in a 61-bit tagged fixnum.
func xaO2SfSmallIntBiP(hn any, argc any) any {
	return alOr(
		(alEqual(argc, 1) && alEqual(hn, "char-code")),
		func() any {
			return alAnd(
				alEqual(argc, 2),
				func() any {
					return xaStrIn(hn, "i32-vec-ref", "u8-vec-ref", "char-code-at", "byte")
				},
			)
		},
	)
}

// Collects `cond` branch tails up to an unconditional default (`t`/`else`/`otherwise`) for strict-fixnum proof.
func xaO2SfCondExprs(cls any, lex any, funs any, globs any, acc any) any {
	if (cls == nil) {
		return nil
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (xaProperListP(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return nil
		} else {
			tst := alHead(cl)
			nacc := alCons(xaTypLastExpr(alTail(cl)), acc)
			if (alTruthy(xaCondIsDefaultP(tst, xaAvlGet("t", lex))) ||
				alTruthy(xaO2TfCondKwP(tst, lex, funs, globs))) {
				return reverse(nacc)
			} else {
				return xaO2SfCondExprs(alTail(cls), lex, funs, globs, nacc)
			}
		}
	}
}

// Explicit-stack analyzer proving an expression is strictly a 61-bit fixnum (never a heap bigint), ensuring
// `fx*` ops cannot trap.
func xaO2SfEval(expr any, sfenv any, lex any, tenv any, kstk any, sfctx any) any {
	if numberp(expr) {
		return xaO2SfCont(xaFixnumFits(expr), kstk, sfctx)
	} else if ((expr == nil) || stringp(expr) || alEq(expr, true)) {
		return xaO2SfCont(nil, kstk, sfctx)
	} else if symbolp(expr) {
		nm := alStr(expr)
		mset := nth(3, nth(1, sfctx))
		return xaO2SfCont(
			alAnd((xaSbHasP(nm, mset) == nil), func() any { return xaO2BceAvlTrue(nm, sfenv) }),
			kstk,
			sfctx,
		)
	} else if ((pairp(expr) == nil) || (xaProperListP(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return xaO2SfCont(nil, kstk, sfctx)
	} else {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		argc := xaListLen(args)
		if alEqual(hn, "quote") {
			return xaO2SfCont(
				alAnd(
					alEqual(argc, 1),
					func() any {
						return alAnd(numberp(alHead(args)), func() any { return xaFixnumFits(alHead(args)) })
					},
				),
				kstk,
				sfctx,
			)
		} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena")) {
			if (args == nil) {
				return xaO2SfCont(nil, kstk, sfctx)
			} else {
				return xaO2SfEval(xaTypLastExpr(args), sfenv, lex, tenv, kstk, sfctx)
			}
		} else if alEqual(hn, "__xa_uniq") {
			if pairp(alTail(args)) {
				return xaO2SfEval(nth(1, args), sfenv, lex, tenv, kstk, sfctx)
			} else {
				return xaO2SfCont(nil, kstk, sfctx)
			}
		} else if alEqual(hn, "if") {
			if alEqual(argc, 3) {
				return xaO2SfEval(
					nth(1, args),
					sfenv,
					lex,
					tenv,
					alCons([]any{0, []any{nth(2, args)}, sfenv, lex, tenv}, kstk),
					sfctx,
				)
			} else {
				return xaO2SfCont(nil, kstk, sfctx)
			}
		} else if alEqual(hn, "cond") {
			tstate := nth(1, sfctx)
			es := xaO2SfCondExprs(args, lex, nth(5, tstate), nth(2, sfctx), nil)
			if (es == nil) {
				return xaO2SfCont(nil, kstk, sfctx)
			} else {
				return xaO2SfEval(
					alHead(es),
					sfenv,
					lex,
					tenv,
					alCons([]any{0, alTail(es), sfenv, lex, tenv}, kstk),
					sfctx,
				)
			}
		} else if alEqual(hn, "case") {
			if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
				return xaO2SfCont(nil, kstk, sfctx)
			} else {
				es := xaTypCaseExprs(alTail(args), nil, nil)
				if (es == nil) {
					return xaO2SfCont(nil, kstk, sfctx)
				} else {
					return xaO2SfEval(
						alHead(es),
						sfenv,
						lex,
						tenv,
						alCons([]any{0, alTail(es), sfenv, lex, tenv}, kstk),
						sfctx,
					)
				}
			}
		} else if alEqual(hn, "let") {
			if ((pairp(args) == nil) ||
				(pairp(alTail(args)) == nil) ||
				(xaO2ScLetBndsOkP(alHead(args)) == nil)) {
				return xaO2SfCont(nil, kstk, sfctx)
			} else {
				bnds := alHead(args)
				lastb := xaTypLastExpr(alTail(args))
				if (bnds == nil) {
					return xaO2SfEval(lastb, sfenv, lex, tenv, kstk, sfctx)
				} else {
					b0 := alHead(bnds)
					v0 := alStr(xaMacBndVar(b0))
					rhs0 := nth(1, b0)
					return xaO2SfEval(
						rhs0,
						sfenv,
						lex,
						tenv,
						alCons([]any{1, v0, rhs0, alTail(bnds), bnds, lastb, sfenv, lex, tenv, sfenv, lex, tenv}, kstk),
						sfctx,
					)
				}
			}
		} else if alEqual(hn, "let*") {
			if ((pairp(args) == nil) ||
				(pairp(alTail(args)) == nil) ||
				(xaO2ScLetBndsOkP(alHead(args)) == nil)) {
				return xaO2SfCont(nil, kstk, sfctx)
			} else {
				bnds := alHead(args)
				lastb := xaTypLastExpr(alTail(args))
				if (bnds == nil) {
					return xaO2SfEval(lastb, sfenv, lex, tenv, kstk, sfctx)
				} else {
					b0 := alHead(bnds)
					v0 := alStr(xaMacBndVar(b0))
					rhs0 := nth(1, b0)
					return xaO2SfEval(
						rhs0,
						sfenv,
						lex,
						tenv,
						alCons([]any{2, v0, rhs0, alTail(bnds), lastb, sfenv, lex, tenv}, kstk),
						sfctx,
					)
				}
			}
		} else if alEqual(hn, "mv-let") {
			if ((pairp(args) == nil) ||
				(pairp(alTail(args)) == nil) ||
				(pairp(alTail(alTail(args))) == nil) ||
				(xaProperListP(alHead(args)) == nil) ||
				(xaO2ScAllSymsP(alHead(args)) == nil)) {
				return xaO2SfCont(nil, kstk, sfctx)
			} else {
				vars := alHead(args)
				nsf := xaO2SfenvShadow(vars, sfenv)
				nlex := xaSymSetAddList(vars, lex)
				ntenv := xaTypEnvShadow(vars, tenv)
				return xaO2SfEval(xaTypLastExpr(alTail(alTail(args))), nsf, nlex, ntenv, kstk, sfctx)
			}
		} else if (alEqual(hn, "or") ||
			(alTruthy(xaO2SfFxOpP(hn, argc)) &&
				(xaSbHasP(hn, lex) == nil) &&
				(xaSbHasP(hn, nth(5, nth(1, sfctx))) == nil))) {
			if (args == nil) {
				return xaO2SfCont(nil, kstk, sfctx)
			} else {
				return xaO2SfEval(
					alHead(args),
					sfenv,
					lex,
					tenv,
					alCons([]any{0, alTail(args), sfenv, lex, tenv}, kstk),
					sfctx,
				)
			}
		} else if (alTruthy(xaO2SpecialHeadP(hn)) || (!(xaSbHasP(hn, lex) == nil))) {
			return xaO2SfCont(nil, kstk, sfctx)
		} else {
			totalset := nth(0, sfctx)
			tstate := nth(1, sfctx)
			funs := nth(5, tstate)
			frec := xaSbGetVal(hn, funs)
			if (!(frec == nil)) {
				ftypes := nth(1, tstate)
				fthit := xaSbGetVal(hn, ftypes)
				okfn := alAnd(
					(!(totalset == nil)),
					func() any {
						return alAnd(
							(!(alEqual(hn, alHead(tstate)))),
							func() any {
								return alAnd(
									xaSbHasP(hn, totalset),
									func() any {
										return (alEqual(argc, nth(1, frec)) && (!(fthit == nil)) && alEqual(alTail(fthit), 1))
									},
								)
							},
						)
					},
				)
				return xaO2SfCont(okfn, kstk, sfctx)
			} else if alTruthy(xaO2ShadowedP(hn, lex)) {
				return xaO2SfCont(nil, kstk, sfctx)
			} else if (alEqual(argc, 1) && alTruthy(xaO2SfLenOpP(hn))) {
				return xaO2SfCont(xaO2TfLenTypP(hn, xaTypInferVal(alHead(args), tenv, tstate)), kstk, sfctx)
			} else {
				return xaO2SfCont(xaO2SfSmallIntBiP(hn, argc), kstk, sfctx)
			}
		}
	}
}

// Continuation handler for `xa-o2-sf-eval` conjoining branch fixnum proofs and tracking `let`/`let*` bindings.
func xaO2SfCont(val any, kstk any, sfctx any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			if (val == nil) {
				return xaO2SfCont(nil, rem, sfctx)
			} else {
				todo := nth(1, fr)
				if (todo == nil) {
					return xaO2SfCont(true, rem, sfctx)
				} else {
					return xaO2SfEval(
						alHead(todo),
						nth(2, fr),
						nth(3, fr),
						nth(4, fr),
						alCons([]any{0, alTail(todo), nth(2, fr), nth(3, fr), nth(4, fr)}, rem),
						sfctx,
					)
				}
			}
		} else {
			tstate := nth(1, sfctx)
			mset := nth(3, tstate)
			if alEqual(kind, 1) {
				vn := nth(1, fr)
				rhs := nth(2, fr)
				btodo := nth(3, fr)
				allb := nth(4, fr)
				lastb := nth(5, fr)
				osf := nth(6, fr)
				olex := nth(7, fr)
				otenv := nth(8, fr)
				dupp := (xaO2BceCountBnd(allb, vn, 0) > 1)
				ismut := (!(xaSbHasP(vn, mset) == nil))
				nsf := xaAvlPut(
					vn,
					func() any { if ((dupp == nil) && (ismut == nil) && alTruthy(val)) { return true }; return nil }(),
					nth(9, fr),
				)
				nlex := xaAvlPut(vn, true, nth(10, fr))
				ntenv := xaAvlPut(
					vn,
					func() any { if alTruthy(ismut) { return 0 }; return xaTypInferVal(rhs, otenv, tstate) }(),
					nth(11, fr),
				)
				if (btodo == nil) {
					return xaO2SfEval(lastb, nsf, nlex, ntenv, rem, sfctx)
				} else {
					bn := alHead(btodo)
					nvn := alStr(xaMacBndVar(bn))
					nrhs := nth(1, bn)
					return xaO2SfEval(
						nrhs,
						osf,
						olex,
						otenv,
						alCons([]any{1, nvn, nrhs, alTail(btodo), allb, lastb, osf, olex, otenv, nsf, nlex, ntenv}, rem),
						sfctx,
					)
				}
			} else {
				vn := nth(1, fr)
				rhs := nth(2, fr)
				btodo := nth(3, fr)
				lastb := nth(4, fr)
				ismut := (!(xaSbHasP(vn, mset) == nil))
				nsf := xaAvlPut(
					vn,
					func() any { if ((ismut == nil) && alTruthy(val)) { return true }; return nil }(),
					nth(5, fr),
				)
				nlex := xaAvlPut(vn, true, nth(6, fr))
				ntenv := xaAvlPut(
					vn,
					func() any { if alTruthy(ismut) { return 0 }; return xaTypInferVal(rhs, nth(7, fr), tstate) }(),
					nth(7, fr),
				)
				if (btodo == nil) {
					return xaO2SfEval(lastb, nsf, nlex, ntenv, rem, sfctx)
				} else {
					bn := alHead(btodo)
					nvn := alStr(xaMacBndVar(bn))
					nrhs := nth(1, bn)
					return xaO2SfEval(
						nrhs,
						nsf,
						nlex,
						ntenv,
						alCons([]any{2, nvn, nrhs, alTail(btodo), lastb, nsf, nlex, ntenv}, rem),
						sfctx,
					)
				}
			}
		}
	}
}

// Entry point proving an expression evaluates to a strict 61-bit tagged fixnum under `sfenv`/`tenv`/`totalset`.
func xaO2StrictFixnumP(expr any, sfenv any, lex any, tenv any, tstate any, totalset any, globs any) any {
	return xaO2SfEval(expr, sfenv, lex, tenv, nil, []any{totalset, tstate, globs})
}

// Verifies every call argument satisfies a total callee's parameter types (requiring strict 61-bit fixnum
// for `i64` params).
func xaO2TfArgsMatchP(args any, ptypes any, sfenv any, lex any, tenv any, tstate any, totalset any, globs any) any {
	if (args == nil) {
		return true
	} else {
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		a0 := alHead(args)
		ok := func() any {
			if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
				return true
			} else if alEqual(pt, 1) {
				return xaO2StrictFixnumP(a0, sfenv, lex, tenv, tstate, totalset, globs)
			} else {
				return xaO2TfTypMatchP(a0, xaTypInferVal(a0, tenv, tstate), pt, nth(2, tstate))
			}
		}()
		if alTruthy(ok) {
			return xaO2TfArgsMatchP(alTail(args), rpt, sfenv, lex, tenv, tstate, totalset, globs)
		} else {
			return nil
		}
	}
}

// Fixnum arithmetic, comparison, and bitwise ops that are trap-free when every operand is proven a strict
// 61-bit fixnum.
func xaO2TfFxOpP(hn any, argc any) any {
	if alEqual(hn, "fx-") {
		return (alEqual(argc, 1) || alEqual(argc, 2))
	} else {
		return alAnd(
			alEqual(argc, 2),
			func() any {
				return xaStrIn(
					hn,
					"fx+",
					"fx*",
					"fx<",
					"fx>",
					"fx<=",
					"fx>=",
					"fx=",
					"fxand",
					"fxor",
					"fxxor",
					"fxshl",
					"fxshr",
				)
			},
		)
	}
}

// Matches each `*-len`/`len` builtin to the container types for which it is guaranteed never to raise a type error.
func xaO2TfLenTypP(hn any, ty any) any {
	return xaStrCase(
		hn,
		"len"(xaStrIn(ty, "str", "vec", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "map", "slice")),
		"string-length"(alEqual(ty, "str")),
		"vec-len"(alEqual(ty, "vec")),
		"map-len"(alEqual(ty, "map")),
		"slice-len"(alEqual(ty, "slice")),
		"i64-vec-len"(alEqual(ty, "i64-vec")),
		"f64-vec-len"(alEqual(ty, "f64-vec")),
		"f32-vec-len"(alEqual(ty, "f32-vec")),
		"i32-vec-len"(alEqual(ty, "i32-vec")),
		t((alEqual(hn, "u8-vec-len") && alEqual(ty, "u8-vec"))),
	)
}

// Structural equal may raise when it exceeds the comparison depth limit.
// Checks whether a builtin call is statically trap-free given its argument types and strict-fixnum proofs
// (excluding `equal`).
func xaO2TfSafeBiP(hn any, args any, argc any, sfenv any, lex any, tenv any, tstate any, totalset any, globs any) any {
	if alTruthy(xaO2TrapfreeOpP(hn, argc)) {
		return true
	} else if (alEqual(argc, 1) &&
		alTruthy(xaStrIn(hn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp", "functionp"))) {
		return true
	} else if (alEqual(argc, 1) && alTruthy(xaO2TfLenTypP(hn, xaTypInferVal(alHead(args), tenv, tstate)))) {
		return true
	} else if alTruthy(xaO2TfFxOpP(hn, argc)) {
		return xaO2TfAllFixnumP(args, sfenv, lex, tenv, tstate, totalset, globs)
	} else {
		return nil
	}
}

// Verifies every argument in a list is proven a strict 61-bit fixnum via `xa-o2-strict-fixnum-p`.
func xaO2TfAllFixnumP(args any, sfenv any, lex any, tenv any, tstate any, totalset any, globs any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xaO2StrictFixnumP(alHead(args), sfenv, lex, tenv, tstate, totalset, globs)) {
		return xaO2TfAllFixnumP(alTail(args), sfenv, lex, tenv, tstate, totalset, globs)
	} else {
		return nil
	}
}

// Recognizes unshadowed `else`/`otherwise` default-clause keywords in `cond` during totality analysis.
func xaO2TfCondKwP(tst any, lex any, funs any, globs any) any {
	return alAnd(
		symbolp(tst),
		func() any {
			return func() any {
				nm := alStr(tst)
				return ((alEqual(nm, "else") || alEqual(nm, "otherwise")) &&
					(xaSbHasP(nm, lex) == nil) &&
					(xaSbHasP(nm, funs) == nil) &&
					(xaSbHasP(stringDowncase(nm), globs) == nil))
			}()
		},
	)
}

// Pushes expressions paired with `(lex tenv sfenv)` onto the trap-free/totality analysis stack.
func xaO2TfPushXs(xs any, lex any, tenv any, sfenv any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaO2TfPushXs(alTail(xs), lex, tenv, sfenv, alCons([]any{alHead(xs), lex, tenv, sfenv}, stk))
	}
}

// Validates and pushes all `cond` test and body expressions onto the trap-free analysis stack.
func xaO2TfPushCond(cls any, lex any, tenv any, sfenv any, funs any, globs any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (xaProperListP(cl) == nil)) {
			return nil
		} else {
			s1 := func() any { if alTruthy(xaO2TfCondKwP(alHead(cl), lex, funs, globs)) { return xaO2TfPushXs(alTail(cl), lex, tenv, sfenv, stk) }; return xaO2TfPushXs(cl, lex, tenv, sfenv, stk) }()
			return xaO2TfPushCond(alTail(cls), lex, tenv, sfenv, funs, globs, s1)
		}
	}
}

// Validates and pushes all `case` clause bodies onto the trap-free analysis stack.
func xaO2TfPushCase(cls any, lex any, tenv any, sfenv any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (xaProperListP(cl) == nil)) {
			return nil
		} else {
			return xaO2TfPushCase(alTail(cls), lex, tenv, sfenv, xaO2TfPushXs(alTail(cl), lex, tenv, sfenv, stk))
		}
	}
}

// Extends `(lex tenv sfenv)` across `let` bindings and queues initializers for trap-free verification.
func xaO2TfBindLet(bnds any, allb any, olex any, otenv any, osf any, nlex any, ntenv any, nsf any, tstate any, mset any, totalset any, globs any, stk any) any {
	if (bnds == nil) {
		return []any{true, nlex, ntenv, nsf, stk}
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) ||
			(xaProperListP(b0) == nil) ||
			(pairp(alTail(b0)) == nil) ||
			(!(alTail(alTail(b0)) == nil)) ||
			(symbolp(xaMacBndVar(b0)) == nil)) {
			return nil
		} else {
			vn := alStr(xaMacBndVar(b0))
			rhs := nth(1, b0)
			ismut := (!(xaSbHasP(vn, mset) == nil))
			isdup := (xaO2BceCountBnd(allb, vn, 0) > 1)
			vt := func() any { if alTruthy(ismut) { return 0 }; return xaTypInferVal(rhs, otenv, tstate) }()
			vsf := func() any { if (alTruthy(ismut) || alTruthy(isdup)) { return nil }; return xaO2StrictFixnumP(rhs, osf, olex, otenv, tstate, totalset, globs) }()
			return xaO2TfBindLet(
				alTail(bnds),
				allb,
				olex,
				otenv,
				osf,
				xaAvlPut(vn, true, nlex),
				xaAvlPut(vn, vt, ntenv),
				xaAvlPut(vn, func() any { if alTruthy(vsf) { return true }; return nil }(), nsf),
				tstate,
				mset,
				totalset,
				globs,
				alCons([]any{rhs, olex, otenv, osf}, stk),
			)
		}
	}
}

// Sequentially extends `(lex tenv sfenv)` across `let*` bindings and queues initializers and body for
// trap-free verification.
func xaO2TfPushLetstar(bnds any, body any, lex any, tenv any, sfenv any, tstate any, mset any, totalset any, globs any, stk any) any {
	if (bnds == nil) {
		return alCons(true, xaO2TfPushXs(body, lex, tenv, sfenv, stk))
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) ||
			(xaProperListP(b0) == nil) ||
			(pairp(alTail(b0)) == nil) ||
			(!(alTail(alTail(b0)) == nil)) ||
			(symbolp(xaMacBndVar(b0)) == nil)) {
			return nil
		} else {
			vn := alStr(xaMacBndVar(b0))
			rhs := nth(1, b0)
			ismut := (!(xaSbHasP(vn, mset) == nil))
			vt := func() any { if alTruthy(ismut) { return 0 }; return xaTypInferVal(rhs, tenv, tstate) }()
			vsf := func() any { if alTruthy(ismut) { return nil }; return xaO2StrictFixnumP(rhs, sfenv, lex, tenv, tstate, totalset, globs) }()
			return xaO2TfPushLetstar(
				alTail(bnds),
				body,
				xaAvlPut(vn, true, lex),
				xaAvlPut(vn, vt, tenv),
				xaAvlPut(vn, func() any { if alTruthy(vsf) { return true }; return nil }(), sfenv),
				tstate,
				mset,
				totalset,
				globs,
				alCons([]any{rhs, lex, tenv, sfenv}, stk),
			)
		}
	}
}

// Explicit-stack totality/trap-free verifier proving an expression cannot raise runtime errors or perform side effects.
func xaO2TfLoop(stk any, totalset any, tstate any, funs any, ftypes any, stypes any, globs any, mset any) any {
	if (stk == nil) {
		return true
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, top)
		lex := nth(1, top)
		tenv := nth(2, top)
		sfenv := nth(3, top)
		if ((expr == nil) || numberp(expr) || stringp(expr) || alEq(expr, true)) {
			return xaO2TfLoop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset)
		} else if symbolp(expr) {
			nm := alStr(expr)
			if (alEqual(nm, "t") || alEqual(nm, "nil") || (!(xaSbHasP(nm, lex) == nil))) {
				return xaO2TfLoop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset)
			} else {
				return nil
			}
		} else if ((pairp(expr) == nil) || (xaProperListP(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			args := alTail(expr)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				if (alEqual(hn, "quote") && ((pairp(args) == nil) || (!(alTail(args) == nil)))) {
					return nil
				} else {
					return xaO2TfLoop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset)
				}
			} else if (alEqual(hn, "progn") || alEqual(hn, "and") || alEqual(hn, "or") || alEqual(hn, "values")) {
				return xaO2TfLoop(
					xaO2TfPushXs(args, lex, tenv, sfenv, rem),
					totalset,
					tstate,
					funs,
					ftypes,
					stypes,
					globs,
					mset,
				)
			} else if alEqual(hn, "if") {
				argc := xaListLen(args)
				if ((argc < 2) || (argc > 3)) {
					return nil
				} else {
					return xaO2TfLoop(
						xaO2TfPushXs(args, lex, tenv, sfenv, rem),
						totalset,
						tstate,
						funs,
						ftypes,
						stypes,
						globs,
						mset,
					)
				}
			} else if alEqual(hn, "cond") {
				cr := xaO2TfPushCond(args, lex, tenv, sfenv, funs, globs, rem)
				if (cr == nil) {
					return nil
				} else {
					return xaO2TfLoop(alTail(cr), totalset, tstate, funs, ftypes, stypes, globs, mset)
				}
			} else if alEqual(hn, "case") {
				if (pairp(args) == nil) {
					return nil
				} else {
					cr := xaO2TfPushCase(
						alTail(args),
						lex,
						tenv,
						sfenv,
						alCons([]any{alHead(args), lex, tenv, sfenv}, rem),
					)
					if (cr == nil) {
						return nil
					} else {
						return xaO2TfLoop(alTail(cr), totalset, tstate, funs, ftypes, stypes, globs, mset)
					}
				}
			} else if alEqual(hn, "let") {
				if ((pairp(args) == nil) || (xaProperListP(alHead(args)) == nil)) {
					return nil
				} else {
					lr := xaO2TfBindLet(
						alHead(args),
						alHead(args),
						lex,
						tenv,
						sfenv,
						lex,
						tenv,
						sfenv,
						tstate,
						mset,
						totalset,
						globs,
						rem,
					)
					if (lr == nil) {
						return nil
					} else {
						return xaO2TfLoop(
							xaO2TfPushXs(alTail(args), nth(1, lr), nth(2, lr), nth(3, lr), nth(4, lr)),
							totalset,
							tstate,
							funs,
							ftypes,
							stypes,
							globs,
							mset,
						)
					}
				}
			} else if alEqual(hn, "let*") {
				if ((pairp(args) == nil) || (xaProperListP(alHead(args)) == nil)) {
					return nil
				} else {
					lr := xaO2TfPushLetstar(
						alHead(args),
						alTail(args),
						lex,
						tenv,
						sfenv,
						tstate,
						mset,
						totalset,
						globs,
						rem,
					)
					if (lr == nil) {
						return nil
					} else {
						return xaO2TfLoop(alTail(lr), totalset, tstate, funs, ftypes, stypes, globs, mset)
					}
				}
			} else if alEqual(hn, "mv-let") {
				if ((pairp(args) == nil) ||
					(pairp(alTail(args)) == nil) ||
					(xaProperListP(alHead(args)) == nil) ||
					(xaO2ScAllSymsP(alHead(args)) == nil)) {
					return nil
				} else {
					vars := alHead(args)
					nlex := xaSymSetAddList(vars, lex)
					ntenv := xaTypEnvShadow(vars, tenv)
					nsf := xaO2SfenvShadow(vars, sfenv)
					return xaO2TfLoop(
						alCons([]any{nth(1, args), lex, tenv, sfenv}, xaO2TfPushXs(alTail(alTail(args)), nlex, ntenv, nsf, rem)),
						totalset,
						tstate,
						funs,
						ftypes,
						stypes,
						globs,
						mset,
					)
				}
			} else if (alEqual(hn, "lambda") ||
				alEqual(hn, "funcall") ||
				alEqual(hn, "apply") ||
				alEqual(hn, "catch-return") ||
				alEqual(hn, "return-val") ||
				alEqual(hn, "with-arena") ||
				alEqual(hn, "__xa_while") ||
				alEqual(hn, "__xa_setq") ||
				alEqual(hn, "__xa_uniq") ||
				alTruthy(xaInternalOpNameP(hn))) {
				return nil
			} else if (!(xaSbHasP(hn, lex) == nil)) {
				return nil
			} else {
				frec := xaSbGetVal(hn, funs)
				argc := xaListLen(args)
				if (!(frec == nil)) {
					if ((totalset == nil) ||
						alEqual(hn, alHead(tstate)) ||
						(xaSbHasP(hn, totalset) == nil) ||
						(!(alEqual(argc, nth(1, frec))))) {
						return nil
					} else {
						fthit := xaSbGetVal(hn, ftypes)
						ptypes := func() any { if (fthit == nil) { return nil }; return alHead(fthit) }()
						if alTruthy(xaO2TfArgsMatchP(args, ptypes, sfenv, lex, tenv, tstate, totalset, globs)) {
							return xaO2TfLoop(
								xaO2TfPushXs(args, lex, tenv, sfenv, rem),
								totalset,
								tstate,
								funs,
								ftypes,
								stypes,
								globs,
								mset,
							)
						} else {
							return nil
						}
					}
				} else if ((xaO2ShadowedP(hn, lex) == nil) &&
					alTruthy(xaO2TfSafeBiP(hn, args, argc, sfenv, lex, tenv, tstate, totalset, globs))) {
					return xaO2TfLoop(
						xaO2TfPushXs(args, lex, tenv, sfenv, rem),
						totalset,
						tstate,
						funs,
						ftypes,
						stypes,
						globs,
						mset,
					)
				} else {
					return nil
				}
			}
		}
	}
}

// Entry point testing whether an expression is provably pure and trap-free (enabling DCE and CSE/LICM hoisting).
func xaO2TfPureInP(expr any, lex any, tenv any, sfenv any, mset any, ctxinfo any) any {
	if (ctxinfo == nil) {
		return xaO2TrapfreePureP(expr, lex)
	} else {
		curfn := nth(0, ctxinfo)
		funs := nth(1, ctxinfo)
		typtbl := nth(3, ctxinfo)
		totalset := xaNthSafe(4, ctxinfo)
		globs := xaNthSafe(7, ctxinfo)
		ftypes := func() any { if (typtbl == nil) { return nil }; return alHead(typtbl) }()
		stypes := func() any { if (typtbl == nil) { return nil }; return alHead(alTail(typtbl)) }()
		tstate := []any{curfn, ftypes, stypes, mset, alSym("sound"), funs}
		return xaO2TfLoop(
			[]any{[]any{expr, lex, tenv, sfenv}},
			totalset,
			tstate,
			funs,
			ftypes,
			stypes,
			globs,
			mset,
		)
	}
}

// Dominating Pure-Call & Pure-Read Common Subexpression Elimination (-O2 CSE)
// Checks whether a type is a non-generic unboxed raw-f64 or raw-i64 struct (which cannot be read via
// generic `vec-ref` CSE).
func xaO2CseRawStructP(tp any, typtbl any) any {
	if ((stringp(tp) == nil) || (typtbl == nil)) {
		return nil
	} else {
		stypes := alHead(alTail(typtbl))
		if ((stypes == nil) || alTruthy(xaTypStypesGenericP(tp, stypes))) {
			return nil
		} else {
			rec := xaTypStypesRec(tp, stypes)
			if ((rec == nil) || (alHead(rec) < 0)) {
				return nil
			} else {
				return alOr(xaTypAllF64FieldsP(alTail(rec)), func() any { return xaTypAllI64FieldsP(alTail(rec)) })
			}
		}
	}
}

// Checks whether a type is a boxed struct or ADT whose `vec-ref`/`at` reads are pure and safe for `-O2` CSE.
func xaO2CseBoxedStructOrAdtP(tp any, typtbl any) any {
	if ((stringp(tp) == nil) || (typtbl == nil)) {
		return nil
	} else {
		stypes := alHead(alTail(typtbl))
		if (stypes == nil) {
			return nil
		} else {
			rec := xaTypStypesRec(tp, stypes)
			if (!(rec == nil)) {
				if (alHead(rec) < 0) {
					return true
				} else {
					return (xaO2CseRawStructP(tp, typtbl) == nil)
				}
			} else {
				low := stringDowncase(tp)
				dkey := func() any {
					if ((alLen(low) >= 5) && alEqual(alSub(low, 0, 5), "data:")) {
						return low
					} else if ((alLen(low) >= 7) && alEqual(alSub(low, 0, 7), "struct:")) {
						return alCat("data:", alSub(low, 7, alLen(low)))
					} else {
						return alCat("data:", low)
					}
				}()
				return xaSbHasP(dkey, stypes)
			}
		}
	}
}

// Queries slot 8 of `ctxinfo` for whether the module defines any raw unboxed structs (conservative `t` if absent).
func xaO2CtxHasrawP(ctxinfo any) any {
	if (xaListLen(ctxinfo) < 9) {
		return true
	} else {
		return (!(xaNthSafe(8, ctxinfo) == nil))
	}
}

// Unary pure builtins (`*-len`, `car`/`cdr`, predicates, `fx-`) eligible for dominating `-O2` CSE.
func xaO2CseBi1P(hn any) any {
	return xaStrIn(
		hn,
		"len",
		"string-length",
		"vec-len",
		"i64-vec-len",
		"f64-vec-len",
		"f32-vec-len",
		"i32-vec-len",
		"u8-vec-len",
		"slice-len",
		"map-len",
		"car",
		"cdr",
		"cadr",
		"cddr",
		"caar",
		"cdar",
		"null",
		"not",
		"pairp",
		"symbolp",
		"stringp",
		"numberp",
		"vecp",
		"__xa_plain_vec_p",
		"mapp",
		"f64p",
		"slicep",
		"pidp",
		"fx-",
		"i64-vecp",
		"f64-vecp",
		"f32-vecp",
		"i32-vecp",
		"u8-vecp",
		"functionp",
		"futurep",
	)
}

// Binary pure builtins and container reads (`at`/`vec-ref` on boxed types, `map-get`, `fx*`, comparisons)
// eligible for `-O2` CSE.
func xaO2CseBi2P(hn any, args any, rtenv any, mset any, ctxinfo any) any {
	if alEqual(hn, "at") {
		t0 := xaO2RwInferTyp(alHead(args), rtenv, mset, ctxinfo)
		hasraw := xaO2CtxHasrawP(ctxinfo)
		return alOr(
			xaStrIn(t0, "str", "slice", "i32-vec", "u8-vec", "map"),
			func() any {
				return alOr(
					(alEqual(t0, "vec") && (hasraw == nil)),
					func() any {
						return xaO2CseBoxedStructOrAdtP(t0, nth(3, ctxinfo))
					},
				)
			},
		)
	} else if alEqual(hn, "vec-ref") {
		t0 := xaO2RwInferTyp(alHead(args), rtenv, mset, ctxinfo)
		hasraw := xaO2CtxHasrawP(ctxinfo)
		return alOr(
			(alEqual(t0, "vec") && (hasraw == nil)),
			func() any {
				return xaO2CseBoxedStructOrAdtP(t0, nth(3, ctxinfo))
			},
		)
	} else {
		return xaStrIn(
			hn,
			"char-code-at",
			"byte",
			"i32-vec-ref",
			"u8-vec-ref",
			"map-get",
			"get",
			"map-has",
			"has",
			"fx+",
			"fx-",
			"fx*",
			"fx/",
			"fxmod",
			"fx<",
			"fx>",
			"fx<=",
			"fx>=",
			"fx=",
			"fxand",
			"fxor",
			"fxxor",
			"fxshl",
			"fxshr",
			"eq",
			"equal",
			"<",
			">",
			"<=",
			">=",
			"=",
			"bytes-skip-ws",
			"bytes-scan-atom",
			"bytes-u32-at",
		)
	}
}

// Limits `-O2` CSE to scalar, pure non-allocating calls so a temporary cannot drop secondary values.
func xaO2CseOpOkP(opname any, args any, argc any, oshad any, rtenv any, mset any, ctxinfo any) any {
	if ((ctxinfo == nil) ||
		alTruthy(xaO2SpecialHeadP(opname)) ||
		alTruthy(xaO2NoncallHeadP(opname)) ||
		(!(xaSbHasP(opname, oshad) == nil))) {
		return nil
	} else {
		funs := nth(1, ctxinfo)
		frec := xaSbGetVal(opname, funs)
		if (!(frec == nil)) {
			if (!(alEqual(argc, nth(1, frec)))) {
				return nil
			} else if (xaO2FunsPureRawP(opname, funs, xaNthSafe(6, ctxinfo), xaNthSafe(7, ctxinfo), nth(2, ctxinfo)) == nil) {
				return nil
			} else {
				noalloc0 := xaNthSafe(5, ctxinfo)
				return alAnd(
					xaSbHasP(opname, noalloc0),
					func() any {
						return xaO2FunctionSingleRetP(opname, funs, nth(7, ctxinfo), xaNthSafe(9, ctxinfo))
					},
				)
			}
		} else if alTruthy(xaO2ShadowedP(opname, oshad)) {
			return nil
		} else {
			binfo := xaBuiltinInfo(opname)
			if (binfo == nil) {
				return nil
			} else {
				rng := xaBuiltinArityRange(opname, alHead(binfo))
				if ((argc < alHead(rng)) || ((alTail(rng) >= 0) && (argc > alTail(rng)))) {
					return nil
				} else if alEqual(argc, 1) {
					return xaO2CseBi1P(opname)
				} else if alEqual(argc, 2) {
					return xaO2CseBi2P(opname, args, rtenv, mset, ctxinfo)
				} else {
					return (alEqual(argc, 3) && alEqual(opname, "bytes-find-byte"))
				}
			}
		}
	}
}

// Validates that all arguments to a CSE candidate are unmutated lexical vars or simple literals and
// collects watched names.
func xaO2CseArgsInfo(args any, vname any, rtenv any, oshad any, mset any, globs any, watched any) any {
	if (args == nil) {
		return alCons(true, watched)
	} else {
		a := alHead(args)
		if ((a == nil) || stringp(a) || alTruthy(xaO2FixnumLitP(a))) {
			nw := func() any { if (a == nil) { return func() any { if (xaSbHasP("nil", oshad) == nil) { return alCons("nil", watched) }; return nil }() }; return watched }()
			if ((a == nil) && (!(xaSbHasP("nil", oshad) == nil))) {
				return nil
			} else {
				return xaO2CseArgsInfo(alTail(args), vname, rtenv, oshad, mset, globs, nw)
			}
		} else if symbolp(a) {
			nm := alStr(a)
			if alEqual(nm, "t") {
				if (!(xaSbHasP("t", oshad) == nil)) {
					return nil
				} else {
					return xaO2CseArgsInfo(alTail(args), vname, rtenv, oshad, mset, globs, alCons("t", watched))
				}
			} else if alEqual(nm, "nil") {
				if (!(xaSbHasP("nil", oshad) == nil)) {
					return nil
				} else {
					return xaO2CseArgsInfo(alTail(args), vname, rtenv, oshad, mset, globs, alCons("nil", watched))
				}
			} else if (alEqual(nm, vname) ||
				alTruthy(xaO2SpecialHeadP(nm)) ||
				alTruthy(xaO2NoncallHeadP(nm)) ||
				(!(xaSbHasP(nm, mset) == nil))) {
				return nil
			} else if ((xaSbHasP(nm, rtenv) == nil) || (!(xaSbGet(stringDowncase(nm), globs) == nil))) {
				return nil
			} else {
				return xaO2CseArgsInfo(alTail(args), vname, rtenv, oshad, mset, globs, alCons(nm, watched))
			}
		} else if (pairp(a) &&
			symbolp(alHead(a)) &&
			alEqual(alStr(alHead(a)), "quote") &&
			pairp(alTail(a)) &&
			(alTail(alTail(a)) == nil)) {
			qv := nth(1, a)
			if ((qv == nil) || symbolp(qv) || stringp(qv) || alTruthy(xaO2FixnumLitP(qv))) {
				return xaO2CseArgsInfo(alTail(args), vname, rtenv, oshad, mset, globs, watched)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Checks whether any sibling parallel `let` binding shadows one of a CSE candidate's watched names.
func xaO2CseOtherBindsP(watched any, allb any, idx any, cur any) any {
	if (watched == nil) {
		return nil
	} else if alTruthy(xaO2LetOtherBindsP(allb, idx, cur, alHead(watched))) {
		return true
	} else {
		return xaO2CseOtherBindsP(alTail(watched), allb, idx, cur)
	}
}

// Tests whether any variable or operator name in a CSE candidate's watched list is shadowed in `shad`.
func xaO2CseAnyShadP(watched any, shad any) any {
	if (watched == nil) {
		return nil
	} else if (!(xaSbHasP(alHead(watched), shad) == nil)) {
		return true
	} else {
		return xaO2CseAnyShadP(alTail(watched), shad)
	}
}

// Queues `let*` RHSs and body for CSE occurrence search, stopping once a sequential binding shadows a watched name.
func xaO2CsePushLetstar(bnds any, body any, shad any, stk any, watched any) any {
	if (bnds == nil) {
		return xaPushExprsWith(shad, stk, body)
	} else {
		b0 := alHead(bnds)
		s1 := alCons(alCons(nth(1, b0), shad), stk)
		nshad := xaAvlPut(alStr(xaMacBndVar(b0)), true, shad)
		if alTruthy(xaO2CseAnyShadP(watched, nshad)) {
			return s1
		} else {
			return xaO2CsePushLetstar(alTail(bnds), body, nshad, s1, watched)
		}
	}
}

// Explicit-stack scan checking whether a dominating CSE RHS expression recurs unshadowed in its scope.
func xaO2CseOccursLoop(stk any, rhs any, watched any) any {
	if (stk == nil) {
		return nil
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		shad := alTail(top)
		if ((pairp(expr) == nil) || alTruthy(xaO2CseAnyShadP(watched, shad))) {
			return xaO2CseOccursLoop(rem, rhs, watched)
		} else if alTruthy(xaAstEqualP(expr, rhs)) {
			return true
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2CseOccursLoop(xaPushExprsWith(shad, rem, expr), rhs, watched)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2CseOccursLoop(rem, rhs, watched)
				} else if alEqual(hn, "let") {
					bnds := alHead(args)
					nshad := xaSymSetAddList(xaO2LetBndNames(bnds, nil), shad)
					s1 := xaPushLetRhss(bnds, shad, rem)
					s2 := func() any { if alTruthy(xaO2CseAnyShadP(watched, nshad)) { return s1 }; return xaPushExprsWith(nshad, s1, alTail(args)) }()
					return xaO2CseOccursLoop(s2, rhs, watched)
				} else if alEqual(hn, "let*") {
					return xaO2CseOccursLoop(
						xaO2CsePushLetstar(alHead(args), alTail(args), shad, rem, watched),
						rhs,
						watched,
					)
				} else if alEqual(hn, "mv-let") {
					nshad := xaSymSetAddList(alHead(args), shad)
					s1 := alCons(alCons(nth(1, args), shad), rem)
					s2 := func() any { if alTruthy(xaO2CseAnyShadP(watched, nshad)) { return s1 }; return xaPushExprsWith(nshad, s1, alTail(alTail(args))) }()
					return xaO2CseOccursLoop(s2, rhs, watched)
				} else if alEqual(hn, "lambda") {
					nshad := xaSymSetAddList(alHead(args), shad)
					s1 := func() any { if alTruthy(xaO2CseAnyShadP(watched, nshad)) { return rem }; return xaPushExprsWith(nshad, rem, alTail(args)) }()
					return xaO2CseOccursLoop(s1, rhs, watched)
				} else if alEqual(hn, "cond") {
					return xaO2CseOccursLoop(xaPushCondClauses(args, shad, rem), rhs, watched)
				} else if alEqual(hn, "case") {
					return xaO2CseOccursLoop(
						alCons(alCons(alHead(args), shad), xaPushCaseClauses(alTail(args), shad, rem)),
						rhs,
						watched,
					)
				} else if alEqual(hn, "__xa_setq") {
					return xaO2CseOccursLoop(
						func() any { if pairp(alTail(args)) { return alCons(alCons(nth(1, args), shad), rem) }; return rem }(),
						rhs,
						watched,
					)
				} else {
					return xaO2CseOccursLoop(xaPushExprsWith(shad, rem, args), rhs, watched)
				}
			}
		}
	}
}

// Explicit-stack CSE list rewriter replacing repeated pure expressions with their dominating binding variable.
func xaO2CseRwList(xs any, shad any, kstk any, rhs any, repl any, watched any) any {
	if (xs == nil) {
		return xaO2CseRwCont(nil, kstk, rhs, repl, watched)
	} else {
		return xaO2CseRwEval(
			alHead(xs),
			shad,
			alCons([]any{0, nil, alTail(xs), shad}, kstk),
			rhs,
			repl,
			watched,
		)
	}
}

// Explicit-stack CSE rewriter processing `case` clause bodies while skipping datum keys.
func xaO2CseRwClauses(cls any, shad any, kstk any, rhs any, repl any, watched any) any {
	if (cls == nil) {
		return xaO2CseRwCont(nil, kstk, rhs, repl, watched)
	} else {
		cl0 := alHead(cls)
		return xaO2CseRwList(
			alTail(cl0),
			shad,
			alCons([]any{4, nil, alTail(cls), alHead(cl0), shad}, kstk),
			rhs,
			repl,
			watched,
		)
	}
}

// Explicit-stack CSE rewriter for `let*` stopping substitution once any watched name is shadowed.
func xaO2CseRwLetstar(bnds any, body any, shad any, kstk any, rhs any, repl any, watched any) any {
	if (bnds == nil) {
		if alTruthy(xaO2CseAnyShadP(watched, shad)) {
			return xaO2CseRwCont(alCons(alSym("let*"), alCons(nil, body)), kstk, rhs, repl, watched)
		} else {
			return xaO2CseRwList(body, shad, alCons([]any{1, []any{alSym("let*"), nil}}, kstk), rhs, repl, watched)
		}
	} else {
		b0 := alHead(bnds)
		return xaO2CseRwEval(
			nth(1, b0),
			shad,
			alCons([]any{2, alSym("let*"), nil, alTail(bnds), body, alHead(b0), shad, true}, kstk),
			rhs,
			repl,
			watched,
		)
	}
}

// Explicit-stack `-O2` CSE rewriter substituting matching unshadowed subexpressions with the dominating
// variable `repl`.
func xaO2CseRwEval(expr any, shad any, kstk any, rhs any, repl any, watched any) any {
	if ((pairp(expr) == nil) || alTruthy(xaO2CseAnyShadP(watched, shad))) {
		return xaO2CseRwCont(expr, kstk, rhs, repl, watched)
	} else if alTruthy(xaAstEqualP(expr, rhs)) {
		return xaO2CseRwCont(repl, kstk, rhs, repl, watched)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaO2CseRwList(expr, shad, kstk, rhs, repl, watched)
		} else {
			hn := alStr(hd)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaO2CseRwCont(expr, kstk, rhs, repl, watched)
			} else {
				return xaO2CseRwForm(hd, hn, args, shad, kstk, rhs, repl, watched)
			}
		}
	}
}

// Special-form dispatcher for `-O2` CSE rewriting maintaining shadow sets across `let*`, `mv-let`,
// `lambda`, and `case`.
func xaO2CseRwForm(hd any, hn any, args any, shad any, kstk any, rhs any, repl any, watched any) any {
	if alEqual(hn, "let") {
		bnds := alHead(args)
		if (bnds == nil) {
			return xaO2CseRwList(alTail(args), shad, alCons([]any{1, []any{hd, nil}}, kstk), rhs, repl, watched)
		} else {
			b0 := alHead(bnds)
			return xaO2CseRwEval(
				nth(1, b0),
				shad,
				alCons([]any{2, hd, nil, alTail(bnds), alTail(args), alHead(b0), shad, nil}, kstk),
				rhs,
				repl,
				watched,
			)
		}
	} else if alEqual(hn, "let*") {
		return xaO2CseRwLetstar(alHead(args), alTail(args), shad, kstk, rhs, repl, watched)
	} else if alEqual(hn, "cond") {
		if (args == nil) {
			return xaO2CseRwCont([]any{hd}, kstk, rhs, repl, watched)
		} else {
			return xaO2CseRwList(
				alHead(args),
				shad,
				alCons([]any{3, nil, alTail(args), shad}, alCons([]any{1, []any{hd}}, kstk)),
				rhs,
				repl,
				watched,
			)
		}
	} else if alEqual(hn, "case") {
		return xaO2CseRwEval(
			alHead(args),
			shad,
			alCons([]any{5, hd, alTail(args), shad}, kstk),
			rhs,
			repl,
			watched,
		)
	} else if alEqual(hn, "mv-let") {
		vars := alHead(args)
		nshad := xaSymSetAddList(vars, shad)
		return xaO2CseRwEval(
			nth(1, args),
			shad,
			alCons([]any{8, vars, alTail(alTail(args)), nshad}, kstk),
			rhs,
			repl,
			watched,
		)
	} else if alEqual(hn, "lambda") {
		nshad := xaSymSetAddList(alHead(args), shad)
		if alTruthy(xaO2CseAnyShadP(watched, nshad)) {
			return xaO2CseRwCont(alCons(hd, args), kstk, rhs, repl, watched)
		} else {
			return xaO2CseRwList(
				alTail(args),
				nshad,
				alCons([]any{1, []any{hd, alHead(args)}}, kstk),
				rhs,
				repl,
				watched,
			)
		}
	} else if alEqual(hn, "__xa_setq") {
		return xaO2CseRwList(
			alTail(args),
			shad,
			alCons([]any{1, []any{hd, alHead(args)}}, kstk),
			rhs,
			repl,
			watched,
		)
	} else {
		return xaO2CseRwList(args, shad, alCons([]any{1, []any{hd}}, kstk), rhs, repl, watched)
	}
}

// Continuation machine for `xa-o2-cse-rw-eval` rebuilding rewritten ASTs after CSE substitution.
func xaO2CseRwCont(val any, kstk any, rhs any, repl any, watched any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2CseRwCont(reverse(ndone), rem, rhs, repl, watched)
			} else {
				return xaO2CseRwEval(
					alHead(todo),
					nth(3, fr),
					alCons([]any{0, ndone, alTail(todo), nth(3, fr)}, rem),
					rhs,
					repl,
					watched,
				)
			}
		} else if alEqual(kind, 1) {
			return xaO2CseRwCont(xaAppendFast(nth(1, fr), val), rem, rhs, repl, watched)
		} else if alEqual(kind, 2) {
			hd := nth(1, fr)
			vsym := nth(5, fr)
			ndone := alCons([]any{vsym, val}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			cshad := nth(6, fr)
			isstar := nth(7, fr)
			nshad := func() any { if alTruthy(isstar) { return xaAvlPut(alStr(xaMacBndVar([]any{vsym, nil})), true, cshad) }; return cshad }()
			if (btodo == nil) {
				rbnds := reverse(ndone)
				fshad := func() any { if alTruthy(isstar) { return nshad }; return xaSymSetAddList(xaO2LetBndNames(rbnds, nil), cshad) }()
				if alTruthy(xaO2CseAnyShadP(watched, fshad)) {
					return xaO2CseRwCont(alCons(hd, alCons(rbnds, body)), rem, rhs, repl, watched)
				} else {
					return xaO2CseRwList(body, fshad, alCons([]any{1, []any{hd, rbnds}}, rem), rhs, repl, watched)
				}
			} else {
				bn := alHead(btodo)
				return xaO2CseRwEval(
					nth(1, bn),
					nshad,
					alCons([]any{2, hd, ndone, alTail(btodo), body, alHead(bn), nshad, isstar}, rem),
					rhs,
					repl,
					watched,
				)
			}
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2CseRwCont(reverse(ndone), rem, rhs, repl, watched)
			} else {
				return xaO2CseRwList(
					alHead(todo),
					nth(3, fr),
					alCons([]any{3, ndone, alTail(todo), nth(3, fr)}, rem),
					rhs,
					repl,
					watched,
				)
			}
		} else if alEqual(kind, 4) {
			ncl := alCons(nth(3, fr), val)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2CseRwCont(reverse(ndone), rem, rhs, repl, watched)
			} else {
				nxt := alHead(todo)
				return xaO2CseRwList(
					alTail(nxt),
					nth(4, fr),
					alCons([]any{4, ndone, alTail(todo), alHead(nxt), nth(4, fr)}, rem),
					rhs,
					repl,
					watched,
				)
			}
		} else if alEqual(kind, 5) {
			return xaO2CseRwClauses(
				nth(2, fr),
				nth(3, fr),
				alCons([]any{1, []any{nth(1, fr), val}}, rem),
				rhs,
				repl,
				watched,
			)
		} else {
			vars := nth(1, fr)
			body := nth(2, fr)
			nshad := nth(3, fr)
			if alTruthy(xaO2CseAnyShadP(watched, nshad)) {
				return xaO2CseRwCont(alCons(alSym("mv-let"), alCons(vars, alCons(val, body))), rem, rhs, repl, watched)
			} else {
				return xaO2CseRwList(
					body,
					nshad,
					alCons([]any{1, []any{alSym("mv-let"), vars, val}}, rem),
					rhs,
					repl,
					watched,
				)
			}
		}
	}
}

// Attempts dominating CSE for one `let`/`let*` binding: checks eligibility, verifies recurrence, and
// rewrites the scope.
func xaO2TryCseIn(vname any, rhs any, scope any, allb any, idx any, isstar any, oshad any, rtenv any, mset any, globs any, ctxinfo any) any {
	if (alEqual(vname, "nil") ||
		alEqual(vname, "t") ||
		(!(xaSbHasP(vname, mset) == nil)) ||
		(!(xaSbGet(stringDowncase(vname), globs) == nil))) {
		return nil
	} else if ((pairp(rhs) == nil) || (symbolp(alHead(rhs)) == nil)) {
		return nil
	} else {
		opname := alStr(alHead(rhs))
		args := alTail(rhs)
		argc := xaListLen(args)
		if (alEqual(opname, vname) ||
			(xaO2CseOpOkP(opname, args, argc, oshad, rtenv, mset, ctxinfo) == nil)) {
			return nil
		} else {
			ai := xaO2CseArgsInfo(args, vname, rtenv, oshad, mset, globs, []any{vname, opname})
			if (ai == nil) {
				return nil
			} else {
				watched := alTail(ai)
				if ((isstar == nil) && alTruthy(xaO2CseOtherBindsP(watched, allb, idx, 0))) {
					return nil
				} else if alTruthy(xaO2CseOccursLoop(xaPushExprsWith(nil, nil, scope), rhs, watched)) {
					return xaO2CseRwList(scope, nil, nil, rhs, alSym(vname), watched)
				} else {
					return nil
				}
			}
		}
	}
}

// Tests whether a binding RHS is a cheap constant (nil, fixnum, quoted sym) or unmutated lexical var safe
// for copy propagation.
func xaO2CopyPropRhsP(rhs any, vname any, mset any, globs any, tshad any, lex any) any {
	if (rhs == nil) {
		return true
	} else if alTruthy(xaO2FixnumLitP(rhs)) {
		return true
	} else if (pairp(rhs) &&
		symbolp(alHead(rhs)) &&
		alEqual(alStr(alHead(rhs)), "quote") &&
		pairp(alTail(rhs)) &&
		(alTail(alTail(rhs)) == nil) &&
		symbolp(nth(1, rhs))) {
		return true
	} else if symbolp(rhs) {
		yn := alStr(rhs)
		if (alEqual(yn, "nil") || (alEqual(yn, "t") && (tshad == nil))) {
			return true
		} else if (alEqual(yn, vname) || alTruthy(xaO2SpecialHeadP(yn))) {
			return nil
		} else {
			return ((xaSbHasP(yn, mset) == nil) &&
				(xaSbGet(stringDowncase(yn), globs) == nil) &&
				(!(xaSbHasP(yn, lex) == nil)))
		}
	} else {
		return nil
	}
}

// Recognizes core special-form heads that cannot be treated as ordinary variables or call targets in `-O2` rewrites.
func xaO2SpecialHeadP(hn any) any {
	return xaStrIn(
		hn,
		"if",
		"and",
		"or",
		"progn",
		"__xa_while",
		"catch-return",
		"return-val",
		"values",
		"with-arena",
		"let",
		"let*",
		"cond",
		"case",
		"mv-let",
		"lambda",
		"__xa_setq",
		"quote",
		"__xa_vec_lit",
		"__xa_uniq",
	)
}

// Extracts the variable name of a symbol copy-prop RHS (returning nil for `nil` or non-symbols) for capture checking.
func xaO2CopyPropSymName(rhs any) any {
	if symbolp(rhs) {
		yn := alStr(rhs)
		if alEqual(yn, "nil") {
			return nil
		} else {
			return yn
		}
	} else {
		return nil
	}
}

// Names the `-O2` rewriter must never copy-propagate (ctxinfo slot 10): the function's `!T` parameters (from `utbl`)
// and every `let`/`let*` binder initialized by a `(__xa_uniq base ...)` cast anywhere in its body (by name).
func xaO2FnUniqNames(fn any, params any, body any, utbl any) any {
	uhit := func() any { if (utbl == nil) { return nil }; return xaUqUtblGet(fn, utbl) }()
	pu := func() any { if ((uhit == nil) || (alTail(uhit) == nil)) { return nil }; return alHead(alTail(uhit)) }()
	return xaO2UniqBindersLoop([]any{body}, xaO2UniqParamNames(params, pu, nil))
}

// Adds every parameter whose `utbl` uniqueness slot is non-nil to the unique-name set.
func xaO2UniqParamNames(params any, pu any, acc any) any {
	if ((params == nil) || (pu == nil)) {
		return acc
	} else {
		return xaO2UniqParamNames(
			alTail(params),
			alTail(pu),
			func() any { if (alHead(pu) == nil) { return acc }; return xaAvlPut(alStr(alHead(params)), true, acc) }(),
		)
	}
}

// Recognize a compiler-internal `(__xa_uniq ...)` wrapper marking a uniquely owned FBIP value.
func xaUqWrapP(expr any) any {
	return (pairp(expr) &&
		symbolp(alHead(expr)) &&
		alEqual(alStr(alHead(expr)), "__xa_uniq") &&
		pairp(alTail(expr)) &&
		pairp(alTail(alTail(expr))))
}

// Adds the binders of a `let`/`let*` binding list whose initializer is a `(__xa_uniq <base> ...)` cast.
func xaO2UniqBndsAdd(bnds any, acc any) any {
	if (pairp(bnds) == nil) {
		return acc
	} else {
		b := alHead(bnds)
		return xaO2UniqBndsAdd(
			alTail(bnds),
			func() any {
				if (pairp(b) &&
					pairp(alTail(b)) &&
					alTruthy(xaUqWrapP(nth(1, b))) &&
					(!(nth(1, nth(1, b)) == nil))) {
					return xaAvlPut(alStr(xaMacBndVar(b)), true, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Explicit-stack walk collecting every unique (`__xa_uniq`-initialized) `let`/`let*` binder in a function body.
func xaO2UniqBindersLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (pairp(x) == nil) {
			return xaO2UniqBindersLoop(rem, acc)
		} else if (symbolp(alHead(x)) &&
			(alEqual(alStr(alHead(x)), "quote") || alEqual(alStr(alHead(x)), "__xa_vec_lit"))) {
			return xaO2UniqBindersLoop(rem, acc)
		} else if (symbolp(alHead(x)) &&
			(alEqual(alStr(alHead(x)), "let") || alEqual(alStr(alHead(x)), "let*")) &&
			pairp(alTail(x))) {
			return xaO2UniqBindersLoop(
				alCons(alHead(alTail(x)), alCons(alTail(alTail(x)), rem)),
				xaO2UniqBndsAdd(alHead(alTail(x)), acc),
			)
		} else {
			return xaO2UniqBindersLoop(alCons(alHead(x), alCons(alTail(x), rem)), acc)
		}
	}
}

// Copy-propagating a unique variable would let every later use of its shared alias reach the consumed `!T`
// value, which codegen still updates in place (`rt_fbip_*`), so such bindings are kept as real copies.
func xaO2UniqSymP(rhs any, ctxinfo any) any {
	return alAnd(
		symbolp(rhs),
		func() any {
			return func() any {
				uset := xaNthSafe(10, ctxinfo)
				return ((!(uset == nil)) && (!(xaSbHasP(alStr(rhs), uset) == nil)))
			}()
		},
	)
}

// Explicit-stack check ensuring a copy-propagated symbol `yn` is never shadowed or mutated inside the target scope.
func xaO2VarNotBoundLoop(stk any, yn any) any {
	if (stk == nil) {
		return true
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if (pairp(expr) == nil) {
			return xaO2VarNotBoundLoop(rem, yn)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2VarNotBoundLoop(xaRevPrepend(expr, rem), yn)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2VarNotBoundLoop(rem, yn)
				} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
					if alTruthy(xaEuvBndsHasP(alHead(args), yn)) {
						return nil
					} else {
						return xaO2VarNotBoundLoop(xaRevPrepend(alTail(args), xaPushMcRhss(alHead(args), rem)), yn)
					}
				} else if alEqual(hn, "mv-let") {
					if alTruthy(xaEuvSymInListP(alHead(args), yn)) {
						return nil
					} else {
						return xaO2VarNotBoundLoop(alCons(nth(1, args), xaRevPrepend(alTail(alTail(args)), rem)), yn)
					}
				} else if alEqual(hn, "lambda") {
					if alTruthy(xaEuvSymInListP(alHead(args), yn)) {
						return nil
					} else {
						return xaO2VarNotBoundLoop(xaRevPrepend(alTail(args), rem), yn)
					}
				} else if alEqual(hn, "cond") {
					return xaO2VarNotBoundLoop(xaLeafCondPush(args, rem), yn)
				} else if alEqual(hn, "case") {
					return xaO2VarNotBoundLoop(alCons(alHead(args), xaRefScanPushCase(alTail(args), rem)), yn)
				} else if alEqual(hn, "__xa_setq") {
					if (pairp(args) && symbolp(alHead(args)) && alEqual(alStr(alHead(args)), yn)) {
						return nil
					} else {
						return xaO2VarNotBoundLoop(
							func() any { if pairp(alTail(args)) { return alCons(nth(1, args), rem) }; return rem }(),
							yn,
						)
					}
				} else {
					return xaO2VarNotBoundLoop(xaRevPrepend(args, rem), yn)
				}
			}
		}
	}
}

// Capture-avoidance guard verifying `yn` is neither rebound nor assigned anywhere in `exprs`.
func xaO2VarNotBoundInP(exprs any, yn any) any {
	return xaO2VarNotBoundLoop(exprs, yn)
}

// Explicit-stack list substitution helper for `-O2` copy propagation.
func xaO2SubstList(xs any, shad any, kstk any, vname any, repl any) any {
	if (xs == nil) {
		return xaO2SubstCont(nil, kstk, vname, repl)
	} else {
		return xaO2SubstEval(alHead(xs), shad, alCons([]any{0, nil, alTail(xs), shad}, kstk), vname, repl)
	}
}

// Explicit-stack substitution helper rewriting `case` clause bodies during `-O2` copy propagation.
func xaO2SubstClauses(cls any, shad any, kstk any, vname any, repl any) any {
	if (cls == nil) {
		return xaO2SubstCont(nil, kstk, vname, repl)
	} else {
		cl0 := alHead(cls)
		return xaO2SubstList(
			alTail(cl0),
			shad,
			alCons([]any{4, nil, alTail(cls), alHead(cl0), shad}, kstk),
			vname,
			repl,
		)
	}
}

// Explicit-stack `let*` substitution helper tracking sequential shadowing during `-O2` copy propagation.
func xaO2SubstLetstar(bnds any, body any, shad any, kstk any, vname any, repl any) any {
	if (bnds == nil) {
		return xaO2SubstList(body, shad, alCons([]any{1, []any{alSym("let*"), nil}}, kstk), vname, repl)
	} else {
		b0 := alHead(bnds)
		return xaO2SubstEval(
			nth(1, b0),
			shad,
			alCons([]any{2, alSym("let*"), nil, alTail(bnds), body, alHead(b0), shad, true}, kstk),
			vname,
			repl,
		)
	}
}

// Explicit-stack capture-avoiding variable substitution engine replacing unshadowed `vname` with `repl`.
func xaO2SubstEval(expr any, shad any, kstk any, vname any, repl any) any {
	if symbolp(expr) {
		if (alEqual(alStr(expr), vname) && (xaSbHasP(vname, shad) == nil)) {
			return xaO2SubstCont(repl, kstk, vname, repl)
		} else {
			return xaO2SubstCont(expr, kstk, vname, repl)
		}
	} else if (pairp(expr) == nil) {
		return xaO2SubstCont(expr, kstk, vname, repl)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaO2SubstList(expr, shad, kstk, vname, repl)
		} else {
			hn := alStr(hd)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaO2SubstCont(expr, kstk, vname, repl)
			} else {
				return xaO2SubstForm(hd, hn, args, shad, kstk, vname, repl)
			}
		}
	}
}

// Identifies control/internal heads (`if`, `progn`, `and`, `or`, `__xa_*`) that are never substituted as
// call-position variables.
func xaO2NoncallHeadP(hn any) any {
	return alOr(
		xaStrIn(
			hn,
			"if",
			"progn",
			"and",
			"or",
			"__xa_while",
			"values",
			"with-arena",
			"catch-return",
			"return-val",
		),
		func() any {
			return xaInternalOpNameP(hn)
		},
	)
}

// Special-form dispatcher for `-O2` substitution; wraps call-head variable replacements in `(progn repl)`
// to preserve call syntax.
func xaO2SubstForm(hd any, hn any, args any, shad any, kstk any, vname any, repl any) any {
	if alEqual(hn, "let") {
		bnds := alHead(args)
		if (bnds == nil) {
			return xaO2SubstList(alTail(args), shad, alCons([]any{1, []any{hd, nil}}, kstk), vname, repl)
		} else {
			b0 := alHead(bnds)
			return xaO2SubstEval(
				nth(1, b0),
				shad,
				alCons([]any{2, hd, nil, alTail(bnds), alTail(args), alHead(b0), shad, nil}, kstk),
				vname,
				repl,
			)
		}
	} else if alEqual(hn, "let*") {
		return xaO2SubstLetstar(alHead(args), alTail(args), shad, kstk, vname, repl)
	} else if alEqual(hn, "cond") {
		if (args == nil) {
			return xaO2SubstCont([]any{hd}, kstk, vname, repl)
		} else {
			return xaO2SubstList(
				alHead(args),
				shad,
				alCons([]any{3, nil, alTail(args), shad}, alCons([]any{1, []any{hd}}, kstk)),
				vname,
				repl,
			)
		}
	} else if alEqual(hn, "case") {
		return xaO2SubstEval(alHead(args), shad, alCons([]any{5, hd, alTail(args), shad}, kstk), vname, repl)
	} else if alEqual(hn, "mv-let") {
		vars := alHead(args)
		nshad := xaSymSetAddList(vars, shad)
		return xaO2SubstEval(
			nth(1, args),
			shad,
			alCons([]any{8, vars, alTail(alTail(args)), nshad}, kstk),
			vname,
			repl,
		)
	} else if alEqual(hn, "lambda") {
		nshad := xaSymSetAddList(alHead(args), shad)
		return xaO2SubstList(alTail(args), nshad, alCons([]any{1, []any{hd, alHead(args)}}, kstk), vname, repl)
	} else if alEqual(hn, "__xa_setq") {
		return xaO2SubstList(alTail(args), shad, alCons([]any{1, []any{hd, alHead(args)}}, kstk), vname, repl)
	} else {
		operator := func() any {
			if (alEqual(hn, vname) &&
				(xaSbHasP(hn, shad) == nil) &&
				(xaO2SpecialHeadP(hn) == nil) &&
				(xaO2NoncallHeadP(hn) == nil)) {
				return []any{alSym("progn"), repl}
			} else {
				return hd
			}
		}()
		return xaO2SubstList(args, shad, alCons([]any{1, []any{operator}}, kstk), vname, repl)
	}
}

// Continuation handler for `xa-o2-subst-eval` rebuilding substituted lists, bindings, and clauses.
func xaO2SubstCont(val any, kstk any, vname any, repl any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2SubstCont(reverse(ndone), rem, vname, repl)
			} else {
				return xaO2SubstEval(
					alHead(todo),
					nth(3, fr),
					alCons([]any{0, ndone, alTail(todo), nth(3, fr)}, rem),
					vname,
					repl,
				)
			}
		} else if alEqual(kind, 1) {
			return xaO2SubstCont(xaAppendFast(nth(1, fr), val), rem, vname, repl)
		} else if alEqual(kind, 2) {
			hd := nth(1, fr)
			vsym := nth(5, fr)
			ndone := alCons([]any{vsym, val}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			cshad := nth(6, fr)
			isstar := nth(7, fr)
			nshad := func() any { if alTruthy(isstar) { return xaAvlPut(alStr(vsym), true, cshad) }; return cshad }()
			if (btodo == nil) {
				rbnds := reverse(ndone)
				fshad := func() any { if alTruthy(isstar) { return nshad }; return xaSymSetAddList(xaLetBindNames(rbnds, nil), cshad) }()
				return xaO2SubstList(body, fshad, alCons([]any{1, []any{hd, rbnds}}, rem), vname, repl)
			} else {
				bn := alHead(btodo)
				return xaO2SubstEval(
					nth(1, bn),
					nshad,
					alCons([]any{2, hd, ndone, alTail(btodo), body, alHead(bn), nshad, isstar}, rem),
					vname,
					repl,
				)
			}
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2SubstCont(reverse(ndone), rem, vname, repl)
			} else {
				return xaO2SubstList(
					alHead(todo),
					nth(3, fr),
					alCons([]any{3, ndone, alTail(todo), nth(3, fr)}, rem),
					vname,
					repl,
				)
			}
		} else if alEqual(kind, 4) {
			ncl := alCons(nth(3, fr), val)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2SubstCont(reverse(ndone), rem, vname, repl)
			} else {
				nxt := alHead(todo)
				return xaO2SubstList(
					alTail(nxt),
					nth(4, fr),
					alCons([]any{4, ndone, alTail(todo), alHead(nxt), nth(4, fr)}, rem),
					vname,
					repl,
				)
			}
		} else if alEqual(kind, 5) {
			return xaO2SubstClauses(
				nth(2, fr),
				nth(3, fr),
				alCons([]any{1, []any{nth(1, fr), val}}, rem),
				vname,
				repl,
			)
		} else {
			return xaO2SubstList(
				nth(2, fr),
				nth(3, fr),
				alCons([]any{1, []any{alSym("mv-let"), nth(1, fr), val}}, rem),
				vname,
				repl,
			)
		}
	}
}

// Top-level entry point substituting `vname -> repl` across a list of expressions.
func xaO2SubstExprs(exprs any, vname any, repl any) any {
	return xaO2SubstList(exprs, nil, nil, vname, repl)
}

// Tests whether a binding list introduces a binding for `nm`.
func xaO2BndNamesHasP(bnds any, nm any) any {
	if (bnds == nil) {
		return nil
	} else if alEqual(alStr(xaMacBndVar(alHead(bnds))), nm) {
		return true
	} else {
		return xaO2BndNamesHasP(alTail(bnds), nm)
	}
}

// Extracts bound variable symbols from a `let`/`let*` binding list (handling typed binders via `xa-mac-bnd-var`).
func xaO2LetBndNames(bnds any, acc any) any {
	if (bnds == nil) {
		return reverse(acc)
	} else {
		return xaO2LetBndNames(alTail(bnds), alCons(xaMacBndVar(alHead(bnds)), acc))
	}
}

// Attempts `-O2` copy/constant propagation for a single parallel `let` binding, respecting shadowing and mutation.
func xaO2TryCopyPropLet(vname any, rhs any, allb any, idx any, body any, mset any, globs any, tshad any, lex any) any {
	if ((!(xaSbHasP(vname, mset) == nil)) || alTruthy(xaO2LetOtherBindsP(allb, idx, 0, vname))) {
		return nil
	} else if (xaO2CopyPropRhsP(rhs, vname, mset, globs, tshad, lex) == nil) {
		return nil
	} else {
		yn := xaO2CopyPropSymName(rhs)
		if ((yn == nil) ||
			((xaO2LetOtherBindsP(allb, idx, 0, yn) == nil) && alTruthy(xaO2VarNotBoundInP(body, yn)))) {
			return alCons(true, xaO2SubstExprs(body, vname, rhs))
		} else {
			return nil
		}
	}
}

// Attempts `-O2` copy/constant propagation for a `let*` binding into its remaining bindings and body.
func xaO2TryCopyPropLetstar(vname any, rhs any, scope any, mset any, globs any, tshad any, lex any) any {
	if (!(xaSbHasP(vname, mset) == nil)) {
		return nil
	} else if (xaO2CopyPropRhsP(rhs, vname, mset, globs, tshad, lex) == nil) {
		return nil
	} else {
		yn := xaO2CopyPropSymName(rhs)
		if ((yn == nil) || alTruthy(xaO2VarNotBoundInP(scope, yn))) {
			return alCons(true, xaO2SubstExprs(scope, vname, rhs))
		} else {
			return nil
		}
	}
}

// Verifies every binding RHS in a list satisfies `xa-o2-trapfree-pure-p`.
func xaO2AllTrapfreePureRhssP(bnds any, shad any) any {
	if (bnds == nil) {
		return true
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b)) && alTruthy(xaO2TrapfreePureP(nth(1, b), shad))) {
			return xaO2AllTrapfreePureRhssP(alTail(bnds), shad)
		} else {
			return nil
		}
	}
}

// Attempts `-O2` slice deforestation/sinking for `(v (slice s i j))`, prepending `__xa_slice_chk` unless
// all paths check bounds.
func xaO2TrySinkSlice(vname any, rhs any, scope any, mset any, globs any, rhsShad any, bodyShad any) any {
	if (!(xaO2ShadowedP("slice", rhsShad) == nil)) {
		return nil
	} else {
		sl := xaO2SliceCallP(rhs)
		if (sl == nil) {
			return nil
		} else {
			s := nth(0, sl)
			i := nth(1, sl)
			j := nth(2, sl)
			if (alTruthy(xaO2SimpleImmP(s, vname, mset, globs, rhsShad)) &&
				alTruthy(xaO2SimpleImmP(i, vname, mset, globs, rhsShad)) &&
				alTruthy(xaO2SimpleImmP(j, vname, mset, globs, rhsShad))) {
				sn := xaO2ImmName(s)
				in := xaO2ImmName(i)
				jn := xaO2ImmName(j)
				shads := alCons(nil, xaAvlPut(vname, true, bodyShad))
				sc := xaO2ScSeq(scope, alCons(0, 1), shads, nil, nil, nil, nil, vname, sn, in, jn)
				if ((!(sc == nil)) && (alHead(sc) <= 1)) {
					rw := xaO2SrwList(scope, shads, nil, vname, s, i, j)
					if alEqual(alTail(sc), 2) {
						return rw
					} else {
						return alCons([]any{alSym("__xa_slice_chk"), s, i, j}, rw)
					}
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Explicit-stack symbol collector gathering all existing names in scope so SRA temporaries never collide.
func xaO2SraUsedLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			return xaO2SraUsedLoop(rem, xaAvlPut(alStr(x), true, acc))
		} else if pairp(x) {
			return xaO2SraUsedLoop(alCons(alHead(x), alCons(alTail(x), rem)), acc)
		} else {
			return xaO2SraUsedLoop(rem, acc)
		}
	}
}

// Initializes the collision-avoidance symbol set for `-O2` scalar replacement of aggregates (SRA).
func xaO2SraUsedInit(exprs any, bnds any, kept any) any {
	return xaO2SraUsedLoop([]any{exprs, bnds, kept}, nil)
}

// Allocates a fresh `__sra_<n>` temporary symbol disjoint from local names, functions, and globals.
func xaO2SraFreshSym(ctr any, used any, eshad any, funs any, globs any) any {
	nm := alCat("__sra_", alStr(ctr))
	if ((!(xaSbHasP(nm, used) == nil)) ||
		(!(xaSbHasP(nm, eshad) == nil)) ||
		(!(xaSbGet(nm, funs) == nil)) ||
		(!(xaSbGet(nm, globs) == nil)) ||
		(!(xaSbGet(stringDowncase(nm), globs) == nil))) {
		return xaO2SraFreshSym((ctr + 1), used, eshad, funs, globs)
	} else {
		return alCons(alSym(nm), alCons((ctr + 1), xaAvlPut(nm, true, used)))
	}
}

// Allocates one `__sra_<n>` binding per field of a scalar-replaced `cons`, `vec`, or raw struct constructor.
func xaO2SraMkSyms(elems any, ctr any, used any, eshad any, funs any, globs any, syms_acc any, rev_bnds any) any {
	if (elems == nil) {
		return []any{reverse(syms_acc), rev_bnds, ctr, used}
	} else {
		fr := xaO2SraFreshSym(ctr, used, eshad, funs, globs)
		s := alHead(fr)
		nctr := alHead(alTail(fr))
		nused := alTail(alTail(fr))
		return xaO2SraMkSyms(
			alTail(elems),
			nctr,
			nused,
			eshad,
			funs,
			globs,
			alCons(s, syms_acc),
			alCons([]any{s, alHead(elems)}, rev_bnds),
		)
	}
}

// Runs gradual type inference inside the `-O2` AST rewriter using the current `tenv`, `mset`, and `ctxinfo`.
func xaO2RwInferTyp(expr any, tenv any, mset any, ctxinfo any) any {
	typtbl := nth(3, ctxinfo)
	ftypes := func() any { if (typtbl == nil) { return nil }; return alHead(typtbl) }()
	stypes := func() any { if (typtbl == nil) { return nil }; return alHead(alTail(typtbl)) }()
	return xaTypInferVal(
		expr,
		tenv,
		[]any{nth(0, ctxinfo), ftypes, stypes, mset, alSym("sound"), nth(1, ctxinfo)},
	)
}

// Verifies every field expression of a raw-f64/raw-i64 struct has the exact required element type before
// SRA eliminates its tag check.
func xaO2SraAllTypP(es any, want any, tenv any, mset any, ctxinfo any) any {
	if (es == nil) {
		return true
	} else if alEqual(xaO2RwInferTyp(alHead(es), tenv, mset, ctxinfo), want) {
		return xaO2SraAllTypP(alTail(es), want, tenv, mset, ctxinfo)
	} else {
		return nil
	}
}

// Verifies slot 0 of a raw struct constructor is a constant quoted symbol or symbol before SRA.
func xaO2SraTagConstP(e any) any {
	return ((!(xaO2EqSymQ(e) == nil)) || symbolp(e))
}

// Recognizes an SRA-eligible constructor RHS (`cons`, `vec`, or type-verified raw-f64/raw-i64 struct) and
// returns its layout spec.
func xaO2SraRhsSpec(rhs any, shad any, rhsTenv any, mset any, ctxinfo any) any {
	if ((pairp(rhs) == nil) || (symbolp(alHead(rhs)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(rhs))
		args := alTail(rhs)
		if (!(xaO2ShadowedP(hn, shad) == nil)) {
			return nil
		} else if (alEqual(hn, "cons") && alEqual(xaListLen(args), 2)) {
			return []any{alSym("cons"), 0, 2, args}
		} else if alEqual(hn, "vec") {
			return []any{alSym("vec"), 0, xaListLen(args), args}
		} else if alEqual(hn, "__xa_raw_f64_struct") {
			nlen := xaListLen(args)
			if ((nlen >= 2) &&
				(nlen <= 7) &&
				alTruthy(xaO2SraTagConstP(alHead(args))) &&
				alTruthy(xaO2SraAllTypP(alTail(args), "f64", rhsTenv, mset, ctxinfo))) {
				return []any{alSym("__xa_raw_f64_struct"), 0, nlen, args}
			} else {
				return nil
			}
		} else if alEqual(hn, "__xa_raw_i64_struct") {
			nlen := xaListLen(args)
			if ((nlen >= 2) &&
				(nlen <= 7) &&
				alTruthy(xaO2SraTagConstP(alHead(args))) &&
				alTruthy(xaO2SraAllTypP(alTail(args), 1, rhsTenv, mset, ctxinfo))) {
				return []any{alSym("__xa_raw_i64_struct"), 0, nlen, args}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Checks whether a consumer call on an SRA candidate is a statically in-bounds field read, length, or type predicate.
func xaO2SraValidReadP(kind any, minidx any, n any, elemsOrCnt any, hn any, args any, argc any) any {
	if alEq(kind, alSym("cons")) {
		return (alEqual(argc, 1) &&
			(alEqual(hn, "car") ||
				alEqual(hn, "cdr") ||
				alEqual(hn, "pairp") ||
				alEqual(hn, "null") ||
				alEqual(hn, "not")))
	} else if (alEqual(argc, 1) && (alEqual(hn, "vecp") || alEqual(hn, "null") || alEqual(hn, "not"))) {
		return true
	} else if (alEqual(argc, 1) && (alEqual(hn, "vec-len") || alEqual(hn, "len"))) {
		return true
	} else if (alEqual(argc, 2) && (alEqual(hn, "vec-ref") || alEqual(hn, "at"))) {
		ci := nth(1, args)
		return (numberp(ci) && (ci >= minidx) && (ci < elemsOrCnt))
	} else {
		return alAnd(
			alEqual(argc, 2),
			func() any {
				return alAnd(
					((alEq(kind, alSym("__xa_raw_f64_struct")) && alEqual(hn, "__xa_raw_f64_ref")) ||
						(alEq(kind, alSym("__xa_raw_i64_struct")) && alEqual(hn, "__xa_raw_i64_ref"))),
					func() any {
						return func() any {
							ci := nth(1, args)
							return (numberp(ci) && (ci >= 1) && (ci < elemsOrCnt))
						}()
					},
				)
			},
		)
	}
}

// Pushes expressions with `(imm-shad op-shad in-lam)` onto the `-O2` SRA non-escape verifier stack.
func xaO2SraPushCheck(es any, imm any, op any, inLam any, stk any) any {
	if (es == nil) {
		return stk
	} else {
		return xaO2SraPushCheck(alTail(es), imm, op, inLam, alCons([]any{alHead(es), imm, op, inLam}, stk))
	}
}

// Queues all `cond` test and body expressions onto the SRA non-escape check stack.
func xaO2SraPushCondChk(cls any, imm any, op any, inLam any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaO2SraPushCondChk(alTail(cls), imm, op, inLam, xaO2SraPushCheck(cl, imm, op, inLam, stk))
		} else {
			return xaO2SraPushCondChk(alTail(cls), imm, op, inLam, stk)
		}
	}
}

// Queues all `case` clause bodies onto the SRA non-escape check stack.
func xaO2SraPushCaseChk(cls any, imm any, op any, inLam any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaO2SraPushCaseChk(
				alTail(cls),
				imm,
				op,
				inLam,
				xaO2SraPushCheck(alTail(cl), imm, op, inLam, stk),
			)
		} else {
			return xaO2SraPushCaseChk(alTail(cls), imm, op, inLam, stk)
		}
	}
}

// Queues `let*` initializers and body with incrementally updated shadow sets for SRA non-escape checking.
func xaO2SraLetstarChk(bnds any, body any, imm any, op any, inLam any, stk any) any {
	if (bnds == nil) {
		return alCons(true, xaO2SraPushCheck(body, imm, op, inLam, stk))
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (symbolp(alHead(b0)) == nil) || (pairp(alTail(b0)) == nil)) {
			return nil
		} else {
			bnm := alStr(alHead(b0))
			nimm := xaAvlPut(bnm, true, imm)
			nop := xaAvlPut(bnm, true, op)
			return xaO2SraLetstarChk(
				alTail(bnds),
				body,
				nimm,
				nop,
				inLam,
				alCons([]any{nth(1, b0), imm, op, inLam}, stk),
			)
		}
	}
}

// Explicit-stack non-escape check proving an aggregate binding is only used in valid non-escaping reads,
// predicates, or `if` truthiness.
func xaO2SraCheckLoop(stk any, vname any, kind any, minidx any, nlen any) any {
	if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, it)
		imm := nth(1, it)
		op := nth(2, it)
		inLam := nth(3, it)
		if symbolp(expr) {
			if (alEqual(alStr(expr), vname) && (xaSbHasP(vname, imm) == nil)) {
				return nil
			} else {
				return xaO2SraCheckLoop(rem, vname, kind, minidx, nlen)
			}
		} else if (pairp(expr) == nil) {
			return xaO2SraCheckLoop(rem, vname, kind, minidx, nlen)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2SraCheckLoop(xaO2SraPushCheck(expr, imm, op, inLam, rem), vname, kind, minidx, nlen)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2SraCheckLoop(rem, vname, kind, minidx, nlen)
				} else if (alEqual(hn, vname) && (xaSbHasP(vname, imm) == nil)) {
					return nil
				} else if alEqual(hn, "lambda") {
					if ((pairp(args) == nil) || (xaO2ScAllSymsP(alHead(args)) == nil)) {
						return nil
					} else {
						nimm := xaSymSetAddList(alHead(args), imm)
						nop := xaSymSetAddList(alHead(args), op)
						return xaO2SraCheckLoop(
							xaO2SraPushCheck(alTail(args), nimm, nop, true, rem),
							vname,
							kind,
							minidx,
							nlen,
						)
					}
				} else if alEqual(hn, "let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(xaO2ScLetBndsOkP(alHead(args)) == nil)) {
						return nil
					} else {
						bnds := alHead(args)
						bnames := xaO2LetBndNames(bnds, nil)
						nimm := xaSymSetAddList(bnames, imm)
						nop := xaSymSetAddList(bnames, op)
						s1 := xaO2SraPushCheck(alTail(args), nimm, nop, inLam, rem)
						return xaO2SraCheckLoop(
							xaO2SraPushCheck(xaO2CollectRhss(bnds, nil), imm, op, inLam, s1),
							vname,
							kind,
							minidx,
							nlen,
						)
					}
				} else if alEqual(hn, "let*") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						lr := xaO2SraLetstarChk(alHead(args), alTail(args), imm, op, inLam, rem)
						if (lr == nil) {
							return nil
						} else {
							return xaO2SraCheckLoop(alTail(lr), vname, kind, minidx, nlen)
						}
					}
				} else if alEqual(hn, "mv-let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(pairp(alTail(alTail(args))) == nil) ||
						(xaO2ScAllSymsP(alHead(args)) == nil)) {
						return nil
					} else {
						nimm := xaSymSetAddList(alHead(args), imm)
						nop := xaSymSetAddList(alHead(args), op)
						s1 := xaO2SraPushCheck(alTail(alTail(args)), nimm, nop, inLam, rem)
						return xaO2SraCheckLoop(alCons([]any{nth(1, args), imm, op, inLam}, s1), vname, kind, minidx, nlen)
					}
				} else if alEqual(hn, "cond") {
					return xaO2SraCheckLoop(xaO2SraPushCondChk(args, imm, op, inLam, rem), vname, kind, minidx, nlen)
				} else if alEqual(hn, "case") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						return xaO2SraCheckLoop(
							alCons([]any{alHead(args), imm, op, inLam}, xaO2SraPushCaseChk(alTail(args), imm, op, inLam, rem)),
							vname,
							kind,
							minidx,
							nlen,
						)
					}
				} else if alEqual(hn, "__xa_setq") {
					if ((pairp(args) == nil) || (symbolp(alHead(args)) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else if (alEqual(alStr(alHead(args)), vname) && (xaSbHasP(vname, imm) == nil)) {
						return nil
					} else {
						return xaO2SraCheckLoop(xaO2SraPushCheck(alTail(args), imm, op, inLam, rem), vname, kind, minidx, nlen)
					}
				} else {
					argc := xaListLen(args)
					if ((inLam == nil) &&
						(xaSbHasP(vname, imm) == nil) &&
						alEqual(hn, "if") &&
						(alEqual(argc, 2) || alEqual(argc, 3)) &&
						alTruthy(xaO2IsVarP(alHead(args), vname))) {
						return xaO2SraCheckLoop(xaO2SraPushCheck(alTail(args), imm, op, inLam, rem), vname, kind, minidx, nlen)
					} else if ((inLam == nil) &&
						(xaSbHasP(vname, imm) == nil) &&
						(xaO2ShadowedP(hn, op) == nil) &&
						pairp(args) &&
						alTruthy(xaO2IsVarP(alHead(args), vname)) &&
						alTruthy(xaO2SraValidReadP(kind, minidx, nlen, nlen, hn, args, argc))) {
						return xaO2SraCheckLoop(rem, vname, kind, minidx, nlen)
					} else {
						return xaO2SraCheckLoop(xaO2SraPushCheck(args, imm, op, inLam, rem), vname, kind, minidx, nlen)
					}
				}
			}
		}
	}
}

// Maps each SRA-eligible read (`car`/`cdr`/`vec-ref`/`len`/`pairp`/`vecp`/`null`) to its replacement scalar
// temp or constant.
func xaO2SraReplVal(hn any, args any, kind any, nlen any, syms any) any {
	if alEq(kind, alSym("cons")) {
		if alEqual(hn, "car") {
			return nth(0, syms)
		} else if alEqual(hn, "cdr") {
			return nth(1, syms)
		} else if alEqual(hn, "pairp") {
			return []any{alSym("quote"), true}
		} else {
			return nil
		}
	} else if alEqual(hn, "vecp") {
		return []any{alSym("quote"), true}
	} else if (alEqual(hn, "null") || alEqual(hn, "not")) {
		return nil
	} else if (alEqual(hn, "vec-len") || alEqual(hn, "len")) {
		return nlen
	} else {
		return nth(nth(1, args), syms)
	}
}

// Explicit-stack list rewriter replacing reads of a scalar-replaced aggregate with scalar temps or constants.
func xaO2SraRwList(xs any, imm any, op any, kstk any, vname any, kind any, minidx any, nlen any, syms any) any {
	if (xs == nil) {
		return xaO2SraRwCont(nil, kstk, vname, kind, minidx, nlen, syms)
	} else {
		return xaO2SraRwEval(
			alHead(xs),
			imm,
			op,
			alCons([]any{0, nil, alTail(xs), imm, op}, kstk),
			vname,
			kind,
			minidx,
			nlen,
			syms,
		)
	}
}

// Explicit-stack SRA rewriter processing `case` clause bodies.
func xaO2SraRwClauses(cls any, imm any, op any, kstk any, vname any, kind any, minidx any, nlen any, syms any) any {
	if (cls == nil) {
		return xaO2SraRwCont(nil, kstk, vname, kind, minidx, nlen, syms)
	} else {
		cl0 := alHead(cls)
		return xaO2SraRwList(
			alTail(cl0),
			imm,
			op,
			alCons([]any{4, nil, alTail(cls), alHead(cl0), imm, op}, kstk),
			vname,
			kind,
			minidx,
			nlen,
			syms,
		)
	}
}

// Explicit-stack SRA rewriter threading shadow sets across `let*` bindings and body.
func xaO2SraRwLetstar(bnds any, body any, imm any, op any, kstk any, vname any, kind any, minidx any, nlen any, syms any) any {
	if (bnds == nil) {
		return xaO2SraRwList(
			body,
			imm,
			op,
			alCons([]any{1, []any{alSym("let*"), nil}}, kstk),
			vname,
			kind,
			minidx,
			nlen,
			syms,
		)
	} else {
		b0 := alHead(bnds)
		return xaO2SraRwEval(
			nth(1, b0),
			imm,
			op,
			alCons([]any{2, alSym("let*"), nil, alTail(bnds), body, alHead(b0), imm, op, true}, kstk),
			vname,
			kind,
			minidx,
			nlen,
			syms,
		)
	}
}

// Explicit-stack SRA AST rewriter replacing field reads with `__sra_*` temps and `(if v ...)` tests with `(if 't ...)`.
func xaO2SraRwEval(expr any, imm any, op any, kstk any, vname any, kind any, minidx any, nlen any, syms any) any {
	if (pairp(expr) == nil) {
		return xaO2SraRwCont(expr, kstk, vname, kind, minidx, nlen, syms)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaO2SraRwList(expr, imm, op, kstk, vname, kind, minidx, nlen, syms)
		} else {
			hn := alStr(hd)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaO2SraRwCont(expr, kstk, vname, kind, minidx, nlen, syms)
			} else {
				argc := xaListLen(args)
				if ((xaSbHasP(vname, imm) == nil) &&
					(xaO2ShadowedP(hn, op) == nil) &&
					pairp(args) &&
					alTruthy(xaO2IsVarP(alHead(args), vname)) &&
					alTruthy(xaO2SraValidReadP(kind, minidx, nlen, nlen, hn, args, argc))) {
					return xaO2SraRwCont(xaO2SraReplVal(hn, args, kind, nlen, syms), kstk, vname, kind, minidx, nlen, syms)
				} else if ((xaSbHasP(vname, imm) == nil) &&
					alEqual(hn, "if") &&
					(alEqual(argc, 2) || alEqual(argc, 3)) &&
					alTruthy(xaO2IsVarP(alHead(args), vname))) {
					return xaO2SraRwList(
						alTail(args),
						imm,
						op,
						alCons([]any{1, []any{alSym("if"), []any{alSym("quote"), true}}}, kstk),
						vname,
						kind,
						minidx,
						nlen,
						syms,
					)
				} else if alEqual(hn, "let") {
					bnds := alHead(args)
					if (bnds == nil) {
						return xaO2SraRwList(
							alTail(args),
							imm,
							op,
							alCons([]any{1, []any{hd, nil}}, kstk),
							vname,
							kind,
							minidx,
							nlen,
							syms,
						)
					} else {
						b0 := alHead(bnds)
						return xaO2SraRwEval(
							nth(1, b0),
							imm,
							op,
							alCons([]any{2, hd, nil, alTail(bnds), alTail(args), alHead(b0), imm, op, nil}, kstk),
							vname,
							kind,
							minidx,
							nlen,
							syms,
						)
					}
				} else if alEqual(hn, "let*") {
					return xaO2SraRwLetstar(alHead(args), alTail(args), imm, op, kstk, vname, kind, minidx, nlen, syms)
				} else if alEqual(hn, "cond") {
					if (args == nil) {
						return xaO2SraRwCont([]any{hd}, kstk, vname, kind, minidx, nlen, syms)
					} else {
						return xaO2SraRwList(
							alHead(args),
							imm,
							op,
							alCons([]any{3, nil, alTail(args), imm, op}, alCons([]any{1, []any{hd}}, kstk)),
							vname,
							kind,
							minidx,
							nlen,
							syms,
						)
					}
				} else if alEqual(hn, "case") {
					return xaO2SraRwEval(
						alHead(args),
						imm,
						op,
						alCons([]any{5, hd, alTail(args), imm, op}, kstk),
						vname,
						kind,
						minidx,
						nlen,
						syms,
					)
				} else if alEqual(hn, "mv-let") {
					vars := alHead(args)
					nimm := xaSymSetAddList(vars, imm)
					nop := xaSymSetAddList(vars, op)
					return xaO2SraRwEval(
						nth(1, args),
						imm,
						op,
						alCons([]any{8, vars, alTail(alTail(args)), nimm, nop}, kstk),
						vname,
						kind,
						minidx,
						nlen,
						syms,
					)
				} else if alEqual(hn, "lambda") {
					nimm := xaSymSetAddList(alHead(args), imm)
					nop := xaSymSetAddList(alHead(args), op)
					return xaO2SraRwList(
						alTail(args),
						nimm,
						nop,
						alCons([]any{1, []any{hd, alHead(args)}}, kstk),
						vname,
						kind,
						minidx,
						nlen,
						syms,
					)
				} else if alEqual(hn, "__xa_setq") {
					return xaO2SraRwList(
						alTail(args),
						imm,
						op,
						alCons([]any{1, []any{hd, alHead(args)}}, kstk),
						vname,
						kind,
						minidx,
						nlen,
						syms,
					)
				} else {
					return xaO2SraRwList(args, imm, op, alCons([]any{1, []any{hd}}, kstk), vname, kind, minidx, nlen, syms)
				}
			}
		}
	}
}

// Continuation handler for `xa-o2-sra-rw-eval` rebuilding rewritten forms after scalar replacement.
func xaO2SraRwCont(val any, kstk any, vname any, kind any, minidx any, nlen any, syms any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		fk := alHead(fr)
		if alEqual(fk, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2SraRwCont(reverse(ndone), rem, vname, kind, minidx, nlen, syms)
			} else {
				return xaO2SraRwEval(
					alHead(todo),
					nth(3, fr),
					nth(4, fr),
					alCons([]any{0, ndone, alTail(todo), nth(3, fr), nth(4, fr)}, rem),
					vname,
					kind,
					minidx,
					nlen,
					syms,
				)
			}
		} else if alEqual(fk, 1) {
			return xaO2SraRwCont(xaAppendFast(nth(1, fr), val), rem, vname, kind, minidx, nlen, syms)
		} else if alEqual(fk, 2) {
			hd := nth(1, fr)
			vsym := nth(5, fr)
			ndone := alCons([]any{vsym, val}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			cimm := nth(6, fr)
			cop := nth(7, fr)
			isstar := nth(8, fr)
			bnm := alStr(xaMacBndVar([]any{vsym, nil}))
			nimm := func() any { if alTruthy(isstar) { return xaAvlPut(bnm, true, cimm) }; return cimm }()
			nop := func() any { if alTruthy(isstar) { return xaAvlPut(bnm, true, cop) }; return cop }()
			if (btodo == nil) {
				rbnds := reverse(ndone)
				bnames := xaO2LetBndNames(rbnds, nil)
				fimm := func() any { if alTruthy(isstar) { return nimm }; return xaSymSetAddList(bnames, cimm) }()
				fop := func() any { if alTruthy(isstar) { return nop }; return xaSymSetAddList(bnames, cop) }()
				return xaO2SraRwList(
					body,
					fimm,
					fop,
					alCons([]any{1, []any{hd, rbnds}}, rem),
					vname,
					kind,
					minidx,
					nlen,
					syms,
				)
			} else {
				bn := alHead(btodo)
				return xaO2SraRwEval(
					nth(1, bn),
					nimm,
					nop,
					alCons([]any{2, hd, ndone, alTail(btodo), body, alHead(bn), nimm, nop, isstar}, rem),
					vname,
					kind,
					minidx,
					nlen,
					syms,
				)
			}
		} else if alEqual(fk, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2SraRwCont(reverse(ndone), rem, vname, kind, minidx, nlen, syms)
			} else {
				return xaO2SraRwList(
					alHead(todo),
					nth(3, fr),
					nth(4, fr),
					alCons([]any{3, ndone, alTail(todo), nth(3, fr), nth(4, fr)}, rem),
					vname,
					kind,
					minidx,
					nlen,
					syms,
				)
			}
		} else if alEqual(fk, 4) {
			ncl := alCons(nth(3, fr), val)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaO2SraRwCont(reverse(ndone), rem, vname, kind, minidx, nlen, syms)
			} else {
				nxt := alHead(todo)
				return xaO2SraRwList(
					alTail(nxt),
					nth(4, fr),
					nth(5, fr),
					alCons([]any{4, ndone, alTail(todo), alHead(nxt), nth(4, fr), nth(5, fr)}, rem),
					vname,
					kind,
					minidx,
					nlen,
					syms,
				)
			}
		} else if alEqual(fk, 5) {
			return xaO2SraRwClauses(
				nth(2, fr),
				nth(3, fr),
				nth(4, fr),
				alCons([]any{1, []any{nth(1, fr), val}}, rem),
				vname,
				kind,
				minidx,
				nlen,
				syms,
			)
		} else {
			return xaO2SraRwList(
				nth(2, fr),
				nth(3, fr),
				nth(4, fr),
				alCons([]any{1, []any{alSym("mv-let"), nth(1, fr), val}}, rem),
				vname,
				kind,
				minidx,
				nlen,
				syms,
			)
		}
	}
}

// Attempts `-O2` SRA on a `cons`/`vec`/raw-struct binding: checks non-escape, allocates scalar temps, and
// rewrites all reads.
func xaO2TrySra(vname any, rhs any, scope any, allb any, kept any, mset any, globs any, rhsShad any, bodyShad any, rhsTenv any, ctxinfo any) any {
	if (!(xaSbHasP(vname, mset) == nil)) {
		return nil
	} else {
		sp := xaO2SraRhsSpec(rhs, rhsShad, rhsTenv, mset, ctxinfo)
		if (sp == nil) {
			return nil
		} else {
			kind := nth(0, sp)
			minidx := nth(1, sp)
			nlen := nth(2, sp)
			elems := nth(3, sp)
			if (xaO2SraCheckLoop(xaO2SraPushCheck(scope, nil, bodyShad, nil, nil), vname, kind, minidx, nlen) == nil) {
				return nil
			} else {
				used := xaO2SraUsedInit(scope, allb, kept)
				funs := func() any { if (ctxinfo == nil) { return nil }; return nth(1, ctxinfo) }()
				mk := xaO2SraMkSyms(elems, 0, used, bodyShad, funs, globs, nil, nil)
				syms := nth(0, mk)
				revBnds := nth(1, mk)
				rw := xaO2SraRwList(scope, nil, bodyShad, nil, vname, kind, minidx, nlen, syms)
				return alCons(revBnds, rw)
			}
		}
	}
}

// Wrapper invoking `xa-o2-strict-fixnum-p` inside the `-O2` AST rewriter from `ctxinfo`.
func xaO2RwStrictFixnumP(expr any, sfenv any, shad any, tenv any, mset any, ctxinfo any) any {
	curfn := nth(0, ctxinfo)
	funs := nth(1, ctxinfo)
	typtbl := nth(3, ctxinfo)
	totalset := xaNthSafe(4, ctxinfo)
	globs := xaNthSafe(7, ctxinfo)
	ftypes := func() any { if (typtbl == nil) { return nil }; return alHead(typtbl) }()
	stypes := func() any { if (typtbl == nil) { return nil }; return alHead(alTail(typtbl)) }()
	tstate := []any{curfn, ftypes, stypes, mset, alSym("sound"), funs}
	return xaO2StrictFixnumP(expr, sfenv, shad, tenv, tstate, totalset, globs)
}

// Evaluates sound gradual types for each element of a `(vec ...)` constructor expression.
func xaO2RwElemTypesLoop(xs any, tenv any, mset any, ctxinfo any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaO2RwElemTypesLoop(
			alTail(xs),
			tenv,
			mset,
			ctxinfo,
			alCons(xaO2RwInferTyp(alHead(xs), tenv, mset, ctxinfo), acc),
		)
	}
}

// Returns the list of sound element types when `rhs` is an unshadowed `(vec ...)` constructor, else nil.
func xaO2RwVecElemTypes(rhs any, shad any, tenv any, mset any, ctxinfo any) any {
	if (pairp(rhs) &&
		symbolp(alHead(rhs)) &&
		alEqual(alStr(alHead(rhs)), "vec") &&
		(xaO2ShadowedP("vec", shad) == nil) &&
		pairp(alTail(rhs))) {
		return xaO2RwElemTypesLoop(alTail(rhs), tenv, mset, ctxinfo, nil)
	} else {
		return nil
	}
}

// Extends `cvenv` across parallel `let` bindings with sound `(vec ...)` element types for unmutated, non-duplicate bindings.
func xaO2RwBindLetCvenv(rbnds any, allb any, oshad any, otenv any, ocv any, mset any, ctxinfo any, acc any) any {
	if (rbnds == nil) {
		return acc
	} else {
		b := alHead(rbnds)
		bnm := alStr(xaMacBndVar(b))
		cv := func() any { if ((!(xaSbHasP(bnm, mset) == nil)) || (xaO2BceCountBnd(allb, bnm, 0) > 1)) { return nil }; return xaO2RwVecElemTypes(nth(1, b), oshad, otenv, mset, ctxinfo) }()
		return xaO2RwBindLetCvenv(
			alTail(rbnds),
			allb,
			oshad,
			otenv,
			ocv,
			mset,
			ctxinfo,
			xaAvlPut(bnm, cv, acc),
		)
	}
}

// Extends `tenv` across parallel `let` bindings with inferred types of unmutated RHSs.
func xaO2RwBindLetTenv(rbnds any, otenv any, mset any, ctxinfo any, acc any) any {
	if (rbnds == nil) {
		return acc
	} else {
		b := alHead(rbnds)
		bnm := alStr(xaMacBndVar(b))
		bt := func() any { if (!(xaSbHasP(bnm, mset) == nil)) { return 0 }; return xaO2RwInferTyp(nth(1, b), otenv, mset, ctxinfo) }()
		return xaO2RwBindLetTenv(alTail(rbnds), otenv, mset, ctxinfo, xaAvlPut(bnm, bt, acc))
	}
}

// Extends `sfenv` across parallel `let` bindings with strict-fixnum proofs for unmutated, non-duplicate bindings.
func xaO2RwBindLetSfenv(rbnds any, allb any, oshad any, otenv any, osf any, mset any, ctxinfo any, acc any) any {
	if (rbnds == nil) {
		return acc
	} else {
		b := alHead(rbnds)
		bnm := alStr(xaMacBndVar(b))
		ok := func() any { if ((!(xaSbHasP(bnm, mset) == nil)) || (xaO2BceCountBnd(allb, bnm, 0) > 1)) { return nil }; return xaO2RwStrictFixnumP(nth(1, b), osf, oshad, otenv, mset, ctxinfo) }()
		return xaO2RwBindLetSfenv(
			alTail(rbnds),
			allb,
			oshad,
			otenv,
			osf,
			mset,
			ctxinfo,
			xaAvlPut(bnm, func() any { if alTruthy(ok) { return true }; return nil }(), acc),
		)
	}
}

// Bottom-up `-O2` optimizer for parallel `let`: tries SRA, slice sinking, copy prop, CSE, and trap-free DCE
// per binding.
func xaO2SimplifyLetLoop(bnds any, allb any, idx any, body any, mset any, globs any, shad any, bshad any, otenv any, osf any, ctxinfo any, kept any) any {
	if (bnds == nil) {
		rk := reverse(kept)
		if (rk == nil) {
			return xaO2WrapBodyExprs(body)
		} else {
			return alCons(alSym("let"), alCons(rk, body))
		}
	} else {
		b := alHead(bnds)
		vname := alStr(xaMacBndVar(b))
		rhs := nth(1, b)
		keep := alOr(pairp(alHead(b)), func() any { return xaO2LetOtherBindsP(allb, idx, 0, vname) })
		sra := func() any { if alTruthy(keep) { return nil }; return xaO2TrySra(vname, rhs, body, allb, kept, mset, globs, shad, bshad, otenv, ctxinfo) }()
		if (!(sra == nil)) {
			return xaO2SimplifyLetLoop(
				alTail(bnds),
				allb,
				(idx + 1),
				alTail(sra),
				mset,
				globs,
				shad,
				bshad,
				otenv,
				osf,
				ctxinfo,
				xaAppendFast(alHead(sra), kept),
			)
		} else {
			sl := func() any { if ((keep == nil) && alTruthy(xaO2AllTrapfreePureRhssP(alTail(bnds), shad))) { return xaO2SliceCallP(rhs) }; return nil }()
			rw := func() any {
				if ((sl == nil) ||
					alTruthy(xaO2LetOtherBindsP(allb, idx, 0, vname)) ||
					alTruthy(xaO2LetOtherBindsP(allb, idx, 0, xaO2ImmName(nth(0, sl)))) ||
					alTruthy(xaO2LetOtherBindsP(allb, idx, 0, xaO2ImmName(nth(1, sl)))) ||
					alTruthy(xaO2LetOtherBindsP(allb, idx, 0, xaO2ImmName(nth(2, sl))))) {
					return nil
				} else {
					return xaO2TrySinkSlice(vname, rhs, body, mset, globs, shad, bshad)
				}
			}()
			if (!(rw == nil)) {
				return xaO2SimplifyLetLoop(
					alTail(bnds),
					allb,
					(idx + 1),
					rw,
					mset,
					globs,
					shad,
					bshad,
					otenv,
					osf,
					ctxinfo,
					kept,
				)
			} else {
				cp := func() any { if (alTruthy(keep) || alTruthy(xaO2UniqSymP(rhs, ctxinfo))) { return nil }; return xaO2TryCopyPropLet(vname, rhs, allb, idx, body, mset, globs, xaSbHasP("t", shad), shad) }()
				if (!(cp == nil)) {
					return xaO2SimplifyLetLoop(
						alTail(bnds),
						allb,
						(idx + 1),
						alTail(cp),
						mset,
						globs,
						shad,
						bshad,
						otenv,
						osf,
						ctxinfo,
						kept,
					)
				} else {
					cse := func() any { if alTruthy(keep) { return nil }; return xaO2TryCseIn(vname, rhs, body, allb, idx, nil, shad, otenv, mset, globs, ctxinfo) }()
					if (!(cse == nil)) {
						return xaO2SimplifyLetLoop(
							alTail(bnds),
							allb,
							(idx + 1),
							cse,
							mset,
							globs,
							shad,
							bshad,
							otenv,
							osf,
							ctxinfo,
							alCons(b, kept),
						)
					} else if ((keep == nil) &&
						(xaSbHasP(vname, mset) == nil) &&
						alTruthy(xaO2TfPureInP(rhs, shad, otenv, osf, mset, ctxinfo)) &&
						(xaExprsUseVarP(body, vname) == nil)) {
						return xaO2SimplifyLetLoop(
							alTail(bnds),
							allb,
							(idx + 1),
							body,
							mset,
							globs,
							shad,
							bshad,
							otenv,
							osf,
							ctxinfo,
							kept,
						)
					} else {
						return xaO2SimplifyLetLoop(
							alTail(bnds),
							allb,
							(idx + 1),
							body,
							mset,
							globs,
							shad,
							bshad,
							otenv,
							osf,
							ctxinfo,
							alCons(b, kept),
						)
					}
				}
			}
		}
	}
}

// Bottom-up `-O2` optimizer for `let*` (right-to-left): tries SRA, slice sinking, copy prop, CSE, and trap-free DCE.
func xaO2SimplifyLetstarLoop(rbnds any, renvs any, curbody any, kept any, mset any, globs any, ctxinfo any) any {
	if (rbnds == nil) {
		if (kept == nil) {
			return xaO2WrapBodyExprs(curbody)
		} else {
			return alCons(alSym("let*"), alCons(kept, curbody))
		}
	} else {
		b := alHead(rbnds)
		env := alHead(renvs)
		vname := alStr(xaMacBndVar(b))
		rhs := nth(1, b)
		scope := func() any { if (kept == nil) { return curbody }; return []any{alCons(alSym("let*"), alCons(kept, curbody))} }()
		shad := nth(0, env)
		rhsTenv := nth(1, env)
		rhsSfenv := nth(2, env)
		sra := func() any { if pairp(alHead(b)) { return nil }; return xaO2TrySra(vname, rhs, scope, rbnds, kept, mset, globs, shad, shad, rhsTenv, ctxinfo) }()
		if (!(sra == nil)) {
			return xaO2SimplifyLetstarLoop(
				alTail(rbnds),
				alTail(renvs),
				alTail(sra),
				reverse(alHead(sra)),
				mset,
				globs,
				ctxinfo,
			)
		} else {
			rw := func() any { if pairp(alHead(b)) { return nil }; return xaO2TrySinkSlice(vname, rhs, scope, mset, globs, shad, shad) }()
			if (!(rw == nil)) {
				return xaO2SimplifyLetstarLoop(alTail(rbnds), alTail(renvs), rw, nil, mset, globs, ctxinfo)
			} else {
				cp := func() any { if (pairp(alHead(b)) || alTruthy(xaO2UniqSymP(rhs, ctxinfo))) { return nil }; return xaO2TryCopyPropLetstar(vname, rhs, scope, mset, globs, xaSbHasP("t", shad), shad) }()
				if (!(cp == nil)) {
					return xaO2SimplifyLetstarLoop(alTail(rbnds), alTail(renvs), alTail(cp), nil, mset, globs, ctxinfo)
				} else {
					cse := func() any { if pairp(alHead(b)) { return nil }; return xaO2TryCseIn(vname, rhs, scope, rbnds, 0, true, shad, rhsTenv, mset, globs, ctxinfo) }()
					if (!(cse == nil)) {
						if (kept == nil) {
							return xaO2SimplifyLetstarLoop(alTail(rbnds), alTail(renvs), cse, []any{b}, mset, globs, ctxinfo)
						} else {
							return xaO2SimplifyLetstarLoop(
								alTail(rbnds),
								alTail(renvs),
								alTail(alTail(alHead(cse))),
								alCons(b, alHead(alTail(alHead(cse)))),
								mset,
								globs,
								ctxinfo,
							)
						}
					} else if ((pairp(alHead(b)) == nil) &&
						(xaSbHasP(vname, mset) == nil) &&
						alTruthy(xaO2TfPureInP(rhs, shad, rhsTenv, rhsSfenv, mset, ctxinfo)) &&
						(xaExprsUseVarP(scope, vname) == nil)) {
						return xaO2SimplifyLetstarLoop(alTail(rbnds), alTail(renvs), curbody, kept, mset, globs, ctxinfo)
					} else {
						return xaO2SimplifyLetstarLoop(
							alTail(rbnds),
							alTail(renvs),
							curbody,
							alCons(b, kept),
							mset,
							globs,
							ctxinfo,
						)
					}
				}
			}
		}
	}
}

// Dispatches `-O2` binding-level simplification for `let` vs `let*`, reusing precomputed reversed `let*` env snapshots.
func xaO2SimplifyLetWith(hd any, bnds any, rbnds any, renvs any, body any, mset any, globs any, shad any, otenv any, osf any, ctxinfo any) any {
	if alEqual(alStr(hd), "let*") {
		return xaO2SimplifyLetstarLoop(rbnds, renvs, body, nil, mset, globs, ctxinfo)
	} else {
		bshad := xaSymSetAddList(xaO2LetBndNames(bnds, nil), shad)
		return xaO2SimplifyLetLoop(bnds, bnds, 0, body, mset, globs, shad, bshad, otenv, osf, ctxinfo, nil)
	}
}

// Explicit-stack list driver for `-O2` bottom-up AST simplification and constructor expansion.
func xaO2RwList(xs any, shad any, tenv any, sfenv any, cvenv any, kstk any, mset any, globs any, ctxinfo any) any {
	if (xs == nil) {
		return xaO2RwCont(nil, kstk, mset, globs, ctxinfo)
	} else {
		return xaO2RwEval(
			alHead(xs),
			shad,
			tenv,
			sfenv,
			cvenv,
			alCons([]any{0, nil, alTail(xs), shad, tenv, sfenv, cvenv}, kstk),
			mset,
			globs,
			ctxinfo,
		)
	}
}

// Explicit-stack rewriter simplifying `case` clause bodies while preserving key datums.
func xaO2RwClauses(cls any, shad any, tenv any, sfenv any, cvenv any, kstk any, mset any, globs any, ctxinfo any) any {
	if (cls == nil) {
		return xaO2RwCont(nil, kstk, mset, globs, ctxinfo)
	} else {
		cl0 := alHead(cls)
		return xaO2RwList(
			alTail(cl0),
			shad,
			tenv,
			sfenv,
			cvenv,
			alCons([]any{4, nil, alTail(cls), alHead(cl0), shad, tenv, sfenv, cvenv}, kstk),
			mset,
			globs,
			ctxinfo,
		)
	}
}

// Explicit-stack `-O2` rewriter evaluating `let`/`let*` RHSs and threading updated `shad`, `tenv`, `sfenv`, and `cvenv`.
func xaO2RwLet(hd any, args any, shad any, tenv any, sfenv any, cvenv any, kstk any, mset any, globs any, ctxinfo any) any {
	bnds := alHead(args)
	body := alTail(args)
	if (bnds == nil) {
		return xaO2RwList(
			body,
			shad,
			tenv,
			sfenv,
			cvenv,
			alCons([]any{9, hd, nil, shad, tenv, sfenv, nil, nil}, kstk),
			mset,
			globs,
			ctxinfo,
		)
	} else {
		b0 := alHead(bnds)
		isstar := alEq(hd, alSym("let*"))
		return xaO2RwEval(
			nth(1, b0),
			shad,
			tenv,
			sfenv,
			cvenv,
			alCons([]any{
				2,
				hd,
				nil,
				alTail(bnds),
				body,
				alHead(b0),
				shad,
				isstar,
				shad,
				tenv,
				tenv,
				sfenv,
				sfenv,
				cvenv,
				cvenv,
				nil,
			}, kstk),
			mset,
			globs,
			ctxinfo,
		)
	}
}

// Explicit-stack `-O2` rewriter simplifying every test and body expression of a `cond` form.
func xaO2RwCond(hd any, args any, shad any, tenv any, sfenv any, cvenv any, kstk any, mset any, globs any, ctxinfo any) any {
	if (args == nil) {
		return xaO2RwCont([]any{hd}, kstk, mset, globs, ctxinfo)
	} else {
		return xaO2RwList(
			alHead(args),
			shad,
			tenv,
			sfenv,
			cvenv,
			alCons([]any{3, nil, alTail(args), shad, tenv, sfenv, cvenv}, kstk),
			mset,
			globs,
			ctxinfo,
		)
	}
}

// Core explicit-stack `-O2` bottom-up AST rewriter dispatching special forms, shadowing, and simplification.
func xaO2RwEval(expr any, shad any, tenv any, sfenv any, cvenv any, kstk any, mset any, globs any, ctxinfo any) any {
	if (pairp(expr) == nil) {
		return xaO2RwCont(expr, kstk, mset, globs, ctxinfo)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaO2RwList(expr, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo)
		} else {
			__xar_case_k := hd
			switch __xar_case_k {
			case alSym("quote"):
				return xaO2RwCont(expr, kstk, mset, globs, ctxinfo)
			case alSym("let"), alSym("let*"):
				return xaO2RwLet(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo)
			case alSym("cond"):
				return xaO2RwCond(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo)
			case alSym("mv-let"):
				return xaO2RwEval(
					nth(1, args),
					shad,
					tenv,
					sfenv,
					cvenv,
					alCons([]any{
						6,
						alHead(args),
						alTail(alTail(args)),
						xaSymSetAddList(alHead(args), shad),
						xaTypEnvShadow(alHead(args), tenv),
						xaO2SfenvShadow(alHead(args), sfenv),
						xaO2SfenvShadow(alHead(args), cvenv),
					}, kstk),
					mset,
					globs,
					ctxinfo,
				)
			case alSym("lambda"):
				nshad := xaSymSetAddList(alHead(args), shad)
				ntenv := xaTypEnvShadow(alHead(args), tenv)
				nsf := xaO2SfenvShadow(alHead(args), sfenv)
				ncv := xaO2SfenvShadow(alHead(args), cvenv)
				return xaO2RwList(
					alTail(args),
					nshad,
					ntenv,
					nsf,
					ncv,
					alCons([]any{1, []any{hd, alHead(args)}}, kstk),
					mset,
					globs,
					ctxinfo,
				)
			case alSym("case"):
				return xaO2RwEval(
					alHead(args),
					shad,
					tenv,
					sfenv,
					cvenv,
					alCons([]any{5, hd, alTail(args), shad, tenv, sfenv, cvenv}, kstk),
					mset,
					globs,
					ctxinfo,
				)
			default:
				hn := alStr(hd)
				if ((alLen(hn) > 0) && (alAt(hn, 0) == 95)) {
					if alEqual(hn, "__xa_vec_lit") {
						return xaO2RwCont(expr, kstk, mset, globs, ctxinfo)
					} else if alEqual(hn, "__xa_setq") {
						return xaO2RwList(
							alTail(args),
							shad,
							tenv,
							sfenv,
							cvenv,
							alCons([]any{1, []any{hd, alHead(args)}}, kstk),
							mset,
							globs,
							ctxinfo,
						)
					} else {
						if ((args == nil) ||
							((pairp(alHead(args)) == nil) &&
								((alTail(args) == nil) || ((pairp(nth(1, args)) == nil) && (alTail(alTail(args)) == nil))))) {
							c1 := xaO2SimplifyCall(hd, args, shad)
							exp := func() any { if (pairp(c1) && alEq(alHead(c1), hd)) { return xaO2TryExpandCtorCall(hn, args, shad, ctxinfo, tenv, cvenv, mset) }; return nil }()
							return xaO2RwCont(
								func() any { if (exp == nil) { return c1 }; return alTail(exp) }(),
								kstk,
								mset,
								globs,
								ctxinfo,
							)
						} else {
							return xaO2RwList(
								args,
								shad,
								tenv,
								sfenv,
								cvenv,
								alCons([]any{8, hd, shad, tenv, cvenv}, kstk),
								mset,
								globs,
								ctxinfo,
							)
						}
					}
				} else if ((args == nil) ||
					((pairp(alHead(args)) == nil) &&
						((alTail(args) == nil) || ((pairp(nth(1, args)) == nil) && (alTail(alTail(args)) == nil))))) {
					c1 := xaO2SimplifyCall(hd, args, shad)
					exp := func() any { if (pairp(c1) && alEq(alHead(c1), hd)) { return xaO2TryExpandCtorCall(hn, args, shad, ctxinfo, tenv, cvenv, mset) }; return nil }()
					return xaO2RwCont(
						func() any { if (exp == nil) { return c1 }; return alTail(exp) }(),
						kstk,
						mset,
						globs,
						ctxinfo,
					)
				} else {
					return xaO2RwList(
						args,
						shad,
						tenv,
						sfenv,
						cvenv,
						alCons([]any{8, hd, shad, tenv, cvenv}, kstk),
						mset,
						globs,
						ctxinfo,
					)
				}
			}
		}
	}
}

// Continuation handler for `xa-o2-rw-eval` applying call simplification, ctor expansion, `let`/`mv-let`/`case` folding.
func xaO2RwCont(val any, kstk any, mset any, globs any, ctxinfo any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alVecRef(fr, 0)
		__xar_case_k := kind
		switch __xar_case_k {
		case 0:
			ndone := alCons(val, alVecRef(fr, 1))
			todo := alVecRef(fr, 2)
			if (todo == nil) {
				return xaO2RwCont(reverse(ndone), rem, mset, globs, ctxinfo)
			} else {
				return xaO2RwEval(
					alHead(todo),
					alVecRef(fr, 3),
					alVecRef(fr, 4),
					alVecRef(fr, 5),
					alVecRef(fr, 6),
					alCons([]any{
						0,
						ndone,
						alTail(todo),
						alVecRef(fr, 3),
						alVecRef(fr, 4),
						alVecRef(fr, 5),
						alVecRef(fr, 6),
					}, rem),
					mset,
					globs,
					ctxinfo,
				)
			}
		case 1:
			return xaO2RwCont(xaAppendFast(alVecRef(fr, 1), val), rem, mset, globs, ctxinfo)
		case 2:
			hd := alVecRef(fr, 1)
			vsym := alVecRef(fr, 5)
			ndone := alCons([]any{vsym, val}, alVecRef(fr, 2))
			btodo := alVecRef(fr, 3)
			body := alVecRef(fr, 4)
			cshad := alVecRef(fr, 6)
			isstar := alVecRef(fr, 7)
			oshad := alVecRef(fr, 8)
			ctenv := alVecRef(fr, 9)
			otenv := alVecRef(fr, 10)
			csf := alVecRef(fr, 11)
			osf := alVecRef(fr, 12)
			ccv := alVecRef(fr, 13)
			ocv := alVecRef(fr, 14)
			renvs := alVecRef(fr, 15)
			nrenvs := func() any { if alTruthy(isstar) { return alCons([]any{cshad, ctenv, csf}, renvs) }; return renvs }()
			bnm := func() any { if alTruthy(isstar) { return alStr(xaMacBndVar([]any{vsym, nil})) }; return nil }()
			inm := alAnd(isstar, func() any { return (!(xaSbHasP(bnm, mset) == nil)) })
			nshad := func() any { if alTruthy(isstar) { return xaAvlPut(bnm, true, cshad) }; return cshad }()
			ntenv := func() any {
				if alTruthy(isstar) {
					return xaAvlPut(
						bnm,
						func() any { if alTruthy(inm) { return 0 }; return xaO2RwInferTyp(val, ctenv, mset, ctxinfo) }(),
						ctenv,
					)
				} else {
					return ctenv
				}
			}()
			nsf := func() any {
				if alTruthy(isstar) {
					return xaAvlPut(
						bnm,
						func() any { if ((inm == nil) && alTruthy(xaO2RwStrictFixnumP(val, csf, cshad, ctenv, mset, ctxinfo))) { return true }; return nil }(),
						csf,
					)
				} else {
					return csf
				}
			}()
			ncv := func() any {
				if alTruthy(isstar) {
					return xaAvlPut(
						bnm,
						func() any { if alTruthy(inm) { return nil }; return xaO2RwVecElemTypes(val, cshad, ctenv, mset, ctxinfo) }(),
						ccv,
					)
				} else {
					return ccv
				}
			}()
			if (btodo == nil) {
				rbnds := func() any { if alTruthy(isstar) { return nil }; return reverse(ndone) }()
				fshad := func() any { if alTruthy(isstar) { return nshad }; return xaSymSetAddList(xaO2LetBndNames(rbnds, nil), cshad) }()
				ftenv := func() any { if alTruthy(isstar) { return ntenv }; return xaO2RwBindLetTenv(rbnds, otenv, mset, ctxinfo, otenv) }()
				fsf := func() any { if alTruthy(isstar) { return nsf }; return xaO2RwBindLetSfenv(rbnds, rbnds, oshad, otenv, osf, mset, ctxinfo, osf) }()
				fcv := func() any { if alTruthy(isstar) { return ncv }; return xaO2RwBindLetCvenv(rbnds, rbnds, oshad, otenv, ocv, mset, ctxinfo, ocv) }()
				return xaO2RwList(
					body,
					fshad,
					ftenv,
					fsf,
					fcv,
					alCons([]any{9, hd, rbnds, oshad, otenv, osf, ndone, nrenvs}, rem),
					mset,
					globs,
					ctxinfo,
				)
			} else {
				bn := alHead(btodo)
				return xaO2RwEval(
					nth(1, bn),
					nshad,
					ntenv,
					nsf,
					ncv,
					alCons([]any{
						2,
						hd,
						ndone,
						alTail(btodo),
						body,
						alHead(bn),
						nshad,
						isstar,
						oshad,
						ntenv,
						otenv,
						nsf,
						osf,
						ncv,
						ocv,
						nrenvs,
					}, rem),
					mset,
					globs,
					ctxinfo,
				)
			}
		case 3:
			ndone := alCons(val, alVecRef(fr, 1))
			todo := alVecRef(fr, 2)
			if (todo == nil) {
				return xaO2RwCont(alCons(alSym("cond"), reverse(ndone)), rem, mset, globs, ctxinfo)
			} else {
				return xaO2RwList(
					alHead(todo),
					alVecRef(fr, 3),
					alVecRef(fr, 4),
					alVecRef(fr, 5),
					alVecRef(fr, 6),
					alCons([]any{
						3,
						ndone,
						alTail(todo),
						alVecRef(fr, 3),
						alVecRef(fr, 4),
						alVecRef(fr, 5),
						alVecRef(fr, 6),
					}, rem),
					mset,
					globs,
					ctxinfo,
				)
			}
		case 4:
			ncl := alCons(alVecRef(fr, 3), val)
			ndone := alCons(ncl, alVecRef(fr, 1))
			todo := alVecRef(fr, 2)
			if (todo == nil) {
				return xaO2RwCont(reverse(ndone), rem, mset, globs, ctxinfo)
			} else {
				nxt := alHead(todo)
				return xaO2RwList(
					alTail(nxt),
					alVecRef(fr, 4),
					alVecRef(fr, 5),
					alVecRef(fr, 6),
					alVecRef(fr, 7),
					alCons([]any{
						4,
						ndone,
						alTail(todo),
						alHead(nxt),
						alVecRef(fr, 4),
						alVecRef(fr, 5),
						alVecRef(fr, 6),
						alVecRef(fr, 7),
					}, rem),
					mset,
					globs,
					ctxinfo,
				)
			}
		case 5:
			return xaO2RwClauses(
				alVecRef(fr, 2),
				alVecRef(fr, 3),
				alVecRef(fr, 4),
				alVecRef(fr, 5),
				alVecRef(fr, 6),
				alCons([]any{10, alVecRef(fr, 1), val, alVecRef(fr, 3)}, rem),
				mset,
				globs,
				ctxinfo,
			)
		case 6:
			return xaO2RwList(
				alVecRef(fr, 2),
				alVecRef(fr, 3),
				alVecRef(fr, 4),
				alVecRef(fr, 5),
				alVecRef(fr, 6),
				alCons([]any{7, alVecRef(fr, 1), val}, rem),
				mset,
				globs,
				ctxinfo,
			)
		case 7:
			return xaO2RwCont(xaO2SimplifyMvlet(alVecRef(fr, 1), alVecRef(fr, 2), val), rem, mset, globs, ctxinfo)
		case 8:
			hd := alVecRef(fr, 1)
			shad := alVecRef(fr, 2)
			c1 := xaO2SimplifyCall(hd, val, shad)
			exp := func() any { if (pairp(c1) && alEq(alHead(c1), hd)) { return xaO2TryExpandCtorCall(alStr(hd), val, shad, ctxinfo, alVecRef(fr, 3), alVecRef(fr, 4), mset) }; return nil }()
			return xaO2RwCont(
				func() any { if (exp == nil) { return c1 }; return alTail(exp) }(),
				rem,
				mset,
				globs,
				ctxinfo,
			)
		case 9:
			return xaO2RwCont(
				xaO2SimplifyLetWith(
					alVecRef(fr, 1),
					alVecRef(fr, 2),
					alVecRef(fr, 6),
					alVecRef(fr, 7),
					val,
					mset,
					globs,
					alVecRef(fr, 3),
					alVecRef(fr, 4),
					alVecRef(fr, 5),
					ctxinfo,
				),
				rem,
				mset,
				globs,
				ctxinfo,
			)
		default:
			return xaO2RwCont(
				xaO2SimplifyCase(alVecRef(fr, 1), alVecRef(fr, 2), val, alVecRef(fr, 3)),
				rem,
				mset,
				globs,
				ctxinfo,
			)
		}
	}
}

// Looks up a symbol's 0-based positional index in a constructor/accessor parameter list.
func xaO2CtorParamIdx(s any, params any, idx any) any {
	if (params == nil) {
		return nil
	} else if alEqual(alStr(s), alStr(alHead(params))) {
		return idx
	} else {
		return xaO2CtorParamIdx(s, alTail(params), (idx + 1))
	}
}

// Explicit-stack parameter-to-argument substitution used when inlining generated struct/ADT constructors
// and predicates.
func xaO2CtorSubstEval(expr any, params any, args any, kstk any) any {
	if symbolp(expr) {
		pi := xaO2CtorParamIdx(expr, params, 0)
		return xaO2CtorSubstCont(
			func() any { if (pi == nil) { return expr }; return nth(pi, args) }(),
			kstk,
			params,
			args,
		)
	} else if (pairp(expr) == nil) {
		return xaO2CtorSubstCont(expr, kstk, params, args)
	} else {
		hd := alHead(expr)
		if (symbolp(hd) && (alEqual(alStr(hd), "quote") || alEqual(alStr(hd), "__xa_vec_lit"))) {
			return xaO2CtorSubstCont(expr, kstk, params, args)
		} else {
			return xaO2CtorSubstList(expr, kstk, params, args)
		}
	}
}

// Explicit-stack list helper substituting constructor parameters across subexpressions.
func xaO2CtorSubstList(xs any, kstk any, params any, args any) any {
	if (xs == nil) {
		return xaO2CtorSubstCont(nil, kstk, params, args)
	} else {
		return xaO2CtorSubstEval(alHead(xs), params, args, alCons([]any{nil, alTail(xs)}, kstk))
	}
}

// Continuation step of `xa-o2-ctor-subst-eval` rebuilding substituted lists.
func xaO2CtorSubstCont(val any, kstk any, params any, args any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		ndone := alCons(val, alHead(fr))
		todo := nth(1, fr)
		if (todo == nil) {
			return xaO2CtorSubstCont(reverse(ndone), rem, params, args)
		} else {
			return xaO2CtorSubstEval(alHead(todo), params, args, alCons([]any{ndone, alTail(todo)}, rem))
		}
	}
}

// Recognizes a 1-arg `(quote sym)` expression (struct tag marker).
func xaO2QuotedSymP(e any) any {
	return (pairp(e) &&
		symbolp(alHead(e)) &&
		alEqual(alStr(alHead(e)), "quote") &&
		pairp(alTail(e)) &&
		(alTail(alTail(e)) == nil) &&
		symbolp(nth(1, e)))
}

// Recognizes a unary call `(fnm pname)` inside generated struct/ADT predicate and accessor bodies.
func xaO2VarCall1P(e any, fnm any, pname any) any {
	return alAnd(
		pairp(e),
		func() any {
			return alAnd(
				symbolp(alHead(e)),
				func() any {
					return alAnd(
						alEqual(alStr(alHead(e)), fnm),
						func() any {
							return alAnd(
								pairp(alTail(e)),
								func() any {
									return alAnd((alTail(alTail(e)) == nil), func() any { return xaO2IsVarP(nth(1, e), pname) })
								},
							)
						},
					)
				},
			)
		},
	)
}

// Recognizes `(vec-ref pname 0)` reading the discriminant tag slot inside generated predicate/accessor bodies.
func xaO2VecRef0P(e any, pname any) any {
	return alAnd(
		pairp(e),
		func() any {
			return alAnd(
				symbolp(alHead(e)),
				func() any {
					return alAnd(
						alEqual(alStr(alHead(e)), "vec-ref"),
						func() any {
							return alAnd(
								alEqual(xaListLen(alTail(e)), 2),
								func() any {
									return alAnd(xaO2IsVarP(nth(1, e), pname), func() any { return alEqual(nth(2, e), 0) })
								},
							)
						},
					)
				},
			)
		},
	)
}

// Verifies a struct/ADT constructor body passes tag slot 0 followed by formal parameters in exact order.
func xaO2CtorDirectElemsP(xs any, params any, idx any) any {
	if (xs == nil) {
		return (params == nil)
	} else {
		x := alHead(xs)
		if (alEqual(idx, 0) && (numberp(x) || alTruthy(xaO2QuotedSymP(x)))) {
			return xaO2CtorDirectElemsP(alTail(xs), params, (idx + 1))
		} else if (pairp(params) && symbolp(x) && alEqual(alStr(x), alStr(alHead(params)))) {
			return xaO2CtorDirectElemsP(alTail(xs), alTail(params), (idx + 1))
		} else {
			return nil
		}
	}
}

// Verifies a call-site argument statically matches a constructor/accessor parameter's exact gradual type
// before inlining.
func xaO2CtorArgMatchP(arg any, pt any, tenv any, mset any, curfn any, ftypes any, stypes any, funs any) any {
	if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
		return true
	} else {
		atyp := xaTypEval(arg, tenv, nil, []any{curfn, ftypes, stypes, mset, alSym("sound"), funs})
		return alEqual(atyp, pt)
	}
}

// Verifies every call argument satisfies `xa-o2-ctor-arg-match-p` so inlining skips no required parameter type check.
func xaO2CtorArgsOkP(args any, ptypes any, tenv any, mset any, curfn any, ftypes any, stypes any, funs any) any {
	if (args == nil) {
		return true
	} else {
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		if alTruthy(xaO2CtorArgMatchP(alHead(args), pt, tenv, mset, curfn, ftypes, stypes, funs)) {
			return xaO2CtorArgsOkP(alTail(args), rpt, tenv, mset, curfn, ftypes, stypes, funs)
		} else {
			return nil
		}
	}
}

// Checks that every builtin/special name required by an inlined body is unshadowed at the call site.
func xaO2CtorAllSymsUnshadP(names any, shad any) any {
	if (names == nil) {
		return true
	} else if alTruthy(xaO2ShadowedP(alHead(names), shad)) {
		return nil
	} else {
		return xaO2CtorAllSymsUnshadP(alTail(names), shad)
	}
}

// Checks that names are unshadowed in both `shad` and `tenv` before hygiene-sensitive constructor/predicate expansion.
func xaO2CtorSymsUnshadTenvP(names any, shad any, tenv any) any {
	if (names == nil) {
		return true
	} else if (alTruthy(xaO2ShadowedP(alHead(names), shad)) || (!(xaSbHasP(alHead(names), tenv) == nil))) {
		return nil
	} else {
		return xaO2CtorSymsUnshadTenvP(alTail(names), shad, tenv)
	}
}

// Ensures none of the callee's own parameter names shadow the primitive ops used in its body.
func xaO2CtorNoParamCollideP(names any, params any) any {
	if (names == nil) {
		return true
	} else if (!(xaO2CtorParamIdx(alSym(alHead(names)), params, 0) == nil)) {
		return nil
	} else {
		return xaO2CtorNoParamCollideP(alTail(names), params)
	}
}

// Verifies all free symbols and required ops in a constructor/accessor/predicate body are unshadowed at the call site.
func xaO2CtorBodyHygienicP(b0 any, params any, ops any, shad any, tenv any) any {
	bnd := xaSymSetAddList(params, nil)
	frees := alTail(xaFreeVarsLoop([]any{alCons(b0, bnd)}, shad, nil, nil))
	return alAnd(
		xaO2CtorNoParamCollideP(ops, params),
		func() any {
			return alAnd(
				xaO2CtorSymsUnshadTenvP(ops, shad, tenv),
				func() any {
					return xaO2CtorSymsUnshadTenvP(frees, shad, tenv)
				},
			)
		},
	)
}

// Recognizes the `(and (fx= (vec-len x) k) (eq (vec-ref x 0) tag))` shape generated for struct/ADT predicates.
func xaO2PredTailMatchP(e any, pname any, numonly any) any {
	if ((pairp(e) == nil) || (symbolp(alHead(e)) == nil) || (!(alEqual(alStr(alHead(e)), "and")))) {
		return nil
	} else {
		ea := alTail(e)
		return alAnd(
			alEqual(xaListLen(ea), 2),
			func() any {
				return func() any {
					c1 := nth(0, ea)
					c2 := nth(1, ea)
					return alAnd(
						pairp(c1),
						func() any {
							return alAnd(
								symbolp(alHead(c1)),
								func() any {
									return alAnd(
										alEqual(alStr(alHead(c1)), "fx="),
										func() any {
											return alAnd(
												alEqual(xaListLen(alTail(c1)), 2),
												func() any {
													return alAnd(
														xaO2VarCall1P(nth(1, c1), "vec-len", pname),
														func() any {
															return alAnd(
																numberp(nth(2, c1)),
																func() any {
																	return alAnd(
																		(nth(2, c1) >= 1),
																		func() any {
																			return alAnd(
																				pairp(c2),
																				func() any {
																					return alAnd(
																						symbolp(alHead(c2)),
																						func() any {
																							return alAnd(
																								alEqual(alStr(alHead(c2)), "eq"),
																								func() any {
																									return alAnd(
																										alEqual(xaListLen(alTail(c2)), 2),
																										func() any {
																											return alAnd(
																												xaO2VecRef0P(nth(1, c2), pname),
																												func() any {
																													return func() any { if alTruthy(numonly) { return numberp(nth(2, c2)) }; return xaO2QuotedSymP(nth(2, c2)) }()
																												},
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
	}
}

// Recognizes the tag-and-length-checked `if` shape generated for ADT variant field accessors.
func xaO2AdtAccBodyP(b0 any, pname any, shad any) any {
	if ((pairp(b0) == nil) || (symbolp(alHead(b0)) == nil) || (!(alEqual(alStr(alHead(b0)), "if")))) {
		return nil
	} else {
		args := alTail(b0)
		if ((!(alEqual(xaListLen(args), 3))) ||
			(xaO2CtorAllSymsUnshadP([]any{"if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"}, shad) == nil)) {
			return nil
		} else {
			tst := nth(0, args)
			thn := nth(1, args)
			els := nth(2, args)
			eh := func() any { if (pairp(els) && symbolp(alHead(els))) { return alStr(alHead(els)) }; return "" }()
			return alAnd(
				pairp(tst),
				func() any {
					return alAnd(
						symbolp(alHead(tst)),
						func() any {
							return alAnd(
								alEqual(alStr(alHead(tst)), "and"),
								func() any {
									return alAnd(
										alEqual(xaListLen(alTail(tst)), 2),
										func() any {
											return alAnd(
												xaO2VarCall1P(nth(1, tst), "vecp", pname),
												func() any {
													return alAnd(
														xaO2PredTailMatchP(nth(2, tst), pname, true),
														func() any {
															return alAnd(
																pairp(thn),
																func() any {
																	return alAnd(
																		symbolp(alHead(thn)),
																		func() any {
																			return alAnd(
																				alEqual(alStr(alHead(thn)), "vec-ref"),
																				func() any {
																					return alAnd(
																						alEqual(xaListLen(alTail(thn)), 2),
																						func() any {
																							return alAnd(
																								xaO2IsVarP(nth(1, thn), pname),
																								func() any {
																									return (numberp(nth(2, thn)) &&
																										(nth(2, thn) >= 1) &&
																										(alEqual(eh, "__xa_b_error") || (alEqual(eh, "error") && (xaO2ShadowedP("error", shad) == nil))) &&
																										alEqual(xaListLen(alTail(els)), 1) &&
																										stringp(nth(1, els)) &&
																										(alLen(nth(1, els)) >= 27) &&
																										alEqual(alSub(nth(1, els), 0, 27), "ADT accessor tag mismatch: "))
																								},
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
}

// Recognizes generated struct (`__xa_raw_*_struct_p` or `and`) and ADT variant (`if`) predicate bodies eligible for AST-level inlining.
func xaO2PredBodyP(b0 any, pname any, shad any) any {
	if ((pairp(b0) == nil) || (symbolp(alHead(b0)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(b0))
		if (alEqual(hn, "__xa_raw_f64_struct_p") || alEqual(hn, "__xa_raw_i64_struct_p")) {
			return alAnd(
				alEqual(xaListLen(alTail(b0)), 3),
				func() any {
					return alAnd(
						xaO2IsVarP(nth(1, b0), pname),
						func() any {
							return alAnd(
								numberp(nth(2, b0)),
								func() any {
									return alAnd((nth(2, b0) >= 1), func() any { return xaO2QuotedSymP(nth(3, b0)) })
								},
							)
						},
					)
				},
			)
		} else if (xaO2CtorAllSymsUnshadP([]any{"and", "if", "vecp", "fx=", "vec-len", "eq", "vec-ref"}, shad) == nil) {
			return nil
		} else if alEqual(hn, "and") {
			return alAnd(
				alEqual(xaListLen(alTail(b0)), 2),
				func() any {
					return alAnd(
						alOr(
							xaO2VarCall1P(nth(1, b0), "__xa_plain_vec_p", pname),
							func() any {
								return xaO2VarCall1P(nth(1, b0), "vecp", pname)
							},
						),
						func() any {
							return xaO2PredTailMatchP(nth(2, b0), pname, nil)
						},
					)
				},
			)
		} else if alEqual(hn, "if") {
			return alAnd(
				alEqual(xaListLen(alTail(b0)), 3),
				func() any {
					return alAnd(
						xaO2VarCall1P(nth(1, b0), "vecp", pname),
						func() any {
							return alAnd(
								(nth(3, b0) == nil),
								func() any {
									return func() any {
										sub := nth(2, b0)
										return alAnd(
											pairp(sub),
											func() any {
												return alAnd(
													symbolp(alHead(sub)),
													func() any {
														return alAnd(
															alEqual(alStr(alHead(sub)), "if"),
															func() any {
																return alAnd(
																	alEqual(xaListLen(alTail(sub)), 3),
																	func() any {
																		return alAnd(
																			(nth(3, sub) == nil),
																			func() any {
																				return func() any {
																					c1 := nth(1, sub)
																					c2 := nth(2, sub)
																					return alAnd(
																						pairp(c1),
																						func() any {
																							return alAnd(
																								symbolp(alHead(c1)),
																								func() any {
																									return alAnd(
																										alEqual(alStr(alHead(c1)), "fx="),
																										func() any {
																											return alAnd(
																												alEqual(xaListLen(alTail(c1)), 2),
																												func() any {
																													return alAnd(
																														xaO2VarCall1P(nth(1, c1), "vec-len", pname),
																														func() any {
																															return alAnd(
																																numberp(nth(2, c1)),
																																func() any {
																																	return alAnd(
																																		(nth(2, c1) >= 1),
																																		func() any {
																																			return alAnd(
																																				pairp(c2),
																																				func() any {
																																					return alAnd(
																																						symbolp(alHead(c2)),
																																						func() any {
																																							return alAnd(
																																								alEqual(alStr(alHead(c2)), "eq"),
																																								func() any {
																																									return alAnd(
																																										alEqual(xaListLen(alTail(c2)), 2),
																																										func() any {
																																											return alAnd(xaO2VecRef0P(nth(1, c2), pname), func() any { return numberp(nth(2, c2)) })
																																										},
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
											},
										)
									}()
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
}

// Checks that an argument is an unmutated local variable so expanding a predicate/accessor evaluates it
// without side effects.
func xaO2CtorLocalImmutSymP(a any, tenv any, mset any) any {
	return (symbolp(a) && (!(xaSbHasP(alStr(a), tenv) == nil)) && (xaSbHasP(alStr(a), mset) == nil))
}

// Confirms an expanded constructor/accessor expression statically preserves its declared return type
// under sound type evaluation (never trusting unchecked boxed-struct fields).
func xaO2CtorRetOkP(hn any, bh any, b0 any, params any, ptypes any, rtype any, ftypes any, stypes any, funs any) any {
	if ((rtype == nil) || alEqual(rtype, 0) || alEqual(rtype, "bool")) {
		return true
	} else if alEqual(bh, "vec-ref") {
		return nil
	} else if (alEqual(bh, "__xa_raw_i64_ref") && alEqual(rtype, 1)) {
		return xaTypStypesHasRi64RefP(hn, []any{b0}, stypes)
	} else {
		cenv := xaTypEnvBindParams(params, ptypes, nil)
		return alEqual(xaTypEval(b0, cenv, nil, []any{hn, ftypes, stypes, nil, alSym("sound"), funs}), rtype)
	}
}

// Checks whether an accessor's field at `idx` is statically proven to satisfy its declared return type
// `rtype`, via a trivial return type, an unmutated local constructed via `(vec ...)`, or a direct `(vec ...)`.
func xaO2CtorFieldProvenP(arg any, idx any, rtype any, shad any, tenv any, cvenv any, mset any, curfn any, ftypes any, stypes any, funs any) any {
	if ((rtype == nil) || alEqual(rtype, 0) || alEqual(rtype, "bool")) {
		return true
	} else if symbolp(arg) {
		if (!(xaSbHasP(alStr(arg), mset) == nil)) {
			return nil
		} else {
			ets := xaSbGetVal(alStr(arg), cvenv)
			return ((!(ets == nil)) && (idx >= 0) && (idx < xaListLen(ets)) && alEqual(nth(idx, ets), rtype))
		}
	} else if (pairp(arg) &&
		symbolp(alHead(arg)) &&
		alEqual(alStr(alHead(arg)), "vec") &&
		(xaO2ShadowedP("vec", shad) == nil)) {
		elems := alTail(arg)
		return ((idx >= 0) &&
			(idx < xaListLen(elems)) &&
			alEqual(xaTypEval(nth(idx, elems), tenv, nil, []any{curfn, ftypes, stypes, mset, alSym("sound"), funs}), rtype))
	} else {
		return nil
	}
}

// Hygienically expands direct calls to generated struct/ADT constructors, accessors, and predicates so
// `-O2` SRA/CSE can optimize them without dropping required field return guards on forged boxed structs/ADTs.
func xaO2TryExpandCtorCall(hn any, args any, shad any, ctxinfo any, tenv any, cvenv any, mset any) any {
	curfn := nth(0, ctxinfo)
	funs := nth(1, ctxinfo)
	tfn := nth(2, ctxinfo)
	typtbl := nth(3, ctxinfo)
	if ((typtbl == nil) ||
		alEqual(hn, curfn) ||
		(!(xaO2ShadowedP(hn, shad) == nil)) ||
		(!(xaBuiltinInfo(hn) == nil)) ||
		alTruthy(xaTraceMatchesP(tfn, hn))) {
		return nil
	} else {
		frec := xaSbGetVal(hn, funs)
		if (frec == nil) {
			return nil
		} else {
			arity := nth(1, frec)
			params := nth(2, frec)
			body := nth(3, frec)
			if ((body == nil) || (!(alTail(body) == nil)) || (!(alEqual(xaListLen(args), arity)))) {
				return nil
			} else {
				b0 := alHead(body)
				if ((pairp(b0) == nil) || (symbolp(alHead(b0)) == nil)) {
					return nil
				} else {
					bh := alStr(alHead(b0))
					ftypes := alHead(typtbl)
					stypes := alHead(alTail(typtbl))
					fthit := xaSbGetVal(hn, ftypes)
					ptypes := func() any { if (fthit == nil) { return nil }; return alHead(fthit) }()
					rtype := func() any { if (fthit == nil) { return 0 }; return alTail(fthit) }()
					if ((alEqual(bh, "vec") ||
							alEqual(bh, "__xa_raw_f64_struct") ||
							(alEqual(bh, "__xa_raw_i64_struct") && alTruthy(xaTypStypesHasRi64CtorP(hn, body, stypes)))) &&
						(!(fthit == nil)) &&
						alEqual(xaListLen(ptypes), arity) &&
						alTruthy(xaO2CtorDirectElemsP(alTail(b0), params, 0)) &&
						alTruthy(xaO2CtorBodyHygienicP(b0, params, []any{bh}, shad, tenv)) &&
						alTruthy(xaO2CtorArgsOkP(args, ptypes, tenv, mset, curfn, ftypes, stypes, funs)) &&
						alTruthy(xaO2CtorRetOkP(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs))) {
						return alCons(alSym("expanded"), xaO2CtorSubstEval(b0, params, args, nil))
					} else if (alEqual(arity, 1) &&
						(!(fthit == nil)) &&
						alEqual(xaListLen(ptypes), 1) &&
						alTruthy(xaO2CtorLocalImmutSymP(alHead(args), tenv, mset)) &&
						alTruthy(xaO2AdtAccBodyP(b0, alStr(alHead(params)), shad)) &&
						alTruthy(xaO2CtorBodyHygienicP(
							b0,
							params,
							func() any { if alEqual(alStr(alHead(nth(3, b0))), "__xa_b_error") { return []any{"if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"} }; return []any{"if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref", "error"} }(),
							shad,
							tenv,
						)) &&
						alTruthy(xaO2CtorArgMatchP(alHead(args), alHead(ptypes), tenv, mset, curfn, ftypes, stypes, funs)) &&
						alTruthy(xaO2CtorFieldProvenP(
							alHead(args),
							nth(2, nth(2, b0)),
							rtype,
							shad,
							tenv,
							cvenv,
							mset,
							curfn,
							ftypes,
							stypes,
							funs,
						))) {
						return alCons(alSym("expanded"), xaO2CtorSubstEval(b0, params, args, nil))
					} else if (alEqual(arity, 1) &&
						(!(fthit == nil)) &&
						alEqual(xaListLen(ptypes), 1) &&
						alEqual(xaListLen(alTail(b0)), 2) &&
						(alEqual(bh, "vec-ref") || alEqual(bh, "__xa_raw_f64_ref") || alEqual(bh, "__xa_raw_i64_ref")) &&
						alTruthy(xaO2IsVarP(nth(1, b0), alStr(alHead(params)))) &&
						numberp(nth(2, b0)) &&
						(nth(2, b0) >= 1) &&
						alTruthy(xaO2CtorBodyHygienicP(b0, params, []any{bh}, shad, tenv)) &&
						alTruthy(xaO2CtorArgMatchP(alHead(args), alHead(ptypes), tenv, mset, curfn, ftypes, stypes, funs)) &&
						(alTruthy(xaO2CtorRetOkP(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs)) ||
							(alEqual(bh, "vec-ref") &&
								alTruthy(xaO2CtorFieldProvenP(
									alHead(args),
									nth(2, b0),
									rtype,
									shad,
									tenv,
									cvenv,
									mset,
									curfn,
									ftypes,
									stypes,
									funs,
								))))) {
						return alCons(alSym("expanded"), []any{alHead(b0), alHead(args), nth(2, b0)})
					} else if (alEqual(arity, 1) &&
						((fthit == nil) || alEqual(xaListLen(ptypes), 1)) &&
						alTruthy(xaO2CtorLocalImmutSymP(alHead(args), tenv, mset)) &&
						alTruthy(xaO2PredBodyP(b0, alStr(alHead(params)), shad)) &&
						alTruthy(xaO2CtorBodyHygienicP(
							b0,
							params,
							[]any{
								"and",
								"if",
								"vecp",
								"__xa_plain_vec_p",
								"__xa_raw_f64_struct_p",
								"__xa_raw_i64_struct_p",
								"fx=",
								"vec-len",
								"eq",
								"vec-ref",
							},
							shad,
							tenv,
						)) &&
						alTruthy(xaO2CtorArgMatchP(
							alHead(args),
							func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }(),
							tenv,
							mset,
							curfn,
							ftypes,
							stypes,
							funs,
						))) {
						return alCons(alSym("expanded"), xaO2CtorSubstEval(b0, params, args, nil))
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Iterates `-O2` AST rewriting on one function body up to 5 rounds with precomputed parameter shadow set `pseed`, returning `(body . changed-p)`.
func xaO2RwFixptPseed(body any, pseed any, funs any, mset any, globs any, ctxinfo any, tenv0 any, sfenv0 any, iter any, chg any) any {
	nshad := xaO2BshadLoop(body, pseed)
	nbody := xaO2RwList(body, nshad, tenv0, sfenv0, nil, nil, mset, globs, ctxinfo)
	if alTruthy(xaAstEqualP(nbody, body)) {
		return alCons(nbody, chg)
	} else if (iter >= 4) {
		return alCons(nbody, true)
	} else {
		return xaO2RwFixptPseed(nbody, pseed, funs, mset, globs, ctxinfo, tenv0, sfenv0, (iter + 1), true)
	}
}

// Rewrites every module function under `-O2`, reusing and updating cached `mres-tbl` entries, and returns `(list updated-funs changed-p updated-mres-tbl)`.
func xaO2RwDefunsLoopMres(names any, funs any, globs any, fseed any, tfn any, typtbl any, totaltbl0 any, noalloc0 any, fncaps any, hasraw any, retcnts any, mresTbl any, chg any, utbl any) any {
	if (names == nil) {
		return []any{funs, chg, mresTbl}
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		params := nth(2, frec)
		body := nth(3, frec)
		ft0 := func() any { if (typtbl == nil) { return nil }; return alHead(typtbl) }()
		fhit := xaSbGetVal(fn, ft0)
		ptypes := func() any { if (fhit == nil) { return nil }; return alHead(fhit) }()
		mhit := xaSbGetVal(fn, mresTbl)
		mres := func() any { if (!(mhit == nil)) { return mhit }; return xaAnalyzeFnBodyWith(params, body) }()
		mset := nth(2, mres)
		allowbig := xaO2RawI64CtorBodyP(fn, body, typtbl)
		tenv0 := xaTypEnvBindParams(params, ptypes, nil)
		sfenv0 := xaO2SfenvInitParams(params, ptypes, allowbig, mset, nil)
		ctxinfo := []any{
			fn,
			funs,
			tfn,
			typtbl,
			totaltbl0,
			noalloc0,
			fncaps,
			globs,
			hasraw,
			retcnts,
			xaO2FnUniqNames(fn, params, body, utbl),
		}
		pseed := xaO2BshadNames(params, xaSymSetAddList(params, fseed))
		rw := xaO2RwFixptPseed(body, pseed, funs, mset, globs, ctxinfo, tenv0, sfenv0, 0, nil)
		nbody := alHead(rw)
		fchg := alTail(rw)
		nfuns := func() any { if alTruthy(fchg) { return xaSbPut(fn, []any{nth(0, frec), nth(1, frec), params, nbody}, funs) }; return funs }()
		nmres := func() any { if alTruthy(fchg) { return xaSbPut(fn, xaAnalyzeFnBodyWith(params, nbody), mresTbl) }; return mresTbl }()
		return xaO2RwDefunsLoopMres(
			alTail(names),
			nfuns,
			globs,
			fseed,
			tfn,
			typtbl,
			totaltbl0,
			noalloc0,
			fncaps,
			hasraw,
			retcnts,
			nmres,
			alOr(chg, func() any { return fchg }),
			utbl,
		)
	}
}

// Recognizes `(cdr vname)` when tracking FBIP linear-spine list traversal.
func xaO2IsCdrOfP(expr any, vname any) any {
	return alAnd(
		pairp(expr),
		func() any {
			return alAnd(
				symbolp(alHead(expr)),
				func() any {
					return alAnd(
						alEqual(alStr(alHead(expr)), "cdr"),
						func() any {
							return alAnd(
								alEqual(xaListLen(alTail(expr)), 1),
								func() any {
									return xaO2IsVarP(nth(1, expr), vname)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Pushes a sequence onto the FBIP linear-spine verifier stack, passing `tail` only to the final expression.
func xaO2LinPushSeq(xs any, tail any, active any, shad any, stk any) any {
	if (xs == nil) {
		return stk
	} else if (alTail(xs) == nil) {
		return alCons([]any{alHead(xs), tail, active, shad}, stk)
	} else {
		return xaO2LinPushSeq(
			alTail(xs),
			tail,
			active,
			shad,
			alCons([]any{alHead(xs), nil, active, shad}, stk),
		)
	}
}

// Pushes non-tail expressions onto the FBIP linear-spine verifier stack.
func xaO2LinPushAllNontail(xs any, active any, shad any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaO2LinPushAllNontail(
			alTail(xs),
			active,
			shad,
			alCons([]any{alHead(xs), nil, active, shad}, stk),
		)
	}
}

// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP linear-spine verifier stack.
func xaO2LinPushCond(cls any, tail any, active any, shad any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else if (alTail(cl) == nil) {
			return xaO2LinPushCond(
				alTail(cls),
				tail,
				active,
				shad,
				alCons([]any{alHead(cl), nil, active, shad}, stk),
			)
		} else {
			return xaO2LinPushCond(
				alTail(cls),
				tail,
				active,
				shad,
				alCons([]any{alHead(cl), nil, active, shad}, xaO2LinPushSeq(alTail(cl), tail, active, shad, stk)),
			)
		}
	}
}

// Validates and pushes `case` clause bodies onto the FBIP linear-spine verifier stack.
func xaO2LinPushCase(cls any, tail any, active any, shad any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			return xaO2LinPushCase(
				alTail(cls),
				tail,
				active,
				shad,
				xaO2LinPushSeq(alTail(cl), tail, active, shad, stk),
			)
		}
	}
}

// Finds a `let` binding `(tl (cdr active))` that transfers linear-spine ownership from `active` to `tl`.
func xaO2LinFindCdrAlias(bnds any, active any, shad any, idx any) any {
	if ((bnds == nil) || (!(xaSbHasP("cdr", shad) == nil))) {
		return nil
	} else {
		b := alHead(bnds)
		if alTruthy(xaO2IsCdrOfP(nth(1, b), active)) {
			return alCons(idx, alStr(xaMacBndVar(b)))
		} else {
			return xaO2LinFindCdrAlias(alTail(bnds), active, shad, (idx + 1))
		}
	}
}

// Collects all `let` RHSs other than the `cdr`-transfer binding for non-tail linearity checking.
func xaO2LinOtherRhss(bnds any, skip any, idx any, acc any) any {
	if (bnds == nil) {
		return reverse(acc)
	} else if alEqual(idx, skip) {
		return xaO2LinOtherRhss(alTail(bnds), skip, (idx + 1), acc)
	} else {
		return xaO2LinOtherRhss(alTail(bnds), skip, (idx + 1), alCons(nth(1, alHead(bnds)), acc))
	}
}

// FBIP linear-spine step for `let`: handles ownership transfer via `(tl (cdr active))` when `active` is dead afterward.
func xaO2LinLet(args any, tail any, active any, shad any, rem any) any {
	if ((pairp(args) == nil) ||
		(pairp(alTail(args)) == nil) ||
		(xaO2ScLetBndsOkP(alHead(args)) == nil)) {
		return nil
	} else {
		bnds := alHead(args)
		lbody := alTail(args)
		nshad := xaSymSetAddList(xaO2LetBndNames(bnds, nil), shad)
		ahit := func() any { if alTruthy(active) { return xaO2LinFindCdrAlias(bnds, active, shad, 0) }; return nil }()
		if (ahit == nil) {
			isshad := func() any { if alTruthy(active) { return xaO2BndNamesHasP(bnds, active) }; return nil }()
			nact := func() any { if alTruthy(isshad) { return nil }; return active }()
			s1 := xaO2LinPushSeq(lbody, tail, nact, nshad, rem)
			return alCons(true, xaO2LinPushAllNontail(xaO2CollectRhss(bnds, nil), active, shad, s1))
		} else {
			aidx := alHead(ahit)
			aname := alTail(ahit)
			if alTruthy(xaO2LetOtherBindsP(bnds, aidx, 0, aname)) {
				return nil
			} else if ((!(alEqual(aname, active))) && alTruthy(xaExprsUseVarP(lbody, active))) {
				return nil
			} else {
				orhs := xaO2LinOtherRhss(bnds, aidx, 0, nil)
				s1 := xaO2LinPushSeq(lbody, tail, aname, nshad, rem)
				return alCons(true, xaO2LinPushAllNontail(orhs, active, shad, s1))
			}
		}
	}
}

// FBIP linear-spine step for `let*`: tracks sequential `cdr` ownership transfer and variable shadowing.
func xaO2LinLetstar(args any, tail any, active any, shad any, rem any) any {
	if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
		return nil
	} else {
		bnds := alHead(args)
		lbody := alTail(args)
		if (bnds == nil) {
			return alCons(true, xaO2LinPushSeq(lbody, tail, active, shad, rem))
		} else {
			b0 := alHead(bnds)
			if ((pairp(b0) == nil) || (pairp(alTail(b0)) == nil) || (symbolp(xaMacBndVar(b0)) == nil)) {
				return nil
			} else {
				v0 := alStr(xaMacBndVar(b0))
				rhs0 := nth(1, b0)
				rest := alTail(bnds)
				rscope := func() any { if (rest == nil) { return lbody }; return []any{alCons(alSym("let*"), alCons(rest, lbody))} }()
				nshad := xaAvlPut(v0, true, shad)
				if (alTruthy(active) && (xaSbHasP("cdr", shad) == nil) && alTruthy(xaO2IsCdrOfP(rhs0, active))) {
					if ((!(alEqual(v0, active))) && alTruthy(xaExprsUseVarP(rscope, active))) {
						return nil
					} else {
						return alCons(true, xaO2LinPushSeq(rscope, tail, v0, nshad, rem))
					}
				} else {
					nact := func() any { if (alTruthy(active) && alEqual(v0, active)) { return nil }; return active }()
					s1 := xaO2LinPushSeq(rscope, tail, nact, nshad, rem)
					return alCons(true, alCons([]any{rhs0, nil, active, shad}, s1))
				}
			}
		}
	}
}

// Classifies parameter `k` in a self-TCO call as pass-through (`0`), `(cons e active)` (`1`), or reusable
// `(cons e (cdr active))` (`2`).
func xaO2LinSelfArgK(ak any, active any, shad any) any {
	if alTruthy(xaO2IsVarP(ak, active)) {
		return alCons(0, nil)
	} else if ((xaSbHasP("cdr", shad) == nil) && alTruthy(xaO2IsCdrOfP(ak, active))) {
		return alCons(0, nil)
	} else if (pairp(ak) &&
		symbolp(alHead(ak)) &&
		alEqual(alStr(alHead(ak)), "cons") &&
		(xaSbHasP("cons", shad) == nil) &&
		alEqual(xaListLen(alTail(ak)), 2)) {
		e := nth(1, ak)
		tl := nth(2, ak)
		if alTruthy(xaO2IsVarP(tl, active)) {
			return alCons(1, e)
		} else if ((xaSbHasP("cdr", shad) == nil) && alTruthy(xaO2IsCdrOfP(tl, active))) {
			return alCons(2, e)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Pushes all self-TCO call arguments other than linear parameter `k` as non-tail escape checks.
func xaO2LinPushOtherArgs(args any, idx any, k any, active any, shad any, stk any) any {
	if (args == nil) {
		return stk
	} else if alEqual(idx, k) {
		return xaO2LinPushOtherArgs(alTail(args), (idx + 1), k, active, shad, stk)
	} else {
		return xaO2LinPushOtherArgs(
			alTail(args),
			(idx + 1),
			k,
			active,
			shad,
			alCons([]any{alHead(args), nil, active, shad}, stk),
		)
	}
}

// Explicit-stack FBIP linear-spine checker proving a list parameter never escapes and has at least one
// reusable `(cons e (cdr xs))` self-TCO.
func xaO2LinLoop(stk any, fname any, arity any, k any, hasReuse any) any {
	if (stk == nil) {
		return hasReuse
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, it)
		tail := nth(1, it)
		active := nth(2, it)
		shad := nth(3, it)
		if symbolp(expr) {
			if (alTruthy(active) && alEqual(alStr(expr), active)) {
				return nil
			} else {
				return xaO2LinLoop(rem, fname, arity, k, hasReuse)
			}
		} else if (pairp(expr) == nil) {
			return xaO2LinLoop(rem, fname, arity, k, hasReuse)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2LinLoop(xaO2LinPushAllNontail(expr, active, shad, rem), fname, arity, k, hasReuse)
			} else {
				hn := alStr(hd)
				if (alTruthy(active) && alEqual(hn, active)) {
					return nil
				} else if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2LinLoop(rem, fname, arity, k, hasReuse)
				} else if alEqual(hn, "with-arena") {
					if (alTruthy(active) && alTruthy(xaExprsUseVarP(args, active))) {
						return nil
					} else {
						return xaO2LinLoop(xaO2LinPushAllNontail(args, nil, shad, rem), fname, arity, k, hasReuse)
					}
				} else if alEqual(hn, "__xa_uniq") {
					return xaO2LinLoop(
						func() any { if pairp(alTail(args)) { return alCons([]any{nth(1, args), tail, active, shad}, rem) }; return rem }(),
						fname,
						arity,
						k,
						hasReuse,
					)
				} else if alEqual(hn, "if") {
					return xaO2LinIf(args, tail, active, shad, rem, fname, arity, k, hasReuse)
				} else if (alEqual(hn, "and") || alEqual(hn, "or") || alEqual(hn, "progn")) {
					return xaO2LinLoop(xaO2LinPushSeq(args, tail, active, shad, rem), fname, arity, k, hasReuse)
				} else if alEqual(hn, "cond") {
					cr := xaO2LinPushCond(args, tail, active, shad, rem)
					if (cr == nil) {
						return nil
					} else {
						return xaO2LinLoop(alTail(cr), fname, arity, k, hasReuse)
					}
				} else if alEqual(hn, "case") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						cr := xaO2LinPushCase(
							alTail(args),
							tail,
							active,
							shad,
							alCons([]any{alHead(args), nil, active, shad}, rem),
						)
						if (cr == nil) {
							return nil
						} else {
							return xaO2LinLoop(alTail(cr), fname, arity, k, hasReuse)
						}
					}
				} else if alEqual(hn, "let") {
					lr := xaO2LinLet(args, tail, active, shad, rem)
					if (lr == nil) {
						return nil
					} else {
						return xaO2LinLoop(alTail(lr), fname, arity, k, hasReuse)
					}
				} else if alEqual(hn, "let*") {
					lr := xaO2LinLetstar(args, tail, active, shad, rem)
					if (lr == nil) {
						return nil
					} else {
						return xaO2LinLoop(alTail(lr), fname, arity, k, hasReuse)
					}
				} else if alEqual(hn, "mv-let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(pairp(alTail(alTail(args))) == nil) ||
						(xaO2ScAllSymsP(alHead(args)) == nil)) {
						return nil
					} else {
						vars := alHead(args)
						nact := func() any { if (alTruthy(active) && alTruthy(xaEuvSymInListP(vars, active))) { return nil }; return active }()
						nshad := xaSymSetAddList(vars, shad)
						s1 := xaO2LinPushSeq(alTail(alTail(args)), tail, nact, nshad, rem)
						return xaO2LinLoop(alCons([]any{nth(1, args), nil, active, shad}, s1), fname, arity, k, hasReuse)
					}
				} else if alEqual(hn, "lambda") {
					if ((pairp(args) == nil) || (xaO2ScAllSymsP(alHead(args)) == nil)) {
						return nil
					} else if (alTruthy(active) &&
						(!(alTruthy(xaEuvSymInListP(alHead(args), active)))) &&
						alTruthy(xaExprsUseVarP(alTail(args), active))) {
						return nil
					} else {
						nshad := xaSymSetAddList(alHead(args), shad)
						return xaO2LinLoop(xaO2LinPushAllNontail(alTail(args), nil, nshad, rem), fname, arity, k, hasReuse)
					}
				} else if alEqual(hn, "__xa_setq") {
					if ((pairp(args) == nil) || (symbolp(alHead(args)) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else if (alTruthy(active) && alEqual(alStr(alHead(args)), active)) {
						return nil
					} else {
						return xaO2LinLoop(alCons([]any{nth(1, args), nil, active, shad}, rem), fname, arity, k, hasReuse)
					}
				} else if (alTruthy(active) && alTruthy(xaO2LinSafeReadP(hn, args, active, shad))) {
					return xaO2LinLoop(rem, fname, arity, k, hasReuse)
				} else if (alEqual(hn, fname) && (xaSbHasP(hn, shad) == nil)) {
					if ((tail == nil) || (active == nil) || (!(alEqual(xaListLen(args), arity)))) {
						return nil
					} else {
						akres := xaO2LinSelfArgK(nth(k, args), active, shad)
						if (akres == nil) {
							return nil
						} else {
							kind := alHead(akres)
							nreuse := func() any { if alEqual(kind, 2) { return true }; return hasReuse }()
							s1 := xaO2LinPushOtherArgs(args, 0, k, active, shad, rem)
							s2 := func() any { if alEqual(kind, 0) { return s1 }; return alCons([]any{alTail(akres), nil, active, shad}, s1) }()
							return xaO2LinLoop(s2, fname, arity, k, nreuse)
						}
					}
				} else {
					return xaO2LinLoop(xaO2LinPushAllNontail(args, active, shad, rem), fname, arity, k, hasReuse)
				}
			}
		}
	}
}

// FBIP linear-spine step for 2- and 3-arg `if`, keeping condition non-tail and propagating `tail` to branches.
func xaO2LinIf(args any, tail any, active any, shad any, rem any, fname any, arity any, k any, hasReuse any) any {
	argc := xaListLen(args)
	if alEqual(argc, 2) {
		s1 := alCons([]any{nth(1, args), tail, active, shad}, rem)
		return xaO2LinLoop(alCons([]any{alHead(args), nil, active, shad}, s1), fname, arity, k, hasReuse)
	} else if alEqual(argc, 3) {
		s1 := alCons([]any{nth(2, args), tail, active, shad}, rem)
		s2 := alCons([]any{nth(1, args), tail, active, shad}, s1)
		return xaO2LinLoop(alCons([]any{alHead(args), nil, active, shad}, s2), fname, arity, k, hasReuse)
	} else {
		return xaO2LinLoop(xaO2LinPushAllNontail(args, active, shad, rem), fname, arity, k, hasReuse)
	}
}

// Whitelist of non-escaping reads (`car`, `null`, `pairp`) permitted on an active FBIP linear-spine variable.
func xaO2LinSafeReadP(hn any, args any, active any, shad any) any {
	if ((!(xaSbHasP(hn, shad) == nil)) || (!(alEqual(xaListLen(args), 1)))) {
		return nil
	} else {
		a0 := alHead(args)
		if alEqual(hn, "car") {
			return xaO2IsVarP(a0, active)
		} else if (alEqual(hn, "null") || alEqual(hn, "pairp")) {
			return alOr(
				xaO2IsVarP(a0, active),
				func() any {
					return alAnd((xaSbHasP("cdr", shad) == nil), func() any { return xaO2IsCdrOfP(a0, active) })
				},
			)
		} else {
			return nil
		}
	}
}

// Verifies whether parameter `k` of a function satisfies FBIP linear-spine ownership across its body.
func xaO2CheckLinearBody(fname any, arity any, k any, pname any, params any, body any) any {
	shad0 := xaSymSetAddList(params, nil)
	return xaO2LinLoop(xaO2LinPushSeq(body, true, pname, shad0, nil), fname, arity, k, nil)
}

// Ensures `car`, `cdr`, `null`, and `pairp` are unshadowed before certifying a function for FBIP linear-spine reuse.
func xaO2LinReadsUnshadowedP(bs any) any {
	return ((xaO2ShadowedP("car", bs) == nil) &&
		(xaO2ShadowedP("cdr", bs) == nil) &&
		(xaO2ShadowedP("null", bs) == nil) &&
		(xaO2ShadowedP("pairp", bs) == nil))
}

// Computes initial per-parameter FBIP linear-spine candidate flags for unmutated, uncaptured parameters.
func xaO2LinInitFlags(fname any, arity any, params any, idx any, allparams any, body any, mset any, cset any, has1 any, acc any, bs any) any {
	if (params == nil) {
		if alTruthy(has1) {
			return alCons(true, reverse(acc))
		} else {
			return nil
		}
	} else {
		pn := alStr(alHead(params))
		ok := alAnd(
			(xaSbHasP(pn, mset) == nil),
			func() any {
				return alAnd(
					(xaSbHasP(pn, cset) == nil),
					func() any {
						return alAnd(
							xaO2LinReadsUnshadowedP(bs),
							func() any {
								return xaO2CheckLinearBody(fname, arity, idx, pn, allparams, body)
							},
						)
					},
				)
			},
		)
		flg := func() any { if alTruthy(ok) { return 1 }; return 0 }()
		nh := func() any { if alTruthy(ok) { return true }; return has1 }()
		return xaO2LinInitFlags(
			fname,
			arity,
			alTail(params),
			(idx + 1),
			allparams,
			body,
			mset,
			cset,
			nh,
			alCons(flg, acc),
			bs,
		)
	}
}

// Spine-walking step for `xa-o2-body-mentions-tbl-loop` pushing only nested compound subforms onto `stk`.
func xaO2BodyMentionsSpine(e any, stk any, tbl any) any {
	if pairp(e) {
		hd := alHead(e)
		if symbolp(hd) {
			if alTruthy(xaSbHasP(alStr(hd), tbl)) {
				return true
			} else {
				return xaO2BodyMentionsSpine(alTail(e), stk, tbl)
			}
		} else if pairp(hd) {
			return xaO2BodyMentionsSpine(alTail(e), alCons(hd, stk), tbl)
		} else {
			return xaO2BodyMentionsSpine(alTail(e), stk, tbl)
		}
	} else if (symbolp(e) && alTruthy(xaSbHasP(alStr(e), tbl))) {
		return true
	} else {
		return xaO2BodyMentionsTblLoop(stk, tbl)
	}
}

// Fast O(AST) membership scan returning true if any symbol in `stk` appears as a key in `tbl`.
func xaO2BodyMentionsTblLoop(stk any, tbl any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if pairp(e) {
			return xaO2BodyMentionsSpine(e, rem, tbl)
		} else if symbolp(e) {
			if alTruthy(xaSbHasP(alStr(e), tbl)) {
				return true
			} else {
				return xaO2BodyMentionsTblLoop(rem, tbl)
			}
		} else {
			return xaO2BodyMentionsTblLoop(rem, tbl)
		}
	}
}

// Explicit-stack single-pass bitmask scan of a function body for FBIP eligibility:
// bit 0 = self-call `fname`, bit 1 = `cons`, bit 2 = vector-set/`put`/`axpy`, bit 3 = `map-put`/`put`, bit 4 = `reverse`.
// Walks all sub-forms without skipping `quote`/`__xa_vec_lit` heads so executable `(case k (quote ...))` /
// `(let ((quote ...)))` forms are never missed; exact FBIP verifiers run next on matching candidates.
func xaO2FbipBodyMaskLoop(stk any, fname any, mask any) any {
	if ((stk == nil) || (mask == 31)) {
		return mask
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) == nil) {
			return xaO2FbipBodyMaskLoop(rem, fname, mask)
		} else {
			hd := alHead(e)
			if symbolp(hd) {
				hn := alStr(hd)
				m1 := func() any { if alEqual(hn, fname) { return (mask | 1) }; return mask }()
				m2 := func() any {
					if alEqual(hn, "cons") {
						return (m1 | 2)
					} else if alEqual(hn, "put") {
						return (m1 | 12)
					} else if alEqual(hn, "map-put") {
						return (m1 | 8)
					} else if alEqual(hn, "reverse") {
						return (m1 | 16)
					} else if (alEqual(hn, "i64-vec-set") ||
						alEqual(hn, "vec-set") ||
						alEqual(hn, "f64-vec-set") ||
						alEqual(hn, "f32-vec-set") ||
						alEqual(hn, "i32-vec-set") ||
						alEqual(hn, "u8-vec-set") ||
						alEqual(hn, "f64-vec-axpy")) {
						return (m1 | 4)
					} else {
						return m1
					}
				}()
				return xaO2FbipBodyMaskLoop(alCons(alTail(e), rem), fname, m2)
			} else {
				return xaO2FbipBodyMaskLoop(alCons(hd, alCons(alTail(e), rem)), fname, mask)
			}
		}
	}
}

// Verifies an external call-site argument builds a freshly owned list spine (`nil`, `list`, or nested
// `cons` ending in fresh spine).
func xaO2FreshSpineP(expr any, shad any, mod any) any {
	if (expr == nil) {
		return true
	} else if symbolp(expr) {
		return (alEqual(alStr(expr), "nil") && (xaSbHasP("nil", shad) == nil))
	} else if (pairp(expr) == nil) {
		return nil
	} else {
		hd := alHead(expr)
		if (symbolp(hd) == nil) {
			return nil
		} else {
			hn := alStr(hd)
			if alEqual(hn, "list") {
				return ((xaSbHasP("list", shad) == nil) && (xaSbGet("list", xaCmodXcmfuns(mod)) == nil))
			} else if alEqual(hn, "cons") {
				if ((xaSbHasP("cons", shad) == nil) &&
					(xaSbGet("cons", xaCmodXcmfuns(mod)) == nil) &&
					pairp(alTail(expr)) &&
					pairp(alTail(alTail(expr))) &&
					(alTail(alTail(alTail(expr))) == nil)) {
					return xaO2FreshSpineP(nth(2, expr), shad, mod)
				} else {
					return nil
				}
			} else if alEqual(hn, "quote") {
				return (pairp(alTail(expr)) && (nth(1, expr) == nil) && (alTail(alTail(expr)) == nil))
			} else {
				return nil
			}
		}
	}
}

// Intersects an external call site's fresh-spine proofs against a callee's FBIP linear-spine parameter flags.
func xaO2LinMergeExt(args any, flags any, shad any, mod any, acc any) any {
	if (flags == nil) {
		return reverse(acc)
	} else {
		flg := alHead(flags)
		if alEqual(flg, 0) {
			return xaO2LinMergeExt(alTail(args), alTail(flags), shad, mod, alCons(0, acc))
		} else if alTruthy(xaO2FreshSpineP(alHead(args), shad, mod)) {
			return xaO2LinMergeExt(alTail(args), alTail(flags), shad, mod, alCons(1, acc))
		} else {
			return xaO2LinMergeExt(alTail(args), alTail(flags), shad, mod, alCons(0, acc))
		}
	}
}

// Records a direct call site against the FBIP linear-spine table, marking escape on arity mismatch and
// skipping self-calls.
func xaO2LinRecordCall(hname any, args any, curfn any, shad any, mod any, tbl any) any {
	hit := xaSbGet(hname, tbl)
	if (hit == nil) {
		return tbl
	} else {
		ent := alTail(hit)
		if alEqual(nth(1, ent), 1) {
			return tbl
		} else {
			frec := alTail(xaSbGet(hname, xaCmodXcmfuns(mod)))
			if (!(alEqual(xaListLen(args), nth(1, frec)))) {
				return xaFpMarkEscape(hname, tbl)
			} else if alEqual(hname, curfn) {
				return tbl
			} else {
				nflags := xaO2LinMergeExt(args, nth(2, ent), shad, mod, nil)
				return xaSbPut(hname, []any{1, 0, nflags}, tbl)
			}
		}
	}
}

// Explicit-stack call-site and escape scanner verifying all external callers pass fresh spines to FBIP
// linear-spine callees.
func xaO2LinScanLoop(stk any, curfn any, mod any, tbl any) any {
	if (stk == nil) {
		return tbl
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		shad := alTail(top)
		if symbolp(expr) {
			nm := alStr(expr)
			if (xaSbHasP(nm, shad) == nil) {
				return xaO2LinScanLoop(rem, curfn, mod, xaFpMarkEscape(nm, tbl))
			} else {
				return xaO2LinScanLoop(rem, curfn, mod, tbl)
			}
		} else if (pairp(expr) == nil) {
			return xaO2LinScanLoop(rem, curfn, mod, tbl)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2LinScanLoop(xaPushExprsWith(shad, rem, expr), curfn, mod, tbl)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2LinScanLoop(rem, curfn, mod, tbl)
				} else if alEqual(hn, "case") {
					return xaO2LinScanLoop(
						alCons(alCons(alHead(args), shad), xaPushCaseClauses(alTail(args), shad, rem)),
						curfn,
						mod,
						tbl,
					)
				} else if alEqual(hn, "let") {
					bnds := alHead(args)
					s1 := xaPushLetRhss(bnds, shad, rem)
					nshad := xaSymSetAddList(xaO2LetBndNames(bnds, nil), shad)
					return xaO2LinScanLoop(xaPushExprsWith(nshad, s1, alTail(args)), curfn, mod, tbl)
				} else if alEqual(hn, "let*") {
					res := xaO2OrdPushLetstar(alHead(args), shad, rem)
					return xaO2LinScanLoop(xaPushExprsWith(alHead(res), alTail(res), alTail(args)), curfn, mod, tbl)
				} else if alEqual(hn, "mv-let") {
					s1 := alCons(alCons(nth(1, args), shad), rem)
					nshad := xaSymSetAddList(alHead(args), shad)
					return xaO2LinScanLoop(xaPushExprsWith(nshad, s1, alTail(alTail(args))), curfn, mod, tbl)
				} else if alEqual(hn, "lambda") {
					nshad := xaSymSetAddList(alHead(args), shad)
					return xaO2LinScanLoop(xaPushExprsWith(nshad, rem, alTail(args)), curfn, mod, tbl)
				} else if alEqual(hn, "cond") {
					return xaO2LinScanLoop(xaPushCondClauses(args, shad, rem), curfn, mod, tbl)
				} else if alEqual(hn, "__xa_setq") {
					return xaO2LinScanLoop(alCons(alCons(nth(1, args), shad), rem), curfn, mod, tbl)
				} else {
					tbl2 := func() any { if (xaSbHasP(hn, shad) == nil) { return xaO2LinRecordCall(hn, args, curfn, shad, mod, tbl) }; return tbl }()
					return xaO2LinScanLoop(xaPushExprsWith(shad, rem, args), curfn, mod, tbl2)
				}
			}
		}
	}
}

// Scans every function body in the module to validate external callers of FBIP linear-spine candidates.
func xaO2LinScanDefuns(names any, mod any, tbl any) any {
	if (names == nil) {
		return tbl
	} else {
		fn := alHead(names)
		frec := alTail(xaSbGet(fn, xaCmodXcmfuns(mod)))
		body := nth(3, frec)
		if (xaO2BodyMentionsTblLoop(body, tbl) == nil) {
			return xaO2LinScanDefuns(alTail(names), mod, tbl)
		} else {
			shad0 := xaSymSetAddList(nth(2, frec), nil)
			stk0 := xaPushExprsWith(shad0, nil, body)
			tbl2 := xaO2LinScanLoop(stk0, fn, mod, tbl)
			return xaO2LinScanDefuns(alTail(names), mod, tbl2)
		}
	}
}

// Rejects FBIP linear-spine analysis module-wide if any user function redefines `car`, `cdr`, `cons`,
// `null`, or `pairp`.
func xaO2LinOpsShadowedP(funs any) any {
	return ((!(xaSbGet("car", funs) == nil)) ||
		(!(xaSbGet("cdr", funs) == nil)) ||
		(!(xaSbGet("cons", funs) == nil)) ||
		(!(xaSbGet("null", funs) == nil)) ||
		(!(xaSbGet("pairp", funs) == nil)))
}

// Collects parameter names whose finalized FBIP linear-ownership flag remained `1`.
func xaO2LinCollectNames(params any, flags any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else if alEqual(alHead(flags), 1) {
		return xaO2LinCollectNames(alTail(params), alTail(flags), alCons(alStr(alHead(params)), acc))
	} else {
		return xaO2LinCollectNames(alTail(params), alTail(flags), acc)
	}
}

// Extracts proven linear-spine parameter name lists for called, non-escaped functions into the FBIP table.
func xaO2LinFinalize(names any, funs any, rawtbl any, out any) any {
	if (names == nil) {
		return out
	} else {
		fn := alHead(names)
		hit := xaSbGet(fn, rawtbl)
		if (hit == nil) {
			return xaO2LinFinalize(alTail(names), funs, rawtbl, out)
		} else {
			ent := alTail(hit)
			if (alEqual(nth(0, ent), 1) && alEqual(nth(1, ent), 0)) {
				params := nth(2, alTail(xaSbGet(fn, funs)))
				pnames := xaO2LinCollectNames(params, nth(2, ent), nil)
				if (pnames == nil) {
					return xaO2LinFinalize(alTail(names), funs, rawtbl, out)
				} else {
					return xaO2LinFinalize(alTail(names), funs, rawtbl, xaSbPut(fn, pnames, out))
				}
			} else {
				return xaO2LinFinalize(alTail(names), funs, rawtbl, out)
			}
		}
	}
}

// Verifies an external argument expression allocates a fresh, unaliased vector (`vec`,
// `*-vec-make`/`from-list`/`set`/`add`/`scale`/`axpy`).
func xaO2FreshVecP(expr any, shad any, mod any) any {
	uexpr := func() any {
		if (pairp(expr) &&
			symbolp(alHead(expr)) &&
			alEqual(alStr(alHead(expr)), "__xa_uniq") &&
			pairp(alTail(alTail(expr)))) {
			return nth(2, expr)
		} else {
			return expr
		}
	}()
	if ((pairp(uexpr) == nil) || (symbolp(alHead(uexpr)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(uexpr))
		funs := xaCmodXcmfuns(mod)
		if ((!(xaSbHasP(hn, shad) == nil)) || (!(xaSbGet(hn, funs) == nil))) {
			return nil
		} else {
			argc := xaListLen(alTail(uexpr))
			if alEqual(hn, "vec") {
				return true
			} else if alEqual(argc, 1) {
				return xaStrIn(
					hn,
					"i64-vec-from-list",
					"f64-vec-from-list",
					"f32-vec-from-list",
					"i32-vec-from-list",
					"u8-vec-from-list",
				)
			} else if alEqual(argc, 2) {
				return xaStrIn(
					hn,
					"i64-vec-make",
					"f64-vec-add",
					"f64-vec-mul",
					"f64-vec-scale",
					"f32-vec-make",
					"f32-vec-add",
					"f32-vec-scale",
					"i32-vec-make",
					"i32-vec-add",
					"u8-vec-make",
				)
			} else if alEqual(argc, 3) {
				return xaStrIn(
					hn,
					"i64-vec-set",
					"vec-set",
					"f64-vec-set",
					"f64-vec-axpy",
					"f32-vec-set",
					"i32-vec-set",
					"u8-vec-set",
				)
			} else {
				return nil
			}
		}
	}
}

// Pushes a sequence onto the FBIP flat-vector linear-ownership stack, forwarding `tail` only to the last form.
func xaO2VlinPushSeq(xs any, tail any, active any, shad any, stk any) any {
	if (xs == nil) {
		return stk
	} else if (alTail(xs) == nil) {
		return alCons([]any{alHead(xs), tail, active, shad}, stk)
	} else {
		return xaO2VlinPushSeq(
			alTail(xs),
			tail,
			active,
			shad,
			alCons([]any{alHead(xs), nil, active, shad}, stk),
		)
	}
}

// Pushes non-tail expressions onto the FBIP flat-vector linear-ownership stack.
func xaO2VlinPushNontail(xs any, active any, shad any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaO2VlinPushNontail(alTail(xs), active, shad, alCons([]any{alHead(xs), nil, active, shad}, stk))
	}
}

// Pushes all self-TCO arguments except flat-vector parameter `k` as non-tail non-escape checks.
func xaO2VlinPushOtherArgs(args any, idx any, k any, active any, shad any, stk any) any {
	if (args == nil) {
		return stk
	} else if alEqual(idx, k) {
		return xaO2VlinPushOtherArgs(alTail(args), (idx + 1), k, active, shad, stk)
	} else {
		return xaO2VlinPushOtherArgs(
			alTail(args),
			(idx + 1),
			k,
			active,
			shad,
			alCons([]any{alHead(args), nil, active, shad}, stk),
		)
	}
}

// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP flat-vector linearity stack.
func xaO2VlinPushCond(cls any, tail any, active any, shad any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			s1 := func() any { if pairp(alTail(cl)) { return xaO2VlinPushSeq(alTail(cl), tail, active, shad, stk) }; return stk }()
			return xaO2VlinPushCond(
				alTail(cls),
				tail,
				active,
				shad,
				alCons([]any{alHead(cl), nil, active, shad}, s1),
			)
		}
	}
}

// Validates and pushes `case` clause bodies onto the FBIP flat-vector linearity stack.
func xaO2VlinPushCase(cls any, tail any, active any, shad any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			return xaO2VlinPushCase(
				alTail(cls),
				tail,
				active,
				shad,
				xaO2VlinPushSeq(alTail(cl), tail, active, shad, stk),
			)
		}
	}
}

// Verifies `let` bindings have bare symbol binders before FBIP flat-vector linearity analysis.
func xaO2VlinLetBndsOkP(bnds any) any {
	if (bnds == nil) {
		return true
	} else {
		b := alHead(bnds)
		if (pairp(b) && symbolp(alHead(b)) && pairp(alTail(b))) {
			return xaO2VlinLetBndsOkP(alTail(bnds))
		} else {
			return nil
		}
	}
}

// Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP flat-vector variable.
func xaO2VlinLetstarStep(bnds any, lbody any, tail any, active any, shad any, rem any) any {
	if (bnds == nil) {
		return alCons(true, xaO2VlinPushSeq(lbody, tail, active, shad, rem))
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (symbolp(alHead(b0)) == nil) || (pairp(alTail(b0)) == nil)) {
			return nil
		} else {
			v0 := alStr(alHead(b0))
			nact := func() any { if (alTruthy(active) && alEqual(v0, active)) { return nil }; return active }()
			nshad := xaAvlPut(v0, true, shad)
			return xaO2VlinLetstarStep(
				alTail(bnds),
				lbody,
				tail,
				nact,
				nshad,
				alCons([]any{nth(1, b0), nil, active, shad}, rem),
			)
		}
	}
}

// Whitelist of non-escaping vector reads (`*-vec-len`/`sum`/`ref`/`dot`/`find`/`p`, `at`, `len`) allowed on
// an active FBIP vector.
func xaO2VlinSafeReadPush(hn any, args any, active any, shad any, funs any, rem any) any {
	if ((!(xaSbHasP(hn, shad) == nil)) || (!(xaSbGet(hn, funs) == nil))) {
		return nil
	} else {
		argc := xaListLen(args)
		if alEqual(argc, 1) {
			if (alTruthy(xaStrIn(
					hn,
					"i64-vec-len",
					"i64-vec-sum",
					"vec-len",
					"f64-vec-len",
					"f64-vec-sum",
					"f64-vecp",
					"f32-vec-len",
					"f32-vec-sum",
					"f32-vecp",
					"i32-vec-len",
					"i32-vec-sum",
					"i32-vecp",
					"u8-vec-len",
					"u8-vec-sum",
					"u8-vecp",
					"len",
					"vecp",
					"i64-vecp",
				)) &&
				alTruthy(xaO2IsVarP(alHead(args), active))) {
				return alCons(true, rem)
			} else {
				return nil
			}
		} else if alEqual(argc, 2) {
			if alTruthy(xaStrIn(
				hn,
				"i64-vec-ref",
				"vec-ref",
				"f64-vec-ref",
				"f32-vec-ref",
				"i32-vec-ref",
				"u8-vec-ref",
				"at",
			)) {
				if alTruthy(xaO2IsVarP(alHead(args), active)) {
					return alCons(true, alCons([]any{nth(1, args), nil, active, shad}, rem))
				} else {
					return nil
				}
			} else if alTruthy(xaStrIn(hn, "f64-vec-dot", "f32-vec-dot", "i32-vec-dot")) {
				a0 := alHead(args)
				a1 := nth(1, args)
				if alTruthy(xaO2IsVarP(a0, active)) {
					if alTruthy(xaO2IsVarP(a1, active)) {
						return alCons(true, rem)
					} else {
						return alCons(true, alCons([]any{a1, nil, active, shad}, rem))
					}
				} else if alTruthy(xaO2IsVarP(a1, active)) {
					return alCons(true, alCons([]any{a0, nil, active, shad}, rem))
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if (alEqual(argc, 3) && alEqual(hn, "u8-vec-find") && alTruthy(xaO2IsVarP(alHead(args), active))) {
			return alCons(true, alCons([]any{nth(1, args), nil, active, shad}, alCons([]any{nth(2, args), nil, active, shad}, rem)))
		} else {
			return nil
		}
	}
}

// Recognizes pass-through (`0`) or in-place updatable (`1`: `*-vec-set`, `put`, `f64-vec-axpy`) self-TCO
// arguments for flat-vector FBIP.
func xaO2VlinSelfArgK(ak any, active any, shad any, funs any) any {
	if alTruthy(xaO2IsVarP(ak, active)) {
		return alCons(0, nil)
	} else if ((pairp(ak) == nil) || (symbolp(alHead(ak)) == nil)) {
		return nil
	} else {
		op := alStr(alHead(ak))
		args := alTail(ak)
		if ((!(xaSbHasP(op, shad) == nil)) || (!(xaSbGet(op, funs) == nil))) {
			return nil
		} else if (!(alEqual(xaListLen(args), 3))) {
			return nil
		} else if (alEqual(op, "i64-vec-set") ||
			alEqual(op, "vec-set") ||
			alEqual(op, "f64-vec-set") ||
			alEqual(op, "put") ||
			alEqual(op, "f32-vec-set") ||
			alEqual(op, "i32-vec-set") ||
			alEqual(op, "u8-vec-set")) {
			if alTruthy(xaO2IsVarP(alHead(args), active)) {
				return alCons(1, []any{nth(1, args), nth(2, args)})
			} else {
				return nil
			}
		} else if (alEqual(op, "f64-vec-axpy") && alTruthy(xaO2IsVarP(nth(2, args), active))) {
			return alCons(1, []any{alHead(args), nth(1, args)})
		} else {
			return nil
		}
	}
}

// Explicit-stack FBIP flat-vector linearity checker proving a vector parameter never escapes and has an
// in-place self-TCO update.
func xaO2VlinLoop(stk any, fname any, arity any, k any, funs any, hasReuse any) any {
	if (stk == nil) {
		return hasReuse
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, it)
		tail := nth(1, it)
		active := nth(2, it)
		shad := nth(3, it)
		if symbolp(expr) {
			if (alTruthy(active) && alEqual(alStr(expr), active)) {
				if alTruthy(tail) {
					return xaO2VlinLoop(rem, fname, arity, k, funs, hasReuse)
				} else {
					return nil
				}
			} else {
				return xaO2VlinLoop(rem, fname, arity, k, funs, hasReuse)
			}
		} else if (pairp(expr) == nil) {
			return xaO2VlinLoop(rem, fname, arity, k, funs, hasReuse)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2VlinLoop(xaO2VlinPushNontail(expr, active, shad, rem), fname, arity, k, funs, hasReuse)
			} else {
				hn := alStr(hd)
				if (alTruthy(active) && alEqual(hn, active)) {
					return nil
				} else if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2VlinLoop(rem, fname, arity, k, funs, hasReuse)
				} else if alEqual(hn, "with-arena") {
					if (alTruthy(active) && alTruthy(xaExprsUseVarP(args, active))) {
						return nil
					} else {
						return xaO2VlinLoop(xaO2VlinPushNontail(args, nil, shad, rem), fname, arity, k, funs, hasReuse)
					}
				} else if alEqual(hn, "__xa_uniq") {
					return xaO2VlinLoop(
						func() any { if pairp(alTail(args)) { return alCons([]any{nth(1, args), tail, active, shad}, rem) }; return rem }(),
						fname,
						arity,
						k,
						funs,
						hasReuse,
					)
				} else if alEqual(hn, "if") {
					argc := xaListLen(args)
					if alEqual(argc, 2) {
						s1 := alCons([]any{nth(1, args), tail, active, shad}, rem)
						return xaO2VlinLoop(
							alCons([]any{alHead(args), nil, active, shad}, s1),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					} else if alEqual(argc, 3) {
						s1 := alCons([]any{nth(2, args), tail, active, shad}, rem)
						s2 := alCons([]any{nth(1, args), tail, active, shad}, s1)
						return xaO2VlinLoop(
							alCons([]any{alHead(args), nil, active, shad}, s2),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					} else {
						return xaO2VlinLoop(xaO2VlinPushNontail(args, active, shad, rem), fname, arity, k, funs, hasReuse)
					}
				} else if (alEqual(hn, "and") || alEqual(hn, "or") || alEqual(hn, "progn")) {
					return xaO2VlinLoop(xaO2VlinPushSeq(args, tail, active, shad, rem), fname, arity, k, funs, hasReuse)
				} else if alEqual(hn, "cond") {
					cr := xaO2VlinPushCond(args, tail, active, shad, rem)
					if (cr == nil) {
						return nil
					} else {
						return xaO2VlinLoop(alTail(cr), fname, arity, k, funs, hasReuse)
					}
				} else if alEqual(hn, "case") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						cr := xaO2VlinPushCase(
							alTail(args),
							tail,
							active,
							shad,
							alCons([]any{alHead(args), nil, active, shad}, rem),
						)
						if (cr == nil) {
							return nil
						} else {
							return xaO2VlinLoop(alTail(cr), fname, arity, k, funs, hasReuse)
						}
					}
				} else if alEqual(hn, "let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(xaO2VlinLetBndsOkP(alHead(args)) == nil)) {
						return nil
					} else {
						bnds := alHead(args)
						nact := func() any { if (alTruthy(active) && alTruthy(xaEuvBndsHasP(bnds, active))) { return nil }; return active }()
						nshad := xaSymSetAddList(xaLetBindNames(bnds, nil), shad)
						s1 := xaO2VlinPushSeq(alTail(args), tail, nact, nshad, rem)
						return xaO2VlinLoop(
							xaO2VlinPushNontail(xaO2CollectRhss(bnds, nil), active, shad, s1),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else if alEqual(hn, "let*") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						lr := xaO2VlinLetstarStep(alHead(args), alTail(args), tail, active, shad, rem)
						if (lr == nil) {
							return nil
						} else {
							return xaO2VlinLoop(alTail(lr), fname, arity, k, funs, hasReuse)
						}
					}
				} else if alEqual(hn, "mv-let") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
						return nil
					} else {
						nact := func() any { if (alTruthy(active) && alTruthy(xaEuvSymInListP(alHead(args), active))) { return nil }; return active }()
						nshad := xaSymSetAddList(alHead(args), shad)
						s1 := xaO2VlinPushSeq(alTail(alTail(args)), tail, nact, nshad, rem)
						return xaO2VlinLoop(
							alCons([]any{nth(1, args), nil, active, shad}, s1),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else if alEqual(hn, "lambda") {
					if ((pairp(args) == nil) ||
						(alTruthy(active) &&
							(!(alTruthy(xaEuvSymInListP(alHead(args), active)))) &&
							alTruthy(xaExprsUseVarP(alTail(args), active)))) {
						return nil
					} else {
						nshad := xaSymSetAddList(alHead(args), shad)
						return xaO2VlinLoop(
							xaO2VlinPushNontail(alTail(args), nil, nshad, rem),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else if alEqual(hn, "__xa_setq") {
					if ((pairp(args) == nil) || (symbolp(alHead(args)) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else if (alTruthy(active) && alEqual(alStr(alHead(args)), active)) {
						return nil
					} else {
						return xaO2VlinLoop(
							alCons([]any{nth(1, args), nil, active, shad}, rem),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else {
					sr := func() any { if alTruthy(active) { return xaO2VlinSafeReadPush(hn, args, active, shad, funs, rem) }; return nil }()
					if ((sr == nil) == nil) {
						return xaO2VlinLoop(alTail(sr), fname, arity, k, funs, hasReuse)
					} else if (alEqual(hn, fname) && (xaSbHasP(hn, shad) == nil)) {
						if ((tail == nil) || (active == nil) || (!(alEqual(xaListLen(args), arity)))) {
							return nil
						} else {
							akres := xaO2VlinSelfArgK(nth(k, args), active, shad, funs)
							if (akres == nil) {
								return nil
							} else {
								kind := alHead(akres)
								nreuse := func() any { if alEqual(kind, 1) { return true }; return hasReuse }()
								s1 := xaO2VlinPushOtherArgs(args, 0, k, active, shad, rem)
								s2 := func() any { if alEqual(kind, 0) { return s1 }; return xaO2VlinPushNontail(alTail(akres), active, shad, s1) }()
								return xaO2VlinLoop(s2, fname, arity, k, funs, nreuse)
							}
						}
					} else {
						return xaO2VlinLoop(xaO2VlinPushNontail(args, active, shad, rem), fname, arity, k, funs, hasReuse)
					}
				}
			}
		}
	}
}

// Verifies whether parameter `k` of a function satisfies FBIP flat-vector linear ownership across its body.
func xaO2CheckVlinBody(fname any, arity any, k any, pname any, params any, body any, funs any) any {
	shad0 := xaSymSetAddList(params, nil)
	return xaO2VlinLoop(xaO2VlinPushSeq(body, true, pname, shad0, nil), fname, arity, k, funs, nil)
}

// Computes initial per-parameter FBIP flat-vector candidate flags for unmutated, uncaptured parameters.
func xaO2VlinInitFlags(fname any, arity any, params any, idx any, allparams any, body any, mset any, cset any, has1 any, funs any, acc any) any {
	if (params == nil) {
		if alTruthy(has1) {
			return alCons(true, reverse(acc))
		} else {
			return nil
		}
	} else {
		pn := alStr(alHead(params))
		ok := alAnd(
			(xaSbHasP(pn, mset) == nil),
			func() any {
				return alAnd(
					(xaSbHasP(pn, cset) == nil),
					func() any {
						return xaO2CheckVlinBody(fname, arity, idx, pn, allparams, body, funs)
					},
				)
			},
		)
		flg := func() any { if alTruthy(ok) { return 1 }; return 0 }()
		nh := func() any { if alTruthy(ok) { return true }; return has1 }()
		return xaO2VlinInitFlags(
			fname,
			arity,
			alTail(params),
			(idx + 1),
			allparams,
			body,
			mset,
			cset,
			nh,
			funs,
			alCons(flg, acc),
		)
	}
}

// Intersects an external call site's fresh-vector proofs against a callee's flat-vector FBIP parameter flags.
func xaO2VlinMergeExt(args any, flags any, shad any, mod any, acc any) any {
	if (flags == nil) {
		return reverse(acc)
	} else {
		flg := alHead(flags)
		if alEqual(flg, 0) {
			return xaO2VlinMergeExt(alTail(args), alTail(flags), shad, mod, alCons(0, acc))
		} else if alTruthy(xaO2FreshVecP(alHead(args), shad, mod)) {
			return xaO2VlinMergeExt(alTail(args), alTail(flags), shad, mod, alCons(1, acc))
		} else {
			return xaO2VlinMergeExt(alTail(args), alTail(flags), shad, mod, alCons(0, acc))
		}
	}
}

// Intersects self-call arguments against flat-vector FBIP flags, accepting fresh vectors or unshadowed
// parameter pass-through/in-place updates.
func xaO2VlinMergeSelf(args any, params any, flags any, shad any, lshad any, mod any, acc any) any {
	if (flags == nil) {
		return reverse(acc)
	} else {
		flg := alHead(flags)
		a0 := alHead(args)
		pn := alStr(alHead(params))
		if alEqual(flg, 0) {
			return xaO2VlinMergeSelf(alTail(args), alTail(params), alTail(flags), shad, lshad, mod, alCons(0, acc))
		} else if (alTruthy(xaO2FreshVecP(a0, shad, mod)) ||
			((xaSbHasP(pn, lshad) == nil) && (!(xaO2VlinSelfArgK(a0, pn, shad, xaCmodXcmfuns(mod)) == nil)))) {
			return xaO2VlinMergeSelf(alTail(args), alTail(params), alTail(flags), shad, lshad, mod, alCons(1, acc))
		} else {
			return xaO2VlinMergeSelf(alTail(args), alTail(params), alTail(flags), shad, lshad, mod, alCons(0, acc))
		}
	}
}

// Records a direct call site against the flat-vector FBIP table, marking escape on arity mismatch and
// validating both external and self-calls.
func xaO2VlinRecordCall(hname any, args any, curfn any, shad any, lshad any, mod any, tbl any) any {
	hit := xaSbGet(hname, tbl)
	if (hit == nil) {
		return tbl
	} else {
		ent := alTail(hit)
		if alEqual(nth(1, ent), 1) {
			return tbl
		} else {
			frec := alTail(xaSbGet(hname, xaCmodXcmfuns(mod)))
			if (!(alEqual(xaListLen(args), nth(1, frec)))) {
				return xaFpMarkEscape(hname, tbl)
			} else if alEqual(hname, curfn) {
				nflags := xaO2VlinMergeSelf(args, nth(2, frec), nth(2, ent), shad, lshad, mod, nil)
				return xaSbPut(hname, []any{nth(0, ent), 0, nflags}, tbl)
			} else {
				nflags := xaO2VlinMergeExt(args, nth(2, ent), shad, mod, nil)
				return xaSbPut(hname, []any{1, 0, nflags}, tbl)
			}
		}
	}
}

// Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear vectors to
// flat-vector FBIP callees.
func xaO2VlinScanLoop(stk any, curfn any, mod any, tbl any) any {
	if (stk == nil) {
		return tbl
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, top)
		shad := nth(1, top)
		lshad := nth(2, top)
		if symbolp(expr) {
			nm := alStr(expr)
			if (xaSbHasP(nm, shad) == nil) {
				return xaO2VlinScanLoop(rem, curfn, mod, xaFpMarkEscape(nm, tbl))
			} else {
				return xaO2VlinScanLoop(rem, curfn, mod, tbl)
			}
		} else if (pairp(expr) == nil) {
			return xaO2VlinScanLoop(rem, curfn, mod, tbl)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2VlinScanLoop(xaO2RlinPush3(expr, shad, lshad, rem), curfn, mod, tbl)
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					return xaO2VlinScanLoop(rem, curfn, mod, tbl)
				case alSym("case"):
					return xaO2VlinScanLoop(
						alCons([]any{alHead(args), shad, lshad}, xaO2RlinPushCase3(alTail(args), shad, lshad, rem)),
						curfn,
						mod,
						tbl,
					)
				case alSym("let"):
					bnds := alHead(args)
					s1 := xaO2RlinPushRhss3(bnds, shad, lshad, rem)
					bnames := xaO2LetBndNames(bnds, nil)
					nshad := xaSymSetAddList(bnames, shad)
					nlshad := xaSymSetAddList(bnames, lshad)
					return xaO2VlinScanLoop(xaO2RlinPush3(alTail(args), nshad, nlshad, s1), curfn, mod, tbl)
				case alSym("let*"):
					res := xaO2RlinScanLetstar(alHead(args), shad, lshad, rem)
					return xaO2VlinScanLoop(
						xaO2RlinPush3(alTail(args), nth(0, res), nth(1, res), nth(2, res)),
						curfn,
						mod,
						tbl,
					)
				case alSym("mv-let"):
					s1 := alCons([]any{nth(1, args), shad, lshad}, rem)
					nshad := xaSymSetAddList(alHead(args), shad)
					nlshad := xaSymSetAddList(alHead(args), lshad)
					return xaO2VlinScanLoop(xaO2RlinPush3(alTail(alTail(args)), nshad, nlshad, s1), curfn, mod, tbl)
				case alSym("lambda"):
					nshad := xaSymSetAddList(alHead(args), shad)
					nlshad := xaSymSetAddList(alHead(args), lshad)
					return xaO2VlinScanLoop(xaO2RlinPush3(alTail(args), nshad, nlshad, rem), curfn, mod, tbl)
				case alSym("cond"):
					return xaO2VlinScanLoop(xaO2RlinPushCond3(args, shad, lshad, rem), curfn, mod, tbl)
				default:
					hn := alStr(hd)
					if ((alLen(hn) > 0) && (alAt(hn, 0) == 95)) {
						if alEqual(hn, "__xa_vec_lit") {
							return xaO2VlinScanLoop(rem, curfn, mod, tbl)
						} else if alEqual(hn, "__xa_setq") {
							return xaO2VlinScanLoop(alCons([]any{nth(1, args), shad, lshad}, rem), curfn, mod, tbl)
						} else {
							tbl2 := func() any { if (xaSbHasP(hn, shad) == nil) { return xaO2VlinRecordCall(hn, args, curfn, shad, lshad, mod, tbl) }; return tbl }()
							return xaO2VlinScanLoop(xaO2RlinPush3(args, shad, lshad, rem), curfn, mod, tbl2)
						}
					} else {
						tbl2 := func() any { if (xaSbHasP(hn, shad) == nil) { return xaO2VlinRecordCall(hn, args, curfn, shad, lshad, mod, tbl) }; return tbl }()
						return xaO2VlinScanLoop(xaO2RlinPush3(args, shad, lshad, rem), curfn, mod, tbl2)
					}
				}
			}
		}
	}
}

// Scans every function body in the module to validate callers of flat-vector FBIP candidates.
func xaO2VlinScanDefuns(names any, mod any, tbl any) any {
	if (names == nil) {
		return tbl
	} else {
		fn := alHead(names)
		frec := alTail(xaSbGet(fn, xaCmodXcmfuns(mod)))
		body := nth(3, frec)
		if (xaO2BodyMentionsTblLoop(body, tbl) == nil) {
			return xaO2VlinScanDefuns(alTail(names), mod, tbl)
		} else {
			shad0 := xaSymSetAddList(nth(2, frec), nil)
			stk0 := xaO2RlinPush3(body, shad0, nil, nil)
			tbl2 := xaO2VlinScanLoop(stk0, fn, mod, tbl)
			return xaO2VlinScanDefuns(alTail(names), mod, tbl2)
		}
	}
}

// Extracts the FBIP linear-spine (cons-list) ownership map from slot 0 of `lintbl`.
func xaLintblCons(ltbl any) any {
	if pairp(ltbl) {
		return alHead(ltbl)
	} else {
		return nil
	}
}

// Extracts the FBIP flat-vector ownership map from slot 1 of `lintbl`.
func xaLintblVec(ltbl any) any {
	if (pairp(ltbl) && pairp(alTail(ltbl))) {
		return alHead(alTail(ltbl))
	} else {
		return nil
	}
}

// Extracts the FBIP HAMT map ownership map from slot 2 of `lintbl`.
func xaLintblMap(ltbl any) any {
	if (pairp(ltbl) && pairp(alTail(ltbl)) && pairp(alTail(alTail(ltbl)))) {
		return alHead(alTail(alTail(ltbl)))
	} else {
		return nil
	}
}

// Extracts the FBIP in-place `reverse` ownership map (`rlin`) from slot 3 of `lintbl`.
func xaLintblRev(ltbl any) any {
	if (pairp(ltbl) &&
		pairp(alTail(ltbl)) &&
		pairp(alTail(alTail(ltbl))) &&
		pairp(alTail(alTail(alTail(ltbl))))) {
		return alHead(alTail(alTail(alTail(ltbl))))
	} else {
		return nil
	}
}

// Extracts the non-allocating function set (`noalloc`) from slot 4 of `lintbl`.
func xaLintblNoalloc(ltbl any) any {
	if (pairp(ltbl) &&
		pairp(alTail(ltbl)) &&
		pairp(alTail(alTail(ltbl))) &&
		pairp(alTail(alTail(alTail(ltbl)))) &&
		pairp(alTail(alTail(alTail(alTail(ltbl)))))) {
		return alHead(alTail(alTail(alTail(alTail(ltbl)))))
	} else {
		return nil
	}
}

// Extracts the total/trap-free pure function set (`totaltbl`) from slot 5 of `lintbl`.
func xaLintblTotal(lt any) any {
	return xaNthSafe(5, lt)
}

// Extracts the inter-procedural bounds-check-elimination table (`bcetbl`) from slot 6 of `lintbl`.
func xaLintblBce(lt any) any {
	return xaNthSafe(6, lt)
}

// Extracts proven linear-ownership parameter name lists for called, non-escaped functions (shared by `vlin`
// and `rlin`).
func xaO2VlinFinalize(names any, funs any, rawtbl any, out any) any {
	if (names == nil) {
		return out
	} else {
		fn := alHead(names)
		hit := xaSbGet(fn, rawtbl)
		if (hit == nil) {
			return xaO2VlinFinalize(alTail(names), funs, rawtbl, out)
		} else {
			ent := alTail(hit)
			if (alEqual(nth(0, ent), 1) && alEqual(nth(1, ent), 0)) {
				params := nth(2, alTail(xaSbGet(fn, funs)))
				pnames := xaO2LinCollectNames(params, nth(2, ent), nil)
				if (pnames == nil) {
					return xaO2VlinFinalize(alTail(names), funs, rawtbl, out)
				} else {
					return xaO2VlinFinalize(alTail(names), funs, rawtbl, xaSbPut(fn, pnames, out))
				}
			} else {
				return xaO2VlinFinalize(alTail(names), funs, rawtbl, out)
			}
		}
	}
}

// Verifies an external call-site argument allocates a fresh empty map (`make-map` or `map`).
func xaO2FreshMapP(expr any, shad any, mod any) any {
	uexpr := func() any {
		if (pairp(expr) &&
			symbolp(alHead(expr)) &&
			alEqual(alStr(alHead(expr)), "__xa_uniq") &&
			pairp(alTail(alTail(expr)))) {
			return nth(2, expr)
		} else {
			return expr
		}
	}()
	if ((pairp(uexpr) == nil) || (symbolp(alHead(uexpr)) == nil) || (!(alTail(uexpr) == nil))) {
		return nil
	} else {
		hn := alStr(alHead(uexpr))
		funs := xaCmodXcmfuns(mod)
		if ((!(xaSbHasP(hn, shad) == nil)) || (!(xaSbGet(hn, funs) == nil))) {
			return nil
		} else {
			return (alEqual(hn, "make-map") || alEqual(hn, "map"))
		}
	}
}

// Pushes a sequence onto the FBIP HAMT map linearity stack, forwarding `tail` only to the final expression.
func xaO2MlinPushSeq(xs any, tail any, active any, shad any, canread any, stk any) any {
	if (xs == nil) {
		return stk
	} else if (alTail(xs) == nil) {
		return alCons([]any{alHead(xs), tail, active, shad, canread}, stk)
	} else {
		return xaO2MlinPushSeq(
			alTail(xs),
			tail,
			active,
			shad,
			canread,
			alCons([]any{alHead(xs), nil, active, shad, canread}, stk),
		)
	}
}

// Pushes non-tail expressions onto the FBIP HAMT map linearity stack.
func xaO2MlinPushNontail(xs any, active any, shad any, canread any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaO2MlinPushNontail(
			alTail(xs),
			active,
			shad,
			canread,
			alCons([]any{alHead(xs), nil, active, shad, canread}, stk),
		)
	}
}

// Allows returning the active HAMT map at most once inside a tail `(values ...)` form without aliasing.
func xaO2MlinPushValues(args any, active any, shad any, stk any, seen any) any {
	if (args == nil) {
		return stk
	} else {
		a := alHead(args)
		if ((seen == nil) && alTruthy(xaO2IsVarP(a, active))) {
			return xaO2MlinPushValues(
				alTail(args),
				active,
				shad,
				alCons([]any{a, true, active, shad, true}, stk),
				true,
			)
		} else {
			return xaO2MlinPushValues(
				alTail(args),
				active,
				shad,
				alCons([]any{a, nil, active, shad, true}, stk),
				seen,
			)
		}
	}
}

// Pushes non-linear self-TCO arguments with `canread=nil` so the map cannot be read or leaked in sibling args.
func xaO2MlinPushOtherArgs(args any, idx any, k any, active any, shad any, stk any) any {
	if (args == nil) {
		return stk
	} else if alEqual(idx, k) {
		return xaO2MlinPushOtherArgs(alTail(args), (idx + 1), k, active, shad, stk)
	} else {
		return xaO2MlinPushOtherArgs(
			alTail(args),
			(idx + 1),
			k,
			active,
			shad,
			alCons([]any{alHead(args), nil, active, shad, nil}, stk),
		)
	}
}

// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP HAMT map linearity stack.
func xaO2MlinPushCond(cls any, tail any, active any, shad any, canread any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			s1 := func() any { if pairp(alTail(cl)) { return xaO2MlinPushSeq(alTail(cl), tail, active, shad, canread, stk) }; return stk }()
			return xaO2MlinPushCond(
				alTail(cls),
				tail,
				active,
				shad,
				canread,
				alCons([]any{alHead(cl), nil, active, shad, canread}, s1),
			)
		}
	}
}

// Validates and pushes `case` clause bodies onto the FBIP HAMT map linearity stack.
func xaO2MlinPushCase(cls any, tail any, active any, shad any, canread any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			return xaO2MlinPushCase(
				alTail(cls),
				tail,
				active,
				shad,
				canread,
				xaO2MlinPushSeq(alTail(cl), tail, active, shad, canread, stk),
			)
		}
	}
}

// Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP HAMT map parameter.
func xaO2MlinLetstarStep(bnds any, lbody any, tail any, active any, shad any, canread any, rem any) any {
	if (bnds == nil) {
		return alCons(true, xaO2MlinPushSeq(lbody, tail, active, shad, canread, rem))
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (symbolp(alHead(b0)) == nil) || (pairp(alTail(b0)) == nil)) {
			return nil
		} else {
			v0 := alStr(alHead(b0))
			nact := func() any { if (alTruthy(active) && alEqual(v0, active)) { return nil }; return active }()
			nshad := xaAvlPut(v0, true, shad)
			return xaO2MlinLetstarStep(
				alTail(bnds),
				lbody,
				tail,
				nact,
				nshad,
				canread,
				alCons([]any{nth(1, b0), nil, active, shad, canread}, rem),
			)
		}
	}
}

// Whitelist of non-escaping map reads (`map-len`, `len`, `map-get`, `get`, `map-has`, `has`) allowed when
// `canread` is true.
func xaO2MlinSafeReadPush(hn any, args any, active any, shad any, funs any, canread any, rem any) any {
	if ((canread == nil) || (!(xaSbHasP(hn, shad) == nil)) || (!(xaSbGet(hn, funs) == nil))) {
		return nil
	} else {
		argc := xaListLen(args)
		if alEqual(argc, 1) {
			if ((alEqual(hn, "map-len") || alEqual(hn, "len")) && alTruthy(xaO2IsVarP(alHead(args), active))) {
				return alCons(true, rem)
			} else {
				return nil
			}
		} else if (alEqual(argc, 2) &&
			(alEqual(hn, "map-get") || alEqual(hn, "get") || alEqual(hn, "map-has") || alEqual(hn, "has")) &&
			alTruthy(xaO2IsVarP(alHead(args), active))) {
			return alCons(true, alCons([]any{nth(1, args), nil, active, shad, nil}, rem))
		} else {
			return nil
		}
	}
}

// Recognizes pass-through (`0`) or in-place updatable (`1`: `map-put`/`put`) self-TCO arguments for HAMT map FBIP.
func xaO2MlinSelfArgK(ak any, active any, shad any, funs any) any {
	if alTruthy(xaO2IsVarP(ak, active)) {
		return alCons(0, nil)
	} else if ((pairp(ak) == nil) || (symbolp(alHead(ak)) == nil)) {
		return nil
	} else {
		op := alStr(alHead(ak))
		args := alTail(ak)
		if ((!(xaSbHasP(op, shad) == nil)) || (!(xaSbGet(op, funs) == nil))) {
			return nil
		} else if (!(alEqual(xaListLen(args), 3))) {
			return nil
		} else if ((alEqual(op, "map-put") || alEqual(op, "put")) && alTruthy(xaO2IsVarP(alHead(args), active))) {
			return alCons(1, []any{nth(1, args), nth(2, args)})
		} else {
			return nil
		}
	}
}

// Explicit-stack FBIP HAMT map linearity checker proving a map parameter never aliases and has an in-place
// `map-put` self-TCO.
func xaO2MlinLoop(stk any, fname any, arity any, k any, funs any, hasReuse any) any {
	if (stk == nil) {
		return hasReuse
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, it)
		tail := nth(1, it)
		active := nth(2, it)
		shad := nth(3, it)
		canread := nth(4, it)
		if symbolp(expr) {
			if (alTruthy(active) && alEqual(alStr(expr), active)) {
				if (alTruthy(tail) && alTruthy(canread)) {
					return xaO2MlinLoop(rem, fname, arity, k, funs, hasReuse)
				} else {
					return nil
				}
			} else {
				return xaO2MlinLoop(rem, fname, arity, k, funs, hasReuse)
			}
		} else if (pairp(expr) == nil) {
			return xaO2MlinLoop(rem, fname, arity, k, funs, hasReuse)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2MlinLoop(
					xaO2MlinPushNontail(expr, active, shad, canread, rem),
					fname,
					arity,
					k,
					funs,
					hasReuse,
				)
			} else {
				hn := alStr(hd)
				if (alTruthy(active) && alEqual(hn, active)) {
					return nil
				} else if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2MlinLoop(rem, fname, arity, k, funs, hasReuse)
				} else if alEqual(hn, "with-arena") {
					if (alTruthy(active) && alTruthy(xaExprsUseVarP(args, active))) {
						return nil
					} else {
						return xaO2MlinLoop(
							xaO2MlinPushNontail(args, nil, shad, canread, rem),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else if alEqual(hn, "__xa_uniq") {
					return xaO2MlinLoop(
						func() any { if pairp(alTail(args)) { return alCons([]any{nth(1, args), tail, active, shad, canread}, rem) }; return rem }(),
						fname,
						arity,
						k,
						funs,
						hasReuse,
					)
				} else if alEqual(hn, "if") {
					argc := xaListLen(args)
					if alEqual(argc, 2) {
						s1 := alCons([]any{nth(1, args), tail, active, shad, canread}, rem)
						return xaO2MlinLoop(
							alCons([]any{alHead(args), nil, active, shad, canread}, s1),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					} else if alEqual(argc, 3) {
						s1 := alCons([]any{nth(2, args), tail, active, shad, canread}, rem)
						s2 := alCons([]any{nth(1, args), tail, active, shad, canread}, s1)
						return xaO2MlinLoop(
							alCons([]any{alHead(args), nil, active, shad, canread}, s2),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					} else {
						return xaO2MlinLoop(
							xaO2MlinPushNontail(args, active, shad, canread, rem),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else if (alEqual(hn, "and") || alEqual(hn, "or") || alEqual(hn, "progn")) {
					return xaO2MlinLoop(
						xaO2MlinPushSeq(args, tail, active, shad, canread, rem),
						fname,
						arity,
						k,
						funs,
						hasReuse,
					)
				} else if alEqual(hn, "values") {
					if (alTruthy(tail) && alTruthy(active) && alTruthy(canread)) {
						return xaO2MlinLoop(xaO2MlinPushValues(args, active, shad, rem, nil), fname, arity, k, funs, hasReuse)
					} else {
						return xaO2MlinLoop(
							xaO2MlinPushNontail(args, active, shad, canread, rem),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else if alEqual(hn, "cond") {
					cr := xaO2MlinPushCond(args, tail, active, shad, canread, rem)
					if (cr == nil) {
						return nil
					} else {
						return xaO2MlinLoop(alTail(cr), fname, arity, k, funs, hasReuse)
					}
				} else if alEqual(hn, "case") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						cr := xaO2MlinPushCase(
							alTail(args),
							tail,
							active,
							shad,
							canread,
							alCons([]any{alHead(args), nil, active, shad, canread}, rem),
						)
						if (cr == nil) {
							return nil
						} else {
							return xaO2MlinLoop(alTail(cr), fname, arity, k, funs, hasReuse)
						}
					}
				} else if alEqual(hn, "let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(xaO2VlinLetBndsOkP(alHead(args)) == nil)) {
						return nil
					} else {
						bnds := alHead(args)
						nact := func() any { if (alTruthy(active) && alTruthy(xaEuvBndsHasP(bnds, active))) { return nil }; return active }()
						nshad := xaSymSetAddList(xaLetBindNames(bnds, nil), shad)
						s1 := xaO2MlinPushSeq(alTail(args), tail, nact, nshad, canread, rem)
						return xaO2MlinLoop(
							xaO2MlinPushNontail(xaO2CollectRhss(bnds, nil), active, shad, canread, s1),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else if alEqual(hn, "let*") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						lr := xaO2MlinLetstarStep(alHead(args), alTail(args), tail, active, shad, canread, rem)
						if (lr == nil) {
							return nil
						} else {
							return xaO2MlinLoop(alTail(lr), fname, arity, k, funs, hasReuse)
						}
					}
				} else if alEqual(hn, "mv-let") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
						return nil
					} else {
						nact := func() any { if (alTruthy(active) && alTruthy(xaEuvSymInListP(alHead(args), active))) { return nil }; return active }()
						nshad := xaSymSetAddList(alHead(args), shad)
						s1 := xaO2MlinPushSeq(alTail(alTail(args)), tail, nact, nshad, canread, rem)
						return xaO2MlinLoop(
							alCons([]any{nth(1, args), nil, active, shad, canread}, s1),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else if alEqual(hn, "lambda") {
					if ((pairp(args) == nil) ||
						(alTruthy(active) &&
							(!(alTruthy(xaEuvSymInListP(alHead(args), active)))) &&
							alTruthy(xaExprsUseVarP(alTail(args), active)))) {
						return nil
					} else {
						nshad := xaSymSetAddList(alHead(args), shad)
						return xaO2MlinLoop(
							xaO2MlinPushNontail(alTail(args), nil, nshad, canread, rem),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else if alEqual(hn, "__xa_setq") {
					if ((pairp(args) == nil) || (symbolp(alHead(args)) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else if (alTruthy(active) && alEqual(alStr(alHead(args)), active)) {
						return nil
					} else {
						return xaO2MlinLoop(
							alCons([]any{nth(1, args), nil, active, shad, canread}, rem),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				} else {
					sr := func() any { if alTruthy(active) { return xaO2MlinSafeReadPush(hn, args, active, shad, funs, canread, rem) }; return nil }()
					if ((sr == nil) == nil) {
						return xaO2MlinLoop(alTail(sr), fname, arity, k, funs, hasReuse)
					} else if (alEqual(hn, fname) && (xaSbHasP(hn, shad) == nil)) {
						if ((tail == nil) || (active == nil) || (canread == nil) || (!(alEqual(xaListLen(args), arity)))) {
							return nil
						} else {
							akres := xaO2MlinSelfArgK(nth(k, args), active, shad, funs)
							if (akres == nil) {
								return nil
							} else {
								kind := alHead(akres)
								nreuse := func() any { if alEqual(kind, 1) { return true }; return hasReuse }()
								s1 := xaO2MlinPushOtherArgs(args, 0, k, active, shad, rem)
								s2 := func() any { if alEqual(kind, 0) { return s1 }; return xaO2MlinPushNontail(alTail(akres), active, shad, nil, s1) }()
								return xaO2MlinLoop(s2, fname, arity, k, funs, nreuse)
							}
						}
					} else {
						return xaO2MlinLoop(
							xaO2MlinPushNontail(args, active, shad, canread, rem),
							fname,
							arity,
							k,
							funs,
							hasReuse,
						)
					}
				}
			}
		}
	}
}

// Verifies whether parameter `k` of a function satisfies FBIP HAMT map linear ownership across its body.
func xaO2CheckMlinBody(fname any, arity any, k any, pname any, params any, body any, funs any) any {
	shad0 := xaSymSetAddList(params, nil)
	return xaO2MlinLoop(xaO2MlinPushSeq(body, true, pname, shad0, true, nil), fname, arity, k, funs, nil)
}

// Computes initial per-parameter FBIP HAMT map candidate flags for unmutated, uncaptured parameters.
func xaO2MlinInitFlags(fname any, arity any, params any, idx any, allparams any, body any, mset any, cset any, has1 any, funs any, acc any) any {
	if (params == nil) {
		if alTruthy(has1) {
			return alCons(true, reverse(acc))
		} else {
			return nil
		}
	} else {
		pn := alStr(alHead(params))
		ok := alAnd(
			(xaSbHasP(pn, mset) == nil),
			func() any {
				return alAnd(
					(xaSbHasP(pn, cset) == nil),
					func() any {
						return xaO2CheckMlinBody(fname, arity, idx, pn, allparams, body, funs)
					},
				)
			},
		)
		flg := func() any { if alTruthy(ok) { return 1 }; return 0 }()
		nh := func() any { if alTruthy(ok) { return true }; return has1 }()
		return xaO2MlinInitFlags(
			fname,
			arity,
			alTail(params),
			(idx + 1),
			allparams,
			body,
			mset,
			cset,
			nh,
			funs,
			alCons(flg, acc),
		)
	}
}

// Intersects an external call site's fresh-map proofs against a callee's HAMT map FBIP parameter flags.
func xaO2MlinMergeExt(args any, flags any, shad any, mod any, acc any) any {
	if (flags == nil) {
		return reverse(acc)
	} else {
		flg := alHead(flags)
		if alEqual(flg, 0) {
			return xaO2MlinMergeExt(alTail(args), alTail(flags), shad, mod, alCons(0, acc))
		} else if alTruthy(xaO2FreshMapP(alHead(args), shad, mod)) {
			return xaO2MlinMergeExt(alTail(args), alTail(flags), shad, mod, alCons(1, acc))
		} else {
			return xaO2MlinMergeExt(alTail(args), alTail(flags), shad, mod, alCons(0, acc))
		}
	}
}

// Intersects self-call arguments against HAMT map FBIP flags, accepting fresh maps or unshadowed
// parameter pass-through/`map-put`/`put` updates.
func xaO2MlinMergeSelf(args any, params any, flags any, shad any, lshad any, mod any, acc any) any {
	if (flags == nil) {
		return reverse(acc)
	} else {
		flg := alHead(flags)
		a0 := alHead(args)
		pn := alStr(alHead(params))
		if alEqual(flg, 0) {
			return xaO2MlinMergeSelf(alTail(args), alTail(params), alTail(flags), shad, lshad, mod, alCons(0, acc))
		} else if (alTruthy(xaO2FreshMapP(a0, shad, mod)) ||
			((xaSbHasP(pn, lshad) == nil) && (!(xaO2MlinSelfArgK(a0, pn, shad, xaCmodXcmfuns(mod)) == nil)))) {
			return xaO2MlinMergeSelf(alTail(args), alTail(params), alTail(flags), shad, lshad, mod, alCons(1, acc))
		} else {
			return xaO2MlinMergeSelf(alTail(args), alTail(params), alTail(flags), shad, lshad, mod, alCons(0, acc))
		}
	}
}

// Records a direct call site against the HAMT map FBIP table, marking escape on arity mismatch and
// validating both external and self-calls.
func xaO2MlinRecordCall(hname any, args any, curfn any, shad any, lshad any, mod any, tbl any) any {
	hit := xaSbGet(hname, tbl)
	if (hit == nil) {
		return tbl
	} else {
		ent := alTail(hit)
		if alEqual(nth(1, ent), 1) {
			return tbl
		} else {
			frec := alTail(xaSbGet(hname, xaCmodXcmfuns(mod)))
			if (!(alEqual(xaListLen(args), nth(1, frec)))) {
				return xaFpMarkEscape(hname, tbl)
			} else if alEqual(hname, curfn) {
				nflags := xaO2MlinMergeSelf(args, nth(2, frec), nth(2, ent), shad, lshad, mod, nil)
				return xaSbPut(hname, []any{nth(0, ent), 0, nflags}, tbl)
			} else {
				nflags := xaO2MlinMergeExt(args, nth(2, ent), shad, mod, nil)
				return xaSbPut(hname, []any{1, 0, nflags}, tbl)
			}
		}
	}
}

// Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear maps to HAMT map FBIP callees.
func xaO2MlinScanLoop(stk any, curfn any, mod any, tbl any) any {
	if (stk == nil) {
		return tbl
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, top)
		shad := nth(1, top)
		lshad := nth(2, top)
		if symbolp(expr) {
			nm := alStr(expr)
			if (xaSbHasP(nm, shad) == nil) {
				return xaO2MlinScanLoop(rem, curfn, mod, xaFpMarkEscape(nm, tbl))
			} else {
				return xaO2MlinScanLoop(rem, curfn, mod, tbl)
			}
		} else if (pairp(expr) == nil) {
			return xaO2MlinScanLoop(rem, curfn, mod, tbl)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2MlinScanLoop(xaO2RlinPush3(expr, shad, lshad, rem), curfn, mod, tbl)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2MlinScanLoop(rem, curfn, mod, tbl)
				} else if alEqual(hn, "case") {
					return xaO2MlinScanLoop(
						alCons([]any{alHead(args), shad, lshad}, xaO2RlinPushCase3(alTail(args), shad, lshad, rem)),
						curfn,
						mod,
						tbl,
					)
				} else if alEqual(hn, "let") {
					bnds := alHead(args)
					s1 := xaO2RlinPushRhss3(bnds, shad, lshad, rem)
					bnames := xaO2LetBndNames(bnds, nil)
					nshad := xaSymSetAddList(bnames, shad)
					nlshad := xaSymSetAddList(bnames, lshad)
					return xaO2MlinScanLoop(xaO2RlinPush3(alTail(args), nshad, nlshad, s1), curfn, mod, tbl)
				} else if alEqual(hn, "let*") {
					res := xaO2RlinScanLetstar(alHead(args), shad, lshad, rem)
					return xaO2MlinScanLoop(
						xaO2RlinPush3(alTail(args), nth(0, res), nth(1, res), nth(2, res)),
						curfn,
						mod,
						tbl,
					)
				} else if alEqual(hn, "mv-let") {
					s1 := alCons([]any{nth(1, args), shad, lshad}, rem)
					nshad := xaSymSetAddList(alHead(args), shad)
					nlshad := xaSymSetAddList(alHead(args), lshad)
					return xaO2MlinScanLoop(xaO2RlinPush3(alTail(alTail(args)), nshad, nlshad, s1), curfn, mod, tbl)
				} else if alEqual(hn, "lambda") {
					nshad := xaSymSetAddList(alHead(args), shad)
					nlshad := xaSymSetAddList(alHead(args), lshad)
					return xaO2MlinScanLoop(xaO2RlinPush3(alTail(args), nshad, nlshad, rem), curfn, mod, tbl)
				} else if alEqual(hn, "cond") {
					return xaO2MlinScanLoop(xaO2RlinPushCond3(args, shad, lshad, rem), curfn, mod, tbl)
				} else if alEqual(hn, "__xa_setq") {
					return xaO2MlinScanLoop(alCons([]any{nth(1, args), shad, lshad}, rem), curfn, mod, tbl)
				} else {
					tbl2 := func() any { if (xaSbHasP(hn, shad) == nil) { return xaO2MlinRecordCall(hn, args, curfn, shad, lshad, mod, tbl) }; return tbl }()
					return xaO2MlinScanLoop(xaO2RlinPush3(args, shad, lshad, rem), curfn, mod, tbl2)
				}
			}
		}
	}
}

// Scans every function body in the module to validate callers of HAMT map FBIP candidates.
func xaO2MlinScanDefuns(names any, mod any, tbl any) any {
	if (names == nil) {
		return tbl
	} else {
		fn := alHead(names)
		frec := alTail(xaSbGet(fn, xaCmodXcmfuns(mod)))
		body := nth(3, frec)
		if (xaO2BodyMentionsTblLoop(body, tbl) == nil) {
			return xaO2MlinScanDefuns(alTail(names), mod, tbl)
		} else {
			shad0 := xaSymSetAddList(nth(2, frec), nil)
			stk0 := xaO2RlinPush3(body, shad0, nil, nil)
			tbl2 := xaO2MlinScanLoop(stk0, fn, mod, tbl)
			return xaO2MlinScanDefuns(alTail(names), mod, tbl2)
		}
	}
}

// Extracts proven HAMT map linear-ownership parameter lists for called, non-escaped functions.
func xaO2MlinFinalize(names any, funs any, rawtbl any, out any) any {
	if (names == nil) {
		return out
	} else {
		fn := alHead(names)
		hit := xaSbGet(fn, rawtbl)
		if (hit == nil) {
			return xaO2MlinFinalize(alTail(names), funs, rawtbl, out)
		} else {
			ent := alTail(hit)
			if (alEqual(nth(0, ent), 1) && alEqual(nth(1, ent), 0)) {
				params := nth(2, alTail(xaSbGet(fn, funs)))
				pnames := xaO2LinCollectNames(params, nth(2, ent), nil)
				if (pnames == nil) {
					return xaO2MlinFinalize(alTail(names), funs, rawtbl, out)
				} else {
					return xaO2MlinFinalize(alTail(names), funs, rawtbl, xaSbPut(fn, pnames, out))
				}
			} else {
				return xaO2MlinFinalize(alTail(names), funs, rawtbl, out)
			}
		}
	}
}

// Disables FBIP in-place `reverse` analysis module-wide if any user function shadows `cons`, `reverse`,
// `null`, `pairp`, `list`, or `values`.
func xaO2RlinOpsShadowedP(funs any) any {
	return ((!(xaSbGet("cons", funs) == nil)) ||
		(!(xaSbGet("reverse", funs) == nil)) ||
		(!(xaSbGet("null", funs) == nil)) ||
		(!(xaSbGet("pairp", funs) == nil)) ||
		(!(xaSbGet("list", funs) == nil)) ||
		(!(xaSbGet("values", funs) == nil)))
}

// Pushes a sequence onto the FBIP `rlin` stack, passing `tail` only to the last expression.
func xaO2RlinPushSeq(xs any, tail any, active any, shad any, stk any) any {
	if (xs == nil) {
		return stk
	} else if (alTail(xs) == nil) {
		return alCons([]any{alHead(xs), tail, active, shad}, stk)
	} else {
		return xaO2RlinPushSeq(
			alTail(xs),
			tail,
			active,
			shad,
			alCons([]any{alHead(xs), nil, active, shad}, stk),
		)
	}
}

// Pushes non-tail expressions onto the FBIP `rlin` stack.
func xaO2RlinPushNontail(xs any, active any, shad any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaO2RlinPushNontail(alTail(xs), active, shad, alCons([]any{alHead(xs), nil, active, shad}, stk))
	}
}

// Collects all arguments of a self-TCO call except the accumulator at parameter index `k`.
func xaO2RlinOtherArgs(args any, idx any, k any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else if alEqual(idx, k) {
		return xaO2RlinOtherArgs(alTail(args), (idx + 1), k, acc)
	} else {
		return xaO2RlinOtherArgs(alTail(args), (idx + 1), k, alCons(alHead(args), acc))
	}
}

// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP `rlin` stack.
func xaO2RlinPushCond(cls any, tail any, active any, shad any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			s1 := func() any { if pairp(alTail(cl)) { return xaO2RlinPushSeq(alTail(cl), tail, active, shad, stk) }; return stk }()
			return xaO2RlinPushCond(
				alTail(cls),
				tail,
				active,
				shad,
				alCons([]any{alHead(cl), nil, active, shad}, s1),
			)
		}
	}
}

// Validates and pushes `case` clause bodies onto the FBIP `rlin` stack.
func xaO2RlinPushCase(cls any, tail any, active any, shad any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			return xaO2RlinPushCase(
				alTail(cls),
				tail,
				active,
				shad,
				xaO2RlinPushSeq(alTail(cl), tail, active, shad, stk),
			)
		}
	}
}

// Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP `rlin` accumulator.
func xaO2RlinLetstarStep(bnds any, lbody any, tail any, active any, shad any, rem any) any {
	if (bnds == nil) {
		return alCons(true, xaO2RlinPushSeq(lbody, tail, active, shad, rem))
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (symbolp(alHead(b0)) == nil) || (pairp(alTail(b0)) == nil)) {
			return nil
		} else {
			v0 := alStr(alHead(b0))
			nact := func() any { if (alTruthy(active) && alEqual(v0, active)) { return nil }; return active }()
			nshad := xaAvlPut(v0, true, shad)
			return xaO2RlinLetstarStep(
				alTail(bnds),
				lbody,
				tail,
				nact,
				nshad,
				alCons([]any{nth(1, b0), nil, active, shad}, rem),
			)
		}
	}
}

// Recognizes `(cons elem active)` accumulator extension in a self-TCO call.
func xaO2RlinConsOfP(expr any, active any, shad any) any {
	return alAnd(
		pairp(expr),
		func() any {
			return alAnd(
				symbolp(alHead(expr)),
				func() any {
					return alAnd(
						alEqual(alStr(alHead(expr)), "cons"),
						func() any {
							return alAnd(
								(xaSbHasP("cons", shad) == nil),
								func() any {
									return alAnd(
										alEqual(xaListLen(alTail(expr)), 2),
										func() any {
											return xaO2IsVarP(nth(2, expr), active)
										},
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

// Recognizes `(reverse active)` in tail position for in-place destructive list reversal.
func xaO2RlinRevOfP(expr any, active any, shad any) any {
	return alAnd(
		pairp(expr),
		func() any {
			return alAnd(
				symbolp(alHead(expr)),
				func() any {
					return alAnd(
						alEqual(alStr(alHead(expr)), "reverse"),
						func() any {
							return alAnd(
								(xaSbHasP("reverse", shad) == nil),
								func() any {
									return alAnd(
										alEqual(xaListLen(alTail(expr)), 1),
										func() any {
											return xaO2IsVarP(nth(1, expr), active)
										},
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

// Splits a tail `(values ...)` arg list to verify `(reverse active)` occurs at most once alongside
// non-aliasing siblings.
func xaO2RlinValuesSplit(args any, active any, shad any, revseen any, others any) any {
	if (args == nil) {
		return alCons(revseen, reverse(others))
	} else {
		a := alHead(args)
		if ((revseen == nil) && alTruthy(xaO2RlinRevOfP(a, active, shad))) {
			return xaO2RlinValuesSplit(alTail(args), active, shad, true, others)
		} else {
			return xaO2RlinValuesSplit(alTail(args), active, shad, revseen, alCons(a, others))
		}
	}
}

// Whitelist of non-escaping predicates (`null`, `pairp`) permitted on an active `rlin` accumulator.
func xaO2RlinSafePredP(hn any, args any, active any, shad any) any {
	return alAnd(
		(xaSbHasP(hn, shad) == nil),
		func() any {
			return alAnd(
				alEqual(xaListLen(args), 1),
				func() any {
					return alAnd(
						(alEqual(hn, "null") || alEqual(hn, "pairp")),
						func() any {
							return xaO2IsVarP(alHead(args), active)
						},
					)
				},
			)
		},
	)
}

// Explicit-stack FBIP `rlin` verifier proving an accumulator is only extended via `cons`, never escapes,
// and ends in tail `reverse`.
func xaO2RlinLoop(stk any, fname any, arity any, k any, hasRev any) any {
	if (stk == nil) {
		return hasRev
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, it)
		tail := nth(1, it)
		active := nth(2, it)
		shad := nth(3, it)
		if (active == nil) {
			return xaO2RlinLoop(rem, fname, arity, k, hasRev)
		} else if symbolp(expr) {
			if alEqual(alStr(expr), active) {
				return nil
			} else {
				return xaO2RlinLoop(rem, fname, arity, k, hasRev)
			}
		} else if (pairp(expr) == nil) {
			return xaO2RlinLoop(rem, fname, arity, k, hasRev)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2RlinLoop(xaO2RlinPushNontail(expr, active, shad, rem), fname, arity, k, hasRev)
			} else {
				hn := alStr(hd)
				if alEqual(hn, active) {
					return nil
				} else if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2RlinLoop(rem, fname, arity, k, hasRev)
				} else if alEqual(hn, "with-arena") {
					if alTruthy(xaExprsUseVarP(args, active)) {
						return nil
					} else {
						return xaO2RlinLoop(rem, fname, arity, k, hasRev)
					}
				} else if alEqual(hn, "__xa_uniq") {
					return xaO2RlinLoop(
						func() any { if pairp(alTail(args)) { return alCons([]any{nth(1, args), tail, active, shad}, rem) }; return rem }(),
						fname,
						arity,
						k,
						hasRev,
					)
				} else if alEqual(hn, "if") {
					argc := xaListLen(args)
					if alEqual(argc, 2) {
						s1 := alCons([]any{nth(1, args), tail, active, shad}, rem)
						return xaO2RlinLoop(alCons([]any{alHead(args), nil, active, shad}, s1), fname, arity, k, hasRev)
					} else if alEqual(argc, 3) {
						s1 := alCons([]any{nth(2, args), tail, active, shad}, rem)
						s2 := alCons([]any{nth(1, args), tail, active, shad}, s1)
						return xaO2RlinLoop(alCons([]any{alHead(args), nil, active, shad}, s2), fname, arity, k, hasRev)
					} else {
						return nil
					}
				} else if alEqual(hn, "progn") {
					return xaO2RlinLoop(xaO2RlinPushSeq(args, tail, active, shad, rem), fname, arity, k, hasRev)
				} else if alEqual(hn, "cond") {
					cr := xaO2RlinPushCond(args, tail, active, shad, rem)
					if (cr == nil) {
						return nil
					} else {
						return xaO2RlinLoop(alTail(cr), fname, arity, k, hasRev)
					}
				} else if alEqual(hn, "case") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						cr := xaO2RlinPushCase(
							alTail(args),
							tail,
							active,
							shad,
							alCons([]any{alHead(args), nil, active, shad}, rem),
						)
						if (cr == nil) {
							return nil
						} else {
							return xaO2RlinLoop(alTail(cr), fname, arity, k, hasRev)
						}
					}
				} else if alEqual(hn, "let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(xaO2VlinLetBndsOkP(alHead(args)) == nil)) {
						return nil
					} else {
						bnds := alHead(args)
						bnames := xaO2LetBndNames(bnds, nil)
						nact := func() any { if alTruthy(xaEuvSymInListP(bnames, active)) { return nil }; return active }()
						nshad := xaSymSetAddList(bnames, shad)
						s1 := xaO2RlinPushSeq(alTail(args), tail, nact, nshad, rem)
						return xaO2RlinLoop(
							xaO2RlinPushNontail(xaO2CollectRhss(bnds, nil), active, shad, s1),
							fname,
							arity,
							k,
							hasRev,
						)
					}
				} else if alEqual(hn, "let*") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						lr := xaO2RlinLetstarStep(alHead(args), alTail(args), tail, active, shad, rem)
						if (lr == nil) {
							return nil
						} else {
							return xaO2RlinLoop(alTail(lr), fname, arity, k, hasRev)
						}
					}
				} else if alEqual(hn, "mv-let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(pairp(alTail(alTail(args))) == nil) ||
						(xaO2ScAllSymsP(alHead(args)) == nil)) {
						return nil
					} else {
						vars := alHead(args)
						nact := func() any { if alTruthy(xaEuvSymInListP(vars, active)) { return nil }; return active }()
						nshad := xaSymSetAddList(vars, shad)
						s1 := xaO2RlinPushSeq(alTail(alTail(args)), tail, nact, nshad, rem)
						return xaO2RlinLoop(alCons([]any{nth(1, args), nil, active, shad}, s1), fname, arity, k, hasRev)
					}
				} else if alEqual(hn, "lambda") {
					if ((pairp(args) == nil) || (xaO2ScAllSymsP(alHead(args)) == nil)) {
						return nil
					} else if ((!(alTruthy(xaEuvSymInListP(alHead(args), active)))) &&
						alTruthy(xaExprsUseVarP(alTail(args), active))) {
						return nil
					} else {
						return xaO2RlinLoop(rem, fname, arity, k, hasRev)
					}
				} else if alEqual(hn, "__xa_setq") {
					if ((pairp(args) == nil) || (symbolp(alHead(args)) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else if alEqual(alStr(alHead(args)), active) {
						return nil
					} else {
						return xaO2RlinLoop(alCons([]any{nth(1, args), nil, active, shad}, rem), fname, arity, k, hasRev)
					}
				} else if alEqual(hn, "__xa_while") {
					if alTruthy(xaExprsUseVarP(args, active)) {
						return nil
					} else {
						return xaO2RlinLoop(rem, fname, arity, k, hasRev)
					}
				} else if alTruthy(xaO2RlinSafePredP(hn, args, active, shad)) {
					return xaO2RlinLoop(rem, fname, arity, k, hasRev)
				} else if alTruthy(xaO2RlinRevOfP(expr, active, shad)) {
					if (tail == nil) {
						return nil
					} else {
						return xaO2RlinLoop(rem, fname, arity, k, true)
					}
				} else if (alEqual(hn, "values") && alTruthy(tail) && (xaSbHasP("values", shad) == nil)) {
					vr := xaO2RlinValuesSplit(args, active, shad, nil, nil)
					if alTruthy(alHead(vr)) {
						if alTruthy(xaExprsUseVarP(alTail(vr), active)) {
							return nil
						} else {
							return xaO2RlinLoop(xaO2RlinPushNontail(alTail(vr), active, shad, rem), fname, arity, k, true)
						}
					} else {
						return xaO2RlinLoop(xaO2RlinPushNontail(args, active, shad, rem), fname, arity, k, hasRev)
					}
				} else if (alEqual(hn, fname) && (xaSbHasP(hn, shad) == nil)) {
					if ((tail == nil) || (!(alEqual(xaListLen(args), arity)))) {
						return nil
					} else {
						ak := nth(k, args)
						others := xaO2RlinOtherArgs(args, 0, k, nil)
						if alTruthy(xaO2IsVarP(ak, active)) {
							if alTruthy(xaExprsUseVarP(others, active)) {
								return nil
							} else {
								return xaO2RlinLoop(xaO2RlinPushNontail(others, active, shad, rem), fname, arity, k, hasRev)
							}
						} else if alTruthy(xaO2RlinConsOfP(ak, active, shad)) {
							e := nth(1, ak)
							if (alTruthy(xaExprsUseVarP([]any{e}, active)) || alTruthy(xaExprsUseVarP(others, active))) {
								return nil
							} else {
								return xaO2RlinLoop(xaO2RlinPushNontail(alCons(e, others), active, shad, rem), fname, arity, k, hasRev)
							}
						} else {
							return nil
						}
					}
				} else {
					return xaO2RlinLoop(xaO2RlinPushNontail(args, active, shad, rem), fname, arity, k, hasRev)
				}
			}
		}
	}
}

// Verifies whether parameter `k` qualifies for FBIP in-place `reverse` across its function body.
func xaO2CheckRlinBody(fname any, arity any, k any, pname any, params any, body any) any {
	shad0 := xaSymSetAddList(params, nil)
	return xaO2RlinLoop(xaO2RlinPushSeq(body, true, pname, shad0, nil), fname, arity, k, nil)
}

// Counts occurrences of a parameter name to reject duplicate parameter names in `rlin` candidates.
func xaO2RlinCountSym(pn any, params any, cnt any) any {
	if (params == nil) {
		return cnt
	} else if alEqual(alStr(alHead(params)), pn) {
		return xaO2RlinCountSym(pn, alTail(params), (cnt + 1))
	} else {
		return xaO2RlinCountSym(pn, alTail(params), cnt)
	}
}

// Computes initial per-parameter `rlin` candidate flags for unique, unmutated, uncaptured parameters.
func xaO2RlinInitFlags(fname any, arity any, params any, idx any, allparams any, body any, mset any, cset any, has1 any, acc any) any {
	if (params == nil) {
		if alTruthy(has1) {
			return alCons(true, reverse(acc))
		} else {
			return nil
		}
	} else {
		pn := alStr(alHead(params))
		ok := alAnd(
			(!(alEqual(pn, "nil"))),
			func() any {
				return alAnd(
					(!(alEqual(pn, "t"))),
					func() any {
						return alAnd(
							(xaSbHasP(pn, mset) == nil),
							func() any {
								return alAnd(
									(xaSbHasP(pn, cset) == nil),
									func() any {
										return alAnd(
											alEqual(xaO2RlinCountSym(pn, allparams, 0), 1),
											func() any {
												return xaO2CheckRlinBody(fname, arity, idx, pn, allparams, body)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
		flg := func() any { if alTruthy(ok) { return 1 }; return 0 }()
		nh := func() any { if alTruthy(ok) { return true }; return has1 }()
		return xaO2RlinInitFlags(
			fname,
			arity,
			alTail(params),
			(idx + 1),
			allparams,
			body,
			mset,
			cset,
			nh,
			alCons(flg, acc),
		)
	}
}

// Pushes expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
func xaO2RlinPush3(xs any, shad any, lshad any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaO2RlinPush3(alTail(xs), shad, lshad, alCons([]any{alHead(xs), shad, lshad}, stk))
	}
}

// Pushes `let` initializer RHSs paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
func xaO2RlinPushRhss3(bnds any, shad any, lshad any, stk any) any {
	if (bnds == nil) {
		return stk
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			return xaO2RlinPushRhss3(alTail(bnds), shad, lshad, alCons([]any{nth(1, b), shad, lshad}, stk))
		} else {
			return xaO2RlinPushRhss3(alTail(bnds), shad, lshad, stk)
		}
	}
}

// Pushes all `cond` clause expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
func xaO2RlinPushCond3(cls any, shad any, lshad any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaO2RlinPushCond3(alTail(cls), shad, lshad, xaO2RlinPush3(cl, shad, lshad, stk))
		} else {
			return xaO2RlinPushCond3(alTail(cls), shad, lshad, stk)
		}
	}
}

// Pushes all `case` clause bodies paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
func xaO2RlinPushCase3(cls any, shad any, lshad any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaO2RlinPushCase3(alTail(cls), shad, lshad, xaO2RlinPush3(alTail(cl), shad, lshad, stk))
		} else {
			return xaO2RlinPushCase3(alTail(cls), shad, lshad, stk)
		}
	}
}

// Queues `let*` RHSs while extending both `shad` and local-shadow `lshad` for `rlin` call-site scanning.
func xaO2RlinScanLetstar(bnds any, shad any, lshad any, stk any) any {
	if (bnds == nil) {
		return []any{shad, lshad, stk}
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (pairp(alTail(b)) == nil)) {
			return xaO2RlinScanLetstar(alTail(bnds), shad, lshad, stk)
		} else {
			s1 := alCons([]any{nth(1, b), shad, lshad}, stk)
			vn := alStr(xaMacBndVar(b))
			return xaO2RlinScanLetstar(alTail(bnds), xaAvlPut(vn, true, shad), xaAvlPut(vn, true, lshad), s1)
		}
	}
}

// Tests whether a self-call passes accumulator `pn` directly or via `(cons _ pn)`.
func xaO2RlinSelfPassP(arg any, pn any, shad any) any {
	return alOr(xaO2IsVarP(arg, pn), func() any { return xaO2RlinConsOfP(arg, pn, shad) })
}

// Intersects self-call arguments against `rlin` flags, accepting fresh spines or unshadowed `pn`/`(cons _
// pn)` pass-through.
func xaO2RlinMergeSelf(args any, params any, flags any, shad any, lshad any, mod any, acc any) any {
	if (flags == nil) {
		return reverse(acc)
	} else {
		flg := alHead(flags)
		a0 := alHead(args)
		pn := alStr(alHead(params))
		if alEqual(flg, 0) {
			return xaO2RlinMergeSelf(alTail(args), alTail(params), alTail(flags), shad, lshad, mod, alCons(0, acc))
		} else if (alTruthy(xaO2FreshSpineP(a0, shad, mod)) ||
			((xaSbHasP(pn, lshad) == nil) && alTruthy(xaO2RlinSelfPassP(a0, pn, shad)))) {
			return xaO2RlinMergeSelf(alTail(args), alTail(params), alTail(flags), shad, lshad, mod, alCons(1, acc))
		} else {
			return xaO2RlinMergeSelf(alTail(args), alTail(params), alTail(flags), shad, lshad, mod, alCons(0, acc))
		}
	}
}

// Records a direct call site against the `rlin` table, verifying fresh spines on external calls and
// pass-through on self-calls.
func xaO2RlinRecordCall(hname any, args any, curfn any, shad any, lshad any, mod any, tbl any) any {
	hit := xaSbGet(hname, tbl)
	if (hit == nil) {
		return tbl
	} else {
		ent := alTail(hit)
		if alEqual(nth(1, ent), 1) {
			return tbl
		} else {
			frec := alTail(xaSbGet(hname, xaCmodXcmfuns(mod)))
			if (!(alEqual(xaListLen(args), nth(1, frec)))) {
				return xaFpMarkEscape(hname, tbl)
			} else if alEqual(hname, curfn) {
				nflags := xaO2RlinMergeSelf(args, nth(2, frec), nth(2, ent), shad, lshad, mod, nil)
				return xaSbPut(hname, []any{nth(0, ent), 0, nflags}, tbl)
			} else {
				nflags := xaO2LinMergeExt(args, nth(2, ent), shad, mod, nil)
				return xaSbPut(hname, []any{1, 0, nflags}, tbl)
			}
		}
	}
}

// Explicit-stack call-site and escape scanner verifying all callers supply freshly owned spines to `rlin` callees.
func xaO2RlinScanLoop(stk any, curfn any, mod any, tbl any) any {
	if (stk == nil) {
		return tbl
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, top)
		shad := nth(1, top)
		lshad := nth(2, top)
		if symbolp(expr) {
			nm := alStr(expr)
			if (xaSbHasP(nm, shad) == nil) {
				return xaO2RlinScanLoop(rem, curfn, mod, xaFpMarkEscape(nm, tbl))
			} else {
				return xaO2RlinScanLoop(rem, curfn, mod, tbl)
			}
		} else if (pairp(expr) == nil) {
			return xaO2RlinScanLoop(rem, curfn, mod, tbl)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2RlinScanLoop(xaO2RlinPush3(expr, shad, lshad, rem), curfn, mod, tbl)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2RlinScanLoop(rem, curfn, mod, tbl)
				} else if alEqual(hn, "case") {
					return xaO2RlinScanLoop(
						alCons([]any{alHead(args), shad, lshad}, xaO2RlinPushCase3(alTail(args), shad, lshad, rem)),
						curfn,
						mod,
						tbl,
					)
				} else if alEqual(hn, "let") {
					bnds := alHead(args)
					s1 := xaO2RlinPushRhss3(bnds, shad, lshad, rem)
					bnames := xaO2LetBndNames(bnds, nil)
					nshad := xaSymSetAddList(bnames, shad)
					nlshad := xaSymSetAddList(bnames, lshad)
					return xaO2RlinScanLoop(xaO2RlinPush3(alTail(args), nshad, nlshad, s1), curfn, mod, tbl)
				} else if alEqual(hn, "let*") {
					res := xaO2RlinScanLetstar(alHead(args), shad, lshad, rem)
					return xaO2RlinScanLoop(
						xaO2RlinPush3(alTail(args), nth(0, res), nth(1, res), nth(2, res)),
						curfn,
						mod,
						tbl,
					)
				} else if alEqual(hn, "mv-let") {
					s1 := alCons([]any{nth(1, args), shad, lshad}, rem)
					nshad := xaSymSetAddList(alHead(args), shad)
					nlshad := xaSymSetAddList(alHead(args), lshad)
					return xaO2RlinScanLoop(xaO2RlinPush3(alTail(alTail(args)), nshad, nlshad, s1), curfn, mod, tbl)
				} else if alEqual(hn, "lambda") {
					nshad := xaSymSetAddList(alHead(args), shad)
					nlshad := xaSymSetAddList(alHead(args), lshad)
					return xaO2RlinScanLoop(xaO2RlinPush3(alTail(args), nshad, nlshad, rem), curfn, mod, tbl)
				} else if alEqual(hn, "cond") {
					return xaO2RlinScanLoop(xaO2RlinPushCond3(args, shad, lshad, rem), curfn, mod, tbl)
				} else if alEqual(hn, "__xa_setq") {
					return xaO2RlinScanLoop(alCons([]any{nth(1, args), shad, lshad}, rem), curfn, mod, tbl)
				} else {
					tbl2 := func() any { if (xaSbHasP(hn, shad) == nil) { return xaO2RlinRecordCall(hn, args, curfn, shad, lshad, mod, tbl) }; return tbl }()
					return xaO2RlinScanLoop(xaO2RlinPush3(args, shad, lshad, rem), curfn, mod, tbl2)
				}
			}
		}
	}
}

// Scans every function body in the module to validate callers of FBIP `rlin` candidates.
func xaO2RlinScanDefuns(names any, mod any, tbl any) any {
	if (names == nil) {
		return tbl
	} else {
		fn := alHead(names)
		frec := alTail(xaSbGet(fn, xaCmodXcmfuns(mod)))
		body := nth(3, frec)
		if (xaO2BodyMentionsTblLoop(body, tbl) == nil) {
			return xaO2RlinScanDefuns(alTail(names), mod, tbl)
		} else {
			shad0 := xaSymSetAddList(nth(2, frec), nil)
			stk0 := xaO2RlinPush3(body, shad0, nil, nil)
			tbl2 := xaO2RlinScanLoop(stk0, fn, mod, tbl)
			return xaO2RlinScanDefuns(alTail(names), mod, tbl2)
		}
	}
}

// Explicit-stack scan checking whether an AST constructs any unboxed `__xa_raw_f64_struct` or `__xa_raw_i64_struct`.
func xaO2HasRawStructLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			nm := alStr(e)
			if (alEqual(nm, "__xa_raw_f64_struct") || alEqual(nm, "__xa_raw_i64_struct")) {
				return true
			} else {
				return xaO2HasRawStructLoop(rem)
			}
		} else if pairp(e) {
			if (symbolp(alHead(e)) &&
				(alEqual(alStr(alHead(e)), "quote") || alEqual(alStr(alHead(e)), "__xa_vec_lit"))) {
				return xaO2HasRawStructLoop(rem)
			} else {
				return xaO2HasRawStructLoop(alCons(alHead(e), alCons(alTail(e), rem)))
			}
		} else {
			return xaO2HasRawStructLoop(rem)
		}
	}
}

// Scans all module functions to detect whether any raw unboxed struct is constructed.
func xaO2HasRawStructDefuns(names any, funs any) any {
	if (names == nil) {
		return nil
	} else {
		frec := alTail(xaSbGet(alHead(names), funs))
		if alTruthy(xaO2HasRawStructLoop(nth(3, frec))) {
			return true
		} else {
			return xaO2HasRawStructDefuns(alTail(names), funs)
		}
	}
}

// Reports whether the module (or separate `.xao` build) may hold raw unboxed structs, guarding generic
// `vec-ref` assumptions.
func xaO2ModHasRawStructP(mod any) any {
	return alOr(
		(alLen(xaCmodXcmobjpfx(mod)) > 0),
		func() any {
			return alOr(
				xaO2HasRawStructDefuns(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod)),
				func() any {
					return xaO2HasRawStructLoop(xaCmodXcmtops(mod))
				},
			)
		},
	)
}

// Unary builtins guaranteed never to allocate heap memory or trigger GC.
func xaO2NoallocBuiltin1P(hn any) any {
	return xaStrIn(
		hn,
		"car",
		"cdr",
		"cadr",
		"cddr",
		"caar",
		"cdar",
		"null",
		"not",
		"pairp",
		"symbolp",
		"stringp",
		"numberp",
		"vecp",
		"__xa_plain_vec_p",
		"mapp",
		"slicep",
		"pidp",
		"f64p",
		"i64-vecp",
		"f64-vecp",
		"f32-vecp",
		"i32-vecp",
		"u8-vecp",
		"functionp",
		"futurep",
		"fx-",
		"string-length",
		"vec-len",
		"map-len",
		"slice-len",
		"i64-vec-len",
		"f64-vec-len",
		"f32-vec-len",
		"i32-vec-len",
		"u8-vec-len",
		"u8-vec-sum",
		"len",
		"length",
		"char-code",
	)
}

// Binary builtins guaranteed never to allocate heap memory (limiting `vec-ref` to slot 0 tag reads where
// boxing cannot occur).
func xaO2NoallocBuiltin2P(hn any, args any, hasraw any) any {
	if alEqual(hn, "vec-ref") {
		return alEqual(nth(1, args), 0)
	} else {
		return xaStrIn(
			hn,
			"eq",
			"fx+",
			"fx-",
			"fx*",
			"fx/",
			"fxmod",
			"fx<",
			"fx>",
			"fx<=",
			"fx>=",
			"fx=",
			"fxand",
			"fxor",
			"fxxor",
			"fxshl",
			"fxshr",
			"char-code-at",
			"byte",
			"bytes-skip-ws",
			"bytes-scan-atom",
			"i32-vec-ref",
			"u8-vec-ref",
		)
	}
}

// Dispatches non-allocating builtin checks by arity (1-arg, 2-arg, and 3-arg byte/u8-vec find).
func xaO2NoallocBuiltinP(hn any, args any, hasraw any) any {
	argc := xaListLen(args)
	if alEqual(argc, 1) {
		return xaO2NoallocBuiltin1P(hn)
	} else if alEqual(argc, 2) {
		return xaO2NoallocBuiltin2P(hn, args, hasraw)
	} else {
		return alAnd(
			alEqual(argc, 3),
			func() any {
				return xaStrIn(hn, "bytes-find-byte", "u8-vec-find", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p")
			},
		)
	}
}

// Validates and pushes all `cond` test and body expressions onto the `-O2` non-allocating checker stack.
func xaO2NoallocPushCond(cls any, shad any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			return xaO2NoallocPushCond(alTail(cls), shad, xaPushExprsWith(shad, stk, cl))
		}
	}
}

// Validates and pushes all `case` clause bodies onto the `-O2` non-allocating checker stack.
func xaO2NoallocPushCase(cls any, shad any, stk any) any {
	if (cls == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			return xaO2NoallocPushCase(alTail(cls), shad, xaPushExprsWith(shad, stk, alTail(cl)))
		}
	}
}

// Sequentially pushes `let*` RHSs and extends `shad` for `-O2` non-allocating body analysis.
func xaO2NoallocLetstarStep(bnds any, lbody any, shad any, rem any) any {
	if (bnds == nil) {
		return alCons(true, xaPushExprsWith(shad, rem, lbody))
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (symbolp(alHead(b0)) == nil) || (pairp(alTail(b0)) == nil)) {
			return nil
		} else {
			nshad := xaAvlPut(alStr(alHead(b0)), true, shad)
			return xaO2NoallocLetstarStep(alTail(bnds), lbody, nshad, alCons(alCons(nth(1, b0), shad), rem))
		}
	}
}

// Explicit-stack verifier checking that every call in a function body is a non-allocating builtin or in `curset`.
func xaO2NoallocBodyLoop(stk any, funs any, curset any, hasraw any) any {
	if (stk == nil) {
		return true
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		shad := alTail(top)
		if (pairp(expr) == nil) {
			return xaO2NoallocBodyLoop(rem, funs, curset, hasraw)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return nil
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaO2NoallocBodyLoop(rem, funs, curset, hasraw)
				} else if (alEqual(hn, "if") ||
					alEqual(hn, "progn") ||
					alEqual(hn, "and") ||
					alEqual(hn, "or") ||
					alEqual(hn, "values") ||
					alEqual(hn, "__xa_while")) {
					return xaO2NoallocBodyLoop(xaPushExprsWith(shad, rem, args), funs, curset, hasraw)
				} else if alEqual(hn, "cond") {
					cr := xaO2NoallocPushCond(args, shad, rem)
					if (cr == nil) {
						return nil
					} else {
						return xaO2NoallocBodyLoop(alTail(cr), funs, curset, hasraw)
					}
				} else if alEqual(hn, "case") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						cr := xaO2NoallocPushCase(alTail(args), shad, alCons(alCons(alHead(args), shad), rem))
						if (cr == nil) {
							return nil
						} else {
							return xaO2NoallocBodyLoop(alTail(cr), funs, curset, hasraw)
						}
					}
				} else if alEqual(hn, "let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(xaO2VlinLetBndsOkP(alHead(args)) == nil)) {
						return nil
					} else {
						bnds := alHead(args)
						s1 := xaPushLetRhss(bnds, shad, rem)
						nshad := xaSymSetAddList(xaO2LetBndNames(bnds, nil), shad)
						return xaO2NoallocBodyLoop(xaPushExprsWith(nshad, s1, alTail(args)), funs, curset, hasraw)
					}
				} else if alEqual(hn, "let*") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						lr := xaO2NoallocLetstarStep(alHead(args), alTail(args), shad, rem)
						if (lr == nil) {
							return nil
						} else {
							return xaO2NoallocBodyLoop(alTail(lr), funs, curset, hasraw)
						}
					}
				} else if alEqual(hn, "mv-let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(pairp(alTail(alTail(args))) == nil) ||
						(xaO2ScAllSymsP(alHead(args)) == nil)) {
						return nil
					} else {
						nshad := xaSymSetAddList(alHead(args), shad)
						s1 := xaPushExprsWith(nshad, alCons(alCons(nth(1, args), shad), rem), alTail(alTail(args)))
						return xaO2NoallocBodyLoop(s1, funs, curset, hasraw)
					}
				} else if alEqual(hn, "__xa_setq") {
					if ((pairp(args) == nil) ||
						(symbolp(alHead(args)) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(!(alTail(alTail(args)) == nil))) {
						return nil
					} else {
						return xaO2NoallocBodyLoop(alCons(alCons(nth(1, args), shad), rem), funs, curset, hasraw)
					}
				} else if (alEqual(hn, "lambda") ||
					alEqual(hn, "catch-return") ||
					alEqual(hn, "return-val") ||
					alEqual(hn, "funcall") ||
					alEqual(hn, "apply")) {
					return nil
				} else if (!(xaSbHasP(hn, shad) == nil)) {
					return nil
				} else {
					frec := xaSbGetVal(hn, funs)
					if (!(frec == nil)) {
						if (!(alEqual(xaListLen(args), nth(1, frec)))) {
							return nil
						} else if (curset == nil) {
							if ((!(alEqual(alHead(frec), 0))) && (!(nth(3, frec) == nil))) {
								return xaO2NoallocBodyLoop(xaPushExprsWith(shad, rem, args), funs, curset, hasraw)
							} else {
								return nil
							}
						} else if alTruthy(xaSbHasP(hn, curset)) {
							return xaO2NoallocBodyLoop(xaPushExprsWith(shad, rem, args), funs, curset, hasraw)
						} else {
							return nil
						}
					} else if alTruthy(xaO2NoallocBuiltinP(hn, args, hasraw)) {
						return xaO2NoallocBodyLoop(xaPushExprsWith(shad, rem, args), funs, curset, hasraw)
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Checks whether a function body performs zero heap allocations under the current candidate `noalloc` set.
func xaO2NoallocBodyOkP(params any, body any, funs any, curset any, hasraw any) any {
	shad0 := xaSymSetAddList(params, nil)
	return xaO2NoallocBodyLoop(xaPushExprsWith(shad0, nil, body), funs, curset, hasraw)
}

// Builds a per-function `(boxed cset mset)` cache table once for all non-empty function bodies in the module.
func xaO2MresBuild(names any, funs any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		body := func() any { if (frec == nil) { return nil }; return nth(3, frec) }()
		if (body == nil) {
			return xaO2MresBuild(alTail(names), funs, acc)
		} else {
			return xaO2MresBuild(alTail(names), funs, xaSbPut(fn, xaAnalyzeFnBodyWith(nth(2, frec), body), acc))
		}
	}
}

// Optimistically seeds unmutated, uncaptured functions whose bodies use only non-allocating builtins and
// direct user calls, reusing precomputed `mres-tbl` entries when available.
func xaO2NoallocSeedWith(names any, funs any, hasraw any, mresTbl any, cands any, candlist any) any {
	if (names == nil) {
		return alCons(cands, candlist)
	} else {
		fn := alHead(names)
		if alEqual(alLen(fn), 0) {
			return xaO2NoallocSeedWith(alTail(names), funs, hasraw, mresTbl, cands, candlist)
		} else {
			frec := xaSbGetVal(fn, funs)
			if (alEqual(alHead(frec), 0) || (nth(3, frec) == nil)) {
				return xaO2NoallocSeedWith(alTail(names), funs, hasraw, mresTbl, cands, candlist)
			} else {
				params := nth(2, frec)
				body := nth(3, frec)
				mhit := xaSbGetVal(fn, mresTbl)
				mres := func() any { if (!(mhit == nil)) { return mhit }; return xaAnalyzeFnBodyWith(params, body) }()
				if ((alHead(mres) == nil) &&
					(nth(1, mres) == nil) &&
					alTruthy(xaO2NoallocBodyOkP(params, body, funs, nil, hasraw))) {
					return xaO2NoallocSeedWith(
						alTail(names),
						funs,
						hasraw,
						mresTbl,
						xaSbPut(fn, true, cands),
						alCons(fn, candlist),
					)
				} else {
					return xaO2NoallocSeedWith(alTail(names), funs, hasraw, mresTbl, cands, candlist)
				}
			}
		}
	}
}

// Prunes any candidate function that calls a callee no longer in the `noalloc` set, tracking whether the set shrank.
func xaO2NoallocFixptStep(todo any, funs any, curset any, hasraw any, nextset any, nextlist any, changed any) any {
	if (todo == nil) {
		if alTruthy(changed) {
			return xaO2NoallocFixpt(nextlist, funs, nextset, hasraw)
		} else {
			return curset
		}
	} else {
		fn := alHead(todo)
		frec := xaSbGetVal(fn, funs)
		if alTruthy(xaO2NoallocBodyOkP(nth(2, frec), nth(3, frec), funs, curset, hasraw)) {
			return xaO2NoallocFixptStep(
				alTail(todo),
				funs,
				curset,
				hasraw,
				xaSbPut(fn, true, nextset),
				alCons(fn, nextlist),
				changed,
			)
		} else {
			return xaO2NoallocFixptStep(alTail(todo), funs, curset, hasraw, nextset, nextlist, true)
		}
	}
}

// Greatest-fixpoint loop converging on the exact set of inter-procedurally non-allocating functions.
func xaO2NoallocFixpt(candlist any, funs any, curset any, hasraw any) any {
	if (candlist == nil) {
		return nil
	} else {
		return xaO2NoallocFixptStep(candlist, funs, curset, hasraw, nil, nil, nil)
	}
}

// Top-level `-O2` non-allocating function analysis (`noalloc`) reusing precomputed `mres-tbl` entries.
func xaO2ComputeNoallocWith(mod any, hasraw any, mresTbl any) any {
	sr := xaO2NoallocSeedWith(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod), hasraw, mresTbl, nil, nil)
	return xaO2NoallocFixpt(alTail(sr), xaCmodXcmfuns(mod), alHead(sr), hasraw)
}

// Seeds pure, unmutated, uncaptured functions whose return types match their bodies into the totality worklist,
// reusing precomputed `mres-tbl` entries when available.
func xaO2TotalSeedCandsWith(names any, funs any, fncaps any, globs any, tfn any, ftypes any, stypes any, mresTbl any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		fn := alHead(names)
		if (xaO2FunsPureRawP(fn, funs, fncaps, globs, tfn) == nil) {
			return xaO2TotalSeedCandsWith(alTail(names), funs, fncaps, globs, tfn, ftypes, stypes, mresTbl, acc)
		} else {
			frec := xaSbGetVal(fn, funs)
			params := nth(2, frec)
			body := nth(3, frec)
			if (xaProperListP(body) == nil) {
				return xaO2TotalSeedCandsWith(alTail(names), funs, fncaps, globs, tfn, ftypes, stypes, mresTbl, acc)
			} else {
				mhit := xaSbGetVal(fn, mresTbl)
				mres := func() any { if (!(mhit == nil)) { return mhit }; return xaAnalyzeFnBodyWith(params, body) }()
				if ((!(alHead(mres) == nil)) || (!(nth(1, mres) == nil)) || (!(nth(2, mres) == nil))) {
					return xaO2TotalSeedCandsWith(alTail(names), funs, fncaps, globs, tfn, ftypes, stypes, mresTbl, acc)
				} else {
					fhit := xaSbGetVal(fn, ftypes)
					ptypes := func() any { if (fhit == nil) { return nil }; return alHead(fhit) }()
					rtype := func() any { if (fhit == nil) { return 0 }; return alTail(fhit) }()
					tenv0 := xaTypEnvBindParams(params, ptypes, nil)
					retok := func() any {
						if ((rtype == nil) || alEqual(rtype, 0) || alEqual(rtype, "bool")) {
							return true
						} else {
							return alEqual(xaTypInferVal(
								xaTypLastExpr(body),
								tenv0,
								[]any{fn, ftypes, stypes, nth(2, mres), alSym("sound"), funs},
							), rtype)
						}
					}()
					if (retok == nil) {
						return xaO2TotalSeedCandsWith(alTail(names), funs, fncaps, globs, tfn, ftypes, stypes, mresTbl, acc)
					} else {
						lex0 := xaSymSetAddList(params, nil)
						allowbig := xaO2RawI64CtorBodyP(fn, body, []any{ftypes, stypes})
						sfenv0 := xaO2SfenvInitParams(params, ptypes, allowbig, nil, nil)
						return xaO2TotalSeedCandsWith(
							alTail(names),
							funs,
							fncaps,
							globs,
							tfn,
							ftypes,
							stypes,
							mresTbl,
							alCons([]any{fn, body, lex0, tenv0, sfenv0, rtype}, acc),
						)
					}
				}
			}
		}
	}
}

// Build a lookup set of all candidate function names for monotonic upper-bound filtering before least-fixpoint iteration.
func xaO2TotalCandsetLoop(cands any, acc any) any {
	if (cands == nil) {
		return acc
	} else {
		return xaO2TotalCandsetLoop(alTail(cands), xaSbPut(nth(0, alHead(cands)), true, acc))
	}
}

// Test whether one totality candidate is trap-free (and strict-fixnum if returning `i64`) under `tset`.
func xaO2TotalCandOkP(it any, tset any, funs any, ftypes any, stypes any, globs any) any {
	fn := nth(0, it)
	body := nth(1, it)
	lex0 := nth(2, it)
	tenv0 := nth(3, it)
	sfenv0 := nth(4, it)
	rtype := nth(5, it)
	tstate := []any{fn, ftypes, stypes, nil, alSym("sound"), funs}
	return alAnd(
		xaO2TfLoop(
			xaO2TfPushXs(body, lex0, tenv0, sfenv0, nil),
			tset,
			tstate,
			funs,
			ftypes,
			stypes,
			globs,
			nil,
		),
		func() any {
			return alOr(
				(!(alEqual(rtype, 1))),
				func() any {
					return xaO2StrictFixnumP(xaTypLastExpr(body), sfenv0, lex0, tenv0, tstate, tset, globs)
				},
			)
		},
	)
}

// Single-pass monotonic upper-bound pre-filter: excludes self-calls (via `tstate` `curfn`) and drops every
// permanently-trapping or self-recursive candidate in one walk instead of up to 8 fixpoint rounds.
func xaO2TotalPrefilter(cands any, candset any, funs any, ftypes any, stypes any, globs any, acc any) any {
	if (cands == nil) {
		return reverse(acc)
	} else {
		it := alHead(cands)
		if alTruthy(xaO2TotalCandOkP(it, candset, funs, ftypes, stypes, globs)) {
			return xaO2TotalPrefilter(alTail(cands), candset, funs, ftypes, stypes, globs, alCons(it, acc))
		} else {
			return xaO2TotalPrefilter(alTail(cands), candset, funs, ftypes, stypes, globs, acc)
		}
	}
}

// Promotes candidate functions whose bodies are provably trap-free (and strict-fixnum if returning `i64`)
// into `totaltbl`.
func xaO2TotalRoundStep(todo any, curset any, funs any, ftypes any, stypes any, globs any, nextset any, remcands any, changed any) any {
	if (todo == nil) {
		return []any{changed, nextset, reverse(remcands)}
	} else {
		it := alHead(todo)
		fn := nth(0, it)
		if alTruthy(xaO2TotalCandOkP(it, curset, funs, ftypes, stypes, globs)) {
			return xaO2TotalRoundStep(
				alTail(todo),
				curset,
				funs,
				ftypes,
				stypes,
				globs,
				xaSbPut(fn, true, nextset),
				remcands,
				true,
			)
		} else {
			return xaO2TotalRoundStep(
				alTail(todo),
				curset,
				funs,
				ftypes,
				stypes,
				globs,
				nextset,
				alCons(it, remcands),
				changed,
			)
		}
	}
}

// Least-fixpoint loop (up to 8 rounds) growing the set of inter-procedurally total, trap-free pure functions.
func xaO2TotalRounds(todo any, curset any, round any, funs any, ftypes any, stypes any, globs any) any {
	if ((todo == nil) || (round >= 8)) {
		return curset
	} else {
		sr := xaO2TotalRoundStep(todo, curset, funs, ftypes, stypes, globs, curset, nil, nil)
		if (nth(0, sr) == nil) {
			return nth(1, sr)
		} else {
			return xaO2TotalRounds(nth(2, sr), nth(1, sr), (round + 1), funs, ftypes, stypes, globs)
		}
	}
}

// Top-level `-O2` totality analysis (`totaltbl`) using two-pass self-excluding monotonic upper-bound pre-filtering
// before least-fixpoint rounds.
func xaO2ComputeTotaltblWith(mod any, mresTbl any) any {
	names := xaCmodXcmfunord(mod)
	funs := xaCmodXcmfuns(mod)
	globs := xaCmodXcmglobs(mod)
	tt := xaCmodTyptbl(mod)
	ftypes := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	stypes := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	cands := xaO2TotalSeedCandsWith(
		names,
		funs,
		xaCmodFncaps(mod),
		globs,
		xaCmodTraceFn(mod),
		ftypes,
		stypes,
		mresTbl,
		nil,
	)
	if (cands == nil) {
		return nil
	} else {
		candset := xaO2TotalCandsetLoop(cands, nil)
		viable1 := xaO2TotalPrefilter(cands, candset, funs, ftypes, stypes, globs, nil)
		if (viable1 == nil) {
			return nil
		} else {
			candset2 := xaO2TotalCandsetLoop(viable1, nil)
			viable2 := xaO2TotalPrefilter(viable1, candset2, funs, ftypes, stypes, globs, nil)
			if (viable2 == nil) {
				return nil
			} else {
				return xaO2TotalRounds(viable2, nil, 0, funs, ftypes, stypes, globs)
			}
		}
	}
}

// True iff no declared parameter type in `ptypes` carries a runtime guard: absent or `0` is `any`, and `bool`
// accepts every value, so the compiled entry checks nothing.
func xaO2PtypesGuardFreeP(ptypes any) any {
	if (ptypes == nil) {
		return true
	} else if ((alHead(ptypes) == nil) || alEqual(alHead(ptypes), 0) || alEqual(alHead(ptypes), "bool")) {
		return xaO2PtypesGuardFreeP(alTail(ptypes))
	} else {
		return nil
	}
}

// Restricts `totaltbl` to callees whose declared parameters carry no runtime guard. A `--no-typecheck` rewriter
// runs without a type table, so it cannot match call arguments against parameter guards that every compiled
// build still emits; a call to a guarded total function stays (its guard may trap) instead of being dropped.
func xaO2TotalGuardFree(names any, totaltbl any, ftypes any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fn := alHead(names)
		fhit := xaSbGetVal(fn, ftypes)
		keep := alAnd(
			xaSbHasP(fn, totaltbl),
			func() any {
				return xaO2PtypesGuardFreeP(func() any { if (fhit == nil) { return nil }; return alHead(fhit) }())
			},
		)
		return xaO2TotalGuardFree(
			alTail(names),
			totaltbl,
			ftypes,
			func() any { if alTruthy(keep) { return xaSbPut(fn, true, acc) }; return acc }(),
		)
	}
}

// Recognizes indexed container types (`str`, `vec`, typed numeric vecs, `slice`) tracked by `-O2`
// bounds-check elimination.
func xaO2BceCtrTypP(tp any) any {
	return (alEqual(tp, "str") ||
		alEqual(tp, "vec") ||
		alEqual(tp, "i64-vec") ||
		alEqual(tp, "f64-vec") ||
		alEqual(tp, "f32-vec") ||
		alEqual(tp, "i32-vec") ||
		alEqual(tp, "u8-vec") ||
		alEqual(tp, "slice"))
}

// Maps each length builtin to the container type whose length it returns (`"any"` for polymorphic `len`).
func xaO2BceLenOpTyp(hn any) any {
	if alEqual(hn, "len") {
		return "any"
	} else if alEqual(hn, "string-length") {
		return "str"
	} else if alEqual(hn, "vec-len") {
		return "vec"
	} else if alEqual(hn, "i64-vec-len") {
		return "i64-vec"
	} else if alEqual(hn, "f64-vec-len") {
		return "f64-vec"
	} else if alEqual(hn, "f32-vec-len") {
		return "f32-vec"
	} else if alEqual(hn, "i32-vec-len") {
		return "i32-vec"
	} else if alEqual(hn, "u8-vec-len") {
		return "u8-vec"
	} else if alEqual(hn, "slice-len") {
		return "slice"
	} else {
		return nil
	}
}

// Identifies length builtins (`*-len`, `string-length`, `map-len`) whose result is guaranteed `>= 0`.
func xaO2BceGe0LenOpP(hn any) any {
	return ((!(xaO2BceLenOpTyp(hn) == nil)) || alEqual(hn, "map-len"))
}

// Verifies a builtin name is shadowed by neither local binders nor user function definitions during BCE.
func xaO2BceUnshadBiP(hn any, shad any, funs any) any {
	return ((xaSbHasP(hn, shad) == nil) && (xaSbHasP(hn, funs) == nil))
}

// Tests whether an AVL map entry exists and stores a non-nil boolean fact.
func xaO2BceAvlTrue(nm any, set any) any {
	return (!(xaSbGetVal(nm, set) == nil))
}

// Removes a key from a BCE fact map if present and collapses an empty result back to `nil` to keep empty tables canonical.
func xaO2BceDelKey(m any, nm any) any {
	if (m == nil) {
		return nil
	} else if alHas(m, nm) {
		m2 := alDel(m, nm)
		if (alLen(m2) == 0) {
			return nil
		} else {
			return m2
		}
	} else {
		return m
	}
}

// Extracts the shadowed-names AVL set from slot 0 of a BCE refinement environment (`benv`).
func xaO2BceEnvShad(benv any) any {
	return nth(0, benv)
}

// Extracts the local gradual type environment from slot 1 of a BCE environment (`benv`).
func xaO2BceEnvTenv(benv any) any {
	return nth(1, benv)
}

// Extracts the proven non-negative (`>= 0`) variable set from slot 2 of a BCE environment (`benv`).
func xaO2BceEnvGe0(benv any) any {
	return nth(2, benv)
}

// Extracts the `var <= (len ctr)` relation map from slot 3 of a BCE environment (`benv`).
func xaO2BceEnvLelen(benv any) any {
	return nth(3, benv)
}

// Extracts the strict upper-bound (`var < bnd`) map from slot 4 of a BCE environment (`benv`).
func xaO2BceEnvLtbnd(benv any) any {
	return nth(4, benv)
}

// Extracts the proven constant upper-bound (`var <= k`) map from slot 5 of a BCE environment (`benv`).
func xaO2BceEnvMaxk(benv any) any {
	return nth(5, benv)
}

// Constructs a 6-slot BCE path-refinement environment `(shad tenv ge0 lelen ltbnd maxk)`.
func xaO2BceEnvMk(shad any, tenv any, ge0 any, lelen any, ltbnd any, maxk any) any {
	return []any{shad, tenv, ge0, lelen, ltbnd, maxk}
}

// Maps container type predicates (`stringp`, `vecp`, `*-vecp`, `slicep`) to the container type they refine
// on true paths.
func xaO2BcePredTyp(hn any) any {
	if alEqual(hn, "stringp") {
		return "str"
	} else if alEqual(hn, "vecp") {
		return "vec"
	} else if alEqual(hn, "i64-vecp") {
		return "i64-vec"
	} else if alEqual(hn, "f64p") {
		return "f64"
	} else if alEqual(hn, "f64-vecp") {
		return "f64-vec"
	} else if alEqual(hn, "f32-vecp") {
		return "f32-vec"
	} else if alEqual(hn, "i32-vecp") {
		return "i32-vec"
	} else if alEqual(hn, "u8-vecp") {
		return "u8-vec"
	} else if alEqual(hn, "slicep") {
		return "slice"
	} else {
		return nil
	}
}

// Records a strict upper-bound relation `nm < bnd` (`('var . v)` or `('len . ctr)`) in `ltbnd`.
func xaO2BceAddLtbnd(nm any, bnd any, ltbnd any) any {
	cur := xaSbGetVal(nm, ltbnd)
	return xaAvlPut(nm, alCons(bnd, cur), ltbnd)
}

// Records that integer variable `nm <= (len vk)` in `lelen`, deduplicating container names.
func xaO2BceAddLelen(nm any, vk any, lelen any) any {
	cur := xaSbGetVal(nm, lelen)
	if alTruthy(xaStrInListP(vk, cur)) {
		return lelen
	} else {
		return xaAvlPut(nm, alCons(vk, cur), lelen)
	}
}

// Tightens a variable's proven constant upper bound `nm <= k` in `maxk` when `k` is within safe fixnum limits.
func xaO2BceAddMaxk(nm any, k any, maxk any) any {
	if ((numberp(k) == nil) || (k < -1048576) || (k > 1000000000)) {
		return maxk
	} else {
		v := xaSbGetVal(nm, maxk)
		if ((!(v == nil)) && numberp(v) && (v <= k)) {
			return maxk
		} else {
			return xaAvlPut(nm, k, maxk)
		}
	}
}

// Normalizes comparison ops (`<`, `<=`, `>`, `>=`, `=`, and `fx*` variants) under branch truth polarity `wt`.
func xaO2BceCmpOp(hn any, wt any) any {
	if (alEqual(hn, "fx<") || alEqual(hn, "<")) {
		if alTruthy(wt) {
			return alSym("lt")
		} else {
			return alSym("ge")
		}
	} else if (alEqual(hn, "fx<=") || alEqual(hn, "<=")) {
		if alTruthy(wt) {
			return alSym("le")
		} else {
			return alSym("gt")
		}
	} else if (alEqual(hn, "fx>") || alEqual(hn, ">")) {
		if alTruthy(wt) {
			return alSym("gt")
		} else {
			return alSym("le")
		}
	} else if (alEqual(hn, "fx>=") || alEqual(hn, ">=")) {
		if alTruthy(wt) {
			return alSym("ge")
		} else {
			return alSym("lt")
		}
	} else if (alTruthy(wt) && (alEqual(hn, "fx=") || alEqual(hn, "="))) {
		return alSym("eq")
	} else {
		return nil
	}
}

// Tests whether a comparison builtin is a fixnum-only `fx*` comparison (which also refines operands to `i64`).
func xaO2BceFxCmpOpP(hn any) any {
	return (alEqual(hn, "fx<") ||
		alEqual(hn, "fx<=") ||
		alEqual(hn, "fx>") ||
		alEqual(hn, "fx>=") ||
		alEqual(hn, "fx="))
}

// Checks whether a variable is already proven to be a fixnum (via `tenv=1` or membership in `ge0`).
func xaO2BceKnownFixP(nm any, benv any) any {
	return alOr(
		alEqual(xaTypEnvGet(nm, xaO2BceEnvTenv(benv)), 1),
		func() any {
			return xaO2BceAvlTrue(nm, xaO2BceEnvGe0(benv))
		},
	)
}

// Recognizes an unshadowed `(<len-op> ctr)` call on an unmutated variable and returns `(ctr-type . var-name)`.
func xaO2BceLenCallVar(expr any, shad any, funs any, mset any) any {
	if (pairp(expr) && symbolp(alHead(expr)) && pairp(alTail(expr)) && (alTail(alTail(expr)) == nil)) {
		hn := alStr(alHead(expr))
		a0 := nth(1, expr)
		ltp := xaO2BceLenOpTyp(hn)
		if ((!(ltp == nil)) &&
			alTruthy(xaO2BceUnshadBiP(hn, shad, funs)) &&
			symbolp(a0) &&
			(!(alEqual(alStr(a0), "t"))) &&
			(!(alEqual(alStr(a0), "nil"))) &&
			(xaSbHasP(alStr(a0), mset) == nil)) {
			return alCons(ltp, alStr(a0))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Path-refines `benv` from an `e1 < e2` or `e1 <= e2` fact (deriving `ge0`, `maxk`, `lelen`, and `ltbnd`
// including `len - k`).
func xaO2BceNarrowCmpLt(cop any, isfx any, e1 any, e2 any, benv any, funs any, mset any) any {
	shad := xaO2BceEnvShad(benv)
	tenv := xaO2BceEnvTenv(benv)
	ge0 := xaO2BceEnvGe0(benv)
	lelen := xaO2BceEnvLelen(benv)
	ltbnd := xaO2BceEnvLtbnd(benv)
	maxk := xaO2BceEnvMaxk(benv)
	if (numberp(e1) && alTruthy(xaFixnumFits(e1))) {
		if (symbolp(e2) && (xaSbHasP(alStr(e2), mset) == nil)) {
			nm2 := alStr(e2)
			ntenv2 := func() any { if alTruthy(isfx) { return xaAvlPut(nm2, 1, tenv) }; return tenv }()
			nge2 := func() any {
				if ((alTruthy(isfx) || alTruthy(xaO2BceKnownFixP(nm2, benv))) &&
					((alEq(cop, alSym("lt")) && (e1 >= -1)) || (alEq(cop, alSym("le")) && (e1 >= 0)))) {
					return xaAvlPut(nm2, true, ge0)
				} else {
					return ge0
				}
			}()
			return xaO2BceEnvMk(shad, ntenv2, nge2, lelen, ltbnd, maxk)
		} else {
			return benv
		}
	} else if ((symbolp(e1) == nil) || (!(xaSbHasP(alStr(e1), mset) == nil))) {
		return benv
	} else {
		nm := alStr(e1)
		ntenv := func() any { if alTruthy(isfx) { return xaAvlPut(nm, 1, tenv) }; return tenv }()
		isfix := alOr(isfx, func() any { return xaO2BceKnownFixP(nm, benv) })
		if (numberp(e2) && alTruthy(xaFixnumFits(e2))) {
			ub := func() any { if alEq(cop, alSym("lt")) { return (e2 - 1) }; return e2 }()
			return xaO2BceEnvMk(
				shad,
				ntenv,
				ge0,
				lelen,
				ltbnd,
				func() any { if alTruthy(isfix) { return xaO2BceAddMaxk(nm, ub, maxk) }; return maxk }(),
			)
		} else if symbolp(e2) {
			nltb := func() any { if (xaSbHasP(alStr(e2), mset) == nil) { return xaO2BceAddLtbnd(nm, alCons(alSym("var"), alStr(e2)), ltbnd) }; return ltbnd }()
			return xaO2BceEnvMk(shad, ntenv, ge0, lelen, nltb, maxk)
		} else {
			lc := xaO2BceLenCallVar(e2, shad, funs, mset)
			if (!(lc == nil)) {
				nlel := func() any { if alTruthy(isfix) { return xaO2BceAddLelen(nm, alTail(lc), lelen) }; return lelen }()
				return xaO2BceEnvMk(
					shad,
					ntenv,
					ge0,
					nlel,
					xaO2BceAddLtbnd(nm, alCons(alSym("len"), alTail(lc)), ltbnd),
					maxk,
				)
			} else if (pairp(e2) && symbolp(alHead(e2)) && alEqual(xaListLen(alTail(e2)), 2)) {
				rhn := alStr(alHead(e2))
				if ((alEqual(rhn, "fx-") || alEqual(rhn, "-")) && alTruthy(xaO2BceUnshadBiP(rhn, shad, funs))) {
					ra0 := nth(1, e2)
					rk := nth(2, e2)
					if (numberp(rk) && (rk >= 0) && alTruthy(xaFixnumFits(rk))) {
						rlc := xaO2BceLenCallVar(ra0, shad, funs, mset)
						if (!(rlc == nil)) {
							nlel := func() any { if alTruthy(isfix) { return xaO2BceAddLelen(nm, alTail(rlc), lelen) }; return lelen }()
							return xaO2BceEnvMk(
								shad,
								ntenv,
								ge0,
								nlel,
								xaO2BceAddLtbnd(nm, alCons(alSym("len"), alTail(rlc)), ltbnd),
								maxk,
							)
						} else if (symbolp(ra0) &&
							(xaSbHasP(alStr(ra0), mset) == nil) &&
							alTruthy(xaO2BceAvlTrue(alStr(ra0), ge0))) {
							return xaO2BceEnvMk(
								shad,
								ntenv,
								ge0,
								lelen,
								xaO2BceAddLtbnd(nm, alCons(alSym("var"), alStr(ra0)), ltbnd),
								maxk,
							)
						} else {
							return xaO2BceEnvMk(shad, ntenv, ge0, lelen, ltbnd, maxk)
						}
					} else {
						return xaO2BceEnvMk(shad, ntenv, ge0, lelen, ltbnd, maxk)
					}
				} else {
					return xaO2BceEnvMk(shad, ntenv, ge0, lelen, ltbnd, maxk)
				}
			} else {
				return xaO2BceEnvMk(shad, ntenv, ge0, lelen, ltbnd, maxk)
			}
		}
	}
}

// Path-refines `benv` from an `e1 = e2` equality against a non-negative constant or container `(len ctr)`.
func xaO2BceNarrowCmpEq(isfx any, e1 any, e2 any, benv any, funs any, mset any) any {
	shad := xaO2BceEnvShad(benv)
	tenv := xaO2BceEnvTenv(benv)
	ge0 := xaO2BceEnvGe0(benv)
	lelen := xaO2BceEnvLelen(benv)
	maxk := xaO2BceEnvMaxk(benv)
	if (symbolp(e1) &&
		(xaSbHasP(alStr(e1), mset) == nil) &&
		numberp(e2) &&
		(e2 >= 0) &&
		alTruthy(xaFixnumFits(e2))) {
		nm := alStr(e1)
		ntenv := func() any { if alTruthy(isfx) { return xaAvlPut(nm, 1, tenv) }; return tenv }()
		if (alTruthy(isfx) || alTruthy(xaO2BceKnownFixP(nm, benv))) {
			return xaO2BceEnvMk(
				shad,
				ntenv,
				xaAvlPut(nm, true, ge0),
				lelen,
				xaO2BceEnvLtbnd(benv),
				xaO2BceAddMaxk(nm, e2, maxk),
			)
		} else {
			return benv
		}
	} else if (symbolp(e2) &&
		(xaSbHasP(alStr(e2), mset) == nil) &&
		numberp(e1) &&
		(e1 >= 0) &&
		alTruthy(xaFixnumFits(e1))) {
		nm := alStr(e2)
		ntenv := func() any { if alTruthy(isfx) { return xaAvlPut(nm, 1, tenv) }; return tenv }()
		if (alTruthy(isfx) || alTruthy(xaO2BceKnownFixP(nm, benv))) {
			return xaO2BceEnvMk(
				shad,
				ntenv,
				xaAvlPut(nm, true, ge0),
				lelen,
				xaO2BceEnvLtbnd(benv),
				xaO2BceAddMaxk(nm, e1, maxk),
			)
		} else {
			return benv
		}
	} else {
		lc2 := func() any { if (symbolp(e1) && (xaSbHasP(alStr(e1), mset) == nil)) { return xaO2BceLenCallVar(e2, shad, funs, mset) }; return nil }()
		if (!(lc2 == nil)) {
			nm := alStr(e1)
			ntenv := func() any { if alTruthy(isfx) { return xaAvlPut(nm, 1, tenv) }; return tenv }()
			if (alTruthy(isfx) || alTruthy(xaO2BceKnownFixP(nm, benv))) {
				return xaO2BceEnvMk(
					shad,
					ntenv,
					xaAvlPut(nm, true, ge0),
					xaO2BceAddLelen(nm, alTail(lc2), lelen),
					xaO2BceEnvLtbnd(benv),
					maxk,
				)
			} else {
				return benv
			}
		} else {
			lc1 := func() any { if (symbolp(e2) && (xaSbHasP(alStr(e2), mset) == nil)) { return xaO2BceLenCallVar(e1, shad, funs, mset) }; return nil }()
			if (!(lc1 == nil)) {
				nm := alStr(e2)
				ntenv := func() any { if alTruthy(isfx) { return xaAvlPut(nm, 1, tenv) }; return tenv }()
				if (alTruthy(isfx) || alTruthy(xaO2BceKnownFixP(nm, benv))) {
					return xaO2BceEnvMk(
						shad,
						ntenv,
						xaAvlPut(nm, true, ge0),
						xaO2BceAddLelen(nm, alTail(lc1), lelen),
						xaO2BceEnvLtbnd(benv),
						maxk,
					)
				} else {
					return benv
				}
			} else {
				return benv
			}
		}
	}
}

// Pushes sub-conditions tagged with truth polarity `wt` onto the BCE branch-refinement worklist.
func xaO2BceNarrowPush(xs any, wt any, wl any) any {
	if (xs == nil) {
		return wl
	} else {
		return xaO2BceNarrowPush(alTail(xs), wt, alCons(alCons(alHead(xs), wt), wl))
	}
}

// Explicit-stack path-refiner propagating `and`/`or`/`not`, container predicates, and integer comparisons into `benv`.
func xaO2BceNarrowLoop(wl any, benv any, funs any, mset any) any {
	if (wl == nil) {
		return benv
	} else {
		it := alHead(wl)
		rem := alTail(wl)
		e := alHead(it)
		wt := alTail(it)
		if ((pairp(e) == nil) || (symbolp(alHead(e)) == nil)) {
			return xaO2BceNarrowLoop(rem, benv, funs, mset)
		} else {
			hn := alStr(alHead(e))
			args := alTail(e)
			shad := xaO2BceEnvShad(benv)
			if (alTruthy(wt) && alEqual(hn, "and")) {
				return xaO2BceNarrowLoop(xaO2BceNarrowPush(reverse(args), true, rem), benv, funs, mset)
			} else if ((wt == nil) && alEqual(hn, "or")) {
				return xaO2BceNarrowLoop(xaO2BceNarrowPush(reverse(args), nil, rem), benv, funs, mset)
			} else if ((alEqual(hn, "not") || alEqual(hn, "null")) &&
				pairp(args) &&
				(alTail(args) == nil) &&
				alTruthy(xaO2BceUnshadBiP(hn, shad, funs))) {
				return xaO2BceNarrowLoop(alCons(alCons(alHead(args), (wt == nil)), rem), benv, funs, mset)
			} else if (xaO2BceUnshadBiP(hn, shad, funs) == nil) {
				return xaO2BceNarrowLoop(rem, benv, funs, mset)
			} else {
				pt := func() any { if (alTruthy(wt) && pairp(args) && (alTail(args) == nil)) { return xaO2BcePredTyp(hn) }; return nil }()
				if ((!(pt == nil)) && symbolp(alHead(args)) && (xaSbHasP(alStr(alHead(args)), mset) == nil)) {
					nbenv := xaO2BceEnvMk(
						shad,
						xaAvlPut(alStr(alHead(args)), pt, xaO2BceEnvTenv(benv)),
						xaO2BceEnvGe0(benv),
						xaO2BceEnvLelen(benv),
						xaO2BceEnvLtbnd(benv),
						xaO2BceEnvMaxk(benv),
					)
					return xaO2BceNarrowLoop(rem, nbenv, funs, mset)
				} else if alEqual(xaListLen(args), 2) {
					cop := xaO2BceCmpOp(hn, wt)
					if (cop == nil) {
						return xaO2BceNarrowLoop(rem, benv, funs, mset)
					} else {
						isfx := xaO2BceFxCmpOpP(hn)
						nbenv := func() any {
							if (alEq(cop, alSym("lt")) || alEq(cop, alSym("le"))) {
								return xaO2BceNarrowCmpLt(cop, isfx, alHead(args), nth(1, args), benv, funs, mset)
							} else if alEq(cop, alSym("gt")) {
								return xaO2BceNarrowCmpLt(alSym("lt"), isfx, nth(1, args), alHead(args), benv, funs, mset)
							} else if alEq(cop, alSym("ge")) {
								return xaO2BceNarrowCmpLt(alSym("le"), isfx, nth(1, args), alHead(args), benv, funs, mset)
							} else {
								return xaO2BceNarrowCmpEq(isfx, alHead(args), nth(1, args), benv, funs, mset)
							}
						}()
						return xaO2BceNarrowLoop(rem, nbenv, funs, mset)
					}
				} else {
					return xaO2BceNarrowLoop(rem, benv, funs, mset)
				}
			}
		}
	}
}

// Refines `benv` along the true (`wt=t`) or false (`wt=nil`) branch of a condition expression `tst`.
func xaO2BceNarrow(tst any, wt any, benv any, funs any, mset any) any {
	return xaO2BceNarrowLoop([]any{alCons(tst, wt)}, benv, funs, mset)
}

// Checks whether a variable has an upper bound (`lelen`, `maxk`, or `ltbnd`) preventing `i + k` fixnum overflow.
func xaO2BceVarBoundedP(nm any, benv any) any {
	if (alTruthy(xaO2BceAvlTrue(nm, xaO2BceEnvLelen(benv))) ||
		alTruthy(xaO2BceAvlTrue(nm, xaO2BceEnvMaxk(benv)))) {
		return true
	} else {
		hit := xaAvlGet(nm, xaO2BceEnvLtbnd(benv))
		if ((hit == nil) || (alTail(hit) == nil)) {
			return nil
		} else {
			return xaO2BceLtbndBoundedP(alTail(hit), benv)
		}
	}
}

// Checks whether any `ltbnd` target of a variable is a container length or itself upper-bounded in `lelen`/`maxk`.
func xaO2BceLtbndBoundedP(bnds any, benv any) any {
	if (bnds == nil) {
		return nil
	} else {
		b := alHead(bnds)
		if alEq(alHead(b), alSym("len")) {
			return true
		} else {
			bnm := alTail(b)
			if (alTruthy(xaO2BceAvlTrue(bnm, xaO2BceEnvLelen(benv))) ||
				alTruthy(xaO2BceAvlTrue(bnm, xaO2BceEnvMaxk(benv)))) {
				return true
			} else {
				return xaO2BceLtbndBoundedP(alTail(bnds), benv)
			}
		}
	}
}

// Checks whether an operand is bounded above (safe fixnum constant, bounded variable, or length call) so `+
// k` cannot overflow.
func xaO2BceExprBoundedP(expr any, benv any, funs any, mset any) any {
	if numberp(expr) {
		return alAnd(xaFixnumFits(expr), func() any { return (expr <= 1000000000000) })
	} else if symbolp(expr) {
		return xaO2BceVarBoundedP(alStr(expr), benv)
	} else if (pairp(expr) && symbolp(alHead(expr)) && pairp(alTail(expr)) && (alTail(alTail(expr)) == nil)) {
		hn := alStr(alHead(expr))
		return alAnd(
			xaO2BceGe0LenOpP(hn),
			func() any {
				return xaO2BceUnshadBiP(hn, xaO2BceEnvShad(benv), funs)
			},
		)
	} else {
		return nil
	}
}

// Proves `(+ a k) >= 0` without fixnum overflow when `a` is non-negative/bounded and `0 <= k <= 1024`.
func xaO2BceAddGe0PairP(a any, k any, benv any, funs any, mset any) any {
	if ((numberp(k) == nil) || (k < 0) || (xaFixnumFits(k) == nil)) {
		return nil
	} else if numberp(a) {
		return alAnd(
			(a >= 0),
			func() any {
				return alAnd(
					xaFixnumFits(a),
					func() any {
						return func() any {
							s := (a + k)
							return alAnd((s >= 0), func() any { return xaFixnumFits(s) })
						}()
					},
				)
			},
		)
	} else {
		return alAnd(
			(k <= 1024),
			func() any {
				return alAnd(
					xaO2BceExprBoundedP(a, benv, funs, mset),
					func() any {
						return func() any { if symbolp(a) { return xaO2BceAvlTrue(alStr(a), xaO2BceEnvGe0(benv)) }; return pairp(a) }()
					},
				)
			},
		)
	}
}

// Proves an argument expression is statically `>= 0` (non-negative constant, `ge0` var, length call, or
// bounded `a + k`).
func xaO2BceArgGe0P(expr any, benv any, funs any, mset any) any {
	if numberp(expr) {
		return alAnd((expr >= 0), func() any { return xaFixnumFits(expr) })
	} else if symbolp(expr) {
		return xaO2BceAvlTrue(alStr(expr), xaO2BceEnvGe0(benv))
	} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		argc := xaListLen(args)
		if (xaO2BceUnshadBiP(hn, xaO2BceEnvShad(benv), funs) == nil) {
			return nil
		} else if alEqual(argc, 1) {
			return xaO2BceGe0LenOpP(hn)
		} else if (alEqual(argc, 2) && (alEqual(hn, "fx+") || alEqual(hn, "+"))) {
			return alOr(
				xaO2BceAddGe0PairP(alHead(args), nth(1, args), benv, funs, mset),
				func() any {
					return xaO2BceAddGe0PairP(nth(1, args), alHead(args), benv, funs, mset)
				},
			)
		} else {
			return nil
		}
	}
}

// Collects `(ctr-type . ctr-var)` pairs proving `expr <= (len ctr)` (handling `(len v)`, `lelen` vars, and `x - c`).
func xaO2BceExprLelenPairs(expr any, benv any, funs any, mset any) any {
	lc := xaO2BceLenCallVar(expr, xaO2BceEnvShad(benv), funs, mset)
	if (!(lc == nil)) {
		return []any{lc}
	} else if symbolp(expr) {
		hit := xaAvlGet(alStr(expr), xaO2BceEnvLelen(benv))
		if (hit == nil) {
			return nil
		} else {
			return xaO2BceWrapAnyVars(alTail(hit), nil)
		}
	} else if (pairp(expr) && symbolp(alHead(expr)) && alEqual(xaListLen(alTail(expr)), 2)) {
		hn := alStr(alHead(expr))
		if ((alEqual(hn, "fx-") || alEqual(hn, "-")) &&
			alTruthy(xaO2BceUnshadBiP(hn, xaO2BceEnvShad(benv), funs))) {
			c := nth(2, expr)
			if (numberp(c) && (c >= 0) && (c <= 1024)) {
				a0 := nth(1, expr)
				lc0 := xaO2BceLenCallVar(a0, xaO2BceEnvShad(benv), funs, mset)
				if (!(lc0 == nil)) {
					return []any{lc0}
				} else if symbolp(a0) {
					hit := xaAvlGet(alStr(a0), xaO2BceEnvLelen(benv))
					if ((!(hit == nil)) && alTruthy(xaO2BceAvlTrue(alStr(a0), xaO2BceEnvGe0(benv)))) {
						return xaO2BceWrapAnyVars(alTail(hit), nil)
					} else {
						return nil
					}
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Wraps bare container variable names as `("any" . var)` pairs for uniform `lelen` matching.
func xaO2BceWrapAnyVars(vs any, acc any) any {
	if (vs == nil) {
		return acc
	} else {
		return xaO2BceWrapAnyVars(alTail(vs), alCons(alCons("any", alHead(vs)), acc))
	}
}

// Verifies an argument's `lelen` proof matches container argument `vnm` and confirms `vnm` has a valid
// indexed container type.
func xaO2BceLelenMatchVkP(pairs any, vnm any, pt_k any, tenv any) any {
	if (pairs == nil) {
		return nil
	} else {
		p := alHead(pairs)
		ltp := alHead(p)
		lvn := alTail(p)
		if alEqual(lvn, vnm) {
			if alTruthy(xaO2BceCtrTypP(pt_k)) {
				return true
			} else if ((!(alEqual(ltp, "any"))) && alTruthy(xaO2BceCtrTypP(ltp))) {
				return true
			} else {
				thit := xaAvlGet(vnm, tenv)
				return alAnd((!(thit == nil)), func() any { return xaO2BceCtrTypP(alTail(thit)) })
			}
		} else {
			return xaO2BceLelenMatchVkP(alTail(pairs), vnm, pt_k, tenv)
		}
	}
}

// Builds an AVL set of shadowed variable names to purge stale relational BCE facts.
func xaO2BceNamesToSet(names any, acc any) any {
	if ((names == nil) || (pairp(names) == nil)) {
		return acc
	} else {
		x := alHead(names)
		nacc := func() any {
			if symbolp(x) {
				return xaAvlPut(alStr(x), true, acc)
			} else if stringp(x) {
				return xaAvlPut(x, true, acc)
			} else {
				return acc
			}
		}()
		return xaO2BceNamesToSet(alTail(names), nacc)
	}
}

// Removes shadowed container variable names from one variable's `lelen` target list.
func xaO2BceFilterLelenVals(vs any, badset any, acc any) any {
	if (vs == nil) {
		return reverse(acc)
	} else {
		v := alHead(vs)
		return xaO2BceFilterLelenVals(
			alTail(vs),
			badset,
			func() any { if (xaSbHasP(v, badset) == nil) { return alCons(v, acc) }; return acc }(),
		)
	}
}

// Removes bounds referencing shadowed variables from one variable's `ltbnd` target list.
func xaO2BceFilterLtbndVals(bs any, badset any, acc any) any {
	if (bs == nil) {
		return reverse(acc)
	} else {
		b := alHead(bs)
		return xaO2BceFilterLtbndVals(
			alTail(bs),
			badset,
			func() any { if (xaSbHasP(alTail(b), badset) == nil) { return alCons(b, acc) }; return acc }(),
		)
	}
}

// Prunes invalidated variables from each key's `ltbnd` or `lelen` fact list in a BCE map, dropping keys whose entries empty out.
func xaO2BcePurgeKeys(ks any, tr any, islt any, badset any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		val := alGet(tr, k)
		if (val == nil) {
			return xaO2BcePurgeKeys(alTail(ks), tr, islt, badset, acc)
		} else {
			fval := func() any { if alTruthy(islt) { return xaO2BceFilterLtbndVals(val, badset, nil) }; return xaO2BceFilterLelenVals(val, badset, nil) }()
			nacc := func() any {
				if alEqual(fval, val) {
					return acc
				} else if (fval == nil) {
					return xaO2BceDelKey(acc, k)
				} else {
					return xaAvlPut(k, fval, acc)
				}
			}()
			return xaO2BcePurgeKeys(alTail(ks), tr, islt, badset, nacc)
		}
	}
}

// Purges all relational `lelen`/`ltbnd` facts targeting any variable in `names` when those names are rebound.
func xaO2BcePurgeTargetsBenv(names any, benv any) any {
	olel := xaO2BceEnvLelen(benv)
	oltb := xaO2BceEnvLtbnd(benv)
	if ((olel == nil) && (oltb == nil)) {
		return benv
	} else {
		badset := xaO2BceNamesToSet(names, nil)
		if (badset == nil) {
			return benv
		} else {
			nlel := func() any { if (olel == nil) { return nil }; return xaO2BcePurgeKeys(mapKeys(olel), olel, nil, badset, olel) }()
			nltb := func() any { if (oltb == nil) { return nil }; return xaO2BcePurgeKeys(mapKeys(oltb), oltb, true, badset, oltb) }()
			if (alEq(nlel, olel) && alEq(nltb, oltb)) {
				return benv
			} else {
				return xaO2BceEnvMk(
					xaO2BceEnvShad(benv),
					xaO2BceEnvTenv(benv),
					xaO2BceEnvGe0(benv),
					nlel,
					nltb,
					xaO2BceEnvMaxk(benv),
				)
			}
		}
	}
}

// Clears all direct `tenv`/`ge0`/`lelen`/`ltbnd`/`maxk` facts for newly bound/shadowed variable names in `benv`.
func xaO2BceClearNamesBenv(names any, benv any) any {
	if ((names == nil) || (pairp(names) == nil)) {
		return benv
	} else {
		x := alHead(names)
		nm := func() any {
			if symbolp(x) {
				return alStr(x)
			} else if stringp(x) {
				return x
			} else {
				return nil
			}
		}()
		if (nm == nil) {
			return xaO2BceClearNamesBenv(alTail(names), benv)
		} else {
			nshad := xaAvlPut(nm, true, xaO2BceEnvShad(benv))
			ntenv := xaAvlPut(nm, 0, xaO2BceEnvTenv(benv))
			nge0 := xaO2BceDelKey(xaO2BceEnvGe0(benv), nm)
			nlel := xaO2BceDelKey(xaO2BceEnvLelen(benv), nm)
			nltb := xaO2BceDelKey(xaO2BceEnvLtbnd(benv), nm)
			nmx := xaO2BceDelKey(xaO2BceEnvMaxk(benv), nm)
			return xaO2BceClearNamesBenv(alTail(names), xaO2BceEnvMk(nshad, ntenv, nge0, nlel, nltb, nmx))
		}
	}
}

// Soundly updates `benv` on lexical rebinding by clearing direct facts and purging relational bounds on shadowed names.
func xaO2BceShadowNamesBenv(names any, mset any, benv any) any {
	return xaO2BcePurgeTargetsBenv(names, xaO2BceClearNamesBenv(names, benv))
}

// Propagates gradual type, `ge0`, `lelen`, `ltbnd`, and `maxk` facts from an unmutated `let`/`let*` RHS
// into `cur-benv`.
func xaO2BceBindOneFact(vn any, rhs any, outerBenv any, curBenv any, tstate any, funs any, mset any) any {
	if (!(xaSbHasP(vn, mset) == nil)) {
		return curBenv
	} else {
		rt := xaTypInferVal(rhs, xaO2BceEnvTenv(outerBenv), tstate)
		ntenv := xaAvlPut(vn, rt, xaO2BceEnvTenv(curBenv))
		nge0 := func() any { if alTruthy(xaO2BceArgGe0P(rhs, outerBenv, funs, mset)) { return xaAvlPut(vn, true, xaO2BceEnvGe0(curBenv)) }; return xaO2BceEnvGe0(curBenv) }()
		ps := xaO2BceExprLelenPairs(rhs, outerBenv, funs, mset)
		nlel := xaO2BceAddLelenList(vn, ps, xaO2BceEnvLelen(curBenv))
		nltb := func() any {
			if (symbolp(rhs) && (xaSbHasP(alStr(rhs), mset) == nil)) {
				rhit := xaAvlGet(alStr(rhs), xaO2BceEnvLtbnd(outerBenv))
				if ((rhit == nil) || (alTail(rhit) == nil)) {
					return xaO2BceEnvLtbnd(curBenv)
				} else {
					return xaAvlPut(vn, alTail(rhit), xaO2BceEnvLtbnd(curBenv))
				}
			} else {
				return xaO2BceEnvLtbnd(curBenv)
			}
		}()
		nmx := func() any {
			if (numberp(rhs) && alTruthy(xaFixnumFits(rhs))) {
				return xaO2BceAddMaxk(vn, rhs, xaO2BceEnvMaxk(curBenv))
			} else if (symbolp(rhs) && (xaSbHasP(alStr(rhs), mset) == nil)) {
				mhit := xaAvlGet(alStr(rhs), xaO2BceEnvMaxk(outerBenv))
				if ((!(mhit == nil)) && numberp(alTail(mhit))) {
					return xaO2BceAddMaxk(vn, alTail(mhit), xaO2BceEnvMaxk(curBenv))
				} else {
					return xaO2BceEnvMaxk(curBenv)
				}
			} else {
				return xaO2BceEnvMaxk(curBenv)
			}
		}()
		return xaO2BceEnvMk(xaO2BceEnvShad(curBenv), ntenv, nge0, nlel, nltb, nmx)
	}
}

// Inserts every container variable from a list of `lelen` pairs into `vn`'s `lelen` entry.
func xaO2BceAddLelenList(vn any, ps any, lelen any) any {
	if (ps == nil) {
		return lelen
	} else {
		return xaO2BceAddLelenList(vn, alTail(ps), xaO2BceAddLelen(vn, alTail(alHead(ps)), lelen))
	}
}

// Counts occurrences of variable `nm` in a `let` binding list to guard against duplicate-binder unsoundness.
func xaO2BceCountBnd(bnds any, nm any, cnt any) any {
	if (bnds == nil) {
		return cnt
	} else if alEqual(alStr(xaMacBndVar(alHead(bnds))), nm) {
		return xaO2BceCountBnd(alTail(bnds), nm, (cnt + 1))
	} else {
		return xaO2BceCountBnd(alTail(bnds), nm, cnt)
	}
}

// Propagates BCE facts across all non-duplicate parallel `let` bindings.
func xaO2BceBindLetFacts(bnds any, allb any, outerBenv any, curBenv any, tstate any, funs any, mset any) any {
	if (bnds == nil) {
		return curBenv
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (pairp(alTail(b0)) == nil)) {
			return xaO2BceBindLetFacts(alTail(bnds), allb, outerBenv, curBenv, tstate, funs, mset)
		} else {
			vn := alStr(xaMacBndVar(b0))
			nb := func() any { if (xaO2BceCountBnd(allb, vn, 0) > 1) { return curBenv }; return xaO2BceBindOneFact(vn, nth(1, b0), outerBenv, curBenv, tstate, funs, mset) }()
			return xaO2BceBindLetFacts(alTail(bnds), allb, outerBenv, nb, tstate, funs, mset)
		}
	}
}

// Checks that a self-recursive call passes both bound parameter `j` and container parameter `k` unchanged
// and unshadowed.
func xaO2BceSelfPairOkP(args any, pnames any, j any, k any, pshad any) any {
	pnj := nth(j, pnames)
	pnk := nth(k, pnames)
	aj := nth(j, args)
	ak := nth(k, args)
	return (symbolp(aj) &&
		alEqual(alStr(aj), pnj) &&
		(xaSbHasP(pnj, pshad) == nil) &&
		symbolp(ak) &&
		alEqual(alStr(ak), pnk) &&
		(xaSbHasP(pnk, pshad) == nil))
}

// Retains only `(j . k)` `lelen` candidate pairs that a self-recursive call preserves unchanged.
func xaO2BceSelfFilterLelen(pairs any, args any, pnames any, pshad any, acc any) any {
	if (pairs == nil) {
		return reverse(acc)
	} else {
		pr := alHead(pairs)
		if alTruthy(xaO2BceSelfPairOkP(args, pnames, alHead(pr), alTail(pr), pshad)) {
			return xaO2BceSelfFilterLelen(alTail(pairs), args, pnames, pshad, alCons(pr, acc))
		} else {
			return xaO2BceSelfFilterLelen(alTail(pairs), args, pnames, pshad, acc)
		}
	}
}

// Filters `(j . k)` `lelen` candidate pairs against an external call site's proven `arg_j <= (len arg_k)` facts.
func xaO2BceFilterExtLelen(pairs any, args any, ptypes any, benv any, funs any, mset any, acc any) any {
	if (pairs == nil) {
		return reverse(acc)
	} else {
		pr := alHead(pairs)
		j := alHead(pr)
		k := alTail(pr)
		ak := nth(k, args)
		ok := alAnd(
			symbolp(ak),
			func() any {
				return func() any {
					vnm := alStr(ak)
					return alAnd(
						(!(alEqual(vnm, "t"))),
						func() any {
							return alAnd(
								(!(alEqual(vnm, "nil"))),
								func() any {
									return alAnd(
										(xaSbHasP(vnm, mset) == nil),
										func() any {
											return func() any {
												ps := xaO2BceExprLelenPairs(nth(j, args), benv, funs, mset)
												pt_k := func() any { if (ptypes == nil) { return 0 }; return nth(k, ptypes) }()
												return xaO2BceLelenMatchVkP(ps, vnm, pt_k, xaO2BceEnvTenv(benv))
											}()
										},
									)
								},
							)
						},
					)
				}()
			},
		)
		if alTruthy(ok) {
			return xaO2BceFilterExtLelen(alTail(pairs), args, ptypes, benv, funs, mset, alCons(pr, acc))
		} else {
			return xaO2BceFilterExtLelen(alTail(pairs), args, ptypes, benv, funs, mset, acc)
		}
	}
}

// Verifies an incremented loop index `i + k` is guarded by `i < (len ctr)` or `i < bound_j` for a proven `lelen` pair.
func xaO2BceSelfLelenUbP(ltb any, pshad any, ge0 any, lepairs any, pnames any) any {
	if (ltb == nil) {
		return nil
	} else {
		b := alHead(ltb)
		if alEq(alHead(b), alSym("len")) {
			if (alTruthy(xaStrInListP(alTail(b), pnames)) && (xaSbHasP(alTail(b), pshad) == nil)) {
				return true
			} else {
				return xaO2BceSelfLelenUbP(alTail(ltb), pshad, ge0, lepairs, pnames)
			}
		} else {
			bj := alTail(b)
			if ((xaSbHasP(bj, pshad) == nil) &&
				alTruthy(xaO2BceAvlTrue(bj, ge0)) &&
				alTruthy(xaO2BceHasPjInPairsP(bj, pnames, lepairs))) {
				return true
			} else {
				return xaO2BceSelfLelenUbP(alTail(ltb), pshad, ge0, lepairs, pnames)
			}
		}
	}
}

// Checks whether parameter name `pj` is the upper-bound variable of any active `(j . k)` `lelen` pair.
func xaO2BceHasPjInPairsP(pj any, pnames any, lepairs any) any {
	if (lepairs == nil) {
		return nil
	} else {
		pr := alHead(lepairs)
		if alEqual(nth(alHead(pr), pnames), pj) {
			return true
		} else {
			return xaO2BceHasPjInPairsP(pj, pnames, alTail(lepairs))
		}
	}
}

// Proves a self-recursive step `(fx+ i k)` (`1 <= k <= 1024`) stays `>= 0` without overflow because `i` is
// `ge0` and upper-bounded.
func xaO2BceSelfStepGe0P(arg any, pn any, pshad any, benv any, lepairs any, funs any, pnames any) any {
	if ((pairp(arg) == nil) || (symbolp(alHead(arg)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(arg))
		args := alTail(arg)
		if ((!(alEqual(xaListLen(args), 2))) || (xaO2BceUnshadBiP(hn, xaO2BceEnvShad(benv), funs) == nil)) {
			return nil
		} else if (alEqual(hn, "fx+") || alEqual(hn, "+")) {
			a0 := alHead(args)
			a1 := nth(1, args)
			k := func() any {
				if (symbolp(a0) && alEqual(alStr(a0), pn) && (xaSbHasP(pn, pshad) == nil)) {
					return a1
				} else if (symbolp(a1) && alEqual(alStr(a1), pn) && (xaSbHasP(pn, pshad) == nil)) {
					return a0
				} else {
					return nil
				}
			}()
			if (numberp(k) && (k >= 1) && (k <= 1024)) {
				lhit := xaAvlGet(pn, xaO2BceEnvLtbnd(benv))
				ge0 := xaO2BceEnvGe0(benv)
				return alAnd(
					(!(lhit == nil)),
					func() any {
						return alAnd(
							xaO2BceAvlTrue(pn, ge0),
							func() any {
								return xaO2BceSelfLelenUbP(alTail(lhit), pshad, ge0, lepairs, pnames)
							},
						)
					},
				)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Intersects `ge0` parameter flags on a self-recursive call, allowing unchanged pass-through, `>= 0` const,
// or guarded `i + k` steps.
func xaO2BceMergeSelfGe0(flags any, args any, pnames any, pshad any, benv any, lepairs any, funs any, acc any) any {
	if (flags == nil) {
		return reverse(acc)
	} else {
		flg := alHead(flags)
		if alEqual(flg, 0) {
			return xaO2BceMergeSelfGe0(
				alTail(flags),
				alTail(args),
				pnames,
				pshad,
				benv,
				lepairs,
				funs,
				alCons(0, acc),
			)
		} else {
			a0 := alHead(args)
			pn := alHead(pnames)
			ok := alOr(
				(symbolp(a0) && alEqual(alStr(a0), pn) && (xaSbHasP(pn, pshad) == nil)),
				func() any {
					return alOr(
						alAnd(
							numberp(a0),
							func() any {
								return alAnd((a0 >= 0), func() any { return xaFixnumFits(a0) })
							},
						),
						func() any {
							return xaO2BceSelfStepGe0P(a0, pn, pshad, benv, lepairs, funs, pnames)
						},
					)
				},
			)
			return xaO2BceMergeSelfGe0(
				alTail(flags),
				alTail(args),
				alTail(pnames),
				pshad,
				benv,
				lepairs,
				funs,
				alCons(func() any { if alTruthy(ok) { return 1 }; return 0 }(), acc),
			)
		}
	}
}

// Intersects `ge0` parameter flags on an external call site using `xa-o2-bce-arg-ge0-p`.
func xaO2BceMergeExtGe0(flags any, args any, benv any, funs any, mset any, acc any) any {
	if (flags == nil) {
		return reverse(acc)
	} else {
		flg := alHead(flags)
		if alEqual(flg, 0) {
			return xaO2BceMergeExtGe0(alTail(flags), alTail(args), benv, funs, mset, alCons(0, acc))
		} else {
			ok := xaO2BceArgGe0P(alHead(args), benv, funs, mset)
			return xaO2BceMergeExtGe0(
				alTail(flags),
				alTail(args),
				benv,
				funs,
				mset,
				alCons(func() any { if alTruthy(ok) { return 1 }; return 0 }(), acc),
			)
		}
	}
}

// Marks a function as escaped (first-class value or arity mismatch) in the BCE table, clearing all its
// range invariants.
func xaO2BceMarkEsc(nm any, tbl any) any {
	ent := xaSbGetVal(nm, tbl)
	if (ent == nil) {
		return tbl
	} else if alTruthy(nth(0, ent)) {
		return tbl
	} else {
		return xaSbPut(nm, []any{true, nth(1, ent), nil, nil}, tbl)
	}
}

// Return true if every flag in a BCE `ge0` flag list is already `0`.
func xaO2BceFlagsAllZeroP(fs any) any {
	if (fs == nil) {
		return true
	} else if alEqual(alHead(fs), 1) {
		return nil
	} else {
		return xaO2BceFlagsAllZeroP(alTail(fs))
	}
}

// Records a direct call site against the BCE table in `lelen`, `ge0`, or `both` mode for fixpoint convergence.
func xaO2BceRecordCall(hn any, args any, curfn any, mode any, benv any, pshad any, mset any, funs any, finfo any, tbl any) any {
	ent := xaSbGetVal(hn, tbl)
	if (ent == nil) {
		return tbl
	} else if alTruthy(nth(0, ent)) {
		return tbl
	} else {
		frec := xaSbGetVal(hn, funs)
		if (!(alEqual(xaListLen(args), nth(1, frec)))) {
			return xaO2BceMarkEsc(hn, tbl)
		} else {
			olel := nth(2, ent)
			oge0 := nth(3, ent)
			oseen := nth(1, ent)
			if (alTruthy(oseen) && (olel == nil) && alTruthy(xaO2BceFlagsAllZeroP(oge0))) {
				return tbl
			} else {
				fi := xaSbGetVal(hn, finfo)
				pnames := nth(0, fi)
				ptypes := nth(1, fi)
				if alEq(mode, alSym("both")) {
					nlel := func() any {
						if (olel == nil) {
							return nil
						} else if alEqual(hn, curfn) {
							return xaO2BceSelfFilterLelen(olel, args, pnames, pshad, nil)
						} else {
							return xaO2BceFilterExtLelen(olel, args, ptypes, benv, funs, mset, nil)
						}
					}()
					nge0 := func() any { if alEqual(hn, curfn) { return xaO2BceMergeSelfGe0(oge0, args, pnames, pshad, benv, nlel, funs, nil) }; return xaO2BceMergeExtGe0(oge0, args, benv, funs, mset, nil) }()
					nseen := alOr(oseen, func() any { return (!(alEqual(hn, curfn))) })
					return xaSbPut(hn, []any{nil, nseen, nlel, nge0}, tbl)
				} else if alEq(mode, alSym("lelen")) {
					nlel := func() any {
						if (olel == nil) {
							return nil
						} else if alEqual(hn, curfn) {
							return xaO2BceSelfFilterLelen(olel, args, pnames, pshad, nil)
						} else {
							return xaO2BceFilterExtLelen(olel, args, ptypes, benv, funs, mset, nil)
						}
					}()
					nseen := alOr(oseen, func() any { return (!(alEqual(hn, curfn))) })
					return xaSbPut(hn, []any{nil, nseen, nlel, oge0}, tbl)
				} else {
					nge0 := func() any { if alEqual(hn, curfn) { return xaO2BceMergeSelfGe0(oge0, args, pnames, pshad, benv, olel, funs, nil) }; return xaO2BceMergeExtGe0(oge0, args, benv, funs, mset, nil) }()
					nseen := alOr(oseen, func() any { return (!(alEqual(hn, curfn))) })
					return xaSbPut(hn, []any{nil, nseen, olel, nge0}, tbl)
				}
			}
		}
	}
}

// Pushes expressions paired with `(benv pshad)` onto the BCE call-site scanner stack.
func xaO2BcePushList(xs any, benv any, pshad any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaO2BcePushList(alTail(xs), benv, pshad, alCons([]any{alHead(xs), benv, pshad}, stk))
	}
}

// Pushes `and`/`or` operands onto the BCE stack, refining `benv` across short-circuiting left-to-right conditions.
func xaO2BcePushAndor(args any, isand any, benv any, pshad any, funs any, mset any, stk any) any {
	if (args == nil) {
		return stk
	} else if (alTail(args) == nil) {
		return alCons([]any{alHead(args), benv, pshad}, stk)
	} else {
		a0 := alHead(args)
		nb := xaO2BceNarrow(a0, isand, benv, funs, mset)
		return xaO2BcePushAndor(
			alTail(args),
			isand,
			nb,
			pshad,
			funs,
			mset,
			alCons([]any{a0, benv, pshad}, stk),
		)
	}
}

// Pushes `cond` clauses onto the BCE stack, refining each body with its test true and later clauses with
// earlier tests false.
func xaO2BcePushCond(cls any, benv any, pshad any, funs any, globs any, mset any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaO2BcePushCond(alTail(cls), benv, pshad, funs, globs, mset, stk)
		} else {
			tst := alHead(cl)
			cbody := alTail(cl)
			isdef := xaO2TfCondKwP(tst, xaO2BceEnvShad(benv), funs, globs)
			tbenv := func() any { if alTruthy(isdef) { return benv }; return xaO2BceNarrow(tst, true, benv, funs, mset) }()
			nbenv := func() any { if (alTruthy(isdef) || alTruthy(xaCondIsDefaultP(tst, xaAvlGet("t", xaO2BceEnvShad(benv))))) { return benv }; return xaO2BceNarrow(tst, nil, benv, funs, mset) }()
			s1 := xaO2BcePushList(cbody, tbenv, pshad, stk)
			s2 := func() any { if alTruthy(isdef) { return s1 }; return alCons([]any{tst, benv, pshad}, s1) }()
			return xaO2BcePushCond(alTail(cls), nbenv, pshad, funs, globs, mset, s2)
		}
	}
}

// Pushes `case` clause bodies onto the BCE call-site scanner stack.
func xaO2BcePushCase(cls any, benv any, pshad any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		s1 := func() any { if pairp(cl) { return xaO2BcePushList(alTail(cl), benv, pshad, stk) }; return stk }()
		return xaO2BcePushCase(alTail(cls), benv, pshad, s1)
	}
}

// Sequentially pushes `let*` RHSs, shadowing and propagating BCE facts into each subsequent binding and body.
func xaO2BcePushLetstar(bnds any, lbody any, benv any, pshad any, tstate any, funs any, mset any, stk any) any {
	if (bnds == nil) {
		return xaO2BcePushList(lbody, benv, pshad, stk)
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (pairp(alTail(b0)) == nil) || (symbolp(xaMacBndVar(b0)) == nil)) {
			return xaO2BcePushLetstar(alTail(bnds), lbody, benv, pshad, tstate, funs, mset, stk)
		} else {
			vsym := xaMacBndVar(b0)
			vn := alStr(vsym)
			rhs := nth(1, b0)
			s1 := alCons([]any{rhs, benv, pshad}, stk)
			b1 := xaO2BceShadowNamesBenv([]any{vsym}, mset, benv)
			nb0 := xaO2BceBindOneFact(vn, rhs, benv, b1, tstate, funs, mset)
			nb := xaO2BcePurgeTargetsBenv([]any{vn}, nb0)
			return xaO2BcePushLetstar(alTail(bnds), lbody, nb, xaAvlPut(vn, true, pshad), tstate, funs, mset, s1)
		}
	}
}

// Pushes only compound expressions and symbols present in `tbl` onto the BCE call-site scanner stack.
func xaO2BcePushListTbl(xs any, benv any, pshad any, tbl any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		x := alHead(xs)
		return xaO2BcePushListTbl(
			alTail(xs),
			benv,
			pshad,
			tbl,
			func() any { if (pairp(x) || (symbolp(x) && alTruthy(xaSbHasP(alStr(x), tbl)))) { return alCons([]any{x, benv, pshad}, stk) }; return stk }(),
		)
	}
}

// Explicit-stack BCE call-site scanner tracking flow-sensitive `>= 0` and `< (len c)` facts across `if`, `cond`,
// `and`/`or`, `let`/`let*`, and `while`.
func xaO2BceScanLoop(stk any, curfn any, mode any, tstate any, funs any, globs any, mset any, finfo any, tbl any) any {
	if (stk == nil) {
		return tbl
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, top)
		benv := nth(1, top)
		pshad := nth(2, top)
		shad := xaO2BceEnvShad(benv)
		if symbolp(expr) {
			nm := alStr(expr)
			if (alTruthy(xaSbHasP(nm, tbl)) && (xaSbHasP(nm, shad) == nil)) {
				return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, xaO2BceMarkEsc(nm, tbl))
			} else {
				return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
			}
		} else if (pairp(expr) == nil) {
			return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2BceScanLoop(
					xaO2BcePushListTbl(expr, benv, pshad, tbl, rem),
					curfn,
					mode,
					tstate,
					funs,
					globs,
					mset,
					finfo,
					tbl,
				)
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
				case alSym("if"):
					argc := xaListLen(args)
					if ((argc < 2) || (argc > 3)) {
						return xaO2BceScanLoop(
							xaO2BcePushListTbl(args, benv, pshad, tbl, rem),
							curfn,
							mode,
							tstate,
							funs,
							globs,
							mset,
							finfo,
							tbl,
						)
					} else {
						tst := alHead(args)
						s1 := func() any {
							if (argc == 3) {
								e2 := nth(2, args)
								if (pairp(e2) || (symbolp(e2) && alTruthy(xaSbHasP(alStr(e2), tbl)))) {
									return alCons([]any{e2, xaO2BceNarrow(tst, nil, benv, funs, mset), pshad}, rem)
								} else {
									return rem
								}
							} else {
								return rem
							}
						}()
						e1 := nth(1, args)
						s2 := func() any { if (pairp(e1) || (symbolp(e1) && alTruthy(xaSbHasP(alStr(e1), tbl)))) { return alCons([]any{e1, xaO2BceNarrow(tst, true, benv, funs, mset), pshad}, s1) }; return s1 }()
						return xaO2BceScanLoop(
							func() any { if (pairp(tst) || (symbolp(tst) && alTruthy(xaSbHasP(alStr(tst), tbl)))) { return alCons([]any{tst, benv, pshad}, s2) }; return s2 }(),
							curfn,
							mode,
							tstate,
							funs,
							globs,
							mset,
							finfo,
							tbl,
						)
					}
				case alSym("and"):
					return xaO2BceScanLoop(
						xaO2BcePushAndor(args, true, benv, pshad, funs, mset, rem),
						curfn,
						mode,
						tstate,
						funs,
						globs,
						mset,
						finfo,
						tbl,
					)
				case alSym("or"):
					return xaO2BceScanLoop(
						xaO2BcePushAndor(args, nil, benv, pshad, funs, mset, rem),
						curfn,
						mode,
						tstate,
						funs,
						globs,
						mset,
						finfo,
						tbl,
					)
				case alSym("cond"):
					return xaO2BceScanLoop(
						xaO2BcePushCond(args, benv, pshad, funs, globs, mset, rem),
						curfn,
						mode,
						tstate,
						funs,
						globs,
						mset,
						finfo,
						tbl,
					)
				case alSym("case"):
					s1 := func() any { if pairp(args) { return alCons([]any{alHead(args), benv, pshad}, xaO2BcePushCase(alTail(args), benv, pshad, rem)) }; return rem }()
					return xaO2BceScanLoop(s1, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
				case alSym("let"):
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(xaO2ScLetBndsOkP(alHead(args)) == nil)) {
						return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
					} else {
						bnds := alHead(args)
						bnames := xaO2LetBndNames(bnds, nil)
						b1 := xaO2BceShadowNamesBenv(bnames, mset, benv)
						nb0 := xaO2BceBindLetFacts(bnds, bnds, benv, b1, tstate, funs, mset)
						nb := xaO2BcePurgeTargetsBenv(bnames, nb0)
						s1 := xaO2BcePushListTbl(alTail(args), nb, xaSymSetAddList(bnames, pshad), tbl, rem)
						return xaO2BceScanLoop(
							xaO2BcePushListTbl(xaO2CollectRhss(bnds, nil), benv, pshad, tbl, s1),
							curfn,
							mode,
							tstate,
							funs,
							globs,
							mset,
							finfo,
							tbl,
						)
					}
				case alSym("let*"):
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
					} else {
						return xaO2BceScanLoop(
							xaO2BcePushLetstar(alHead(args), alTail(args), benv, pshad, tstate, funs, mset, rem),
							curfn,
							mode,
							tstate,
							funs,
							globs,
							mset,
							finfo,
							tbl,
						)
					}
				case alSym("mv-let"):
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(xaProperListP(alHead(args)) == nil) ||
						(xaO2ScAllSymsP(alHead(args)) == nil)) {
						return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
					} else {
						vars := alHead(args)
						nb := xaO2BceShadowNamesBenv(vars, mset, benv)
						s1 := alCons([]any{nth(1, args), benv, pshad}, xaO2BcePushListTbl(alTail(alTail(args)), nb, xaSymSetAddList(vars, pshad), tbl, rem))
						return xaO2BceScanLoop(s1, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
					}
				case alSym("lambda"):
					if ((pairp(args) == nil) ||
						(xaProperListP(alHead(args)) == nil) ||
						(xaO2ScAllSymsP(alHead(args)) == nil)) {
						return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
					} else {
						ps := alHead(args)
						nb := xaO2BceShadowNamesBenv(ps, mset, benv)
						return xaO2BceScanLoop(
							xaO2BcePushListTbl(alTail(args), nb, xaSymSetAddList(ps, pshad), tbl, rem),
							curfn,
							mode,
							tstate,
							funs,
							globs,
							mset,
							finfo,
							tbl,
						)
					}
				default:
					hn := alStr(hd)
					if ((alLen(hn) > 0) && (alAt(hn, 0) == 95)) {
						if alEqual(hn, "__xa_vec_lit") {
							return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
						} else if alEqual(hn, "__xa_while") {
							if (pairp(args) == nil) {
								return xaO2BceScanLoop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
							} else {
								s1 := xaO2BcePushListTbl(
									alTail(args),
									xaO2BceNarrow(alHead(args), true, benv, funs, mset),
									pshad,
									tbl,
									rem,
								)
								return xaO2BceScanLoop(
									alCons([]any{alHead(args), benv, pshad}, s1),
									curfn,
									mode,
									tstate,
									funs,
									globs,
									mset,
									finfo,
									tbl,
								)
							}
						} else if (alEqual(hn, "__xa_setq") || alEqual(hn, "__xa_uniq")) {
							return xaO2BceScanLoop(
								func() any { if pairp(alTail(args)) { return alCons([]any{nth(1, args), benv, pshad}, rem) }; return rem }(),
								curfn,
								mode,
								tstate,
								funs,
								globs,
								mset,
								finfo,
								tbl,
							)
						} else {
							tbl2 := func() any { if (alTruthy(xaSbHasP(hn, tbl)) && (xaSbHasP(hn, shad) == nil)) { return xaO2BceRecordCall(hn, args, curfn, mode, benv, pshad, mset, funs, finfo, tbl) }; return tbl }()
							return xaO2BceScanLoop(
								xaO2BcePushListTbl(args, benv, pshad, tbl2, rem),
								curfn,
								mode,
								tstate,
								funs,
								globs,
								mset,
								finfo,
								tbl2,
							)
						}
					} else {
						tbl2 := func() any { if (alTruthy(xaSbHasP(hn, tbl)) && (xaSbHasP(hn, shad) == nil)) { return xaO2BceRecordCall(hn, args, curfn, mode, benv, pshad, mset, funs, finfo, tbl) }; return tbl }()
						return xaO2BceScanLoop(
							xaO2BcePushListTbl(args, benv, pshad, tbl2, rem),
							curfn,
							mode,
							tstate,
							funs,
							globs,
							mset,
							finfo,
							tbl2,
						)
					}
				}
			}
		}
	}
}

// Generates all candidate `(bound-param-idx . ctr-param-idx)` `lelen` pairs for unmutated parameters of a
// `def-` function.
func xaO2BceSeedLelen(pnames any, ptypes any, idx any, allnames any, alltypes any, mset any, seen any, acc any) any {
	if (pnames == nil) {
		return reverse(acc)
	} else {
		pn := alHead(pnames)
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		okj := ((!(alEqual(pn, "nil"))) &&
			(!(alEqual(pn, "t"))) &&
			(xaSbHasP(pn, seen) == nil) &&
			(xaSbHasP(pn, mset) == nil) &&
			(alEqual(pt, 0) || alEqual(pt, 1)))
		nacc := func() any { if alTruthy(okj) { return xaO2BceSeedLelenK(idx, pn, allnames, alltypes, 0, mset, acc) }; return acc }()
		return xaO2BceSeedLelen(
			alTail(pnames),
			rpt,
			(idx + 1),
			allnames,
			alltypes,
			mset,
			xaAvlPut(pn, true, seen),
			nacc,
		)
	}
}

// Pairs candidate bound parameter `j` with every distinct unmutated container-compatible parameter `k`.
func xaO2BceSeedLelenK(j any, pnj any, klist any, ktypes any, k any, mset any, acc any) any {
	if (klist == nil) {
		return acc
	} else {
		pnk := alHead(klist)
		ptk := func() any { if (ktypes == nil) { return 0 }; return alHead(ktypes) }()
		rptk := func() any { if (ktypes == nil) { return nil }; return alTail(ktypes) }()
		okk := alAnd(
			(!(alEqual(j, k))),
			func() any {
				return alAnd(
					(!(alEqual(pnk, "nil"))),
					func() any {
						return alAnd(
							(!(alEqual(pnk, "t"))),
							func() any {
								return alAnd(
									(xaSbHasP(pnk, mset) == nil),
									func() any {
										return alOr(alEqual(ptk, 0), func() any { return xaO2BceCtrTypP(ptk) })
									},
								)
							},
						)
					},
				)
			},
		)
		return xaO2BceSeedLelenK(
			j,
			pnj,
			alTail(klist),
			rptk,
			(k + 1),
			mset,
			func() any { if alTruthy(okk) { return alCons(alCons(j, k), acc) }; return acc }(),
		)
	}
}

// Initializes per-parameter `ge0` candidate flags (`1` for unique unmutated `any`/`i64` params, `0` otherwise).
func xaO2BceSeedGe0(pnames any, ptypes any, mset any, seen any, acc any) any {
	if (pnames == nil) {
		return reverse(acc)
	} else {
		pn := alHead(pnames)
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		ok := ((!(alEqual(pn, "nil"))) &&
			(!(alEqual(pn, "t"))) &&
			(xaSbHasP(pn, seen) == nil) &&
			(xaSbHasP(pn, mset) == nil) &&
			(alEqual(pt, 0) || alEqual(pt, 1)))
		return xaO2BceSeedGe0(
			alTail(pnames),
			rpt,
			mset,
			xaAvlPut(pn, true, seen),
			alCons(func() any { if alTruthy(ok) { return 1 }; return 0 }(), acc),
		)
	}
}

// Returns `t` if any entry in a BCE `ge0` flag list is `1` (candidate non-negative parameter).
func xaO2BceAnyGe0P(flags any) any {
	if (flags == nil) {
		return nil
	} else if alEqual(alHead(flags), 1) {
		return true
	} else {
		return xaO2BceAnyGe0P(alTail(flags))
	}
}

// Seeds untraced, non-exported `defun-local` functions with initial `lelen` and `ge0` candidate invariants for BCE,
// skipping functions with no candidate facts and reusing precomputed `mres-tbl` entries when available.
func xaO2BceInitCandsWith(names any, mod any, hasexps any, expset any, tfn any, funs any, ftypes any, mresTbl any, finfo any, tbl any) any {
	if (names == nil) {
		return alCons(finfo, tbl)
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		if (frec == nil) {
			return xaO2BceInitCandsWith(
				alTail(names),
				mod,
				hasexps,
				expset,
				tfn,
				funs,
				ftypes,
				mresTbl,
				finfo,
				tbl,
			)
		} else {
			fid := alHead(frec)
			arity := nth(1, frec)
			params := nth(2, frec)
			body := nth(3, frec)
			lhit := xaSbGet(fn, xaCmodXcmlocals(mod))
			isloc := alAnd((!(lhit == nil)), func() any { return alTail(lhit) })
			isexp := (!(xaSbHasP(fn, expset) == nil))
			if ((isloc == nil) ||
				alTruthy(isexp) ||
				(fid <= 0) ||
				(arity <= 0) ||
				(body == nil) ||
				alTruthy(xaTraceMatchesP(tfn, fn)) ||
				alEqual(fn, "xa-std-lparen") ||
				alEqual(fn, "xa-std-rparen")) {
				return xaO2BceInitCandsWith(
					alTail(names),
					mod,
					hasexps,
					expset,
					tfn,
					funs,
					ftypes,
					mresTbl,
					finfo,
					tbl,
				)
			} else {
				mhit := xaSbGetVal(fn, mresTbl)
				mres := func() any { if (!(mhit == nil)) { return mhit }; return xaAnalyzeFnBodyWith(params, body) }()
				mset := nth(2, mres)
				pnames := xaParamNamesList(params, nil)
				fthit := xaSbGetVal(fn, ftypes)
				ptypes := func() any { if (fthit == nil) { return nil }; return alHead(fthit) }()
				le0 := xaO2BceSeedLelen(pnames, ptypes, 0, pnames, ptypes, mset, nil, nil)
				ge0 := xaO2BceSeedGe0(pnames, ptypes, mset, nil, nil)
				if ((le0 == nil) && (xaO2BceAnyGe0P(ge0) == nil)) {
					return xaO2BceInitCandsWith(
						alTail(names),
						mod,
						hasexps,
						expset,
						tfn,
						funs,
						ftypes,
						mresTbl,
						finfo,
						tbl,
					)
				} else {
					shad0 := xaSymSetAddList(params, nil)
					tenv0 := xaTypEnvBindParams(params, ptypes, nil)
					nfinfo := xaSbPut(fn, []any{pnames, ptypes, mset, shad0, tenv0}, finfo)
					ntbl := xaSbPut(fn, []any{nil, nil, le0, ge0}, tbl)
					return xaO2BceInitCandsWith(
						alTail(names),
						mod,
						hasexps,
						expset,
						tfn,
						funs,
						ftypes,
						mresTbl,
						nfinfo,
						ntbl,
					)
				}
			}
		}
	}
}

// Populates a function's entry `benv` `lelen` map from its currently proven `(j . k)` parameter pairs.
func xaO2BceSeedFnLelen(pairs any, pnames any, lelen any) any {
	if (pairs == nil) {
		return lelen
	} else {
		pr := alHead(pairs)
		return xaO2BceSeedFnLelen(
			alTail(pairs),
			pnames,
			xaO2BceAddLelen(nth(alHead(pr), pnames), nth(alTail(pr), pnames), lelen),
		)
	}
}

// Populates a function's entry `benv` `ge0` set from its currently proven `ge0` parameter flags.
func xaO2BceSeedFnGe0(pnames any, flags any, ge0 any) any {
	if ((pnames == nil) || (flags == nil)) {
		return ge0
	} else if alEqual(alHead(flags), 1) {
		return xaO2BceSeedFnGe0(alTail(pnames), alTail(flags), xaAvlPut(alHead(pnames), true, ge0))
	} else {
		return xaO2BceSeedFnGe0(alTail(pnames), alTail(flags), ge0)
	}
}

// Constructs a function's entry BCE environment (`benv`) combining parameter types with current
// inter-procedural `ge0`/`lelen` proofs.
func xaO2BceFnBenv0(fn any, funs any, ftypes any, tbl any, finfo any) any {
	fi := xaSbGetVal(fn, finfo)
	if (!(fi == nil)) {
		pnames := nth(0, fi)
		shad0 := nth(3, fi)
		tenv0 := nth(4, fi)
		ent := xaSbGetVal(fn, tbl)
		if ((ent == nil) || alTruthy(nth(0, ent))) {
			return xaO2BceEnvMk(shad0, tenv0, nil, nil, nil, nil)
		} else {
			ge0 := xaO2BceSeedFnGe0(pnames, nth(3, ent), nil)
			lelen := xaO2BceSeedFnLelen(nth(2, ent), pnames, nil)
			return xaO2BceEnvMk(shad0, tenv0, ge0, lelen, nil, nil)
		}
	} else {
		frec := xaSbGetVal(fn, funs)
		params := nth(2, frec)
		fthit := xaSbGetVal(fn, ftypes)
		ptypes := func() any { if (fthit == nil) { return nil }; return alHead(fthit) }()
		shad0 := xaSymSetAddList(params, nil)
		tenv0 := xaTypEnvBindParams(params, ptypes, nil)
		return xaO2BceEnvMk(shad0, tenv0, nil, nil, nil, nil)
	}
}

// Runs one BCE call-site/escape scan sweep across function bodies mentioning any BCE candidate, reusing `mres-tbl`.
func xaO2BceScanDefunsWith(names any, mode any, funs any, globs any, ftypes any, stypes any, finfo any, mresTbl any, tbl any) any {
	if (names == nil) {
		return tbl
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		body := nth(3, frec)
		if ((body == nil) || (xaO2BodyMentionsTblLoop(body, tbl) == nil)) {
			return xaO2BceScanDefunsWith(alTail(names), mode, funs, globs, ftypes, stypes, finfo, mresTbl, tbl)
		} else {
			params := nth(2, frec)
			fi := xaSbGetVal(fn, finfo)
			mset := func() any {
				if (!(fi == nil)) {
					return nth(2, fi)
				} else if (!(xaSbGetVal(fn, mresTbl) == nil)) {
					return nth(2, xaSbGetVal(fn, mresTbl))
				} else {
					return nth(2, xaAnalyzeFnBodyWith(params, body))
				}
			}()
			benv0 := xaO2BceFnBenv0(fn, funs, ftypes, tbl, finfo)
			tstate := []any{fn, ftypes, stypes, mset, alSym("sound"), funs}
			ntbl := xaO2BceScanLoop(
				xaO2BcePushList(body, benv0, nil, nil),
				fn,
				mode,
				tstate,
				funs,
				globs,
				mset,
				finfo,
				tbl,
			)
			return xaO2BceScanDefunsWith(alTail(names), mode, funs, globs, ftypes, stypes, finfo, mresTbl, ntbl)
		}
	}
}

// Executes one full BCE analysis sweep across all module functions and top-level forms with optional `mres-tbl`.
func xaO2BceRunPassWith(names any, tops any, mode any, funs any, globs any, ftypes any, stypes any, finfo any, mresTbl any, tbl any) any {
	t1 := xaO2BceScanDefunsWith(names, mode, funs, globs, ftypes, stypes, finfo, mresTbl, tbl)
	if ((tops == nil) || (xaO2BodyMentionsTblLoop(tops, t1) == nil)) {
		return t1
	} else {
		tmset := xaTypScanMsetLoop(tops, nil)
		benv0 := xaO2BceEnvMk(nil, nil, nil, nil, nil, nil)
		tstate := []any{"", ftypes, stypes, tmset, alSym("sound"), funs}
		return xaO2BceScanLoop(
			xaO2BcePushList(tops, benv0, nil, nil),
			"",
			mode,
			tstate,
			funs,
			globs,
			tmset,
			finfo,
			t1,
		)
	}
}

// Diffs two BCE summary tables over the function list and returns names whose entry-env facts (`esc`, `lelen`, `ge0`)
// actually changed (ignoring the `called` bit, which does not affect `xa-o2-bce-fn-benv0`).
func xaO2BceChangedNames(names any, t1 any, t2 any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		fn := alHead(names)
		h1 := xaSbGetVal(fn, t1)
		h2 := xaSbGetVal(fn, t2)
		if (alEqual(h1, h2) ||
			((!(h1 == nil)) &&
				(!(h2 == nil)) &&
				alEqual(nth(0, h1), nth(0, h2)) &&
				alEqual(nth(2, h1), nth(2, h2)) &&
				alEqual(nth(3, h1), nth(3, h2)))) {
			return xaO2BceChangedNames(alTail(names), t1, t2, acc)
		} else {
			return xaO2BceChangedNames(alTail(names), t1, t2, alCons(fn, acc))
		}
	}
}

// Iterates BCE inter-procedural analysis over only the dirty function subset (up to 64 rounds), reusing `mres-tbl`.
func xaO2BceFixptDirtyWith(allnames any, dirty any, mode any, round any, funs any, globs any, ftypes any, stypes any, finfo any, mresTbl any, tbl any) any {
	if (round >= 64) {
		return nil
	} else {
		ntbl := xaO2BceScanDefunsWith(dirty, mode, funs, globs, ftypes, stypes, finfo, mresTbl, tbl)
		ndirty := xaO2BceChangedNames(allnames, tbl, ntbl, nil)
		if (ndirty == nil) {
			return ntbl
		} else {
			return xaO2BceFixptDirtyWith(
				allnames,
				ndirty,
				mode,
				(round + 1),
				funs,
				globs,
				ftypes,
				stypes,
				finfo,
				mresTbl,
				ntbl,
			)
		}
	}
}

// Iterates `xa-o2-bce-run-pass-with` up to 64 rounds until inter-procedural `ge0`/`lelen` invariants stabilize.
func xaO2BceFixptWith(names any, tops any, mode any, round any, funs any, globs any, ftypes any, stypes any, finfo any, mresTbl any, tbl any) any {
	if (round >= 64) {
		return nil
	} else {
		ntbl := xaO2BceRunPassWith(names, tops, mode, funs, globs, ftypes, stypes, finfo, mresTbl, tbl)
		dirty := xaO2BceChangedNames(names, tbl, ntbl, nil)
		if (dirty == nil) {
			return ntbl
		} else {
			return xaO2BceFixptDirtyWith(
				names,
				dirty,
				mode,
				(round + 1),
				funs,
				globs,
				ftypes,
				stypes,
				finfo,
				mresTbl,
				ntbl,
			)
		}
	}
}

// Extracts parameter names whose finalized BCE `ge0` flag remained `1`.
func xaO2BceCollectGe0(pnames any, flags any, acc any) any {
	if ((pnames == nil) || (flags == nil)) {
		return reverse(acc)
	} else {
		return xaO2BceCollectGe0(
			alTail(pnames),
			alTail(flags),
			func() any { if alEqual(alHead(flags), 1) { return alCons(alHead(pnames), acc) }; return acc }(),
		)
	}
}

// Maps finalized `(bound-idx . ctr-idx)` BCE `lelen` pairs into `(bound-name . ctr-name)` pairs.
func xaO2BceCollectLelen(pnames any, pairs any, acc any) any {
	if (pairs == nil) {
		return reverse(acc)
	} else {
		pr := alHead(pairs)
		return xaO2BceCollectLelen(
			pnames,
			alTail(pairs),
			alCons(alCons(nth(alHead(pr), pnames), nth(alTail(pr), pnames)), acc),
		)
	}
}

// Builds the final `bcetbl` mapping called, non-escaped local functions to `(ge0-params . lelen-pairs)`.
func xaO2BceFinalize(names any, tbl any, finfo any, out any) any {
	if (names == nil) {
		return out
	} else {
		fn := alHead(names)
		ent := xaSbGetVal(fn, tbl)
		if (ent == nil) {
			return xaO2BceFinalize(alTail(names), tbl, finfo, out)
		} else if (alTruthy(nth(0, ent)) || (nth(1, ent) == nil)) {
			return xaO2BceFinalize(alTail(names), tbl, finfo, out)
		} else {
			pnames := nth(0, xaSbGetVal(fn, finfo))
			ge0s := xaO2BceCollectGe0(pnames, nth(3, ent), nil)
			lelens := xaO2BceCollectLelen(pnames, nth(2, ent), nil)
			if ((ge0s == nil) && (lelens == nil)) {
				return xaO2BceFinalize(alTail(names), tbl, finfo, out)
			} else {
				return xaO2BceFinalize(alTail(names), tbl, finfo, xaSbPut(fn, alCons(ge0s, lelens), out))
			}
		}
	}
}

// Top-level `-O2` inter-procedural BCE analysis reusing precomputed `expset` and `mres-tbl`.
func xaO2ComputeBcetblWith(mod any, hasexps any, expset any, mresTbl any) any {
	names := xaCmodXcmfunord(mod)
	funs := xaCmodXcmfuns(mod)
	globs := xaCmodXcmglobs(mod)
	tt := xaCmodTyptbl(mod)
	ftypes := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	stypes := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	sr := xaO2BceInitCandsWith(
		names,
		mod,
		hasexps,
		expset,
		xaCmodTraceFn(mod),
		funs,
		ftypes,
		mresTbl,
		nil,
		nil,
	)
	finfo := alHead(sr)
	tbl0 := alTail(sr)
	if (tbl0 == nil) {
		return nil
	} else {
		tops := xaCmodXcmtops(mod)
		tbl1 := xaO2BceFixptWith(
			names,
			tops,
			alSym("both"),
			0,
			funs,
			globs,
			ftypes,
			stypes,
			finfo,
			mresTbl,
			tbl0,
		)
		if (tbl1 == nil) {
			return nil
		} else {
			return xaO2BceFinalize(names, tbl1, finfo, nil)
		}
	}
}

// Single-pass bitmask-filtered FBIP candidate seeder populating `cons`, `vec`, `map`, and `rev` candidate tables
// simultaneously while reusing `fseed` and cached `mres-tbl`.
func xaO2FbipSeedAll(names any, mod any, funs any, hasexps any, expset any, fseed any, doC any, doR any, mresTbl any, c0 any, v0 any, m0 any, r0 any) any {
	if (names == nil) {
		return []any{c0, v0, m0, r0}
	} else {
		fn := alHead(names)
		if (xaFpCanSeedP(fn, mod, hasexps, expset) == nil) {
			return xaO2FbipSeedAll(
				alTail(names),
				mod,
				funs,
				hasexps,
				expset,
				fseed,
				doC,
				doR,
				mresTbl,
				c0,
				v0,
				m0,
				r0,
			)
		} else {
			frec := xaSbGetVal(fn, funs)
			arity := nth(1, frec)
			if alEqual(arity, 0) {
				return xaO2FbipSeedAll(
					alTail(names),
					mod,
					funs,
					hasexps,
					expset,
					fseed,
					doC,
					doR,
					mresTbl,
					c0,
					v0,
					m0,
					r0,
				)
			} else {
				params := nth(2, frec)
				body := nth(3, frec)
				mask := xaO2FbipBodyMaskLoop(body, fn, 0)
				needC := alAnd(doC, func() any { return ((mask & 3) == 3) })
				needV := ((mask & 5) == 5)
				needM := ((mask & 9) == 9)
				needR := alAnd(doR, func() any { return (!((mask & 16) == 0)) })
				if (alOr(
					needC,
					func() any {
						return alOr(needV, func() any { return alOr(needM, func() any { return needR }) })
					},
				) == nil) {
					return xaO2FbipSeedAll(
						alTail(names),
						mod,
						funs,
						hasexps,
						expset,
						fseed,
						doC,
						doR,
						mresTbl,
						c0,
						v0,
						m0,
						r0,
					)
				} else {
					mhit := xaSbGetVal(fn, mresTbl)
					mres := func() any { if (!(mhit == nil)) { return mhit }; return xaAnalyzeFnBodyWith(params, body) }()
					cset := nth(1, mres)
					mset := nth(2, mres)
					nc := func() any {
						if alTruthy(needC) {
							bs := xaO2BshadLoop(body, xaO2BshadNames(params, fseed))
							fres := xaO2LinInitFlags(fn, arity, params, 0, params, body, mset, cset, nil, nil, bs)
							if (fres == nil) {
								return c0
							} else {
								return xaSbPut(fn, []any{0, 0, alTail(fres)}, c0)
							}
						} else {
							return c0
						}
					}()
					nv := func() any {
						if alTruthy(needV) {
							fres := xaO2VlinInitFlags(fn, arity, params, 0, params, body, mset, cset, nil, funs, nil)
							if (fres == nil) {
								return v0
							} else {
								return xaSbPut(fn, []any{0, 0, alTail(fres)}, v0)
							}
						} else {
							return v0
						}
					}()
					nm := func() any {
						if alTruthy(needM) {
							fres := xaO2MlinInitFlags(fn, arity, params, 0, params, body, mset, cset, nil, funs, nil)
							if (fres == nil) {
								return m0
							} else {
								return xaSbPut(fn, []any{0, 0, alTail(fres)}, m0)
							}
						} else {
							return m0
						}
					}()
					nr := func() any {
						if alTruthy(needR) {
							fres := xaO2RlinInitFlags(fn, arity, params, 0, params, body, mset, cset, nil, nil)
							if (fres == nil) {
								return r0
							} else {
								return xaSbPut(fn, []any{0, 0, alTail(fres)}, r0)
							}
						} else {
							return r0
						}
					}()
					return xaO2FbipSeedAll(
						alTail(names),
						mod,
						funs,
						hasexps,
						expset,
						fseed,
						doC,
						doR,
						mresTbl,
						nc,
						nv,
						nm,
						nr,
					)
				}
			}
		}
	}
}

// Build union lookup table of all seeded FBIP candidates (`ccand`, `vcand`, `mcand`, `rcand`) for single-pass caller filtering.
func xaO2FbipUnionCands(names any, ccand any, vcand any, mcand any, rcand any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fn := alHead(names)
		if ((alTruthy(ccand) && alTruthy(xaSbHasP(fn, ccand))) ||
			(alTruthy(vcand) && alTruthy(xaSbHasP(fn, vcand))) ||
			(alTruthy(mcand) && alTruthy(xaSbHasP(fn, mcand))) ||
			(alTruthy(rcand) && alTruthy(xaSbHasP(fn, rcand)))) {
			return xaO2FbipUnionCands(alTail(names), ccand, vcand, mcand, rcand, xaSbPut(fn, true, acc))
		} else {
			return xaO2FbipUnionCands(alTail(names), ccand, vcand, mcand, rcand, acc)
		}
	}
}

// Pre-filter module functions once to those whose body mentions any FBIP candidate, avoiding up to 4 full-module AST scans.
func xaO2FbipFilterCallers(names any, funs any, unionTbl any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		body := func() any { if (frec == nil) { return nil }; return nth(3, frec) }()
		if ((!(body == nil)) && alTruthy(xaO2BodyMentionsTblLoop(body, unionTbl))) {
			return xaO2FbipFilterCallers(alTail(names), funs, unionTbl, alCons(fn, acc))
		} else {
			return xaO2FbipFilterCallers(alTail(names), funs, unionTbl, acc)
		}
	}
}

// FBIP linearity tables `(ctbl vtbl mtbl rtbl)` from unified single-pass seeding and caller pre-filtering, reusing the
// precomputed `fseed`/`mres-tbl`.
func xaO2LintblFbip(mod any, names any, funs any, tops any, hasexps any, expset any, fseed any, mresTbl any) any {
	doC := (xaO2LinOpsShadowedP(funs) == nil)
	doR := (xaO2RlinOpsShadowedP(funs) == nil)
	seeds := xaO2FbipSeedAll(names, mod, funs, hasexps, expset, fseed, doC, doR, mresTbl, nil, nil, nil, nil)
	ccand := nth(0, seeds)
	vcand := nth(1, seeds)
	mcand := nth(2, seeds)
	rcand := nth(3, seeds)
	nActive := alWrap((func() any { if (ccand == nil) { return 0 }; return 1 }() + alWrap((func() any { if (vcand == nil) { return 0 }; return 1 }() + alWrap((func() any { if (mcand == nil) { return 0 }; return 1 }() + func() any { if (rcand == nil) { return 0 }; return 1 }()))))))
	scanNames := func() any {
		if (nActive >= 2) {
			return xaO2FbipFilterCallers(
				names,
				funs,
				xaO2FbipUnionCands(names, ccand, vcand, mcand, rcand, nil),
				nil,
			)
		} else {
			return names
		}
	}()
	ctbl := func() any {
		if (ccand == nil) {
			return nil
		} else {
			t1 := xaO2LinScanDefuns(scanNames, mod, ccand)
			t2 := func() any { if ((tops == nil) || (xaO2BodyMentionsTblLoop(tops, t1) == nil)) { return t1 }; return xaO2LinScanLoop(xaPushExprsWith(nil, nil, tops), "", mod, t1) }()
			return xaO2LinFinalize(names, funs, t2, nil)
		}
	}()
	vtbl := func() any {
		if (vcand == nil) {
			return nil
		} else {
			t1 := xaO2VlinScanDefuns(scanNames, mod, vcand)
			t2 := func() any { if ((tops == nil) || (xaO2BodyMentionsTblLoop(tops, t1) == nil)) { return t1 }; return xaO2VlinScanLoop(xaO2RlinPush3(tops, nil, nil, nil), "", mod, t1) }()
			return xaO2VlinFinalize(names, funs, t2, nil)
		}
	}()
	mtbl := func() any {
		if (mcand == nil) {
			return nil
		} else {
			t1 := xaO2MlinScanDefuns(scanNames, mod, mcand)
			t2 := func() any { if ((tops == nil) || (xaO2BodyMentionsTblLoop(tops, t1) == nil)) { return t1 }; return xaO2MlinScanLoop(xaO2RlinPush3(tops, nil, nil, nil), "", mod, t1) }()
			return xaO2MlinFinalize(names, funs, t2, nil)
		}
	}()
	rtbl := func() any {
		if (rcand == nil) {
			return nil
		} else {
			t1 := xaO2RlinScanDefuns(scanNames, mod, rcand)
			t2 := func() any { if ((tops == nil) || (xaO2BodyMentionsTblLoop(tops, t1) == nil)) { return t1 }; return xaO2RlinScanLoop(xaO2RlinPush3(tops, nil, nil, nil), "", mod, t1) }()
			return xaO2VlinFinalize(names, funs, t2, nil)
		}
	}()
	return []any{ctbl, vtbl, mtbl, rtbl}
}

// `pmap-vec` worker running one independent `-O2` lintbl analysis: the FBIP tables, `noalloc`, `totaltbl`, the
// bounds-check table, or a no-op filler (`nil`) that keeps the wave at the pool's 4-task minimum.
func xaO2LintblTask(task any) any {
	tag := alHead(task)
	a := alTail(task)
	if alEq(tag, alSym("fbip")) {
		return xaO2LintblFbip(
			nth(0, a),
			nth(1, a),
			nth(2, a),
			nth(3, a),
			nth(4, a),
			nth(5, a),
			nth(6, a),
			nth(7, a),
		)
	} else if alEq(tag, alSym("na")) {
		return xaO2ComputeNoallocWith(nth(0, a), nth(1, a), nth(2, a))
	} else if alEq(tag, alSym("tt")) {
		return xaO2ComputeTotaltblWith(nth(0, a), nth(1, a))
	} else if alEq(tag, alSym("bce")) {
		return xaO2ComputeBcetblWith(nth(0, a), nth(1, a), nth(2, a), nth(3, a))
	} else {
		return nil
	}
}

// Builds the 7-table `-O2` inter-procedural analysis bundle (FBIP linearity, `noalloc`, `totaltbl`, `bcetbl`),
// using unified single-pass FBIP seeding and caller pre-filtering, precomputed `fseed`/`hasraw`/`mres-tbl`, and reusing
// `noalloc`/`totaltbl` when AST rewriting made no changes. The analyses are mutually independent, so non-sandbox
// modules with >=32 defs run them as one 4-task `pmap-vec` wave (in sequential order, so traps keep their precedence).
func xaO2ComputeLintblMres(mod any, reuse any, noalloc0 any, totaltbl0 any, fseed any, hasraw any, mresTbl any) any {
	names := xaCmodXcmfunord(mod)
	funs := xaCmodXcmfuns(mod)
	tops := xaCmodXcmtops(mod)
	exps := xaCmodXcmexports(mod)
	hasexps := ((exps == nil) == nil)
	expset := xaFpBuildExpSet(exps, nil)
	parP := ((xaCmodSandboxP(mod) == nil) && (xaListLen(names) >= 32))
	rv := func() any {
		if alTruthy(parP) {
			return pmapVec(
				xaO2LintblTask,
				[]any{
					[]any{alSym("fbip"), mod, names, funs, tops, hasexps, expset, fseed, mresTbl},
					func() any { if alTruthy(reuse) { return []any{alSym("nop")} }; return []any{alSym("na"), mod, hasraw, mresTbl} }(),
					func() any { if alTruthy(reuse) { return []any{alSym("nop")} }; return []any{alSym("tt"), mod, mresTbl} }(),
					[]any{alSym("bce"), mod, hasexps, expset, mresTbl},
				},
			)
		} else {
			return nil
		}
	}()
	fb := func() any { if alTruthy(parP) { return alAt(rv, 0) }; return xaO2LintblFbip(mod, names, funs, tops, hasexps, expset, fseed, mresTbl) }()
	ctbl := nth(0, fb)
	vtbl := nth(1, fb)
	mtbl := nth(2, fb)
	rtbl := nth(3, fb)
	noalloc := func() any {
		if alTruthy(reuse) {
			return noalloc0
		} else if alTruthy(parP) {
			return alAt(rv, 1)
		} else {
			return xaO2ComputeNoallocWith(mod, hasraw, mresTbl)
		}
	}()
	totaltbl := func() any {
		if alTruthy(reuse) {
			return totaltbl0
		} else if alTruthy(parP) {
			return alAt(rv, 2)
		} else {
			return xaO2ComputeTotaltblWith(mod, mresTbl)
		}
	}()
	bcetbl := func() any { if alTruthy(parP) { return alAt(rv, 3) }; return xaO2ComputeBcetblWith(mod, hasexps, expset, mresTbl) }()
	if ((ctbl == nil) &&
		(vtbl == nil) &&
		(mtbl == nil) &&
		(rtbl == nil) &&
		(noalloc == nil) &&
		(totaltbl == nil) &&
		(bcetbl == nil)) {
		return nil
	} else {
		return []any{ctbl, vtbl, mtbl, rtbl, noalloc, totaltbl, bcetbl}
	}
}

// Push all elements of a vector onto the depth-check worklist at depth `d`.
func xaAstDepthPushVec(v any, i any, d any, stk any) any {
	if (i < 0) {
		return stk
	} else {
		return xaAstDepthPushVec(v, alWrap((i - 1)), d, alCons(alCons(alAt(v, i), d), stk))
	}
}

// Walk a list spine iteratively at depth `d` (matching `rt_msg_encode`/`rt_w2p_enc_val` spine encoding),
// pushing nested pair/vector elements at depth `d + 1` onto `stk`.
func xaAstDepthScanList(xs any, d any, lim any, stk any) any {
	if pairp(xs) {
		hd := alHead(xs)
		if (pairp(hd) || vecp(hd)) {
			if (d >= lim) {
				return true
			} else {
				return xaAstDepthScanList(alTail(xs), d, lim, alCons(alCons(hd, alWrap((d + 1))), stk))
			}
		} else {
			return xaAstDepthScanList(alTail(xs), d, lim, stk)
		}
	} else if vecp(xs) {
		if (d >= lim) {
			return true
		} else {
			return xaAstDepthLoop(alCons(alCons(xs, alWrap((d + 1))), stk), lim)
		}
	} else {
		return xaAstDepthLoop(stk, lim)
	}
}

// Explicit-stack traversal checking whether an S-expression / vector tree exceeds `lim` IPC nesting depth.
func xaAstDepthLoop(stk any, lim any) any {
	if (stk == nil) {
		return nil
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		x := alHead(it)
		d := alTail(it)
		if (d > lim) {
			return true
		} else if pairp(x) {
			return xaAstDepthScanList(x, d, lim, rem)
		} else if vecp(x) {
			if (d >= lim) {
				return true
			} else {
				return xaAstDepthLoop(xaAstDepthPushVec(x, alWrap((alLen(x) - 1)), alWrap((d + 1)), rem), lim)
			}
		} else {
			return xaAstDepthLoop(rem, lim)
		}
	}
}

// Return true if `x` exceeds `lim` nesting depth (matching `pmap-vec` IPC's spine-iterative encoding).
func xaAstExceedsDepthP(x any, lim any) any {
	if (pairp(x) || vecp(x)) {
		return xaAstDepthLoop([]any{alCons(x, 0)}, lim)
	} else {
		return nil
	}
}

// Pushes element pairs of two equal-length vectors onto the AST equality worklist.
func xaAstEqualPushVec(a any, b any, i any, stk any) any {
	if (i < 0) {
		return stk
	} else {
		return xaAstEqualPushVec(a, b, alWrap((i - 1)), alCons(alCons(alVecRef(a, i), alVecRef(b, i)), stk))
	}
}

// Explicit-stack structural equality step for arbitrarily deep ASTs, avoiding runtime `equal`'s 512-level cap.
func xaAstEqualStep(a any, b any, stk any) any {
	if alEq(a, b) {
		if f64p(a) {
			if alEqual(a, b) {
				if (stk == nil) {
					return true
				} else {
					return xaAstEqualStep(alHead(alHead(stk)), alTail(alHead(stk)), alTail(stk))
				}
			} else {
				return nil
			}
		} else if (stk == nil) {
			return true
		} else {
			return xaAstEqualStep(alHead(alHead(stk)), alTail(alHead(stk)), alTail(stk))
		}
	} else if (pairp(a) && pairp(b)) {
		ha := alHead(a)
		hb := alHead(b)
		ta := alTail(a)
		tb := alTail(b)
		if alEq(ha, hb) {
			if f64p(ha) {
				if alEqual(ha, hb) {
					return xaAstEqualStep(ta, tb, stk)
				} else {
					return nil
				}
			} else {
				return xaAstEqualStep(ta, tb, stk)
			}
		} else if ((pairp(ha) && pairp(hb)) || (vecp(ha) && vecp(hb))) {
			if ((ta == nil) && (tb == nil)) {
				return xaAstEqualStep(ha, hb, stk)
			} else {
				return xaAstEqualStep(ha, hb, alCons(alCons(ta, tb), stk))
			}
		} else if (pairp(ha) || pairp(hb) || vecp(ha) || vecp(hb)) {
			return nil
		} else if alEqual(ha, hb) {
			return xaAstEqualStep(ta, tb, stk)
		} else {
			return nil
		}
	} else if (vecp(a) && vecp(b)) {
		na := alLen(a)
		if (!(na == alLen(b))) {
			return nil
		} else {
			nstk := xaAstEqualPushVec(a, b, alWrap((na - 1)), stk)
			if (nstk == nil) {
				return true
			} else {
				return xaAstEqualStep(alHead(alHead(nstk)), alTail(alHead(nstk)), alTail(nstk))
			}
		}
	} else if (pairp(a) || pairp(b) || vecp(a) || vecp(b)) {
		return nil
	} else if alEqual(a, b) {
		if (stk == nil) {
			return true
		} else {
			return xaAstEqualStep(alHead(alHead(stk)), alTail(alHead(stk)), alTail(stk))
		}
	} else {
		return nil
	}
}

// Structural equality for AST expressions and bodies of arbitrary depth without hitting `equal`'s 512-level cap.
func xaAstEqualP(a any, b any) any {
	return xaAstEqualStep(a, b, nil)
}

// Decide whether a function's 1-expression body may be inlined by `xa-o2-try-inline-ctor-acc` or `xa-typ-fn-returns-raw-i64-p`
// so `stub-funs` retains it verbatim for parallel `-O2` workers while stripping all other function bodies.
func xaO2RwKeepFrecP(frec any) any {
	body := nth(3, frec)
	if ((body == nil) || (!(alTail(body) == nil))) {
		return nil
	} else {
		b0 := alHead(body)
		if ((pairp(b0) == nil) || (symbolp(alHead(b0)) == nil)) {
			return nil
		} else {
			bh := alStr(alHead(b0))
			arity := nth(1, frec)
			params := nth(2, frec)
			if (alEqual(bh, "vec") ||
				alEqual(bh, "__xa_raw_f64_struct") ||
				alEqual(bh, "__xa_raw_i64_struct") ||
				alEqual(bh, "vec-ref") ||
				alEqual(bh, "__xa_raw_f64_ref") ||
				alEqual(bh, "__xa_raw_i64_ref")) {
				return (xaAstExceedsDepthP(body, 200) == nil)
			} else if (alEqual(arity, 1) &&
				pairp(params) &&
				symbolp(alHead(params)) &&
				(alTruthy(xaO2AdtAccBodyP(b0, alStr(alHead(params)), nil)) ||
					alTruthy(xaO2PredBodyP(b0, alStr(alHead(params)), nil)))) {
				return (xaAstExceedsDepthP(body, 200) == nil)
			} else {
				return nil
			}
		}
	}
}

// Build a compact stub function table for parallel `-O2` rewrite workers (keeping inlineable ctor/acc/pred bodies,
// stripping all other AST bodies to `(list 0)` so IPC never ships the full module AST to every worker).
func xaO2RwBuildStubs(names any, funs any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		if (frec == nil) {
			return xaO2RwBuildStubs(alTail(names), funs, acc)
		} else {
			stub := func() any {
				if alTruthy(xaO2RwKeepFrecP(frec)) {
					return frec
				} else {
					return []any{
						alHead(frec),
						nth(1, frec),
						nil,
						func() any { if (nth(3, frec) == nil) { return nil }; return []any{0} }(),
					}
				}
			}()
			return xaO2RwBuildStubs(alTail(names), funs, xaSbPut(fn, stub, acc))
		}
	}
}

// Precompute single-return status (`1` vs `2`) for every `noalloc0` function so parallel CSE never needs callee AST bodies.
func xaO2PrecomputeNoallocRetcnts(names any, noalloc0 any, funs any, globs any, retcnts any) any {
	if (names == nil) {
		return retcnts
	} else {
		fn := alHead(names)
		if (alTruthy(xaSbHasP(fn, noalloc0)) && (xaSbGetVal(fn, retcnts) == nil)) {
			v := func() any { if alTruthy(xaO2FunctionSingleRetP(fn, funs, globs, retcnts)) { return 1 }; return 2 }()
			return xaO2PrecomputeNoallocRetcnts(alTail(names), noalloc0, funs, globs, xaSbPut(fn, v, retcnts))
		} else {
			return xaO2PrecomputeNoallocRetcnts(alTail(names), noalloc0, funs, globs, retcnts)
		}
	}
}

// Partition functions into depth-safe `(fn frec mres)` items (<=200) for parallel `-O2` rewriting and `deep` names for sequential fallback.
func xaO2RwCollectItems(names any, funs any, mresTbl any, safe any, deep any) any {
	if (names == nil) {
		return alCons(reverse(safe), reverse(deep))
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		body := func() any { if (frec == nil) { return nil }; return nth(3, frec) }()
		if ((frec == nil) || (body == nil)) {
			return xaO2RwCollectItems(alTail(names), funs, mresTbl, safe, deep)
		} else if alTruthy(xaAstExceedsDepthP(body, 200)) {
			return xaO2RwCollectItems(alTail(names), funs, mresTbl, safe, alCons(fn, deep))
		} else {
			return xaO2RwCollectItems(
				alTail(names),
				funs,
				mresTbl,
				alCons([]any{fn, frec, xaSbGetVal(fn, mresTbl)}, safe),
				deep,
			)
		}
	}
}

// Worker running `-O2` AST rewrites over one chunk of `(fn frec mres)` items using compact `stub-funs` and computing
// updated `mres` in parallel; returns `(fn nfrec nmres)` or `(deep . fn)` for >200-deep rewritten bodies.
func xaO2RwChunkLoop(items any, stubs any, globs any, fseed any, tfn any, typtbl any, totaltbl0 any, noalloc0 any, fncaps any, hasraw any, retcnts any, utbl any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		it := alHead(items)
		fn := nth(0, it)
		frec := nth(1, it)
		mhit := nth(2, it)
		params := nth(2, frec)
		body := nth(3, frec)
		ft0 := func() any { if (typtbl == nil) { return nil }; return alHead(typtbl) }()
		fhit := xaSbGetVal(fn, ft0)
		ptypes := func() any { if (fhit == nil) { return nil }; return alHead(fhit) }()
		mset := nth(
			2,
			func() any { if (!(mhit == nil)) { return mhit }; return xaAnalyzeFnBodyWith(params, body) }(),
		)
		allowbig := xaO2RawI64CtorBodyP(fn, body, typtbl)
		tenv0 := xaTypEnvBindParams(params, ptypes, nil)
		sfenv0 := xaO2SfenvInitParams(params, ptypes, allowbig, mset, nil)
		ctxinfo := []any{
			fn,
			stubs,
			tfn,
			typtbl,
			totaltbl0,
			noalloc0,
			fncaps,
			globs,
			hasraw,
			retcnts,
			xaO2FnUniqNames(fn, params, body, utbl),
		}
		pseed := xaO2BshadNames(params, xaSymSetAddList(params, fseed))
		rw := xaO2RwFixptPseed(body, pseed, stubs, mset, globs, ctxinfo, tenv0, sfenv0, 0, nil)
		nbody := alHead(rw)
		fchg := alTail(rw)
		nacc := func() any {
			if alTruthy(fchg) {
				if alTruthy(xaAstExceedsDepthP(nbody, 200)) {
					return alCons(alCons(alSym("deep"), fn), acc)
				} else {
					nfrec := []any{nth(0, frec), nth(1, frec), params, nbody}
					nmres := xaAnalyzeFnBodyWith(params, nbody)
					return alCons([]any{fn, nfrec, nmres}, acc)
				}
			} else {
				return acc
			}
		}()
		return xaO2RwChunkLoop(
			alTail(items),
			stubs,
			globs,
			fseed,
			tfn,
			typtbl,
			totaltbl0,
			noalloc0,
			fncaps,
			hasraw,
			retcnts,
			utbl,
			nacc,
		)
	}
}

// `pmap-vec` worker entry rewriting one slice of functions under `-O2`.
func xaO2RwChunkWorker(task any) any {
	return xaO2RwChunkLoop(
		nth(0, task),
		nth(1, task),
		nth(2, task),
		nth(3, task),
		nth(4, task),
		nth(5, task),
		nth(6, task),
		nth(7, task),
		nth(8, task),
		nth(9, task),
		nth(10, task),
		nth(11, task),
		nil,
	)
}

// Split a name list into `k` contiguous slices for parallel `-O2` AST rewriting.
func xaO2SplitNamesLoop(names any, remk any, q any, r any, acc any) any {
	if (remk <= 0) {
		return reverse(acc)
	} else {
		sz := alWrap((q + func() any { if (r > 0) { return 1 }; return 0 }()))
		sp := xaTakeDrop(names, sz, nil)
		return xaO2SplitNamesLoop(
			alTail(sp),
			alWrap((remk - 1)),
			q,
			func() any { if (r > 0) { return alWrap((r - 1)) }; return 0 }(),
			alCons(alHead(sp), acc),
		)
	}
}

// Build a vector of parallel worker tasks from split `(fn frec mres)` chunks and compact `stub-funs`.
func xaO2MkRwTasksLoop(chunks any, stubs any, globs any, fseed any, tfn any, typtbl any, totaltbl0 any, noalloc0 any, fncaps any, hasraw any, retcnts any, utbl any, acc any) any {
	if (chunks == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaO2MkRwTasksLoop(
			alTail(chunks),
			stubs,
			globs,
			fseed,
			tfn,
			typtbl,
			totaltbl0,
			noalloc0,
			fncaps,
			hasraw,
			retcnts,
			utbl,
			alCons([]any{
				alHead(chunks),
				stubs,
				globs,
				fseed,
				tfn,
				typtbl,
				totaltbl0,
				noalloc0,
				fncaps,
				hasraw,
				retcnts,
				utbl,
			}, acc),
		)
	}
}

// Apply one worker's `(fn nfrec nmres)` updates onto `funs` and `mres`, collecting `(deep . fn)` names for sequential fallback.
func xaO2ApplyRwUpdatesMres(upds any, funs any, mres any, chg any, deep any) any {
	if (upds == nil) {
		return []any{funs, chg, deep, mres}
	} else {
		u := alHead(upds)
		if alEq(alHead(u), alSym("deep")) {
			return xaO2ApplyRwUpdatesMres(alTail(upds), funs, mres, true, alCons(alTail(u), deep))
		} else {
			fn := nth(0, u)
			nfrec := nth(1, u)
			wmr := nth(2, u)
			nmres := func() any { if (mres == nil) { return nil }; return xaSbPut(fn, wmr, mres) }()
			return xaO2ApplyRwUpdatesMres(alTail(upds), xaSbPut(fn, nfrec, funs), nmres, true, deep)
		}
	}
}

// Merge all parallel `-O2` worker update lists into `funs` and `mres` in deterministic chunk order.
func xaO2MergeRwVecMres(resVec any, idx any, n any, funs any, mres any, chg any, deep any) any {
	if (idx >= n) {
		return []any{funs, chg, reverse(deep), mres}
	} else {
		pr := xaO2ApplyRwUpdatesMres(alAt(resVec, idx), funs, mres, chg, deep)
		return xaO2MergeRwVecMres(resVec, alWrap((idx + 1)), n, nth(0, pr), nth(3, pr), nth(1, pr), nth(2, pr))
	}
}

// Run `-O2` AST rewrites across all functions (parallelizing via `pmap-vec` with compact `stub-funs` and 4/8/16 workers
// for non-sandbox modules with >=160 defs), reusing and updating `mres-tbl` and returning `(list funs chg mres1)`.
// The two paths are not interchangeable: the sequential loop lets later functions see earlier rewritten bodies (e.g.
// generated constructors/accessors), while workers see the original stubs, so moving this threshold changes `-O2` code.
func xaO2RwDefunsParMres(names any, funs any, globs any, fseed any, tfn any, typtbl any, totaltbl0 any, noalloc0 any, fncaps any, hasraw any, retcnts any, mresTbl any, sb any, utbl any) any {
	n := xaListLen(names)
	if ((sb == nil) && (n >= 160)) {
		pr := xaO2RwCollectItems(names, funs, mresTbl, nil, nil)
		safe := alHead(pr)
		deep0 := alTail(pr)
		ns := xaListLen(safe)
		if (ns < 80) {
			return xaO2RwDefunsLoopMres(
				names,
				funs,
				globs,
				fseed,
				tfn,
				typtbl,
				totaltbl0,
				noalloc0,
				fncaps,
				hasraw,
				retcnts,
				mresTbl,
				nil,
				utbl,
			)
		} else {
			stubs := xaO2RwBuildStubs(names, funs, nil)
			retcnts1 := func() any { if (noalloc0 == nil) { return retcnts }; return xaO2PrecomputeNoallocRetcnts(names, noalloc0, funs, globs, retcnts) }()
			nw := func() any {
				if (ns >= 640) {
					return 16
				} else if (ns >= 320) {
					return 8
				} else {
					return 4
				}
			}()
			chunks := xaO2SplitNamesLoop(safe, nw, alWrap(alDiv(ns, nw)), alMod(ns, nw), nil)
			tasks := xaO2MkRwTasksLoop(
				chunks,
				stubs,
				globs,
				fseed,
				tfn,
				typtbl,
				totaltbl0,
				noalloc0,
				fncaps,
				hasraw,
				retcnts1,
				utbl,
				nil,
			)
			resVec := pmapVec(xaO2RwChunkWorker, tasks)
			mr := xaO2MergeRwVecMres(resVec, 0, alLen(resVec), funs, mresTbl, nil, nil)
			funs1 := nth(0, mr)
			chg1 := nth(1, mr)
			deep := xaAppendFast(deep0, nth(2, mr))
			mres1 := nth(3, mr)
			if (deep == nil) {
				return []any{funs1, chg1, mres1}
			} else {
				return xaO2RwDefunsLoopMres(
					deep,
					funs1,
					globs,
					fseed,
					tfn,
					typtbl,
					totaltbl0,
					noalloc0,
					fncaps,
					hasraw,
					retcnts1,
					mres1,
					chg1,
					utbl,
				)
			}
		}
	} else {
		return xaO2RwDefunsLoopMres(
			names,
			funs,
			globs,
			fseed,
			tfn,
			typtbl,
			totaltbl0,
			noalloc0,
			fncaps,
			hasraw,
			retcnts,
			mresTbl,
			nil,
			utbl,
		)
	}
}

// Top-level `-O2` AST optimization driver reusing precomputed `mres0` (also after a stripping pass that left the function
// table and order untouched), optionally skipping redundant generic pre-check when callers already ran
// `xa-o2-precheck-types-with`, and returning `(list mod2 rwchg mres1)`.
func xaO2TransformModMresOpts(mod0 any, mres0 any, skipGchk any) any {
	tt0 := xaCmodTyptbl(mod0)
	st0 := func() any { if (tt0 == nil) { return nil }; return alHead(alTail(tt0)) }()
	notc := (!(xaNthSafe(6, xaCmodCflags(mod0)) == nil))
	hasgen0 := alOr(
		xaCmodStrictTypesP(mod0),
		func() any {
			return alAnd(
				(!(st0 == nil)),
				func() any {
					return alOr(
						xaSbHasP(" ?has_gen", st0),
						func() any {
							return alOr(
								alAnd(
									xaSbHasP(" ?has_ho_strong", st0),
									func() any {
										return ((!alTruthy(xaTypTableEmptyP(tt0))) || (xaCmodSandboxP(mod0) == nil))
									},
								),
								func() any {
									return alAnd(xaSbHasP(" ?has_ho", st0), func() any { return (!alTruthy(xaTypTableEmptyP(tt0))) })
								},
							)
						},
					)
				},
			)
		},
	)
	_gchk := func() any {
		if ((skipGchk == nil) &&
			(notc == nil) &&
			alTruthy(hasgen0) &&
			(xaSbHasP(" ?o2_transformed", st0) == nil)) {
			return xaInferTypesModOpts(xaInferFixparamsWith(mod0, mres0), true, nil)
		} else {
			return nil
		}
	}()
	mod := xaStripLetAnnMod(mod0)
	names := xaCmodXcmfunord(mod)
	funs0 := xaCmodXcmfuns(mod)
	sb := xaCmodSandboxP(mod)
	mr0 := func() any {
		if ((!(mres0 == nil)) &&
			(alEq(mod, mod0) || (alEq(funs0, xaCmodXcmfuns(mod0)) && alEq(names, xaCmodXcmfunord(mod0))))) {
			return mres0
		} else {
			return xaO2MresBuild(names, funs0, nil)
		}
	}()
	fseed := xaO2BshadFns(names, nil)
	totaltbl0 := xaO2ComputeTotaltblWith(mod, mr0)
	rwTotal := func() any {
		if alTruthy(notc) {
			tt := xaCmodTyptbl(mod)
			return xaO2TotalGuardFree(
				names,
				totaltbl0,
				func() any { if (tt == nil) { return nil }; return alHead(tt) }(),
				nil,
			)
		} else {
			return totaltbl0
		}
	}()
	hasraw := xaO2ModHasRawStructP(mod)
	sr0 := xaO2NoallocSeedWith(names, funs0, hasraw, mr0, nil, nil)
	noalloc0 := xaO2NoallocFixpt(alTail(sr0), funs0, alHead(sr0), hasraw)
	rwr := xaO2RwDefunsParMres(
		names,
		funs0,
		xaCmodXcmglobs(mod),
		fseed,
		xaCmodTraceFn(mod),
		func() any { if alTruthy(notc) { return nil }; return xaCmodTyptbl(mod) }(),
		rwTotal,
		noalloc0,
		xaCmodFncaps(mod),
		hasraw,
		xaNthSafe(5, xaCmodCflags(mod)),
		mr0,
		sb,
		xaCmodUtbl(mod),
	)
	nfuns := nth(0, rwr)
	rwchg := nth(1, rwr)
	mres1 := nth(2, rwr)
	v := alTail(alTail(alTail(mod)))
	mod1a := func() any { if alTruthy(rwchg) { return xaCmodWithV(mod, alPut(v, 0, nfuns)) }; return mod }()
	tt1 := xaCmodTyptbl(mod1a)
	st1 := func() any { if (tt1 == nil) { return nil }; return alHead(alTail(tt1)) }()
	mod1 := func() any { if ((!(st1 == nil)) && alTruthy(hasgen0)) { return xaCmodSetTyptbl(mod1a, []any{alHead(tt1), xaSbPut(" ?o2_transformed", true, st1)}) }; return mod1a }()
	lintbl := xaO2ComputeLintblMres(mod1, (rwchg == nil), noalloc0, totaltbl0, fseed, hasraw, mres1)
	mod2 := xaCmodSetLintbl(
		xaCmodSetO2(
			mod1,
			[]any{
				true,
				nil,
				xaCmodTyptbl(mod1),
				xaCmodCflags(mod1),
				xaCmodRetguard(mod1),
				xaCmodExtra(mod1),
			},
		),
		lintbl,
	)
	return []any{mod2, rwchg, mres1}
}

// Linear string membership test used when querying FBIP linear-ownership parameter lists.
func xaO2StrInListP(s string, xs XaCompAnaStrList) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(s, alHead(xs)) {
		return true
	} else {
		return xaO2StrInListP(s, alTail(xs))
	}
}

// Queries whether a function parameter is certified for FBIP in-place HAMT map updates in `lintbl`.
func xaO2ParamMlinP(fname any, pname any, mod any) any {
	mtbl := xaLintblMap(xaCmodLintbl(mod))
	if (mtbl == nil) {
		return nil
	} else {
		hit := xaSbGetVal(fname, mtbl)
		if (hit == nil) {
			return nil
		} else {
			return xaO2StrInListP(pname, hit)
		}
	}
}

// Queries whether a function parameter is certified for FBIP in-place destructive `reverse` in `lintbl`.
func xaO2ParamRlinP(fname any, pname any, mod any) any {
	rtbl := xaLintblRev(xaCmodLintbl(mod))
	if (rtbl == nil) {
		return nil
	} else {
		hit := xaSbGetVal(fname, rtbl)
		if (hit == nil) {
			return nil
		} else {
			return xaO2StrInListP(pname, hit)
		}
	}
}

// Enforces static `--caps` permission for a builtin during `-O2` precheck to match `-O1` codegen rejections.
func xaO2PreCapGuard(hname any, cspec any) any {
	if (cspec == nil) {
		return true
	} else {
		rc := xaOpRequiredCap(hname)
		if ((!(rc == nil)) && (xaCapAllowedP(rc, alTail(cspec)) == nil)) {
			panic(alCat("Capability error in codegen: ", alCat(hname, alCat(" requires capability ", rc))))
		} else {
			return true
		}
	}
}

// `xa-o2-pre-cap-guard` for a direct builtin call, using its call-site capability (`xa-op-call-required-cap`).
func xaO2PreCallCapGuard(hname any, args any, cspec any) any {
	if (cspec == nil) {
		return true
	} else {
		rc := xaOpCallRequiredCap(hname, args)
		if ((!(rc == nil)) && (xaCapAllowedP(rc, alTail(cspec)) == nil)) {
			panic(alCat("Capability error in codegen: ", alCat(hname, alCat(" requires capability ", rc))))
		} else {
			return true
		}
	}
}

// Validates `let`/`let*` binding lists are proper lists of 2-element `(sym expr)` pairs during `-O2` precheck.
func xaO2PreLetBndsOkP(bnds any) any {
	if (bnds == nil) {
		return true
	} else if (pairp(bnds) == nil) {
		return nil
	} else {
		b := alHead(bnds)
		if (pairp(b) &&
			alTruthy(xaProperListP(b)) &&
			symbolp(alHead(b)) &&
			pairp(alTail(b)) &&
			(alTail(alTail(b)) == nil)) {
			return xaO2PreLetBndsOkP(alTail(bnds))
		} else {
			return nil
		}
	}
}

// Queues `let*` RHSs and body with sequentially extended lexical scope for `-O2` precheck.
func xaO2PrePushLetstar(bnds any, body any, lex any, stk any) any {
	if (bnds == nil) {
		return xaPushExprsWith(lex, stk, body)
	} else {
		b := alHead(bnds)
		s1 := alCons(alCons(nth(1, b), lex), stk)
		return xaO2PrePushLetstar(alTail(bnds), body, xaAvlPut(alStr(alHead(b)), true, lex), s1)
	}
}

// Validates `cond` clauses and queues expressions up to the first unconditional catch-all (`t`/`else`/`otherwise`).
func xaO2PrePushCond(cls any, lex any, funs any, globs any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (xaProperListP(cl) == nil)) {
			panic("Malformed cond clause")
		} else {
			tst := alHead(cl)
			iscatch := alOr(
				(alEqual(tst, true) && (xaSbHasP("t", lex) == nil)),
				func() any {
					return alAnd(
						(alEqual(tst, alSym("else")) || alEqual(tst, alSym("otherwise"))),
						func() any {
							return xaO2TfCondKwP(tst, lex, funs, globs)
						},
					)
				},
			)
			if alTruthy(iscatch) {
				return xaPushExprsWith(lex, stk, alTail(cl))
			} else {
				return xaO2PrePushCond(alTail(cls), lex, funs, globs, xaPushExprsWith(lex, stk, cl))
			}
		}
	}
}

// Validates `case` clauses and queues bodies up to the first default arm (`else`/`t`) during `-O2` precheck.
func xaO2PrePushCase(cls any, lex any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (xaProperListP(cl) == nil)) {
			panic("Malformed case clause")
		} else {
			s1 := xaPushExprsWith(lex, stk, alTail(cl))
			if alTruthy(xaCaseIsDefHeadP(alHead(cl))) {
				return s1
			} else {
				return xaO2PrePushCase(alTail(cls), lex, s1)
			}
		}
	}
}

// Whitelist of compiler-synthesized internal range/paren/subtag helpers accepted by `-O2` precheck at fixed arities.
func xaO2PreSpecialCallP(hn any, argc any) any {
	return ((alEqual(hn, "xa-std-lparen") && alEqual(argc, 0)) ||
		(alEqual(hn, "xa-std-rparen") && alEqual(argc, 0)) ||
		(alEqual(hn, "__xa_plain_vec_p") && alEqual(argc, 1)) ||
		(alEqual(hn, "__xa_raw_f64_struct_p") && alEqual(argc, 3)) ||
		(alEqual(hn, "__xa_raw_i64_struct_p") && alEqual(argc, 3)) ||
		(alEqual(hn, "__xa_str_range_to_sym") && alEqual(argc, 3)) ||
		(alEqual(hn, "__xa_str_range_to_str") && alEqual(argc, 3)) ||
		(alEqual(hn, "__xa_slice_chk") && alEqual(argc, 3)) ||
		(alEqual(hn, "__xa_map_get_str_range") && alEqual(argc, 4)) ||
		(alEqual(hn, "__xa_str_range_eq") && alEqual(argc, 4)))
}

// Validates call arity (<=1030 args), capability permission, and binding existence for `-O2` == `-O1` error parity.
func xaO2PreCheckCall(hn any, args any, argc any, lex any, rem any, funs any, globs any, cspec any, intop any) any {
	if (alEqual(hn, "__xa_par_vec") ||
		alEqual(hn, "__xa_par_ref") ||
		alEqual(hn, "__xa_par_run") ||
		alEqual(hn, "__xa_future") ||
		alEqual(hn, "__xa_ffi_cb")) {
		_ac := func() any {
			if alEqual(hn, "__xa_par_vec") {
				return true
			} else if alEqual(hn, "__xa_par_ref") {
				return xaArityCheck(hn, alCons(2, 2), argc)
			} else if alEqual(hn, "__xa_ffi_cb") {
				xaO2PreCapGuard(hn, cspec)
				return xaArityCheck(hn, alCons(3, 3), argc)
			} else {
				return xaArityCheck(hn, alCons(1, 1), argc)
			}
		}()
		return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
	} else if (!(xaSbHasP(hn, lex) == nil)) {
		return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
	} else if alTruthy(xaO2PreSpecialCallP(hn, argc)) {
		return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
	} else {
		fhit := xaSbGet(hn, funs)
		if ((fhit == nil) == nil) {
			frec := alTail(fhit)
			ar := nth(1, frec)
			_ac := func() any { if (ar < 0) { return true }; return xaArityCheck(hn, alCons(ar, ar), argc) }()
			if (argc > 1030) {
				panic("Too many call arguments (max 1030)")
			} else {
				return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
			}
		} else {
			bn := xaBiName(hn)
			binfo := xaBuiltinInfo(bn)
			if ((binfo == nil) == nil) {
				_cg := xaO2PreCallCapGuard(bn, args, cspec)
				_ac := xaArityCheck(bn, xaBuiltinArityRange(bn, alHead(binfo)), argc)
				return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
			} else if (alEqual(hn, "t") || alEqual(hn, "nil")) {
				return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
			} else {
				panic(alCat("Unbound variable: ", hn))
			}
		}
	}
}

// Single-pass explicit-stack validator matching every `-O1` compile-time rejection before `-O2` DCE/folding
// can erase dead errors.
func xaO2PreLoop(stk any, funs any, globs any, cspec any, intop any) any {
	if (stk == nil) {
		return true
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		lex := alTail(top)
		if ((expr == nil) || numberp(expr) || stringp(expr) || alEq(expr, true)) {
			return xaO2PreLoop(rem, funs, globs, cspec, intop)
		} else if symbolp(expr) {
			nm := alStr(expr)
			if (alTruthy(xaSbHasP(nm, lex)) ||
				alEqual(nm, "t") ||
				alEqual(nm, "nil") ||
				alTruthy(xaSbHasP(nm, funs))) {
				return xaO2PreLoop(rem, funs, globs, cspec, intop)
			} else {
				bn := xaBiName(nm)
				if (!(xaBuiltinInfo(bn) == nil)) {
					_cg := xaO2PreCapGuard(bn, cspec)
					return xaO2PreLoop(rem, funs, globs, cspec, intop)
				} else {
					panic(alCat("Unbound variable: ", nm))
				}
			}
		} else if (pairp(expr) == nil) {
			return xaO2PreLoop(rem, funs, globs, cspec, intop)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			argc := xaChkPlen(args, 0)
			if (argc < 0) {
				panic("Malformed form: improper list")
			} else if (symbolp(hd) == nil) {
				return xaO2PreLoop(xaPushExprsWith(lex, rem, expr), funs, globs, cspec, intop)
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					if (!(argc == 1)) {
						panic("Malformed quote form")
					} else {
						return xaO2PreLoop(rem, funs, globs, cspec, intop)
					}
				case alSym("if"):
					if ((argc < 2) || (argc > 3)) {
						panic("Malformed if form")
					} else {
						return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
					}
				case alSym("let"):
					if ((argc < 1) || (xaO2PreLetBndsOkP(alHead(args)) == nil)) {
						panic("Malformed let form")
					} else {
						bnds := alHead(args)
						s1 := xaPushLetRhss(bnds, lex, rem)
						nlex := xaSymSetAddList(xaO2LetBndNames(bnds, nil), lex)
						return xaO2PreLoop(xaPushExprsWith(nlex, s1, alTail(args)), funs, globs, cspec, intop)
					}
				case alSym("let*"):
					if ((argc < 1) || (xaO2PreLetBndsOkP(alHead(args)) == nil)) {
						panic("Malformed let* form")
					} else {
						return xaO2PreLoop(xaO2PrePushLetstar(alHead(args), alTail(args), lex, rem), funs, globs, cspec, intop)
					}
				case alSym("mv-let"):
					if ((argc < 2) || (xaProperListP(alHead(args)) == nil)) {
						panic("Malformed mv-let form")
					} else {
						_idok := xaPureIdChk(alHead(args))
						pns := xaPureParamNames(alHead(args), nil)
						nlex := xaSymSetAddList(pns, lex)
						return xaO2PreLoop(
							alCons(alCons(nth(1, args), lex), xaPushExprsWith(nlex, rem, alTail(alTail(args)))),
							funs,
							globs,
							cspec,
							intop,
						)
					}
				case alSym("lambda"):
					if ((argc < 1) || (xaProperListP(alHead(args)) == nil)) {
						panic("Malformed lambda form")
					} else if (xaListLen(alHead(args)) > 1030) {
						panic("Too many function parameters (max 1030)")
					} else {
						_idok := xaPureIdChk(alHead(args))
						lh := xaParseLambdaHdr(args)
						pns := nth(1, lh)
						lbody := nth(4, lh)
						_lmc := func() any { if alTruthy(intop) { return xaAnalyzeFnBodyWith(xaAppendFast(pns, xaAvlKeysStk([]any{lex}, nil)), lbody) }; return nil }()
						if (alTruthy(intop) && ((alHead(_lmc) == nil) == nil)) {
							panic("Pure error: TAG_CELL mutable closure box is not supported")
						} else {
							nlex := xaSymSetAddList(pns, lex)
							return xaO2PreLoop(xaPushExprsWith(nlex, rem, lbody), funs, globs, cspec, intop)
						}
					}
				case alSym("case"):
					if (argc < 1) {
						panic("Malformed case form")
					} else {
						return xaO2PreLoop(
							xaO2PrePushCase(alTail(args), lex, alCons(alCons(alHead(args), lex), rem)),
							funs,
							globs,
							cspec,
							intop,
						)
					}
				case alSym("cond"):
					return xaO2PreLoop(xaO2PrePushCond(args, lex, funs, globs, rem), funs, globs, cspec, intop)
				case alSym("setq"):
					panic("Pure error: Alien is strictly pure; setq is not supported")
				case alSym("while"):
					panic("Pure error: Alien is strictly pure; while is not supported")
				case alSym("defvar"):
					panic("Pure error: Alien is strictly pure; defvar is not supported")
				case alSym("return-val"):
					return xaO2PreLoop(
						func() any { if pairp(args) { return alCons(alCons(alHead(args), lex), rem) }; return rem }(),
						funs,
						globs,
						cspec,
						intop,
					)
				case alSym("progn"), alSym("and"), alSym("or"), alSym("values"), alSym("with-arena"), alSym("catch-return"):
					return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
				default:
					hn := alStr(hd)
					if ((alLen(hn) > 0) && (alAt(hn, 0) == 95)) {
						if alEqual(hn, "__xa_vec_lit") {
							return xaO2PreLoop(rem, funs, globs, cspec, intop)
						} else if alEqual(hn, "__xa_contract_fail") {
							return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
						} else if alEqual(hn, "__xa_contract_nonnegative") {
							_ac := xaArityCheck(">=", alCons(2, 2), argc)
							return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
						} else if (alEqual(hn, "__xa_raw_f64_struct") || alEqual(hn, "__xa_raw_i64_struct")) {
							if (argc < 1) {
								panic(alCat("Malformed ", hn))
							} else {
								return xaO2PreLoop(xaPushExprsWith(lex, rem, alTail(args)), funs, globs, cspec, intop)
							}
						} else if (alEqual(hn, "__xa_raw_f64_ref") || alEqual(hn, "__xa_raw_i64_ref")) {
							if (!(argc == 2)) {
								panic(alCat("Malformed ", hn))
							} else {
								return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
							}
						} else if alEqual(hn, "__xa_plain_vec_p") {
							if (!(argc == 1)) {
								panic("Malformed __xa_plain_vec_p")
							} else {
								return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
							}
						} else if (alEqual(hn, "__xa_raw_f64_struct_p") || alEqual(hn, "__xa_raw_i64_struct_p")) {
							if (!(argc == 3)) {
								panic(alCat("Malformed ", hn))
							} else {
								return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
							}
						} else if alEqual(hn, "__xa_lam_ret") {
							if ((!(argc == 1)) || (stringp(alHead(args)) == nil)) {
								panic("Malformed __xa_lam_ret")
							} else {
								return xaO2PreLoop(rem, funs, globs, cspec, intop)
							}
						} else if alEqual(hn, "__xa_setq") {
							if ((!(argc == 2)) || (symbolp(alHead(args)) == nil)) {
								panic("Malformed __xa_setq form")
							} else {
								vnm := alStr(alHead(args))
								if (xaSbHasP(vnm, lex) == nil) {
									panic(alCat("Pure error: __xa_setq requires unboxed local slot: ", vnm))
								} else {
									return xaO2PreLoop(alCons(alCons(nth(1, args), lex), rem), funs, globs, cspec, intop)
								}
							}
						} else if alEqual(hn, "__xa_uniq") {
							if ((argc < 2) || (argc > 3)) {
								panic("Malformed __xa_uniq form")
							} else {
								return xaO2PreLoop(alCons(alCons(nth(1, args), lex), rem), funs, globs, cspec, intop)
							}
						} else if alEqual(hn, "__xa_while") {
							if (argc < 1) {
								panic("Malformed __xa_while form")
							} else {
								return xaO2PreLoop(xaPushExprsWith(lex, rem, args), funs, globs, cspec, intop)
							}
						} else {
							return xaO2PreCheckCall(hn, args, argc, lex, rem, funs, globs, cspec, intop)
						}
					} else {
						return xaO2PreCheckCall(hn, args, argc, lex, rem, funs, globs, cspec, intop)
					}
				}
			}
		}
	}
}

// Validates parameter counts (<=1030), form shapes, `TAG_CELL` bans, and bodies for all module functions in
// `-O2` precheck, reusing precomputed `mres-tbl` entries when available.
func xaO2PreCheckDefunsWith(names any, funs any, globs any, cspec any, mresTbl any) any {
	if (names == nil) {
		return true
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		if (frec == nil) {
			return xaO2PreCheckDefunsWith(alTail(names), funs, globs, cspec, mresTbl)
		} else {
			params := nth(2, frec)
			body := nth(3, frec)
			if (body == nil) {
				return xaO2PreCheckDefunsWith(alTail(names), funs, globs, cspec, mresTbl)
			} else if (xaListLen(params) > 1030) {
				panic("Too many function parameters (max 1030)")
			} else if ((xaProperListP(params) == nil) ||
				(xaO2ScAllSymsP(params) == nil) ||
				(xaProperListP(body) == nil)) {
				panic(alCat("Malformed defun form: ", fn))
			} else {
				mhit := xaSbGetVal(fn, mresTbl)
				mc := func() any { if (!(mhit == nil)) { return mhit }; return xaAnalyzeFnBodyWith(params, body) }()
				if ((alHead(mc) == nil) == nil) {
					panic("Pure error: TAG_CELL mutable closure box is not supported")
				} else {
					lex0 := xaSymSetAddList(params, nil)
					_ok := xaO2PreLoop(xaPushExprsWith(lex0, nil, body), funs, globs, cspec, nil)
					return xaO2PreCheckDefunsWith(alTail(names), funs, globs, cspec, mresTbl)
				}
			}
		}
	}
}

// Seed -O2 pre-check function table with (extern-c ...) declarations so FFI calls validate arity cleanly.
func xaO2PreSeedFfiExterns(exts any, funs any) any {
	if (exts == nil) {
		return funs
	} else {
		d := alHead(exts)
		anm := xaFfiExtAlienName(d)
		ar := xaFfiListLen(xaFfiExtParams(d))
		return xaO2PreSeedFfiExterns(alTail(exts), xaSbPut(anm, []any{nil, ar}, funs))
	}
}

// Entry point running `-O1`-equivalent compile-time validation reusing precomputed `mres-tbl`.
func xaO2PrecheckModWith(mod any, mresTbl any) any {
	gord := xaCmodXcmglobord(mod)
	if (!(gord == nil)) {
		panic(alCat("Pure error: mutable globals are not supported: ", alTail(alHead(gord))))
	} else {
		ffi := xaCmodFfi(mod)
		exts := func() any { if pairp(ffi) { return alHead(ffi) }; return nil }()
		funs := xaO2PreSeedFfiExterns(exts, xaCmodXcmfuns(mod))
		globs := xaCmodXcmglobs(mod)
		cspec := xaCmodCaps(mod)
		_ok1 := xaO2PreCheckDefunsWith(xaCmodXcmfunord(mod), funs, globs, cspec, mresTbl)
		_ok2 := xaO2PreLoop(xaPushExprsWith(nil, nil, xaCmodXcmtops(mod)), funs, globs, cspec, true)
		return mod
	}
}

// Verifies a function has unique non-reserved parameter names and 1–4 `f64`-typed parameters for `$f64` ABI
// eligibility.
func xaO2F64abiCountF64(params any, ptypes any, seen any, nf64 any) any {
	if (params == nil) {
		return ((nf64 >= 1) && (nf64 <= 4))
	} else {
		p := alStr(alHead(params))
		if (alEqual(p, "nil") || alEqual(p, "t") || (!(xaSbHasP(p, seen) == nil))) {
			return nil
		} else {
			pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
			rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
			if alEqual(pt, "f64") {
				if (nf64 >= 4) {
					return nil
				} else {
					return xaO2F64abiCountF64(alTail(params), rpt, xaAvlPut(p, true, seen), (nf64 + 1))
				}
			} else {
				return xaO2F64abiCountF64(alTail(params), rpt, xaAvlPut(p, true, seen), nf64)
			}
		}
	}
}

// Initializes `kenv` (`f64` vs `gpr` register class) and `tenv` from a function's formal parameters.
func xaO2F64abiBindParams(params any, ptypes any, kenv any, tenv any) any {
	if (params == nil) {
		return alCons(kenv, tenv)
	} else {
		p := alStr(alHead(params))
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		return xaO2F64abiBindParams(
			alTail(params),
			rpt,
			xaAvlPut(
				p,
				func() any { if alEqual(pt, "f64") { return alSym("f64") }; return alSym("gpr") }(),
				kenv,
			),
			xaAvlPut(p, pt, tenv),
		)
	}
}

// Returns the field count (1–6) if a concrete struct uses unboxed raw-f64 layout, else `0`.
func xaO2F64abiStRawF64Nf(st any, stypes any) any {
	if alTruthy(xaTypStypesGenericP(st, stypes)) {
		return 0
	} else {
		rec := xaTypStypesRec(st, stypes)
		if (rec == nil) {
			return 0
		} else {
			nf := alHead(rec)
			if ((nf >= 1) && (nf <= 6) && alTruthy(xaTypAllF64FieldsP(alTail(rec)))) {
				return nf
			} else {
				return 0
			}
		}
	}
}

// Recognizes 1-arg generated `__xa_raw_f64_ref` struct accessors and returns `(struct-type . field-idx)`
// for inline `$f64` lowering.
func xaO2F64abiRawAccFnInfo(hn any, funs any, ftypes any, stypes any) any {
	frec := xaSbGetVal(hn, funs)
	if (frec == nil) {
		return nil
	} else {
		ps := nth(2, frec)
		bd := nth(3, frec)
		if (pairp(ps) && (alTail(ps) == nil) && pairp(bd) && (alTail(bd) == nil)) {
			b0 := alHead(bd)
			if (pairp(b0) && symbolp(alHead(b0)) && alEqual(xaListLen(alTail(b0)), 2)) {
				bh := alStr(alHead(b0))
				ba0 := nth(1, b0)
				ci := nth(2, b0)
				if (alEqual(bh, "__xa_raw_f64_ref") &&
					symbolp(ba0) &&
					alEqual(alStr(ba0), alStr(alHead(ps))) &&
					numberp(ci) &&
					(ci >= 1) &&
					(ci <= 6)) {
					fthit := xaSbGetVal(hn, ftypes)
					pt := func() any { if (fthit == nil) { return 0 }; return alHead(fthit) }()
					if (stringp(pt) && (xaO2F64abiStRawF64Nf(pt, stypes) >= ci)) {
						return alCons(pt, ci)
					} else {
						return nil
					}
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Infers an expression's gradual type during `$f64` dual-entry ABI verification.
func xaO2F64abiExprTyp(expr any, tenv any, ftypes any, stypes any, funs any, fn any) any {
	return xaTypEval(expr, tenv, nil, []any{fn, ftypes, stypes, nil, alSym("sound"), funs})
}

// Verifies an expression evaluates to a tagged fixnum in a GPR during `$f64` ABI checking.
func xaO2F64abiFixexprP(expr any, kenv any, tenv any, ftypes any, stypes any, funs any, fn any) any {
	if (numberp(expr) && alTruthy(xaFixnumFits(expr))) {
		return true
	} else if symbolp(expr) {
		nm := alStr(expr)
		return (alEqual(alTail(xaAvlGet(nm, kenv)), alSym("gpr")) && alEqual(alTail(xaAvlGet(nm, tenv)), 1))
	} else {
		return alEqual(xaO2F64abiExprTyp(expr, tenv, ftypes, stypes, funs, fn), 1)
	}
}

// Verifies a GPR argument expression matches a `$f64` callee's non-`f64` parameter type.
func xaO2F64abiGprArgOkP(arg any, pt any, kenv any, tenv any, ftypes any, stypes any, funs any, fn any) any {
	if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
		return true
	} else if alEqual(pt, 1) {
		return xaO2F64abiFixexprP(arg, kenv, tenv, ftypes, stypes, funs, fn)
	} else {
		at := xaO2F64abiExprTyp(arg, tenv, ftypes, stypes, funs, fn)
		if alEqual(pt, "vec") {
			return alOr(
				alEqual(at, "vec"),
				func() any {
					return alAnd(xaTypIsStructP(at), func() any { return (!(xaTypStypesRec(at, stypes) == nil)) })
				},
			)
		} else if alEqual(pt, "list") {
			return (alEqual(at, "list") ||
				alEqual(at, "pair") ||
				(arg == nil) ||
				(pairp(arg) &&
					symbolp(alHead(arg)) &&
					alEqual(alStr(alHead(arg)), "quote") &&
					(nth(1, arg) == nil)))
		} else {
			return alEqual(at, pt)
		}
	}
}

// Pushes a list of subexpressions onto the `$f64` ABI check worklist without native recursion.
func xaO2F64abiPushExprs(xs any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaO2F64abiPushExprs(alTail(xs), alCons(alHead(xs), stk))
	}
}

// Explicit-stack verifier confirming every queued expression evaluates to an unboxed `f64` under `$f64` ABI rules.
func xaO2F64abiAllF64Loop(stk any, kenv any, tenv any, ftypes any, stypes any, funs any, fn any, curset any) any {
	if (stk == nil) {
		return true
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if symbolp(expr) {
			if alEq(alTail(xaAvlGet(alStr(expr), kenv)), alSym("f64")) {
				return xaO2F64abiAllF64Loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset)
			} else {
				return nil
			}
		} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			args := alTail(expr)
			argc := xaListLen(args)
			if (!(xaSbHasP(hn, kenv) == nil)) {
				return nil
			} else if (alEqual(hn, "progn") || alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "cond")) {
				if alEqual(xaO2F64abiExprTyp(expr, tenv, ftypes, stypes, funs, fn), "f64") {
					return xaO2F64abiAllF64Loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset)
				} else {
					return nil
				}
			} else if (alEqual(hn, "if") && alEqual(argc, 3)) {
				return xaO2F64abiAllF64Loop(
					xaO2F64abiPushExprs(alTail(args), rem),
					kenv,
					tenv,
					ftypes,
					stypes,
					funs,
					fn,
					curset,
				)
			} else {
				frec := xaSbGetVal(hn, funs)
				if (!(frec == nil)) {
					if (alEqual(argc, nth(1, frec)) &&
						(alTruthy(xaSbHasP(hn, curset)) || (!(xaO2F64abiRawAccFnInfo(hn, funs, ftypes, stypes) == nil)))) {
						return xaO2F64abiAllF64Loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset)
					} else {
						return nil
					}
				} else if ((argc >= 2) && (alEqual(hn, "+") || alEqual(hn, "-") || alEqual(hn, "*") || alEqual(hn, "/"))) {
					return xaO2F64abiAllF64Loop(
						xaO2F64abiPushExprs(args, rem),
						kenv,
						tenv,
						ftypes,
						stypes,
						funs,
						fn,
						curset,
					)
				} else if ((alEqual(argc, 1) && (alEqual(hn, "f64") || alEqual(hn, "f64sqrt"))) ||
					(alEqual(argc, 2) &&
						(alEqual(hn, "f64+") || alEqual(hn, "f64-") || alEqual(hn, "f64*") || alEqual(hn, "f64/"))) ||
					(alEqual(argc, 2) &&
						alEqual(hn, "__xa_raw_f64_ref") &&
						numberp(nth(1, args)) &&
						(nth(1, args) >= 1) &&
						(nth(1, args) <= xaO2F64abiStRawF64Nf(xaO2F64abiExprTyp(alHead(args), tenv, ftypes, stypes, funs, fn), stypes))) ||
					(alEqual(argc, 2) &&
						(alEqual(hn, "f64-vec-ref") || alEqual(hn, "at")) &&
						alEqual(xaO2F64abiExprTyp(alHead(args), tenv, ftypes, stypes, funs, fn), "f64-vec"))) {
					return xaO2F64abiAllF64Loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset)
				} else {
					return nil
				}
			}
		}
	}
}

// Verifies every expression in an argument list evaluates to an unboxed `f64` under `$f64` ABI rules.
func xaO2F64abiAllF64P(args any, kenv any, tenv any, ftypes any, stypes any, funs any, fn any, curset any) any {
	return xaO2F64abiAllF64Loop(args, kenv, tenv, ftypes, stypes, funs, fn, curset)
}

// Verifies a vector or struct type is boxed (not a raw-f64/raw-i64 struct) so `vec-ref`/`at` stays
// allocation-free in `$f64` bodies.
func xaO2F64abiNonrawVecP(at any, stypes any, hasraw any) any {
	if alEqual(at, "vec") {
		return (hasraw == nil)
	} else if (stringp(at) && alTruthy(xaTypIsStructP(at))) {
		if alTruthy(xaTypStypesGenericP(at, stypes)) {
			return true
		} else {
			rec := xaTypStypesRec(at, stypes)
			if (rec == nil) {
				return nil
			} else {
				nf := alHead(rec)
				if (nf < 0) {
					return true
				} else {
					return (!((nf >= 1) &&
						(nf <= 6) &&
						(alTruthy(xaTypAllF64FieldsP(alTail(rec))) || alTruthy(xaTypAllI64FieldsP(alTail(rec))))))
				}
			}
		}
	} else {
		return nil
	}
}

// Decides whether an expression produces an unboxed `f64` (`xmm`) value under the `$f64` ABI rules.
func xaO2F64abiIsF64ExprP(expr any, kenv any, tenv any, ftypes any, stypes any, funs any, fn any, curset any) any {
	return xaO2F64abiAllF64Loop([]any{expr}, kenv, tenv, ftypes, stypes, funs, fn, curset)
}

// Builtins that execute strictly in GPRs without boxing or clobbering `$f64` dual-entry invariants.
func xaO2F64abiGprBiP(hn any, args any, argc any, kenv any, tenv any, ftypes any, stypes any, funs any, fn any, hasraw any) any {
	if alEqual(argc, 1) {
		return xaStrIn(
			hn,
			"fx-",
			"not",
			"null",
			"car",
			"cdr",
			"pairp",
			"symbolp",
			"stringp",
			"numberp",
			"vecp",
			"__xa_plain_vec_p",
			"mapp",
			"slicep",
			"f64p",
			"i64-vecp",
			"f64-vecp",
			"f32-vecp",
			"i32-vecp",
			"u8-vecp",
			"string-length",
			"vec-len",
			"f64-vec-len",
			"i64-vec-len",
			"f32-vec-len",
			"i32-vec-len",
			"u8-vec-len",
			"u8-vec-sum",
			"slice-len",
			"len",
		)
	} else if alEqual(argc, 2) {
		return alOr(
			xaStrIn(
				hn,
				"fx+",
				"fx-",
				"fx*",
				"fx/",
				"fxmod",
				"fxand",
				"fxor",
				"fxxor",
				"fxshl",
				"fxshr",
				"fx<",
				"fx>",
				"fx<=",
				"fx>=",
				"fx=",
				"eq",
				"u8-vec-ref",
				"i32-vec-ref",
				"char-code-at",
				"byte",
			),
			func() any {
				return alOr(
					alAnd(
						alEqual(hn, "vec-ref"),
						func() any {
							return func() any {
								at := xaO2F64abiExprTyp(alHead(args), tenv, ftypes, stypes, funs, fn)
								return xaO2F64abiNonrawVecP(at, stypes, hasraw)
							}()
						},
					),
					func() any {
						return alAnd(
							alEqual(hn, "at"),
							func() any {
								return func() any {
									at := xaO2F64abiExprTyp(alHead(args), tenv, ftypes, stypes, funs, fn)
									return alOr(
										xaStrIn(at, "u8-vec", "i32-vec", "str", "slice", "list", "pair"),
										func() any {
											return xaO2F64abiNonrawVecP(at, stypes, hasraw)
										},
									)
								}()
							},
						)
					},
				)
			},
		)
	} else {
		return (alEqual(argc, 3) && alEqual(hn, "u8-vec-find"))
	}
}

// Pushes expressions with uniform demand (`f64`/`gpr`/`cond`/`stmt`) onto the `$f64` ABI body checker stack.
func xaO2F64abiPushAll(xs any, dem any, tail any, kenv any, tenv any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaO2F64abiPushAll(
			alTail(xs),
			dem,
			tail,
			kenv,
			tenv,
			alCons([]any{alHead(xs), dem, tail, kenv, tenv}, stk),
		)
	}
}

// Pushes a sequence onto the `$f64` ABI stack, demanding `stmt` for intermediate forms and `dem` for the final form.
func xaO2F64abiPushSeq(xs any, dem any, tail any, kenv any, tenv any, stk any) any {
	if (xs == nil) {
		return stk
	} else if (alTail(xs) == nil) {
		return alCons([]any{alHead(xs), dem, tail, kenv, tenv}, stk)
	} else {
		return xaO2F64abiPushSeq(
			alTail(xs),
			dem,
			tail,
			kenv,
			tenv,
			alCons([]any{alHead(xs), alSym("stmt"), nil, kenv, tenv}, stk),
		)
	}
}

// Pushes `and`/`or` operands onto the `$f64` ABI stack with `cond` demand on prefix tests.
func xaO2F64abiPushAndor(xs any, dem any, kenv any, tenv any, stk any) any {
	if (xs == nil) {
		return stk
	} else if (alTail(xs) == nil) {
		return alCons([]any{alHead(xs), dem, nil, kenv, tenv}, stk)
	} else {
		return xaO2F64abiPushAndor(
			alTail(xs),
			dem,
			kenv,
			tenv,
			alCons([]any{alHead(xs), alSym("cond"), nil, kenv, tenv}, stk),
		)
	}
}

// Validates `cond` clauses for `$f64` ABI, requiring an unconditional default clause when `dem` is `f64`.
func xaO2F64abiPushCond(cls any, dem any, tail any, kenv any, tenv any, stk any, hasdef any) any {
	if (cls == nil) {
		if (alEq(dem, alSym("f64")) && (hasdef == nil)) {
			return nil
		} else {
			return alCons(true, stk)
		}
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return nil
		} else {
			isdef := xaCondIsDefaultP(alHead(cl), xaAvlGet("t", kenv))
			s1 := xaO2F64abiPushSeq(alTail(cl), dem, tail, kenv, tenv, stk)
			s2 := func() any { if alTruthy(isdef) { return s1 }; return alCons([]any{alHead(cl), alSym("cond"), nil, kenv, tenv}, s1) }()
			return xaO2F64abiPushCond(
				alTail(cls),
				dem,
				tail,
				kenv,
				tenv,
				s2,
				alOr(hasdef, func() any { return alAnd(isdef, func() any { return (alTail(cls) == nil) }) }),
			)
		}
	}
}

// Classifies parallel `let` bindings into `f64` vs `gpr` register classes and queues their RHSs for `$f64`
// ABI checking.
func xaO2F64abiBindLet(bnds any, okv any, otenv any, ckv any, ctenv any, stk any, ftypes any, stypes any, funs any, fn any, curset any) any {
	if (bnds == nil) {
		return []any{ckv, ctenv, stk}
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) ||
			(symbolp(alHead(b)) == nil) ||
			(pairp(alTail(b)) == nil) ||
			(!(alTail(alTail(b)) == nil))) {
			return nil
		} else {
			vnm := alStr(alHead(b))
			if (alEqual(vnm, "nil") || alEqual(vnm, "t")) {
				return nil
			} else {
				rhs := nth(1, b)
				isf := xaO2F64abiIsF64ExprP(rhs, okv, otenv, ftypes, stypes, funs, fn, curset)
				rdem := func() any { if alTruthy(isf) { return alSym("f64") }; return alSym("gpr") }()
				rt := func() any { if alTruthy(isf) { return "f64" }; return xaO2F64abiExprTyp(rhs, otenv, ftypes, stypes, funs, fn) }()
				return xaO2F64abiBindLet(
					alTail(bnds),
					okv,
					otenv,
					xaAvlPut(vnm, rdem, ckv),
					xaAvlPut(vnm, rt, ctenv),
					alCons([]any{rhs, rdem, nil, okv, otenv}, stk),
					ftypes,
					stypes,
					funs,
					fn,
					curset,
				)
			}
		}
	}
}

// Sequentially classifies `let*` bindings into `f64` vs `gpr` register classes and queues their RHSs.
func xaO2F64abiBindLetstar(bnds any, ckv any, ctenv any, stk any, ftypes any, stypes any, funs any, fn any, curset any) any {
	if (bnds == nil) {
		return []any{ckv, ctenv, stk}
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) ||
			(symbolp(alHead(b)) == nil) ||
			(pairp(alTail(b)) == nil) ||
			(!(alTail(alTail(b)) == nil))) {
			return nil
		} else {
			vnm := alStr(alHead(b))
			if (alEqual(vnm, "nil") || alEqual(vnm, "t")) {
				return nil
			} else {
				rhs := nth(1, b)
				isf := xaO2F64abiIsF64ExprP(rhs, ckv, ctenv, ftypes, stypes, funs, fn, curset)
				rdem := func() any { if alTruthy(isf) { return alSym("f64") }; return alSym("gpr") }()
				rt := func() any { if alTruthy(isf) { return "f64" }; return xaO2F64abiExprTyp(rhs, ctenv, ftypes, stypes, funs, fn) }()
				return xaO2F64abiBindLetstar(
					alTail(bnds),
					xaAvlPut(vnm, rdem, ckv),
					xaAvlPut(vnm, rt, ctenv),
					alCons([]any{rhs, rdem, nil, ckv, ctenv}, stk),
					ftypes,
					stypes,
					funs,
					fn,
					curset,
				)
			}
		}
	}
}

// Validates and queues arguments to a `$f64` ABI callee, demanding `f64` or type-checked `gpr` per parameter.
func xaO2F64abiPushCallArgs(args any, ptypes any, kenv any, tenv any, stk any, ftypes any, stypes any, funs any, fn any) any {
	if (args == nil) {
		return alCons(true, stk)
	} else {
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		if alEqual(pt, "f64") {
			return xaO2F64abiPushCallArgs(
				alTail(args),
				rpt,
				kenv,
				tenv,
				alCons([]any{alHead(args), alSym("f64"), nil, kenv, tenv}, stk),
				ftypes,
				stypes,
				funs,
				fn,
			)
		} else if alTruthy(xaO2F64abiGprArgOkP(alHead(args), pt, kenv, tenv, ftypes, stypes, funs, fn)) {
			return xaO2F64abiPushCallArgs(
				alTail(args),
				rpt,
				kenv,
				tenv,
				alCons([]any{alHead(args), alSym("gpr"), nil, kenv, tenv}, stk),
				ftypes,
				stypes,
				funs,
				fn,
			)
		} else {
			return nil
		}
	}
}

// Explicit-stack verifier confirming a function body can execute completely unboxed under the `$f64`
// dual-entry calling convention.
func xaO2F64abiBodyLoop(stk any, fn any, arity any, ftypes any, stypes any, funs any, curset any, hasraw any) any {
	if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, it)
		dem := nth(1, it)
		tail := nth(2, it)
		kenv := nth(3, it)
		tenv := nth(4, it)
		if ((expr == nil) || alEq(expr, true)) {
			if alEq(dem, alSym("f64")) {
				return nil
			} else {
				return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
			}
		} else if numberp(expr) {
			if ((!(alEq(dem, alSym("f64")))) && alTruthy(xaFixnumFits(expr))) {
				return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
			} else {
				return nil
			}
		} else if symbolp(expr) {
			nm := alStr(expr)
			khit := xaAvlGet(nm, kenv)
			if (khit == nil) {
				if ((!(alEq(dem, alSym("f64")))) && (alEqual(nm, "t") || alEqual(nm, "nil"))) {
					return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
				} else {
					return nil
				}
			} else {
				kd := alTail(khit)
				if alEq(kd, alSym("f64")) {
					if (alEq(dem, alSym("f64")) || alEq(dem, alSym("stmt"))) {
						return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
					} else {
						return nil
					}
				} else if alEq(dem, alSym("f64")) {
					return nil
				} else {
					return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
				}
			}
		} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			args := alTail(expr)
			argc := xaListLen(args)
			if alEqual(hn, "quote") {
				if alEq(dem, alSym("f64")) {
					return nil
				} else {
					qv := alHead(args)
					if ((qv == nil) || symbolp(qv) || (numberp(qv) && alTruthy(xaFixnumFits(qv)))) {
						return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
					} else {
						return nil
					}
				}
			} else if alEqual(hn, "if") {
				if (alEq(dem, alSym("f64")) && (!(alEqual(argc, 3)))) {
					return nil
				} else if ((argc < 2) || (argc > 3)) {
					return nil
				} else {
					s1 := func() any { if alEqual(argc, 3) { return alCons([]any{nth(2, args), dem, tail, kenv, tenv}, rem) }; return rem }()
					s2 := alCons([]any{nth(1, args), dem, tail, kenv, tenv}, s1)
					s3 := alCons([]any{alHead(args), alSym("cond"), nil, kenv, tenv}, s2)
					return xaO2F64abiBodyLoop(s3, fn, arity, ftypes, stypes, funs, curset, hasraw)
				}
			} else if alEqual(hn, "progn") {
				if (args == nil) {
					if alEq(dem, alSym("f64")) {
						return nil
					} else {
						return xaO2F64abiBodyLoop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw)
					}
				} else {
					return xaO2F64abiBodyLoop(
						xaO2F64abiPushSeq(args, dem, tail, kenv, tenv, rem),
						fn,
						arity,
						ftypes,
						stypes,
						funs,
						curset,
						hasraw,
					)
				}
			} else if (alEqual(hn, "and") || alEqual(hn, "or")) {
				if alEq(dem, alSym("f64")) {
					return nil
				} else {
					ad := func() any { if alEq(dem, alSym("stmt")) { return alSym("cond") }; return dem }()
					return xaO2F64abiBodyLoop(
						xaO2F64abiPushAndor(args, ad, kenv, tenv, rem),
						fn,
						arity,
						ftypes,
						stypes,
						funs,
						curset,
						hasraw,
					)
				}
			} else if alEqual(hn, "cond") {
				cr := xaO2F64abiPushCond(args, dem, tail, kenv, tenv, rem, nil)
				if (cr == nil) {
					return nil
				} else {
					return xaO2F64abiBodyLoop(alTail(cr), fn, arity, ftypes, stypes, funs, curset, hasraw)
				}
			} else if alEqual(hn, "let") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return nil
				} else {
					lr := xaO2F64abiBindLet(alHead(args), kenv, tenv, kenv, tenv, rem, ftypes, stypes, funs, fn, curset)
					if (lr == nil) {
						return nil
					} else {
						return xaO2F64abiBodyLoop(
							xaO2F64abiPushSeq(alTail(args), dem, tail, nth(0, lr), nth(1, lr), nth(2, lr)),
							fn,
							arity,
							ftypes,
							stypes,
							funs,
							curset,
							hasraw,
						)
					}
				}
			} else if alEqual(hn, "let*") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return nil
				} else {
					lr := xaO2F64abiBindLetstar(alHead(args), kenv, tenv, rem, ftypes, stypes, funs, fn, curset)
					if (lr == nil) {
						return nil
					} else {
						return xaO2F64abiBodyLoop(
							xaO2F64abiPushSeq(alTail(args), dem, tail, nth(0, lr), nth(1, lr), nth(2, lr)),
							fn,
							arity,
							ftypes,
							stypes,
							funs,
							curset,
							hasraw,
						)
					}
				}
			} else if (!(xaSbHasP(hn, kenv) == nil)) {
				return nil
			} else {
				cfrec := xaSbGetVal(hn, funs)
				if (!(cfrec == nil)) {
					if (!(alEqual(argc, nth(1, cfrec)))) {
						return nil
					} else if (alTruthy(xaSbHasP(hn, curset)) && (alEq(dem, alSym("f64")) || alEq(dem, alSym("stmt")))) {
						cfhit := xaSbGetVal(hn, ftypes)
						cpt := func() any { if (cfhit == nil) { return nil }; return alHead(cfhit) }()
						pr := xaO2F64abiPushCallArgs(args, cpt, kenv, tenv, rem, ftypes, stypes, funs, fn)
						if (pr == nil) {
							return nil
						} else {
							return xaO2F64abiBodyLoop(alTail(pr), fn, arity, ftypes, stypes, funs, curset, hasraw)
						}
					} else {
						rai := xaO2F64abiRawAccFnInfo(hn, funs, ftypes, stypes)
						if (alEq(dem, alSym("f64")) &&
							(!(rai == nil)) &&
							alTruthy(xaO2F64abiGprArgOkP(alHead(args), alHead(rai), kenv, tenv, ftypes, stypes, funs, fn))) {
							return xaO2F64abiBodyLoop(
								alCons([]any{alHead(args), alSym("gpr"), nil, kenv, tenv}, rem),
								fn,
								arity,
								ftypes,
								stypes,
								funs,
								curset,
								hasraw,
							)
						} else {
							return nil
						}
					}
				} else if alEq(dem, alSym("f64")) {
					if (alEqual(argc, 1) && alEqual(hn, "f64sqrt")) {
						return xaO2F64abiBodyLoop(
							alCons([]any{alHead(args), alSym("f64"), nil, kenv, tenv}, rem),
							fn,
							arity,
							ftypes,
							stypes,
							funs,
							curset,
							hasraw,
						)
					} else if (alEqual(argc, 1) && alEqual(hn, "f64")) {
						if alTruthy(xaO2F64abiIsF64ExprP(alHead(args), kenv, tenv, ftypes, stypes, funs, fn, curset)) {
							return xaO2F64abiBodyLoop(
								alCons([]any{alHead(args), alSym("f64"), nil, kenv, tenv}, rem),
								fn,
								arity,
								ftypes,
								stypes,
								funs,
								curset,
								hasraw,
							)
						} else if alTruthy(xaO2F64abiFixexprP(alHead(args), kenv, tenv, ftypes, stypes, funs, fn)) {
							return xaO2F64abiBodyLoop(
								alCons([]any{alHead(args), alSym("gpr"), nil, kenv, tenv}, rem),
								fn,
								arity,
								ftypes,
								stypes,
								funs,
								curset,
								hasraw,
							)
						} else {
							return nil
						}
					} else if (alEqual(argc, 2) &&
						(alEqual(hn, "f64+") || alEqual(hn, "f64-") || alEqual(hn, "f64*") || alEqual(hn, "f64/"))) {
						return xaO2F64abiBodyLoop(
							alCons([]any{alHead(args), alSym("f64"), nil, kenv, tenv}, alCons([]any{nth(1, args), alSym("f64"), nil, kenv, tenv}, rem)),
							fn,
							arity,
							ftypes,
							stypes,
							funs,
							curset,
							hasraw,
						)
					} else if ((argc >= 2) && (alEqual(hn, "+") || alEqual(hn, "-") || alEqual(hn, "*") || alEqual(hn, "/"))) {
						if (alEqual(argc, 2) || alEqual(hn, "+") || alEqual(hn, "*")) {
							return xaO2F64abiBodyLoop(
								xaO2F64abiPushAll(args, alSym("f64"), nil, kenv, tenv, rem),
								fn,
								arity,
								ftypes,
								stypes,
								funs,
								curset,
								hasraw,
							)
						} else {
							return nil
						}
					} else if (alEqual(argc, 2) && alEqual(hn, "__xa_raw_f64_ref")) {
						ci := nth(1, args)
						if (numberp(ci) && (ci >= 1) && (ci <= 6)) {
							at := xaO2F64abiExprTyp(alHead(args), tenv, ftypes, stypes, funs, fn)
							if (stringp(at) && (xaO2F64abiStRawF64Nf(at, stypes) >= ci)) {
								return xaO2F64abiBodyLoop(
									alCons([]any{alHead(args), alSym("gpr"), nil, kenv, tenv}, rem),
									fn,
									arity,
									ftypes,
									stypes,
									funs,
									curset,
									hasraw,
								)
							} else {
								return nil
							}
						} else {
							return nil
						}
					} else if (alEqual(argc, 2) &&
						(alEqual(hn, "f64-vec-ref") ||
							(alEqual(hn, "at") &&
								alEqual(xaO2F64abiExprTyp(alHead(args), tenv, ftypes, stypes, funs, fn), "f64-vec"))) &&
						alEqual(xaO2F64abiExprTyp(alHead(args), tenv, ftypes, stypes, funs, fn), "f64-vec") &&
						alTruthy(xaO2F64abiFixexprP(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn))) {
						return xaO2F64abiBodyLoop(
							alCons([]any{alHead(args), alSym("gpr"), nil, kenv, tenv}, alCons([]any{nth(1, args), alSym("gpr"), nil, kenv, tenv}, rem)),
							fn,
							arity,
							ftypes,
							stypes,
							funs,
							curset,
							hasraw,
						)
					} else {
						return nil
					}
				} else if (alEqual(argc, 2) && (alEqual(hn, "f64<") || alEqual(hn, "f64>") || alEqual(hn, "f64="))) {
					return xaO2F64abiBodyLoop(
						alCons([]any{alHead(args), alSym("f64"), nil, kenv, tenv}, alCons([]any{nth(1, args), alSym("f64"), nil, kenv, tenv}, rem)),
						fn,
						arity,
						ftypes,
						stypes,
						funs,
						curset,
						hasraw,
					)
				} else if (alEqual(argc, 2) && (alEqual(hn, "<") || alEqual(hn, ">") || alEqual(hn, "="))) {
					if (alTruthy(xaO2F64abiIsF64ExprP(alHead(args), kenv, tenv, ftypes, stypes, funs, fn, curset)) &&
						alTruthy(xaO2F64abiIsF64ExprP(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn, curset))) {
						return xaO2F64abiBodyLoop(
							alCons([]any{alHead(args), alSym("f64"), nil, kenv, tenv}, alCons([]any{nth(1, args), alSym("f64"), nil, kenv, tenv}, rem)),
							fn,
							arity,
							ftypes,
							stypes,
							funs,
							curset,
							hasraw,
						)
					} else if (alTruthy(xaO2F64abiFixexprP(alHead(args), kenv, tenv, ftypes, stypes, funs, fn)) &&
						alTruthy(xaO2F64abiFixexprP(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn))) {
						return xaO2F64abiBodyLoop(
							alCons([]any{alHead(args), alSym("gpr"), nil, kenv, tenv}, alCons([]any{nth(1, args), alSym("gpr"), nil, kenv, tenv}, rem)),
							fn,
							arity,
							ftypes,
							stypes,
							funs,
							curset,
							hasraw,
						)
					} else {
						return nil
					}
				} else if (alEqual(argc, 2) && (alEqual(hn, "<=") || alEqual(hn, ">="))) {
					if (alTruthy(xaO2F64abiFixexprP(alHead(args), kenv, tenv, ftypes, stypes, funs, fn)) &&
						alTruthy(xaO2F64abiFixexprP(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn))) {
						return xaO2F64abiBodyLoop(
							alCons([]any{alHead(args), alSym("gpr"), nil, kenv, tenv}, alCons([]any{nth(1, args), alSym("gpr"), nil, kenv, tenv}, rem)),
							fn,
							arity,
							ftypes,
							stypes,
							funs,
							curset,
							hasraw,
						)
					} else {
						return nil
					}
				} else if alTruthy(xaO2F64abiGprBiP(hn, args, argc, kenv, tenv, ftypes, stypes, funs, fn, hasraw)) {
					return xaO2F64abiBodyLoop(
						xaO2F64abiPushAll(args, alSym("gpr"), nil, kenv, tenv, rem),
						fn,
						arity,
						ftypes,
						stypes,
						funs,
						curset,
						hasraw,
					)
				} else {
					return nil
				}
			}
		}
	}
}

// Checks whether a candidate function body satisfies `$f64` dual-entry ABI rules against `curset`.
func xaO2F64abiFnOkP(fn any, ftypes any, stypes any, funs any, curset any, hasraw any) any {
	frec := xaSbGetVal(fn, funs)
	arity := nth(1, frec)
	params := nth(2, frec)
	body := nth(3, frec)
	fhit := xaSbGetVal(fn, ftypes)
	ptypes := func() any { if (fhit == nil) { return nil }; return alHead(fhit) }()
	ep := xaO2F64abiBindParams(params, ptypes, nil, nil)
	return xaO2F64abiBodyLoop(
		xaO2F64abiPushSeq(body, alSym("f64"), true, alHead(ep), alTail(ep), nil),
		fn,
		arity,
		ftypes,
		stypes,
		funs,
		curset,
		hasraw,
	)
}

// Optimistically seeds unmutated, uncaptured `f64`-returning functions (1–6 params, 1–4 `f64` params) for
// `$f64` ABI fixpoint.
func xaO2F64abiSeed(names any, funs any, ftypes any, cands any, candlist any) any {
	if (names == nil) {
		return alCons(cands, candlist)
	} else {
		fn := alHead(names)
		if alEqual(alLen(fn), 0) {
			return xaO2F64abiSeed(alTail(names), funs, ftypes, cands, candlist)
		} else {
			frec := xaSbGetVal(fn, funs)
			arity := nth(1, frec)
			params := nth(2, frec)
			body := nth(3, frec)
			fhit := xaSbGetVal(fn, ftypes)
			if (alEqual(alHead(frec), 0) ||
				(body == nil) ||
				(arity < 1) ||
				(arity > 6) ||
				(fhit == nil) ||
				(!(alEqual(alTail(fhit), "f64")))) {
				return xaO2F64abiSeed(alTail(names), funs, ftypes, cands, candlist)
			} else if (xaO2F64abiCountF64(params, alHead(fhit), nil, 0) == nil) {
				return xaO2F64abiSeed(alTail(names), funs, ftypes, cands, candlist)
			} else {
				mres := xaAnalyzeFnBodyWith(params, body)
				if ((alHead(mres) == nil) && (nth(1, mres) == nil) && (nth(2, mres) == nil)) {
					return xaO2F64abiSeed(alTail(names), funs, ftypes, xaSbPut(fn, true, cands), alCons(fn, candlist))
				} else {
					return xaO2F64abiSeed(alTail(names), funs, ftypes, cands, candlist)
				}
			}
		}
	}
}

// Prunes any `$f64` ABI candidate whose body fails verification under the current surviving set.
func xaO2F64abiFixptStep(todo any, ftypes any, stypes any, funs any, curset any, hasraw any, nextset any, nextlist any, changed any) any {
	if (todo == nil) {
		if alTruthy(changed) {
			return xaO2F64abiFixpt(nextlist, ftypes, stypes, funs, nextset, hasraw)
		} else {
			return curset
		}
	} else {
		fn := alHead(todo)
		if alTruthy(xaO2F64abiFnOkP(fn, ftypes, stypes, funs, curset, hasraw)) {
			return xaO2F64abiFixptStep(
				alTail(todo),
				ftypes,
				stypes,
				funs,
				curset,
				hasraw,
				xaSbPut(fn, true, nextset),
				alCons(fn, nextlist),
				changed,
			)
		} else {
			return xaO2F64abiFixptStep(alTail(todo), ftypes, stypes, funs, curset, hasraw, nextset, nextlist, true)
		}
	}
}

// Greatest-fixpoint loop converging on the set of functions eligible for unboxed `$f64` cross-call entry points.
func xaO2F64abiFixpt(candlist any, ftypes any, stypes any, funs any, curset any, hasraw any) any {
	if (candlist == nil) {
		return nil
	} else {
		return xaO2F64abiFixptStep(candlist, ftypes, stypes, funs, curset, hasraw, nil, nil, nil)
	}
}

// Computes the `$f64` dual-entry ABI table (when whole-program `-O2`, untraced, non-sandbox, no
// contracts/retguard) and stores it in `lintbl` slot 7.
func xaO2AttachF64abi(mod any) any {
	if ((xaCmodO2P(mod) == nil) ||
		(!(alEqual(alLen(xaCmodXcmobjpfx(mod)), 0))) ||
		(!(xaCmodXcmprof(mod) == nil)) ||
		alTruthy(xaCmodSandboxP(mod)) ||
		alTruthy(func() any {
			tfn := xaCmodTraceFn(mod)
			if (tfn == nil) {
				return nil
			} else {
				return (alLen(tfn) > 0)
			}
		}()) ||
		alTruthy(xaCmodContractsP(mod)) ||
		(!(xaCmodRetguard(mod) == nil))) {
		return mod
	} else {
		tt := xaCmodTyptbl(mod)
		ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
		st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
		hasraw := xaO2ModHasRawStructP(mod)
		sr := xaO2F64abiSeed(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod), ft, nil, nil)
		f64t := xaO2F64abiFixpt(alTail(sr), ft, st, xaCmodXcmfuns(mod), alHead(sr), hasraw)
		if (f64t == nil) {
			return mod
		} else {
			lt := xaCmodLintbl(mod)
			nlt := []any{
				xaLintblCons(lt),
				xaLintblVec(lt),
				xaLintblMap(lt),
				xaLintblRev(lt),
				xaLintblNoalloc(lt),
				xaLintblTotal(lt),
				xaLintblBce(lt),
				f64t,
			}
			return xaCmodSetLintbl(mod, nlt)
		}
	}
}

// Returns the tail (result-producing) expression of a non-empty sequence for multi-value return analysis.
func xaO2MvLastExpr(xs any) any {
	if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xaO2MvLastExpr(alTail(xs))
	}
}

// Recognizes an unshadowed `t` catch-all test in a `cond` clause.
func xaCondIsDefaultP(test any, shadowT any) any {
	return (alEqual(test, true) && (shadowT == nil))
}

// Recognizes an `else` or `t` default arm head in a `case` form.
func xaCaseIsDefHeadP(hd any) any {
	if (symbolp(hd) == nil) {
		return nil
	} else {
		nm := alStr(hd)
		return (alEqual(nm, "else") || alEqual(nm, "t"))
	}
}

// Queues `cond` clause tail expressions for exact multi-value checking, failing if the final clause lacks a
// `t` default.
func xaO2MvPushCond(cls any, curfn any, depth any, shad any, stk any) any {
	if (cls == nil) {
		return nil
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return nil
		} else {
			nstk := alCons([]any{xaO2MvLastExpr(alTail(cl)), curfn, depth, shad}, stk)
			if (alTail(cls) == nil) {
				if alTruthy(xaCondIsDefaultP(alHead(cl), xaAvlGet("t", shad))) {
					return alCons(true, nstk)
				} else {
					return nil
				}
			} else {
				return xaO2MvPushCond(alTail(cls), curfn, depth, shad, nstk)
			}
		}
	}
}

// Queues `case` clause tail expressions for exact multi-value checking, failing if no `else`/`t` default arm exists.
func xaO2MvPushCase(cls any, hasdef any, curfn any, depth any, shad any, stk any) any {
	if (cls == nil) {
		if alTruthy(hasdef) {
			return alCons(true, stk)
		} else {
			return nil
		}
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return nil
		} else {
			isdef := alOr(hasdef, func() any { return xaCaseIsDefHeadP(alHead(cl)) })
			nstk := alCons([]any{xaO2MvLastExpr(alTail(cl)), curfn, depth, shad}, stk)
			return xaO2MvPushCase(alTail(cls), isdef, curfn, depth, shad, nstk)
		}
	}
}

// Single-value return inference for undeclared callees: true when every tail
// leaf of the (transitively inlined) body yields exactly one value. Forms that
// may return several values (funcall, apply, nonlocal returns, ...) and
// unknown shapes fail closed.
// Forms (`funcall`, `apply`, `catch-return`, `return-val`) treated as opaque/multi-value in single-return inference.
func xaO2SingleRetOpaqueP(hn any) any {
	bn := xaBiName(hn)
	return (alEqual(bn, "funcall") ||
		alEqual(bn, "apply") ||
		alEqual(bn, "catch-return") ||
		alEqual(bn, "return-val"))
}

// Checks whether a direct or known-fn indirect call in tail position provably returns 1 value using
// declared arity or transitive body inspection with cycle guard.
func xaO2SingleRetCallTarget(hn any, checkArity any, argc any, stk any, seen any, tables any) any {
	frec := xaSbGetVal(hn, alHead(tables))
	declared := xaSbGetVal(hn, nth(2, tables))
	if (frec == nil) {
		return alAnd(
			(!(alTruthy(xaSbHasP(stringDowncase(hn), nth(1, tables))))),
			func() any {
				return alAnd(xaBuiltinInfo(xaBiName(hn)), func() any { return xaO2SingleRetLoop(stk, seen, tables) })
			},
		)
	} else if (!(declared == nil)) {
		if alEqual(declared, 1) {
			return xaO2SingleRetLoop(stk, seen, tables)
		} else {
			return nil
		}
	} else if (!(xaSbHasP(hn, seen) == nil)) {
		return xaO2SingleRetLoop(stk, seen, tables)
	} else if (((checkArity == nil) || alEqual(argc, nth(1, frec))) && pairp(nth(3, frec))) {
		return xaO2SingleRetLoop(
			alCons([]any{xaO2MvLastExpr(nth(3, frec)), hn, 0, xaSymSetAddList(nth(2, frec), nil)}, stk),
			xaAvlPut(hn, true, seen),
			tables,
		)
	} else {
		return nil
	}
}

// Checks whether a direct call in tail position provably returns 1 value using declared arity or transitive
// body inspection with cycle guard.
func xaO2SingleRetCall(hn any, args any, stk any, seen any, tables any) any {
	return xaO2SingleRetCallTarget(hn, true, xaListLen(args), stk, seen, tables)
}

// Check every operand that short-circuit evaluation may return.
func xaO2SingleRetPush(args any, curfn any, shad any, stk any) any {
	if (args == nil) {
		return stk
	} else {
		return xaO2SingleRetPush(alTail(args), curfn, shad, alCons([]any{alHead(args), curfn, 0, shad}, stk))
	}
}

// Explicit-stack verifier proving every tail leaf of an undeclared callee returns exactly one value
// (failing closed on opaque ops).
func xaO2SingleRetLoop(stk any, seen any, tables any) any {
	if (stk == nil) {
		return true
	} else {
		item := alHead(stk)
		rem := alTail(stk)
		expr := alHead(item)
		curfn := nth(1, item)
		shad := nth(3, item)
		if (pairp(expr) == nil) {
			return xaO2SingleRetLoop(rem, seen, tables)
		} else if (symbolp(alHead(expr)) == nil) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			bn := xaBiName(hn)
			args := alTail(expr)
			if (!(xaSbHasP(hn, shad) == nil)) {
				return nil
			} else if (alEqual(hn, "quote") || alEqual(hn, "lambda")) {
				return xaO2SingleRetLoop(rem, seen, tables)
			} else if alEqual(hn, "values") {
				if alEqual(xaListLen(args), 1) {
					return xaO2SingleRetLoop(rem, seen, tables)
				} else {
					return nil
				}
			} else if alEqual(hn, "__xa_uniq") {
				if pairp(alTail(args)) {
					return xaO2SingleRetLoop(alCons([]any{nth(1, args), curfn, 0, shad}, rem), seen, tables)
				} else {
					return nil
				}
			} else if ((alEqual(bn, "funcall") || alEqual(bn, "apply")) && (xaSbHasP(hn, alHead(tables)) == nil)) {
				if (pairp(args) &&
					symbolp(alHead(args)) &&
					(!(alHead(args) == nil)) &&
					(!(alEq(alHead(args), true)))) {
					tnm := alStr(alHead(args))
					ta := xaBiAliasP(tnm)
					tb := func() any { if alTruthy(ta) { return xaBiName(tnm) }; return tnm }()
					if (alEqual(tb, "funcall") || alEqual(tb, "apply")) {
						return nil
					} else if ((!alTruthy(ta)) && (!(xaSbHasP(tb, shad) == nil))) {
						return nil
					} else if alTruthy(ta) {
						if (!(xaBuiltinInfo(tb) == nil)) {
							return xaO2SingleRetLoop(rem, seen, tables)
						} else {
							return nil
						}
					} else if alTruthy(xaSbHasP(tb, alHead(tables))) {
						return xaO2SingleRetCallTarget(tb, nil, 0, rem, seen, tables)
					} else if ((!(alTruthy(xaSbHasP(stringDowncase(tb), nth(1, tables))))) && (!(xaBuiltinInfo(tb) == nil))) {
						return xaO2SingleRetLoop(rem, seen, tables)
					} else {
						return nil
					}
				} else {
					return nil
				}
			} else if (alTruthy(xaO2SingleRetOpaqueP(hn)) && (xaSbHasP(hn, alHead(tables)) == nil)) {
				return nil
			} else if alEqual(hn, "if") {
				if (pairp(alTail(args)) == nil) {
					return nil
				} else {
					s1 := func() any { if pairp(alTail(alTail(args))) { return alCons([]any{nth(2, args), curfn, 0, shad}, rem) }; return rem }()
					s2 := alCons([]any{nth(1, args), curfn, 0, shad}, s1)
					return xaO2SingleRetLoop(s2, seen, tables)
				}
			} else if (alEqual(hn, "and") || alEqual(hn, "or")) {
				return xaO2SingleRetLoop(xaO2SingleRetPush(args, curfn, shad, rem), seen, tables)
			} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena")) {
				if (pairp(args) == nil) {
					return xaO2SingleRetLoop(rem, seen, tables)
				} else {
					return xaO2SingleRetLoop(alCons([]any{xaO2MvLastExpr(args), curfn, 0, shad}, rem), seen, tables)
				}
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return nil
				} else {
					nshad := xaSymSetAddList(xaO2LetBndNames(alHead(args), nil), shad)
					return xaO2SingleRetLoop(
						alCons([]any{xaO2MvLastExpr(alTail(args)), curfn, 0, nshad}, rem),
						seen,
						tables,
					)
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
					return nil
				} else {
					nshad := xaSymSetAddList(alHead(args), shad)
					return xaO2SingleRetLoop(
						alCons([]any{xaO2MvLastExpr(alTail(alTail(args))), curfn, 0, nshad}, rem),
						seen,
						tables,
					)
				}
			} else if alEqual(hn, "cond") {
				res := xaO2MvPushCond(args, curfn, 0, shad, rem)
				if (res == nil) {
					return nil
				} else {
					return xaO2SingleRetLoop(alTail(res), seen, tables)
				}
			} else if alEqual(hn, "case") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return nil
				} else {
					res := xaO2MvPushCase(alTail(args), nil, curfn, 0, shad, rem)
					if (res == nil) {
						return nil
					} else {
						return xaO2SingleRetLoop(alTail(res), seen, tables)
					}
				}
			} else if alEqual(hn, "->>") {
				if (pairp(args) == nil) {
					return nil
				} else if (alTail(args) == nil) {
					return xaO2SingleRetLoop(alCons([]any{alHead(args), curfn, 0, shad}, rem), seen, tables)
				} else {
					ls := xaO2MvLastExpr(alTail(args))
					if symbolp(ls) {
						lhn := alStr(ls)
						if ((!(xaSbHasP(lhn, shad) == nil)) ||
							(alTruthy(xaO2SingleRetOpaqueP(lhn)) && (xaSbHasP(lhn, alHead(tables)) == nil))) {
							return nil
						} else {
							return xaO2SingleRetCallTarget(lhn, nil, 0, rem, seen, tables)
						}
					} else if (pairp(ls) && symbolp(alHead(ls))) {
						lhn := alStr(alHead(ls))
						if ((!(xaSbHasP(lhn, shad) == nil)) ||
							(alTruthy(xaO2SingleRetOpaqueP(lhn)) && (xaSbHasP(lhn, alHead(tables)) == nil))) {
							return nil
						} else {
							return xaO2SingleRetCallTarget(lhn, nil, 0, rem, seen, tables)
						}
					} else {
						return nil
					}
				}
			} else {
				return xaO2SingleRetCall(hn, args, rem, seen, tables)
			}
		}
	}
}

// Proves a direct call can replace its primary value with a scalar temporary without losing secondary values.
func xaO2FunctionSingleRetP(callee any, funs any, globs any, retcnts any) any {
	declared := xaSbGetVal(callee, retcnts)
	frec := xaSbGetVal(callee, funs)
	if alEqual(declared, 1) {
		return true
	} else if (!(declared == nil)) {
		return nil
	} else if ((frec == nil) || (pairp(nth(3, frec)) == nil)) {
		return nil
	} else {
		return xaO2SingleRetLoop(
			[]any{[]any{xaO2MvLastExpr(nth(3, frec)), callee, 0, xaSymSetAddList(nth(2, frec), nil)}},
			xaAvlPut(callee, true, nil),
			[]any{funs, globs, retcnts},
		)
	}
}

