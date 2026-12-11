// [Alien pure view (go) | 45 fns, 0 structs | 0 effectful]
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}

// Removes binding names declared by `let`/`let*`/`let-mv` from `scope` when scanning shadowed inner bodies.
// local
func xalAsDropBindNames(bs []any, scope map[string]int64) map[string]int64 {
	if (bs == nil) {
		return scope
	} else {
		b := alHead(bs)
		return xalAsDropBindNames(
			alTail(bs),
			func() any {
				if (pairp(b) && symbolp(alHead(b))) {
					nm := alStr(alHead(b))
					if alHas(scope, nm) {
						return alDel(scope, nm)
					} else {
						return scope
					}
				} else {
					return scope
				}
			}(),
		)
	}
}

// Collects ordered distinct outer lexical `lid`s assigned by `set!` in a statement list, respecting shadowing.
// local
func xalAsAssignedLidsLoop(stmts []any, scope map[string]int64, seen map[int64]bool, acc []int64) struct{ Head []int64; Tail map[int64]bool } {
	if (stmts == nil) {
		return struct{ Head []int64; Tail map[int64]bool }{Head: acc, Tail: seen}
	} else {
		s := alHead(stmts)
		rest := alTail(stmts)
		if (!(pairp(s) && symbolp(alHead(s)))) {
			return xalAsAssignedLidsLoop(rest, scope, seen, acc)
		} else {
			op := alHead(s)
			if alEq(op, alSym("set!")) {
				nm := alStr(nth(1, s))
				lid := alMapGetOr(scope, nm, -1)
				if ((lid >= 0) && (!(alHas(seen, lid)))) {
					return xalAsAssignedLidsLoop(rest, scope, alPut(seen, lid, true), alCons(lid, acc))
				} else {
					return xalAsAssignedLidsLoop(rest, scope, seen, acc)
				}
			} else if (alEq(op, alSym("let")) || alEq(op, alSym("let*"))) {
				sc1 := xalAsDropBindNames(nth(1, s), scope)
				r1 := xalAsAssignedLidsLoop(alTail(alTail(s)), sc1, seen, acc)
				return xalAsAssignedLidsLoop(rest, scope, alTail(r1), alHead(r1))
			} else if alEq(op, alSym("let-mv")) {
				sc1 := xalAsDropBindNames(nth(1, s), scope)
				r1 := xalAsAssignedLidsLoop(alTail(alTail(alTail(s))), sc1, seen, acc)
				return xalAsAssignedLidsLoop(rest, scope, alTail(r1), alHead(r1))
			} else if alEq(op, alSym("if")) {
				r1 := xalAsAssignedLidsLoop([]any{nth(2, s)}, scope, seen, acc)
				r2 := func() any { if (xalProperListLen(s) == 4) { return xalAsAssignedLidsLoop([]any{nth(3, s)}, scope, alTail(r1), alHead(r1)) }; return r1 }()
				return xalAsAssignedLidsLoop(rest, scope, alTail(r2), alHead(r2))
			} else if alEq(op, alSym("while")) {
				r1 := xalAsAssignedLidsLoop(alTail(alTail(s)), scope, seen, acc)
				return xalAsAssignedLidsLoop(rest, scope, alTail(r1), alHead(r1))
			} else if alEq(op, alSym("progn")) {
				r1 := xalAsAssignedLidsLoop(alTail(s), scope, seen, acc)
				return xalAsAssignedLidsLoop(rest, scope, alTail(r1), alHead(r1))
			} else {
				return xalAsAssignedLidsLoop(rest, scope, seen, acc)
			}
		}
	}
}

// Returns ordered list of outer lexical `lid`s assigned by `set!` in `stmts`.
// local
func xalAsAssignedLids(stmts []any, scope map[string]int64) []int64 {
	return reverse(alHead(xalAsAssignedLidsLoop(stmts, scope, map[any]any{}, nil)))
}

// Returns true if `stmts` contains a `(break)` outside any nested `(while ...)`.
// local
func xalAsHasBreakP(stmts []any) bool {
	if (stmts == nil) {
		return nil
	} else {
		s := alHead(stmts)
		if (!(pairp(s) && symbolp(alHead(s)))) {
			return xalAsHasBreakP(alTail(stmts))
		} else {
			op := alHead(s)
			if alEq(op, alSym("break")) {
				return true
			} else if alEq(op, alSym("while")) {
				return xalAsHasBreakP(alTail(stmts))
			} else if (alEq(op, alSym("let")) || alEq(op, alSym("let*"))) {
				return (alTruthy(xalAsHasBreakP(alTail(alTail(s)))) || alTruthy(xalAsHasBreakP(alTail(stmts))))
			} else if alEq(op, alSym("let-mv")) {
				return (alTruthy(xalAsHasBreakP(alTail(alTail(alTail(s))))) || alTruthy(xalAsHasBreakP(alTail(stmts))))
			} else if alEq(op, alSym("if")) {
				return (alTruthy(xalAsHasBreakP([]any{nth(2, s)})) ||
					((xalProperListLen(s) == 4) && alTruthy(xalAsHasBreakP([]any{nth(3, s)}))) ||
					alTruthy(xalAsHasBreakP(alTail(stmts))))
			} else if alEq(op, alSym("progn")) {
				return (alTruthy(xalAsHasBreakP(alTail(s))) || alTruthy(xalAsHasBreakP(alTail(stmts))))
			} else {
				return xalAsHasBreakP(alTail(stmts))
			}
		}
	}
}

// Returns true if `stmt` definitely exits via `return` or `break` on all control-flow paths.
// local
func xalAsStmtExitsP(s any) bool {
	if (!(pairp(s) && symbolp(alHead(s)))) {
		return nil
	} else {
		op := alHead(s)
		if (alEq(op, alSym("return")) || alEq(op, alSym("break"))) {
			return true
		} else if (alEq(op, alSym("if")) && (xalProperListLen(s) == 4)) {
			return (alTruthy(xalAsStmtExitsP(nth(2, s))) && alTruthy(xalAsStmtExitsP(nth(3, s))))
		} else if (alEq(op, alSym("let")) || alEq(op, alSym("let*"))) {
			return xalAsStmtsExitP(alTail(alTail(s)))
		} else if alEq(op, alSym("let-mv")) {
			return xalAsStmtsExitP(alTail(alTail(alTail(s))))
		} else if alEq(op, alSym("progn")) {
			return xalAsStmtsExitP(alTail(s))
		} else {
			return nil
		}
	}
}

// Returns true if any statement in `stmts` definitely exits before falling through.
// local
func xalAsStmtsExitP(stmts []any) bool {
	if (stmts == nil) {
		return nil
	} else {
		return (alTruthy(xalAsStmtExitsP(alHead(stmts))) || alTruthy(xalAsStmtsExitP(alTail(stmts))))
	}
}

// Returns true if any expression or statement in worklist `wl` invokes an `io-active-p` op or `uses-io` callee.
// local
func xalAsUsesOracleP(wl []any, ectx []any) bool {
	if (wl == nil) {
		return nil
	} else {
		x := alHead(wl)
		rest := alTail(wl)
		if (!(pairp(x) && alTruthy(xalProperListP(x)) && symbolp(alHead(x)))) {
			return xalAsUsesOracleP(rest, ectx)
		} else {
			op := alHead(x)
			if alTruthy(xalAsIoActiveP(op, alAt(ectx, 3), alAt(ectx, 4))) {
				return true
			} else if alEq(op, alSym("call-leaf")) {
				cal := alGet(alAt(ectx, 2), alStr(nth(1, x)))
				if alTruthy(alAt(cal, 4)) {
					return true
				} else {
					return xalAsUsesOracleP(xalAppendFast(alTail(alTail(x)), rest), ectx)
				}
			} else if (alEq(op, alSym("let")) || alEq(op, alSym("let*"))) {
				return xalAsUsesOracleP(xalAsPushLetInits(nth(1, x), xalAppendFast(alTail(alTail(x)), rest)), ectx)
			} else if alEq(op, alSym("let-mv")) {
				return true
			} else {
				return xalAsUsesOracleP(xalAppendFast(alTail(x), rest), ectx)
			}
		}
	}
}

// Builds a membership map `lid -> t` for a list of `lid`s.
// local
func xalAsLidSet(lids []int64, acc map[int64]bool) map[int64]bool {
	if (lids == nil) {
		return acc
	} else {
		return xalAsLidSet(alTail(lids), alPut(acc, alHead(lids), true))
	}
}

// Collects all symbol names occurring anywhere inside forms `wl` into a set for conservative outer-ref filtering.
// local
func xalAsCollectSyms(wl []any, acc map[string]bool) map[string]bool {
	if (wl == nil) {
		return acc
	} else {
		x := alHead(wl)
		rest := alTail(wl)
		if symbolp(x) {
			return xalAsCollectSyms(rest, alPut(acc, alStr(x), true))
		} else if pairp(x) {
			return xalAsCollectSyms(alCons(alHead(x), alCons(alTail(x), rest)), acc)
		} else {
			return xalAsCollectSyms(rest, acc)
		}
	}
}

// Collects outer read-only scalar `(cons 'scalar lid)` and slice `(cons 'slice snm)` bindings referenced by a loop.
// local
func xalAsLoopOuterRefs(scope map[string]int64, roSlices map[string]string, mutSet map[int64]bool, syms map[string]bool) []struct{ Head AlSym; Tail any } {
	sks := mapKeys(scope)
	scRefs := xalAsFilterScRefs(sks, scope, mutSet, syms, map[any]any{}, nil)
	slRefs := xalAsFilterSlRefs(mapKeys(roSlices), syms, nil)
	return xalAppendFast(scRefs, slRefs)
}

// Filters outer read-only scalar `lid`s referenced in `syms`.
// local
func xalAsFilterScRefs(ks []string, scope map[string]int64, mutSet map[int64]bool, syms map[string]bool, seen map[int64]bool, acc []struct{ Head AlSym; Tail any }) []struct{ Head AlSym; Tail any } {
	if (ks == nil) {
		return reverse(acc)
	} else {
		nm := alHead(ks)
		lid := scope[nm]
		if (alHas(syms, nm) && (!(alHas(mutSet, lid))) && (!(alHas(seen, lid)))) {
			return xalAsFilterScRefs(
				alTail(ks),
				scope,
				mutSet,
				syms,
				alPut(seen, lid, true),
				alCons(alCons(alSym("scalar"), lid), acc),
			)
		} else {
			return xalAsFilterScRefs(alTail(ks), scope, mutSet, syms, seen, acc)
		}
	}
}

// Filters outer read-only slice names referenced in `syms`.
// local
func xalAsFilterSlRefs(ks []string, syms map[string]bool, acc []struct{ Head AlSym; Tail any }) []struct{ Head AlSym; Tail any } {
	if (ks == nil) {
		return reverse(acc)
	} else {
		nm := alHead(ks)
		return xalAsFilterSlRefs(
			alTail(ks),
			syms,
			func() any { if alHas(syms, nm) { return alCons(alCons(alSym("slice"), nm), acc) }; return acc }(),
		)
	}
}

// Collects current Lean variable strings for a list of `lid`s from `est.vals`.
// local
func xalAsLidVars(lids []int64, vals map[int64]string, acc []string) []string {
	if (lids == nil) {
		return reverse(acc)
	} else {
		return xalAsLidVars(alTail(lids), vals, alCons(vals[alHead(lids)], acc))
	}
}

// Builds a list of `"Word"` type strings matching the length of `lids`.
// local
func xalAsWordTypes(lids []int64, acc []string) []string {
	if (lids == nil) {
		return acc
	} else {
		return xalAsWordTypes(alTail(lids), alCons("Word", acc))
	}
}

// Allocates fresh Lean variable names for every `lid` in `lids`, returning `(vec vars-list new-vals est')`.
// local
func xalAsFreshLids(lids []int64, vals map[int64]string, est []any, acc []string) []any {
	if (lids == nil) {
		return []any{reverse(acc), vals, est}
	} else {
		fv := xalAsFreshVar("lv", est)
		return xalAsFreshLids(
			alTail(lids),
			alPut(vals, alHead(lids), alHead(fv)),
			alTail(fv),
			alCons(alHead(fv), acc),
		)
	}
}

// Emits a return expression `v` with MutState `ms` in the active control-flow `mode`.
// local
func xalAsEmitRetVal(v string, ms string, mode []any) string {
	k := alAt(mode, 0)
	if alEq(k, alSym("fn")) {
		return alCat("SRes.ok ", v, " ", ms)
	} else if alEq(k, alSym("loop")) {
		return alCat("SRes.ok (Flow.ret ", v, ") ", ms)
	} else if alEq(k, alSym("join-brk")) {
		return alCat("SRes.ok (Flow.ret (Flow.ret ", v, ")) ", ms)
	} else {
		return alCat("SRes.ok (Flow.ret ", v, ") ", ms)
	}
}

// Emits a break exit with loop state `ls` and MutState `ms` in the active control-flow `mode`.
// local
func xalAsEmitBreakVal(ls string, ms string, mode []any) string {
	if alEq(alAt(mode, 0), alSym("join-brk")) {
		return alCat("SRes.ok (Flow.ret (Flow.next ", ls, ")) ", ms)
	} else {
		return alCat("SRes.ok (Flow.next ", ls, ") ", ms)
	}
}

// Emits the fallthrough exit at the end of a statement sequence for the active `mode`.
// local
func xalAsEmitFallthrough(ectx []any, est []any, mode []any) struct{ Head string; Tail []any } {
	k := alAt(mode, 0)
	ms := xalAsPackMs(alAt(ectx, 5), alAt(est, 4))
	if alEq(k, alSym("loop")) {
		lfn := alAt(mode, 1)
		fvar := alAt(mode, 2)
		useIo := alAt(mode, 3)
		invArgs := alAt(mode, 4)
		mlids := alAt(mode, 5)
		mvars := xalAsLidVars(mlids, alAt(est, 3), nil)
		msvars := xalAsLiveVars(alAt(ectx, 5), alAt(est, 4), nil)
		a0 := func() any { if alTruthy(useIo) { return alCons(fvar, alCons("oracle", invArgs)) }; return alCons(fvar, invArgs) }()
		allArgs := xalAppendFast(a0, xalAppendFast(mvars, msvars))
		return struct{ Head string; Tail []any }{Head: alCat(lfn, " ", xalJoin(allArgs, " ")), Tail: est}
	} else if (alEq(k, alSym("join")) || alEq(k, alSym("join-brk"))) {
		jv := xalAsTupleVal(xalAsLidVars(alAt(mode, 1), alAt(est, 3), nil))
		return struct{ Head string; Tail []any }{Head: alCat("SRes.ok (Flow.next ", jv, ") ", ms), Tail: est}
	} else {
		return struct{ Head string; Tail []any }{Head: alCat("SRes.trap ", ms), Tail: est}
	}
}

// Evaluates parallel `let` initializers in `outer-est`, then binds all fresh `lid`s simultaneously.
// local
func xalAsEmitLetInits(bs []any, ectx []any, outerScope map[string]int64, est []any, steps [][]any, inits []struct{ Head string; Tail string }) []any {
	if (bs == nil) {
		return []any{reverse(inits), est, steps}
	} else {
		b := alHead(bs)
		nm := alStr(alHead(b))
		r := xalAsEmitExpr(nth(2, b), ectx, xalAsReplaceScope(est, outerScope), steps)
		fv := xalAsFreshVar(xalAsVarBase(nm), alAt(r, 1))
		step := []any{alSym("let-val"), alHead(fv), "Word", alAt(r, 0)}
		return xalAsEmitLetInits(
			alTail(bs),
			ectx,
			outerScope,
			alTail(fv),
			alCons(step, alAt(r, 2)),
			alCons(alCons(nm, alHead(fv)), inits),
		)
	}
}

// Applies collected `(src-nm . lean-var)` pairs to `est` to create the body scope of parallel `let`.
// local
func xalAsApplyLetBinds(inits []struct{ Head string; Tail string }, est []any) []any {
	if (inits == nil) {
		return est
	} else {
		return xalAsApplyLetBinds(
			alTail(inits),
			xalAsBindScalar(est, alHead(alHead(inits)), alTail(alHead(inits))),
		)
	}
}

// Evaluates sequential `let*` bindings left-to-right, extending `est` after each binding.
// local
func xalAsEmitLetstarBinds(bs []any, ectx []any, est []any, steps [][]any) struct{ Head []any; Tail [][]any } {
	if (bs == nil) {
		return struct{ Head []any; Tail [][]any }{Head: est, Tail: steps}
	} else {
		b := alHead(bs)
		nm := alStr(alHead(b))
		r := xalAsEmitExpr(nth(2, b), ectx, est, steps)
		fv := xalAsFreshVar(xalAsVarBase(nm), alAt(r, 1))
		e2 := xalAsBindScalar(alTail(fv), nm, alHead(fv))
		step := []any{alSym("let-val"), alHead(fv), "Word", alAt(r, 0)}
		return xalAsEmitLetstarBinds(alTail(bs), ectx, e2, alCons(step, alAt(r, 2)))
	}
}

// Emits a `let-mv` multi-value ISA binding step (`x64-cpuid`, `x64-rdrand`, `x64-rdseed`, `a64-rndr`, `a64-rndrrs`).
// local
func xalAsEmitLetMv(bs []any, mve []any, ectx []any, est []any, steps [][]any) struct{ Head []any; Tail [][]any } {
	op := alHead(mve)
	ar := xalAsEmitExprList(alTail(mve), ectx, est, steps, nil)
	avals := alAt(ar, 0)
	e1 := alAt(ar, 1)
	st1 := alAt(ar, 2)
	ioCur := alGet(alAt(e1, 4), "io")
	opS := func() any {
		if alEq(op, alSym("x64-cpuid")) {
			return alCat("(IoOp.x64Cpuid ", nth(0, avals), " ", nth(1, avals), ")")
		} else if alEq(op, alSym("x64-rdrand")) {
			return "IoOp.x64Rdrand"
		} else if alEq(op, alSym("x64-rdseed")) {
			return "IoOp.x64Rdseed"
		} else if alEq(op, alSym("a64-rndr")) {
			return "IoOp.a64Rndr"
		} else {
			return "IoOp.a64Rndrrs"
		}
	}()
	helper := func() any { if alEq(op, alSym("x64-cpuid")) { return "sIsaQuad" }; return "sIsaPair" }()
	br := xalAsAllocMvVars(bs, e1, nil)
	bvars := alHead(br)
	e2 := alTail(br)
	nio := xalAsFreshVar("io", e2)
	e3 := xalAsSetLive(alTail(nio), "io", alHead(nio))
	rhs := alCat(helper, " oracle ", opS, " ", ioCur)
	tupVar := xalAsFreshVar("mv", e3)
	e4 := alTail(tupVar)
	sCall := []any{alSym("let-tuple"), []any{alHead(tupVar), alHead(nio)}, rhs}
	sUnp := []any{alSym("let-tuple"), bvars, alHead(tupVar)}
	return struct{ Head []any; Tail [][]any }{Head: e4, Tail: alCons(sUnp, alCons(sCall, st1))}
}

// Allocates fresh Lean vars and binds `lid`s for `(let-mv ((nm i64) ...) ...)`.
// local
func xalAsAllocMvVars(bs []any, est []any, acc []string) struct{ Head []string; Tail []any } {
	if (bs == nil) {
		return struct{ Head []string; Tail []any }{Head: reverse(acc), Tail: est}
	} else {
		nm := alStr(alHead(alHead(bs)))
		fv := xalAsFreshVar(xalAsVarBase(nm), est)
		e1 := xalAsBindScalar(alTail(fv), nm, alHead(fv))
		return xalAsAllocMvVars(alTail(bs), e1, alCons(alHead(fv), acc))
	}
}

// Emits a list of `i64` argument expressions left-to-right, returning `(vec vals-list est' steps')`.
// local
func xalAsEmitExprList(xs []any, ectx []any, est []any, steps [][]any, acc []string) []any {
	if (xs == nil) {
		return []any{reverse(acc), est, steps}
	} else {
		r := xalAsEmitExpr(alHead(xs), ectx, est, steps)
		return xalAsEmitExprList(alTail(xs), ectx, alAt(r, 1), alAt(r, 2), alCons(alAt(r, 0), acc))
	}
}

// Emits a void ISA statement (`a64-msr!`, `x64-out*!`, `x64-wrmsr!`, cache maintenance, AArch64 barriers).
// local
func xalAsEmitIsaStmt(s []any, op AlSym, ectx []any, est []any, steps [][]any) struct{ Head []any; Tail [][]any } {
	r := func() any {
		if alEq(op, alSym("a64-msr!")) {
			si := xalAsSysregInfo(alStr(nth(1, s)))
			sr := func() any { if (si == nil) { return "" }; return alHead(si) }()
			rv := xalAsEmitExpr(nth(2, s), ectx, est, steps)
			return []any{alCat("(IoOp.a64Msr \"", sr, "\" ", alAt(rv, 0), ")"), alAt(rv, 1), alAt(rv, 2)}
		} else if (alEq(op, alSym("x64-out8!")) ||
			alEq(op, alSym("x64-out16!")) ||
			alEq(op, alSym("x64-out32!")) ||
			alEq(op, alSym("x64-wrmsr!"))) {
			r1 := xalAsEmitExpr(nth(1, s), ectx, est, steps)
			r2 := xalAsEmitExpr(nth(2, s), ectx, alAt(r1, 1), alAt(r1, 2))
			ops := func() any {
				if alEq(op, alSym("x64-out8!")) {
					return alCat("(IoOp.x64Out 1 ", alAt(r1, 0), " ", alAt(r2, 0), ")")
				} else if alEq(op, alSym("x64-out16!")) {
					return alCat("(IoOp.x64Out 2 ", alAt(r1, 0), " ", alAt(r2, 0), ")")
				} else if alEq(op, alSym("x64-out32!")) {
					return alCat("(IoOp.x64Out 4 ", alAt(r1, 0), " ", alAt(r2, 0), ")")
				} else {
					return alCat("(IoOp.x64Wrmsr ", alAt(r1, 0), " ", alAt(r2, 0), ")")
				}
			}()
			return []any{ops, alAt(r2, 1), alAt(r2, 2)}
		} else if (alEq(op, alSym("a64-dc-cvac")) ||
			alEq(op, alSym("a64-dc-civac")) ||
			alEq(op, alSym("a64-ic-ivau"))) {
			r1 := xalAsEmitExpr(nth(1, s), ectx, est, steps)
			ctor := func() any {
				if alEq(op, alSym("a64-dc-cvac")) {
					return "IoOp.a64DcCvac"
				} else if alEq(op, alSym("a64-dc-civac")) {
					return "IoOp.a64DcCivac"
				} else {
					return "IoOp.a64IcIvau"
				}
			}()
			return []any{alCat("(", ctor, " ", alAt(r1, 0), ")"), alAt(r1, 1), alAt(r1, 2)}
		} else {
			ctor := func() any {
				if alEq(op, alSym("a64-dsb-sy")) {
					return "IoOp.a64DsbSy"
				} else if alEq(op, alSym("a64-dsb-ish")) {
					return "IoOp.a64DsbIsh"
				} else if alEq(op, alSym("a64-dsb-ishst")) {
					return "IoOp.a64DsbIshst"
				} else {
					return "IoOp.a64Isb"
				}
			}()
			return []any{ctor, est, steps}
		}
	}()
	e1 := alAt(r, 1)
	st1 := alAt(r, 2)
	ioCur := alGet(alAt(e1, 4), "io")
	nio := xalAsFreshVar("io", e1)
	e2 := xalAsSetLive(alTail(nio), "io", alHead(nio))
	step := []any{
		alSym("let-val"),
		alHead(nio),
		"IoEnv σ",
		alCat("sIsaVoid oracle ", alAt(r, 0), " ", ioCur),
	}
	return struct{ Head []any; Tail [][]any }{Head: e2, Tail: alCons(step, st1)}
}

// Emits a memory-write, MMIO-write, atomic, or fence statement, returning `(cons est' steps')`.
// local
func xalAsEmitMemStmt(s []any, op AlSym, ectx []any, est []any, steps [][]any) struct{ Head []any; Tail [][]any } {
	if (alEq(op, alSym("put!")) ||
		alEq(op, alSym("put-u16!")) ||
		alEq(op, alSym("put-u32!")) ||
		alEq(op, alSym("put-u64!"))) {
		w := func() any {
			if alEq(op, alSym("put!")) {
				return 1
			} else if alEq(op, alSym("put-u16!")) {
				return 2
			} else if alEq(op, alSym("put-u32!")) {
				return 4
			} else {
				return 8
			}
		}()
		snm := alStr(nth(1, s))
		ri := xalAsEmitExpr(nth(2, s), ectx, est, steps)
		rv := xalAsEmitExpr(nth(3, s), ectx, alAt(ri, 1), alAt(ri, 2))
		e1 := alAt(rv, 1)
		svar := xalAsSliceCurVar(snm, ectx, e1)
		ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
		ns := xalAsFreshVar(xalAsVarBase(snm), e1)
		e2 := xalAsSetLive(alTail(ns), snm, alHead(ns))
		step := []any{
			alSym("opt-val"),
			alHead(ns),
			alCat("Slice.store ", alStr(w), " ", svar, " ", alAt(ri, 0), " ", alAt(rv, 0)),
			ms,
		}
		return struct{ Head []any; Tail [][]any }{Head: e2, Tail: alCons(step, alAt(rv, 2))}
	} else if alEq(op, alSym("field-put!")) {
		srec := alGet(alAt(ectx, 1), alStr(nth(1, s)))
		frec := alGet(alAt(srec, 5), alStr(nth(2, s)))
		snm := alStr(nth(3, s))
		ri := xalAsEmitExpr(nth(4, s), ectx, est, steps)
		rv := xalAsEmitExpr(nth(5, s), ectx, alAt(ri, 1), alAt(ri, 2))
		e1 := alAt(rv, 1)
		svar := xalAsSliceCurVar(snm, ectx, e1)
		ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
		ns := xalAsFreshVar(xalAsVarBase(snm), e1)
		e2 := xalAsSetLive(alTail(ns), snm, alHead(ns))
		expr := alCat("Slice.fieldStore ", alStr(alAt(frec, 1)), " ", alStr(alAt(frec, 2)), " ", svar, " ", alAt(ri, 0), " ", alAt(rv, 0))
		step := []any{alSym("opt-val"), alHead(ns), expr, ms}
		return struct{ Head []any; Tail [][]any }{Head: e2, Tail: alCons(step, alAt(rv, 2))}
	} else if (alEq(op, alSym("mmio-put-u8!")) ||
		alEq(op, alSym("mmio-put-u16!")) ||
		alEq(op, alSym("mmio-put-u32!")) ||
		alEq(op, alSym("mmio-put-u64!"))) {
		w := func() any {
			if alEq(op, alSym("mmio-put-u8!")) {
				return 1
			} else if alEq(op, alSym("mmio-put-u16!")) {
				return 2
			} else if alEq(op, alSym("mmio-put-u32!")) {
				return 4
			} else {
				return 8
			}
		}()
		snm := alStr(nth(1, s))
		ri := xalAsEmitExpr(nth(2, s), ectx, est, steps)
		rv := xalAsEmitExpr(nth(3, s), ectx, alAt(ri, 1), alAt(ri, 2))
		e1 := alAt(rv, 1)
		svar := xalAsSliceCurVar(snm, ectx, e1)
		ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
		if alEqual(alAt(ectx, 3), "trace") {
			ioCur := alGet(alAt(e1, 4), "io")
			nio := xalAsFreshVar("io", e1)
			e2 := xalAsSetLive(alTail(nio), "io", alHead(nio))
			expr := alCat("Slice.mmioStore ", alStr(w), " oracle ", svar, " ", alAt(ri, 0), " ", alAt(rv, 0), " ", ioCur)
			step := []any{alSym("opt-val"), alHead(nio), expr, ms}
			return struct{ Head []any; Tail [][]any }{Head: e2, Tail: alCons(step, alAt(rv, 2))}
		} else {
			ns := xalAsFreshVar(xalAsVarBase(snm), e1)
			e2 := xalAsSetLive(alTail(ns), snm, alHead(ns))
			expr := alCat("Slice.mmioStoreRam ", alStr(w), " ", svar, " ", alAt(ri, 0), " ", alAt(rv, 0))
			step := []any{alSym("opt-val"), alHead(ns), expr, ms}
			return struct{ Head []any; Tail [][]any }{Head: e2, Tail: alCons(step, alAt(rv, 2))}
		}
	} else if alEq(op, alSym("atomic-store-rel-u64!")) {
		snm := alStr(nth(1, s))
		ri := xalAsEmitExpr(nth(2, s), ectx, est, steps)
		rv := xalAsEmitExpr(nth(3, s), ectx, alAt(ri, 1), alAt(ri, 2))
		e1 := alAt(rv, 1)
		svar := xalAsSliceCurVar(snm, ectx, e1)
		ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
		ns := xalAsFreshVar(xalAsVarBase(snm), e1)
		e2 := xalAsSetLive(alTail(ns), snm, alHead(ns))
		step := []any{
			alSym("opt-val"),
			alHead(ns),
			alCat("Slice.atomicStoreRel ", svar, " ", alAt(ri, 0), " ", alAt(rv, 0)),
			ms,
		}
		return struct{ Head []any; Tail [][]any }{Head: e2, Tail: alCons(step, alAt(rv, 2))}
	} else if (alEq(op, alSym("atomic-xadd-u64!")) || alEq(op, alSym("atomic-cas-u64!"))) {
		r := xalAsEmitExpr(s, ectx, est, steps)
		return struct{ Head []any; Tail [][]any }{Head: alAt(r, 1), Tail: alAt(r, 2)}
	} else if (alEq(op, alSym("fence-acq")) || alEq(op, alSym("fence-rel")) || alEq(op, alSym("fence-seq"))) {
		if alTruthy(xalAsIoActiveP(op, alAt(ectx, 3), alAt(ectx, 4))) {
			kind := func() any {
				if alEq(op, alSym("fence-acq")) {
					return "FenceKind.acq"
				} else if alEq(op, alSym("fence-rel")) {
					return "FenceKind.rel"
				} else {
					return "FenceKind.seq"
				}
			}()
			ioCur := alGet(alAt(est, 4), "io")
			nio := xalAsFreshVar("io", est)
			e2 := xalAsSetLive(alTail(nio), "io", alHead(nio))
			step := []any{alSym("let-val"), alHead(nio), "IoEnv σ", alCat("sFence oracle ", kind, " ", ioCur)}
			return struct{ Head []any; Tail [][]any }{Head: e2, Tail: alCons(step, steps)}
		} else {
			return struct{ Head []any; Tail [][]any }{Head: est, Tail: steps}
		}
	} else {
		return xalAsEmitIsaStmt(s, op, ectx, est, steps)
	}
}

// Formats a single Lean parameter binding `(nm : Ty)`, prefixing `_` when unused in `body`.
// local
func xalAsFmtParam(nm string, ty string, body string) string {
	pnm := func() any { if alTruthy(xalAsIdentUsedP(nm, body)) { return nm }; return alCat("_", nm) }()
	return alCat("(", pnm, " : ", ty, ")")
}

// Builds the parameter declarations and caller argument list for a `while` loop helper.
// local
func xalAsSetupLoopOuter(refs []struct{ Head AlSym; Tail any }, ectx []any, callerEst []any, loopVals map[int64]string, loopRo map[string]string, est []any, pDecls []struct{ Head string; Tail string }, cArgs []string) []any {
	if (refs == nil) {
		return []any{reverse(pDecls), reverse(cArgs), loopVals, loopRo, est}
	} else {
		rf := alHead(refs)
		k := alHead(rf)
		id := alTail(rf)
		if alEq(k, alSym("scalar")) {
			fv := xalAsFreshVar("lp", est)
			cval := alGet(alAt(callerEst, 3), id)
			return xalAsSetupLoopOuter(
				alTail(refs),
				ectx,
				callerEst,
				alPut(loopVals, id, alHead(fv)),
				loopRo,
				alTail(fv),
				alCons(alCons(alHead(fv), "Word"), pDecls),
				alCons(cval, cArgs),
			)
		} else {
			fv := xalAsFreshVar(xalAsVarBase(id), est)
			cval := alGet(alAt(ectx, 8), id)
			return xalAsSetupLoopOuter(
				alTail(refs),
				ectx,
				callerEst,
				loopVals,
				alPut(loopRo, id, alHead(fv)),
				alTail(fv),
				alCons(alCons(alHead(fv), "Slice"), pDecls),
				alCons(cval, cArgs),
			)
		}
	}
}

// Builds mutable scalar parameter declarations for a `while` loop helper.
// local
func xalAsSetupLoopMut(mlids []int64, callerEst []any, loopVals map[int64]string, est []any, pDecls []struct{ Head string; Tail string }, cArgs []string) []any {
	if (mlids == nil) {
		return []any{reverse(pDecls), reverse(cArgs), loopVals, est}
	} else {
		lid := alHead(mlids)
		fv := xalAsFreshVar("lm", est)
		cval := alGet(alAt(callerEst, 3), lid)
		return xalAsSetupLoopMut(
			alTail(mlids),
			callerEst,
			alPut(loopVals, lid, alHead(fv)),
			alTail(fv),
			alCons(alCons(alHead(fv), "Word"), pDecls),
			alCons(cval, cArgs),
		)
	}
}

// Builds MutState slot parameter declarations for a `while` loop helper.
// local
func xalAsSetupLoopMs(mslots []struct{ Head string; Tail AlSym }, callerEst []any, loopLive map[string]string, est []any, pDecls []struct{ Head string; Tail string }, cArgs []string) []any {
	if (mslots == nil) {
		return []any{reverse(pDecls), reverse(cArgs), loopLive, est}
	} else {
		sl := alHead(mslots)
		k := alHead(sl)
		isIo := alEq(alTail(sl), alSym("io"))
		fv := xalAsFreshVar(func() any { if alTruthy(isIo) { return "io" }; return xalAsVarBase(k) }(), est)
		cval := alGet(alAt(callerEst, 4), k)
		return xalAsSetupLoopMs(
			alTail(mslots),
			callerEst,
			alPut(loopLive, k, alHead(fv)),
			alTail(fv),
			alCons(alCons(alHead(fv), func() any { if alTruthy(isIo) { return "IoEnv σ" }; return "Slice" }()), pDecls),
			alCons(cval, cArgs),
		)
	}
}

// Formats `(name . type)` parameter list into Lean signature arguments, blanking unused ones.
// local
func xalAsFmtParamList(ps []struct{ Head string; Tail string }, body string, acc []string) []string {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xalAsFmtParamList(
			alTail(ps),
			body,
			alCons(xalAsFmtParam(alHead(alHead(ps)), alTail(alHead(ps)), body), acc),
		)
	}
}

// Extracts just the Lean parameter name strings from a `(name . type)` list.
// local
func xalAsParamNames(ps []struct{ Head string; Tail string }, acc []string) []string {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xalAsParamNames(alTail(ps), alCons(alHead(alHead(ps)), acc))
	}
}

// Emits a `(while cond body...)` loop as an exported `<fn>_loop_<k> (fuel : Nat)` helper plus caller match.
// local
func xalAsEmitWhile(s []any, rest []any, ectx []any, est []any, mode []any) struct{ Head string; Tail []any } {
	condE := nth(1, s)
	body := alTail(alTail(s))
	mlids := xalAsAssignedLids(body, alAt(est, 2))
	syms := xalAsCollectSyms(alCons(condE, body), map[any]any{})
	orefs := xalAsLoopOuterRefs(alAt(est, 2), alAt(ectx, 8), xalAsLidSet(mlids, map[any]any{}), syms)
	loopIo := alAnd(alAt(ectx, 6), func() any { return xalAsUsesOracleP(alCons(condE, body), ectx) })
	k := alAt(est, 6)
	lfn := alCat(alAt(ectx, 0), "_loop_", alStr(k))
	e0 := []any{
		alAt(est, 0),
		alAt(est, 1),
		alAt(est, 2),
		alAt(est, 3),
		alAt(est, 4),
		alAt(est, 5),
		alWrap((k + 1)),
	}
	fvr := xalAsFreshVar("f", e0)
	fvar := alHead(fvr)
	outr := xalAsSetupLoopOuter(orefs, ectx, est, map[any]any{}, map[any]any{}, alTail(fvr), nil, nil)
	mutr := xalAsSetupLoopMut(mlids, est, alAt(outr, 2), alAt(outr, 4), nil, nil)
	msr := xalAsSetupLoopMs(alAt(ectx, 5), est, map[any]any{}, alAt(mutr, 3), nil, nil)
	lEctx := []any{
		alAt(ectx, 0),
		alAt(ectx, 1),
		alAt(ectx, 2),
		alAt(ectx, 3),
		alAt(ectx, 4),
		alAt(ectx, 5),
		alAt(ectx, 6),
		alAt(ectx, 7),
		alAt(outr, 3),
		alAt(ectx, 9),
	}
	lEst0 := []any{
		alAt(alAt(msr, 3), 0),
		alAt(alAt(msr, 3), 1),
		alAt(est, 2),
		alAt(mutr, 2),
		alAt(msr, 2),
		alAt(alAt(msr, 3), 5),
		alAt(alAt(msr, 3), 6),
	}
	lMode := []any{
		alSym("loop"),
		alCat(alAt(ectx, 9), ".", lfn),
		fvar,
		loopIo,
		xalAsParamNames(alAt(outr, 0), nil),
		mlids,
	}
	rc := xalAsEmitExpr(condE, lEctx, lEst0, nil)
	estC := alAt(rc, 1)
	rb := xalAsEmitStmts(body, lEctx, estC, lMode)
	estB := alTail(rb)
	exitLs := xalAsTupleVal(xalAsLidVars(mlids, alAt(estC, 3), nil))
	exitMs := xalAsPackMs(alAt(ectx, 5), alAt(estC, 4))
	stepBody := xalAsWrapSteps(
		alAt(rc, 2),
		alCat("if !(", alAt(rc, 0), ") then\n", "  SRes.ok (Flow.next ", exitLs, ") ", exitMs, "\n", "else\n", xalAsIndent(alHead(rb), "  ")),
	)
	fPat := func() any { if alTruthy(xalAsIdentUsedP(fvar, stepBody)) { return fvar }; return "_" }()
	zeroMs := xalAsPackMs(alAt(ectx, 5), alAt(lEst0, 4))
	lBody := alCat("match fuel with\n", "| 0 => SRes.outOfFuel ", zeroMs, "\n", "| ", fPat, " + 1 =>\n", xalAsIndent(stepBody, "  "))
	allPdecls := xalAppendFast(alAt(outr, 0), xalAppendFast(alAt(mutr, 0), alAt(msr, 0)))
	sigParts := xalAppendFast(
		xalAppendFast(
			func() any { if alTruthy(alAt(ectx, 6)) { return []any{"{σ : Type}"} }; return nil }(),
			alCons("(fuel : Nat)", func() any { if alTruthy(loopIo) { return []any{"(oracle : σ → IoOp → IoReply × σ)"} }; return nil }()),
		),
		xalAsFmtParamList(allPdecls, lBody, nil),
	)
	lTy := xalAsTupleType(xalAsWordTypes(mlids, nil))
	ldef := alCat("def ", lfn, " ", xalJoin(sigParts, " "), " : SRes (Flow Word (", lTy, ")) (", alAt(ectx, 7), ") :=\n", xalAsIndent(lBody, "  "))
	estAfterDef := []any{
		alAt(estB, 0),
		alAt(estB, 1),
		alAt(est, 2),
		alAt(est, 3),
		alAt(est, 4),
		alCons(ldef, alAt(estB, 5)),
		alAt(estB, 6),
	}
	callArgs := xalAppendFast(
		alCons("defaultFuel", func() any { if alTruthy(loopIo) { return []any{"oracle"} }; return nil }()),
		xalAppendFast(alAt(outr, 1), xalAppendFast(alAt(mutr, 1), alAt(msr, 1))),
	)
	callS := alCat(alAt(ectx, 9), ".", lfn, " ", xalJoin(callArgs, " "))
	fl := xalAsFreshLids(mlids, alAt(estAfterDef, 3), estAfterDef, nil)
	fm := xalAsFreshSlots(alAt(ectx, 5), alAt(alAt(fl, 2), 4), alAt(fl, 2), nil)
	eNext := []any{
		alAt(alAt(fm, 2), 0),
		alAt(alAt(fm, 2), 1),
		alAt(est, 2),
		alAt(fl, 1),
		alAt(fm, 1),
		alAt(alAt(fm, 2), 5),
		alAt(alAt(fm, 2), 6),
	}
	rr := xalAsEmitStmts(rest, ectx, eNext, mode)
	retArm := xalAsEmitRetVal("rv_w", "ms_w", mode)
	matchS := alCat("match ", callS, " with\n", "| SRes.trap ms_t => SRes.trap ms_t\n", "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n", "| SRes.ok (Flow.ret rv_w) ms_w => ", retArm, "\n", "| SRes.ok (Flow.next ", xalAsTuplePat(alAt(fl, 0), alHead(rr)), ") ", xalAsTuplePat(alAt(fm, 0), alHead(rr)), " =>\n", xalAsIndent(alHead(rr), "  "))
	return struct{ Head string; Tail []any }{Head: matchS, Tail: alTail(rr)}
}

// Emits an `(if cond then [else])` statement followed by `rest`, avoiding Flow joins on single-fallthrough guards.
// local
func xalAsEmitIfStmt(s []any, rest []any, ectx []any, est []any, mode []any) struct{ Head string; Tail []any } {
	hasElse := (xalProperListLen(s) == 4)
	rc := xalAsEmitExpr(nth(1, s), ectx, est, nil)
	cv := alAt(rc, 0)
	e1 := alAt(rc, 1)
	stc := alAt(rc, 2)
	tArm := nth(2, s)
	eArm := func() any { if alTruthy(hasElse) { return nth(3, s) }; return nil }()
	tExits := xalAsStmtExitsP(tArm)
	eExits := alAnd(hasElse, func() any { return xalAsStmtExitsP(eArm) })
	if ((rest == nil) || (alTruthy(tExits) && alTruthy(eExits))) {
		rt := xalAsEmitStmts([]any{tArm}, ectx, e1, mode)
		et := alTail(rt)
		e1b := []any{alAt(et, 0), alAt(et, 1), alAt(e1, 2), alAt(e1, 3), alAt(e1, 4), alAt(et, 5), alAt(et, 6)}
		re := xalAsEmitStmts(
			func() any { if alTruthy(hasElse) { return []any{eArm} }; return nil }(),
			ectx,
			e1b,
			mode,
		)
		return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(
			stc,
			alCat("if ", cv, " then\n", xalAsIndent(alHead(rt), "  "), "\nelse\n", xalAsIndent(alHead(re), "  ")),
		), Tail: alTail(re)}
	} else if alTruthy(tExits) {
		rt := xalAsEmitStmts([]any{tArm}, ectx, e1, mode)
		et := alTail(rt)
		e1b := []any{alAt(et, 0), alAt(et, 1), alAt(e1, 2), alAt(e1, 3), alAt(e1, 4), alAt(et, 5), alAt(et, 6)}
		re := xalAsEmitStmts(
			func() any { if alTruthy(hasElse) { return alCons(eArm, rest) }; return rest }(),
			ectx,
			e1b,
			mode,
		)
		return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(
			stc,
			alCat("if ", cv, " then\n", xalAsIndent(alHead(rt), "  "), "\nelse\n", xalAsIndent(alHead(re), "  ")),
		), Tail: alTail(re)}
	} else if alTruthy(eExits) {
		rt := xalAsEmitStmts(alCons(tArm, rest), ectx, e1, mode)
		et := alTail(rt)
		e1b := []any{alAt(et, 0), alAt(et, 1), alAt(e1, 2), alAt(e1, 3), alAt(e1, 4), alAt(et, 5), alAt(et, 6)}
		re := xalAsEmitStmts([]any{eArm}, ectx, e1b, mode)
		return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(
			stc,
			alCat("if ", cv, " then\n", xalAsIndent(alHead(rt), "  "), "\nelse\n", xalAsIndent(alHead(re), "  ")),
		), Tail: alTail(re)}
	} else {
		return xalAsEmitIfJoin(cv, stc, tArm, eArm, hasElse, rest, ectx, e1, mode)
	}
}

// Emits a two-way falling-through `if` statement joined cleanly via `SRes (Flow ... JoinState) MutState`.
// local
func xalAsEmitIfJoin(cv string, stc [][]any, tArm any, eArm any, hasElse bool, rest []any, ectx []any, e1 []any, mode []any) struct{ Head string; Tail []any } {
	both := func() any { if alTruthy(hasElse) { return []any{tArm, eArm} }; return []any{tArm} }()
	jlids := xalAsAssignedLids(both, alAt(e1, 2))
	inLoop := (alEq(alAt(mode, 0), alSym("loop")) || alEq(alAt(mode, 0), alSym("join-brk")))
	hasBrk := alAnd(inLoop, func() any { return xalAsHasBreakP(both) })
	loopMlids := func() any {
		if alEq(alAt(mode, 0), alSym("loop")) {
			return alAt(mode, 5)
		} else if alEq(alAt(mode, 0), alSym("join-brk")) {
			return alAt(mode, 2)
		} else {
			return nil
		}
	}()
	jmode := func() any { if alTruthy(hasBrk) { return []any{alSym("join-brk"), jlids, loopMlids} }; return []any{alSym("join"), jlids} }()
	rt := xalAsEmitStmts([]any{tArm}, ectx, e1, jmode)
	et := alTail(rt)
	e1b := []any{alAt(et, 0), alAt(et, 1), alAt(e1, 2), alAt(e1, 3), alAt(e1, 4), alAt(et, 5), alAt(et, 6)}
	re := xalAsEmitStmts(
		func() any { if alTruthy(hasElse) { return []any{eArm} }; return nil }(),
		ectx,
		e1b,
		jmode,
	)
	ee := alTail(re)
	eJoin := []any{alAt(ee, 0), alAt(ee, 1), alAt(e1, 2), alAt(e1, 3), alAt(e1, 4), alAt(ee, 5), alAt(ee, 6)}
	fl := xalAsFreshLids(jlids, alAt(eJoin, 3), eJoin, nil)
	fm := xalAsFreshSlots(alAt(ectx, 5), alAt(alAt(fl, 2), 4), alAt(fl, 2), nil)
	eNext := []any{
		alAt(alAt(fm, 2), 0),
		alAt(alAt(fm, 2), 1),
		alAt(e1, 2),
		alAt(fl, 1),
		alAt(fm, 1),
		alAt(alAt(fm, 2), 5),
		alAt(alAt(fm, 2), 6),
	}
	rr := xalAsEmitStmts(rest, ectx, eNext, mode)
	ifExpr := alCat("(if ", cv, " then\n", xalAsIndent(alHead(rt), "  "), "\nelse\n", xalAsIndent(alHead(re), "  "), ")")
	arms := func() any { if alTruthy(hasBrk) { return alCat("| SRes.ok (Flow.ret (Flow.ret rv_j)) ms_j => ", xalAsEmitRetVal("rv_j", "ms_j", mode), "\n", "| SRes.ok (Flow.ret (Flow.next ls_j)) ms_j => ", xalAsEmitBreakVal("ls_j", "ms_j", mode), "\n") }; return alCat("| SRes.ok (Flow.ret rv_j) ms_j => ", xalAsEmitRetVal("rv_j", "ms_j", mode), "\n") }()
	matchS := alCat("match ", ifExpr, " with\n", "| SRes.trap ms_t => SRes.trap ms_t\n", "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n", arms, "| SRes.ok (Flow.next ", xalAsTuplePat(alAt(fl, 0), alHead(rr)), ") ", xalAsTuplePat(alAt(fm, 0), alHead(rr)), " =>\n", xalAsIndent(alHead(rr), "  "))
	return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(stc, matchS), Tail: alTail(rr)}
}

// Emits a Typed Alien-S statement sequence in `mode`, returning `(cons lean-expr-str est')`.
func xalAsEmitStmts(stmts []any, ectx []any, est []any, mode []any) struct{ Head string; Tail []any } {
	if (stmts == nil) {
		return xalAsEmitFallthrough(ectx, est, mode)
	} else {
		s := alHead(stmts)
		rest := alTail(stmts)
		op := alHead(s)
		if alEq(op, alSym("xa-as-restore-scope")) {
			return xalAsEmitStmts(rest, ectx, xalAsReplaceScope(est, nth(1, s)), mode)
		} else if alEq(op, alSym("return")) {
			r := xalAsEmitExpr(nth(1, s), ectx, est, nil)
			e1 := alAt(r, 1)
			ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
			return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(alAt(r, 2), xalAsEmitRetVal(alAt(r, 0), ms, mode)), Tail: e1}
		} else if alEq(op, alSym("break")) {
			mlids := func() any { if alEq(alAt(mode, 0), alSym("loop")) { return alAt(mode, 5) }; return alAt(mode, 2) }()
			ls := xalAsTupleVal(xalAsLidVars(mlids, alAt(est, 3), nil))
			ms := xalAsPackMs(alAt(ectx, 5), alAt(est, 4))
			return struct{ Head string; Tail []any }{Head: xalAsEmitBreakVal(ls, ms, mode), Tail: est}
		} else if alEq(op, alSym("set!")) {
			nm := alStr(nth(1, s))
			lid := alGet(alAt(est, 2), nm)
			r := xalAsEmitExpr(nth(2, s), ectx, est, nil)
			fv := xalAsFreshVar(xalAsVarBase(nm), alAt(r, 1))
			e2 := xalAsSetVal(alTail(fv), lid, alHead(fv))
			rr := xalAsEmitStmts(rest, ectx, e2, mode)
			step := []any{alSym("let-val"), alHead(fv), "Word", alAt(r, 0)}
			return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(alCons(step, alAt(r, 2)), alHead(rr)), Tail: alTail(rr)}
		} else if alEq(op, alSym("progn")) {
			return xalAsEmitStmts(xalAppendFast(alTail(s), rest), ectx, est, mode)
		} else if alEq(op, alSym("let")) {
			saved := alAt(est, 2)
			ir := xalAsEmitLetInits(nth(1, s), ectx, saved, est, nil, nil)
			e1 := xalAsApplyLetBinds(alAt(ir, 0), alAt(ir, 1))
			rr := xalAsEmitStmts(
				xalAppendFast(alTail(alTail(s)), alCons([]any{alSym("xa-as-restore-scope"), saved}, rest)),
				ectx,
				e1,
				mode,
			)
			return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(alAt(ir, 2), alHead(rr)), Tail: alTail(rr)}
		} else if alEq(op, alSym("let*")) {
			saved := alAt(est, 2)
			br := xalAsEmitLetstarBinds(nth(1, s), ectx, est, nil)
			rr := xalAsEmitStmts(
				xalAppendFast(alTail(alTail(s)), alCons([]any{alSym("xa-as-restore-scope"), saved}, rest)),
				ectx,
				alHead(br),
				mode,
			)
			return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(alTail(br), alHead(rr)), Tail: alTail(rr)}
		} else if alEq(op, alSym("let-mv")) {
			saved := alAt(est, 2)
			br := xalAsEmitLetMv(nth(1, s), nth(2, s), ectx, est, nil)
			rr := xalAsEmitStmts(
				xalAppendFast(
					alTail(alTail(alTail(s))),
					alCons([]any{alSym("xa-as-restore-scope"), saved}, rest),
				),
				ectx,
				alHead(br),
				mode,
			)
			return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(alTail(br), alHead(rr)), Tail: alTail(rr)}
		} else if alEq(op, alSym("if")) {
			return xalAsEmitIfStmt(s, rest, ectx, est, mode)
		} else if alEq(op, alSym("while")) {
			return xalAsEmitWhile(s, rest, ectx, est, mode)
		} else {
			mr := xalAsEmitMemStmt(s, op, ectx, est, nil)
			rr := xalAsEmitStmts(rest, ectx, alHead(mr), mode)
			return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(alTail(mr), alHead(rr)), Tail: alTail(rr)}
		}
	}
}

// Seeds initial emitter state `(scope vals live ro-slices param-decls)` from a leaf's parameter list.
// local
func xalAsSeedLeafParams(params [][]any, msSet map[string]bool, est []any, ro map[string]string, pdecls []struct{ Head string; Tail string }) []any {
	if (params == nil) {
		return []any{est, ro, reverse(pdecls)}
	} else {
		p := alHead(params)
		nm := alAt(p, 0)
		k := alAt(p, 1)
		lnm := xalAsVarBase(nm)
		if alEq(k, alSym("i64")) {
			return xalAsSeedLeafParams(
				alTail(params),
				msSet,
				xalAsBindScalar(est, nm, lnm),
				ro,
				alCons(alCons(lnm, "Word"), pdecls),
			)
		} else if alHas(msSet, nm) {
			return xalAsSeedLeafParams(
				alTail(params),
				msSet,
				xalAsSetLive(est, nm, lnm),
				ro,
				alCons(alCons(lnm, "Slice"), pdecls),
			)
		} else {
			return xalAsSeedLeafParams(
				alTail(params),
				msSet,
				est,
				alPut(ro, nm, lnm),
				alCons(alCons(lnm, "Slice"), pdecls),
			)
		}
	}
}

// Builds a membership map `slot-key -> t` from `mslots`.
// local
func xalAsMslotSet(mslots []struct{ Head string; Tail AlSym }, acc map[string]bool) map[string]bool {
	if (mslots == nil) {
		return acc
	} else {
		return xalAsMslotSet(alTail(mslots), alPut(acc, alHead(alHead(mslots)), true))
	}
}

// Emits all `<fn>_loop_<k>` helpers and the top-level Lean `def` for one analyzed leaf record.
// local
func xalAsEmitLeaf(lrec []any, smap map[string][]any, lmap map[string][]any, mmioModel string, isaOracle *string, modName string) string {
	nm := alAt(lrec, 0)
	params := alAt(lrec, 1)
	isrP := alAt(lrec, 2)
	body := alAt(lrec, 3)
	usesIo := alAt(lrec, 4)
	mslots := alAt(lrec, 6)
	fnId := xalAsFnIdent(nm)
	msTy := xalAsTupleType(xalAsMslotsTypes(mslots, nil))
	est0 := []any{
		0,
		0,
		map[any]any{},
		map[any]any{},
		func() any { if alTruthy(usesIo) { return alPut(map[any]any{}, "io", "io") }; return map[any]any{} }(),
		nil,
		0,
	}
	seed := xalAsSeedLeafParams(params, xalAsMslotSet(mslots, map[any]any{}), est0, map[any]any{}, nil)
	ectx := []any{fnId, smap, lmap, mmioModel, isaOracle, mslots, usesIo, msTy, alAt(seed, 1), modName}
	rr := xalAsEmitStmts(body, ectx, alAt(seed, 0), []any{alSym("fn")})
	bodyS := alHead(rr)
	loops := reverse(alAt(alTail(rr), 5))
	pBase := xalAsFmtParamList(alAt(seed, 2), bodyS, nil)
	pIo := func() any {
		if alTruthy(usesIo) {
			return []any{
				xalAsFmtParam("oracle", "σ → IoOp → IoReply × σ", bodyS),
				xalAsFmtParam("io", "IoEnv σ", bodyS),
			}
		} else {
			return nil
		}
	}()
	pAll := xalAppendFast(
		func() any { if alTruthy(usesIo) { return []any{"{σ : Type}"} }; return nil }(),
		xalAppendFast(pBase, pIo),
	)
	sigArgs := func() any { if (pAll == nil) { return "" }; return alCat(" ", xalJoin(pAll, " ")) }()
	isrHdr := func() any { if alTruthy(isrP) { return "-- (attrs isr)\n" }; return "" }()
	fdef := alCat(isrHdr, "def ", fnId, sigArgs, " : SRes Word (", msTy, ") :=\n", xalAsIndent(bodyS, "  "))
	blocks := xalAppendFast(loops, []any{fdef})
	return xalJoin(blocks, "\n\n")
}

// Emits `sizeof` and per-field `off_<field>` Lean `Word` constants for one `struct-layout`.
// local
func xalAsEmitStructConsts(srec []any) string {
	snm := xalAsFnIdent(alAt(srec, 0))
	sz := alAt(srec, 1)
	flist := alAt(srec, 4)
	hdr := alCat("def ", snm, "_sizeof : Word := ", xalAsEmitLit(sz))
	fdefs := xalAsEmitFieldConsts(snm, flist, nil)
	return xalJoin(alCons(hdr, fdefs), "\n")
}

// Emits `def <Struct>_off_<field> : Word := ...` lines for all fields of a struct.
// local
func xalAsEmitFieldConsts(snm string, flist [][]any, acc []string) []string {
	if (flist == nil) {
		return reverse(acc)
	} else {
		f := alHead(flist)
		fid := xalAsFnIdent(alAt(f, 0))
		return xalAsEmitFieldConsts(
			snm,
			alTail(flist),
			alCons(alCat("def ", snm, "_off_", fid, " : Word := ", xalAsEmitLit(alAt(f, 1))), acc),
		)
	}
}

// Emits Lean code for all structs in `slist`.
// local
func xalAsEmitStructs(slist [][]any, acc []string) []string {
	if (slist == nil) {
		return reverse(acc)
	} else {
		return xalAsEmitStructs(alTail(slist), alCons(xalAsEmitStructConsts(alHead(slist)), acc))
	}
}

// Emits Lean code for all leaves in topological order.
// local
func xalAsEmitLeaves(leaves [][]any, smap map[string][]any, lmap map[string][]any, mmioModel string, isaOracle *string, modName string, acc []string) []string {
	if (leaves == nil) {
		return reverse(acc)
	} else {
		return xalAsEmitLeaves(
			alTail(leaves),
			smap,
			lmap,
			mmioModel,
			isaOracle,
			modName,
			alCons(xalAsEmitLeaf(alHead(leaves), smap, lmap, mmioModel, isaOracle, modName), acc),
		)
	}
}

// Counts ISR and privileged leaves in an analyzed leaf list for `--stats`.
// local
func xalAsCountLeafFlags(leaves [][]any, isr int64, priv int64) struct{ Head int64; Tail int64 } {
	if (leaves == nil) {
		return struct{ Head int64; Tail int64 }{Head: isr, Tail: priv}
	} else {
		l := alHead(leaves)
		return xalAsCountLeafFlags(
			alTail(leaves),
			func() any { if alTruthy(alAt(l, 2)) { return alWrap((isr + 1)) }; return isr }(),
			func() any { if alTruthy(alAt(l, 7)) { return alWrap((priv + 1)) }; return priv }(),
		)
	}
}

// Translates an analyzed Typed Alien-S module into complete Lean 4 source and returns `(vec lean-str stats-vec)`.
func xalAsEmitModule(amod []any, cfg map[string]any) []any {
	slist := alAt(amod, 0)
	smap := alAt(amod, 1)
	leaves := alAt(amod, 2)
	lmap := alAt(amod, 3)
	usesUnchk := alAt(amod, 4)
	modName := alMapGetOr(cfg, "module", "AlienSExtracted")
	importPre := alMapGetOr(cfg, "import-prelude", nil)
	preMod := alMapGetOr(cfg, "prelude-module", "AlienSModel")
	mmioModel := alMapGetOr(cfg, "mmio-model", "trace")
	isaOracle := alMapGetOr(cfg, "isa-oracle", nil)
	hdr := alCat("-- Generated by alien-lean --alien-s (AlienSModel v1, Init-only Lean 4.36.0)\n", "-- mmio_model=", mmioModel, " isa_oracle=", func() any { if (isaOracle == nil) { return "none" }; return isaOracle }(), "\n", func() any { if alTruthy(usesUnchk) { return "-- PROVENANCE: --model-unchecked-as-checked enabled; at-unchecked modeled as checked Slice.load 1.\n" }; return "" }(), "\n", func() any { if alTruthy(importPre) { return alCat("import ", preMod, "\n\nnamespace ", modName, "\n\nopen ", preMod, "\n\n") }; return alCat("namespace ", modName, "\n\n", xalAsPreludeBody(), "\n") }())
	sParts := xalAsEmitStructs(slist, nil)
	lParts := xalAsEmitLeaves(leaves, smap, lmap, mmioModel, isaOracle, modName, nil)
	allParts := xalAppendFast(sParts, lParts)
	body := xalJoin(allParts, "\n\n")
	out := alCat(hdr, body, "\n\nend ", modName, "\n")
	fcnt := xalAsCountLeafFlags(leaves, 0, 0)
	stats := []any{
		xalProperListLen(slist),
		xalProperListLen(leaves),
		alHead(fcnt),
		alTail(fcnt),
		xalCountLines(out),
	}
	return []any{out, stats}
}

