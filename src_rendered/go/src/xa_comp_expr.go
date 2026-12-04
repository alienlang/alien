// [Alien pure view (go) | 824 fns, 0 structs | 0 effectful]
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
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }

// List of integer hardware register indices for expression codegen.
type XaCompExprRegList = []int64

// List of strings used for expression codegen labels and identifiers.
type XaCompExprStrList = []string

// Generic list of `(a . b)` pairs for expression codegen binding tables.
type XaCompExprPairList[A any, B any] = []struct{ Head A; Tail B }

// Discovered pure macro (via alien-fmt --discover-macros)
// Convenience macro that rewinds the slot cursor on the context returned in the car of a codegen result pair.
// macro
func xaCtxRestoreCar(saved any, res any) any {
	return alQuasiquote(alList(alSym("xa-ctx-restore-slot"), alUnquote(saved), alList(alSym("car"), alUnquote(res))))
}

// Append a single encoded IR instruction into the current compilation module's code buffer.
func xaEmitSeq(mod any, ins any) any {
	return xaCmodEmit(ins, mod)
}

// Emit RDTSC function-exit cycle accounting before a non-leaf return when profiling instrumentation is enabled.
func xaEmitProfExitIn(ctx any, mod any) any {
	if (xaCmodXcmprof(mod) == nil) {
		return mod
	} else {
		fn := xaFnctxXfcfn(ctx)
		if alEqual(alLen(fn), 0) {
			return mod
		} else {
			frec := xaSbGetVal(fn, xaCmodXcmfuns(mod))
			if (frec == nil) {
				return mod
			} else {
				fid := alHead(frec)
				tlbl := xaCat3("xpc_", alStr(fid), "_t")
				return xaEmit(
					mod,
					movRr(11, 0),
					movRm(10, 4, 0),
					movMr(4, 0, 2),
					rdtsc(),
					shlRi(2, 32),
					orRr(0, 2),
					subRr(0, 10),
					movRrip(10, tlbl),
					addRr(10, 0),
					movRipr(tlbl, 10),
					movRm(2, 4, 0),
					movRr(0, 11),
				)
			}
		}
	}
}

// Zero the thread-local multi-value frame marker (gs:[224]) when a single-value expression sits in mv-let tail mode.
func xaClearMvIf2(intail any, mod any) any {
	if (!(alEqual(intail, 2))) {
		return mod
	} else {
		m1 := xaEmit(mod, movRi(11, 0))
		return xaEmit(m1, movGsr(224, 11))
	}
}

// Emit a runtime type guard check against a register, bypassing untyped or boolean annotations.
func xaCgEmitTypeGuard(pt any, reg any, scr any, scr2 any, allowbig any, mod any) any {
	if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
		return mod
	} else {
		lp := xaCmodLabel(".Ltg", mod)
		lok := alHead(lp)
		mod1 := alTail(lp)
		nc := xaEmitTypeGuardCore(pt, reg, scr, scr2, lok, allowbig, mod1, xaCmodXcmcode(mod1))
		return alCons(nc, alTail(mod1))
	}
}

// Check whether the current function is declared to return exactly one value (scalar return contract).
func xaCgScalarReturnP(ctx any, mod any) any {
	return alEqual(xaCmodDeclaredRetcnt(xaFnctxXfcfn(ctx), mod), 1)
}

// Map legacy return-guard + scalar-return flag to rt_tail_guard descriptor code:
// nil (plain tail jump), 0..16 (O(1)-stack trampoline), or 'unsupported (struct/ADT guard).
func xaCgTailGuardCode(rg any, scalarP any) any {
	if (rg == nil) {
		if alTruthy(scalarP) {
			return 0
		} else {
			return nil
		}
	} else if alEqual(rg, 1) {
		return 1
	} else if alEqual(rg, "f64") {
		return 2
	} else if alEqual(rg, "str") {
		return 3
	} else if alEqual(rg, "sym") {
		return 4
	} else if alEqual(rg, "pair") {
		return 5
	} else if alEqual(rg, "list") {
		return 6
	} else if alEqual(rg, "vec") {
		return 7
	} else if alEqual(rg, "map") {
		return 8
	} else if alEqual(rg, "fn") {
		return 9
	} else if alEqual(rg, "slice") {
		return 10
	} else if alEqual(rg, "pid") {
		return 11
	} else if alEqual(rg, "i64-vec") {
		return 12
	} else if alEqual(rg, "f64-vec") {
		return 13
	} else if alEqual(rg, "f32-vec") {
		return 14
	} else if alEqual(rg, "i32-vec") {
		return 15
	} else if alEqual(rg, "u8-vec") {
		return 16
	} else {
		return alSym("unsupported")
	}
}

// True when a direct callee already enforces caller's return type guard `rg` itself.
func xaCgCalleeCoversRetguardP(callee any, rg any, mod any) any {
	if (rg == nil) {
		return true
	} else {
		crt := xaTypFnRet(callee, mod)
		if (alEqual(crt, rg) && alEqual(xaCmodDeclaredRetcnt(callee, mod), 1)) {
			if alEqual(rg, 1) {
				frec := xaSbGetVal(callee, xaCmodXcmfuns(mod))
				return ((!(frec == nil)) && (xaBodyIsRawI64RefP(nth(3, frec)) == nil))
			} else {
				return true
			}
		} else {
			return nil
		}
	}
}

// Classify a direct tail call as `'tail-jmp` (covered single-return) or `'scalar-tail` (needs truncation/guard).
func xaCgCallTailMode(callee any, intail any, ctx any, mod any) any {
	if (!(alEqual(intail, true))) {
		return intail
	} else {
		rg := xaCmodRetguard(mod)
		needTrunc := alAnd(
			xaCgScalarReturnP(ctx, mod),
			func() any {
				return (!(alTruthy(xaO2CalleeSingleRetP(callee, mod))))
			},
		)
		needRg := ((!(rg == nil)) && (!(alTruthy(xaCgCalleeCoversRetguardP(callee, rg, mod)))))
		if ((needTrunc == nil) && (needRg == nil)) {
			return alSym("tail-jmp")
		} else {
			return alSym("scalar-tail")
		}
	}
}

// Finalize expression codegen in tail or mv-let mode by clearing MV state, checking return guards, and emitting epilogue/ret.
func xaFinishTail(intail any, ctx any, mod any) any {
	if alEqual(intail, 2) {
		return xaClearMvIf2(2, mod)
	} else if (alEqual(intail, true) == nil) {
		return mod
	} else {
		rg := xaCmodRetguard(mod)
		m0 := func() any { if alTruthy(xaCgScalarReturnP(ctx, mod)) { return xaClearMvIf2(2, mod) }; return mod }()
		mg := func() any { if (rg == nil) { return m0 }; return xaCgEmitTypeGuard(rg, 0, 11, 10, nil, m0) }()
		if alTruthy(xaFnctxXfcleaf(ctx)) {
			return xaEmit(mg, ret())
		} else {
			mp := xaEmitProfExitIn(ctx, mg)
			nc := xaRtEpiOnto(xaCmodXcmcode(mp))
			return xaCmodUpd(mp, _code, nc)
		}
	}
}

// Load a lexical binding from its register, stack frame slot, raw-sp slot, or closure environment slot into a target register.
func xaEmitLoadLoc(loc any, reg any, mod any) any {
	kind := alHead(loc)
	idx := nth(1, loc)
	if alEqual(kind, 0) {
		return xaEmit(mod, movRr(reg, idx))
	} else if alEqual(kind, 1) {
		return xaEmit(mod, movRm(reg, 5, xaSlotOff(idx)))
	} else if alEqual(kind, 4) {
		return xaEmit(mod, movRm(reg, 4, (idx * 8)))
	} else {
		i8 := (idx * 8)
		off := (36 + i8)
		mod2 := xaEmit(mod, movRm(reg, 5, -40))
		return xaEmit(mod2, movRm(reg, reg, off))
	}
}

// Read a lexical variable into a general-purpose register, boxing unboxed XMM f64 locals on the fly.
func xaEmitReadVar(loc any, reg any, mod any) any {
	if alEqual(alHead(loc), 3) {
		m1 := xaEmit(mod, movsdXx(0, nth(1, loc)))
		m2 := xaCgF64BoxXmm0(m1)
		if alEqual(reg, 0) {
			return m2
		} else {
			return xaEmit(m2, movRr(reg, 0))
		}
	} else {
		return xaEmitLoadLoc(loc, reg, mod)
	}
}

// Store a register value into a mutable lexical binding's register, frame slot, or sp-relative slot.
func xaEmitStoreLoc(loc any, reg any, mod any) any {
	kind := alHead(loc)
	idx := nth(1, loc)
	if alEqual(kind, 0) {
		return xaEmit(mod, movRr(idx, reg))
	} else if alEqual(kind, 2) {
		panic("Compiler error: unboxed closure slot store")
	} else if alEqual(kind, 4) {
		return xaEmit(mod, movMr(4, (idx * 8), reg))
	} else {
		return xaEmit(mod, movMr(5, xaSlotOff(idx), reg))
	}
}

// Resolve the data label for a top-level global variable slot in standalone or XAO mode.
func xaGlobLblOf(gid any, gname any, mod any) any {
	if alEqual(alLen(xaCmodXcmobjpfx(mod)), 0) {
		return alCat("xg_", alStr(gid))
	} else {
		return alCat("xg:", gname)
	}
}

// Materialize any quoted datum into a register, using immediate encodings for atoms and interned quote slots for aggregates.
func xaCgQuoteInto(qval any, reg any, mod any) any {
	if (qval == nil) {
		return xaEmit(mod, movRi(reg, 7))
	} else if numberp(qval) {
		return xaCgIntInto(qval, reg, mod)
	} else if stringp(qval) {
		return xaCgStrInto(qval, reg, mod)
	} else if symbolp(qval) {
		return xaCgSymLitInto(alStr(qval), reg, mod)
	} else {
		pair := xaCmodAddQuote(qval, mod)
		qid := alHead(pair)
		mod2 := alTail(pair)
		lbl := xaObjSym("xq_", qid, mod2)
		return xaEmit(mod2, movRrip(reg, lbl))
	}
}

// Compile a `(quote ...)` expression into rax and apply tail-position finalization.
func xaCgQuote(qval any, intail any, ctx any, mod any) any {
	__th_1 := mod
	__th_2 := xaClearMvIf2(intail, __th_1)
	__th_3 := xaCgQuoteInto(qval, 0, __th_2)
	__th_4 := xaFinishTail(intail, ctx, __th_3)
	return alCons(ctx, __th_4)
}

// Load a variable reference into a target register, resolving locals, `__xa_b_` builtin aliases, `t`/`nil`, functions, and builtins.
func xaCgVarInto(vname any, reg any, ctx any, mod any) any {
	loc := xaLexLookup(vname, xaFnctxXfcenv(ctx))
	if ((loc == nil) == nil) {
		return xaEmitReadVar(loc, reg, mod)
	} else if alTruthy(xaBiAliasP(vname)) {
		bn := alSub(vname, 7, alLen(vname))
		binfo := xaBuiltinInfo(bn)
		if ((binfo == nil) == nil) {
			return xaCgVarBuiltinInto(nth(2, binfo), reg, xaCgCapGuard(bn, ctx, mod))
		} else {
			panic(alCat("Unbound variable: ", vname))
		}
	} else if alEqual(vname, "t") {
		return xaEmit(mod, movRrip(reg, "rt_val_t"))
	} else if alEqual(vname, "nil") {
		return xaEmit(mod, movRi(reg, 7))
	} else {
		frec := xaSbGetVal(vname, xaCmodXcmfuns(mod))
		if (!(frec == nil)) {
			return xaCgVarFunInto(alHead(frec), vname, reg, mod)
		} else {
			binfo := xaBuiltinInfo(vname)
			if ((binfo == nil) == nil) {
				return xaCgVarBuiltinInto(nth(2, binfo), reg, xaCgCapGuard(vname, ctx, mod))
			} else {
				panic(alCat("Unbound variable: ", vname))
			}
		}
	}
}

// Direct calls must pass exactly the callee's parameters (missing arguments would otherwise be taken from whatever
// the argument registers still hold). Checked before any inlining / fast-path decision, identically at -O1 and -O2.
func xaCgArityGuardFn(hname any, frec any, args any, mod any) any {
	ar := nth(1, frec)
	if (ar < 0) {
		return mod
	} else {
		ok := xaArityCheck(hname, alCons(ar, ar), xaListLen(args))
		return mod
	}
}

// Enforce compile-time builtin call arity against the builtin's allowed range before any fast-path lowering.
func xaCgArityGuardBi(hname any, binfo any, args any, mod any) any {
	ok := xaArityCheck(hname, xaBuiltinArityRange(hname, alHead(binfo)), xaListLen(args))
	return mod
}

// Defense in depth: codegen itself refuses to emit a capability-gated builtin that the (pre-/post-optimizer)
// capability walk did not allow, so an optimizer bug can never turn into a capability bypass.
func xaCgCapGuard(hname any, ctx any, mod any) any {
	cspec := xaCmodCaps(mod)
	if (cspec == nil) {
		return mod
	} else {
		rc := xaOpRequiredCap(hname)
		if ((!(rc == nil)) && (xaCapAllowedP(rc, alTail(cspec)) == nil)) {
			panic(alCat("Capability error in codegen: ", alCat(hname, alCat(" requires capability ", rc))))
		} else {
			return mod
		}
	}
}

// Load a tagged first-class closure pointer (tag 4) for a top-level user function into a register.
func xaCgVarFunInto(fid any, fname any, reg any, mod any) any {
	lbl := xaCloLblOf(fid, fname, mod)
	mod2 := xaEmit(mod, leaRip(reg, lbl))
	return xaEmit(mod2, addRi(reg, 4))
}

// Load a tagged first-class closure pointer (tag 4) for a runtime builtin stub into a register.
func xaCgVarBuiltinInto(clbl any, reg any, mod any) any {
	mod2 := xaEmit(mod, leaRip(reg, clbl))
	return xaEmit(mod2, addRi(reg, 4))
}

// Compile a variable reference expression into rax and finish tail handling.
func xaCgVar(vname any, intail any, ctx any, mod any) any {
	__th_1 := mod
	__th_2 := xaClearMvIf2(intail, __th_1)
	__th_3 := xaCgVarInto(vname, 0, ctx, __th_2)
	__th_4 := xaFinishTail(intail, ctx, __th_3)
	return alCons(ctx, __th_4)
}

// Predicate for side-effect-free atomic expressions (literals, symbols, quotes, vector literals) evaluable without clobbering temporaries.
func xaAtomP(expr any) any {
	if (expr == nil) {
		return true
	} else if numberp(expr) {
		return true
	} else if stringp(expr) {
		return true
	} else if symbolp(expr) {
		return true
	} else if (pairp(expr) == nil) {
		return true
	} else {
		hd := alHead(expr)
		if (symbolp(hd) && alEqual(alStr(hd), "quote")) {
			return true
		} else if (symbolp(hd) && alEqual(alStr(hd), "__xa_vec_lit")) {
			return true
		} else {
			return nil
		}
	}
}

// Context-aware atomic predicate that excludes unboxed XMM f64 locals because reading them allocates a heap box.
func xaAtomInP(expr any, ctx any) any {
	if symbolp(expr) {
		loc := xaLexLookup(alStr(expr), xaFnctxXfcenv(ctx))
		if (((loc == nil) == nil) && alEqual(alHead(loc), 3)) {
			return nil
		} else {
			return true
		}
	} else {
		return xaAtomP(expr)
	}
}

// Check that every expression in a list is context-atomically evaluable without clobbering calls.
func xaAllAtomsInP(xs any, ctx any) any {
	if (xs == nil) {
		return true
	} else if (xaAtomInP(alHead(xs), ctx) == nil) {
		return nil
	} else {
		return xaAllAtomsInP(alTail(xs), ctx)
	}
}

// Emit code to load an atomic expression directly into a chosen register without touching stack spill slots.
func xaEmitAtomInto(expr any, reg any, ctx any, mod any) any {
	if (expr == nil) {
		return xaEmit(mod, movRi(reg, 7))
	} else if numberp(expr) {
		return xaCgIntInto(expr, reg, mod)
	} else if stringp(expr) {
		return xaCgStrInto(expr, reg, mod)
	} else if symbolp(expr) {
		return xaCgVarInto(alStr(expr), reg, ctx, mod)
	} else if (pairp(expr) == nil) {
		return xaEmit(mod, movRi(reg, 7))
	} else {
		hd := alHead(expr)
		if (symbolp(hd) && alEqual(alStr(hd), "__xa_vec_lit")) {
			return xaCgQuoteInto(expr, reg, mod)
		} else {
			return xaCgQuoteInto(nth(1, expr), reg, mod)
		}
	}
}

// Return the GPR id (non-rax) holding an immutable, unboxed lexical symbol in `ctx`, or `nil`.
func xaCgRegAtom(expr any, ctx any) any {
	if (symbolp(expr) == nil) {
		return nil
	} else {
		sname := alStr(expr)
		loc := xaLexLookup(sname, xaFnctxXfcenv(ctx))
		if (((loc == nil) == nil) &&
			alEqual(alHead(loc), 0) &&
			alEqual(nth(2, loc), 0) &&
			(!(alEqual(nth(1, loc), 0))) &&
			(xaAvlGet(sname, xaFnctxXfcboxed(ctx)) == nil) &&
			(xaAvlGet(sname, xaFnctxXfcmut(ctx)) == nil)) {
			return nth(1, loc)
		} else {
			return nil
		}
	}
}

// Check whether a register id is callee-saved (`rbx`=3, `r14`=14, `r15`=15).
func xaCgCalleeSavedP(r any) any {
	return (alEqual(r, 3) || alEqual(r, 14) || alEqual(r, 15))
}

// Test whether an atomic expression is pure and immutable across subexpression evaluation.
func xaCgAtomPureP(expr any, ctx any) any {
	if (expr == nil) {
		return true
	} else if numberp(expr) {
		return true
	} else if stringp(expr) {
		return true
	} else if symbolp(expr) {
		sname := alStr(expr)
		return ((xaAvlGet(sname, xaFnctxXfcmut(ctx)) == nil) && (xaAvlGet(sname, xaFnctxXfcboxed(ctx)) == nil))
	} else if (pairp(expr) && symbolp(alHead(expr)) && alEqual(alStr(alHead(expr)), "quote")) {
		return true
	} else {
		return nil
	}
}

// Evaluate a two-argument expression pair into rdi (7) and rsi (6), spilling the first only when both operands are non-atomic.
func xaCgPairArgs(e1 any, e2 any, ctx any, mod any) any {
	if alTruthy(xaAtomInP(e2, ctx)) {
		return xaCgPairArgsAtom(e1, e2, ctx, mod)
	} else if (alTruthy(xaAtomInP(e1, ctx)) && alTruthy(xaCgAtomPureP(e1, ctx))) {
		saved := xaFnctxXfcslot(ctx)
		r2 := xaCgExpr(e2, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r2)
		__th_1 := xaEmit(alTail(r2), movRr(6, 0))
		__th_2 := xaEmitAtomInto(e1, 7, ctx1, __th_1)
		return alCons(ctx1, __th_2)
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlot(ctx)
		s0 := alHead(sp)
		ctx1 := alTail(sp)
		r1 := xaCgExpr(e1, nil, ctx1, mod)
		ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1)
		m1 := xaEmit(alTail(r1), movMr(5, xaSlotOff(s0), 0))
		r2 := xaCgExpr(e2, nil, ctx2, m1)
		ctx3 := xaCtxRestoreCar(saved, r2)
		return alCons(ctx3, xaEmit(xaEmit(alTail(r2), movRr(6, 0)), movRm(7, 5, xaSlotOff(s0))))
	}
}

// Check whether any active lexical binding in `env` lives in an unboxed XMM register (`kind 3`).
func xaEnvHasXmmP(env any) any {
	if (env == nil) {
		return nil
	} else if alEqual(alHead(alTail(alHead(env))), 3) {
		return true
	} else {
		return xaEnvHasXmmP(alTail(env))
	}
}

// Match an `-O2` typed `(i64-vec-ref v i)` or `(at v i)` where `v` is proven `i64-vec` and `i` is a fixnum.
func xaO2TypedI64vecrefP(expr any, ctx any, mod any) any {
	return alAnd(
		xaCmodO2P(mod),
		func() any {
			return alAnd(
				pairp(expr),
				func() any {
					return alAnd(
						symbolp(alHead(expr)),
						func() any {
							return func() any {
								hn := alStr(alHead(expr))
								args := alTail(expr)
								return alAnd(
									(alEqual(hn, "i64-vec-ref") || alEqual(hn, "at")),
									func() any {
										return alAnd(
											alEqual(xaListLen(args), 2),
											func() any {
												return alAnd(
													xaUnshadowedBuiltinP(hn, ctx, mod),
													func() any {
														return alAnd(
															alEqual(xaExprType(alHead(args), ctx, mod), "i64-vec"),
															func() any {
																return xaExprFixnumP(nth(1, args), ctx, mod)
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
}

// Match an `-O2` typed `u8-vec-ref`/`i32-vec-ref` or `(at v i)` on `u8-vec`/`i32-vec` with a fixnum index.
func xaO2TypedPvecrefP(hn any, args any, argc any, ctx any, mod any) any {
	return alAnd(
		xaCmodO2P(mod),
		func() any {
			return alAnd(
				alEqual(argc, 2),
				func() any {
					return alAnd(
						alOr(
							(alEqual(hn, "u8-vec-ref") && alEqual(xaExprType(alHead(args), ctx, mod), "u8-vec")),
							func() any {
								return alOr(
									(alEqual(hn, "i32-vec-ref") && alEqual(xaExprType(alHead(args), ctx, mod), "i32-vec")),
									func() any {
										return alAnd(
											alEqual(hn, "at"),
											func() any {
												return func() any {
													vt := xaExprType(alHead(args), ctx, mod)
													return (alEqual(vt, "u8-vec") || alEqual(vt, "i32-vec"))
												}()
											},
										)
									},
								)
							},
						),
						func() any {
							return xaExprFixnumP(nth(1, args), ctx, mod)
						},
					)
				},
			)
		},
	)
}

// Tail-recursive worklist verifier proving an expression tree consists solely of atoms and pure inline `fx*` or zero-call typed-load ops.
func xaCgFxTreeLoop(wl any, steps any, ctx any, mod any) any {
	if (wl == nil) {
		return true
	} else if (steps <= 0) {
		return nil
	} else {
		expr := alHead(wl)
		rem := alTail(wl)
		if alTruthy(xaAtomInP(expr, ctx)) {
			return xaCgFxTreeLoop(rem, (steps - 1), ctx, mod)
		} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			args := alTail(expr)
			argc := xaListLen(args)
			if (xaUnshadowedBuiltinP(hn, ctx, mod) == nil) {
				return nil
			} else if (alEqual(argc, 1) && alEqual(hn, "fx-")) {
				a0 := alHead(args)
				if alTruthy(xaO2TypedI64vecrefP(a0, ctx, mod)) {
					return xaCgFxTreeLoop(
						alCons(alHead(alTail(a0)), alCons(nth(1, alTail(a0)), rem)),
						(steps - 1),
						ctx,
						mod,
					)
				} else {
					return xaCgFxTreeLoop(alCons(a0, rem), (steps - 1), ctx, mod)
				}
			} else if (alEqual(argc, 2) &&
				(alEqual(hn, "fx+") ||
					alEqual(hn, "fx-") ||
					alEqual(hn, "fx*") ||
					alEqual(hn, "fxand") ||
					alEqual(hn, "fxor") ||
					alEqual(hn, "fxxor") ||
					alEqual(hn, "fxshl") ||
					alEqual(hn, "fxshr"))) {
				a1 := alHead(args)
				a2 := nth(1, args)
				w1 := func() any { if alTruthy(xaO2TypedI64vecrefP(a2, ctx, mod)) { return alCons(alHead(alTail(a2)), alCons(nth(1, alTail(a2)), rem)) }; return alCons(a2, rem) }()
				w2 := func() any { if (alTruthy(xaAtomInP(a2, ctx)) && alTruthy(xaO2TypedI64vecrefP(a1, ctx, mod))) { return alCons(alHead(alTail(a1)), alCons(nth(1, alTail(a1)), w1)) }; return alCons(a1, w1) }()
				return xaCgFxTreeLoop(w2, (steps - 1), ctx, mod)
			} else if (alTruthy(xaCmodO2P(mod)) && alEqual(argc, 2) && alEqual(hn, "bytes-u32-at")) {
				return xaCgFxTreeLoop(alCons(alHead(args), alCons(nth(1, args), rem)), (steps - 1), ctx, mod)
			} else if alTruthy(xaO2TypedPvecrefP(hn, args, argc, ctx, mod)) {
				return xaCgFxTreeLoop(alCons(alHead(args), alCons(nth(1, args), rem)), (steps - 1), ctx, mod)
			} else {
				return nil
			}
		}
	}
}

// Test whether an expression is a bounded pure `fx*` tree (or direct typed `i64-vec` load) safe while holding a temporary in `r10`/`r9`/`r11`.
func xaCgFxTreeP(expr any, ctx any, mod any) any {
	if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else if alTruthy(xaO2TypedI64vecrefP(expr, ctx, mod)) {
		return xaCgFxTreeLoop([]any{alHead(alTail(expr)), nth(1, alTail(expr))}, 16, ctx, mod)
	} else {
		return xaCgFxTreeLoop([]any{expr}, 16, ctx, mod)
	}
}

// Pick the first unused temporary scratch register from `(r10, r9, r11)` not occupied in `env`.
func xaCgPickAluTreg(env any) any {
	if (xaEnvUsesRegP(env, 10) == nil) {
		return 10
	} else if (xaEnvUsesRegP(env, 9) == nil) {
		return 9
	} else if (xaEnvUsesRegP(env, 11) == nil) {
		return 11
	} else {
		return nil
	}
}

// Tail-recursive worklist verifier proving an expression compiles via atomic/linear `fx*` or zero-call typed-load ops without touching `r10`.
func xaCgR10FreeLoop(wl any, steps any, ctx any, mod any) any {
	if (wl == nil) {
		return true
	} else if (steps <= 0) {
		return nil
	} else {
		expr := alHead(wl)
		rem := alTail(wl)
		if alTruthy(xaAtomInP(expr, ctx)) {
			return xaCgR10FreeLoop(rem, (steps - 1), ctx, mod)
		} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			args := alTail(expr)
			argc := xaListLen(args)
			if (xaUnshadowedBuiltinP(hn, ctx, mod) == nil) {
				return nil
			} else if (alEqual(argc, 1) && alEqual(hn, "fx-")) {
				a0 := alHead(args)
				if alTruthy(xaO2TypedI64vecrefP(a0, ctx, mod)) {
					return xaCgR10FreeLoop(
						alCons(alHead(alTail(a0)), alCons(nth(1, alTail(a0)), rem)),
						(steps - 1),
						ctx,
						mod,
					)
				} else {
					return xaCgR10FreeLoop(alCons(a0, rem), (steps - 1), ctx, mod)
				}
			} else if (alEqual(argc, 2) &&
				(alEqual(hn, "fx+") ||
					alEqual(hn, "fx-") ||
					alEqual(hn, "fx*") ||
					alEqual(hn, "fxand") ||
					alEqual(hn, "fxor") ||
					alEqual(hn, "fxxor") ||
					alEqual(hn, "fxshl") ||
					alEqual(hn, "fxshr"))) {
				a1 := alHead(args)
				a2 := nth(1, args)
				if alTruthy(xaAtomInP(a2, ctx)) {
					if alTruthy(xaO2TypedI64vecrefP(a1, ctx, mod)) {
						return xaCgR10FreeLoop(
							alCons(alHead(alTail(a1)), alCons(nth(1, alTail(a1)), rem)),
							(steps - 1),
							ctx,
							mod,
						)
					} else {
						return xaCgR10FreeLoop(alCons(a1, rem), (steps - 1), ctx, mod)
					}
				} else if (alTruthy(xaAtomInP(a1, ctx)) && alTruthy(xaCgAtomPureP(a1, ctx))) {
					if alTruthy(xaO2TypedI64vecrefP(a2, ctx, mod)) {
						return xaCgR10FreeLoop(
							alCons(alHead(alTail(a2)), alCons(nth(1, alTail(a2)), rem)),
							(steps - 1),
							ctx,
							mod,
						)
					} else {
						return xaCgR10FreeLoop(alCons(a2, rem), (steps - 1), ctx, mod)
					}
				} else {
					return nil
				}
			} else if (alTruthy(xaCmodO2P(mod)) && alEqual(argc, 2) && alEqual(hn, "bytes-u32-at")) {
				return xaCgR10FreeLoop(alCons(alHead(args), alCons(nth(1, args), rem)), (steps - 1), ctx, mod)
			} else if alTruthy(xaO2TypedPvecrefP(hn, args, argc, ctx, mod)) {
				return xaCgR10FreeLoop(alCons(alHead(args), alCons(nth(1, args), rem)), (steps - 1), ctx, mod)
			} else {
				return nil
			}
		}
	}
}

// Test whether an expression compiles via linear `fx*` or zero-call typed-load ops without clobbering `r10`.
func xaCgR10FreeE2P(expr any, ctx any, mod any) any {
	if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else {
		return xaCgR10FreeLoop([]any{expr}, 8, ctx, mod)
	}
}

// Evaluate an expression into rax, using zero-call direct-trap fixnum loading for `-O2` typed `i64-vec` indexing.
func xaCgExprFx(expr any, ctx any, mod any) any {
	if alTruthy(xaO2TypedI64vecrefP(expr, ctx, mod)) {
		return xaCgInlineI64vecrefFxOver(alTail(expr), nil, ctx, mod)
	} else {
		return xaCgExpr(expr, nil, ctx, mod)
	}
}

// Evaluate a two-argument expression pair into rdi (7) and rsi (6) for fixnum-only ops, eliding BigInt boxing on terminal typed `i64-vec` loads.
func xaCgPairArgsFx(e1 any, e2 any, ctx any, mod any) any {
	if alTruthy(xaAtomInP(e2, ctx)) {
		if alTruthy(xaAtomInP(e1, ctx)) {
			__th_1 := mod
			__th_2 := xaEmitAtomInto(e1, 7, ctx, __th_1)
			__th_3 := xaEmitAtomInto(e2, 6, ctx, __th_2)
			return alCons(ctx, __th_3)
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExprFx(e1, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			__th_1 := xaEmit(alTail(r1), movRr(7, 0))
			__th_2 := xaEmitAtomInto(e2, 6, ctx1, __th_1)
			return alCons(ctx1, __th_2)
		}
	} else if (alTruthy(xaAtomInP(e1, ctx)) && alTruthy(xaCgAtomPureP(e1, ctx))) {
		saved := xaFnctxXfcslot(ctx)
		r2 := xaCgExprFx(e2, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r2)
		__th_1 := xaEmit(alTail(r2), movRr(6, 0))
		__th_2 := xaEmitAtomInto(e1, 7, ctx1, __th_1)
		return alCons(ctx1, __th_2)
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlot(ctx)
		s0 := alHead(sp)
		ctx1 := alTail(sp)
		r1 := xaCgExpr(e1, nil, ctx1, mod)
		ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1)
		m1 := xaEmit(alTail(r1), movMr(5, xaSlotOff(s0), 0))
		r2 := xaCgExprFx(e2, ctx2, m1)
		ctx3 := xaCtxRestoreCar(saved, r2)
		return alCons(ctx3, xaEmit(xaEmit(alTail(r2), movRr(6, 0)), movRm(7, 5, xaSlotOff(s0))))
	}
}

// Evaluate a two-argument pair into rax (0) and rsi (6) for binary fixnum ALU ops, eliding BigInt boxing on terminal typed `i64-vec` loads.
func xaCgPairArgsAluFx(e1 any, e2 any, ctx any, mod any) any {
	if alTruthy(xaAtomInP(e2, ctx)) {
		if alTruthy(xaAtomInP(e1, ctx)) {
			__th_1 := mod
			__th_2 := xaEmitAtomInto(e1, 0, ctx, __th_1)
			__th_3 := xaEmitAtomInto(e2, 6, ctx, __th_2)
			return alCons(ctx, __th_3)
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExprFx(e1, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaEmitAtomInto(e2, 6, ctx1, alTail(r1))
			return alCons(ctx1, m1)
		}
	} else if (alTruthy(xaAtomInP(e1, ctx)) && alTruthy(xaCgAtomPureP(e1, ctx))) {
		saved := xaFnctxXfcslot(ctx)
		r2 := xaCgExprFx(e2, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r2)
		__th_1 := xaEmit(alTail(r2), movRr(6, 0))
		__th_2 := xaEmitAtomInto(e1, 0, ctx1, __th_1)
		return alCons(ctx1, __th_2)
	} else if (alTruthy(xaCmodO2P(mod)) &&
		(xaFnctxXfcleaf(ctx) == nil) &&
		(xaEnvUsesRegP(xaFnctxXfcenv(ctx), 10) == nil) &&
		alTruthy(func() any { if alTruthy(xaO2TypedI64vecrefP(e2, ctx, mod)) { return xaCgR10FreeLoop([]any{alHead(alTail(e2)), nth(1, alTail(e2))}, 8, ctx, mod) }; return xaCgR10FreeE2P(e2, ctx, mod) }())) {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(e1, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), movRr(10, 0))
		r2 := xaCgExprFx(e2, ctx1, m1)
		ctx2 := xaCtxRestoreCar(saved, r2)
		return alCons(ctx2, xaEmit(xaEmit(alTail(r2), movRr(6, 0)), movRr(0, 10)))
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlot(ctx)
		s0 := alHead(sp)
		ctx1 := alTail(sp)
		r1 := xaCgExpr(e1, nil, ctx1, mod)
		ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1)
		m1 := xaEmit(alTail(r1), movMr(5, xaSlotOff(s0), 0))
		r2 := xaCgExprFx(e2, ctx2, m1)
		ctx3 := xaCtxRestoreCar(saved, r2)
		return alCons(ctx3, xaEmit(xaEmit(alTail(r2), movRr(6, 0)), movRm(0, 5, xaSlotOff(s0))))
	}
}

// Evaluate a two-argument pair directly into rax (0) and rsi (6) for binary ALU operations without mov-rr 0 7 trampolines.
func xaCgPairArgsAlu(e1 any, e2 any, ctx any, mod any) any {
	if alTruthy(xaAtomInP(e2, ctx)) {
		if alTruthy(xaAtomInP(e1, ctx)) {
			__th_1 := mod
			__th_2 := xaEmitAtomInto(e1, 0, ctx, __th_1)
			__th_3 := xaEmitAtomInto(e2, 6, ctx, __th_2)
			return alCons(ctx, __th_3)
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(e1, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaEmitAtomInto(e2, 6, ctx1, alTail(r1))
			return alCons(ctx1, m1)
		}
	} else if (alTruthy(xaAtomInP(e1, ctx)) && alTruthy(xaCgAtomPureP(e1, ctx))) {
		saved := xaFnctxXfcslot(ctx)
		r2 := xaCgExpr(e2, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r2)
		__th_1 := xaEmit(alTail(r2), movRr(6, 0))
		__th_2 := xaEmitAtomInto(e1, 0, ctx1, __th_1)
		return alCons(ctx1, __th_2)
	} else if (alTruthy(xaCmodO2P(mod)) &&
		(xaFnctxXfcleaf(ctx) == nil) &&
		(xaEnvUsesRegP(xaFnctxXfcenv(ctx), 10) == nil) &&
		alTruthy(xaCgR10FreeE2P(e2, ctx, mod))) {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(e1, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), movRr(10, 0))
		r2 := xaCgExpr(e2, nil, ctx1, m1)
		ctx2 := xaCtxRestoreCar(saved, r2)
		return alCons(ctx2, xaEmit(xaEmit(alTail(r2), movRr(6, 0)), movRr(0, 10)))
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlot(ctx)
		s0 := alHead(sp)
		ctx1 := alTail(sp)
		r1 := xaCgExpr(e1, nil, ctx1, mod)
		ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1)
		m1 := xaEmit(alTail(r1), movMr(5, xaSlotOff(s0), 0))
		r2 := xaCgExpr(e2, nil, ctx2, m1)
		ctx3 := xaCtxRestoreCar(saved, r2)
		return alCons(ctx3, xaEmit(xaEmit(alTail(r2), movRr(6, 0)), movRm(0, 5, xaSlotOff(s0))))
	}
}

// Fast path for evaluating a binary argument pair into rdi/rsi when the second operand is atomic.
func xaCgPairArgsAtom(e1 any, e2 any, ctx any, mod any) any {
	if alTruthy(xaAtomP(e1)) {
		return xaCgPairArgsBothatom(e1, e2, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(e1, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		__th_1 := xaEmit(alTail(r1), movRr(7, 0))
		__th_2 := xaEmitAtomInto(e2, 6, ctx1, __th_1)
		return alCons(ctx1, __th_2)
	}
}

// Fast path that loads two atomic operands directly into rdi and rsi without temporaries.
func xaCgPairArgsBothatom(e1 any, e2 any, ctx any, mod any) any {
	__th_1 := mod
	__th_2 := xaEmitAtomInto(e1, 7, ctx, __th_1)
	__th_3 := xaEmitAtomInto(e2, 6, ctx, __th_2)
	return alCons(ctx, __th_3)
}

// Read the current lexical `with-arena` nesting depth tracked in the fixnum/type environment.
func xaCgArenaDepth(ctx any) any {
	d := xaLexLookup("__xa_arena_depth", xaFnctxXfcfix(ctx))
	if numberp(d) {
		return d
	} else {
		return 0
	}
}

// Record or clear FBIP unique-ownership metadata (tagged with arena depth) for a newly bound variable.
func xaUqFixExtend(vn any, rhs any, adepth any, fix any) any {
	k := alCat("__u:", vn)
	if alTruthy(xaUqWrapP(rhs)) {
		return alCons(alCons(k, alCons(alHead(alTail(rhs)), adepth)), fix)
	} else if (xaLexLookup(k, fix) == nil) {
		return fix
	} else {
		return alCons(alCons(k, nil), fix)
	}
}

// Invalidate any outer FBIP unique-ownership entry when a variable name is shadowed.
func xaUqShadowFix1(vn any, fix any) any {
	k := alCat("__u:", vn)
	if (xaLexLookup(k, fix) == nil) {
		return fix
	} else {
		return alCons(alCons(k, nil), fix)
	}
}

// Invalidate outer FBIP unique-ownership entries for a list of newly bound parameter or pattern names.
func xaUqShadowFixVars(vars any, fix any) any {
	if (vars == nil) {
		return fix
	} else {
		return xaUqShadowFixVars(alTail(vars), xaUqShadowFix1(alStr(alHead(vars)), fix))
	}
}

// Return the FBIP container kind of a uniquely owned immutable local variable if it belongs to the current arena depth.
func xaCgUniqueBase(expr any, ctx any) any {
	if (symbolp(expr) == nil) {
		return nil
	} else {
		vn := alStr(expr)
		if ((!(xaAvlGet(vn, xaFnctxXfcmut(ctx)) == nil)) || (!(xaAvlGet(vn, xaFnctxXfcboxed(ctx)) == nil))) {
			return nil
		} else {
			ent := xaLexLookup(alCat("__u:", vn), xaFnctxXfcfix(ctx))
			if (pairp(ent) && alEqual(alTail(ent), xaCgArenaDepth(ctx))) {
				return alHead(ent)
			} else {
				return nil
			}
		}
	}
}

// Identify builtins that always allocate a fresh unique container (vec, map, or typed numeric vec) eligible for FBIP reuse.
func xaCgFreshProdBase(hn any, argc any) any {
	if alEqual(hn, "vec") {
		return "vec"
	} else if ((alEqual(hn, "make-map") || alEqual(hn, "map")) && alEqual(argc, 0)) {
		return "map"
	} else if ((alEqual(argc, 2) && alEqual(hn, "i64-vec-make")) ||
		(alEqual(argc, 1) && alEqual(hn, "i64-vec-from-list"))) {
		return "i64-vec"
	} else if ((alEqual(argc, 1) && alEqual(hn, "f64-vec-from-list")) ||
		(alEqual(argc, 2) &&
			(alEqual(hn, "f64-vec-add") || alEqual(hn, "f64-vec-mul") || alEqual(hn, "f64-vec-scale")))) {
		return "f64-vec"
	} else if ((alEqual(argc, 1) && alEqual(hn, "f32-vec-from-list")) ||
		(alEqual(argc, 2) &&
			(alEqual(hn, "f32-vec-make") || alEqual(hn, "f32-vec-add") || alEqual(hn, "f32-vec-scale")))) {
		return "f32-vec"
	} else if ((alEqual(argc, 1) && alEqual(hn, "i32-vec-from-list")) ||
		(alEqual(argc, 2) && (alEqual(hn, "i32-vec-make") || alEqual(hn, "i32-vec-add")))) {
		return "i32-vec"
	} else if ((alEqual(argc, 1) && alEqual(hn, "u8-vec-from-list")) ||
		(alEqual(argc, 2) && alEqual(hn, "u8-vec-make"))) {
		return "u8-vec"
	} else {
		return nil
	}
}

// Return the target container argument index for functional update builtins that preserve uniqueness along update chains.
func xaCgChainUpdIdx(hn any, argc any) any {
	if (alEqual(argc, 3) && alEqual(hn, "f64-vec-axpy")) {
		return 2
	} else if (alEqual(argc, 3) &&
		(alEqual(hn, "put") ||
			alEqual(hn, "vec-set") ||
			alEqual(hn, "i64-vec-set") ||
			alEqual(hn, "f64-vec-set") ||
			alEqual(hn, "f32-vec-set") ||
			alEqual(hn, "i32-vec-set") ||
			alEqual(hn, "u8-vec-set") ||
			alEqual(hn, "map-put"))) {
		return 0
	} else {
		return -1
	}
}

// Infer whether an expression yields a uniquely owned container (via local ownership, unique-returning callees, or fresh/chained ops).
func xaCgUniqueExprBase(expr any, ctx any, mod any) any {
	if symbolp(expr) {
		return xaCgUniqueBase(expr, ctx)
	} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		if alEqual(hn, "__xa_uniq") {
			if pairp(alTail(args)) {
				return xaCgUniqueExprBase(nth(1, args), ctx, mod)
			} else {
				return nil
			}
		} else if (!(xaLexLookup(hn, xaFnctxXfcenv(ctx)) == nil)) {
			return nil
		} else {
			uhit := xaUqUtblGet(hn, xaCmodUtbl(mod))
			if (!(uhit == nil)) {
				if ((alTail(uhit) == nil) || (alTail(alTail(uhit)) == nil)) {
					return nil
				} else {
					return alTail(alTail(uhit))
				}
			} else if alTruthy(xaSbHasP(hn, xaCmodXcmfuns(mod))) {
				return nil
			} else {
				argc := xaListLen(args)
				fp := xaCgFreshProdBase(hn, argc)
				if (!(fp == nil)) {
					return fp
				} else {
					ui := xaCgChainUpdIdx(hn, argc)
					if (ui >= 0) {
						return xaCgUniqueExprBase(nth(ui, args), ctx, mod)
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Map a uniquely owned container kind to its in-place FBIP runtime update entry point.
func xaCgFbipPutLbl(ubase any) any {
	if alEqual(ubase, "map") {
		return "rt_fbip_map_put"
	} else if alEqual(ubase, "i64-vec") {
		return "rt_fbip_i64_vec_set"
	} else if alEqual(ubase, "f64-vec") {
		return "rt_fbip_f64_vec_set"
	} else if alEqual(ubase, "f32-vec") {
		return "rt_fbip_f32_vec_set"
	} else if alEqual(ubase, "i32-vec") {
		return "rt_fbip_i32_vec_set"
	} else if alEqual(ubase, "u8-vec") {
		return "rt_fbip_u8_vec_set"
	} else if alEqual(ubase, "vec") {
		return "rt_fbip_vec_set"
	} else {
		return nil
	}
}

// Select an in-place FBIP runtime entry point for 3-argument vector/map update builtins when the target is provably unique.
func xaCgFbip3argLbl(hname any, args any, ctx any, mod any) any {
	if alEqual(hname, "f64-vec-axpy") {
		if (!(xaCgUniqueExprBase(nth(2, args), ctx, mod) == nil)) {
			return "rt_fbip_f64_vec_axpy"
		} else {
			return nil
		}
	} else if ((alEqual(hname, "vec-set") ||
			alEqual(hname, "i64-vec-set") ||
			alEqual(hname, "f64-vec-set") ||
			alEqual(hname, "f32-vec-set") ||
			alEqual(hname, "i32-vec-set") ||
			alEqual(hname, "u8-vec-set") ||
			alEqual(hname, "map-put")) &&
		(!(xaCgUniqueExprBase(alHead(args), ctx, mod) == nil))) {
		if alEqual(hname, "vec-set") {
			return "rt_fbip_vec_set"
		} else if alEqual(hname, "i64-vec-set") {
			return "rt_fbip_i64_vec_set"
		} else if alEqual(hname, "f64-vec-set") {
			return "rt_fbip_f64_vec_set"
		} else if alEqual(hname, "f32-vec-set") {
			return "rt_fbip_f32_vec_set"
		} else if alEqual(hname, "i32-vec-set") {
			return "rt_fbip_i32_vec_set"
		} else if alEqual(hname, "u8-vec-set") {
			return "rt_fbip_u8_vec_set"
		} else {
			return "rt_fbip_map_put"
		}
	} else {
		return nil
	}
}

// Return the final expression in a sequence of forms to inspect a `with-arena` body's result shape.
func xaArenaLastForm(forms any) any {
	if ((forms == nil) || (pairp(forms) == nil)) {
		return nil
	} else if (alTail(forms) == nil) {
		return alHead(forms)
	} else {
		return xaArenaLastForm(alTail(forms))
	}
}

// Join two multi-value exit classifications (`single`, `mv`, `dyn`) across control-flow branches.
func xaArenaMvJoin(cur any, prev any) any {
	if (prev == nil) {
		return cur
	} else if alEq(cur, prev) {
		return cur
	} else {
		return alSym("dyn")
	}
}

// Iteratively classify whether a `with-arena` body exits with a single value, multiple values, or dynamically unknown arity.
func xaArenaMvKindLoop(stk any, kind any) any {
	if alEq(kind, alSym("dyn")) {
		return alSym("dyn")
	} else if (stk == nil) {
		if (kind == nil) {
			return alSym("single")
		} else {
			return kind
		}
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) == nil) {
			return xaArenaMvKindLoop(rem, xaArenaMvJoin(alSym("single"), kind))
		} else if (symbolp(alHead(e)) == nil) {
			return alSym("dyn")
		} else {
			hn := alStr(alHead(e))
			eargs := alTail(e)
			if alEqual(hn, "values") {
				nv := xaListLen(eargs)
				return xaArenaMvKindLoop(
					rem,
					xaArenaMvJoin(
						func() any { if (nv >= 2) { return alSym("mv") }; return alSym("single") }(),
						kind,
					),
				)
			} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena")) {
				if (eargs == nil) {
					return xaArenaMvKindLoop(rem, xaArenaMvJoin(alSym("single"), kind))
				} else {
					return xaArenaMvKindLoop(alCons(xaArenaLastForm(eargs), rem), kind)
				}
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				body := func() any { if pairp(eargs) { return alTail(eargs) }; return nil }()
				if (body == nil) {
					return xaArenaMvKindLoop(rem, xaArenaMvJoin(alSym("single"), kind))
				} else {
					return xaArenaMvKindLoop(alCons(xaArenaLastForm(body), rem), kind)
				}
			} else if alEqual(hn, "mv-let") {
				body := func() any { if (pairp(eargs) && pairp(alTail(eargs))) { return alTail(alTail(eargs)) }; return nil }()
				if (body == nil) {
					return xaArenaMvKindLoop(rem, xaArenaMvJoin(alSym("single"), kind))
				} else {
					return xaArenaMvKindLoop(alCons(xaArenaLastForm(body), rem), kind)
				}
			} else if alEqual(hn, "__xa_uniq") {
				inner := func() any { if pairp(alTail(eargs)) { return nth(1, eargs) }; return nil }()
				return xaArenaMvKindLoop(alCons(inner, rem), kind)
			} else if alEqual(hn, "if") {
				thn := func() any { if pairp(alTail(eargs)) { return nth(1, eargs) }; return nil }()
				els := func() any { if pairp(alTail(alTail(eargs))) { return nth(2, eargs) }; return nil }()
				return xaArenaMvKindLoop(alCons(thn, alCons(els, rem)), kind)
			} else if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit") || alEqual(hn, "lambda")) {
				return xaArenaMvKindLoop(rem, xaArenaMvJoin(alSym("single"), kind))
			} else {
				return alSym("dyn")
			}
		}
	}
}

// Decide whether a `with-arena` block can use single-value exit, multi-value exit, or a runtime MV check.
func xaArenaExitKind(args any, intail any) any {
	if alEqual(intail, 3) {
		return alSym("mv")
	} else if (alEqual(intail, true) || alEqual(intail, 2)) {
		if (args == nil) {
			return alSym("single")
		} else {
			return xaArenaMvKindLoop([]any{xaArenaLastForm(args)}, nil)
		}
	} else {
		return alSym("single")
	}
}

// Compile `(with-arena ...)`: enter the arena, compile body at incremented depth, scrub dead roots, and evacuate results on exit.
func xaCgWithArena(args any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	savedfix := xaFnctxXfcfix(ctx)
	subt := xaCatchSubTail(intail)
	ekind := xaArenaExitKind(args, intail)
	m0 := xaClearMvIf2(subt, xaEmit(mod, call("rt_arena_enter")))
	actx := xaCtxWithFix(ctx, alCons(alCons("__xa_arena_depth", (xaCgArenaDepth(ctx) + 1)), savedfix))
	rb := xaCgSeq(args, subt, actx, m0)
	ctx1 := xaCtxWithFix(xaCtxRestoreCar(saved, rb), savedfix)
	m1 := xaEmit(alTail(rb), movRr(7, 0))
	m2 := xaCgArenaClearRegs(
		xaFnctxXfcfreeregs(ctx1),
		xaCgArenaClearSlots(
			xaFnctxXfcslot(ctx1),
			xaFnctxXfcmaxslot(alHead(rb)),
			xaEmit(m1, movRi(0, 7)),
		),
	)
	m3 := func() any {
		if alEq(ekind, alSym("mv")) {
			return xaEmit(m2, call("rt_arena_exit_mv"))
		} else if alEq(ekind, alSym("single")) {
			return xaEmit(m2, movRi(11, 0), movGsr(224, 11), call("rt_arena_exit"))
		} else {
			lsvp := xaCmodLabel(".Laesv_", m2)
			lsv := alHead(lsvp)
			ldnp := xaCmodLabel(".Laedn_", alTail(lsvp))
			ldn := alHead(ldnp)
			return xaEmit(
				alTail(ldnp),
				movRgs(11, 224),
				cmpRr(11, 4),
				jcc("ne", lsv),
				movRgs(11, 216),
				cmpRi(11, 1),
				jcc("le", lsv),
				call("rt_arena_exit_mv"),
				jmp(ldn),
				label(lsv),
				movRi(11, 0),
				movGsr(224, 11),
				call("rt_arena_exit"),
				label(ldn),
			)
		}
	}()
	return xaCgCatchFinish(intail, ctx1, m3)
}

// Zero dead frame slots with nil (7) before `rt_arena_exit` so stale pointers into the dying arena are not scanned by GC.
func xaCgArenaClearSlots(s any, mx any, mod any) any {
	if (s >= mx) {
		return mod
	} else {
		return xaCgArenaClearSlots((s + 1), mx, xaEmit(mod, movMr(5, xaSlotOff(s), 0)))
	}
}

// Scrub free callee-saved registers with nil (7) before `rt_arena_exit` to prevent stale arena references during evacuation.
func xaCgArenaClearRegs(regs any, mod any) any {
	if (regs == nil) {
		return mod
	} else {
		return xaCgArenaClearRegs(alTail(regs), xaEmit(mod, movRi(alHead(regs), 7)))
	}
}

// Main expression codegen dispatcher handling literals, variables, special forms, purity rejections, and function/builtin calls.
func xaCgExpr(expr any, intail any, ctx any, mod any) any {
	if (expr == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(xaClearMvIf2(intail, mod), movRi(0, 7))))
	} else if numberp(expr) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaCgInt(expr, xaClearMvIf2(intail, mod))))
	} else if stringp(expr) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaCgStr(expr, xaClearMvIf2(intail, mod))))
	} else if symbolp(expr) {
		return xaCgVar(alStr(expr), intail, ctx, mod)
	} else if (pairp(expr) == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(xaClearMvIf2(intail, mod), movRi(0, 7))))
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaCgIndirectCall(hd, args, intail, ctx, mod)
		} else {
			hname := alStr(hd)
			if alEqual(hname, "__xa_contract_fail") {
				return xaCgVariadicBuiltin("rt_b_error", args, intail, ctx, mod)
			} else if alEqual(hname, "__xa_contract_nonnegative") {
				return xaCgBuiltin(">=", xaBuiltinInfo(">="), args, intail, ctx, mod)
			} else if alEqual(hname, "quote") {
				return xaCgQuote(alHead(args), intail, ctx, mod)
			} else if alEqual(hname, "__xa_vec_lit") {
				return xaCgQuote(expr, intail, ctx, mod)
			} else if alEqual(hname, "__xa_raw_f64_struct") {
				return xaCgRawF64Struct(args, intail, ctx, mod)
			} else if alEqual(hname, "__xa_raw_f64_ref") {
				return xaCgRawF64Ref(args, intail, ctx, mod)
			} else if alEqual(hname, "__xa_raw_i64_struct") {
				return xaCgRawI64Struct(args, intail, ctx, mod)
			} else if alEqual(hname, "__xa_raw_i64_ref") {
				return xaCgRawI64Ref(args, intail, ctx, mod)
			} else if alEqual(hname, "__xa_plain_vec_p") {
				return xaCgPlainVecP(args, intail, ctx, mod)
			} else if alEqual(hname, "__xa_raw_f64_struct_p") {
				return xaCgRawStructP(120, args, intail, ctx, mod)
			} else if alEqual(hname, "__xa_raw_i64_struct_p") {
				return xaCgRawStructP(152, args, intail, ctx, mod)
			} else if alEqual(hname, "if") {
				return xaCgIf(args, intail, ctx, mod)
			} else if alEqual(hname, "let") {
				return xaCgLet(args, intail, ctx, mod)
			} else if alEqual(hname, "let*") {
				return xaCgLetstar(args, intail, ctx, mod)
			} else if alEqual(hname, "values") {
				return xaCgValues(args, intail, ctx, mod)
			} else if alEqual(hname, "mv-let") {
				return xaCgMvlet(args, intail, ctx, mod)
			} else if alEqual(hname, "case") {
				return xaCgCase(args, intail, ctx, mod)
			} else if alEqual(hname, "progn") {
				return xaCgSeq(args, intail, ctx, mod)
			} else if alEqual(hname, "with-arena") {
				return xaCgWithArena(args, intail, ctx, mod)
			} else if alEqual(hname, "__xa_uniq") {
				return xaCgExpr(
					func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }(),
					intail,
					ctx,
					mod,
				)
			} else if alEqual(hname, "and") {
				return xaCgAnd(args, intail, ctx, mod)
			} else if alEqual(hname, "or") {
				return xaCgOr(args, intail, ctx, mod)
			} else if alEqual(hname, "cond") {
				return xaCgCond(args, intail, ctx, mod)
			} else if alEqual(hname, "__xa_setq") {
				return xaCgSetq(args, intail, ctx, mod)
			} else if alEqual(hname, "__xa_while") {
				return xaCgWhile(args, intail, ctx, mod)
			} else if alEqual(hname, "setq") {
				panic("Pure error: Alien is strictly pure; setq is not supported")
			} else if alEqual(hname, "while") {
				panic("Pure error: Alien is strictly pure; while is not supported")
			} else if alEqual(hname, "catch-return") {
				return xaCgCatch(args, intail, ctx, mod)
			} else if alEqual(hname, "return-val") {
				return xaCgReturnval(args, ctx, mod)
			} else if alEqual(hname, "lambda") {
				return xaCgLambda(args, intail, ctx, mod)
			} else if alEqual(hname, "defvar") {
				panic("Pure error: Alien is strictly pure; defvar is not supported")
			} else {
				return xaCgCall(hname, args, intail, ctx, mod)
			}
		}
	}
}

// Compile an implicit `progn` sequence, discarding intermediate values and forwarding tail mode only to the last form.
func xaCgSeq(forms any, intail any, ctx any, mod any) any {
	if (forms == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0, 7))))
	} else if (alTail(forms) == nil) {
		return xaCgExpr(alHead(forms), intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(alHead(forms), nil, ctx, mod)
		ctx2 := xaCtxRestoreCar(saved, r1)
		return xaCgSeq(alTail(forms), intail, ctx2, alTail(r1))
	}
}

// Entry point for compiling `(if test then [else])`, supplying `nil` when the else branch is omitted.
func xaCgIf(args any, intail any, ctx any, mod any) any {
	tst := alHead(args)
	thn := nth(1, args)
	haselse := ((alTail(alTail(args)) == nil) == nil)
	if alTruthy(haselse) {
		return xaCgIfFull(tst, thn, nth(2, args), intail, ctx, mod)
	} else {
		return xaCgIfFull(tst, thn, nil, intail, ctx, mod)
	}
}

// Dispatch `(if ...)` to branchless CMOV selection when both arms are atomic, or to full conditional branching otherwise.
func xaCgIfFull(tst any, thn any, els any, intail any, ctx any, mod any) any {
	if (alTruthy(xaAtomInP(thn, ctx)) && alTruthy(xaAtomInP(els, ctx))) {
		return xaCgIfAtomTry(tst, thn, els, intail, ctx, mod)
	} else {
		return xaCgIfBranch(tst, thn, els, intail, ctx, mod)
	}
}

// Return a copy of the function context with an updated flow-sensitive type/BCE fact table.
func xaCtxWithFix(ctx any, fix any) any {
	return xaFnctxUpd(ctx, _fix, fix)
}

// Map a single-argument type-predicate builtin name to the narrowed runtime type tag it proves on the true branch.
func xaNarrowPredType(hn any) any {
	if alEqual(hn, "pairp") {
		return "pair"
	} else if alEqual(hn, "vecp") {
		return "vec"
	} else if alEqual(hn, "stringp") {
		return "str"
	} else if alEqual(hn, "mapp") {
		return "map"
	} else if alEqual(hn, "slicep") {
		return "slice"
	} else if alEqual(hn, "i64-vecp") {
		return "i64-vec"
	} else if alEqual(hn, "f32-vecp") {
		return "f32-vec"
	} else if alEqual(hn, "i32-vecp") {
		return "i32-vec"
	} else if alEqual(hn, "u8-vecp") {
		return "u8-vec"
	} else if alEqual(hn, "f64p") {
		return "f64"
	} else if alEqual(hn, "f64-vecp") {
		return "f64-vec"
	} else if alEqual(hn, "symbolp") {
		return "sym"
	} else {
		return nil
	}
}

// Build a shadowing-safe identity stamp `(loc shadow-depth)` for an immutable local variable used in bounds-check elimination.
func xaBceVarStamp(vname any, ctx any) any {
	loc := xaLexLookup(vname, xaFnctxXfcenv(ctx))
	if ((loc == nil) ||
		(!(xaAvlGet(vname, xaFnctxXfcmut(ctx)) == nil)) ||
		(!(xaAvlGet(vname, xaFnctxXfcboxed(ctx)) == nil))) {
		return nil
	} else {
		return []any{loc, xaEnvCountName(vname, xaFnctxXfcenv(ctx), 0)}
	}
}

// Verify that a recorded BCE variable stamp still refers to the exact same unshadowed lexical binding.
func xaBceStampOkP(vname any, stamp any, ctx any) any {
	if (stamp == nil) {
		return nil
	} else {
		cur := xaBceVarStamp(vname, ctx)
		return alAnd(
			(!(cur == nil)),
			func() any {
				return alAnd(
					xaLocEqP(alHead(cur), alHead(stamp)),
					func() any {
						return alEqual(nth(1, cur), nth(1, stamp))
					},
				)
			},
		)
	}
}

// Recognize length-query builtins (`len`, `vec-len`, `string-length`, typed-vec/slice len) usable in BCE facts.
func xaBceLenBuiltinP(hn any) any {
	return (alEqual(hn, "len") ||
		alEqual(hn, "string-length") ||
		alEqual(hn, "vec-len") ||
		alEqual(hn, "i64-vec-len") ||
		alEqual(hn, "f64-vec-len") ||
		alEqual(hn, "f32-vec-len") ||
		alEqual(hn, "i32-vec-len") ||
		alEqual(hn, "u8-vec-len") ||
		alEqual(hn, "slice-len"))
}

// Extract the target container variable name from an unshadowed unary length call `(len v)` for BCE tracking.
func xaBceLenArg(expr any, ctx any, mod any) any {
	if (pairp(expr) && symbolp(alHead(expr)) && pairp(alTail(expr)) && (alTail(alTail(expr)) == nil)) {
		hn := alStr(alHead(expr))
		if (alTruthy(xaBceLenBuiltinP(hn)) &&
			alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod)) &&
			symbolp(nth(1, expr))) {
			return alStr(nth(1, expr))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Record a flow-sensitive BCE fact proving a local variable is a non-negative integer (`>= 0`).
func xaBceAddGe0(vname any, fix any, ctx any) any {
	st := xaBceVarStamp(vname, ctx)
	if (st == nil) {
		return fix
	} else {
		return alCons(alCons(alCons(alSym("bce_ge0"), vname), st), fix)
	}
}

// Record a BCE fact proving index variable `i < (len v)` for a stamped pair of immutable locals.
func xaBceAddLtlen(iname any, vname any, fix any, ctx any) any {
	ist := xaBceVarStamp(iname, ctx)
	vst := xaBceVarStamp(vname, ctx)
	if ((ist == nil) || (vst == nil)) {
		return fix
	} else {
		return alCons(alCons(alCons(alSym("bce_ltlen"), alCons(iname, vname)), alCons(ist, vst)), fix)
	}
}

// Record a relational BCE fact proving `i < n` between two stamped immutable locals.
func xaBceAddLtvar(iname any, nname any, fix any, ctx any) any {
	ist := xaBceVarStamp(iname, ctx)
	nst := xaBceVarStamp(nname, ctx)
	if ((ist == nil) || (nst == nil)) {
		return fix
	} else {
		return alCons(alCons(alCons(alSym("bce_ltvar"), alCons(iname, nname)), alCons(ist, nst)), fix)
	}
}

// Compare two BCE variable stamps for identical lexical location and shadowing depth.
func xaBceStampEqP(s1 any, s2 any) any {
	return alAnd(
		(!(s1 == nil)),
		func() any {
			return alAnd(
				(!(s2 == nil)),
				func() any {
					return alAnd(xaLocEqP(alHead(s1), alHead(s2)), func() any { return alEqual(nth(1, s1), nth(1, s2)) })
				},
			)
		},
	)
}

// Record a constant lower bound on a container's length (`len v >= k`), keeping the strongest known bound.
func xaBceAddMinlen(vname any, k any, fix any, ctx any) any {
	if ((numberp(k) == nil) || (k < 1) || (k > 1000000)) {
		return fix
	} else {
		vst := xaBceVarStamp(vname, ctx)
		if (vst == nil) {
			return fix
		} else {
			key := alCons(alSym("bce_minlen"), vname)
			old := xaLexLookup(key, fix)
			nk := func() any { if ((!(old == nil)) && alTruthy(xaBceStampOkP(vname, alHead(old), ctx)) && (alTail(old) > k)) { return alTail(old) }; return k }()
			return alCons(alCons(key, alCons(vst, nk)), fix)
		}
	}
}

// Propagate a constant lower bound on variable `n` to all containers known to satisfy `n <= len v`.
func xaBceMinlenForNLoop(nname any, k any, scan any, fix any, ctx any) any {
	if (scan == nil) {
		return fix
	} else {
		ent := alHead(scan)
		ek := alHead(ent)
		if (pairp(ek) &&
			(alEq(alHead(ek), alSym("bce_leneq")) || alEq(alHead(ek), alSym("bce_lelen"))) &&
			alEqual(alTail(ek), nname)) {
			val := alTail(ent)
			vn := nth(1, val)
			nf := func() any {
				if (alTruthy(xaBceStampOkP(nname, nth(0, val), ctx)) &&
					alTruthy(xaBceStampOkP(vn, nth(2, val), ctx))) {
					return xaBceAddMinlen(vn, k, fix, ctx)
				} else {
					return fix
				}
			}()
			return xaBceMinlenForNLoop(nname, k, alTail(scan), nf, ctx)
		} else {
			return xaBceMinlenForNLoop(nname, k, alTail(scan), fix, ctx)
		}
	}
}

// Record `n >= k` for a stamped variable and propagate resulting minimum-length facts to linked containers.
func xaBceAddGeconst(nname any, k any, fix any, ctx any) any {
	if ((numberp(k) == nil) || (k < 1) || (k > 1000000)) {
		return fix
	} else {
		nst := xaBceVarStamp(nname, ctx)
		if (nst == nil) {
			return fix
		} else {
			key := alCons(alSym("bce_geconst"), nname)
			old := xaLexLookup(key, fix)
			nk := func() any { if ((!(old == nil)) && alTruthy(xaBceStampOkP(nname, alHead(old), ctx)) && (alTail(old) > k)) { return alTail(old) }; return k }()
			f1 := alCons(alCons(key, alCons(nst, nk)), fix)
			return xaBceMinlenForNLoop(nname, nk, f1, f1, ctx)
		}
	}
}

// Apply any existing `n >= k` fact to derive a minimum-length bound when linking `n` to a container's length.
func xaBceApplyNGeconst(nname any, nst any, vname any, fix any, ctx any) any {
	gc := xaLexLookup(alCons(alSym("bce_geconst"), nname), fix)
	if ((!(gc == nil)) && alTruthy(xaBceStampEqP(alHead(gc), nst))) {
		return xaBceAddMinlen(vname, alTail(gc), fix, ctx)
	} else {
		return fix
	}
}

// Record a `bce_leneq` or `bce_lelen` link relating a variable to a container's length and propagate constant bounds.
func xaBceAddLePair(tag any, nname any, vname any, nst any, fix any, ctx any) any {
	vst := xaBceVarStamp(vname, ctx)
	if ((nst == nil) || (vst == nil)) {
		return fix
	} else {
		f1 := alCons(alCons(alCons(tag, nname), []any{nst, vname, vst}), fix)
		return xaBceApplyNGeconst(nname, nst, vname, f1, ctx)
	}
}

// Record that a local variable equals `(len v)` for BCE bound propagation.
func xaBceAddLeneq(nname any, vname any, nst any, fix any, ctx any) any {
	return xaBceAddLePair(alSym("bce_leneq"), nname, vname, nst, fix, ctx)
}

// Record that a local variable is bounded above by `(len v)` for BCE bound propagation.
func xaBceAddLelen(nname any, vname any, nst any, fix any, ctx any) any {
	return xaBceAddLePair(alSym("bce_lelen"), nname, vname, nst, fix, ctx)
}

// Record a constant upper bound `i < k` for a stamped local variable to prove fixnum range safety.
func xaBceAddLtconst(iname any, k any, fix any, ctx any) any {
	if ((numberp(k) == nil) || (k < 1) || (k > 1000000)) {
		return fix
	} else {
		ist := xaBceVarStamp(iname, ctx)
		if (ist == nil) {
			return fix
		} else {
			return alCons(alCons(alCons(alSym("bce_ltconst"), iname), alCons(ist, k)), fix)
		}
	}
}

// Transitively copy `src <= len v` facts to `dst` when a branch proves `dst <= src`.
func xaBceCopyLelenLoop(dst any, dstst any, src any, scan any, fix any, ctx any) any {
	if (scan == nil) {
		return fix
	} else {
		ent := alHead(scan)
		ek := alHead(ent)
		if (pairp(ek) &&
			(alEq(alHead(ek), alSym("bce_leneq")) || alEq(alHead(ek), alSym("bce_lelen"))) &&
			alEqual(alTail(ek), src)) {
			val := alTail(ent)
			vn := nth(1, val)
			nf := func() any {
				if (alTruthy(xaBceStampOkP(src, nth(0, val), ctx)) &&
					alTruthy(xaBceStampOkP(vn, nth(2, val), ctx))) {
					return xaBceAddLelen(dst, vn, dstst, fix, ctx)
				} else {
					return fix
				}
			}()
			return xaBceCopyLelenLoop(dst, dstst, src, alTail(scan), nf, ctx)
		} else {
			return xaBceCopyLelenLoop(dst, dstst, src, alTail(scan), fix, ctx)
		}
	}
}

// Match an index-plus-small-offset expression `(+ i k)` or `(fx+ i k)` (`1 <= k <= 16`) for offset-BCE proofs.
func xaBceOffPlusK(expr any, ctx any, mod any) any {
	if (pairp(expr) && symbolp(alHead(expr)) && alEqual(xaListLen(alTail(expr)), 2)) {
		hn := alStr(alHead(expr))
		if ((alEqual(hn, "fx+") || alEqual(hn, "+")) && alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod))) {
			a0 := nth(1, expr)
			a1 := nth(2, expr)
			isfx := alEqual(hn, "fx+")
			if (symbolp(a0) && numberp(a1) && (a1 >= 1) && (a1 <= 16)) {
				return []any{isfx, alStr(a0), a1}
			} else if (numberp(a0) && (a0 >= 1) && (a0 <= 16) && symbolp(a1)) {
				return []any{isfx, alStr(a1), a0}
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

// Record an offset BCE fact proving `i + k < len v` for loop unrolling and adjacent-element accesses.
func xaBceAddOffltlen(iname any, vname any, k any, isfx any, fix any, ctx any) any {
	ist := xaBceVarStamp(iname, ctx)
	vst := xaBceVarStamp(vname, ctx)
	if ((ist == nil) || (vst == nil)) {
		return fix
	} else {
		return alCons(alCons(alCons(alSym("bce_offltlen"), []any{iname, vname, k}), []any{ist, vst, isfx}), fix)
	}
}

// Record a relational offset BCE fact proving `i + k < n`.
func xaBceAddOffltvar(iname any, nname any, k any, isfx any, fix any, ctx any) any {
	ist := xaBceVarStamp(iname, ctx)
	nst := xaBceVarStamp(nname, ctx)
	if ((ist == nil) || (nst == nil)) {
		return fix
	} else {
		return alCons(alCons(alCons(alSym("bce_offltvar"), []any{iname, nname, k}), []any{ist, nst, isfx}), fix)
	}
}

// Match `(- (len v) k)` or `(- n k)` on the RHS of a comparison so `<` / `<=` still proves in-bounds access.
func xaBceRhsLenMinusK(expr any, fix any, ctx any, mod any) any {
	if (pairp(expr) && symbolp(alHead(expr)) && alEqual(xaListLen(alTail(expr)), 2)) {
		hn := alStr(alHead(expr))
		if ((alEqual(hn, "fx-") || alEqual(hn, "-")) && alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod))) {
			a0 := nth(1, expr)
			k := nth(2, expr)
			if (numberp(k) && (k >= 1) && (k <= 1000000)) {
				lv := xaBceLenArg(a0, ctx, mod)
				if (!(lv == nil)) {
					return alCons(alSym("len"), lv)
				} else if (symbolp(a0) && alTruthy(xaBceGe0P(alStr(a0), fix, ctx))) {
					return alCons(alSym("var"), alStr(a0))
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

// Normalize a comparison builtin and branch polarity (true/false) into a canonical relational operator (`lt`/`le`/`gt`/`ge`/`eq`).
func xaBceCmpOp(hn any, wt any) any {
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

// Harvest BCE facts (`>= 0`, `< len`, `< var`, `< const`, `i+k < len`, minlen) from a strict `<` condition.
func xaBceApplyLt(e1 any, e2 any, fix any, ctx any, mod any) any {
	if (numberp(e1) && alTruthy(xaFixnumFits(e1))) {
		if ((e1 >= -1) && symbolp(e2)) {
			f1 := xaBceAddGe0(alStr(e2), fix, ctx)
			if ((e1 >= 0) && (e1 < 1000000)) {
				return xaBceAddGeconst(alStr(e2), (e1 + 1), f1, ctx)
			} else {
				return f1
			}
		} else {
			lv := func() any { if (e1 >= 0) { return xaBceLenArg(e2, ctx, mod) }; return nil }()
			if (lv == nil) {
				return fix
			} else {
				return xaBceAddMinlen(lv, (e1 + 1), fix, ctx)
			}
		}
	} else if symbolp(e1) {
		inm := alStr(e1)
		lv := xaBceLenArg(e2, ctx, mod)
		if (!(lv == nil)) {
			ist := xaBceVarStamp(inm, ctx)
			return xaBceAddLelen(inm, lv, ist, xaBceAddLtlen(inm, lv, fix, ctx), ctx)
		} else if symbolp(e2) {
			return xaBceAddLtvar(inm, alStr(e2), fix, ctx)
		} else if (numberp(e2) && (e2 >= 1) && (e2 <= 1000000)) {
			return xaBceAddLtconst(inm, e2, fix, ctx)
		} else {
			mk := xaBceRhsLenMinusK(e2, fix, ctx, mod)
			if (mk == nil) {
				return fix
			} else if alEq(alHead(mk), alSym("len")) {
				ist := xaBceVarStamp(inm, ctx)
				return xaBceAddLelen(inm, alTail(mk), ist, xaBceAddLtlen(inm, alTail(mk), fix, ctx), ctx)
			} else {
				return xaBceAddLtvar(inm, alTail(mk), fix, ctx)
			}
		}
	} else {
		okp := xaBceOffPlusK(e1, ctx, mod)
		if (okp == nil) {
			return fix
		} else {
			isfx := nth(0, okp)
			inm := nth(1, okp)
			k := nth(2, okp)
			lv := xaBceLenArg(e2, ctx, mod)
			if (!(lv == nil)) {
				return xaBceAddOffltlen(inm, lv, k, isfx, fix, ctx)
			} else if symbolp(e2) {
				return xaBceAddOffltvar(inm, alStr(e2), k, isfx, fix, ctx)
			} else {
				return fix
			}
		}
	}
}

// Harvest BCE facts (`>= 0`, `<= len`, transitive `<=`, minlen, `< const`) from a non-strict `<=` condition.
func xaBceApplyLe(e1 any, e2 any, fix any, ctx any, mod any) any {
	if (numberp(e1) && alTruthy(xaFixnumFits(e1))) {
		if ((e1 >= 0) && symbolp(e2)) {
			f1 := xaBceAddGe0(alStr(e2), fix, ctx)
			if ((e1 >= 1) && (e1 <= 1000000)) {
				return xaBceAddGeconst(alStr(e2), e1, f1, ctx)
			} else {
				return f1
			}
		} else {
			lv := func() any { if (e1 >= 1) { return xaBceLenArg(e2, ctx, mod) }; return nil }()
			if (lv == nil) {
				return fix
			} else {
				return xaBceAddMinlen(lv, e1, fix, ctx)
			}
		}
	} else if symbolp(e1) {
		inm := alStr(e1)
		lv := xaBceLenArg(e2, ctx, mod)
		if (!(lv == nil)) {
			return xaBceAddLelen(inm, lv, xaBceVarStamp(inm, ctx), fix, ctx)
		} else if symbolp(e2) {
			return xaBceCopyLelenLoop(inm, xaBceVarStamp(inm, ctx), alStr(e2), fix, fix, ctx)
		} else if (numberp(e2) && (e2 >= 0) && (e2 < 1000000)) {
			return xaBceAddLtconst(inm, (e2 + 1), fix, ctx)
		} else {
			mk := xaBceRhsLenMinusK(e2, fix, ctx, mod)
			if (mk == nil) {
				return fix
			} else if alEq(alHead(mk), alSym("len")) {
				ist := xaBceVarStamp(inm, ctx)
				return xaBceAddLelen(inm, alTail(mk), ist, xaBceAddLtlen(inm, alTail(mk), fix, ctx), ctx)
			} else {
				return xaBceAddLtvar(inm, alTail(mk), fix, ctx)
			}
		}
	} else {
		return fix
	}
}

// Harvest non-negativity, constant lower bounds, and `n == len v` facts from an equality guard.
func xaBceApplyEq(e1 any, e2 any, fix any, ctx any, mod any) any {
	if (symbolp(e1) && numberp(e2) && (e2 >= 0) && alTruthy(xaFixnumFits(e2))) {
		f1 := xaBceAddGe0(alStr(e1), fix, ctx)
		if ((e2 >= 1) && (e2 <= 1000000)) {
			return xaBceAddGeconst(alStr(e1), e2, f1, ctx)
		} else {
			return f1
		}
	} else if (symbolp(e2) && numberp(e1) && (e1 >= 0) && alTruthy(xaFixnumFits(e1))) {
		f1 := xaBceAddGe0(alStr(e2), fix, ctx)
		if ((e1 >= 1) && (e1 <= 1000000)) {
			return xaBceAddGeconst(alStr(e2), e1, f1, ctx)
		} else {
			return f1
		}
	} else {
		lv2 := func() any { if symbolp(e1) { return xaBceLenArg(e2, ctx, mod) }; return nil }()
		if (!(lv2 == nil)) {
			nst := xaBceVarStamp(alStr(e1), ctx)
			return xaBceAddLeneq(alStr(e1), lv2, nst, xaBceAddGe0(alStr(e1), fix, ctx), ctx)
		} else {
			lv1 := func() any { if symbolp(e2) { return xaBceLenArg(e1, ctx, mod) }; return nil }()
			if (!(lv1 == nil)) {
				nst := xaBceVarStamp(alStr(e2), ctx)
				return xaBceAddLeneq(alStr(e2), lv1, nst, xaBceAddGe0(alStr(e2), fix, ctx), ctx)
			} else {
				return fix
			}
		}
	}
}

// Extract BCE bounds facts from an unshadowed binary comparison predicate under the given branch polarity.
func xaBceApplyCmp(hn any, args any, wt any, fix any, ctx any, mod any) any {
	if ((!(alEqual(xaListLen(args), 2))) || (xaUnshadowedBuiltinP(hn, ctx, mod) == nil)) {
		return fix
	} else {
		cop := xaBceCmpOp(hn, wt)
		if (cop == nil) {
			return fix
		} else {
			e1 := alHead(args)
			e2 := nth(1, args)
			if alEq(cop, alSym("lt")) {
				return xaBceApplyLt(e1, e2, fix, ctx, mod)
			} else if alEq(cop, alSym("gt")) {
				return xaBceApplyLt(e2, e1, fix, ctx, mod)
			} else if alEq(cop, alSym("le")) {
				return xaBceApplyLe(e1, e2, fix, ctx, mod)
			} else if alEq(cop, alSym("ge")) {
				return xaBceApplyLe(e2, e1, fix, ctx, mod)
			} else {
				return xaBceApplyEq(e1, e2, fix, ctx, mod)
			}
		}
	}
}

// Push a list of sub-conditions with a shared truth polarity onto the flow-narrowing worklist.
func xaBcePushList[A any, B any](xs []A, wt B, wl XaCompExprPairList[A, B]) XaCompExprPairList[A, B] {
	if (xs == nil) {
		return wl
	} else {
		return xaBcePushList(alTail(xs), wt, alCons(alCons(alHead(xs), wt), wl))
	}
}

// Record a flow-sensitive fact proving an immutable unboxed local variable is non-nil (`!= 7`).
func xaBceAddNonnil(vname any, fix any, ctx any) any {
	st := xaBceVarStamp(vname, ctx)
	if (st == nil) {
		return fix
	} else {
		return alCons(alCons(alCons(alSym("bce_nonnil"), vname), st), fix)
	}
}

// Check whether an expression is a stamped local variable currently proven non-nil (`!= 7`).
func xaBceNonnilP(expr any, ctx any) any {
	fix := xaFnctxXfcfix(ctx)
	if ((symbolp(expr) == nil) || (fix == nil)) {
		return nil
	} else {
		vn := alStr(expr)
		st := xaLexLookup(alCons(alSym("bce_nonnil"), vn), fix)
		return alAnd((!(st == nil)), func() any { return xaBceStampOkP(vn, st, ctx) })
	}
}

// Record a flow-sensitive fact proving an immutable unboxed local variable is a boxed vector (tag 5, subtag 104).
func xaBceAddBvec(vname any, fix any, ctx any) any {
	st := xaBceVarStamp(vname, ctx)
	if (st == nil) {
		return fix
	} else {
		return alCons(alCons(alCons(alSym("bce_bvec"), vname), st), fix)
	}
}

// Check whether an expression is a stamped local variable proven to be a boxed vector (subtag 104) under `-O2`.
func xaBceBvecP(expr any, ctx any, mod any) any {
	if ((xaCmodO2P(mod) == nil) || (symbolp(expr) == nil)) {
		return nil
	} else {
		fix := xaFnctxXfcfix(ctx)
		if (fix == nil) {
			return nil
		} else {
			vn := alStr(expr)
			st := xaLexLookup(alCons(alSym("bce_bvec"), vn), fix)
			return alAnd((!(st == nil)), func() any { return xaBceStampOkP(vn, st, ctx) })
		}
	}
}

// Check whether a builtin name is an unshadowed unary car/cdr accessor whose success on a non-nil value proves `pair`.
func xaNarrowCarcdrP(hn any) any {
	return (alEqual(hn, "car") ||
		alEqual(hn, "cdr") ||
		alEqual(hn, "caar") ||
		alEqual(hn, "cadr") ||
		alEqual(hn, "cdar") ||
		alEqual(hn, "cddr"))
}

// Check whether a builtin name is a unary predicate/accessor whose argument evaluates unconditionally.
func xaNarrowUncondUnaryP(hn any) any {
	return (alEqual(hn, "not") ||
		alEqual(hn, "null") ||
		alEqual(hn, "pairp") ||
		alEqual(hn, "symbolp") ||
		alEqual(hn, "numberp") ||
		alEqual(hn, "stringp") ||
		alEqual(hn, "vecp") ||
		alEqual(hn, "mapp"))
}

// Check whether a builtin name is a binary comparison/arithmetic op whose both operands evaluate unconditionally.
func xaNarrowUncondBinP(hn any) any {
	return (alEqual(hn, "eq") ||
		alEqual(hn, "equal") ||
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
		alEqual(hn, "+") ||
		alEqual(hn, "-") ||
		alEqual(hn, "*") ||
		alEqual(hn, "fx+") ||
		alEqual(hn, "fx-") ||
		alEqual(hn, "fx*"))
}

// Tail-recursively narrow non-nil locals to `pair` when a test unconditionally evaluates `(car/cdr v)` before branching.
func xaNarrowMustCarcdrLoop(wl any, fix any, ctx any, mod any) any {
	if (wl == nil) {
		return fix
	} else {
		e := alHead(wl)
		rem := alTail(wl)
		if ((pairp(e) == nil) || (symbolp(alHead(e)) == nil)) {
			return xaNarrowMustCarcdrLoop(rem, fix, ctx, mod)
		} else {
			hn := alStr(alHead(e))
			args := alTail(e)
			if (alTruthy(xaNarrowCarcdrP(hn)) &&
				pairp(args) &&
				(alTail(args) == nil) &&
				alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod))) {
				a0 := alHead(args)
				nfix := func() any {
					if (symbolp(a0) && alTruthy(xaBceNonnilP(a0, ctx))) {
						vn := alStr(a0)
						cur := xaLexLookup(vn, fix)
						if ((cur == nil) || alEqual(cur, 0)) {
							return alCons(alCons(vn, "pair"), fix)
						} else {
							return fix
						}
					} else {
						return fix
					}
				}()
				return xaNarrowMustCarcdrLoop(alCons(a0, rem), nfix, ctx, mod)
			} else if ((alEqual(hn, "and") || alEqual(hn, "or")) && pairp(args)) {
				return xaNarrowMustCarcdrLoop(alCons(alHead(args), rem), fix, ctx, mod)
			} else if (alTruthy(xaNarrowUncondUnaryP(hn)) &&
				pairp(args) &&
				(alTail(args) == nil) &&
				alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod))) {
				return xaNarrowMustCarcdrLoop(alCons(alHead(args), rem), fix, ctx, mod)
			} else if (alTruthy(xaNarrowUncondBinP(hn)) &&
				pairp(args) &&
				pairp(alTail(args)) &&
				(alTail(alTail(args)) == nil) &&
				alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod))) {
				return xaNarrowMustCarcdrLoop(alCons(alHead(args), alCons(nth(1, args), rem)), fix, ctx, mod)
			} else {
				return xaNarrowMustCarcdrLoop(rem, fix, ctx, mod)
			}
		}
	}
}

// Worklist pass that decomposes `and`/`or`/`not`/`null`, type predicates, and comparisons to narrow types and BCE facts.
func xaNarrowFixLoop(wl any, fix any, ctx any, mod any) any {
	if (wl == nil) {
		return fix
	} else {
		item := alHead(wl)
		rem := alTail(wl)
		e := func() any { if pairp(item) { return alHead(item) }; return item }()
		wt := func() any { if pairp(item) { return alTail(item) }; return true }()
		if (alTruthy(wt) && symbolp(e) && (!(alEq(e, true))) && (!(e == nil))) {
			vn := alStr(e)
			cur := xaLexLookup(vn, fix)
			nfix := func() any { if ((cur == nil) || alEqual(cur, 0)) { return xaBceAddNonnil(vn, fix, ctx) }; return fix }()
			return xaNarrowFixLoop(rem, nfix, ctx, mod)
		} else if ((pairp(e) == nil) || (symbolp(alHead(e)) == nil)) {
			return xaNarrowFixLoop(rem, fix, ctx, mod)
		} else {
			hn := alStr(alHead(e))
			args := alTail(e)
			if (alTruthy(wt) && alEqual(hn, "and")) {
				return xaNarrowFixLoop(xaBcePushList(reverse(args), true, rem), fix, ctx, mod)
			} else if ((wt == nil) && alEqual(hn, "or")) {
				return xaNarrowFixLoop(xaBcePushList(reverse(args), nil, rem), fix, ctx, mod)
			} else if ((alEqual(hn, "not") || alEqual(hn, "null")) &&
				pairp(args) &&
				(alTail(args) == nil) &&
				alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod))) {
				return xaNarrowFixLoop(alCons(alCons(alHead(args), (wt == nil)), rem), fix, ctx, mod)
			} else {
				nt := func() any {
					if (alTruthy(wt) &&
						pairp(args) &&
						(alTail(args) == nil) &&
						alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod))) {
						return xaNarrowPredType(hn)
					} else {
						return nil
					}
				}()
				if ((!(nt == nil)) && symbolp(alHead(args))) {
					vn := alStr(alHead(args))
					nfix := func() any {
						if (((xaLexLookup(vn, xaFnctxXfcenv(ctx)) == nil) == nil) &&
							(xaAvlGet(vn, xaFnctxXfcmut(ctx)) == nil) &&
							alTruthy(func() any {
								cur := xaLexLookup(vn, fix)
								return ((cur == nil) || alEqual(cur, 0))
							}())) {
							return alCons(alCons(vn, nt), fix)
						} else {
							return fix
						}
					}()
					return xaNarrowFixLoop(rem, nfix, ctx, mod)
				} else {
					return xaNarrowFixLoop(rem, xaBceApplyCmp(hn, args, wt, fix, ctx, mod), ctx, mod)
				}
			}
		}
	}
}

// Derive a narrowed context carrying type and BCE facts implied when a branch test evaluates truthy.
func xaNarrowCtxForTest(tst any, ctx any, mod any) any {
	oldfix := xaFnctxXfcfix(ctx)
	fix1 := xaNarrowFixLoop([]any{alCons(tst, true)}, oldfix, ctx, mod)
	newfix := func() any { if (pairp(tst) && (!(oldfix == nil))) { return xaNarrowMustCarcdrLoop([]any{tst}, fix1, ctx, mod) }; return fix1 }()
	if alEq(newfix, oldfix) {
		return ctx
	} else {
		return xaCtxWithFix(ctx, newfix)
	}
}

// Derive a narrowed context carrying BCE facts implied when a branch test evaluates falsy.
func xaNarrowCtxForFalse(tst any, ctx any, mod any) any {
	oldfix := xaFnctxXfcfix(ctx)
	fix1 := xaNarrowFixLoop([]any{alCons(tst, nil)}, oldfix, ctx, mod)
	newfix := func() any { if (pairp(tst) && (!(oldfix == nil))) { return xaNarrowMustCarcdrLoop([]any{tst}, fix1, ctx, mod) }; return fix1 }()
	if alEq(newfix, oldfix) {
		return ctx
	} else {
		return xaCtxWithFix(ctx, newfix)
	}
}

// Check whether a variable name appears among a list of `let` binding pairs (used to detect shadowing).
func xaBceNameInBndsP(nm any, bnds any) any {
	if (bnds == nil) {
		return nil
	} else {
		b := alHead(bnds)
		if (pairp(b) && symbolp(alHead(b)) && alEqual(alStr(alHead(b)), nm)) {
			return true
		} else {
			return xaBceNameInBndsP(nm, alTail(bnds))
		}
	}
}

// Check whether a variable name appears in a list of normalized binding tuples.
func xaBceNameInPairsP(nm any, pairs any) any {
	if (pairs == nil) {
		return nil
	} else if alEqual(nth(0, alHead(pairs)), nm) {
		return true
	} else {
		return xaBceNameInPairsP(nm, alTail(pairs))
	}
}

// Detect an unshadowed indexed container read `(at/byte/vec-ref v i)` whose success proves `i < len v` afterward.
func xaBceAddBndReadPair(urhs any, ctx any, mod any) any {
	if ((pairp(urhs) == nil) ||
		(symbolp(alHead(urhs)) == nil) ||
		(!(alEqual(xaListLen(alTail(urhs)), 2)))) {
		return nil
	} else {
		hn := alStr(alHead(urhs))
		if (xaUnshadowedBuiltinP(hn, ctx, mod) == nil) {
			return nil
		} else {
			a0 := nth(1, urhs)
			a1 := nth(2, urhs)
			if ((symbolp(a0) == nil) || (symbolp(a1) == nil)) {
				return nil
			} else if (alEqual(hn, "byte") ||
				alEqual(hn, "char-code-at") ||
				alEqual(hn, "vec-ref") ||
				alEqual(hn, "i64-vec-ref") ||
				alEqual(hn, "f64-vec-ref") ||
				alEqual(hn, "f32-vec-ref") ||
				alEqual(hn, "i32-vec-ref") ||
				alEqual(hn, "u8-vec-ref")) {
				return alCons(alStr(a1), alStr(a0))
			} else if alEqual(hn, "at") {
				t0 := xaExprType(a0, ctx, mod)
				if (alEqual(t0, "str") ||
					alEqual(t0, "vec") ||
					alEqual(t0, "i64-vec") ||
					alEqual(t0, "f64-vec") ||
					alEqual(t0, "f32-vec") ||
					alEqual(t0, "i32-vec") ||
					alEqual(t0, "u8-vec") ||
					alTruthy(xaBoxedVecTypeP(t0, mod))) {
					return alCons(alStr(a1), alStr(a0))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Transfer `i + k < len v` / `i + k < n` facts onto a new local bound to `i + k` when `i` is non-negative and bounded.
func xaBceInheritOffLoop(vname any, vst any, iname any, k any, scan any, fix any, ctx_rhs any) any {
	if (scan == nil) {
		return fix
	} else {
		ent := alHead(scan)
		ek := alHead(ent)
		if pairp(ek) {
			if (alEq(alHead(ek), alSym("bce_offltlen")) &&
				pairp(alTail(ek)) &&
				alEqual(nth(0, alTail(ek)), iname)) {
				kd := alTail(ek)
				kp := nth(2, kd)
				val := alTail(ent)
				nf := func() any {
					if ((kp >= k) &&
						alTruthy(xaBceStampOkP(iname, nth(0, val), ctx_rhs)) &&
						alTruthy(xaBceStampOkP(nth(1, kd), nth(1, val), ctx_rhs)) &&
						((nth(2, val) == nil) || alTruthy(xaBceVarBoundedP(iname, xaFnctxXfcfix(ctx_rhs), ctx_rhs)))) {
						return alCons(alCons(alCons(alSym("bce_lelen"), vname), []any{vst, nth(1, kd), nth(1, val)}), alCons(alCons(alCons(alSym("bce_ltlen"), alCons(vname, nth(1, kd))), alCons(vst, nth(1, val))), fix))
					} else {
						return fix
					}
				}()
				return xaBceInheritOffLoop(vname, vst, iname, k, alTail(scan), nf, ctx_rhs)
			} else if (alEq(alHead(ek), alSym("bce_offltvar")) &&
				pairp(alTail(ek)) &&
				alEqual(nth(0, alTail(ek)), iname)) {
				kd := alTail(ek)
				kp := nth(2, kd)
				val := alTail(ent)
				nf := func() any {
					if ((kp >= k) &&
						alTruthy(xaBceStampOkP(iname, nth(0, val), ctx_rhs)) &&
						alTruthy(xaBceStampOkP(nth(1, kd), nth(1, val), ctx_rhs)) &&
						((nth(2, val) == nil) || alTruthy(xaBceVarBoundedP(iname, xaFnctxXfcfix(ctx_rhs), ctx_rhs)))) {
						return alCons(alCons(alCons(alSym("bce_ltvar"), alCons(vname, nth(1, kd))), alCons(vst, nth(1, val))), fix)
					} else {
						return fix
					}
				}()
				return xaBceInheritOffLoop(vname, vst, iname, k, alTail(scan), nf, ctx_rhs)
			} else {
				return xaBceInheritOffLoop(vname, vst, iname, k, alTail(scan), fix, ctx_rhs)
			}
		} else {
			return xaBceInheritOffLoop(vname, vst, iname, k, alTail(scan), fix, ctx_rhs)
		}
	}
}

// Augment the fix/BCE table on a new local binding from non-negative literals, `(len v)`, successful reads, or `i + k` offsets.
func xaBceAddBndChk(vname any, loc any, rhs any, ctx_rhs any, cur_env any, cur_fix any, shadp any, mod any) any {
	fix0 := xaUqFixExtend(vname, rhs, xaCgArenaDepth(ctx_rhs), cur_fix)
	urhs := func() any { if alTruthy(xaUqWrapP(rhs)) { return nth(1, alTail(rhs)) }; return rhs }()
	chkctx := xaCtxWithFix(xaCtxWithEnv(ctx_rhs, cur_env), fix0)
	vst := xaBceVarStamp(vname, chkctx)
	if (vst == nil) {
		return fix0
	} else if (numberp(urhs) && (urhs >= 0) && alTruthy(xaFixnumFits(urhs))) {
		return alCons(alCons(alCons(alSym("bce_ge0"), vname), vst), fix0)
	} else {
		lv := xaBceLenArg(urhs, ctx_rhs, mod)
		if (!(lv == nil)) {
			f1 := alCons(alCons(alCons(alSym("bce_ge0"), vname), vst), fix0)
			if alTruthy(shadp) {
				return f1
			} else {
				return xaBceAddLeneq(vname, lv, vst, f1, ctx_rhs)
			}
		} else {
			rp := xaBceAddBndReadPair(urhs, ctx_rhs, mod)
			if (!(rp == nil)) {
				return xaBceAddLtlen(alHead(rp), alTail(rp), fix0, ctx_rhs)
			} else {
				okp := xaBceOffPlusK(urhs, ctx_rhs, mod)
				if (okp == nil) {
					return fix0
				} else {
					inm := nth(1, okp)
					k := nth(2, okp)
					rfix := xaFnctxXfcfix(ctx_rhs)
					if (alEqual(xaLexLookup(inm, rfix), 1) &&
						alTruthy(xaBceGe0P(inm, rfix, ctx_rhs)) &&
						((nth(0, okp) == nil) || alTruthy(xaBceVarBoundedP(inm, rfix, ctx_rhs)))) {
						f1 := alCons(alCons(alCons(alSym("bce_ge0"), vname), vst), fix0)
						return xaBceInheritOffLoop(vname, vst, inm, k, rfix, f1, ctx_rhs)
					} else {
						return fix0
					}
				}
			}
		}
	}
}

// Convenience wrapper around `xa-bce-add-bnd-chk` when the bound length source is not shadowed in the same `let`.
func xaBceAddBnd(vname any, loc any, rhs any, ctx_rhs any, cur_env any, cur_fix any, mod any) any {
	return xaBceAddBndChk(vname, loc, rhs, ctx_rhs, cur_env, cur_fix, nil, mod)
}

// Iteratively propagate BCE and FBIP uniqueness facts for all parallel `let` bindings while respecting mutual shadowing.
func xaBceNarrowLetLoop(bnds any, allbnds any, origctx any, origfix any, ctx any, mod any) any {
	if (bnds == nil) {
		return ctx
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (symbolp(alHead(b)) == nil)) {
			return xaBceNarrowLetLoop(alTail(bnds), allbnds, origctx, origfix, ctx, mod)
		} else {
			vn := alStr(alHead(b))
			if alTruthy(xaBceNameInBndsP(vn, alTail(bnds))) {
				return xaBceNarrowLetLoop(alTail(bnds), allbnds, origctx, origfix, ctx, mod)
			} else {
				loc := xaLexLookup(vn, xaFnctxXfcenv(ctx))
				rhsctx := xaCtxWithFix(origctx, origfix)
				rhs := nth(1, b)
				urhs := func() any { if alTruthy(xaUqWrapP(rhs)) { return nth(1, alTail(rhs)) }; return rhs }()
				lv := xaBceLenArg(urhs, rhsctx, mod)
				shadp := func() any { if (lv == nil) { return nil }; return xaBceNameInBndsP(lv, allbnds) }()
				nfix := xaBceAddBndChk(vn, loc, rhs, rhsctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), shadp, mod)
				return xaBceNarrowLetLoop(alTail(bnds), allbnds, origctx, origfix, xaCtxWithFix(ctx, nfix), mod)
			}
		}
	}
}

// Entry point to enrich a `let` body context with BCE and uniqueness facts derived from all binding RHS expressions.
func xaBceNarrowLet(bnds any, origctx any, origfix any, ctx any, mod any) any {
	return xaBceNarrowLetLoop(bnds, bnds, origctx, origfix, ctx, mod)
}

// Query whether a local variable has a valid unshadowed BCE proof of non-negativity (`>= 0`).
func xaBceGe0P(iname any, fix any, ctx any) any {
	st := xaLexLookup(alCons(alSym("bce_ge0"), iname), fix)
	return xaBceStampOkP(iname, st, ctx)
}

// Check whether variable `n` is proven to satisfy `n == len v` or `n <= len v` for target container `v`.
func xaBceNHasVLoop(nname any, vname any, scan any, ctx any) any {
	if (scan == nil) {
		return nil
	} else {
		ent := alHead(scan)
		ek := alHead(ent)
		if (pairp(ek) &&
			(alEq(alHead(ek), alSym("bce_leneq")) || alEq(alHead(ek), alSym("bce_lelen"))) &&
			alEqual(alTail(ek), nname)) {
			val := alTail(ent)
			if (alEqual(nth(1, val), vname) &&
				alTruthy(xaBceStampOkP(nname, nth(0, val), ctx)) &&
				alTruthy(xaBceStampOkP(vname, nth(2, val), ctx))) {
				return true
			} else {
				return xaBceNHasVLoop(nname, vname, alTail(scan), ctx)
			}
		} else {
			return xaBceNHasVLoop(nname, vname, alTail(scan), ctx)
		}
	}
}

// Check whether a variable has any valid upper bound (container length or constant) preventing fixnum overflow on `+ k`.
func xaBceNHasAnyLenP(nname any, scan any, ctx any) any {
	if (scan == nil) {
		return nil
	} else {
		ent := alHead(scan)
		ek := alHead(ent)
		if pairp(ek) {
			tag := alHead(ek)
			if ((alEq(tag, alSym("bce_leneq")) || alEq(tag, alSym("bce_lelen"))) && alEqual(alTail(ek), nname)) {
				val := alTail(ent)
				if (alTruthy(xaBceStampOkP(nname, nth(0, val), ctx)) &&
					alTruthy(xaBceStampOkP(nth(1, val), nth(2, val), ctx))) {
					return true
				} else {
					return xaBceNHasAnyLenP(nname, alTail(scan), ctx)
				}
			} else if (alEq(tag, alSym("bce_ltlen")) && pairp(alTail(ek)) && alEqual(alHead(alTail(ek)), nname)) {
				val := alTail(ent)
				if (alTruthy(xaBceStampOkP(nname, alHead(val), ctx)) &&
					alTruthy(xaBceStampOkP(alTail(alTail(ek)), alTail(val), ctx))) {
					return true
				} else {
					return xaBceNHasAnyLenP(nname, alTail(scan), ctx)
				}
			} else if (alEq(tag, alSym("bce_ltconst")) && alEqual(alTail(ek), nname)) {
				if alTruthy(xaBceStampOkP(nname, alHead(alTail(ent)), ctx)) {
					return true
				} else {
					return xaBceNHasAnyLenP(nname, alTail(scan), ctx)
				}
			} else {
				return xaBceNHasAnyLenP(nname, alTail(scan), ctx)
			}
		} else {
			return xaBceNHasAnyLenP(nname, alTail(scan), ctx)
		}
	}
}

// Scan BCE facts to prove a variable has a small upper bound (direct length, constant, or via a bounded variable).
func xaBceVarBoundedLoop(iname any, scan any, allfix any, ctx any) any {
	if (scan == nil) {
		return nil
	} else {
		ent := alHead(scan)
		ek := alHead(ent)
		if pairp(ek) {
			tag := alHead(ek)
			if ((alEq(tag, alSym("bce_leneq")) || alEq(tag, alSym("bce_lelen"))) && alEqual(alTail(ek), iname)) {
				val := alTail(ent)
				if (alTruthy(xaBceStampOkP(iname, nth(0, val), ctx)) &&
					alTruthy(xaBceStampOkP(nth(1, val), nth(2, val), ctx))) {
					return true
				} else {
					return xaBceVarBoundedLoop(iname, alTail(scan), allfix, ctx)
				}
			} else if (alEq(tag, alSym("bce_ltlen")) && pairp(alTail(ek)) && alEqual(alHead(alTail(ek)), iname)) {
				val := alTail(ent)
				if (alTruthy(xaBceStampOkP(iname, alHead(val), ctx)) &&
					alTruthy(xaBceStampOkP(alTail(alTail(ek)), alTail(val), ctx))) {
					return true
				} else {
					return xaBceVarBoundedLoop(iname, alTail(scan), allfix, ctx)
				}
			} else if (alEq(tag, alSym("bce_ltconst")) && alEqual(alTail(ek), iname)) {
				if alTruthy(xaBceStampOkP(iname, alHead(alTail(ent)), ctx)) {
					return true
				} else {
					return xaBceVarBoundedLoop(iname, alTail(scan), allfix, ctx)
				}
			} else if (alEq(tag, alSym("bce_ltvar")) && pairp(alTail(ek)) && alEqual(alHead(alTail(ek)), iname)) {
				nnm := alTail(alTail(ek))
				pair := alTail(ent)
				if (alTruthy(xaBceStampOkP(iname, alHead(pair), ctx)) &&
					alTruthy(xaBceStampOkP(nnm, alTail(pair), ctx)) &&
					alTruthy(xaBceNHasAnyLenP(nnm, allfix, ctx))) {
					return true
				} else {
					return xaBceVarBoundedLoop(iname, alTail(scan), allfix, ctx)
				}
			} else {
				return xaBceVarBoundedLoop(iname, alTail(scan), allfix, ctx)
			}
		} else {
			return xaBceVarBoundedLoop(iname, alTail(scan), allfix, ctx)
		}
	}
}

// Predicate proving an index variable is bounded above so `fx+ i k` cannot wrap around fixnum limits.
func xaBceVarBoundedP(iname any, fix any, ctx any) any {
	return xaBceVarBoundedLoop(iname, fix, fix, ctx)
}

// Prove `i < len v` transitively by matching `i < n` against a recorded `n <= len v` fact.
func xaBceLtvarMatchesVLoop(vname any, iname any, scan any, allfix any, ctx any) any {
	if (scan == nil) {
		return nil
	} else {
		ent := alHead(scan)
		k := alHead(ent)
		if (pairp(k) &&
			alEq(alHead(k), alSym("bce_ltvar")) &&
			pairp(alTail(k)) &&
			alEqual(alHead(alTail(k)), iname)) {
			nnm := alTail(alTail(k))
			pair := alTail(ent)
			if (alTruthy(xaBceStampOkP(iname, alHead(pair), ctx)) &&
				alTruthy(xaBceStampOkP(nnm, alTail(pair), ctx)) &&
				alTruthy(xaBceNHasVLoop(nnm, vname, allfix, ctx))) {
				return true
			} else {
				return xaBceLtvarMatchesVLoop(vname, iname, alTail(scan), allfix, ctx)
			}
		} else {
			return xaBceLtvarMatchesVLoop(vname, iname, alTail(scan), allfix, ctx)
		}
	}
}

// Prove `i + k < len v` from `bce_offltlen` or transitive `bce_offltvar` facts with stronger-or-equal offset.
func xaBceOffInboundsLoop(vname any, iname any, k any, scan any, allfix any, ctx any) any {
	if (scan == nil) {
		return nil
	} else {
		ent := alHead(scan)
		ek := alHead(ent)
		if pairp(ek) {
			tag := alHead(ek)
			if (alEq(tag, alSym("bce_offltlen")) && pairp(alTail(ek)) && alEqual(nth(0, alTail(ek)), iname)) {
				kd := alTail(ek)
				val := alTail(ent)
				if (alEqual(nth(1, kd), vname) &&
					(nth(2, kd) >= k) &&
					alTruthy(xaBceStampOkP(iname, nth(0, val), ctx)) &&
					alTruthy(xaBceStampOkP(vname, nth(1, val), ctx)) &&
					((nth(2, val) == nil) || alTruthy(xaBceVarBoundedP(iname, allfix, ctx)))) {
					return true
				} else {
					return xaBceOffInboundsLoop(vname, iname, k, alTail(scan), allfix, ctx)
				}
			} else if (alEq(tag, alSym("bce_offltvar")) && pairp(alTail(ek)) && alEqual(nth(0, alTail(ek)), iname)) {
				kd := alTail(ek)
				nnm := nth(1, kd)
				val := alTail(ent)
				if ((nth(2, kd) >= k) &&
					alTruthy(xaBceStampOkP(iname, nth(0, val), ctx)) &&
					alTruthy(xaBceStampOkP(nnm, nth(1, val), ctx)) &&
					((nth(2, val) == nil) || alTruthy(xaBceVarBoundedP(iname, allfix, ctx))) &&
					alTruthy(xaBceNHasVLoop(nnm, vname, allfix, ctx))) {
					return true
				} else {
					return xaBceOffInboundsLoop(vname, iname, k, alTail(scan), allfix, ctx)
				}
			} else {
				return xaBceOffInboundsLoop(vname, iname, k, alTail(scan), allfix, ctx)
			}
		} else {
			return xaBceOffInboundsLoop(vname, iname, k, alTail(scan), allfix, ctx)
		}
	}
}

// Top-level BCE query proving a container access `(v, i)` is provably in-bounds for constant, variable, or `i + k` indices.
func xaBceInboundsP(vexpr any, iexpr any, ctx any, mod any) any {
	if (symbolp(vexpr) == nil) {
		return nil
	} else {
		vname := alStr(vexpr)
		if (xaBceVarStamp(vname, ctx) == nil) {
			return nil
		} else {
			fix := xaFnctxXfcfix(ctx)
			if (numberp(iexpr) && (iexpr >= 0) && (iexpr <= 1000000)) {
				ml := xaLexLookup(alCons(alSym("bce_minlen"), vname), fix)
				return alAnd(
					(!(ml == nil)),
					func() any {
						return alAnd(xaBceStampOkP(vname, alHead(ml), ctx), func() any { return (iexpr < alTail(ml)) })
					},
				)
			} else if symbolp(iexpr) {
				if (xaExprFixnumP(iexpr, ctx, mod) == nil) {
					return nil
				} else {
					iname := alStr(iexpr)
					if (xaBceGe0P(iname, fix, ctx) == nil) {
						return nil
					} else {
						lt := xaLexLookup(alCons(alSym("bce_ltlen"), alCons(iname, vname)), fix)
						if ((!(lt == nil)) &&
							alTruthy(xaBceStampOkP(iname, alHead(lt), ctx)) &&
							alTruthy(xaBceStampOkP(vname, alTail(lt), ctx))) {
							return true
						} else {
							return xaBceLtvarMatchesVLoop(vname, iname, fix, fix, ctx)
						}
					}
				}
			} else {
				okp := xaBceOffPlusK(iexpr, ctx, mod)
				if (okp == nil) {
					return nil
				} else {
					iname := nth(1, okp)
					k := nth(2, okp)
					if ((xaLexLookup(iname, xaFnctxXfcenv(ctx)) == nil) || (!(alEqual(xaLexLookup(iname, fix), 1)))) {
						return nil
					} else if (xaBceGe0P(iname, fix, ctx) == nil) {
						return nil
					} else {
						return xaBceOffInboundsLoop(vname, iname, k, fix, fix, ctx)
					}
				}
			}
		}
	}
}

// Tail-recursively count AST pairs and `vec-len`/`vec-ref`/`at`/`len` uses of `vn` inside `thn` to gate `-O2` `vecp` splitting.
func xaCgVecpSplitScan(wl any, vn any, pairs any, uses any) any {
	if (pairs > 200) {
		return nil
	} else if (wl == nil) {
		return (uses >= 2)
	} else {
		e := alHead(wl)
		rem := alTail(wl)
		if pairp(e) {
			hd := alHead(e)
			tl := alTail(e)
			isvop := alAnd(
				symbolp(hd),
				func() any {
					return alAnd(
						pairp(tl),
						func() any {
							return alAnd(
								symbolp(alHead(tl)),
								func() any {
									return alAnd(
										alEqual(alStr(alHead(tl)), vn),
										func() any {
											return func() any {
												hn := alStr(hd)
												return (alEqual(hn, "vec-len") || alEqual(hn, "vec-ref") || alEqual(hn, "len") || alEqual(hn, "at"))
											}()
										},
									)
								},
							)
						},
					)
				},
			)
			return xaCgVecpSplitScan(
				alCons(hd, alCons(tl, rem)),
				vn,
				(pairs + 1),
				func() any { if alTruthy(isvop) { return (uses + 1) }; return uses }(),
			)
		} else {
			return xaCgVecpSplitScan(rem, vn, pairs, uses)
		}
	}
}

// Extract immutable unboxed local symbol `v` when `tst` is `(vecp v)` eligible for `-O2` subtag-104 fast-path splitting.
func xaCgIfVecpSplitVar(tst any, thn any, ctx any, mod any) any {
	if (alTruthy(xaCmodO2P(mod)) &&
		(xaLexLookup(alSym("__vecp_nosplit"), xaFnctxXfcfix(ctx)) == nil) &&
		pairp(tst) &&
		symbolp(alHead(tst)) &&
		alEqual(alStr(alHead(tst)), "vecp") &&
		pairp(alTail(tst)) &&
		(alTail(alTail(tst)) == nil) &&
		symbolp(nth(1, tst)) &&
		alTruthy(xaUnshadowedBuiltinP("vecp", ctx, mod))) {
		v := nth(1, tst)
		if (alTruthy(xaAtomInP(v, ctx)) &&
			(xaStaticTag5pFold(104, v, ctx, mod) == nil) &&
			(!(xaBceVarStamp(alStr(v), ctx) == nil)) &&
			alTruthy(xaCgVecpSplitScan([]any{thn}, alStr(v), 0, 0))) {
			return v
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Compile `(if (vecp v) thn els)` with a fall-through subtag-104 boxed-vector fast path and a forward-only 120/152 raw-struct path.
func xaCgIfVecpSplit(v any, tst any, thn any, els any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	lp1 := xaCmodLabel(".Le", mod)
	lels := alHead(lp1)
	lp2 := xaCmodLabel(".Lvr", alTail(lp1))
	lraw := alHead(lp2)
	lp3 := xaCmodLabel(".Lvt", alTail(lp2))
	lrawthn := alHead(lp3)
	m0 := xaEmitAtomInto(v, 0, ctx, alTail(lp3))
	m1 := xaEmit(
		m0,
		leaRm(1, 0, -5),
		testRi(1, 7),
		jcc("ne", lels),
		movRm(1, 0, -5),
		andRi(1, 248),
		cmpRi(1, 104),
		jcc("ne", lraw),
	)
	ctxThn := xaNarrowCtxForTest(tst, ctx, m1)
	fixNs := alCons(alCons(alSym("__vecp_nosplit"), true), xaFnctxXfcfix(ctxThn))
	ctxBvec := xaCtxWithFix(ctxThn, xaBceAddBvec(alStr(v), fixNs, ctxThn))
	rthn := xaCgExpr(thn, intail, ctxBvec, m1)
	ctx2 := xaCtxWithFix(xaCtxRestoreCar(saved, rthn), xaFnctxXfcfix(ctx))
	if alEqual(intail, true) {
		mraw := xaEmit(
			alTail(rthn),
			label(lraw),
			cmpRi(1, 120),
			jcc("e", lrawthn),
			cmpRi(1, 152),
			jcc("ne", lels),
			label(lrawthn),
		)
		ctxRaw := xaCtxWithFix(ctx2, fixNs)
		rraw := xaCgExpr(thn, intail, ctxRaw, mraw)
		ctx3 := xaCtxWithFix(xaCtxRestoreCar(saved, rraw), xaFnctxXfcfix(ctx))
		ctxEls := xaNarrowCtxForFalse(tst, ctx3, alTail(rraw))
		rels := xaCgIfTailAlt(els, lels, ctxEls, alTail(rraw))
		return alCons(xaCtxWithFix(alHead(rels), xaFnctxXfcfix(ctx)), alTail(rels))
	} else {
		ldp := xaCmodLabel(".Ld", alTail(rthn))
		ldone := alHead(ldp)
		mraw := xaEmit(
			alTail(ldp),
			jmp(ldone),
			label(lraw),
			cmpRi(1, 120),
			jcc("e", lrawthn),
			cmpRi(1, 152),
			jcc("ne", lels),
			label(lrawthn),
		)
		ctxRaw := xaCtxWithFix(ctx2, fixNs)
		rraw := xaCgExpr(thn, intail, ctxRaw, mraw)
		ctx3 := xaCtxWithFix(xaCtxRestoreCar(saved, rraw), xaFnctxXfcfix(ctx))
		m2 := xaEmit(alTail(rraw), jmp(ldone), label(lels))
		ctxEls := xaNarrowCtxForFalse(tst, ctx3, m2)
		rels := xaCgExpr(els, intail, ctxEls, m2)
		ctx4 := xaCtxWithFix(xaCtxRestoreCar(saved, rels), xaFnctxXfcfix(ctx))
		return alCons(ctx4, xaEmit(alTail(rels), label(ldone)))
	}
}

// Compile `(if ...)` with conditional jump, applying flow-sensitive type/BCE narrowing separately to then and else arms.
func xaCgIfBranch(tst any, thn any, els any, intail any, ctx any, mod any) any {
	vsplit := xaCgIfVecpSplitVar(tst, thn, ctx, mod)
	if (!(vsplit == nil)) {
		return xaCgIfVecpSplit(vsplit, tst, thn, els, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		lepair := xaCmodLabel(".Le", mod)
		lels := alHead(lepair)
		mod2 := alTail(lepair)
		rtst := xaCgBranch(tst, nil, lels, ctx, mod2)
		ctx1 := xaCtxRestoreCar(saved, rtst)
		mod5 := alTail(rtst)
		ctxThn := xaNarrowCtxForTest(tst, ctx1, mod5)
		rthn := xaCgExpr(thn, intail, ctxThn, mod5)
		ctx2 := xaCtxWithFix(xaCtxRestoreCar(saved, rthn), xaFnctxXfcfix(ctx1))
		mod6 := alTail(rthn)
		ctxEls := xaNarrowCtxForFalse(tst, ctx2, mod6)
		if alEqual(intail, true) {
			res := xaCgIfTailAlt(els, lels, ctxEls, mod6)
			return alCons(xaCtxWithFix(alHead(res), xaFnctxXfcfix(ctx1)), alTail(res))
		} else {
			ldpair := xaCmodLabel(".Ld", mod6)
			ldone := alHead(ldpair)
			mod7 := alTail(ldpair)
			mod8 := xaEmit(mod7, jmp(ldone))
			mod9 := xaEmit(mod8, label(lels))
			rels := xaCgExpr(els, intail, ctxEls, mod9)
			ctx3 := xaCtxWithFix(xaCtxRestoreCar(saved, rels), xaFnctxXfcfix(ctx1))
			mod10 := xaEmit(alTail(rels), label(ldone))
			return alCons(ctx3, mod10)
		}
	}
}

// Emit branchless CMOV selection comparing an expression against a small immediate.
func xaCgIfCmovImm(expr any, imm any, cc any, thn any, els any, intail any, ctx any, mod any) any {
	if alTruthy(xaAtomP(expr)) {
		return xaCgIfCmovImmFinish(xaEmitAtomInto(expr, 7, ctx, mod), imm, cc, thn, els, intail, ctx)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(expr, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), movRr(7, 0))
		return xaCgIfCmovImmFinish(m1, imm, cc, thn, els, intail, ctx1)
	}
}

// Emit the atomic-arm loads, `cmp reg, imm`, and `cmovcc` sequence for immediate-tested branchless `if`.
func xaCgIfCmovImmFinish(m1 any, imm any, cc any, thn any, els any, intail any, ctx any) any {
	return alCons(ctx, xaEmit(
		m1,
		xaEmitAtomInto(els, 0, ctx),
		xaEmitAtomInto(thn, 1, ctx),
		cmpRi(7, imm),
		cmovcc(cc, 0, 1),
		xaFinishTail(intail, ctx),
	))
}

// Emit branchless CMOV selection comparing two evaluated operands in rdi/rsi.
func xaCgIfCmovPair(cc any, e1 any, e2 any, thn any, els any, intail any, ctx any, mod any) any {
	pr := xaCgPairArgs(e1, e2, ctx, mod)
	ctx1 := alHead(pr)
	__th_1 := pr
	__th_2 := alTail(__th_1)
	__th_3 := xaEmitAtomInto(els, 0, ctx1, __th_2)
	__th_4 := xaEmitAtomInto(thn, 1, ctx1, __th_3)
	__th_5 := xaCmodEmit([]any{22, 7, 6}, __th_4)
	__th_6 := xaCmodEmit([]any{76, cc, 0, 1}, __th_5)
	__th_7 := xaFinishTail(intail, ctx1, __th_6)
	return alCons(ctx1, __th_7)
}

// Emit branchless CMOV selection testing a 3-bit low runtime value tag on an expression.
func xaCgIfCmovTagp(tag any, expr any, thn any, els any, intail any, ctx any, mod any) any {
	if alTruthy(xaAtomP(expr)) {
		return xaCgIfCmovTagpFinish(tag, xaEmitAtomInto(expr, 7, ctx, mod), thn, els, intail, ctx)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(expr, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), movRr(7, 0))
		return xaCgIfCmovTagpFinish(tag, m1, thn, els, intail, ctx1)
	}
}

// Emit the low-tag subtraction/test and `cmovcc` sequence for tag-predicate branchless `if`.
func xaCgIfCmovTagpFinish(tag any, m1 any, thn any, els any, intail any, ctx any) any {
	return alCons(ctx, xaEmit(
		m1,
		leaRm(7, 7, (0 - tag)),
		xaEmitAtomInto(els, 0, ctx),
		xaEmitAtomInto(thn, 1, ctx),
		testRi(7, 7),
		cmovcc("e", 0, 1),
		xaFinishTail(intail, ctx),
	))
}

// Compile branchless CMOV for `(eq a b)`, folding small immediate operands to avoid register-register comparisons.
func xaCgIfCmovEq(e1 any, e2 any, thn any, els any, intail any, ctx any, mod any) any {
	imm2 := xaSmallEqImm(e2, ctx)
	if ((imm2 == nil) == nil) {
		return xaCgIfCmovImm(e1, alTail(imm2), "e", thn, els, intail, ctx, mod)
	} else {
		imm1 := xaSmallEqImm(e1, ctx)
		if ((imm1 == nil) == nil) {
			return xaCgIfCmovImm(e2, alTail(imm1), "e", thn, els, intail, ctx, mod)
		} else {
			return xaCgIfCmovPair("e", e1, e2, thn, els, intail, ctx, mod)
		}
	}
}

// Compile branchless CMOV for fixnum comparisons (`fx<`, `fx=`, etc.) when operands are proven fixnums.
func xaCgIfCmovFxcmp(cc any, tst any, e1 any, e2 any, thn any, els any, intail any, ctx any, mod any) any {
	if (alTruthy(xaSmallFixImmP(e2)) && alTruthy(xaExprFixnumP(e1, ctx, mod))) {
		return xaCgIfCmovImm(e1, (e2 * 8), cc, thn, els, intail, ctx, mod)
	} else if (alTruthy(xaExprFixnumP(e1, ctx, mod)) && alTruthy(xaExprFixnumP(e2, ctx, mod))) {
		return xaCgIfCmovPair(cc, e1, e2, thn, els, intail, ctx, mod)
	} else {
		return xaCgIfBranch(tst, thn, els, intail, ctx, mod)
	}
}

// Compile branchless CMOV for generic numeric comparisons when operands are proven fixnums, else fall back to branching.
func xaCgIfCmovCmp(cc any, tst any, e1 any, e2 any, thn any, els any, intail any, ctx any, mod any) any {
	if (alTruthy(xaSmallFixImmP(e2)) && alTruthy(xaExprFixnumP(e1, ctx, mod))) {
		return xaCgIfCmovImm(e1, (e2 * 8), cc, thn, els, intail, ctx, mod)
	} else if (alTruthy(xaExprFixnumP(e1, ctx, mod)) && alTruthy(xaExprFixnumP(e2, ctx, mod))) {
		return xaCgIfCmovPair(cc, e1, e2, thn, els, intail, ctx, mod)
	} else {
		return xaCgIfBranch(tst, thn, els, intail, ctx, mod)
	}
}

// Compile branchless CMOV for a bare symbol test against `nil` (7), avoiding literal `t`/`nil`.
func xaCgIfAtomSym(tst any, thn any, els any, intail any, ctx any, mod any) any {
	vname := alStr(tst)
	loc := xaLexLookup(vname, xaFnctxXfcenv(ctx))
	if ((loc == nil) && (alEqual(vname, "t") || alEqual(vname, "nil"))) {
		return xaCgIfBranch(tst, thn, els, intail, ctx, mod)
	} else {
		return xaCgIfCmovImm(tst, 7, "ne", thn, els, intail, ctx, mod)
	}
}

// Match simple predicates and comparisons in `(if ...)` with atomic arms to lower into branchless CMOV instructions.
func xaCgIfAtomTry(tst any, thn any, els any, intail any, ctx any, mod any) any {
	if symbolp(tst) {
		return xaCgIfAtomSym(tst, thn, els, intail, ctx, mod)
	} else if (pairp(tst) == nil) {
		return xaCgIfBranch(tst, thn, els, intail, ctx, mod)
	} else {
		hd := alHead(tst)
		args := alTail(tst)
		if (symbolp(hd) == nil) {
			return xaCgIfBranch(tst, thn, els, intail, ctx, mod)
		} else {
			hname := alStr(hd)
			if (xaUnshadowedBuiltinP(hname, ctx, mod) == nil) {
				return xaCgIfBranch(tst, thn, els, intail, ctx, mod)
			} else {
				argc := xaListLen(args)
				if (alEqual(argc, 1) && (alEqual(hname, "null") || alEqual(hname, "not"))) {
					return xaCgIfCmovImm(alHead(args), 7, "e", thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "pairp")) {
					return xaCgIfCmovTagp(1, alHead(args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "stringp")) {
					return xaCgIfCmovTagp(2, alHead(args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "symbolp")) {
					return xaCgIfCmovTagp(3, alHead(args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "functionp")) {
					return xaCgIfCmovTagp(4, alHead(args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "eq")) {
					return xaCgIfCmovEq(alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) &&
					alEqual(hname, "equal") &&
					(alTruthy(xaEqOnlyLitP(nth(1, args), ctx)) || alTruthy(xaEqOnlyLitP(alHead(args), ctx)))) {
					return xaCgIfCmovEq(alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "fx<")) {
					return xaCgIfCmovFxcmp("l", tst, alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "fx>")) {
					return xaCgIfCmovFxcmp("g", tst, alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "fx<=")) {
					return xaCgIfCmovFxcmp("le", tst, alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "fx>=")) {
					return xaCgIfCmovFxcmp("ge", tst, alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "fx=")) {
					return xaCgIfCmovFxcmp("e", tst, alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "<")) {
					return xaCgIfCmovCmp("l", tst, alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, ">")) {
					return xaCgIfCmovCmp("g", tst, alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "<=")) {
					return xaCgIfCmovCmp("le", tst, alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, ">=")) {
					return xaCgIfCmovCmp("ge", tst, alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "=")) {
					return xaCgIfCmovCmp("e", tst, alHead(args), nth(1, args), thn, els, intail, ctx, mod)
				} else {
					return xaCgIfBranch(tst, thn, els, intail, ctx, mod)
				}
			}
		}
	}
}

// Emit the else label and tail-compile the else branch when the then arm already returned.
func xaCgIfTailAlt(els any, lels any, ctx any, mod any) any {
	mod2 := xaEmit(mod, label(lels))
	return xaCgExpr(els, true, ctx, mod2)
}

// Return the final expression of a non-empty body sequence for static type inference.
func xaTypeLastExpr(forms any) any {
	if (alTail(forms) == nil) {
		return alHead(forms)
	} else {
		return xaTypeLastExpr(alTail(forms))
	}
}

// Extend a context's static type map with inferred types of parallel `let` bindings for downstream type inference.
func xaExprTypeBindLet(bnds any, origctx any, env any, fix any, mod any) any {
	if (bnds == nil) {
		return xaFnctxUpd(origctx, _env, env, _fix, fix)
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (symbolp(alHead(b)) == nil)) {
			return xaExprTypeBindLet(alTail(bnds), origctx, env, fix, mod)
		} else {
			vn := alStr(alHead(b))
			ismut := ((xaAvlGet(vn, xaFnctxXfcmut(origctx)) == nil) == nil)
			vt := func() any { if alTruthy(ismut) { return 0 }; return xaExprType(nth(1, b), origctx, mod) }()
			nenv := alCons(alCons(vn, []any{0, 0, 0}), env)
			nfix := alCons(alCons(vn, vt), fix)
			return xaExprTypeBindLet(alTail(bnds), origctx, nenv, nfix, mod)
		}
	}
}

// Sequentially extend a context's static type map across `let*` bindings for downstream type inference.
func xaExprTypeBindLetstar(bnds any, ctx any, mod any) any {
	if (bnds == nil) {
		return ctx
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (symbolp(alHead(b)) == nil)) {
			return xaExprTypeBindLetstar(alTail(bnds), ctx, mod)
		} else {
			vn := alStr(alHead(b))
			ismut := ((xaAvlGet(vn, xaFnctxXfcmut(ctx)) == nil) == nil)
			vt := func() any { if alTruthy(ismut) { return 0 }; return xaExprType(nth(1, b), ctx, mod) }()
			nenv := alCons(alCons(vn, []any{0, 0, 0}), xaFnctxXfcenv(ctx))
			nfix := alCons(alCons(vn, vt), xaFnctxXfcfix(ctx))
			nctx := xaFnctxUpd(ctx, _env, nenv, _fix, nfix)
			return xaExprTypeBindLetstar(alTail(bnds), nctx, mod)
		}
	}
}

// Infer the static runtime type tag of a quoted literal datum (fixnum `1`, `str`, `sym`, `f64`, or dynamic `0`).
func xaExprTypeQval(qv any) any {
	if numberp(qv) {
		if alTruthy(xaFixnumFits(qv)) {
			return 1
		} else {
			return 0
		}
	} else if stringp(qv) {
		return "str"
	} else if symbolp(qv) {
		return "sym"
	} else if f64p(qv) {
		return "f64"
	} else {
		return 0
	}
}

// Verify every field argument of a candidate `(vec '__struct_foo ...)` statically matches its declared field type.
func xaExprTypeVecFieldsOk(es any, st any, idx any, nf any, ctx any, mod any) any {
	if ((es == nil) || (idx > nf)) {
		return true
	} else {
		ft := xaTypStructFieldType(st, idx, mod)
		if ((ft == nil) ||
			alEqual(ft, 0) ||
			alEqual(ft, "bool") ||
			alEqual(xaExprType(alHead(es), ctx, mod), ft)) {
			return xaExprTypeVecFieldsOk(alTail(es), st, (idx + 1), nf, ctx, mod)
		} else {
			return nil
		}
	}
}

// Recognize `(vec '__struct_foo ...)` struct constructors and infer their concrete `struct:foo` type when arity and field types match.
func xaExprTypeVec(args any, ctx any, mod any) any {
	if (pairp(args) &&
		pairp(alHead(args)) &&
		symbolp(alHead(alHead(args))) &&
		alEqual(alStr(alHead(alHead(args))), "quote") &&
		pairp(alTail(alHead(args))) &&
		(alTail(alTail(alHead(args))) == nil) &&
		symbolp(nth(1, alHead(args)))) {
		qs := stringDowncase(alStr(nth(1, alHead(args))))
		if ((alLen(qs) >= 10) && alEqual(alSub(qs, 0, 9), "__struct_")) {
			st := alCat("struct:", alSub(qs, 9, alLen(qs)))
			nf := xaTypStructNf(st, mod)
			if (numberp(nf) &&
				alEqual(xaListLen(args), (nf + 1)) &&
				(xaRawF64StructP(st, mod) == nil) &&
				(xaRawI64StructP(st, mod) == nil) &&
				alTruthy(xaExprTypeVecFieldsOk(alTail(args), st, 1, nf, ctx, mod))) {
				return st
			} else {
				return "vec"
			}
		} else {
			return "vec"
		}
	} else {
		return "vec"
	}
}

// Preserve a concrete struct type across `(vec-set s idx val)` when the updated field value satisfies the struct's field type.
func xaExprTypeVecsetRet(vt any, args any, ctx any, mod any) any {
	if (stringp(vt) && numberp(xaTypStructNf(vt, mod))) {
		nf := xaTypStructNf(vt, mod)
		if (pairp(alTail(args)) &&
			pairp(alTail(alTail(args))) &&
			numberp(nth(1, args)) &&
			(nth(1, args) >= 1) &&
			(nth(1, args) <= nf)) {
			if alTruthy(xaRawF64StructP(vt, mod)) {
				if alEqual(xaExprType(nth(2, args), ctx, mod), "f64") {
					return vt
				} else {
					return "vec"
				}
			} else if alTruthy(xaRawI64StructP(vt, mod)) {
				if alEqual(xaExprType(nth(2, args), ctx, mod), 1) {
					return vt
				} else {
					return "vec"
				}
			} else {
				ft := xaTypStructFieldType(vt, nth(1, args), mod)
				if (alEqual(ft, 0) || alEqual(xaExprType(nth(2, args), ctx, mod), ft)) {
					return vt
				} else {
					return "vec"
				}
			}
		} else {
			return "vec"
		}
	} else {
		return "vec"
	}
}

// Infer the return type of a `vec-set` call from its target vector/struct expression.
func xaExprTypeVecset(args any, ctx any, mod any) any {
	return xaExprTypeVecsetRet(xaExprType(alHead(args), ctx, mod), args, ctx, mod)
}

// Infer `f64` when `vec-ref` reads a valid field from a raw all-f64 struct.
func xaExprTypeVecref(vexpr any, idx any, ctx any, mod any) any {
	vt := xaExprType(vexpr, ctx, mod)
	if (stringp(vt) && alTruthy(xaRawF64StructP(vt, mod))) {
		nf := xaTypStructNf(vt, mod)
		if (numberp(nf) && (idx >= 1) && (idx <= nf)) {
			return "f64"
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Infer the element type returned by polymorphic `(at container idx)`, leaving packed i64 reads potentially boxed.
func xaExprTypeAt(args any, ctx any, mod any) any {
	ct := xaExprType(alHead(args), ctx, mod)
	if (alEqual(ct, "str") || alEqual(ct, "slice") || alEqual(ct, "i32-vec") || alEqual(ct, "u8-vec")) {
		return 1
	} else if (alEqual(ct, "f64-vec") || alEqual(ct, "f32-vec")) {
		return "f64"
	} else if (stringp(ct) &&
		alTruthy(xaRawF64StructP(ct, mod)) &&
		numberp(nth(1, args)) &&
		(nth(1, args) >= 1)) {
		nf := xaTypStructNf(ct, mod)
		if (numberp(nf) && (nth(1, args) <= nf)) {
			return "f64"
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Infer the container type returned by polymorphic `(put container k v)` across maps, typed vectors, and structs.
func xaExprTypePut(args any, ctx any, mod any) any {
	ct := xaExprType(alHead(args), ctx, mod)
	if alEqual(ct, "map") {
		return "map"
	} else if alEqual(ct, "i64-vec") {
		return "i64-vec"
	} else if alEqual(ct, "f64-vec") {
		return "f64-vec"
	} else if alEqual(ct, "f32-vec") {
		return "f32-vec"
	} else if alEqual(ct, "i32-vec") {
		return "i32-vec"
	} else if alEqual(ct, "u8-vec") {
		return "u8-vec"
	} else if (alEqual(ct, "vec") || (stringp(ct) && numberp(xaTypStructNf(ct, mod)))) {
		return xaExprTypeVecsetRet(ct, args, ctx, mod)
	} else {
		return 0
	}
}

// Infer fixnum type `1` for `(int x)` when its argument is already statically known to be a fixnum.
func xaExprTypeInt(args any, ctx any, mod any) any {
	at := xaExprType(alHead(args), ctx, mod)
	if alEqual(at, 1) {
		return 1
	} else {
		return 0
	}
}

// Check whether every argument expression in a call is statically inferred as `f64`.
func xaAllF64P(args any, ctx any, mod any) any {
	if (args == nil) {
		return true
	} else if alEqual(xaExprType(alHead(args), ctx, mod), "f64") {
		return xaAllF64P(alTail(args), ctx, mod)
	} else {
		return nil
	}
}

// Infer return types for polymorphic and overloaded builtins (`len`, `at`, `put`, `cat`, f64 arithmetic, etc.).
func xaExprTypePoly(hname any, args any, argc any, ctx any, mod any) any {
	if (alEqual(argc, 1) && alEqual(hname, "len")) {
		return 1
	} else if (alEqual(argc, 2) && alEqual(hname, "byte")) {
		return 1
	} else if alEqual(hname, "cat") {
		return "str"
	} else if (alEqual(argc, 3) && alEqual(hname, "sub")) {
		return "str"
	} else if (alEqual(argc, 1) && alEqual(hname, "str")) {
		return "str"
	} else if (alEqual(argc, 1) && alEqual(hname, "sym")) {
		return "sym"
	} else if (alEqual(argc, 2) && alEqual(hname, "has")) {
		return "bool"
	} else if (alEqual(argc, 2) && alEqual(hname, "del")) {
		return "map"
	} else if (alEqual(argc, 2) && alEqual(hname, "at")) {
		return xaExprTypeAt(args, ctx, mod)
	} else if (alEqual(argc, 3) && alEqual(hname, "put")) {
		return xaExprTypePut(args, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "int")) {
		return xaExprTypeInt(args, ctx, mod)
	} else if (((alEqual(argc, 2) &&
				(alEqual(hname, "+") || alEqual(hname, "-") || alEqual(hname, "*") || alEqual(hname, "/"))) ||
			((argc >= 3) && (alEqual(hname, "+") || alEqual(hname, "*") || alEqual(hname, "-")))) &&
		alTruthy(xaAllF64P(args, ctx, mod))) {
		return "f64"
	} else {
		return nil
	}
}

// Infer the concrete `struct:<name>` type of an internal `__xa_raw_f64_struct` or `__xa_raw_i64_struct` constructor call.
func xaRawF64StructType(hname any, args any, mod any) any {
	if (pairp(args) &&
		pairp(alHead(args)) &&
		symbolp(alHead(alHead(args))) &&
		alEqual(alStr(alHead(alHead(args))), "quote") &&
		pairp(alTail(alHead(args))) &&
		(alTail(alTail(alHead(args))) == nil) &&
		symbolp(nth(1, alHead(args)))) {
		qs := stringDowncase(alStr(nth(1, alHead(args))))
		if ((alLen(qs) >= 10) && alEqual(alSub(qs, 0, 9), "__struct_")) {
			st := alCat("struct:", alSub(qs, 9, alLen(qs)))
			nf := xaTypStructNf(st, mod)
			if (numberp(nf) &&
				alEqual(xaListLen(args), (nf + 1)) &&
				alTruthy(func() any { if alEqual(hname, "__xa_raw_f64_struct") { return xaRawF64StructP(st, mod) }; return xaRawI64StructP(st, mod) }())) {
				return st
			} else {
				return 0
			}
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Infer the static result type of a function or builtin call using module return-type summaries and builtin rules.
func xaExprTypeCall(hname any, args any, ctx any, mod any) any {
	if (alEqual(hname, "__xa_par_vec") || alEqual(hname, "__xa_par_run")) {
		return "vec"
	} else if (alEqual(hname, "__xa_par_ref") || alEqual(hname, "__xa_future")) {
		return 0
	} else if ((xaLexLookup(hname, xaFnctxXfcenv(ctx)) == nil) == nil) {
		return 0
	} else if (alEqual(hname, "xa-std-lparen") || alEqual(hname, "xa-std-rparen")) {
		return "str"
	} else if alEqual(hname, "__xa_str_range_to_sym") {
		return "sym"
	} else if alEqual(hname, "__xa_str_range_to_str") {
		return "str"
	} else if (alEqual(hname, "__xa_raw_f64_struct") || alEqual(hname, "__xa_raw_i64_struct")) {
		return xaRawF64StructType(hname, args, mod)
	} else if alEqual(hname, "__xa_raw_f64_ref") {
		return "f64"
	} else if alEqual(hname, "__xa_raw_i64_ref") {
		return 0
	} else if (alEqual(hname, "__xa_plain_vec_p") ||
		alEqual(hname, "__xa_raw_f64_struct_p") ||
		alEqual(hname, "__xa_raw_i64_struct_p")) {
		return "bool"
	} else if alTruthy(xaSbHasP(hname, xaCmodXcmfuns(mod))) {
		rt := xaTypFnRet(hname, mod)
		if (rt == nil) {
			return 0
		} else if (alEqual(rt, 1) && alTruthy(xaFnReturnsRawI64P(hname, mod))) {
			return 0
		} else {
			return rt
		}
	} else {
		hname_2 := xaBiName(hname)
		if (xaBuiltinInfo(hname_2) == nil) {
			return 0
		} else {
			argc := xaListLen(args)
			prt := xaExprTypePoly(hname_2, args, argc, ctx, mod)
			if ((prt == nil) == nil) {
				return prt
			} else if (alEqual(hname_2, "cons") && alEqual(argc, 2)) {
				return "pair"
			} else if (alEqual(hname_2, "list") && (argc > 0)) {
				return "list"
			} else if alEqual(hname_2, "vec") {
				if (argc >= 1) {
					return xaExprTypeVec(args, ctx, mod)
				} else {
					return "vec"
				}
			} else if (alEqual(hname_2, "vec-set") && (argc >= 1)) {
				return xaExprTypeVecset(args, ctx, mod)
			} else if (alEqual(hname_2, "f64-vec-set") && alEqual(argc, 3)) {
				return "f64-vec"
			} else if (alEqual(hname_2, "vec-ref") &&
				alEqual(argc, 2) &&
				numberp(nth(1, args)) &&
				(nth(1, args) >= 1)) {
				return xaExprTypeVecref(alHead(args), nth(1, args), ctx, mod)
			} else if alEqual(hname_2, "f64->int") {
				return 0
			} else if (alEqual(argc, 2) && (alEqual(hname_2, "/") || alEqual(hname_2, "mod"))) {
				if alTruthy(xaExprFixnumDivmodP(args, ctx, mod)) {
					return 1
				} else {
					rt := xaTypBuiltinRet(hname_2, argc)
					if (rt == nil) {
						return 0
					} else {
						return rt
					}
				}
			} else {
				rt := xaTypBuiltinRet(hname_2, argc)
				if ((!(rt == nil)) && (!(alEqual(rt, 0)))) {
					return rt
				} else if alTruthy(xaExprFixnumBuiltinP(hname_2, args, argc, ctx, mod)) {
					return 1
				} else {
					return 0
				}
			}
		}
	}
}

// Infer the static type of `(if ...)` when both then and else branches agree on the exact same type.
func xaExprTypeIf(args any, ctx any, mod any) any {
	if alEqual(xaListLen(args), 3) {
		t1 := xaExprType(nth(1, args), ctx, mod)
		t2 := xaExprType(nth(2, args), ctx, mod)
		if alEqual(t1, t2) {
			return t1
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Join branch result types across `cond` clauses, requiring a catch-all clause and identical non-dynamic branch types.
func xaExprTypeCondLoop(cls any, acc any, ctx any, mod any) any {
	if (cls == nil) {
		return 0
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (alTail(cl) == nil)) {
			return 0
		} else {
			tst := alHead(cl)
			bty := xaExprType(xaTypeLastExpr(alTail(cl)), ctx, mod)
			if alEqual(bty, 0) {
				return 0
			} else {
				nacc := func() any {
					if alEqual(acc, -1) {
						return bty
					} else if alEqual(acc, bty) {
						return acc
					} else {
						return 0
					}
				}()
				if alEqual(nacc, 0) {
					return 0
				} else if ((alEqual(tst, true) && (xaLexLookup("t", xaFnctxXfcenv(ctx)) == nil)) ||
					(alEqual(tst, alSym("else")) && alTruthy(xaCgKwFreeP("else", ctx, mod))) ||
					(alEqual(tst, alSym("otherwise")) && alTruthy(xaCgKwFreeP("otherwise", ctx, mod)))) {
					return nacc
				} else {
					return xaExprTypeCondLoop(alTail(cls), nacc, ctx, mod)
				}
			}
		}
	}
}

// Entry point to infer a uniform static result type for a `cond` expression.
func xaExprTypeCond(cls any, ctx any, mod any) any {
	if (cls == nil) {
		return 0
	} else {
		return xaExprTypeCondLoop(cls, -1, ctx, mod)
	}
}

// Flow-sensitive static expression type inferrer returning `1` (fixnum), type-name string, or `0` (dynamic/unknown).
func xaExprType(expr any, ctx any, mod any) any {
	if (expr == nil) {
		return 0
	} else if f64p(expr) {
		return "f64"
	} else if numberp(expr) {
		if alTruthy(xaFixnumFits(expr)) {
			return 1
		} else {
			return 0
		}
	} else if stringp(expr) {
		return "str"
	} else if symbolp(expr) {
		vname := alStr(expr)
		if (xaLexLookup(vname, xaFnctxXfcenv(ctx)) == nil) {
			return 0
		} else {
			hit := xaLexLookup(vname, xaFnctxXfcfix(ctx))
			if (hit == nil) {
				return 0
			} else {
				return hit
			}
		}
	} else if (pairp(expr) == nil) {
		return 0
	} else {
		hd := alHead(expr)
		if (symbolp(hd) == nil) {
			return 0
		} else {
			hname := alStr(hd)
			args := alTail(expr)
			if alEqual(hname, "quote") {
				if pairp(args) {
					return xaExprTypeQval(alHead(args))
				} else {
					return 0
				}
			} else if alEqual(hname, "__xa_vec_lit") {
				return "vec"
			} else if alEqual(hname, "if") {
				return xaExprTypeIf(args, ctx, mod)
			} else if alEqual(hname, "cond") {
				return xaExprTypeCond(args, ctx, mod)
			} else if (alEqual(hname, "progn") || alEqual(hname, "with-arena")) {
				if (args == nil) {
					return 0
				} else {
					return xaExprType(xaTypeLastExpr(args), ctx, mod)
				}
			} else if alEqual(hname, "__xa_uniq") {
				if pairp(alTail(args)) {
					return xaExprType(nth(1, args), ctx, mod)
				} else {
					return 0
				}
			} else if alEqual(hname, "let") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return 0
				} else {
					ctx2 := xaExprTypeBindLet(alHead(args), ctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), mod)
					return xaExprType(xaTypeLastExpr(alTail(args)), ctx2, mod)
				}
			} else if alEqual(hname, "let*") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return 0
				} else {
					ctx2 := xaExprTypeBindLetstar(alHead(args), ctx, mod)
					return xaExprType(xaTypeLastExpr(alTail(args)), ctx2, mod)
				}
			} else {
				return xaExprTypeCall(hname, args, ctx, mod)
			}
		}
	}
}

// Determine whether a builtin call is guaranteed to return a tagged fixnum (never promoting to a bignum).
func xaExprFixnumBuiltinP(hname any, args any, argc any, ctx any, mod any) any {
	if (alEqual(argc, 1) && (alEqual(hname, "string-length") || alEqual(hname, "len"))) {
		return true
	} else if (alEqual(argc, 1) && alEqual(hname, "char-code")) {
		return true
	} else if (alEqual(argc, 1) && alEqual(hname, "length")) {
		return true
	} else if (alEqual(argc, 1) && alEqual(hname, "vec-len")) {
		return true
	} else if (alEqual(argc, 1) &&
		(alEqual(hname, "map-len") ||
			alEqual(hname, "i64-vec-len") ||
			alEqual(hname, "f32-vec-len") ||
			alEqual(hname, "i32-vec-len") ||
			alEqual(hname, "u8-vec-len") ||
			alEqual(hname, "u8-vec-sum"))) {
		return true
	} else if (alEqual(argc, 2) &&
		(alEqual(hname, "char-code-at") ||
			alEqual(hname, "byte") ||
			alEqual(hname, "bytes-u32-at") ||
			alEqual(hname, "i32-vec-ref") ||
			alEqual(hname, "u8-vec-ref"))) {
		return true
	} else if (alEqual(argc, 2) && alEqual(hname, "at")) {
		return alEqual(xaExprTypeAt(args, ctx, mod), 1)
	} else if (alEqual(argc, 1) && alEqual(hname, "int")) {
		return alEqual(xaExprTypeInt(args, ctx, mod), 1)
	} else if (alEqual(argc, 3) && (alEqual(hname, "string-find") || alEqual(hname, "u8-vec-find"))) {
		return true
	} else if (alEqual(hname, "fx+") ||
		alEqual(hname, "fx-") ||
		alEqual(hname, "fx*") ||
		alEqual(hname, "fx/") ||
		alEqual(hname, "fxmod")) {
		return true
	} else if (alEqual(hname, "fxand") ||
		alEqual(hname, "fxor") ||
		alEqual(hname, "fxxor") ||
		alEqual(hname, "fxshl") ||
		alEqual(hname, "fxshr")) {
		return true
	} else if (alEqual(hname, "bytes-skip-ws") ||
		alEqual(hname, "bytes-scan-atom") ||
		alEqual(hname, "bytes-find-byte") ||
		alEqual(hname, "slice-len") ||
		alEqual(hname, "slice-ref") ||
		alEqual(hname, "f64-vec-len") ||
		alTruthy(nil)) {
		return true
	} else if (alEqual(hname, "f64->int") || alEqual(hname, "__xa_raw_i64_ref")) {
		return nil
	} else if (alEqual(argc, 2) && alEqual(hname, "/")) {
		return xaExprFixnumDivmodP(args, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "mod")) {
		return xaExprFixnumDivmodP(args, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "vec-ref") && numberp(nth(1, args)) && (nth(1, args) >= 1)) {
		return ((xaRawI64StructP(xaExprType(alHead(args), ctx, mod), mod) == nil) &&
			alEqual(xaExprTypeVecref(alHead(args), nth(1, args), ctx, mod), 1))
	} else {
		return alEqual(xaTypBuiltinRet(hname, argc), 1)
	}
}

// Predicate checking whether an expression is statically guaranteed to evaluate to a tagged fixnum.
func xaExprFixnumP(expr any, ctx any, mod any) any {
	if numberp(expr) {
		return xaFixnumFits(expr)
	} else if symbolp(expr) {
		return alEqual(xaLexLookup(alStr(expr), xaFnctxXfcfix(ctx)), 1)
	} else if (pairp(expr) == nil) {
		return nil
	} else {
		hd := alHead(expr)
		if (symbolp(hd) == nil) {
			return nil
		} else {
			hname := alStr(hd)
			if alEqual(hname, "quote") {
				return xaExprFixnumQvalP(nth(1, expr))
			} else if (alEqual(hname, "if") ||
				alEqual(hname, "cond") ||
				alEqual(hname, "let") ||
				alEqual(hname, "let*") ||
				alEqual(hname, "progn") ||
				alEqual(hname, "with-arena") ||
				alEqual(hname, "__xa_uniq")) {
				return alEqual(xaExprType(expr, ctx, mod), 1)
			} else if ((xaLexLookup(hname, xaFnctxXfcenv(ctx)) == nil) == nil) {
				return nil
			} else if alTruthy(xaSbHasP(hname, xaCmodXcmfuns(mod))) {
				return (alEqual(xaTypFnRet(hname, mod), 1) && (xaFnReturnsRawI64P(hname, mod) == nil))
			} else {
				hname_2 := xaBiName(hname)
				if (xaBuiltinInfo(hname_2) == nil) {
					return nil
				} else {
					args := alTail(expr)
					return xaExprFixnumBuiltinP(hname_2, args, xaListLen(args), ctx, mod)
				}
			}
		}
	}
}

// Check whether a quoted datum is a number that fits within the tagged fixnum range.
func xaExprFixnumQvalP(qv any) any {
	if numberp(qv) {
		return xaFixnumFits(qv)
	} else {
		return nil
	}
}

// Prove `(/ a d)` or `(mod a d)` stays a fixnum when `a` is a fixnum and `d` is a positive 32-bit integer literal.
func xaExprFixnumDivmodP(args any, ctx any, mod any) any {
	d := nth(1, args)
	if (numberp(d) == nil) {
		return nil
	} else if ((d < 1) || (d > 2147483647)) {
		return nil
	} else {
		return xaExprFixnumP(alHead(args), ctx, mod)
	}
}

// Compute the static type entry to record for a new binding, conservatively returning `0` for boxed or mutable variables.
func xaFixFlag(isbox any, ismut any, rhs any, ctx any, mod any) any {
	if (alTruthy(isbox) || alTruthy(ismut)) {
		return 0
	} else {
		return xaExprType(rhs, ctx, mod)
	}
}

// Map callee-saved register ids (`rbx`=3, `r14`=14, `r15`=15) to their 3-bit liveness bitmask positions.
func xaO2RegBit(r int64) int64 {
	if alEqual(r, 3) {
		return 1
	} else if alEqual(r, 14) {
		return 2
	} else if alEqual(r, 15) {
		return 4
	} else {
		return 0
	}
}

// Membership test for an integer register id in a list.
func xaIntInListP(x int64, xs XaCompExprRegList) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), x) {
		return true
	} else {
		return xaIntInListP(x, alTail(xs))
	}
}

// Compute the bitmask of callee-saved registers (`rbx`/`r14`/`r15`) holding lexical variables still referenced in remaining expressions.
func xaO2LiveRegMask(env any, remexprs any, seen any, mask any) any {
	if (env == nil) {
		return mask
	} else if alEqual(mask, 7) {
		return 7
	} else {
		ent := alHead(env)
		vname := alHead(ent)
		if (stringp(vname) == nil) {
			loc := alTail(ent)
			if alEqual(alHead(loc), 0) {
				return xaO2LiveRegMask(alTail(env), remexprs, seen, (mask | xaO2RegBit(nth(1, loc))))
			} else {
				return xaO2LiveRegMask(alTail(env), remexprs, seen, mask)
			}
		} else if ((xaAvlGet(vname, seen) == nil) == nil) {
			return xaO2LiveRegMask(alTail(env), remexprs, seen, mask)
		} else {
			nseen := xaAvlPut(vname, true, seen)
			loc := alTail(ent)
			if alEqual(alHead(loc), 0) {
				bit := xaO2RegBit(nth(1, loc))
				if ((!(alEqual(bit, 0))) && alTruthy(xaExprsUseVarP(remexprs, vname))) {
					return xaO2LiveRegMask(alTail(env), remexprs, nseen, (mask | bit))
				} else {
					return xaO2LiveRegMask(alTail(env), remexprs, nseen, mask)
				}
			} else {
				return xaO2LiveRegMask(alTail(env), remexprs, nseen, mask)
			}
		}
	}
}

// Append callee-saved registers not present in the live bitmask to the available free-register pool.
func xaO2AddDeadRegs(cands XaCompExprRegList, mask int64, freeregs XaCompExprRegList, acc XaCompExprRegList) XaCompExprRegList {
	if (cands == nil) {
		return xaAppendFast(freeregs, reverse(acc))
	} else {
		r := alHead(cands)
		bit := xaO2RegBit(r)
		if (alEqual((mask & bit), 0) && (xaIntInListP(r, freeregs) == nil)) {
			return xaO2AddDeadRegs(alTail(cands), mask, freeregs, alCons(r, acc))
		} else {
			return xaO2AddDeadRegs(alTail(cands), mask, freeregs, acc)
		}
	}
}

// Reclaim dead callee-saved registers for reuse in `-O2` tail-position `let` bindings, respecting an already-claimed mask.
func xaO2ReclaimTailRegsMask(env any, freeregs any, remexprs any, initmask any) any {
	mask := xaO2LiveRegMask(env, remexprs, nil, initmask)
	if alEqual(mask, 7) {
		return freeregs
	} else {
		return xaO2AddDeadRegs([]any{3, 14, 15}, mask, freeregs, nil)
	}
}

// Reclaim dead callee-saved registers with an empty initial reserved mask.
func xaO2ReclaimTailRegs(env any, freeregs any, remExprs any) any {
	return xaO2ReclaimTailRegsMask(env, freeregs, remExprs, 0)
}

// Collect the register bitmask already assigned to earlier bindings in an in-progress `let` accumulator.
func xaO2AccRegMask(acc any, mask any) any {
	if (acc == nil) {
		return mask
	} else {
		loc := nth(1, alHead(acc))
		if alEqual(alHead(loc), 0) {
			return xaO2AccRegMask(alTail(acc), (mask | xaO2RegBit(nth(1, loc))))
		} else {
			return xaO2AccRegMask(alTail(acc), mask)
		}
	}
}

// Extract the RHS expressions from a list of `let` binding pairs for liveness and call-free analysis.
func xaBndsRhss(bnds any, acc any) any {
	if (bnds == nil) {
		return reverse(acc)
	} else {
		return xaBndsRhss(alTail(bnds), alCons(nth(1, alHead(bnds)), acc))
	}
}

// Return a copy of the function context with an updated free callee-saved register list.
func xaCtxWithFreeregs(ctx any, freeregs any) any {
	return xaFnctxUpd(ctx, _freeregs, freeregs)
}

// Return a copy of the function context with an updated lexical environment alist.
func xaCtxWithEnv(ctx any, env any) any {
	return xaFnctxUpd(ctx, _env, env)
}

// Check whether every field type in a struct descriptor is `f64`.
func xaAllEqF64P(ts any) any {
	if (ts == nil) {
		return true
	} else if alEqual(alHead(ts), "f64") {
		return xaAllEqF64P(alTail(ts))
	} else {
		return nil
	}
}

// Predicate identifying non-generic structs with 1-6 all-`f64` fields eligible for unboxed raw-f64 representation.
func xaRawF64StructP(sname any, mod any) any {
	if ((stringp(sname) == nil) || alTruthy(xaTypStructGenericP(sname, mod))) {
		return nil
	} else {
		rec := xaTypStructRec(sname, mod)
		if (rec == nil) {
			return nil
		} else {
			nf := alHead(rec)
			if ((nf >= 1) && (nf <= 6)) {
				return xaAllEqF64P(alTail(rec))
			} else {
				return nil
			}
		}
	}
}

// Check whether every field type in a struct descriptor is fixnum (`1`) or `i64`.
func xaAllEqI64P(ts any) any {
	if (ts == nil) {
		return true
	} else if (alEqual(alHead(ts), 1) || alEqual(alHead(ts), "i64")) {
		return xaAllEqI64P(alTail(ts))
	} else {
		return nil
	}
}

// Predicate identifying non-generic structs with 1-6 all-`i64` fields eligible for unboxed raw-i64 representation.
func xaRawI64StructP(sname any, mod any) any {
	if ((stringp(sname) == nil) || alTruthy(xaTypStructGenericP(sname, mod))) {
		return nil
	} else {
		rec := xaTypStructRec(sname, mod)
		if (rec == nil) {
			return nil
		} else {
			nf := alHead(rec)
			if ((nf >= 1) && (nf <= 6)) {
				return xaAllEqI64P(alTail(rec))
			} else {
				return nil
			}
		}
	}
}

// Check whether a struct type uses either the raw all-f64 or raw all-i64 unboxed heap layout.
func xaRawStructP(sname any, mod any) any {
	return alOr(xaRawF64StructP(sname, mod), func() any { return xaRawI64StructP(sname, mod) })
}

// Check whether a type name denotes a registered algebraic data type (`data`).
func xaAdtTypeP(ty any, mod any) any {
	if stringp(ty) {
		return ((xaTypDataRec(ty, mod) == nil) == nil)
	} else {
		return nil
	}
}

// Check whether a type is a tagged vector-backed aggregate (ADT or non-raw struct) supporting inline vector length/field ops.
func xaBoxedVecTypeP(ty any, mod any) any {
	if (stringp(ty) == nil) {
		return nil
	} else if alTruthy(xaAdtTypeP(ty, mod)) {
		return true
	} else {
		return (numberp(xaTypStructNf(ty, mod)) && (xaRawStructP(ty, mod) == nil))
	}
}

// Check whether any active lexical binding in an environment currently occupies a specific register.
func xaEnvUsesRegP(env any, r any) any {
	if (env == nil) {
		return nil
	} else {
		loc := alTail(alHead(env))
		if (alEqual(alHead(loc), 0) && alEqual(nth(1, loc), r)) {
			return true
		} else {
			return xaEnvUsesRegP(alTail(env), r)
		}
	}
}

// Compare two lexical location tuples `(kind index extra)` for equality.
func xaLocEqP(l1 any, l2 any) any {
	return (alEqual(alHead(l1), alHead(l2)) &&
		alEqual(nth(1, l1), nth(1, l2)) &&
		alEqual(nth(2, l1), nth(2, l2)))
}

// Pick the first unused caller-saved scratch register from `r8`, `r9`, `r11` for a call-free `-O2` binding.
func xaO2PickScratchReg(env any) any {
	if (xaEnvUsesRegP(env, 8) == nil) {
		return 8
	} else if (xaEnvUsesRegP(env, 9) == nil) {
		return 9
	} else if (xaEnvUsesRegP(env, 11) == nil) {
		return 11
	} else {
		return nil
	}
}

// Check whether an expression is a non-negative fixnum literal (used to know whether `char-code-at` needs dynamic register `r8`).
func xaO2NonnegFixlitP(expr any) any {
	return alAnd(
		numberp(expr),
		func() any {
			return alAnd((expr >= 0), func() any { return xaFixnumFits(expr) })
		},
	)
}

// Tag worklist `(expr . ctx)` items as non-tail for the extended call-free/self-TCO analyzer.
func xaO2CfWrapNontail(items any, rem any) any {
	if (items == nil) {
		return rem
	} else {
		it := alHead(items)
		return xaO2CfWrapNontail(alTail(items), alCons([]any{alHead(it), alTail(it), nil}, rem))
	}
}

// Push a list of non-tail expressions onto the extended call-free analysis worklist.
func xaO2Cf2PushNontail(es any, ctx any, wl any) any {
	if (es == nil) {
		return wl
	} else {
		return xaO2Cf2PushNontail(alTail(es), ctx, alCons([]any{alHead(es), ctx, nil}, wl))
	}
}

// Push an expression sequence onto the extended call-free worklist, preserving tail flag only on the final expression.
func xaO2Cf2PushSeq(es any, ctx any, tail any, wl any) any {
	if (es == nil) {
		return wl
	} else if (alTail(es) == nil) {
		return alCons([]any{alHead(es), ctx, tail}, wl)
	} else {
		return xaO2Cf2PushSeq(alTail(es), ctx, tail, alCons([]any{alHead(es), ctx, nil}, wl))
	}
}

// Push parallel `let` binding RHS expressions as non-tail items onto the extended call-free worklist.
func xaO2Cf2PushBnds(bnds any, ctx any, wl any) any {
	if (bnds == nil) {
		return alCons(true, wl)
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (symbolp(alHead(b)) == nil) || (pairp(alTail(b)) == nil)) {
			return nil
		} else {
			return xaO2Cf2PushBnds(alTail(bnds), ctx, alCons([]any{nth(1, b), ctx, nil}, wl))
		}
	}
}

// Walk `let*` bindings for extended call-free analysis, threading inferred types while queuing each RHS.
func xaO2Cf2LetstarStep(bnds any, curctx any, mod any, wl any) any {
	if (bnds == nil) {
		return alCons(curctx, wl)
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (symbolp(alHead(b)) == nil) || (pairp(alTail(b)) == nil)) {
			return nil
		} else {
			vn := alStr(alHead(b))
			ismut := ((xaAvlGet(vn, xaFnctxXfcmut(curctx)) == nil) == nil)
			vt := func() any { if alTruthy(ismut) { return 0 }; return xaExprType(nth(1, b), curctx, mod) }()
			nenv := alCons(alCons(vn, []any{0, 0, 0}), xaFnctxXfcenv(curctx))
			nfix := alCons(alCons(vn, vt), xaFnctxXfcfix(curctx))
			nctx := xaCtxWithFix(xaCtxWithEnv(curctx, nenv), nfix)
			return xaO2Cf2LetstarStep(alTail(bnds), nctx, mod, alCons([]any{nth(1, b), curctx, nil}, wl))
		}
	}
}

// Queue all tests and clause bodies of a `cond` expression onto the extended call-free worklist.
func xaO2Cf2CondLoop(cls any, ctx any, tail any, wl any) any {
	if (cls == nil) {
		return alCons(true, wl)
	} else if (pairp(cls) == nil) {
		return nil
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			tst := alHead(cl)
			isdef := xaCondIsDefaultP(tst, xaLexLookup("t", xaFnctxXfcenv(ctx)))
			wl1 := func() any { if alTruthy(isdef) { return wl }; return alCons([]any{tst, ctx, nil}, wl) }()
			return xaO2Cf2CondLoop(alTail(cls), ctx, tail, xaO2Cf2PushSeq(alTail(cl), ctx, tail, wl1))
		}
	}
}

// Validate that a `case` form uses only immediate/symbol datums and queue its clause bodies for extended call-free analysis.
func xaO2Cf2CaseLoop(cls any, ctx any, tail any, wl any) any {
	if (cls == nil) {
		return alCons(true, wl)
	} else if (pairp(cls) == nil) {
		return nil
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			hd := alHead(cl)
			if alTruthy(xaCaseIsDefHeadP(hd)) {
				return xaO2Cf2CaseLoop(alTail(cls), ctx, tail, xaO2Cf2PushSeq(alTail(cl), ctx, tail, wl))
			} else if (xaO2CfCaseDatumsP(xaCaseNormDatums(hd)) == nil) {
				return nil
			} else {
				return xaO2Cf2CaseLoop(alTail(cls), ctx, tail, xaO2Cf2PushSeq(alTail(cl), ctx, tail, wl))
			}
		}
	}
}

// Check whether a builtin compiles without clobbering caller-saved scratch registers, flagging `'dyn-cca` when `r8` is needed.
func xaO2Cf2Builtin(hname any, args any, argc any, ctx any, mod any, allowcca any, mode any, rem any) any {
	br := xaO2CfBuiltinP(hname, args, argc, ctx, mod, nil)
	if ((br == nil) == nil) {
		return alCons(mode, xaO2CfWrapNontail(alTail(br), rem))
	} else if (alTruthy(allowcca) &&
		alEqual(argc, 2) &&
		(alEqual(hname, "byte") || alEqual(hname, "char-code-at") || alEqual(hname, "at")) &&
		alEqual(xaExprType(alHead(args), ctx, mod), "str") &&
		alTruthy(xaExprFixnumP(nth(1, args), ctx, mod))) {
		nmode := func() any { if alTruthy(xaO2NonnegFixlitP(nth(1, args))) { return mode }; return alSym("dyn-cca") }()
		return alCons(nmode, alCons([]any{alHead(args), ctx, nil}, alCons([]any{nth(1, args), ctx, nil}, rem)))
	} else {
		return nil
	}
}

// Check whether any binding in a `let`/`let*` list requires a heap-allocated mutable/captured cell.
func xaBndsAnyBoxedP(bnds any, boxed any) any {
	if ((bnds == nil) || (boxed == nil)) {
		return nil
	} else if (pairp(bnds) == nil) {
		return true
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (symbolp(alHead(b)) == nil)) {
			return true
		} else if ((xaAvlGet(alStr(alHead(b)), boxed) == nil) == nil) {
			return true
		} else {
			return xaBndsAnyBoxedP(alTail(bnds), boxed)
		}
	}
}

// Check whether any accumulated `let` binding requires heap boxing.
func xaAccAnyBoxedP(acc any, boxed any) any {
	if ((acc == nil) || (boxed == nil)) {
		return nil
	} else if ((xaAvlGet(alHead(alHead(acc)), boxed) == nil) == nil) {
		return true
	} else {
		return xaAccAnyBoxedP(alTail(acc), boxed)
	}
}

// Extended call-free worklist analyzer proving a region (including self tail-loops) makes no runtime calls that clobber scratch regs.
func xaO2CfExtLoop(wl any, selffn any, allowcca any, mod any, mode any) any {
	if (wl == nil) {
		return mode
	} else {
		item := alHead(wl)
		rem := alTail(wl)
		expr := nth(0, item)
		ctx := nth(1, item)
		tail := nth(2, item)
		if ((expr == nil) || numberp(expr) || stringp(expr)) {
			return xaO2CfExtLoop(rem, selffn, allowcca, mod, mode)
		} else if symbolp(expr) {
			loc := xaLexLookup(alStr(expr), xaFnctxXfcenv(ctx))
			if (((loc == nil) == nil) && alEqual(alHead(loc), 3)) {
				return nil
			} else {
				return xaO2CfExtLoop(rem, selffn, allowcca, mod, mode)
			}
		} else if (pairp(expr) == nil) {
			return xaO2CfExtLoop(rem, selffn, allowcca, mod, mode)
		} else {
			hd := alHead(expr)
			if (symbolp(hd) == nil) {
				return nil
			} else {
				hname := alStr(hd)
				args := alTail(expr)
				if (alEqual(hname, "quote") || alEqual(hname, "__xa_vec_lit")) {
					return xaO2CfExtLoop(rem, selffn, allowcca, mod, mode)
				} else if alEqual(hname, "__xa_uniq") {
					return xaO2CfExtLoop(
						func() any { if pairp(alTail(args)) { return alCons([]any{nth(1, args), ctx, tail}, rem) }; return rem }(),
						selffn,
						allowcca,
						mod,
						mode,
					)
				} else if (alEqual(hname, "and") || alEqual(hname, "or") || alEqual(hname, "progn")) {
					return xaO2CfExtLoop(xaO2Cf2PushSeq(args, ctx, tail, rem), selffn, allowcca, mod, mode)
				} else if alEqual(hname, "if") {
					argc := xaListLen(args)
					if ((argc < 2) || (argc > 3)) {
						return nil
					} else {
						ctxThn := xaNarrowCtxForTest(alHead(args), ctx, mod)
						wl1 := alCons([]any{alHead(args), ctx, nil}, alCons([]any{nth(1, args), ctxThn, tail}, rem))
						wl2 := func() any { if alEqual(argc, 3) { return alCons([]any{nth(2, args), ctx, tail}, wl1) }; return wl1 }()
						return xaO2CfExtLoop(wl2, selffn, allowcca, mod, mode)
					}
				} else if alEqual(hname, "let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						alTruthy(xaBndsAnyBoxedP(alHead(args), xaFnctxXfcboxed(ctx)))) {
						return nil
					} else {
						pr := xaO2Cf2PushBnds(alHead(args), ctx, rem)
						if (pr == nil) {
							return nil
						} else {
							ctx2 := xaExprTypeBindLet(alHead(args), ctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), mod)
							return xaO2CfExtLoop(xaO2Cf2PushSeq(alTail(args), ctx2, tail, alTail(pr)), selffn, allowcca, mod, mode)
						}
					}
				} else if alEqual(hname, "let*") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						alTruthy(xaBndsAnyBoxedP(alHead(args), xaFnctxXfcboxed(ctx)))) {
						return nil
					} else {
						pr := xaO2Cf2LetstarStep(alHead(args), ctx, mod, rem)
						if (pr == nil) {
							return nil
						} else {
							return xaO2CfExtLoop(
								xaO2Cf2PushSeq(alTail(args), alHead(pr), tail, alTail(pr)),
								selffn,
								allowcca,
								mod,
								mode,
							)
						}
					}
				} else if alEqual(hname, "cond") {
					pr := xaO2Cf2CondLoop(args, ctx, tail, rem)
					if (pr == nil) {
						return nil
					} else {
						return xaO2CfExtLoop(alTail(pr), selffn, allowcca, mod, mode)
					}
				} else if alEqual(hname, "case") {
					if (pairp(args) == nil) {
						return nil
					} else {
						pr := xaO2Cf2CaseLoop(alTail(args), ctx, tail, alCons([]any{alHead(args), ctx, nil}, rem))
						if (pr == nil) {
							return nil
						} else {
							return xaO2CfExtLoop(alTail(pr), selffn, allowcca, mod, mode)
						}
					}
				} else if (alEqual(hname, "values") &&
					alEqual(tail, true) &&
					(xaListLen(args) <= 8) &&
					(xaLexLookup("values", xaFnctxXfcenv(ctx)) == nil)) {
					return xaO2CfExtLoop(xaO2Cf2PushNontail(args, ctx, rem), selffn, allowcca, mod, mode)
				} else {
					argc := xaListLen(args)
					if ((alLen(selffn) > 0) &&
						alEqual(hname, selffn) &&
						alEqual(tail, true) &&
						(xaLexLookup(hname, xaFnctxXfcenv(ctx)) == nil) &&
						alEqual(argc, xaListLen(xaFnctxXfcparams(ctx)))) {
						return xaO2CfExtLoop(xaO2Cf2PushNontail(args, ctx, rem), selffn, allowcca, mod, mode)
					} else if (alEqual(tail, true) &&
						alEqual(xaFnctxXfcinlinedepth(ctx), 0) &&
						alEqual(xaCgArenaDepth(ctx), 0) &&
						(xaCmodXcmprof(mod) == nil) &&
						(xaFnctxXfcleaf(ctx) == nil) &&
						(xaLexLookup(hname, xaFnctxXfcenv(ctx)) == nil) &&
						alTruthy(func() any {
							frec := xaSbGetVal(hname, xaCmodXcmfuns(mod))
							return ((!(frec == nil)) &&
								alEqual(argc, nth(1, frec)) &&
								(xaO2FnF64abiP(hname, mod) == nil) &&
								(alEqual(xaCmodDeclaredRetcnt(hname, mod), 1) || (xaSbGet(hname, xaCmodXcminline(mod)) == nil)))
						}())) {
						return xaO2CfExtLoop(xaO2Cf2PushNontail(args, ctx, rem), selffn, allowcca, mod, mode)
					} else if (xaUnshadowedBuiltinP(hname, ctx, mod) == nil) {
						return nil
					} else {
						br := xaO2Cf2Builtin(hname, args, argc, ctx, mod, allowcca, mode, rem)
						if (br == nil) {
							return nil
						} else {
							return xaO2CfExtLoop(alTail(br), selffn, allowcca, mod, alHead(br))
						}
					}
				}
			}
		}
	}
}

// Return the extended register pool (`rbx/r14/r15` plus caller-saved `r11/r9/[r8]`) safe to allocate in a call-free self-TCO loop.
func xaO2CfLoopExtRegs(fname any, body any, ctx any, mod any) any {
	res := xaO2CfExtLoop(xaO2Cf2PushSeq(body, ctx, true, nil), fname, true, mod, alSym("safe"))
	if (res == nil) {
		return nil
	} else if alEqual(res, alSym("dyn-cca")) {
		return []any{3, 14, 15, 11, 9}
	} else {
		return []any{3, 14, 15, 11, 9, 8}
	}
}

// Push expressions with a shared context onto the basic call-free analysis worklist.
func xaO2CfPushList[A any, B any](es []A, ctx B, wl XaCompExprPairList[A, B]) XaCompExprPairList[A, B] {
	if (es == nil) {
		return wl
	} else {
		return xaO2CfPushList(alTail(es), ctx, alCons(alCons(alHead(es), ctx), wl))
	}
}

// Push `let` binding RHS expressions onto the basic call-free analysis worklist.
func xaO2CfPushBnds(bnds any, ctx any, wl any) any {
	if (bnds == nil) {
		return alCons(true, wl)
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (symbolp(alHead(b)) == nil) || (pairp(alTail(b)) == nil)) {
			return nil
		} else {
			return xaO2CfPushBnds(alTail(bnds), ctx, alCons(alCons(nth(1, b), ctx), wl))
		}
	}
}

// Thread static types through `let*` bindings while queuing RHS forms for basic call-free analysis.
func xaO2CfLetstarStep(bnds any, curctx any, mod any, wl any) any {
	if (bnds == nil) {
		return alCons(curctx, wl)
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (symbolp(alHead(b)) == nil) || (pairp(alTail(b)) == nil)) {
			return nil
		} else {
			vn := alStr(alHead(b))
			ismut := ((xaAvlGet(vn, xaFnctxXfcmut(curctx)) == nil) == nil)
			vt := func() any { if alTruthy(ismut) { return 0 }; return xaExprType(nth(1, b), curctx, mod) }()
			nenv := alCons(alCons(vn, []any{0, 0, 0}), xaFnctxXfcenv(curctx))
			nfix := alCons(alCons(vn, vt), xaFnctxXfcfix(curctx))
			nctx := xaCtxWithFix(xaCtxWithEnv(curctx, nenv), nfix)
			return xaO2CfLetstarStep(alTail(bnds), nctx, mod, alCons(alCons(nth(1, b), curctx), wl))
		}
	}
}

// Queue non-default `cond` tests and clause bodies onto the basic call-free analysis worklist.
func xaO2CfCondLoop(cls any, ctx any, wl any) any {
	if (cls == nil) {
		return alCons(true, wl)
	} else if (pairp(cls) == nil) {
		return nil
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			tst := alHead(cl)
			isdef := xaCondIsDefaultP(tst, xaLexLookup("t", xaFnctxXfcenv(ctx)))
			wl1 := func() any { if alTruthy(isdef) { return wl }; return alCons(alCons(tst, ctx), wl) }()
			return xaO2CfCondLoop(alTail(cls), ctx, xaO2CfPushList(alTail(cl), ctx, wl1))
		}
	}
}

// Verify that all `case` datums are nil, symbols, or fixnums so comparison needs no runtime helper call.
func xaO2CfCaseDatumsP(ds any) any {
	if (ds == nil) {
		return true
	} else if (pairp(ds) == nil) {
		return nil
	} else {
		d := alHead(ds)
		if ((d == nil) || symbolp(d) || (numberp(d) && alTruthy(xaFixnumFits(d)))) {
			return xaO2CfCaseDatumsP(alTail(ds))
		} else {
			return nil
		}
	}
}

// Validate `case` datums and queue clause bodies for basic call-free analysis.
func xaO2CfCaseLoop(cls any, ctx any, wl any) any {
	if (cls == nil) {
		return alCons(true, wl)
	} else if (pairp(cls) == nil) {
		return nil
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return nil
		} else {
			hd := alHead(cl)
			if alTruthy(xaCaseIsDefHeadP(hd)) {
				return xaO2CfCaseLoop(alTail(cls), ctx, xaO2CfPushList(alTail(cl), ctx, wl))
			} else if (xaO2CfCaseDatumsP(xaCaseNormDatums(hd)) == nil) {
				return nil
			} else {
				return xaO2CfCaseLoop(alTail(cls), ctx, xaO2CfPushList(alTail(cl), ctx, wl))
			}
		}
	}
}

// Recognize fixnum arithmetic, comparison, and bitwise builtins that emit inline instructions with no runtime calls.
func xaO2CfFxopP(hname any, argc any) any {
	if (alEqual(hname, "fx-") && (alEqual(argc, 1) || alEqual(argc, 2))) {
		return true
	} else if (!(alEqual(argc, 2))) {
		return nil
	} else {
		return (alEqual(hname, "fx+") ||
			alEqual(hname, "fx*") ||
			alEqual(hname, "fx<") ||
			alEqual(hname, "fx<=") ||
			alEqual(hname, "fx>") ||
			alEqual(hname, "fx>=") ||
			alEqual(hname, "fx=") ||
			alEqual(hname, "fxand") ||
			alEqual(hname, "fxor") ||
			alEqual(hname, "fxxor") ||
			alEqual(hname, "fxshl") ||
			alEqual(hname, "fxshr"))
	}
}

// Recognize inline type-predicate builtins that never emit runtime calls.
func xaO2CfPredP(hname any) any {
	return (alEqual(hname, "null") ||
		alEqual(hname, "not") ||
		alEqual(hname, "pairp") ||
		alEqual(hname, "symbolp") ||
		alEqual(hname, "stringp") ||
		alEqual(hname, "numberp") ||
		alEqual(hname, "vecp") ||
		alEqual(hname, "mapp") ||
		alEqual(hname, "slicep") ||
		alEqual(hname, "f64p") ||
		alEqual(hname, "f64-vecp") ||
		alEqual(hname, "i64-vecp") ||
		alEqual(hname, "f32-vecp") ||
		alEqual(hname, "i32-vecp") ||
		alEqual(hname, "u8-vecp"))
}

// Queue arguments of a fixnum builtin for call-free analysis, unwrapping zero-call terminal typed `i64-vec` loads.
func xaO2CfPushFxargs(args any, argc any, ctx any, mod any, wl any) any {
	if alEqual(argc, 1) {
		e1 := alHead(args)
		if alTruthy(xaO2TypedI64vecrefP(e1, ctx, mod)) {
			return xaO2CfPushList(alTail(e1), ctx, wl)
		} else {
			return alCons(alCons(e1, ctx), wl)
		}
	} else {
		e1 := alHead(args)
		e2 := nth(1, args)
		wl1 := func() any { if alTruthy(xaO2TypedI64vecrefP(e2, ctx, mod)) { return xaO2CfPushList(alTail(e2), ctx, wl) }; return alCons(alCons(e2, ctx), wl) }()
		if (alTruthy(xaAtomInP(e2, ctx)) && alTruthy(xaO2TypedI64vecrefP(e1, ctx, mod))) {
			return xaO2CfPushList(alTail(e1), ctx, wl1)
		} else {
			return alCons(alCons(e1, ctx), wl1)
		}
	}
}

// Check whether a builtin call compiles completely inline (call-free) under current inferred argument types.
func xaO2CfBuiltinP(hname any, args any, argc any, ctx any, mod any, wl any) any {
	if alTruthy(xaO2CfFxopP(hname, argc)) {
		return alCons(true, xaO2CfPushFxargs(args, argc, ctx, mod, wl))
	} else if alTruthy(xaO2TypedPvecrefP(hname, args, argc, ctx, mod)) {
		return alCons(true, xaO2CfPushList(args, ctx, wl))
	} else if (alEqual(argc, 2) && alEqual(hname, "eq")) {
		return alCons(true, xaO2CfPushList(args, ctx, wl))
	} else if (alEqual(argc, 1) && alTruthy(xaO2CfPredP(hname))) {
		return alCons(true, xaO2CfPushList(args, ctx, wl))
	} else if (alEqual(argc, 1) && alEqual(hname, "string-length")) {
		if alEqual(xaExprType(alHead(args), ctx, mod), "str") {
			return alCons(true, alCons(alCons(alHead(args), ctx), wl))
		} else {
			return nil
		}
	} else if (alEqual(argc, 1) && alEqual(hname, "vec-len")) {
		vt := xaExprType(alHead(args), ctx, mod)
		if alTruthy(xaBoxedVecTypeP(vt, mod)) {
			return alCons(true, alCons(alCons(alHead(args), ctx), wl))
		} else {
			return nil
		}
	} else if (alEqual(argc, 1) && alEqual(hname, "i64-vec-len")) {
		if alEqual(xaExprType(alHead(args), ctx, mod), "i64-vec") {
			return alCons(true, alCons(alCons(alHead(args), ctx), wl))
		} else {
			return nil
		}
	} else if (alEqual(argc, 1) && alEqual(hname, "f32-vec-len")) {
		if alEqual(xaExprType(alHead(args), ctx, mod), "f32-vec") {
			return alCons(true, alCons(alCons(alHead(args), ctx), wl))
		} else {
			return nil
		}
	} else if (alEqual(argc, 1) && alEqual(hname, "i32-vec-len")) {
		if alEqual(xaExprType(alHead(args), ctx, mod), "i32-vec") {
			return alCons(true, alCons(alCons(alHead(args), ctx), wl))
		} else {
			return nil
		}
	} else if (alEqual(argc, 1) && alEqual(hname, "u8-vec-len")) {
		if alEqual(xaExprType(alHead(args), ctx, mod), "u8-vec") {
			return alCons(true, alCons(alCons(alHead(args), ctx), wl))
		} else {
			return nil
		}
	} else if (alEqual(argc, 1) && alEqual(hname, "len")) {
		xt := xaExprType(alHead(args), ctx, mod)
		if (alEqual(xt, "str") ||
			alEqual(xt, "i64-vec") ||
			alEqual(xt, "f32-vec") ||
			alEqual(xt, "i32-vec") ||
			alEqual(xt, "u8-vec") ||
			alTruthy(xaBoxedVecTypeP(xt, mod))) {
			return alCons(true, alCons(alCons(alHead(args), ctx), wl))
		} else {
			return nil
		}
	} else if (alEqual(argc, 1) && (alEqual(hname, "car") || alEqual(hname, "cdr"))) {
		if alEqual(xaExprType(alHead(args), ctx, mod), "pair") {
			return alCons(true, alCons(alCons(alHead(args), ctx), wl))
		} else {
			return nil
		}
	} else if (alEqual(argc, 2) && (alEqual(hname, "vec-ref") || alEqual(hname, "at"))) {
		vt := xaExprType(alHead(args), ctx, mod)
		nf := func() any { if stringp(vt) { return xaTypStructNf(vt, mod) }; return nil }()
		if ((numberp(nf) &&
				(xaRawStructP(vt, mod) == nil) &&
				numberp(nth(1, args)) &&
				(nth(1, args) >= 0) &&
				(nth(1, args) <= nf)) ||
			(alTruthy(xaAdtTypeP(vt, mod)) && alEqual(nth(1, args), 0))) {
			return alCons(true, alCons(alCons(alHead(args), ctx), wl))
		} else {
			return nil
		}
	} else if (alTruthy(xaCmodO2P(mod)) && alEqual(argc, 2) && alEqual(hname, "bytes-u32-at")) {
		return alCons(true, xaO2CfPushList(args, ctx, wl))
	} else if (alEqual(argc, 2) &&
		(alEqual(hname, "<") ||
			alEqual(hname, "<=") ||
			alEqual(hname, ">") ||
			alEqual(hname, ">=") ||
			alEqual(hname, "=")) &&
		alTruthy(xaExprFixnumP(alHead(args), ctx, mod)) &&
		alTruthy(xaExprFixnumP(nth(1, args), ctx, mod))) {
		return alCons(true, xaO2CfPushList(args, ctx, wl))
	} else {
		return nil
	}
}

// Worklist analyzer verifying an expression subtree emits zero function or runtime-helper calls.
func xaO2CallfreeLoop(wl any, mod any) any {
	if (wl == nil) {
		return true
	} else {
		item := alHead(wl)
		rem := alTail(wl)
		expr := alHead(item)
		ctx := alTail(item)
		if ((expr == nil) || numberp(expr) || stringp(expr)) {
			return xaO2CallfreeLoop(rem, mod)
		} else if symbolp(expr) {
			loc := xaLexLookup(alStr(expr), xaFnctxXfcenv(ctx))
			if (((loc == nil) == nil) && alEqual(alHead(loc), 3)) {
				return nil
			} else {
				return xaO2CallfreeLoop(rem, mod)
			}
		} else if (pairp(expr) == nil) {
			return xaO2CallfreeLoop(rem, mod)
		} else {
			hd := alHead(expr)
			if (symbolp(hd) == nil) {
				return nil
			} else {
				hname := alStr(hd)
				args := alTail(expr)
				if (alEqual(hname, "quote") || alEqual(hname, "__xa_vec_lit")) {
					return xaO2CallfreeLoop(rem, mod)
				} else if alEqual(hname, "__xa_uniq") {
					return xaO2CallfreeLoop(
						func() any { if pairp(alTail(args)) { return alCons(alCons(nth(1, args), ctx), rem) }; return rem }(),
						mod,
					)
				} else if (alEqual(hname, "and") || alEqual(hname, "or") || alEqual(hname, "progn")) {
					return xaO2CallfreeLoop(xaO2CfPushList(args, ctx, rem), mod)
				} else if alEqual(hname, "if") {
					argc := xaListLen(args)
					if ((argc < 2) || (argc > 3)) {
						return nil
					} else {
						ctxThn := xaNarrowCtxForTest(alHead(args), ctx, mod)
						wl1 := alCons(alCons(alHead(args), ctx), alCons(alCons(nth(1, args), ctxThn), rem))
						wl2 := func() any { if alEqual(argc, 3) { return alCons(alCons(nth(2, args), ctx), wl1) }; return wl1 }()
						return xaO2CallfreeLoop(wl2, mod)
					}
				} else if alEqual(hname, "let") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						alTruthy(xaBndsAnyBoxedP(alHead(args), xaFnctxXfcboxed(ctx)))) {
						return nil
					} else {
						pr := xaO2CfPushBnds(alHead(args), ctx, rem)
						if (pr == nil) {
							return nil
						} else {
							ctx2 := xaExprTypeBindLet(alHead(args), ctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), mod)
							return xaO2CallfreeLoop(xaO2CfPushList(alTail(args), ctx2, alTail(pr)), mod)
						}
					}
				} else if alEqual(hname, "let*") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						alTruthy(xaBndsAnyBoxedP(alHead(args), xaFnctxXfcboxed(ctx)))) {
						return nil
					} else {
						pr := xaO2CfLetstarStep(alHead(args), ctx, mod, rem)
						if (pr == nil) {
							return nil
						} else {
							return xaO2CallfreeLoop(xaO2CfPushList(alTail(args), alHead(pr), alTail(pr)), mod)
						}
					}
				} else if alEqual(hname, "cond") {
					pr := xaO2CfCondLoop(args, ctx, rem)
					if (pr == nil) {
						return nil
					} else {
						return xaO2CallfreeLoop(alTail(pr), mod)
					}
				} else if alEqual(hname, "case") {
					if (pairp(args) == nil) {
						return nil
					} else {
						pr := xaO2CfCaseLoop(alTail(args), ctx, alCons(alCons(alHead(args), ctx), rem))
						if (pr == nil) {
							return nil
						} else {
							return xaO2CallfreeLoop(alTail(pr), mod)
						}
					}
				} else if (xaUnshadowedBuiltinP(hname, ctx, mod) == nil) {
					return nil
				} else {
					br := xaO2CfBuiltinP(hname, args, xaListLen(args), ctx, mod, rem)
					if (br == nil) {
						return nil
					} else {
						return xaO2CallfreeLoop(alTail(br), mod)
					}
				}
			}
		}
	}
}

// Entry point testing whether a list of expressions compiles without any function or runtime calls.
func xaO2CallfreeExprsP(exprs any, ctx any, mod any) any {
	return xaO2CallfreeLoop(xaO2CfPushList(exprs, ctx, nil), mod)
}

// Add already-evaluated `let` sibling names as opaque entries so scratch-register call-free checks respect shadowing.
func xaEnvAddAccSibs(acc any, env any, fix any) any {
	if (acc == nil) {
		return alCons(env, fix)
	} else {
		aname := alHead(alHead(acc))
		return xaEnvAddAccSibs(
			alTail(acc),
			alCons(alCons(aname, []any{0, 0, 0}), env),
			alCons(alCons(aname, 0), fix),
		)
	}
}

// Add remaining `let` binding names as opaque entries to preserve shadowing during call-free analysis.
func xaEnvAddBndSibs(bnds any, env any, fix any) any {
	if (bnds == nil) {
		return alCons(env, fix)
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (symbolp(alHead(b)) == nil)) {
			return xaEnvAddBndSibs(alTail(bnds), env, fix)
		} else {
			bn := alStr(alHead(b))
			return xaEnvAddBndSibs(
				alTail(bnds),
				alCons(alCons(bn, []any{0, 0, 0}), env),
				alCons(alCons(bn, 0), fix),
			)
		}
	}
}

// Find `(first-free . first-non8)` unused candidate scratch registers in one scan so call-free analysis runs at most once.
func xaPickFreeScratchPair(cands any, env any, firstFree any) any {
	if (cands == nil) {
		return alCons(firstFree, nil)
	} else {
		r := alHead(cands)
		if (xaEnvUsesRegP(env, r) == nil) {
			ff := func() any { if (firstFree == nil) { return r }; return firstFree }()
			if (!(alEqual(r, 8))) {
				return alCons(ff, r)
			} else {
				return xaPickFreeScratchPair(alTail(cands), env, ff)
			}
		} else {
			return xaPickFreeScratchPair(alTail(cands), env, firstFree)
		}
	}
}

// Run call-free analysis once for a `let` binding's remaining scope, returning `nil`, `'dyn-cca`, or `'safe`.
func xaCgLetScratchRes(vname any, isfix any, sreg any, acc any, rembnds any, body any, outerctx any, tailo2 any, mod any) any {
	boxed := xaFnctxXfcboxed(outerctx)
	if ((!(xaAvlGet(vname, boxed) == nil)) ||
		alTruthy(xaAccAnyBoxedP(acc, boxed)) ||
		alTruthy(xaBndsAnyBoxedP(rembnds, boxed))) {
		return nil
	} else {
		wl1 := xaO2Cf2PushNontail(xaBndsRhss(rembnds, nil), outerctx, nil)
		p1 := xaEnvAddAccSibs(reverse(acc), xaFnctxXfcenv(outerctx), xaFnctxXfcfix(outerctx))
		nenv1 := alCons(alCons(vname, []any{0, sreg, 0}), alHead(p1))
		nfix1 := alCons(alCons(vname, isfix), alTail(p1))
		p2 := xaEnvAddBndSibs(rembnds, nenv1, nfix1)
		chkctx := xaCtxWithFix(xaCtxWithEnv(outerctx, alHead(p2)), alTail(p2))
		wl2 := xaO2Cf2PushSeq(body, chkctx, tailo2, wl1)
		selffn := func() any { if (alTruthy(tailo2) && (alLen(xaFnctxXfcbodylbl(outerctx)) > 0)) { return xaFnctxXfcfn(outerctx) }; return "" }()
		return xaO2CfExtLoop(wl2, selffn, true, mod, alSym("safe"))
	}
}

// Prove it is safe to home a `let` variable in a caller-saved scratch register (`r8`/`r9`/`r11`) across remaining RHSs and body.
func xaCgLetScratchOkP(vname any, isfix any, sreg any, acc any, rembnds any, body any, outerctx any, tailo2 any, mod any) any {
	if (sreg == nil) {
		return nil
	} else {
		res := xaCgLetScratchRes(vname, isfix, sreg, acc, rembnds, body, outerctx, tailo2, mod)
		if (res == nil) {
			return nil
		} else if (alEqual(sreg, 8) && alEqual(res, alSym("dyn-cca"))) {
			return nil
		} else {
			return true
		}
	}
}

// Choose the first free caller-saved scratch register proven safe for a `let` binding across the remaining scope.
func xaCgLetPickScratch(cands any, vname any, isfix any, acc any, rembnds any, body any, outerctx any, tailo2 any, mod any) any {
	fp := xaPickFreeScratchPair(cands, xaFnctxXfcenv(outerctx), nil)
	ff := alHead(fp)
	fn8 := alTail(fp)
	if (ff == nil) {
		return nil
	} else {
		res := xaCgLetScratchRes(vname, isfix, ff, acc, rembnds, body, outerctx, tailo2, mod)
		if (res == nil) {
			return nil
		} else if alEqual(res, alSym("dyn-cca")) {
			return fn8
		} else {
			return ff
		}
	}
}

// Evaluate parallel `let` binding RHSs into callee-saved regs, reclaimed tail regs, call-free scratch regs, or stack spill slots.
func xaCgLetEval(bnds any, outerctx any, ctx any, mod any, acc any, tailo2 any, allowscr any, body any) any {
	if (bnds == nil) {
		return []any{reverse(acc), ctx, mod}
	} else {
		b := alHead(bnds)
		vname := alStr(alHead(b))
		rhs := nth(1, b)
		fregs := xaFnctxXfcfreeregs(ctx)
		isbox := ((xaAvlGet(vname, xaFnctxXfcboxed(ctx)) == nil) == nil)
		ismut := ((xaAvlGet(vname, xaFnctxXfcmut(ctx)) == nil) == nil)
		if (((fregs == nil) == nil) && (isbox == nil) && (ismut == nil)) {
			return xaCgLetEvalReg(
				vname,
				rhs,
				alHead(fregs),
				alTail(fregs),
				alTail(bnds),
				outerctx,
				ctx,
				mod,
				acc,
				tailo2,
				allowscr,
				body,
			)
		} else if (alTruthy(tailo2) && (isbox == nil) && (ismut == nil)) {
			return xaCgLetEvalReclaim(vname, rhs, alTail(bnds), outerctx, ctx, mod, acc, allowscr, body)
		} else {
			iscapt := ((xaAvlGet(vname, xaFnctxXfccapt(ctx)) == nil) == nil)
			isfix := xaFixFlag(isbox, ismut, rhs, outerctx, mod)
			sreg := func() any {
				if (alTruthy(allowscr) && (isbox == nil) && (ismut == nil) && (iscapt == nil)) {
					return xaCgLetPickScratch(
						[]any{8, 9, 11},
						vname,
						isfix,
						acc,
						alTail(bnds),
						body,
						outerctx,
						tailo2,
						mod,
					)
				} else {
					return nil
				}
			}()
			if ((sreg == nil) == nil) {
				return xaCgLetEvalScratch(
					vname,
					rhs,
					isfix,
					sreg,
					alTail(bnds),
					outerctx,
					ctx,
					mod,
					acc,
					tailo2,
					allowscr,
					body,
				)
			} else {
				sp := xaCtxAllocSlot(ctx)
				sl := alHead(sp)
				ctx1 := alTail(sp)
				evctx := xaFnctxUpd(
					outerctx,
					_slot,
					xaFnctxXfcslot(ctx1),
					_maxslot,
					xaFnctxXfcmaxslot(ctx1),
					_freeregs,
					xaFnctxXfcfreeregs(ctx1),
				)
				rr := xaCgExpr(rhs, nil, evctx, mod)
				ctx2 := xaFnctxUpd(ctx1, _maxslot, xaFnctxXfcmaxslot(alHead(rr)))
				mod2 := xaEmit(alTail(rr), movMr(5, xaSlotOff(sl), 0))
				loc := []any{1, sl, 0}
				ent := []any{vname, loc, isfix}
				return xaCgLetEval(alTail(bnds), outerctx, ctx2, mod2, alCons(ent, acc), tailo2, allowscr, body)
			}
		}
	}
}

// Insert an unforgeable non-string placeholder binding into the context env to prevent inner allocations from reusing a claimed register.
func xaCtxReserveReg(ctx any, reg any) any {
	return xaCtxWithEnv(ctx, alCons(alCons(alSym("__xa_reg_rsv"), []any{0, reg, 0}), xaFnctxXfcenv(ctx)))
}

// Evaluate a `let` binding RHS directly into a proven-safe caller-saved scratch register and reserve it in outerctx.
func xaCgLetEvalScratch(vname any, rhs any, isfix any, sreg any, rembnds any, outerctx any, ctx any, mod any, acc any, tailo2 any, allowscr any, body any) any {
	evctx := xaFnctxUpd(
		outerctx,
		_slot,
		xaFnctxXfcslot(ctx),
		_maxslot,
		xaFnctxXfcmaxslot(ctx),
		_freeregs,
		xaFnctxXfcfreeregs(ctx),
	)
	ev := func() any {
		if alTruthy(xaAtomP(rhs)) {
			return alCons(xaFnctxXfcmaxslot(ctx), xaEmitAtomInto(rhs, sreg, evctx, mod))
		} else {
			rr := xaCgExpr(rhs, nil, evctx, mod)
			return alCons(xaFnctxXfcmaxslot(alHead(rr)), xaEmit(alTail(rr), movRr(sreg, 0)))
		}
	}()
	ctx2 := xaFnctxUpd(ctx, _maxslot, alHead(ev))
	outerctx2 := xaCtxReserveReg(outerctx, sreg)
	ent := []any{vname, []any{0, sreg, 0}, isfix}
	return xaCgLetEval(rembnds, outerctx2, ctx2, alTail(ev), alCons(ent, acc), tailo2, allowscr, body)
}

// Evaluate a tail-position `-O2` `let` binding and place it into a reclaimed dead callee-saved register, scratch register, or stack slot.
func xaCgLetEvalReclaim(vname any, rhs any, rembnds any, outerctx any, ctx any, mod any, acc any, allowscr any, body any) any {
	isfix := xaFixFlag(nil, nil, rhs, outerctx, mod)
	evctx := xaFnctxUpd(
		outerctx,
		_slot,
		xaFnctxXfcslot(ctx),
		_maxslot,
		xaFnctxXfcmaxslot(ctx),
		_freeregs,
		xaFnctxXfcfreeregs(ctx),
	)
	ev := func() any {
		if alTruthy(xaAtomP(rhs)) {
			return alCons(xaFnctxXfcmaxslot(ctx), xaEmitAtomInto(rhs, 0, evctx, mod))
		} else {
			rr := xaCgExpr(rhs, nil, evctx, mod)
			return alCons(xaFnctxXfcmaxslot(alHead(rr)), alTail(rr))
		}
	}()
	mx := alHead(ev)
	mod1 := alTail(ev)
	remexprs := xaAppendFast(xaBndsRhss(rembnds, nil), body)
	accmask := xaO2AccRegMask(acc, 0)
	nfregs := xaO2ReclaimTailRegsMask(xaFnctxXfcenv(outerctx), nil, remexprs, accmask)
	if ((nfregs == nil) == nil) {
		reg := alHead(nfregs)
		ctx2 := xaFnctxUpd(ctx, _maxslot, mx, _freeregs, alTail(nfregs))
		outerctx2 := xaCtxReserveReg(outerctx, reg)
		mod2 := xaEmit(mod1, movRr(reg, 0))
		ent := []any{vname, []any{0, reg, 0}, isfix}
		return xaCgLetEval(rembnds, outerctx2, ctx2, mod2, alCons(ent, acc), true, allowscr, body)
	} else {
		iscapt := ((xaAvlGet(vname, xaFnctxXfccapt(ctx)) == nil) == nil)
		sreg := func() any { if (alTruthy(allowscr) && (iscapt == nil)) { return xaCgLetPickScratch([]any{8, 9, 11}, vname, isfix, acc, rembnds, body, outerctx, true, mod1) }; return nil }()
		if ((sreg == nil) == nil) {
			ctx2 := xaFnctxUpd(ctx, _maxslot, mx, _freeregs, nil)
			outerctx2 := xaCtxReserveReg(outerctx, sreg)
			mod2 := xaEmit(mod1, movRr(sreg, 0))
			ent := []any{vname, []any{0, sreg, 0}, isfix}
			return xaCgLetEval(rembnds, outerctx2, ctx2, mod2, alCons(ent, acc), true, allowscr, body)
		} else {
			ctxm := xaFnctxUpd(ctx, _maxslot, mx, _freeregs, nil)
			sp := xaCtxAllocSlot(ctxm)
			sl := alHead(sp)
			ctx2 := alTail(sp)
			mod2 := xaEmit(mod1, movMr(5, xaSlotOff(sl), 0))
			ent := []any{vname, []any{1, sl, 0}, isfix}
			return xaCgLetEval(rembnds, outerctx, ctx2, mod2, alCons(ent, acc), true, allowscr, body)
		}
	}
}

// Evaluate a `let` binding RHS into a free callee-saved register, dispatching to the atomic fast path when possible.
func xaCgLetEvalReg(vname any, rhs any, reg any, remregs any, rembnds any, outerctx any, ctx any, mod any, acc any, tailo2 any, allowscr any, body any) any {
	evctx := xaFnctxUpd(
		outerctx,
		_slot,
		xaFnctxXfcslot(ctx),
		_maxslot,
		xaFnctxXfcmaxslot(ctx),
		_freeregs,
		xaFnctxXfcfreeregs(ctx),
	)
	if alTruthy(xaAtomP(rhs)) {
		return xaCgLetEvalRegAtom(
			vname,
			rhs,
			reg,
			remregs,
			rembnds,
			outerctx,
			ctx,
			evctx,
			mod,
			acc,
			tailo2,
			allowscr,
			body,
		)
	} else {
		isfix := xaFixFlag(nil, nil, rhs, outerctx, mod)
		rr := xaCgExpr(rhs, nil, evctx, mod)
		ctx2 := xaFnctxUpd(ctx, _maxslot, xaFnctxXfcmaxslot(alHead(rr)), _freeregs, remregs)
		outerctx2 := xaCtxReserveReg(outerctx, reg)
		mod2 := xaEmit(alTail(rr), movRr(reg, 0))
		loc := []any{0, reg, 0}
		ent := []any{vname, loc, isfix}
		return xaCgLetEval(rembnds, outerctx2, ctx2, mod2, alCons(ent, acc), tailo2, allowscr, body)
	}
}

// Fast path that loads an atomic `let` binding RHS directly into a free callee-saved register without using rax.
func xaCgLetEvalRegAtom(vname any, rhs any, reg any, remregs any, rembnds any, outerctx any, ctx any, evctx any, mod any, acc any, tailo2 any, allowscr any, body any) any {
	isfix := xaFixFlag(nil, nil, rhs, outerctx, mod)
	mod2 := xaEmitAtomInto(rhs, reg, evctx, mod)
	ctx2 := xaFnctxUpd(ctx, _freeregs, remregs)
	outerctx2 := xaCtxReserveReg(outerctx, reg)
	loc := []any{0, reg, 0}
	ent := []any{vname, loc, isfix}
	return xaCgLetEval(rembnds, outerctx2, ctx2, mod2, alCons(ent, acc), tailo2, allowscr, body)
}

// Install evaluated parallel `let` binding locations and static type flags into the body context.
func xaCgLetBind(pairs any, ctx any, mod any) any {
	if (pairs == nil) {
		return alCons(ctx, mod)
	} else {
		p := alHead(pairs)
		vname := alHead(p)
		loc := nth(1, p)
		isfix := nth(2, p)
		return xaCgLetBindDirect(vname, loc, isfix, alTail(pairs), ctx, mod)
	}
}

// Bind one evaluated `let` variable into the lexical environment and static type table before continuing.
func xaCgLetBindDirect(vname any, loc any, isfix any, rem any, ctx any, mod any) any {
	nenv := alCons(alCons(vname, loc), xaFnctxXfcenv(ctx))
	nfix := alCons(alCons(vname, isfix), xaFnctxXfcfix(ctx))
	ctx2 := xaFnctxUpd(ctx, _env, nenv, _fix, nfix)
	return xaCgLetBind(rem, ctx2, mod)
}

// Compile `(let ((v e) ...) body ...)` with `-O2` tail-register reclamation, call-free scratch regs, and BCE/FBIP narrowing.
func xaCgLet(args any, intail any, ctx any, mod any) any {
	bnds := alHead(args)
	body := alTail(args)
	savedenv := xaFnctxXfcenv(ctx)
	savedslot := xaFnctxXfcslot(ctx)
	savedregs := xaFnctxXfcfreeregs(ctx)
	savedfix := xaFnctxXfcfix(ctx)
	tailo2 := alAnd(
		xaCmodO2P(mod),
		func() any {
			return (alEqual(intail, true) && (xaFnctxXfcleaf(ctx) == nil))
		},
	)
	allowscr := alAnd(
		xaCmodO2P(mod),
		func() any {
			return ((xaFnctxXfcleaf(ctx) == nil) && (!(alEqual(intail, 2))))
		},
	)
	initregs := func() any { if alTruthy(tailo2) { return xaO2ReclaimTailRegs(savedenv, savedregs, xaAppendFast(xaBndsRhss(bnds, nil), body)) }; return savedregs }()
	ctx0 := func() any { if alTruthy(tailo2) { return xaCtxWithFreeregs(ctx, initregs) }; return ctx }()
	ev := xaCgLetEval(bnds, ctx, ctx0, mod, nil, tailo2, allowscr, body)
	pairs := alHead(ev)
	ctx1 := nth(1, ev)
	mod1 := nth(2, ev)
	bd := xaCgLetBind(pairs, ctx1, mod1)
	ctx2 := xaBceNarrowLet(bnds, ctx, savedfix, alHead(bd), alTail(bd))
	mod2 := alTail(bd)
	rb := xaCgSeq(body, intail, ctx2, mod2)
	ctx3 := func() any {
		__rec := alHead(rb)
		return xaFnctxUpd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix)
	}()
	return alCons(ctx3, alTail(rb))
}

// Check whether any active (unshadowed) binding in `env` currently occupying register `r` is referenced in `remexprs`.
func xaO2RegLiveInEnvP(env any, r any, remexprs any, seen any) any {
	if (env == nil) {
		return nil
	} else {
		ent := alHead(env)
		nm := alHead(ent)
		loc := alTail(ent)
		if (stringp(nm) == nil) {
			if (alEqual(alHead(loc), 0) && alEqual(nth(1, loc), r)) {
				return true
			} else {
				return xaO2RegLiveInEnvP(alTail(env), r, remexprs, seen)
			}
		} else if (!(xaAvlGet(nm, seen) == nil)) {
			return xaO2RegLiveInEnvP(alTail(env), r, remexprs, seen)
		} else {
			nseen := xaAvlPut(nm, true, seen)
			if (alEqual(alHead(loc), 0) && alEqual(nth(1, loc), r) && alTruthy(xaExprsUseVarP(remexprs, nm))) {
				return true
			} else {
				return xaO2RegLiveInEnvP(alTail(env), r, remexprs, nseen)
			}
		}
	}
}

// Report whether scratch register `r` is free or holds only bindings dead in `remexprs` (reclaiming dead `savedenv` regs in tail position).
func xaO2ScratchRegFreeP(r any, ctx any, savedenv any, remexprs any, tailo2 any) any {
	if (xaEnvUsesRegP(xaFnctxXfcenv(ctx), r) == nil) {
		return true
	} else if ((alEqual(tailo2, true) == nil) && alTruthy(xaEnvUsesRegP(savedenv, r))) {
		return nil
	} else {
		return (xaO2RegLiveInEnvP(xaFnctxXfcenv(ctx), r, remexprs, nil) == nil)
	}
}

// Find `(first-free . first-non8)` available scratch registers (including dead intra-`let*` and tail `savedenv` regs) in one scan.
func xaPickFreeScratchPairDead(cands any, ctx any, savedenv any, remexprs any, tailo2 any, firstFree any) any {
	if (cands == nil) {
		return alCons(firstFree, nil)
	} else {
		r := alHead(cands)
		if alTruthy(xaO2ScratchRegFreeP(r, ctx, savedenv, remexprs, tailo2)) {
			ff := func() any { if (firstFree == nil) { return r }; return firstFree }()
			if (!(alEqual(r, 8))) {
				return alCons(ff, r)
			} else {
				return xaPickFreeScratchPairDead(alTail(cands), ctx, savedenv, remexprs, tailo2, ff)
			}
		} else {
			return xaPickFreeScratchPairDead(alTail(cands), ctx, savedenv, remexprs, tailo2, firstFree)
		}
	}
}

// Check whether a `let*` binding `vname` remains unshadowed through `rembnds` and is referenced in `body`.
func xaCgLetstarLiveToBodyP(vname any, rembnds any, body any) any {
	if (rembnds == nil) {
		return xaExprsUseVarP(body, vname)
	} else if (pairp(alHead(rembnds)) &&
		symbolp(alHead(alHead(rembnds))) &&
		alEqual(alStr(alHead(alHead(rembnds))), vname)) {
		return nil
	} else {
		return xaCgLetstarLiveToBodyP(vname, alTail(rembnds), body)
	}
}

// Extract the shortest prefix of `rembnds` (stopping before any shadow of `vname`) containing all references to `vname`.
func xaCgLetstarLivePrefixLoop(vname any, rembnds any, cur any, best any) any {
	if (rembnds == nil) {
		return reverse(best)
	} else {
		b := alHead(rembnds)
		if ((pairp(b) == nil) || (symbolp(alHead(b)) == nil) || (pairp(alTail(b)) == nil)) {
			return reverse(best)
		} else {
			ncur := alCons(b, cur)
			nbest := func() any { if alTruthy(xaExprsUseVarP([]any{nth(1, b)}, vname)) { return ncur }; return best }()
			if alEqual(alStr(alHead(b)), vname) {
				return reverse(nbest)
			} else {
				return xaCgLetstarLivePrefixLoop(vname, alTail(rembnds), ncur, nbest)
			}
		}
	}
}

// Recognize a terminal unshadowed 3-arg container-update builtin (`put`/`*-vec-set`/`map-put`) with atomic args so `sreg` is read into `rdi/rsi/rdx` before any call.
func xaCgAtomicCallRhsP(rhs any, ctx any, mod any) any {
	if ((pairp(rhs) == nil) || (symbolp(alHead(rhs)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(rhs))
		args := alTail(rhs)
		return alAnd(
			alEqual(xaListLen(args), 3),
			func() any {
				return alAnd(
					(alEqual(hn, "put") ||
						alEqual(hn, "i64-vec-set") ||
						alEqual(hn, "vec-set") ||
						alEqual(hn, "f64-vec-set") ||
						alEqual(hn, "f32-vec-set") ||
						alEqual(hn, "i32-vec-set") ||
						alEqual(hn, "u8-vec-set") ||
						alEqual(hn, "map-put")),
					func() any {
						return alAnd(xaUnshadowedBuiltinP(hn, ctx, mod), func() any { return xaAllAtomsInP(args, ctx) })
					},
				)
			},
		)
	}
}

// Split a non-empty list into `(init . last)` via tail-recursive accumulation.
func xaListInitLast(xs any, acc any) any {
	if (alTail(xs) == nil) {
		return alCons(reverse(acc), alHead(xs))
	} else {
		return xaListInitLast(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Run call-free analysis once over a `let*` binding's live range (full scope or live prefix), returning `nil`, `'dyn-cca`, or `'safe`.
func xaCgLetstarScratchRes(vname any, isfix any, sreg any, rembnds any, body any, ctx any, tailo2 any, mod any) any {
	boxed := xaFnctxXfcboxed(ctx)
	if ((!(xaAvlGet(vname, boxed) == nil)) || alTruthy(xaBndsAnyBoxedP(rembnds, boxed))) {
		return nil
	} else {
		nenv := alCons(alCons(vname, []any{0, sreg, 0}), xaFnctxXfcenv(ctx))
		nfix := alCons(alCons(vname, isfix), xaFnctxXfcfix(ctx))
		chkctx := xaCtxWithFix(xaCtxWithEnv(ctx, nenv), nfix)
		toBody := xaCgLetstarLiveToBodyP(vname, rembnds, body)
		if alTruthy(toBody) {
			wexpr := []any{alSym("let*"), rembnds, alCons(alSym("progn"), body)}
			selffn := func() any { if (alTruthy(tailo2) && (alLen(xaFnctxXfcbodylbl(ctx)) > 0)) { return xaFnctxXfcfn(ctx) }; return "" }()
			return xaO2CfExtLoop([]any{[]any{wexpr, chkctx, tailo2}}, selffn, true, mod, alSym("safe"))
		} else {
			pref := xaCgLetstarLivePrefixLoop(vname, rembnds, nil, nil)
			if (pref == nil) {
				return alSym("safe")
			} else {
				il := xaListInitLast(pref, nil)
				initb := alHead(il)
				lastb := alTail(il)
				step := xaO2Cf2LetstarStep(initb, chkctx, mod, nil)
				lastctx := func() any { if (step == nil) { return nil }; return alHead(step) }()
				chkPref := func() any { if ((!(lastctx == nil)) && alTruthy(xaCgAtomicCallRhsP(nth(1, lastb), lastctx, mod))) { return initb }; return pref }()
				if (chkPref == nil) {
					return alSym("safe")
				} else {
					return xaO2CfExtLoop(
						[]any{[]any{[]any{alSym("let*"), chkPref, 0}, chkctx, nil}},
						"",
						true,
						mod,
						alSym("safe"),
					)
				}
			}
		}
	}
}

// Prove a `let*` binding can safely live in a caller-saved scratch register across its live range (or full remaining scope).
func xaCgLetstarScratchOkP(vname any, isfix any, sreg any, rembnds any, body any, ctx any, tailo2 any, mod any) any {
	if (sreg == nil) {
		return nil
	} else {
		res := xaCgLetstarScratchRes(vname, isfix, sreg, rembnds, body, ctx, tailo2, mod)
		if (res == nil) {
			return nil
		} else if (alEqual(sreg, 8) && alEqual(res, alSym("dyn-cca"))) {
			return nil
		} else {
			return true
		}
	}
}

// Select the first available caller-saved scratch register (including dead intra-`let*` and tail regs) proven call-free over `vname`'s live range.
func xaCgLetstarPickScratch(cands any, vname any, isfix any, rembnds any, body any, ctx any, savedenv any, remexprs any, tailo2 any, mod any) any {
	fp := xaPickFreeScratchPairDead(cands, ctx, savedenv, remexprs, tailo2, nil)
	ff := alHead(fp)
	fn8 := alTail(fp)
	if (ff == nil) {
		return nil
	} else {
		res := xaCgLetstarScratchRes(vname, isfix, ff, rembnds, body, ctx, tailo2, mod)
		if (res == nil) {
			return nil
		} else if alEqual(res, alSym("dyn-cca")) {
			return fn8
		} else {
			return ff
		}
	}
}

// Sequentially evaluate and bind `let*` bindings into free regs, reclaimed regs, scratch regs, or stack slots with BCE facts.
func xaCgLetstarLoop(bnds any, tailo2 any, allowscr any, body any, savedenv any, ctx any, mod any) any {
	if (bnds == nil) {
		return alCons(ctx, mod)
	} else {
		b := alHead(bnds)
		vname := alStr(alHead(b))
		rhs := nth(1, b)
		fregs := xaFnctxXfcfreeregs(ctx)
		isbox := ((xaAvlGet(vname, xaFnctxXfcboxed(ctx)) == nil) == nil)
		ismut := ((xaAvlGet(vname, xaFnctxXfcmut(ctx)) == nil) == nil)
		if (((fregs == nil) == nil) && (isbox == nil) && (ismut == nil)) {
			return xaCgLetstarReg(
				vname,
				rhs,
				alHead(fregs),
				alTail(fregs),
				alTail(bnds),
				tailo2,
				allowscr,
				body,
				savedenv,
				ctx,
				mod,
			)
		} else if (alTruthy(tailo2) && (isbox == nil) && (ismut == nil)) {
			return xaCgLetstarReclaim(vname, rhs, alTail(bnds), allowscr, body, savedenv, ctx, mod)
		} else {
			iscapt := ((xaAvlGet(vname, xaFnctxXfccapt(ctx)) == nil) == nil)
			isfix := xaFixFlag(isbox, ismut, rhs, ctx, mod)
			remexprs := func() any { if (alTruthy(allowscr) && (isbox == nil) && (ismut == nil) && (iscapt == nil)) { return alCons(rhs, xaAppendFast(xaBndsRhss(alTail(bnds), nil), body)) }; return nil }()
			sreg := func() any {
				if (alTruthy(allowscr) && (isbox == nil) && (ismut == nil) && (iscapt == nil)) {
					return xaCgLetstarPickScratch(
						[]any{8, 9, 11},
						vname,
						isfix,
						alTail(bnds),
						body,
						ctx,
						savedenv,
						remexprs,
						tailo2,
						mod,
					)
				} else {
					return nil
				}
			}()
			if ((sreg == nil) == nil) {
				return xaCgLetstarScratch(
					vname,
					rhs,
					isfix,
					sreg,
					alTail(bnds),
					tailo2,
					allowscr,
					body,
					savedenv,
					ctx,
					mod,
				)
			} else {
				sp := xaCtxAllocSlot(ctx)
				sl := alHead(sp)
				ctx1 := alTail(sp)
				rr := xaCgExpr(rhs, nil, ctx1, mod)
				ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), rr)
				mod2 := alTail(rr)
				mod3 := xaEmit(mod2, movMr(5, xaSlotOff(sl), 0))
				loc := []any{1, sl, 0}
				nenv := alCons(alCons(vname, loc), xaFnctxXfcenv(ctx2))
				nfix0 := alCons(alCons(vname, isfix), xaFnctxXfcfix(ctx2))
				nfix := xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
				ctx3 := xaFnctxUpd(ctx2, _env, nenv, _fix, nfix)
				return xaCgLetstarLoop(alTail(bnds), tailo2, allowscr, body, savedenv, ctx3, mod3)
			}
		}
	}
}

// Evaluate a `let*` binding into a caller-saved scratch register and install it immediately into the lexical environment.
func xaCgLetstarScratch(vname any, rhs any, isfix any, sreg any, rembnds any, tailo2 any, allowscr any, body any, savedenv any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	ev := func() any {
		if alTruthy(xaAtomP(rhs)) {
			return alCons(ctx, xaEmitAtomInto(rhs, sreg, ctx, mod))
		} else {
			rr := xaCgExpr(rhs, nil, ctx, mod)
			return alCons(xaCtxRestoreCar(saved, rr), xaEmit(alTail(rr), movRr(sreg, 0)))
		}
	}()
	ctx1 := alHead(ev)
	loc := []any{0, sreg, 0}
	nenv := alCons(alCons(vname, loc), xaFnctxXfcenv(ctx1))
	nfix0 := alCons(alCons(vname, isfix), xaFnctxXfcfix(ctx1))
	nfix := xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, alTail(ev))
	ctx2 := xaCtxWithFix(xaCtxWithEnv(ctx1, nenv), nfix)
	return xaCgLetstarLoop(rembnds, tailo2, allowscr, body, savedenv, ctx2, alTail(ev))
}

// Evaluate a tail-position `-O2` `let*` binding and place it in a reclaimed dead register, scratch register, or stack slot.
func xaCgLetstarReclaim(vname any, rhs any, rembnds any, allowscr any, body any, savedenv any, ctx any, mod any) any {
	isfix := xaFixFlag(nil, nil, rhs, ctx, mod)
	saved := xaFnctxXfcslot(ctx)
	ev := func() any {
		if alTruthy(xaAtomP(rhs)) {
			return alCons(ctx, xaEmitAtomInto(rhs, 0, ctx, mod))
		} else {
			rr := xaCgExpr(rhs, nil, ctx, mod)
			return alCons(xaCtxRestoreCar(saved, rr), alTail(rr))
		}
	}()
	ctx1 := alHead(ev)
	mod1 := alTail(ev)
	remexprs := xaAppendFast(xaBndsRhss(rembnds, nil), body)
	nfregs := xaO2ReclaimTailRegs(xaFnctxXfcenv(ctx1), nil, remexprs)
	if ((nfregs == nil) == nil) {
		reg := alHead(nfregs)
		mod2 := xaEmit(mod1, movRr(reg, 0))
		loc := []any{0, reg, 0}
		nenv := alCons(alCons(vname, loc), xaFnctxXfcenv(ctx1))
		nfix0 := alCons(alCons(vname, isfix), xaFnctxXfcfix(ctx1))
		nfix := xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
		ctx2 := xaFnctxUpd(ctx1, _env, nenv, _freeregs, alTail(nfregs), _fix, nfix)
		return xaCgLetstarLoop(rembnds, true, allowscr, body, savedenv, ctx2, mod2)
	} else {
		iscapt := ((xaAvlGet(vname, xaFnctxXfccapt(ctx1)) == nil) == nil)
		sreg := func() any {
			if (alTruthy(allowscr) && (iscapt == nil)) {
				return xaCgLetstarPickScratch(
					[]any{8, 9, 11},
					vname,
					isfix,
					rembnds,
					body,
					ctx1,
					savedenv,
					remexprs,
					true,
					mod1,
				)
			} else {
				return nil
			}
		}()
		if ((sreg == nil) == nil) {
			mod2 := xaEmit(mod1, movRr(sreg, 0))
			loc := []any{0, sreg, 0}
			nenv := alCons(alCons(vname, loc), xaFnctxXfcenv(ctx1))
			nfix0 := alCons(alCons(vname, isfix), xaFnctxXfcfix(ctx1))
			nfix := xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
			ctx2 := xaCtxWithFix(xaCtxWithEnv(ctx1, nenv), nfix)
			return xaCgLetstarLoop(rembnds, true, allowscr, body, savedenv, ctx2, mod2)
		} else {
			sp := xaCtxAllocSlot(ctx1)
			sl := alHead(sp)
			ctx2 := alTail(sp)
			mod2 := xaEmit(mod1, movMr(5, xaSlotOff(sl), 0))
			loc := []any{1, sl, 0}
			nenv := alCons(alCons(vname, loc), xaFnctxXfcenv(ctx2))
			nfix0 := alCons(alCons(vname, isfix), xaFnctxXfcfix(ctx2))
			nfix := xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
			ctx3 := xaFnctxUpd(ctx2, _env, nenv, _freeregs, nil, _fix, nfix)
			return xaCgLetstarLoop(rembnds, true, allowscr, body, savedenv, ctx3, mod2)
		}
	}
}

// Evaluate a `let*` binding into a free callee-saved register, using the atomic fast path when possible.
func xaCgLetstarReg(vname any, rhs any, reg any, remregs any, rembnds any, tailo2 any, allowscr any, body any, savedenv any, ctx any, mod any) any {
	if alTruthy(xaAtomP(rhs)) {
		return xaCgLetstarRegAtom(
			vname,
			rhs,
			reg,
			remregs,
			rembnds,
			tailo2,
			allowscr,
			body,
			savedenv,
			ctx,
			mod,
		)
	} else {
		isfix := xaFixFlag(nil, nil, rhs, ctx, mod)
		saved := xaFnctxXfcslot(ctx)
		rr := xaCgExpr(rhs, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, rr)
		mod2 := xaEmit(alTail(rr), movRr(reg, 0))
		loc := []any{0, reg, 0}
		nenv := alCons(alCons(vname, loc), xaFnctxXfcenv(ctx1))
		nfix0 := alCons(alCons(vname, isfix), xaFnctxXfcfix(ctx1))
		nfix := xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
		ctx2 := xaFnctxUpd(ctx1, _env, nenv, _freeregs, remregs, _fix, nfix)
		return xaCgLetstarLoop(rembnds, tailo2, allowscr, body, savedenv, ctx2, mod2)
	}
}

// Fast path loading an atomic `let*` RHS directly into a callee-saved register and recording its BCE/type facts.
func xaCgLetstarRegAtom(vname any, rhs any, reg any, remregs any, rembnds any, tailo2 any, allowscr any, body any, savedenv any, ctx any, mod any) any {
	isfix := xaFixFlag(nil, nil, rhs, ctx, mod)
	mod2 := xaEmitAtomInto(rhs, reg, ctx, mod)
	loc := []any{0, reg, 0}
	nenv := alCons(alCons(vname, loc), xaFnctxXfcenv(ctx))
	nfix0 := alCons(alCons(vname, isfix), xaFnctxXfcfix(ctx))
	nfix := xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2)
	ctx2 := xaFnctxUpd(ctx, _env, nenv, _freeregs, remregs, _fix, nfix)
	return xaCgLetstarLoop(rembnds, tailo2, allowscr, body, savedenv, ctx2, mod2)
}

// Compile `(let* ((v e) ...) body ...)` with sequential scoping, `-O2` register reclamation, and scope restoration on exit.
func xaCgLetstar(args any, intail any, ctx any, mod any) any {
	bnds := alHead(args)
	body := alTail(args)
	savedenv := xaFnctxXfcenv(ctx)
	savedslot := xaFnctxXfcslot(ctx)
	savedregs := xaFnctxXfcfreeregs(ctx)
	savedfix := xaFnctxXfcfix(ctx)
	tailo2 := alAnd(
		xaCmodO2P(mod),
		func() any {
			return (alEqual(intail, true) && (xaFnctxXfcleaf(ctx) == nil))
		},
	)
	allowscr := alAnd(
		xaCmodO2P(mod),
		func() any {
			return ((xaFnctxXfcleaf(ctx) == nil) && (!(alEqual(intail, 2))))
		},
	)
	initregs := func() any { if alTruthy(tailo2) { return xaO2ReclaimTailRegs(savedenv, savedregs, xaAppendFast(xaBndsRhss(bnds, nil), body)) }; return savedregs }()
	ctx0 := func() any { if alTruthy(tailo2) { return xaCtxWithFreeregs(ctx, initregs) }; return ctx }()
	bd := xaCgLetstarLoop(bnds, tailo2, allowscr, body, savedenv, ctx0, mod)
	ctx1 := alHead(bd)
	mod1 := alTail(bd)
	rb := xaCgSeq(body, intail, ctx1, mod1)
	ctx2 := func() any {
		__rec := alHead(rb)
		return xaFnctxUpd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix)
	}()
	return alCons(ctx2, alTail(rb))
}

// Compile short-circuiting `(and ...)` with flow-sensitive narrowing across successive operands.
func xaCgAnd(args any, intail any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRrip(0, "rt_val_t"))))
	} else if (alTail(args) == nil) {
		return xaCgExpr(alHead(args), intail, ctx, mod)
	} else {
		savedfix := xaFnctxXfcfix(ctx)
		lp := xaCmodLabel(".Land_d_", mod)
		ldone := alHead(lp)
		mod2 := alTail(lp)
		sp := func() any { if alEqual(intail, 2) { return xaCmodLabel(".Land_s_", mod2) }; return alCons(ldone, mod2) }()
		lshort := alHead(sp)
		mod2s := alTail(sp)
		res := xaCgAndLoop(args, lshort, intail, ctx, mod2s)
		ctxf := xaCtxWithFix(alHead(res), savedfix)
		return xaCgShortEnd(ldone, lshort, intail, ctxf, alTail(res))
	}
}

// Emit the shared short-circuit exit label and tail epilogue for tail-position `and`/`or` expressions.
func xaCgAndTailEnd(ldone any, ctx any, mod any) any {
	mod2 := xaEmit(mod, label(ldone))
	return alCons(ctx, xaFinishTail(true, ctx, mod2))
}

// Emit the short-circuit exit for `and`/`or`, clearing stale MV state on non-final short-circuits when `intail` is 2.
func xaCgShortEnd(ldone any, lshort any, intail any, ctx any, mod any) any {
	if alEqual(intail, true) {
		return xaCgAndTailEnd(ldone, ctx, mod)
	} else if alEqual(intail, 2) {
		m1 := xaEmit(mod, jmp(ldone), label(lshort))
		m2 := xaClearMvIf2(2, m1)
		return alCons(ctx, xaEmit(m2, label(ldone)))
	} else {
		return alCons(ctx, xaEmit(mod, label(ldone)))
	}
}

// Emit sequential short-circuit checks for `(and ...)`, branching out on `nil` (7) and narrowing subsequent operands.
func xaCgAndLoop(args any, ldone any, intail any, ctx any, mod any) any {
	if (alTail(args) == nil) {
		return xaCgExpr(alHead(args), intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(alHead(args), nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		mod2 := xaEmit(alTail(r1), cmpRi(0, 7))
		mod3 := xaEmit(mod2, jcc("e", ldone))
		ctx2 := xaNarrowCtxForTest(alHead(args), ctx1, mod3)
		return xaCgAndLoop(alTail(args), ldone, intail, ctx2, mod3)
	}
}

// Compile short-circuiting `(or ...)`, returning the first truthy operand and narrowing false branches as it advances.
func xaCgOr(args any, intail any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(xaClearMvIf2(intail, mod), movRi(0, 7))))
	} else if (alTail(args) == nil) {
		return xaCgExpr(alHead(args), intail, ctx, mod)
	} else {
		savedfix := xaFnctxXfcfix(ctx)
		lp := xaCmodLabel(".Lor_d_", mod)
		ldone := alHead(lp)
		mod2 := alTail(lp)
		sp := func() any { if alEqual(intail, 2) { return xaCmodLabel(".Lor_s_", mod2) }; return alCons(ldone, mod2) }()
		lshort := alHead(sp)
		mod2s := alTail(sp)
		res := xaCgOrLoop(args, lshort, intail, ctx, mod2s)
		ctxf := xaCtxWithFix(alHead(res), savedfix)
		return xaCgShortEnd(ldone, lshort, intail, ctxf, alTail(res))
	}
}

// Emit sequential short-circuit checks for `(or ...)`, branching out on non-`nil` and narrowing falsy facts for remaining terms.
func xaCgOrLoop(args any, ldone any, intail any, ctx any, mod any) any {
	if (alTail(args) == nil) {
		return xaCgExpr(alHead(args), intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(alHead(args), nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		mod2 := xaEmit(alTail(r1), cmpRi(0, 7))
		mod3 := xaEmit(mod2, jcc("ne", ldone))
		ctx2 := xaNarrowCtxForFalse(alHead(args), ctx1, mod3)
		return xaCgOrLoop(alTail(args), ldone, intail, ctx2, mod3)
	}
}

// Compile `(cond (test body ...) ...)` with short-circuit branch fusion and flow-sensitive false-branch narrowing.
func xaCgCond(cls any, intail any, ctx any, mod any) any {
	if (cls == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(xaClearMvIf2(intail, mod), movRi(0, 7))))
	} else {
		savedfix := xaFnctxXfcfix(ctx)
		lp := xaCmodLabel(".Lcond_d_", mod)
		ldone := alHead(lp)
		mod2 := alTail(lp)
		res := xaCgCondLoop(cls, ldone, intail, ctx, mod2)
		ctxf := xaCtxWithFix(alHead(res), savedfix)
		if alEqual(intail, true) {
			return alCons(ctxf, alTail(res))
		} else {
			mod3 := xaEmit(alTail(res), label(ldone))
			return alCons(ctxf, mod3)
		}
	}
}

// else/otherwise act as the catch-all clause only when not bound as a local, global or function.
func xaCgKwFreeP(nm any, ctx any, mod any) any {
	return ((xaLexLookup(nm, xaFnctxXfcenv(ctx)) == nil) &&
		(xaSbHasP(nm, xaCmodXcmglobs(mod)) == nil) &&
		(xaSbHasP(nm, xaCmodXcmfuns(mod)) == nil))
}

// Emit `cond` clauses in order, handling catch-all `t`/`else`/`otherwise`, test-only clauses, and fused-branch clauses.
func xaCgCondLoop(cls any, ldone any, intail any, ctx any, mod any) any {
	if (cls == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0, 7))))
	} else {
		cl := alHead(cls)
		tst := alHead(cl)
		body := alTail(cl)
		if ((alEqual(tst, true) && (xaLexLookup("t", xaFnctxXfcenv(ctx)) == nil)) ||
			(alEqual(tst, alSym("else")) && alTruthy(xaCgKwFreeP("else", ctx, mod))) ||
			(alEqual(tst, alSym("otherwise")) && alTruthy(xaCgKwFreeP("otherwise", ctx, mod)))) {
			return xaCgCondTclause(body, intail, ctx, mod)
		} else {
			saved := xaFnctxXfcslot(ctx)
			np := xaCmodLabel(".Ln", mod)
			lnxt := alHead(np)
			mod2 := alTail(np)
			if ((body == nil) == nil) {
				return xaCgCondFused(tst, body, alTail(cls), lnxt, ldone, intail, ctx, mod2)
			} else {
				rtst := xaCgExpr(tst, nil, ctx, mod2)
				ctx1 := xaCtxRestoreCar(saved, rtst)
				mod3 := xaEmit(alTail(rtst), cmpRi(0, 7))
				mod4 := xaEmit(mod3, jcc("e", lnxt))
				mod5 := xaFinishTail(intail, ctx1, mod4)
				mod6 := xaCgCondJmpdone(intail, ldone, mod5)
				mod7 := xaEmit(mod6, label(lnxt))
				ctxNx := xaNarrowCtxForFalse(tst, ctx1, mod7)
				return xaCgCondLoop(alTail(cls), ldone, intail, ctxNx, mod7)
			}
		}
	}
}

// Compile a `cond` `(vecp v)` clause with a fall-through subtag-104 boxed-vector fast path and a forward-only 120/152 raw-struct path.
func xaCgCondVecpSplit(v any, tst any, body any, remcls any, lnxt any, ldone any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	lp1 := xaCmodLabel(".Lvr", mod)
	lraw := alHead(lp1)
	lp2 := xaCmodLabel(".Lvt", alTail(lp1))
	lrawthn := alHead(lp2)
	m0 := xaEmitAtomInto(v, 0, ctx, alTail(lp2))
	m1 := xaEmit(
		m0,
		leaRm(1, 0, -5),
		testRi(1, 7),
		jcc("ne", lnxt),
		movRm(1, 0, -5),
		andRi(1, 248),
		cmpRi(1, 104),
		jcc("ne", lraw),
	)
	ctxThn := xaNarrowCtxForTest(tst, ctx, m1)
	fixNs := alCons(alCons(alSym("__vecp_nosplit"), true), xaFnctxXfcfix(ctxThn))
	ctxBvec := xaCtxWithFix(ctxThn, xaBceAddBvec(alStr(v), fixNs, ctxThn))
	rb := xaCgSeq(body, intail, ctxBvec, m1)
	ctx2 := xaCtxWithFix(xaCtxRestoreCar(saved, rb), xaFnctxXfcfix(ctx))
	m2 := xaCgCondJmpdone(intail, ldone, alTail(rb))
	mraw := xaEmit(
		m2,
		label(lraw),
		cmpRi(1, 120),
		jcc("e", lrawthn),
		cmpRi(1, 152),
		jcc("ne", lnxt),
		label(lrawthn),
	)
	ctxRaw := xaCtxWithFix(ctx2, fixNs)
	rraw := xaCgSeq(body, intail, ctxRaw, mraw)
	ctx3 := xaCtxWithFix(xaCtxRestoreCar(saved, rraw), xaFnctxXfcfix(ctx))
	m3 := xaCgCondJmpdone(intail, ldone, alTail(rraw))
	m4 := xaEmit(m3, label(lnxt))
	ctxNx := xaNarrowCtxForFalse(tst, ctx3, m4)
	return xaCgCondLoop(remcls, ldone, intail, ctxNx, m4)
}

// Compile a `cond` clause with a body by fusing its test directly into `xa-cg-branch` and narrowing both true and false paths.
func xaCgCondFused(tst any, body any, remcls any, lnxt any, ldone any, intail any, ctx any, mod any) any {
	vsplit := xaCgIfVecpSplitVar(tst, body, ctx, mod)
	if (!(vsplit == nil)) {
		return xaCgCondVecpSplit(vsplit, tst, body, remcls, lnxt, ldone, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		rtst := xaCgBranch(tst, nil, lnxt, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, rtst)
		ctxThn := xaNarrowCtxForTest(tst, ctx1, alTail(rtst))
		rb := xaCgSeq(body, intail, ctxThn, alTail(rtst))
		ctx2 := xaCtxWithFix(xaCtxRestoreCar(saved, rb), xaFnctxXfcfix(ctx1))
		mod6 := xaCgCondJmpdone(intail, ldone, alTail(rb))
		mod7 := xaEmit(mod6, label(lnxt))
		ctxNx := xaNarrowCtxForFalse(tst, ctx2, mod7)
		return xaCgCondLoop(remcls, ldone, intail, ctxNx, mod7)
	}
}

// Compile a catch-all `cond` clause, returning `rt_val_t` when the clause has no body expressions.
func xaCgCondTclause(body any, intail any, ctx any, mod any) any {
	if (body == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRrip(0, "rt_val_t"))))
	} else {
		return xaCgSeq(body, intail, ctx, mod)
	}
}

// Compile a `cond` clause body sequence, defaulting to `rt_val_t` when empty.
func xaCgCondBody(body any, intail any, ctx any, mod any) any {
	if (body == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRrip(0, "rt_val_t"))))
	} else {
		return xaCgSeq(body, intail, ctx, mod)
	}
}

// Emit a jump to the `cond` join label for non-tail clauses while omitting it in tail position.
func xaCgCondJmpdone(intail any, ldone any, mod any) any {
	if alEqual(intail, true) {
		return mod
	} else {
		return xaEmit(mod, jmp(ldone))
	}
}

// Compile internal `__xa_setq` mutation for unboxed local loop slots (user-level `setq` is rejected as impure).
func xaCgSetq(args any, intail any, ctx any, mod any) any {
	vname := alStr(alHead(args))
	rhs := nth(1, args)
	saved := xaFnctxXfcslot(ctx)
	rr := xaCgExpr(rhs, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, rr)
	mod1 := alTail(rr)
	loc := xaLexLookup(vname, xaFnctxXfcenv(ctx1))
	if ((loc == nil) || (!(alEqual(nth(2, loc), 0))) || alEqual(alHead(loc), 4)) {
		panic(alCat("Pure error: __xa_setq requires unboxed local slot: ", vname))
	} else {
		mod2 := xaEmitStoreLoc(loc, 0, xaClearMvIf2(intail, mod1))
		return alCons(ctx1, xaFinishTail(intail, ctx1, mod2))
	}
}

// Emit per-iteration sandbox fuel decrement and stack-limit guard checks inside loops when compiling for sandbox execution.
func xaCgEmitSandboxFuel(mod any) any {
	if (xaCmodSandboxP(mod) == nil) {
		return mod
	} else {
		return xaEmit(
			mod,
			movRgs(0, 328),
			subRi(0, 1),
			movGsr(328, 0),
			jcc("l", "rt_sandbox_fuel_err"),
			movRgs(0, 504),
			cmpRr(4, 0),
			jcc("be", "rt_sb_stack_err"),
		)
	}
}

// Compile internal `__xa_while` loop with 16-byte loop-header alignment, sandbox fuel checks, and branch narrowing.
func xaCgWhile(args any, intail any, ctx any, mod any) any {
	cond := alHead(args)
	body := alTail(args)
	saved := xaFnctxXfcslot(ctx)
	savedfix := xaFnctxXfcfix(ctx)
	lp1 := xaCmodLabel(".Lwt", mod)
	ltop := alHead(lp1)
	lp2 := xaCmodLabel(".Lwd", alTail(lp1))
	ldone := alHead(lp2)
	mod0 := xaEmit(alTail(lp2), align16())
	mod1 := xaEmit(mod0, label(ltop))
	mod1f := xaCgEmitSandboxFuel(mod1)
	rc := xaCgBranch(cond, nil, ldone, ctx, mod1f)
	ctx1 := xaCtxRestoreCar(saved, rc)
	ctxB := xaNarrowCtxForTest(cond, ctx1, alTail(rc))
	rb := xaCgSeq(body, nil, ctxB, alTail(rc))
	ctx2 := xaCtxWithFix(xaCtxRestoreCar(saved, rb), savedfix)
	return alCons(ctx2, xaEmit(xaEmit(alTail(rb), jmp(ltop)), label(ldone), movRi(0, 7), xaFinishTail(intail, ctx2)))
}

// Compile `(catch-return ...)`, pushing a frame onto the thread-local unwind stack (`gs:[208]`) and saving callee-saved regs.
func xaCgCatch(args any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	sp := xaCtxAllocSlots(3, ctx)
	sb := alHead(sp)
	ctx1 := alTail(sp)
	lp1 := xaCmodLabel(".Lct_h_", mod)
	lhnd := alHead(lp1)
	lp2 := xaCmodLabel(".Lct_d_", alTail(lp1))
	ldone := alHead(lp2)
	lp3 := xaCmodLabel(".Lct_z_", alTail(lp2))
	lzer := alHead(lp3)
	lp4 := xaCmodLabel(".Lct_p_", alTail(lp3))
	lpush := alHead(lp4)
	m0 := alTail(lp4)
	o0 := xaSlotOff(sb)
	sb1 := (sb + 1)
	o1 := xaSlotOff(sb1)
	sb2 := (sb + 2)
	o2 := xaSlotOff(sb2)
	m1 := xaEmit(m0, movMr(5, o0, 3))
	m2 := xaEmit(m1, movMr(5, o1, 14))
	m3 := xaEmit(m2, movMr(5, o2, 15))
	m4 := xaEmit(m3, movRgs(1, 208))
	m5 := xaEmit(m4, cmpRi(1, 0))
	m6 := xaEmit(m5, jcc("e", lzer))
	m7 := xaEmit(m6, leaRm(2, 1, 32))
	m7a := xaEmit(m7, movRgs(0, 0))
	m7b := xaEmit(m7a, addRi(0, 63392))
	m7c := xaEmit(m7b, cmpRr(2, 0))
	m7d := xaEmit(m7c, jcc("ae", "rt_err_catch_depth"))
	m8 := xaEmit(m7d, jmp(lpush))
	m9 := xaEmit(m8, label(lzer))
	m10 := xaEmit(m9, movRgs(2, 0))
	m11 := xaEmit(m10, addRi(2, 8704))
	m12 := xaEmit(m11, label(lpush))
	m13 := xaEmit(m12, movMr(2, 0, 1))
	m14 := xaEmit(m13, movMr(2, 8, 5))
	m15 := xaEmit(m14, movMr(2, 16, 4))
	m16 := xaEmit(m15, leaRip(0, lhnd))
	m17 := xaEmit(m16, movMr(2, 24, 0))
	m18 := xaEmit(m17, movGsr(208, 2))
	rb := xaCgSeq(args, xaCatchSubTail(intail), ctx1, m18)
	ctx2 := xaCtxRestoreCar(saved, rb)
	return xaEmit(
		xaEmit(alTail(rb), movRgs(9, 208)),
		movRm(9, 9, 0),
		movGsr(208, 9),
		jmp(ldone),
		label(lhnd),
		movRm(3, 5, o0),
		movRm(14, 5, o1),
		movRm(15, 5, o2),
		label(ldone),
		xaCgCatchFinish(intail, ctx2),
	)
}

// Map outer tail mode into mv-let preservation mode (`2`) inside `catch-return`/`with-arena` bodies so cleanup still runs.
func xaCatchSubTail(intail any) any {
	if (alEqual(intail, true) || alEqual(intail, 2)) {
		return 2
	} else {
		return nil
	}
}

// Finalize a `catch-return` or `with-arena` block in tail position, relocating the thread-local MV marker (`gs:[224]`) before epilogue.
func xaCgCatchFinish(intail any, ctx any, mod any) any {
	if (!(alEqual(intail, true))) {
		return alCons(ctx, mod)
	} else if alTruthy(xaCgScalarReturnP(ctx, mod)) {
		return alCons(ctx, xaFinishTail(true, ctx, mod))
	} else {
		rg := xaCmodRetguard(mod)
		mg := func() any { if (rg == nil) { return mod }; return xaCgEmitTypeGuard(rg, 0, 11, 10, nil, mod) }()
		lp := xaCmodLabel(".Lcf", mg)
		lskip := alHead(lp)
		m0 := xaEmitProfExitIn(ctx, alTail(lp))
		m1 := xaEmit(m0, movRgs(9, 224))
		m2 := xaEmit(m1, cmpRr(9, 4))
		m3 := xaEmit(m2, jcc("ne", lskip))
		m4 := xaEmit(m3, leaRm(9, 5, 16))
		m5 := xaEmit(m4, movGsr(224, 9))
		m6 := xaEmit(m5, label(lskip))
		nc := xaRtEpiOnto(xaCmodXcmcode(m6))
		return alCons(ctx, xaCmodUpd(m6, _code, nc))
	}
}

// Compile `(return-val [expr])`, forwarding multi-value state to the enclosing catch frame and jumping to `rt_unwind_return`.
func xaCgReturnval(args any, ctx any, mod any) any {
	if (args == nil) {
		return xaCgReturnvalNilIn(ctx, mod)
	} else {
		rr := xaCgExpr(alHead(args), 2, ctx, mod)
		lp := xaCmodLabel(".Lrv", alTail(rr))
		lskip := alHead(lp)
		__th_1 := lp
		__th_2 := alTail(__th_1)
		__th_3 := xaCmodEmit([]any{70, 9, 224}, __th_2)
		__th_4 := xaCmodEmit([]any{22, 9, 4}, __th_3)
		__th_5 := xaCmodEmit([]any{5, "ne", lskip}, __th_4)
		__th_6 := xaCmodEmit([]any{70, 9, 208}, __th_5)
		__th_7 := xaCmodEmit([]any{10, 9, 0}, __th_6)
		__th_8 := xaCmodEmit([]any{5, "e", lskip}, __th_7)
		__th_9 := xaCmodEmit([]any{2, 10, 9, 16}, __th_8)
		__th_10 := xaCmodEmit([]any{71, 224, 10}, __th_9)
		__th_11 := xaCmodEmit([]any{0, lskip}, __th_10)
		__th_12 := xaCmodEmit([]any{1, 7, 0}, __th_11)
		__th_13 := xaCmodEmit([]any{7, "rt_unwind_return"}, __th_12)
		return alCons(alHead(rr), __th_13)
	}
}

// Fast path for 0-argument `(return-val)` that unwinds directly with `nil` (7).
func xaCgReturnvalNilIn(ctx any, mod any) any {
	return alCons(ctx, xaEmit(mod, movRi(7, 7), jmp("rt_unwind_return")))
}

// Pair each lambda free-variable name with its boxed flag from the enclosing lexical environment.
func xaMakeFvarSpecs(fvars any, lexenv any, acc any) any {
	if (fvars == nil) {
		return reverse(acc)
	} else {
		nm := alHead(fvars)
		loc := xaLexLookup(nm, lexenv)
		box := nth(2, loc)
		spec := alCons(nm, box)
		return xaMakeFvarSpecs(alTail(fvars), lexenv, alCons(spec, acc))
	}
}

// Compile `(lambda params body ...)` by registering its lifted body and emitting `rt_alloc_clo` plus environment capture stores.
func xaCgLambda(args any, intail any, ctx any, mod any) any {
	ps := alHead(args)
	body := alTail(args)
	fvars := xaLambdaFreeVars(ps, body, xaFnctxXfcenv(ctx))
	fspecs := xaMakeFvarSpecs(fvars, xaFnctxXfcenv(ctx), nil)
	idp := xaCmodNextId(mod)
	lid := alHead(idp)
	m1 := alTail(idp)
	lrec := []any{lid, ps, body, fspecs}
	m2 := xaCmodUpd(m1, _lams, alCons(lrec, xaCmodXcmlams(m1)))
	llbl := xaObjSym("xlam_", lid, m2)
	arity := xaListLen(ps)
	nenv := xaListLen(fvars)
	return alCons(ctx, xaEmit(
		m2,
		leaRip(7, llbl),
		movRi(6, arity),
		movRi(2, nenv),
		movRi(1, 7),
		call("rt_alloc_clo"),
		xaCgFillCloenv(fvars, 0, ctx),
		xaFinishTail(intail, ctx),
	))
}

// Populate a freshly allocated closure's environment slots via write-barriered `rt_rem_slot` calls.
func xaCgFillCloenv(fvars any, idx any, ctx any, mod any) any {
	if (fvars == nil) {
		return mod
	} else {
		nm := alHead(fvars)
		loc := xaLexLookup(nm, xaFnctxXfcenv(ctx))
		m1 := xaEmitLoadLoc(loc, 6, mod)
		i8 := (idx * 8)
		off := (36 + i8)
		return xaEmit(
			m1,
			push(0),
			push(0),
			leaRm(7, 0, off),
			call("rt_rem_slot"),
			pop(0),
			pop(0),
			xaCgFillCloenv(alTail(fvars), (idx + 1), ctx),
		)
	}
}

// Compile `(vec ...)` inline for up to 12 elements or via the variadic `rt_b_vec` runtime helper for larger vectors.
func xaCgVec(args any, intail any, ctx any, mod any) any {
	argc := xaListLen(args)
	if (argc <= 12) {
		return xaCgInlineVec(args, argc, intail, ctx, mod)
	} else {
		return xaCgVariadicBuiltin("rt_b_vec", args, intail, ctx, mod)
	}
}

// Dispatch a named call form to internal intrinsics, local closure calls, `__xa_b_` aliases, direct defuns, builtins, or indirect calls.
func xaCgCall(hname any, args any, intail any, ctx any, mod any) any {
	if alEqual(hname, "__xa_par_vec") {
		return xaCgVec(args, intail, ctx, mod)
	} else if alEqual(hname, "__xa_par_ref") {
		prbi := []any{2, "rt_b_vec_ref", "rt_clo_vec_ref"}
		return xaCgBuiltin(
			hname,
			prbi,
			args,
			intail,
			ctx,
			xaCgArityGuardBi(hname, prbi, args, xaCgCapGuard(hname, ctx, mod)),
		)
	} else if (alEqual(hname, "__xa_par_run") || alEqual(hname, "__xa_future")) {
		pbi := xaBuiltinInfo(hname)
		return xaCgBuiltin(
			hname,
			pbi,
			args,
			intail,
			ctx,
			xaCgArityGuardBi(hname, pbi, args, xaCgCapGuard(hname, ctx, mod)),
		)
	} else {
		lhit := xaLexLookup(hname, xaFnctxXfcenv(ctx))
		if ((lhit == nil) == nil) {
			return xaCgIndirectCall(alSym(hname), args, intail, ctx, mod)
		} else if alTruthy(xaBiAliasP(hname)) {
			return xaCgBiAliasCall(xaBiName(hname), args, intail, ctx, mod)
		} else if (alEqual(hname, "xa-std-lparen") && (args == nil)) {
			return xaCgCharstr(33600, intail, ctx, mod)
		} else if (alEqual(hname, "xa-std-rparen") && (args == nil)) {
			return xaCgCharstr(33608, intail, ctx, mod)
		} else if (alEqual(hname, "__xa_str_range_to_sym") && alEqual(xaListLen(args), 3)) {
			return xaCgFixed3("rt_str_range_to_sym", args, intail, ctx, mod)
		} else if (alEqual(hname, "__xa_str_range_to_str") && alEqual(xaListLen(args), 3)) {
			return xaCgFixed3("rt_str_range_to_str", args, intail, ctx, mod)
		} else if (alEqual(hname, "__xa_slice_chk") && alEqual(xaListLen(args), 3)) {
			return xaCgFixed3("rt_slice_chk", args, intail, ctx, mod)
		} else if (alEqual(hname, "__xa_map_get_str_range") && alEqual(xaListLen(args), 4)) {
			return xaCgFixed4("rt_map_get_str_range", args, intail, ctx, mod)
		} else if (alEqual(hname, "__xa_str_range_eq") && alEqual(xaListLen(args), 4)) {
			return xaCgFixed4("rt_str_range_eq", args, intail, ctx, mod)
		} else {
			frec := xaSbGetVal(hname, xaCmodXcmfuns(mod))
			if (!(frec == nil)) {
				return xaCgDefunCall(hname, frec, args, intail, ctx, xaCgArityGuardFn(hname, frec, args, mod))
			} else {
				binfo := xaBuiltinInfo(hname)
				if ((binfo == nil) == nil) {
					return xaCgBuiltin(
						hname,
						binfo,
						args,
						intail,
						ctx,
						xaCgArityGuardBi(hname, binfo, args, xaCgCapGuard(hname, ctx, mod)),
					)
				} else {
					return xaCgIndirectCall(alSym(hname), args, intail, ctx, mod)
				}
			}
		}
	}
}

// Embedded-stdlib call sites that a user definition would otherwise hijack are spelled __xa_b_<builtin> (see
// xa-prep-std-forms); they always resolve to the real builtin, never to a user function of the same name.
func xaCgBiAliasCall(bn any, args any, intail any, ctx any, mod any) any {
	binfo := xaBuiltinInfo(bn)
	if (binfo == nil) {
		return xaCgIndirectCall(alSym(bn), args, intail, ctx, mod)
	} else {
		return xaCgBuiltin(
			bn,
			binfo,
			args,
			intail,
			ctx,
			xaCgArityGuardBi(bn, binfo, args, xaCgCapGuard(bn, ctx, mod)),
		)
	}
}

// Load a pre-initialized singleton character string (`xa-std-lparen`/`xa-std-rparen`) from its fixed offset in `xa_bss_base`.
func xaCgCharstr(bssoff any, intail any, ctx any, mod any) any {
	return alCons(ctx, xaEmit(mod, leaRip(0, "xa_bss_base"), movRm(0, 0, bssoff), xaFinishTail(intail, ctx)))
}

// Evaluate call arguments left-to-right and spill each result into consecutive stack frame slots.
func xaCgEvalArgsToSlots(args any, curslot any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		rr := xaCgExpr(alHead(args), nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, rr)
		m1 := xaEmit(alTail(rr), movMr(5, xaSlotOff(curslot), 0))
		return xaCgEvalArgsToSlots(alTail(args), (curslot + 1), ctx1, m1)
	}
}

// Evaluate indirect-call arguments left-to-right into descending stack slots matching `rt_call_clo`'s reverse-order argv layout.
func xaCgEvalArgsRevSlots(args any, topslot any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		rr := xaCgExpr(alHead(args), nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, rr)
		m1 := xaEmit(alTail(rr), movMr(5, xaSlotOff(topslot), 0))
		return xaCgEvalArgsRevSlots(alTail(args), (topslot - 1), ctx1, m1)
	}
}

// Map 0-based call argument index (0..5) to the System V x86-64 register id (`rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9`).
func xaArgReg(idx int64) int64 {
	if alEqual(idx, 0) {
		return 7
	} else if alEqual(idx, 1) {
		return 6
	} else if alEqual(idx, 2) {
		return 2
	} else if alEqual(idx, 3) {
		return 1
	} else if alEqual(idx, 4) {
		return 8
	} else {
		return 9
	}
}

// Reload the first up to 6 spilled call arguments from stack slots into System V argument registers.
func xaCgLoadCallRegsFrom(base any, argc any, idx any, mod any) any {
	if ((idx >= argc) || (idx >= 6)) {
		return mod
	} else {
		sl := (base + idx)
		reg := xaArgReg(idx)
		m1 := xaEmit(mod, movRm(reg, 5, xaSlotOff(sl)))
		return xaCgLoadCallRegsFrom(base, argc, (idx + 1), m1)
	}
}

// Copy spilled call arguments beyond index 5 into the thread-local extra-argument buffer at `gs:[512+]`.
func xaCgStoreExtraArgsFrom(base any, argc any, idx any, mod any) any {
	if (idx >= argc) {
		return mod
	} else {
		sl := (base + idx)
		xidx := (idx - 6)
		x8 := (xidx * 8)
		xoff := (512 + x8)
		return xaEmit(
			mod,
			movRm(0, 5, xaSlotOff(sl)),
			movMr(11, xoff, 0),
			xaCgStoreExtraArgsFrom(base, argc, (idx + 1)),
		)
	}
}

// Stage arguments beyond 6 into the thread-local extra-arg area and record the extra-arg count in `gs:[200]` (max 1030 args).
func xaCgSetupExtraArgsFrom(base any, argc any, mod any) any {
	if (argc <= 6) {
		return mod
	} else {
		xcnt := (argc - 6)
		if (xcnt > 1024) {
			panic("Too many call arguments (max 1030)")
		} else {
			return xaEmit(
				mod,
				movRgs(11, 0),
				xaCgStoreExtraArgsFrom(base, argc, 6),
				movRi(0, xcnt),
				movGsr(200, 0),
			)
		}
	}
}

// Copy spilled self-TCO argument values from temporary stack slots directly into parameter registers or home slots.
func xaCgSelfMoveDirect(locs any, base any, idx any, mod any) any {
	if (locs == nil) {
		return mod
	} else {
		loc := alHead(locs)
		sl := (base + idx)
		off := xaSlotOff(sl)
		kind := alHead(loc)
		lidx := nth(1, loc)
		if alEqual(kind, 0) {
			return xaCgSelfMoveDirect(alTail(locs), base, (idx + 1), xaEmit(mod, movRm(lidx, 5, off)))
		} else {
			return xaEmit(
				mod,
				movRm(0, 5, off),
				movMr(5, xaSlotOff(lidx), 0),
				xaCgSelfMoveDirect(alTail(locs), base, (idx + 1)),
			)
		}
	}
}

// Detect self-tail-call arguments that pass an unshadowed immutable parameter back to itself unchanged so no move is needed.
func xaSelfUnchangedP(arg any, pname any, loc any, ctx any) any {
	if (symbolp(arg) == nil) {
		return nil
	} else if (alEqual(alStr(arg), pname) == nil) {
		return nil
	} else if ((xaAvlGet(pname, xaFnctxXfcmut(ctx)) == nil) == nil) {
		return nil
	} else {
		curloc := xaLexLookup(pname, xaFnctxXfcenv(ctx))
		if (curloc == nil) {
			return nil
		} else {
			return (alEqual(alHead(curloc), alHead(loc)) &&
				alEqual(nth(1, curloc), nth(1, loc)) &&
				alEqual(nth(2, curloc), nth(2, loc)))
		}
	}
}

// Filter self-tail-call arguments down to `(arg pname loc)` triples whose parameter value actually changes on the recursive step.
func xaSelfCollectChanged(args any, pnames any, parlocs any, ctx any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		arg := alHead(args)
		pname := alHead(pnames)
		loc := alHead(parlocs)
		if alTruthy(xaSelfUnchangedP(arg, pname, loc, ctx)) {
			return xaSelfCollectChanged(alTail(args), alTail(pnames), alTail(parlocs), ctx, acc)
		} else {
			item := []any{arg, pname, loc}
			return xaSelfCollectChanged(alTail(args), alTail(pnames), alTail(parlocs), ctx, alCons(item, acc))
		}
	}
}

// Emit a parameter store instruction into the module's cold code buffer (used by FBIP slow-path fallback).
func xaEmitStoreLocCold(loc any, reg any, mod any) any {
	kind := alHead(loc)
	idx := nth(1, loc)
	if alEqual(kind, 0) {
		return xaCmodEmitCold([]any{1, idx, reg}, mod)
	} else if alEqual(kind, 2) {
		panic("Compiler error: unboxed closure slot store")
	} else {
		return xaCmodEmitCold([]any{3, 5, xaSlotOff(idx), reg}, mod)
	}
}

// Recognize an unshadowed `(cdr p)` expression targeting the same parameter `p` for FBIP cons-cell reuse.
func xaFbipCdrSelfP(expr any, pname any, ctx any, mod any) any {
	if (pairp(expr) &&
		symbolp(alHead(expr)) &&
		alEqual(alStr(alHead(expr)), "cdr") &&
		alEqual(xaListLen(alTail(expr)), 1)) {
		sym := nth(1, expr)
		if (symbolp(sym) && alEqual(alStr(sym), pname)) {
			return xaUnshadowedBuiltinP("cdr", ctx, mod)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Match `-O2` linear-parameter self-TCO updates of the form `(cons newcar (cdr p))` eligible for in-place cons-car overwrite.
func xaFbipConsCdrMatch(arg any, pname any, loc any, ctx any, mod any) any {
	if ((xaCmodO2P(mod) == nil) || (!(alEqual(xaCgArenaDepth(ctx), 0)))) {
		return nil
	} else if alTruthy(xaFnctxXfcleaf(ctx)) {
		return nil
	} else if (xaO2ParamLinearP(xaFnctxXfcfn(ctx), pname, mod) == nil) {
		return nil
	} else if ((pairp(arg) && symbolp(alHead(arg))) == nil) {
		return nil
	} else if ((alEqual(alStr(alHead(arg)), "cons") && alEqual(xaListLen(alTail(arg)), 2)) == nil) {
		return nil
	} else if ((!(xaLexLookup("cons", xaFnctxXfcenv(ctx)) == nil)) ||
		(!(xaLexLookup("cdr", xaFnctxXfcenv(ctx)) == nil)) ||
		(!(xaLexLookup(xaFnctxXfcfn(ctx), xaFnctxXfcenv(ctx)) == nil))) {
		return nil
	} else if (xaUnshadowedBuiltinP("cons", ctx, mod) == nil) {
		return nil
	} else if (xaFbipCdrSelfP(nth(2, arg), pname, ctx, mod) == nil) {
		return nil
	} else if (alEqual(xaEnvCountName(pname, xaFnctxXfcenv(ctx), 0), 1) == nil) {
		return nil
	} else if ((xaAvlGet(pname, xaFnctxXfcmut(ctx)) == nil) == nil) {
		return nil
	} else {
		curloc := xaLexLookup(pname, xaFnctxXfcenv(ctx))
		if (curloc == nil) {
			return nil
		} else {
			return (alEqual(alHead(curloc), alHead(loc)) &&
				alEqual(nth(1, curloc), nth(1, loc)) &&
				alEqual(nth(2, curloc), nth(2, loc)))
		}
	}
}

// Emit in-place FBIP cons-car update on young pairs ([TLS[16], TLS[24]) above the arena mark) with a cold-path
// write-barrier (`rt_rem_slot`) and `nil`-allocation fallback.
func xaCgSelfStoreFbip(newcar any, loc any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	rr := xaCgExpr(newcar, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, rr)
	lp1 := xaCmodLabel(".Lfbo", alTail(rr))
	lold := alHead(lp1)
	lp2 := xaCmodLabel(".Lfbn", alTail(lp1))
	lnil := alHead(lp2)
	lp3 := xaCmodLabel(".Lfbd", alTail(lp2))
	ldone := alHead(lp3)
	return alCons(ctx1, xaEmit(
		alTail(lp3),
		xaEmitLoadLoc(loc, 9),
		movRgs(10, 16),
		cmpRr(9, 10),
		jcc("b", lold),
		movRgs(10, 24),
		cmpRr(9, 10),
		jcc("ae", lold),
		movRgs(10, 65488),
		cmpRr(9, 10),
		jcc("b", lold),
		movMr(9, 7, 0),
		label(ldone),
		xaCmodEmitCold([]any{0, lold}),
		xaCmodEmitCold([]any{10, 9, 7}),
		xaCmodEmitCold([]any{5, "e", lnil}),
		xaCmodEmitCold([]any{14, 7, 9, 7}),
		xaCmodEmitCold([]any{1, 6, 0}),
		xaCmodEmitCold([]any{9, "rt_rem_slot"}),
		xaCmodEmitCold([]any{7, ldone}),
		xaCmodEmitCold([]any{0, lnil}),
		xaCmodEmitCold([]any{1, 7, 0}),
		xaCmodEmitCold([]any{4, 6, 7}),
		xaCmodEmitCold([]any{9, "rt_b_cons"}),
		xaEmitStoreLocCold(loc, 0),
		xaCmodEmitCold([]any{7, ldone}),
	))
}

// Map a statically typed vector/struct parameter to its in-place FBIP vector-update runtime label for polymorphic `put`.
func xaO2VlinPutRtlbl(v any, ctx any, mod any) any {
	vt := xaExprType(v, ctx, mod)
	if alEqual(vt, "i64-vec") {
		return "rt_fbip_i64_vec_set"
	} else if alEqual(vt, "f64-vec") {
		return "rt_fbip_f64_vec_set"
	} else if alEqual(vt, "f32-vec") {
		return "rt_fbip_f32_vec_set"
	} else if alEqual(vt, "i32-vec") {
		return "rt_fbip_i32_vec_set"
	} else if alEqual(vt, "u8-vec") {
		return "rt_fbip_u8_vec_set"
	} else if (alEqual(vt, "vec") || alTruthy(xaBoxedVecTypeP(vt, mod))) {
		return "rt_fbip_vec_set"
	} else {
		return nil
	}
}

// Match `-O2` linear vector parameter updates (`vec-set`, typed `*-vec-set`, `f64-vec-axpy`, `put`) in self-TCO position.
func xaO2VlinMatch(arg any, pname any, loc any, ctx any, mod any) any {
	if ((xaCmodO2P(mod) == nil) || (!(alEqual(xaCgArenaDepth(ctx), 0)))) {
		return nil
	} else if alTruthy(xaFnctxXfcleaf(ctx)) {
		return nil
	} else if (xaO2ParamVlinP(xaFnctxXfcfn(ctx), pname, mod) == nil) {
		return nil
	} else if ((pairp(arg) && symbolp(alHead(arg))) == nil) {
		return nil
	} else if ((xaAvlGet(pname, xaFnctxXfcmut(ctx)) == nil) == nil) {
		return nil
	} else {
		curloc := xaLexLookup(pname, xaFnctxXfcenv(ctx))
		if ((curloc == nil) || (!(alTruthy(xaLocEqP(curloc, loc))))) {
			return nil
		} else {
			op := alStr(alHead(arg))
			args := alTail(arg)
			if ((!(alEqual(xaListLen(args), 3))) || (xaUnshadowedBuiltinP(op, ctx, mod) == nil)) {
				return nil
			} else if alEqual(op, "f64-vec-axpy") {
				if alTruthy(xaO2IsVarP(nth(2, args), pname)) {
					return alCons("rt_fbip_f64_vec_axpy", args)
				} else {
					return nil
				}
			} else if (!(alTruthy(xaO2IsVarP(alHead(args), pname)))) {
				return nil
			} else if alEqual(op, "i64-vec-set") {
				return alCons("rt_fbip_i64_vec_set", args)
			} else if alEqual(op, "vec-set") {
				return alCons("rt_fbip_vec_set", args)
			} else if alEqual(op, "f64-vec-set") {
				return alCons("rt_fbip_f64_vec_set", args)
			} else if alEqual(op, "f32-vec-set") {
				return alCons("rt_fbip_f32_vec_set", args)
			} else if alEqual(op, "i32-vec-set") {
				return alCons("rt_fbip_i32_vec_set", args)
			} else if alEqual(op, "u8-vec-set") {
				return alCons("rt_fbip_u8_vec_set", args)
			} else if alEqual(op, "put") {
				rlbl := xaO2VlinPutRtlbl(alHead(args), ctx, mod)
				if (rlbl == nil) {
					return nil
				} else {
					return alCons(rlbl, args)
				}
			} else {
				return nil
			}
		}
	}
}

// Match `-O2` linear map parameter updates (`map-put`, `put`) in self-TCO position for in-place `rt_fbip_map_put`.
func xaO2MlinMatch(arg any, pname any, loc any, ctx any, mod any) any {
	if ((xaCmodO2P(mod) == nil) || (!(alEqual(xaCgArenaDepth(ctx), 0)))) {
		return nil
	} else if alTruthy(xaFnctxXfcleaf(ctx)) {
		return nil
	} else if (xaO2ParamMlinP(xaFnctxXfcfn(ctx), pname, mod) == nil) {
		return nil
	} else if ((pairp(arg) && symbolp(alHead(arg))) == nil) {
		return nil
	} else if ((xaAvlGet(pname, xaFnctxXfcmut(ctx)) == nil) == nil) {
		return nil
	} else {
		curloc := xaLexLookup(pname, xaFnctxXfcenv(ctx))
		if ((curloc == nil) || (!(alTruthy(xaLocEqP(curloc, loc))))) {
			return nil
		} else {
			op := alStr(alHead(arg))
			args := alTail(arg)
			if ((!(alEqual(xaListLen(args), 3))) || (xaUnshadowedBuiltinP(op, ctx, mod) == nil)) {
				return nil
			} else if ((alEqual(op, "map-put") || alEqual(op, "put")) && alTruthy(xaO2IsVarP(alHead(args), pname))) {
				return alCons("rt_fbip_map_put", args)
			} else {
				return nil
			}
		}
	}
}

// Attempt either vector-linear or map-linear FBIP matching on a self-TCO argument update.
func xaO2LinMatchAny(arg any, pname any, loc any, ctx any, mod any) any {
	vm := xaO2VlinMatch(arg, pname, loc, ctx, mod)
	if (vm == nil) {
		return xaO2MlinMatch(arg, pname, loc, ctx, mod)
	} else {
		return vm
	}
}

// Emit an in-place FBIP 3-argument runtime call and store its returned container handle back into the parameter home.
func xaCgSelfStoreVlin(vmatch any, loc any, ctx any, mod any) any {
	rr := xaCgFixed3(alHead(vmatch), alTail(vmatch), nil, ctx, mod)
	return alCons(alHead(rr), xaEmitStoreLoc(loc, 0, alTail(rr)))
}

// Emit one self-TCO parameter update, selecting cons FBIP, vector/map linear FBIP, or general expression evaluation.
// The written register leaves `:freeregs` (see `xa-self-claim-param-reg`) before any later update is generated.
func xaCgSelfStoreParam(arg any, pname any, loc any, ctx any, mod any) any {
	return xaSelfClaimParamReg(
		loc,
		func() any {
			if alTruthy(xaFbipConsCdrMatch(arg, pname, loc, ctx, mod)) {
				return xaCgSelfStoreFbip(nth(1, arg), loc, ctx, mod)
			} else {
				vm := xaO2LinMatchAny(arg, pname, loc, ctx, mod)
				if (vm == nil) {
					return xaCgSelfStoreExpr(arg, loc, ctx, mod)
				} else {
					return xaCgSelfStoreVlin(vm, loc, ctx, mod)
				}
			}
		}(),
	)
}

// A tail `let*` may hand a dead parameter's home register back to `:freeregs`; once a self-TCO update has written
// the new value there, drop and reserve it so an inlined callee or scratch binding in a later update cannot clobber it.
func xaSelfClaimParamReg(loc any, r any) any {
	if alEqual(alHead(loc), 0) {
		reg := nth(1, loc)
		c := alHead(r)
		if alTruthy(xaIntInListP(reg, xaFnctxXfcfreeregs(c))) {
			return alCons(xaCtxReserveReg(xaCtxWithFreeregs(c, xaO2UnrollDropReg(xaFnctxXfcfreeregs(c), reg, nil)), reg), alTail(r))
		} else {
			return r
		}
	} else {
		return r
	}
}

// Evaluate a self-TCO argument and write it into the parameter's register or stack slot, using atomic direct load when possible.
func xaCgSelfStoreExpr(arg any, loc any, ctx any, mod any) any {
	kind := alHead(loc)
	lidx := nth(1, loc)
	if (alEqual(kind, 0) && alTruthy(xaAtomP(arg))) {
		return alCons(ctx, xaEmitAtomInto(arg, lidx, ctx, mod))
	} else {
		saved := xaFnctxXfcslot(ctx)
		rr := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, rr)
		m1 := xaEmitStoreLoc(loc, 0, alTail(rr))
		return alCons(ctx1, m1)
	}
}

// Check whether any parameter of the current function lives unboxed in an XMM register (location kind 3).
func xaParlocsHasKind3P(parlocs any) any {
	if (parlocs == nil) {
		return nil
	} else if alEqual(alHead(alHead(parlocs)), 3) {
		return true
	} else {
		return xaParlocsHasKind3P(alTail(parlocs))
	}
}

// Partition changed self-TCO parameter updates into unboxed XMM (`kind 3`) updates and GPR/slot updates.
func xaSelfSplitK3(chg any, k3acc any, gpracc any) any {
	if (chg == nil) {
		return alCons(reverse(k3acc), reverse(gpracc))
	} else {
		it := alHead(chg)
		if alEqual(alHead(nth(2, it)), 3) {
			return xaSelfSplitK3(alTail(chg), alCons(it, k3acc), gpracc)
		} else {
			return xaSelfSplitK3(alTail(chg), k3acc, alCons(it, gpracc))
		}
	}
}

// Verify all changed XMM f64 self-TCO arguments can be evaluated directly into scratch XMM registers without boxing.
func xaSelfK3AllUnboxableP(k3s any, idx any, ctx any, mod any) any {
	if (k3s == nil) {
		return true
	} else if alTruthy(xaF64UnboxableP(alHead(alHead(k3s)), ctx, mod, idx)) {
		return xaSelfK3AllUnboxableP(alTail(k3s), (idx + 1), ctx, mod)
	} else {
		return nil
	}
}

// Evaluate unboxed f64 self-TCO arguments sequentially into scratch registers `xmm0..xmmN`.
func xaCgSelfK3EvalXmm(k3s any, idx any, ctx any, mod any) any {
	if (k3s == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64Unboxed(alHead(alHead(k3s)), idx, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return xaCgSelfK3EvalXmm(alTail(k3s), (idx + 1), ctx1, alTail(r1))
	}
}

// Move evaluated scratch XMM values into their final unboxed parameter XMM home registers.
func xaCgSelfK3CopyXmm(k3s any, idx any, mod any) any {
	if (k3s == nil) {
		return mod
	} else {
		txmm := nth(1, nth(2, alHead(k3s)))
		m1 := func() any { if alEqual(txmm, idx) { return mod }; return xaEmit(mod, movsdXx(txmm, idx)) }()
		return xaCgSelfK3CopyXmm(alTail(k3s), (idx + 1), m1)
	}
}

// Identify typed parameters in a self-TCO step whose new argument is not statically proven to match the declared parameter type.
func xaSelfCollectGuards(args any, pnames any, parlocs any, ptypes any, ctx any, mod any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		arg := alHead(args)
		pname := alHead(pnames)
		loc := alHead(parlocs)
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
			return xaSelfCollectGuards(alTail(args), alTail(pnames), alTail(parlocs), rpt, ctx, mod, acc)
		} else if (alTruthy(xaSelfUnchangedP(arg, pname, loc, ctx)) &&
			(xaAvlGet(pname, xaFnctxXfcmut(ctx)) == nil)) {
			return xaSelfCollectGuards(alTail(args), alTail(pnames), alTail(parlocs), rpt, ctx, mod, acc)
		} else if alEqual(xaExprType(arg, ctx, mod), pt) {
			return xaSelfCollectGuards(alTail(args), alTail(pnames), alTail(parlocs), rpt, ctx, mod, acc)
		} else {
			return xaSelfCollectGuards(
				alTail(args),
				alTail(pnames),
				alTail(parlocs),
				rpt,
				ctx,
				mod,
				alCons(alCons(pt, loc), acc),
			)
		}
	}
}

// Emit a runtime parameter type guard on a register or stack-slot parameter before jumping back to the self-TCO loop header.
func xaCgEmitSelfLocGuard(pt any, loc any, mod any) any {
	kind := alHead(loc)
	lidx := nth(1, loc)
	if alEqual(kind, 0) {
		return xaCgEmitTypeGuard(pt, lidx, 0, 7, nil, mod)
	} else if alEqual(kind, 1) {
		m1 := xaEmit(mod, movRm(0, 5, xaSlotOff(lidx)))
		return xaCgEmitTypeGuard(pt, 0, 7, 6, nil, m1)
	} else {
		return mod
	}
}

// Emit all required parameter type guards for changed self-TCO arguments.
func xaCgEmitSelfGuards(guards any, mod any) any {
	if (guards == nil) {
		return mod
	} else {
		g := alHead(guards)
		return xaCgEmitSelfGuards(alTail(guards), xaCgEmitSelfLocGuard(alHead(g), alTail(g), mod))
	}
}

// Pop leaf-function self-TCO arguments off the stack, unboxing and type-checking kind-3 XMM f64 parameters.
func xaCgSelfPopK3OrGpr(revlocs any, mod any) any {
	if (revlocs == nil) {
		return mod
	} else {
		loc := alHead(revlocs)
		kind := alHead(loc)
		lidx := nth(1, loc)
		if alEqual(kind, 3) {
			m1 := xaEmit(mod, pop(0))
			m1g := xaCgEmitTypeGuard("f64", 0, 7, 6, nil, m1)
			return xaCgSelfPopK3OrGpr(alTail(revlocs), xaEmit(m1g, movsdXm(lidx, 0, 3)))
		} else {
			return xaCgSelfPopK3OrGpr(alTail(revlocs), xaEmit(mod, pop(lidx)))
		}
	}
}

// Reload spilled non-leaf self-TCO arguments into XMM (with f64 guard/unbox), GPR, or stack-slot parameter homes.
func xaCgSelfMoveK3OrGpr(locs any, base any, idx any, mod any) any {
	if (locs == nil) {
		return mod
	} else {
		loc := alHead(locs)
		sl := (base + idx)
		off := xaSlotOff(sl)
		kind := alHead(loc)
		lidx := nth(1, loc)
		if alEqual(kind, 3) {
			return xaEmit(
				mod,
				movRm(0, 5, off),
				xaCgEmitTypeGuard("f64", 0, 7, 6, nil),
				movsdXm(lidx, 0, 3),
				xaCgSelfMoveK3OrGpr(alTail(locs), base, (idx + 1)),
			)
		} else if alEqual(kind, 0) {
			return xaCgSelfMoveK3OrGpr(alTail(locs), base, (idx + 1), xaEmit(mod, movRm(lidx, 5, off)))
		} else {
			return xaEmit(
				mod,
				movRm(0, 5, off),
				movMr(5, xaSlotOff(lidx), 0),
				xaCgSelfMoveK3OrGpr(alTail(locs), base, (idx + 1)),
			)
		}
	}
}

// General spill-and-reload fallback for self-TCO functions that have unboxed XMM parameters when direct XMM evaluation cannot apply.
func xaCgSelfTcoK3Fallback(chg any, guards any, ctx any, mod any) any {
	cargs := xaSelfExtractArgs(chg, nil)
	clocs := xaSelfExtractLocs(chg, nil)
	if alTruthy(xaFnctxXfcleaf(ctx)) {
		ev := xaCgSelfPushArgs(cargs, ctx, mod)
		m1 := xaCgSelfPopK3OrGpr(reverse(clocs), alTail(ev))
		m2 := xaCgEmitSelfGuards(guards, m1)
		return alCons(alHead(ev), xaEmit(m2, jmp(xaFnctxXfcbodylbl(alHead(ev)))))
	} else {
		cnt := xaListLen(chg)
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlots(cnt, ctx)
		base := alHead(sp)
		ctx1 := alTail(sp)
		ev := func() any { if (alTruthy(xaCmodO2P(mod)) && alTruthy(xaSelfHasVlinOrMlinP(chg, ctx1, mod))) { return xaCgSelfEvalChgToSlots(chg, base, xaFnctxXfcslot(ctx1), ctx1, mod) }; return xaCgEvalArgsToSlots(cargs, base, ctx1, mod) }()
		ctx2 := xaCtxRestoreCar(saved, ev)
		__th_1 := ev
		__th_2 := alTail(__th_1)
		__th_3 := xaCgSelfMoveK3OrGpr(clocs, base, 0, __th_2)
		__th_4 := xaCgEmitSelfGuards(guards, __th_3)
		__th_5 := xaCmodEmit([]any{7, xaFnctxXfcbodylbl(ctx2)}, __th_4)
		return alCons(ctx2, __th_5)
	}
}

// Compile self-TCO jumps for functions with unboxed XMM f64 parameters, avoiding heap boxing when GPR updates are call-free.
func xaCgSelfTcoK3(chg any, guards any, ctx any, mod any) any {
	sp := xaSelfSplitK3(chg, nil, nil)
	k3s := alHead(sp)
	gprs := alTail(sp)
	if (k3s == nil) {
		r1 := xaCgSelfTcoGprBody(gprs, ctx, mod)
		m1 := xaCgEmitSelfGuards(guards, alTail(r1))
		return alCons(alHead(r1), xaEmit(m1, jmp(xaFnctxXfcbodylbl(alHead(r1)))))
	} else if ((xaListLen(k3s) <= 4) &&
		alTruthy(xaSelfK3AllUnboxableP(k3s, 0, ctx, mod)) &&
		alTruthy(xaO2CallfreeExprsP(xaSelfExtractArgs(gprs, nil), ctx, mod))) {
		ek := xaCgSelfK3EvalXmm(k3s, 0, ctx, mod)
		rg := func() any { if (gprs == nil) { return ek }; return xaCgSelfTcoGprBody(gprs, alHead(ek), alTail(ek)) }()
		m1 := xaCgSelfK3CopyXmm(k3s, 0, alTail(rg))
		m2 := xaCgEmitSelfGuards(guards, m1)
		return alCons(alHead(rg), xaEmit(m2, jmp(xaFnctxXfcbodylbl(alHead(rg)))))
	} else {
		return xaCgSelfTcoK3Fallback(chg, guards, ctx, mod)
	}
}

// Dispatch changed GPR/slot self-TCO parameter updates to the 1-arg, 2-arg conflict-aware, or multi-arg peeling emitters.
func xaCgSelfTcoGprBody(chg any, ctx any, mod any) any {
	nchg := xaListLen(chg)
	if alEqual(nchg, 1) {
		return xaCgSelfTco1Body(alHead(chg), ctx, mod)
	} else if alEqual(nchg, 2) {
		return xaCgSelfTco2Body(alHead(chg), nth(1, chg), ctx, mod)
	} else {
		return xaCgSelfTcoMultiBody(chg, ctx, mod)
	}
}

// Compile a self-recursive tail call into an in-place parameter update and jump to the loop body label with required type guards.
func xaCgSelfTcoSmart(args any, ctx any, mod any) any {
	chg := xaSelfCollectChanged(args, xaFnctxXfcparams(ctx), xaFnctxXfcparlocs(ctx), ctx, nil)
	if (chg == nil) {
		return alCons(ctx, xaEmit(mod, jmp(xaFnctxXfcbodylbl(ctx))))
	} else {
		ptypes := xaTypFnParams(xaFnctxXfcfn(ctx), mod)
		guards := func() any { if (ptypes == nil) { return nil }; return xaSelfCollectGuards(args, xaFnctxXfcparams(ctx), xaFnctxXfcparlocs(ctx), ptypes, ctx, mod, nil) }()
		if alTruthy(xaParlocsHasKind3P(xaFnctxXfcparlocs(ctx))) {
			return xaCgSelfTcoK3(chg, guards, ctx, mod)
		} else {
			r1 := xaCgSelfTcoGprBody(chg, ctx, mod)
			m1 := xaCgEmitSelfGuards(guards, alTail(r1))
			return alCons(alHead(r1), xaEmit(m1, jmp(xaFnctxXfcbodylbl(alHead(r1)))))
		}
	}
}

// Emit a single changed parameter update for self-TCO.
func xaCgSelfTco1Body(c1 any, ctx any, mod any) any {
	return xaCgSelfStoreParam(alHead(c1), nth(1, c1), nth(2, c1), ctx, mod)
}

// Collect all currently visible lexical variable names aliased to a given register or stack slot location.
func xaEnvVarsAtLoc(env any, kind any, lidx any, seen any, acc any) any {
	if (env == nil) {
		return acc
	} else {
		ent := alHead(env)
		vname := alHead(ent)
		if ((stringp(vname) == nil) || ((xaAvlGet(vname, seen) == nil) == nil)) {
			return xaEnvVarsAtLoc(alTail(env), kind, lidx, seen, acc)
		} else {
			nseen := xaAvlPut(vname, true, seen)
			vloc := alTail(ent)
			if (alEqual(alHead(vloc), kind) && alEqual(nth(1, vloc), lidx)) {
				return xaEnvVarsAtLoc(alTail(env), kind, lidx, nseen, alCons(vname, acc))
			} else {
				return xaEnvVarsAtLoc(alTail(env), kind, lidx, nseen, acc)
			}
		}
	}
}

// Check whether an expression references any variable name from a given list.
func xaExprUsesAnyVarP(expr any, vnames any) any {
	if (vnames == nil) {
		return nil
	} else if alTruthy(xaExprUsesVarP(expr, alHead(vnames))) {
		return true
	} else {
		return xaExprUsesAnyVarP(expr, alTail(vnames))
	}
}

// Determine whether evaluating an expression reads the parameter or any lexical alias sharing its target location.
func xaExprConflictsLocP(expr any, pname any, loc any, ctx any) any {
	aliases := xaEnvVarsAtLoc(xaFnctxXfcenv(ctx), alHead(loc), nth(1, loc), nil, nil)
	return xaExprUsesAnyVarP(expr, alCons(pname, aliases))
}

// Emit two changed self-TCO updates without spilling whenever one order avoids location clobbering (reordering pure expressions).
func xaCgSelfTco2Body(c1 any, c2 any, ctx any, mod any) any {
	a1 := alHead(c1)
	p1 := nth(1, c1)
	l1 := nth(2, c1)
	a2 := alHead(c2)
	p2 := nth(1, c2)
	l2 := nth(2, c2)
	if (xaExprConflictsLocP(a2, p1, l1, ctx) == nil) {
		return xaCgSelfTco2SeqBody(a1, p1, l1, a2, p2, l2, ctx, mod)
	} else if ((xaExprConflictsLocP(a1, p2, l2, ctx) == nil) &&
		alTruthy(xaPureExprP(a1, ctx, mod)) &&
		alTruthy(xaPureExprP(a2, ctx, mod))) {
		return xaCgSelfTco2SeqBody(a2, p2, l2, a1, p1, l1, ctx, mod)
	} else {
		return xaCgSelfTcoSpillBody([]any{c1, c2}, ctx, mod)
	}
}

// Emit two non-conflicting self-TCO parameter updates directly in sequence.
func xaCgSelfTco2SeqBody(e1 any, p1 any, l1 any, e2 any, p2 any, l2 any, ctx any, mod any) any {
	r1 := xaCgSelfStoreParam(e1, p1, l1, ctx, mod)
	return xaCgSelfStoreParam(e2, p2, l2, alHead(r1), alTail(r1))
}

// Project the argument expressions out of a list of changed self-TCO `(arg pname loc)` items.
func xaSelfExtractArgs(chg any, acc any) any {
	if (chg == nil) {
		return reverse(acc)
	} else {
		return xaSelfExtractArgs(alTail(chg), alCons(alHead(alHead(chg)), acc))
	}
}

// Project the destination locations out of a list of changed self-TCO `(arg pname loc)` items.
func xaSelfExtractLocs(chg any, acc any) any {
	if (chg == nil) {
		return reverse(acc)
	} else {
		return xaSelfExtractLocs(alTail(chg), alCons(nth(2, alHead(chg)), acc))
	}
}

// Check whether any remaining self-TCO update expression depends on a location about to be overwritten.
func xaSelfItemsConflictLocP(items any, pname any, loc any, ctx any) any {
	if (items == nil) {
		return nil
	} else if alTruthy(xaExprConflictsLocP(alHead(alHead(items)), pname, loc, ctx)) {
		return true
	} else {
		return xaSelfItemsConflictLocP(alTail(items), pname, loc, ctx)
	}
}

// Pick a conflict-free self-TCO parameter update that can be written directly in place (only reordering pure expressions).
func xaSelfPickPeel(rem any, prev any, ctx any, mod any) any {
	if (rem == nil) {
		return nil
	} else {
		it := alHead(rem)
		tail := alTail(rem)
		arg := alHead(it)
		pname := nth(1, it)
		loc := nth(2, it)
		if (prev == nil) {
			if (xaSelfItemsConflictLocP(tail, pname, loc, ctx) == nil) {
				return alCons(it, tail)
			} else if alTruthy(xaPureExprP(arg, ctx, mod)) {
				return xaSelfPickPeel(tail, alCons(it, prev), ctx, mod)
			} else {
				return nil
			}
		} else if (xaPureExprP(arg, ctx, mod) == nil) {
			return nil
		} else if ((xaSelfItemsConflictLocP(prev, pname, loc, ctx) == nil) &&
			(xaSelfItemsConflictLocP(tail, pname, loc, ctx) == nil)) {
			return alCons(it, xaRevPrepend(prev, tail))
		} else {
			return xaSelfPickPeel(tail, alCons(it, prev), ctx, mod)
		}
	}
}

// Repeatedly peel conflict-free self-TCO updates in place and spill only the remaining cyclic/conflicting subset.
func xaCgSelfTcoMultiBody(chg any, ctx any, mod any) any {
	if (chg == nil) {
		return alCons(ctx, mod)
	} else if (alTail(chg) == nil) {
		return xaCgSelfTco1Body(alHead(chg), ctx, mod)
	} else {
		pick := xaSelfPickPeel(chg, nil, ctx, mod)
		if (pick == nil) {
			return xaCgSelfTcoSpillBody(chg, ctx, mod)
		} else {
			it := alHead(pick)
			nrem := alTail(pick)
			r1 := xaCgSelfStoreParam(alHead(it), nth(1, it), nth(2, it), ctx, mod)
			return xaCgSelfTcoMultiBody(nrem, alHead(r1), alTail(r1))
		}
	}
}

// Evaluate leaf-function self-TCO arguments and push them onto the hardware stack to resolve cycles without frame slots.
func xaCgSelfPushArgs(cargs any, ctx any, mod any) any {
	if (cargs == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		rr := xaCgExpr(alHead(cargs), nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, rr)
		m1 := xaEmit(alTail(rr), push(0))
		return xaCgSelfPushArgs(alTail(cargs), ctx1, m1)
	}
}

// Pop pushed leaf-function self-TCO values in reverse order into their destination parameter registers.
func xaCgSelfPopLocs(revlocs any, mod any) any {
	if (revlocs == nil) {
		return mod
	} else {
		loc := alHead(revlocs)
		lidx := nth(1, loc)
		return xaCgSelfPopLocs(alTail(revlocs), xaEmit(mod, pop(lidx)))
	}
}

// Check whether every expression in a list has the exact static type `ty`.
func xaO2AllTypeP(args any, ty any, ctx any, mod any) any {
	if (args == nil) {
		return true
	} else if alEqual(xaExprType(alHead(args), ctx, mod), ty) {
		return xaO2AllTypeP(alTail(args), ty, ctx, mod)
	} else {
		return nil
	}
}

// Check whether a static type supports `len` without throwing a runtime type error.
func xaO2LenSafeTypeP(ty any, mod any) any {
	if (stringp(ty) == nil) {
		return nil
	} else if (alEqual(ty, "str") ||
		alEqual(ty, "vec") ||
		alEqual(ty, "map") ||
		alEqual(ty, "i64-vec") ||
		alEqual(ty, "f64-vec") ||
		alEqual(ty, "slice") ||
		alEqual(ty, "f32-vec") ||
		alEqual(ty, "i32-vec") ||
		alEqual(ty, "u8-vec")) {
		return true
	} else {
		return alOr(xaAdtTypeP(ty, mod), func() any { return numberp(xaTypStructNf(ty, mod)) })
	}
}

// Recognize fixnum arithmetic/bitwise/comparison builtins that cannot throw once operands are proven fixnums.
func xaO2SpillFxOpP(hname any, argc any) any {
	if (alEqual(hname, "fx-") && (alEqual(argc, 1) || alEqual(argc, 2))) {
		return true
	} else if (!(alEqual(argc, 2))) {
		return nil
	} else {
		return (alEqual(hname, "fx+") ||
			alEqual(hname, "fx*") ||
			alEqual(hname, "fxand") ||
			alEqual(hname, "fxor") ||
			alEqual(hname, "fxxor") ||
			alEqual(hname, "fxshl") ||
			alEqual(hname, "fxshr") ||
			alEqual(hname, "fx<") ||
			alEqual(hname, "fx>") ||
			alEqual(hname, "fx<=") ||
			alEqual(hname, "fx>=") ||
			alEqual(hname, "fx="))
	}
}

// Recognize generic numeric builtins that are total/error-free once operands are proven fixnums or f64s.
func xaO2SpillNumOpP(hname any, argc any) any {
	if (alEqual(hname, "-") && (alEqual(argc, 1) || alEqual(argc, 2))) {
		return true
	} else if (!(alEqual(argc, 2))) {
		return nil
	} else {
		return (alEqual(hname, "+") ||
			alEqual(hname, "*") ||
			alEqual(hname, "<") ||
			alEqual(hname, ">") ||
			alEqual(hname, "<=") ||
			alEqual(hname, ">=") ||
			alEqual(hname, "="))
	}
}

// Recognize `f64` arithmetic and comparison builtins that are total once operands are proven `f64`.
func xaO2SpillF64OpP(hname any, argc any) any {
	if (!(alEqual(argc, 2))) {
		return nil
	} else {
		return (alEqual(hname, "f64+") ||
			alEqual(hname, "f64-") ||
			alEqual(hname, "f64*") ||
			alEqual(hname, "f64<") ||
			alEqual(hname, "f64>") ||
			alEqual(hname, "f64<=") ||
			alEqual(hname, "f64>=") ||
			alEqual(hname, "f64="))
	}
}

// Recognize pure, total type-predicate and equality builtins safe to reorder across FBIP spills.
func xaO2SpillPredOpP(hname any, argc any) any {
	if (alEqual(argc, 2) && (alEqual(hname, "eq") || alEqual(hname, "equal"))) {
		return true
	} else if (!(alEqual(argc, 1))) {
		return nil
	} else {
		return (alEqual(hname, "not") ||
			alEqual(hname, "null") ||
			alEqual(hname, "pairp") ||
			alEqual(hname, "numberp") ||
			alEqual(hname, "stringp") ||
			alEqual(hname, "symbolp") ||
			alEqual(hname, "vecp") ||
			alEqual(hname, "mapp") ||
			alEqual(hname, "f64p") ||
			alEqual(hname, "i64-vecp") ||
			alEqual(hname, "f64-vecp") ||
			alEqual(hname, "f32-vecp") ||
			alEqual(hname, "i32-vecp") ||
			alEqual(hname, "u8-vecp") ||
			alEqual(hname, "functionp") ||
			alEqual(hname, "pidp") ||
			alEqual(hname, "slicep"))
	}
}

// Verify a builtin call is pure and cannot raise a runtime error under the current inferred operand types.
func xaO2SpillSafeOpP(hname any, args any, argc any, ctx any, mod any) any {
	if alTruthy(xaO2SpillPredOpP(hname, argc)) {
		return true
	} else if alTruthy(xaO2SpillFxOpP(hname, argc)) {
		return xaO2AllTypeP(args, 1, ctx, mod)
	} else if alTruthy(xaO2SpillNumOpP(hname, argc)) {
		if alTruthy(xaO2AllTypeP(args, 1, ctx, mod)) {
			return true
		} else if (alEqual(argc, 2) &&
			(alEqual(hname, "+") ||
				alEqual(hname, "-") ||
				alEqual(hname, "*") ||
				alEqual(hname, "<") ||
				alEqual(hname, ">") ||
				alEqual(hname, "="))) {
			return xaO2AllTypeP(args, "f64", ctx, mod)
		} else {
			return nil
		}
	} else if alTruthy(xaO2SpillF64OpP(hname, argc)) {
		return xaO2AllTypeP(args, "f64", ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "len")) {
		return xaO2LenSafeTypeP(xaExprType(alHead(args), ctx, mod), mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "string-length")) {
		return alEqual(xaExprType(alHead(args), ctx, mod), "str")
	} else if (alEqual(argc, 1) && alEqual(hname, "vec-len")) {
		ty := xaExprType(alHead(args), ctx, mod)
		return alOr(
			alEqual(ty, "vec"),
			func() any {
				return alOr(
					xaAdtTypeP(ty, mod),
					func() any {
						return (stringp(ty) && numberp(xaTypStructNf(ty, mod)))
					},
				)
			},
		)
	} else if (alEqual(argc, 1) && alEqual(hname, "i64-vec-len")) {
		return alEqual(xaExprType(alHead(args), ctx, mod), "i64-vec")
	} else if (alEqual(argc, 1) && alEqual(hname, "f64-vec-len")) {
		return alEqual(xaExprType(alHead(args), ctx, mod), "f64-vec")
	} else if (alEqual(argc, 1) && alEqual(hname, "f32-vec-len")) {
		return alEqual(xaExprType(alHead(args), ctx, mod), "f32-vec")
	} else if (alEqual(argc, 1) && alEqual(hname, "i32-vec-len")) {
		return alEqual(xaExprType(alHead(args), ctx, mod), "i32-vec")
	} else if (alEqual(argc, 1) && alEqual(hname, "u8-vec-len")) {
		return alEqual(xaExprType(alHead(args), ctx, mod), "u8-vec")
	} else {
		return nil
	}
}

// Worklist verifier proving expressions are side-effect-free and error-free so reordering around linear FBIP updates is sound.
func xaO2SpillSafeLoop(stk any, mod any) any {
	if (stk == nil) {
		return true
	} else {
		item := alHead(stk)
		rem := alTail(stk)
		expr := alHead(item)
		ctx := alTail(item)
		if ((expr == nil) || numberp(expr) || stringp(expr)) {
			return xaO2SpillSafeLoop(rem, mod)
		} else if symbolp(expr) {
			sn := alStr(expr)
			if (alEqual(sn, "t") || ((xaLexLookup(sn, xaFnctxXfcenv(ctx)) == nil) == nil)) {
				return xaO2SpillSafeLoop(rem, mod)
			} else {
				return nil
			}
		} else if (pairp(expr) == nil) {
			return nil
		} else {
			hd := alHead(expr)
			if (symbolp(hd) == nil) {
				return nil
			} else {
				hname := alStr(hd)
				args := alTail(expr)
				if (alEqual(hname, "quote") || alEqual(hname, "__xa_vec_lit")) {
					return xaO2SpillSafeLoop(rem, mod)
				} else if alEqual(hname, "__xa_uniq") {
					return xaO2SpillSafeLoop(
						func() any { if pairp(alTail(args)) { return alCons(alCons(nth(1, args), ctx), rem) }; return rem }(),
						mod,
					)
				} else if (alEqual(hname, "and") || alEqual(hname, "or") || alEqual(hname, "progn")) {
					return xaO2SpillSafeLoop(xaO2CfPushList(args, ctx, rem), mod)
				} else if alEqual(hname, "if") {
					argc := xaListLen(args)
					if ((argc < 2) || (argc > 3)) {
						return nil
					} else {
						ctxThn := xaNarrowCtxForTest(alHead(args), ctx, mod)
						wl1 := alCons(alCons(alHead(args), ctx), alCons(alCons(nth(1, args), ctxThn), rem))
						wl2 := func() any { if alEqual(argc, 3) { return alCons(alCons(nth(2, args), ctx), wl1) }; return wl1 }()
						return xaO2SpillSafeLoop(wl2, mod)
					}
				} else if alEqual(hname, "let") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						pr := xaO2CfPushBnds(alHead(args), ctx, rem)
						if (pr == nil) {
							return nil
						} else {
							ctx2 := xaExprTypeBindLet(alHead(args), ctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), mod)
							return xaO2SpillSafeLoop(xaO2CfPushList(alTail(args), ctx2, alTail(pr)), mod)
						}
					}
				} else if alEqual(hname, "let*") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return nil
					} else {
						pr := xaO2CfLetstarStep(alHead(args), ctx, mod, rem)
						if (pr == nil) {
							return nil
						} else {
							return xaO2SpillSafeLoop(xaO2CfPushList(alTail(args), alHead(pr), alTail(pr)), mod)
						}
					}
				} else if (alTruthy(xaUnshadowedBuiltinP(hname, ctx, mod)) &&
					alTruthy(xaO2SpillSafeOpP(hname, args, xaListLen(args), ctx, mod))) {
					return xaO2SpillSafeLoop(xaO2CfPushList(args, ctx, rem), mod)
				} else {
					return nil
				}
			}
		}
	}
}

// Check that every expression in a list is pure and error-free for safe self-TCO spill reordering.
func xaO2SpillSafeExprsP(exprs any, ctx any, mod any) any {
	return xaO2SpillSafeLoop(xaO2CfPushList(exprs, ctx, nil), mod)
}

// Check that a single expression is pure and error-free for safe reordering.
func xaO2SpillSafeExprP(expr any, ctx any, mod any) any {
	return xaO2SpillSafeLoop([]any{alCons(expr, ctx)}, mod)
}

// Alias for `xa-o2-spill-safe-exprs-p` proving total purity across a list of expressions.
func xaO2TrulyPureExprsP(exprs any, ctx any, mod any) any {
	return xaO2SpillSafeExprsP(exprs, ctx, mod)
}

// Alias for `xa-o2-spill-safe-expr-p` proving total purity for a single expression.
func xaO2TrulyPureExprP(expr any, ctx any, mod any) any {
	return xaO2SpillSafeExprP(expr, ctx, mod)
}

// Check whether a linear-update target location is the final item in the changed self-TCO list.
func xaVlinIsLastChgP(chg any, vloc any) any {
	if (chg == nil) {
		return nil
	} else if (alTail(chg) == nil) {
		return xaLocEqP(nth(2, alHead(chg)), vloc)
	} else {
		return xaVlinIsLastChgP(alTail(chg), vloc)
	}
}

// Verify both the linear-update operands and sibling self-TCO arguments are pure/error-free before reordering.
func xaVlinArgsPureP(vp any, nvs any, ctx any, mod any) any {
	return xaO2SpillSafeExprsP(xaAppendFast(alTail(alHead(vp)), xaSelfExtractArgs(nvs, nil)), ctx, mod)
}

// Gate deciding whether a linear vector/map FBIP update can be deferred after evaluating sibling self-TCO arguments.
func xaVlinSpillReorderOkP(vp any, nvs any, ctx any, mod any) any {
	return xaVlinArgsPureP(vp, nvs, ctx, mod)
}

// Partition changed self-TCO updates into ordinary updates and linear vector/map FBIP updates.
func xaSelfSplitVlin(chg any, ctx any, mod any, nvacc any, vacc any) any {
	if (chg == nil) {
		return alCons(reverse(nvacc), reverse(vacc))
	} else {
		it := alHead(chg)
		vm := xaO2LinMatchAny(alHead(it), nth(1, it), nth(2, it), ctx, mod)
		if (vm == nil) {
			return xaSelfSplitVlin(alTail(chg), ctx, mod, alCons(it, nvacc), vacc)
		} else {
			return xaSelfSplitVlin(alTail(chg), ctx, mod, nvacc, alCons(alCons(vm, nth(2, it)), vacc))
		}
	}
}

// Check whether a self-TCO update list contains any vector-linear or map-linear FBIP candidate.
func xaSelfHasVlinOrMlinP(chg any, ctx any, mod any) any {
	if (chg == nil) {
		return nil
	} else {
		it := alHead(chg)
		if ((xaO2LinMatchAny(alHead(it), nth(1, it), nth(2, it), ctx, mod) == nil) == nil) {
			return true
		} else {
			return xaSelfHasVlinOrMlinP(alTail(chg), ctx, mod)
		}
	}
}

// Check whether any self-TCO argument appearing after a linear FBIP update reads the linear parameter's location.
func xaSelfVpConflictsAfterP(vloc any, chg any, ctx any) any {
	if (chg == nil) {
		return nil
	} else {
		it := alHead(chg)
		if alTruthy(xaLocEqP(nth(2, it), vloc)) {
			return xaSelfItemsConflictLocP(alTail(chg), nth(1, it), vloc, ctx)
		} else {
			return xaSelfVpConflictsAfterP(vloc, alTail(chg), ctx)
		}
	}
}

// Evaluate spilled self-TCO updates into temp slots, firing linear FBIP in place once no later argument reads that location.
func xaCgSelfEvalChgToSlots(chg any, curslot any, guardSlot any, ctx any, mod any) any {
	if (chg == nil) {
		return alCons(ctx, mod)
	} else {
		it := alHead(chg)
		rest := alTail(chg)
		arg := nth(0, it)
		pname := nth(1, it)
		loc := nth(2, it)
		lm := func() any { if (alTruthy(xaCmodO2P(mod)) && (xaFnctxXfcleaf(ctx) == nil)) { return xaO2LinMatchAny(arg, pname, loc, ctx, mod) }; return nil }()
		rr := func() any { if (((lm == nil) == nil) && (xaSelfItemsConflictLocP(rest, pname, loc, ctx) == nil)) { return xaCgFixed3(alHead(lm), alTail(lm), nil, ctx, mod) }; return xaCgExpr(arg, nil, ctx, mod) }()
		ctx1 := xaCtxRestoreCar(guardSlot, rr)
		m1 := xaEmit(alTail(rr), movMr(5, xaSlotOff(curslot), 0))
		return xaCgSelfEvalChgToSlots(rest, (curslot + 1), guardSlot, ctx1, m1)
	}
}

// Standard non-leaf self-TCO spill path: evaluate changed arguments to temp slots, then copy into parameter homes.
func xaCgSelfTcoSpillStd(cargs any, clocs any, chg any, ctx any, mod any) any {
	cnt := xaListLen(chg)
	saved := xaFnctxXfcslot(ctx)
	sp := xaCtxAllocSlots(cnt, ctx)
	base := alHead(sp)
	ctx1 := alTail(sp)
	ev := func() any { if (alTruthy(xaCmodO2P(mod)) && alTruthy(xaSelfHasVlinOrMlinP(chg, ctx1, mod))) { return xaCgSelfEvalChgToSlots(chg, base, xaFnctxXfcslot(ctx1), ctx1, mod) }; return xaCgEvalArgsToSlots(cargs, base, ctx1, mod) }()
	ctx2 := xaCtxRestoreCar(saved, ev)
	m1 := xaCgSelfMoveDirect(clocs, base, 0, alTail(ev))
	return alCons(ctx2, m1)
}

// Handle cyclic or conflicting self-TCO updates via leaf push/pop, reordered linear-FBIP spill, or standard temp-slot spill.
func xaCgSelfTcoSpillBody(chg any, ctx any, mod any) any {
	cargs := xaSelfExtractArgs(chg, nil)
	clocs := xaSelfExtractLocs(chg, nil)
	if alTruthy(xaFnctxXfcleaf(ctx)) {
		ev := xaCgSelfPushArgs(cargs, ctx, mod)
		m1 := xaCgSelfPopLocs(reverse(clocs), alTail(ev))
		return alCons(alHead(ev), m1)
	} else {
		spv := func() any { if alTruthy(xaCmodO2P(mod)) { return xaSelfSplitVlin(chg, ctx, mod, nil, nil) }; return nil }()
		if (((spv == nil) == nil) && pairp(alTail(spv)) && (alTail(alTail(spv)) == nil)) {
			nvs := alHead(spv)
			vp := alHead(alTail(spv))
			if (nvs == nil) {
				return xaCgSelfStoreVlin(alHead(vp), alTail(vp), ctx, mod)
			} else if (alTruthy(xaSelfVpConflictsAfterP(alTail(vp), chg, ctx)) &&
				alTruthy(xaVlinSpillReorderOkP(vp, nvs, ctx, mod))) {
				cnt := xaListLen(nvs)
				saved := xaFnctxXfcslot(ctx)
				sp := xaCtxAllocSlots(cnt, ctx)
				base := alHead(sp)
				ctx1 := alTail(sp)
				ev := xaCgEvalArgsToSlots(xaSelfExtractArgs(nvs, nil), base, ctx1, mod)
				ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), ev)
				vr := xaCgSelfStoreVlin(alHead(vp), alTail(vp), ctx2, alTail(ev))
				ctx3 := xaCtxRestoreCar(saved, vr)
				m1 := xaCgSelfMoveDirect(xaSelfExtractLocs(nvs, nil), base, 0, alTail(vr))
				return alCons(ctx3, m1)
			} else {
				return xaCgSelfTcoSpillStd(cargs, clocs, chg, ctx, mod)
			}
		} else {
			return xaCgSelfTcoSpillStd(cargs, clocs, chg, ctx, mod)
		}
	}
}

// Tear down the callee-saved frame and jump through `rt_tail_guard` with target label `flbl` and guard code `tg`.
func xaEmitTailGuardJmpTo(flbl any, tg any, mod any) any {
	return xaEmit(
		mod,
		movRm(15, 5, -32),
		movRm(14, 5, -24),
		movRm(3, 5, -16),
		movRr(4, 5),
		pop(5),
		leaRip(11, flbl),
		movRi(0, tg),
		jmp("rt_tail_guard"),
	)
}

// Emit the final call or tail-call jump (restoring callee-saved frame) to a direct user function label.
func xaCgDefunFinish(flbl any, intail any, ctx any, mod any) any {
	if (alEq(intail, alSym("tail-jmp")) || (alEqual(intail, true) && (xaCmodRetguard(mod) == nil))) {
		return alCons(ctx, xaEmitTailJmpTo(flbl, xaEmitProfExitIn(ctx, mod)))
	} else if (alEqual(intail, true) || alEq(intail, alSym("scalar-tail"))) {
		tg := xaCgTailGuardCode(xaCmodRetguard(mod), xaCgScalarReturnP(ctx, mod))
		if (numberp(tg) && (xaFnctxXfcleaf(ctx) == nil)) {
			return alCons(ctx, xaEmitTailGuardJmpTo(flbl, tg, xaEmitProfExitIn(ctx, mod)))
		} else {
			return alCons(ctx, xaFinishTail(true, ctx, xaEmit(mod, call(flbl))))
		}
	} else {
		m0 := xaClearMvIf2(intail, mod)
		return alCons(ctx, xaEmit(m0, call(flbl)))
	}
}

// Fast-path direct 1-argument user function call loading the argument into rdi (7) without spill slots.
func xaCgDefunCall1(flbl any, arg0 any, intail any, ctx any, mod any) any {
	if alTruthy(xaAtomP(arg0)) {
		return xaCgDefunFinish(flbl, intail, ctx, xaEmitAtomInto(arg0, 7, ctx, mod))
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg0, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), movRr(7, 0))
		return xaCgDefunFinish(flbl, intail, ctx1, m1)
	}
}

// Check whether an atomic expression is a local variable living in a specific GPR `reg`.
func xaCgAtomReadsRegP(expr any, reg any, ctx any) any {
	if (symbolp(expr) == nil) {
		return nil
	} else {
		loc := xaLexLookup(alStr(expr), xaFnctxXfcenv(ctx))
		return ((!(loc == nil)) && alEqual(alHead(loc), 0) && alEqual(nth(1, loc), reg))
	}
}

// Check whether an atomic expression is pure, immutable, and survives arbitrary subexpression evaluation without clobber.
func xaCgAtomCallSafeP(expr any, ctx any) any {
	if (alTruthy(xaAtomInP(expr, ctx)) && alTruthy(xaCgAtomPureP(expr, ctx))) {
		if symbolp(expr) {
			loc := xaLexLookup(alStr(expr), xaFnctxXfcenv(ctx))
			if ((!(loc == nil)) && alEqual(alHead(loc), 0)) {
				return xaCgCalleeSavedP(nth(1, loc))
			} else {
				return true
			}
		} else {
			return true
		}
	} else {
		return nil
	}
}

// Scan call arguments returning `nil` if all are atomic, the sole non-atomic index `0..argc-1`, or `-1` if 2+ are non-atomic.
func xaCgFindNonatomIdx(args any, idx any, nonidx any, ctx any) any {
	if (args == nil) {
		return nonidx
	} else if alTruthy(xaAtomInP(alHead(args), ctx)) {
		return xaCgFindNonatomIdx(alTail(args), (idx + 1), nonidx, ctx)
	} else if (nonidx == nil) {
		return xaCgFindNonatomIdx(alTail(args), (idx + 1), idx, ctx)
	} else {
		return -1
	}
}

// Verify that every leading argument before index `k` is pure and call-safe so evaluating argument `k` first preserves semantics.
func xaCgLeadingCallSafeP(args any, idx any, k any, ctx any) any {
	if ((args == nil) || (idx >= k)) {
		return true
	} else if (xaCgAtomCallSafeP(alHead(args), ctx) == nil) {
		return nil
	} else {
		return xaCgLeadingCallSafeP(alTail(args), (idx + 1), k, ctx)
	}
}

// Load all atomic arguments (skipping index `skipidx` if non-nil) directly into System V argument registers `0..argc-1`.
func xaCgLoadFastAtoms(args any, idx any, skipidx any, ctx any, mod any) any {
	if (args == nil) {
		return mod
	} else if ((!(skipidx == nil)) && alEqual(idx, skipidx)) {
		return xaCgLoadFastAtoms(alTail(args), (idx + 1), skipidx, ctx, mod)
	} else {
		return xaCgLoadFastAtoms(
			alTail(args),
			(idx + 1),
			skipidx,
			ctx,
			xaEmitAtomInto(alHead(args), xaArgReg(idx), ctx, mod),
		)
	}
}

// Zero-spill direct call fast path for `2..6` arguments when at most one argument (at index `0..3`) is non-atomic.
func xaCgDefunCallFast(flbl any, args any, nonidx any, intail any, ctx any, mod any) any {
	if (nonidx == nil) {
		return xaCgDefunFinish(flbl, intail, ctx, xaCgLoadFastAtoms(args, 0, nil, ctx, mod))
	} else {
		saved := xaFnctxXfcslot(ctx)
		rk := xaCgExpr(nth(nonidx, args), nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, rk)
		__th_1 := xaEmit(alTail(rk), movRr(xaArgReg(nonidx), 0))
		__th_2 := xaCgLoadFastAtoms(args, 0, nonidx, ctx1, __th_1)
		return xaCgDefunFinish(flbl, intail, ctx1, __th_2)
	}
}

// Evaluate arguments for an inlined callee, aliasing immutable local symbols directly and binding expressions to regs/slots.
func xaCgInlineEvalArgs(params any, args any, outerctx any, curctx any, ienv any, mod any) any {
	if (params == nil) {
		return []any{ienv, curctx, mod}
	} else {
		pname := alStr(alHead(params))
		arg := alHead(args)
		if symbolp(arg) {
			return xaCgInlineArgSym(pname, arg, alTail(params), alTail(args), outerctx, curctx, ienv, mod)
		} else {
			return xaCgInlineArgExpr(pname, arg, alTail(params), alTail(args), outerctx, curctx, ienv, mod)
		}
	}
}

// Zero-copy fast path aliasing an inlined parameter directly to an unboxed immutable caller variable's location.
func xaCgInlineArgSym(pname any, arg any, remp any, rema any, outerctx any, curctx any, ienv any, mod any) any {
	aname := alStr(arg)
	aloc := xaLexLookup(aname, xaFnctxXfcenv(outerctx))
	isbox := ((xaAvlGet(aname, xaFnctxXfcboxed(outerctx)) == nil) == nil)
	ismut := ((xaAvlGet(aname, xaFnctxXfcmut(outerctx)) == nil) == nil)
	if (((aloc == nil) == nil) && (isbox == nil) && (ismut == nil)) {
		return xaCgInlineEvalArgs(remp, rema, outerctx, curctx, alCons(alCons(pname, aloc), ienv), mod)
	} else {
		return xaCgInlineArgExpr(pname, arg, remp, rema, outerctx, curctx, ienv, mod)
	}
}

// Evaluate a non-aliased argument of an inlined callee into a free callee-saved register or a stack slot.
func xaCgInlineArgExpr(pname any, arg any, remp any, rema any, outerctx any, curctx any, ienv any, mod any) any {
	fregs := xaFnctxXfcfreeregs(curctx)
	if ((fregs == nil) == nil) {
		return xaCgInlineArgReg(
			pname,
			arg,
			alHead(fregs),
			alTail(fregs),
			remp,
			rema,
			outerctx,
			curctx,
			ienv,
			mod,
		)
	} else {
		sp := xaCtxAllocSlot(curctx)
		sl := alHead(sp)
		ctx1 := alTail(sp)
		evctx := xaFnctxUpd(
			outerctx,
			_slot,
			xaFnctxXfcslot(ctx1),
			_maxslot,
			xaFnctxXfcmaxslot(ctx1),
			_freeregs,
			xaFnctxXfcfreeregs(ctx1),
		)
		rr := xaCgExpr(arg, nil, evctx, mod)
		ctx2 := xaFnctxUpd(ctx1, _maxslot, xaFnctxXfcmaxslot(alHead(rr)))
		mod2 := xaEmit(alTail(rr), movMr(5, xaSlotOff(sl), 0))
		nenv := alCons(alCons(pname, []any{1, sl, 0}), ienv)
		return xaCgInlineEvalArgs(remp, rema, outerctx, ctx2, nenv, mod2)
	}
}

// Evaluate an inlined argument expression into a free callee-saved register and reserve it against subsequent arguments.
func xaCgInlineArgReg(pname any, arg any, reg any, remregs any, remp any, rema any, outerctx any, curctx any, ienv any, mod any) any {
	evctx := xaFnctxUpd(
		outerctx,
		_slot,
		xaFnctxXfcslot(curctx),
		_maxslot,
		xaFnctxXfcmaxslot(curctx),
		_freeregs,
		xaFnctxXfcfreeregs(curctx),
	)
	if alTruthy(xaAtomP(arg)) {
		return xaCgInlineArgRegAtom(pname, arg, reg, remregs, remp, rema, outerctx, curctx, evctx, ienv, mod)
	} else {
		rr := xaCgExpr(arg, nil, evctx, mod)
		ctx2 := xaFnctxUpd(curctx, _maxslot, xaFnctxXfcmaxslot(alHead(rr)), _freeregs, remregs)
		outerctx2 := xaCtxReserveReg(outerctx, reg)
		mod2 := xaEmit(alTail(rr), movRr(reg, 0))
		nenv := alCons(alCons(pname, []any{0, reg, 0}), ienv)
		return xaCgInlineEvalArgs(remp, rema, outerctx2, ctx2, nenv, mod2)
	}
}

// Atomic fast path loading an inlined argument directly into a free callee-saved register.
func xaCgInlineArgRegAtom(pname any, arg any, reg any, remregs any, remp any, rema any, outerctx any, curctx any, evctx any, ienv any, mod any) any {
	mod2 := xaEmitAtomInto(arg, reg, evctx, mod)
	ctx2 := xaFnctxUpd(curctx, _freeregs, remregs)
	outerctx2 := xaCtxReserveReg(outerctx, reg)
	nenv := alCons(alCons(pname, []any{0, reg, 0}), ienv)
	return xaCgInlineEvalArgs(remp, rema, outerctx2, ctx2, nenv, mod2)
}

// Seed the inlined callee's static type and FBIP unique-ownership table from the caller's argument expressions.
func xaInlineFixEnv(params any, args any, pu any, ctx any, mod any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		pname := alStr(alHead(params))
		arg := alHead(args)
		flg := xaFixFlag(nil, nil, arg, ctx, mod)
		pt := func() any { if (pu == nil) { return nil }; return alHead(pu) }()
		rpu := func() any { if (pu == nil) { return nil }; return alTail(pu) }()
		acc1 := alCons(alCons(pname, flg), acc)
		acc2 := func() any { if ((!(pt == nil)) && (!(xaCgUniqueExprBase(arg, ctx, mod) == nil))) { return alCons(alCons(alCat("__u:", pname), alCons(pt, xaCgArenaDepth(ctx))), acc1) }; return acc1 }()
		return xaInlineFixEnv(alTail(params), alTail(args), rpu, ctx, mod, acc2)
	}
}

// Inline a small user function directly at an expression call site in a fresh child `xa-fnctx`.
func xaCgInlineCallExpr(hname any, irec any, args any, intail any, ctx any, mod any) any {
	params := nth(1, irec)
	bexpr := nth(2, irec)
	ispeel := func() any { if (pairp(alTail(alTail(alTail(irec)))) && alTruthy(nth(3, irec))) { return true }; return nil }()
	ad := xaCgArenaDepth(ctx)
	uhit := xaUqUtblGet(hname, xaCmodUtbl(mod))
	pu := func() any { if ((uhit == nil) || (alTail(uhit) == nil)) { return nil }; return alHead(alTail(uhit)) }()
	initfix := func() any { if alEqual(ad, 0) { return nil }; return []any{alCons("__xa_arena_depth", ad)} }()
	ifix := xaInlineFixEnv(params, args, pu, ctx, mod, initfix)
	ev := xaCgInlineEvalArgs(params, args, ctx, ctx, nil, mod)
	ienv := alHead(ev)
	ctx1 := nth(1, ev)
	mod1 := nth(2, ev)
	ndepth := func() any { if alTruthy(ispeel) { return 4 }; return (xaFnctxXfcinlinedepth(ctx) + 1) }()
	ictx := makeXaFnctx(
		"",
		"",
		ienv,
		nil,
		xaFnctxXfcslot(ctx1),
		xaFnctxXfcmaxslot(ctx1),
		nil,
		nil,
		nil,
		nil,
		nil,
		xaFnctxXfcfreeregs(ctx1),
		ndepth,
		ifix,
	)
	rb := xaCgExpr(bexpr, intail, ictx, mod1)
	ctxf := xaFnctxUpd(ctx, _maxslot, xaFnctxXfcmaxslot(alHead(rb)))
	return alCons(ctxf, alTail(rb))
}

// Inline a small user predicate directly into branch-context (`xa-cg-branch`) to eliminate intermediate boolean materialization.
func xaCgInlineCallBranch(hname any, irec any, args any, wanttrue any, lbl any, ctx any, mod any) any {
	params := nth(1, irec)
	bexpr := nth(2, irec)
	ispeel := func() any { if (pairp(alTail(alTail(alTail(irec)))) && alTruthy(nth(3, irec))) { return true }; return nil }()
	ad := xaCgArenaDepth(ctx)
	uhit := xaUqUtblGet(hname, xaCmodUtbl(mod))
	pu := func() any { if ((uhit == nil) || (alTail(uhit) == nil)) { return nil }; return alHead(alTail(uhit)) }()
	initfix := func() any { if alEqual(ad, 0) { return nil }; return []any{alCons("__xa_arena_depth", ad)} }()
	ifix := xaInlineFixEnv(params, args, pu, ctx, mod, initfix)
	ev := xaCgInlineEvalArgs(params, args, ctx, ctx, nil, mod)
	ienv := alHead(ev)
	ctx1 := nth(1, ev)
	mod1 := nth(2, ev)
	ndepth := func() any { if alTruthy(ispeel) { return 4 }; return (xaFnctxXfcinlinedepth(ctx) + 1) }()
	ictx := makeXaFnctx(
		"",
		"",
		ienv,
		nil,
		xaFnctxXfcslot(ctx1),
		xaFnctxXfcmaxslot(ctx1),
		nil,
		nil,
		nil,
		nil,
		nil,
		xaFnctxXfcfreeregs(ctx1),
		ndepth,
		ifix,
	)
	rb := xaCgBranch(bexpr, wanttrue, lbl, ictx, mod1)
	ctxf := xaFnctxUpd(ctx, _maxslot, xaFnctxXfcmaxslot(alHead(rb)))
	return alCons(ctxf, alTail(rb))
}

// Compile a direct user function call, enforcing arity and choosing between inlining and direct/tail invocation.
func xaCgDefunCall(hname any, frec any, args any, intail any, ctx any, mod any) any {
	fid := alHead(frec)
	expected := nth(1, frec)
	argc := xaListLen(args)
	if (!(alEqual(argc, expected))) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, call("rt_err_arity"))))
	} else {
		flbl := xaFnLblOf(fid, hname, mod)
		maxd := func() any { if alTruthy(xaCmodO2P(mod)) { return 4 }; return 2 }()
		caninl := ((xaCmodXcmprof(mod) == nil) &&
			(xaFnctxXfcleaf(ctx) == nil) &&
			(!(alEq(xaCgCallTailMode(hname, intail, ctx, mod), alSym("scalar-tail")))) &&
			(((!(alEqual(intail, true))) && (!(alEqual(intail, 2)))) ||
				(!(alEqual(xaCmodDeclaredRetcnt(hname, mod), 1)))) &&
			(xaFnctxXfcinlinedepth(ctx) < maxd) &&
			(!(alEqual(hname, xaFnctxXfcfn(ctx)))))
		if alTruthy(caninl) {
			return xaCgDefunTryInline(hname, flbl, argc, args, intail, ctx, mod)
		} else {
			return xaCgDefunCallDirect(hname, flbl, argc, args, intail, ctx, mod)
		}
	}
}

// Check whether a function's parameter-type list contains any non-trivial runtime type guard.
func xaPtypesHasGuardP(ptypes any) any {
	if (ptypes == nil) {
		return nil
	} else {
		pt := alHead(ptypes)
		if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
			return xaPtypesHasGuardP(alTail(ptypes))
		} else {
			return true
		}
	}
}

// Check whether `--trace` instrumentation is currently active in the compilation module.
func xaTraceActiveP(mod any) any {
	tfn := xaCmodTraceFn(mod)
	if (tfn == nil) {
		return nil
	} else {
		return (alLen(tfn) > 0)
	}
}

// Recognize literal `nil` or `'nil` (when `nil` is not lexically shadowed) for `list` parameter-type satisfaction.
func xaNilLitP(arg any, ctx any) any {
	if (arg == nil) {
		return true
	} else if (symbolp(arg) && alEqual(alStr(arg), "nil")) {
		return (xaLexLookup("nil", xaFnctxXfcenv(ctx)) == nil)
	} else {
		return (pairp(arg) &&
			symbolp(alHead(arg)) &&
			alEqual(alStr(alHead(arg)), "quote") &&
			pairp(alTail(arg)) &&
			(alTail(alTail(arg)) == nil) &&
			(nth(1, arg) == nil))
	}
}

// Check whether a call argument's static type satisfies a callee parameter's declared type without a runtime guard.
func xaArgTypedMatchP(pt any, arg any, allowbig any, ctx any, mod any) any {
	if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
		return true
	} else if alEqual(pt, 1) {
		if alTruthy(allowbig) {
			return alEqual(xaExprType(arg, ctx, mod), 1)
		} else {
			return xaExprFixnumP(arg, ctx, mod)
		}
	} else {
		at := xaExprType(arg, ctx, mod)
		if alEqual(pt, "vec") {
			return alOr(
				alEqual(at, "vec"),
				func() any {
					return alOr(xaBoxedVecTypeP(at, mod), func() any { return xaRawStructP(at, mod) })
				},
			)
		} else if alEqual(pt, "list") {
			return alOr(
				alEqual(at, "list"),
				func() any {
					return alOr(alEqual(at, "pair"), func() any { return xaNilLitP(arg, ctx) })
				},
			)
		} else {
			return alEqual(at, pt)
		}
	}
}

// Verify every argument in a call statically satisfies the callee's declared parameter types.
func xaArgsUncheckedOkP(ptypes any, args any, allowbig any, ctx any, mod any) any {
	if ((ptypes == nil) || (args == nil)) {
		return true
	} else if alTruthy(xaArgTypedMatchP(alHead(ptypes), alHead(args), allowbig, ctx, mod)) {
		return xaArgsUncheckedOkP(alTail(ptypes), alTail(args), allowbig, ctx, mod)
	} else {
		return nil
	}
}

// Verify arguments statically satisfy declared parameter types so an inlined callee can omit entry type guards.
func xaInlineArgsTypedOkP(ptypes any, args any, ctx any, mod any) any {
	return xaArgsUncheckedOkP(ptypes, args, nil, ctx, mod)
}

// Select the unchecked `$u` entry point of a typed callee at `-O2` when all arguments statically satisfy its parameter guards.
func xaCallULbl(hname any, flbl any, argc any, args any, ctx any, mod any) any {
	if (alTruthy(xaCmodO2P(mod)) &&
		(argc <= 6) &&
		(xaCmodXcmprof(mod) == nil) &&
		(xaCmodSandboxP(mod) == nil) &&
		(xaTraceActiveP(mod) == nil)) {
		frec := xaSbGetVal(hname, xaCmodXcmfuns(mod))
		if (frec == nil) {
			return flbl
		} else if (nth(3, frec) == nil) {
			return flbl
		} else {
			ptypes := xaTypFnParams(hname, mod)
			if (xaPtypesHasGuardP(ptypes) == nil) {
				return flbl
			} else {
				allowbig := xaBodyIsRawI64CtorP(hname, nth(3, frec), mod)
				if alTruthy(xaArgsUncheckedOkP(ptypes, args, allowbig, ctx, mod)) {
					return alCat(flbl, "$u")
				} else {
					return flbl
				}
			}
		}
	} else {
		return flbl
	}
}

// Inline a direct call if the callee is in the inline table and passes argument-type and return-guard checks; else call directly.
func xaCgDefunTryInline(hname any, flbl any, argc any, args any, intail any, ctx any, mod any) any {
	ihit := xaSbGet(hname, xaCmodXcminline(mod))
	if (((ihit == nil) == nil) &&
		alEqual(alHead(alTail(ihit)), argc) &&
		alTruthy(xaInlineArgsTypedOkP(xaTypFnParams(hname, mod), args, ctx, mod)) &&
		(xaFnNeedsRetGuardP(hname, mod) == nil)) {
		return xaCgInlineCallExpr(hname, alTail(ihit), args, intail, ctx, mod)
	} else {
		return xaCgDefunCallDirect(hname, flbl, argc, args, intail, ctx, mod)
	}
}

// Count how many parameters of a typed function pass in GPRs versus unboxed XMM registers under the `$f64` ABI.
func xaF64abiCountParts(ptypes any, ng any, nf any) any {
	if (ptypes == nil) {
		return alCons(ng, nf)
	} else if alEqual(alHead(ptypes), "f64") {
		return xaF64abiCountParts(alTail(ptypes), ng, (nf + 1))
	} else {
		return xaF64abiCountParts(alTail(ptypes), (ng + 1), nf)
	}
}

// Check whether every call argument is unboxable (`f64`) or type-matched (GPR) for calling a `$f64` unboxed-ABI entry.
func xaF64abiCallArgsUnboxOkP(ptypes any, args any, ctx any, mod any, depth any) any {
	if ((ptypes == nil) || (args == nil)) {
		return ((ptypes == nil) && (args == nil))
	} else {
		pt := alHead(ptypes)
		arg := alHead(args)
		ok := func() any {
			if alEqual(pt, "f64") {
				return alOr(
					alAnd((depth <= 7), func() any { return xaF64UnboxableP(arg, ctx, mod, depth) }),
					func() any {
						return alEqual(xaExprType(arg, ctx, mod), "f64")
					},
				)
			} else {
				return xaArgTypedMatchP(pt, arg, nil, ctx, mod)
			}
		}()
		if alTruthy(ok) {
			return xaF64abiCallArgsUnboxOkP(alTail(ptypes), alTail(args), ctx, mod, depth)
		} else {
			return nil
		}
	}
}

// Spill live caller XMM scratch registers `xmm0..cnt-1` onto the stack before evaluating a nested `$f64` ABI call.
func xaCgSaveXmmsLoop(idx any, cnt any, mod any) any {
	if (idx >= cnt) {
		return mod
	} else {
		return xaCgSaveXmmsLoop((idx + 1), cnt, xaEmit(mod, movsdMx(4, (idx * 8), idx)))
	}
}

// Restore previously saved caller XMM scratch registers `xmm0..cnt-1` after a nested `$f64` ABI call.
func xaCgRestXmmsLoop(idx any, cnt any, mod any) any {
	if (idx >= cnt) {
		return mod
	} else {
		return xaCgRestXmmsLoop((idx + 1), cnt, xaEmit(mod, movsdXm(idx, 4, (idx * 8))))
	}
}

// Load staged unboxed `f64` call arguments from stack slots into `xmm0..nf64-1` right before calling `$f64`.
func xaCgLoadF64RspLoop(base any, idx any, cnt any, mod any) any {
	if (idx >= cnt) {
		return mod
	} else {
		return xaCgLoadF64RspLoop(base, (idx + 1), cnt, xaEmit(mod, movsdXm(idx, 4, ((base + idx) * 8))))
	}
}

// Load staged GPR call arguments from frame slots into System V argument registers before calling `$f64`.
func xaCgLoadGprRbpLoop(base any, idx any, cnt any, mod any) any {
	if (idx >= cnt) {
		return mod
	} else {
		return xaCgLoadGprRbpLoop(
			base,
			(idx + 1),
			cnt,
			xaEmit(mod, movRm(xaArgReg(idx), 5, xaSlotOff((base + idx)))),
		)
	}
}

// Evaluate mixed GPR and unboxed `f64` arguments left-to-right into their respective staging slots for a `$f64` ABI call.
func xaCgF64abiEvalCallArgs(ptypes any, args any, savecnt any, fi any, gprbase any, gi any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, mod)
	} else {
		pt := alHead(ptypes)
		arg := alHead(args)
		saved := xaFnctxXfcslot(ctx)
		if alEqual(pt, "f64") {
			rr := func() any {
				if alTruthy(xaF64UnboxableP(arg, ctx, mod, 0)) {
					return xaCgF64Unboxed(arg, 0, ctx, mod)
				} else {
					er := xaCgExpr(arg, nil, ctx, mod)
					return alCons(alHead(er), xaEmit(alTail(er), movsdXm(0, 0, 3)))
				}
			}()
			ctx1 := xaCtxRestoreCar(saved, rr)
			m1 := xaEmit(alTail(rr), movsdMx(4, ((savecnt + fi) * 8), 0))
			return xaCgF64abiEvalCallArgs(alTail(ptypes), alTail(args), savecnt, (fi + 1), gprbase, gi, ctx1, m1)
		} else {
			rr := xaCgExpr(arg, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, rr)
			m1 := xaEmit(alTail(rr), movMr(5, xaSlotOff((gprbase + gi)), 0))
			return xaCgF64abiEvalCallArgs(alTail(ptypes), alTail(args), savecnt, fi, gprbase, (gi + 1), ctx1, m1)
		}
	}
}

// Emit a full `$f64` unboxed-ABI call sequence, preserving caller XMMs, staging args, calling `flbl$f64`, and optionally boxing `xmm0`.
func xaCgF64abiCallEmit(flbl any, ptypes any, args any, savecnt any, dstxmm any, intail any, isboxed any, ctx any, mod any) any {
	cts := xaF64abiCountParts(ptypes, 0, 0)
	ngpr := alHead(cts)
	nf64 := alTail(cts)
	totstack := (savecnt + nf64)
	evstack := func() any { if alEqual(alMod(totstack, 2), 0) { return totstack }; return (totstack + 1) }()
	stackbytes := (evstack * 8)
	saved := xaFnctxXfcslot(ctx)
	sp := func() any { if (ngpr > 0) { return xaCtxAllocSlots(ngpr, ctx) }; return alCons(saved, ctx) }()
	gprbase := alHead(sp)
	ctx1 := alTail(sp)
	m0 := func() any { if (stackbytes > 0) { return xaEmit(mod, subRi(4, stackbytes)) }; return mod }()
	m1 := xaCgSaveXmmsLoop(0, savecnt, m0)
	ev := xaCgF64abiEvalCallArgs(ptypes, args, savecnt, 0, gprbase, 0, ctx1, m1)
	ctx2 := xaCtxRestoreCar(saved, ev)
	m2 := xaCgLoadF64RspLoop(savecnt, 0, nf64, alTail(ev))
	m3 := func() any { if (alEqual(savecnt, 0) && (stackbytes > 0)) { return xaEmit(m2, addRi(4, stackbytes)) }; return m2 }()
	m4 := xaCgLoadGprRbpLoop(gprbase, 0, ngpr, m3)
	m5 := func() any { if alTruthy(isboxed) { return xaClearMvIf2(intail, m4) }; return m4 }()
	m6 := xaEmit(m5, call(alCat(flbl, "$f64")))
	if alTruthy(isboxed) {
		m7 := xaCgF64BoxXmm0(m6)
		return alCons(ctx2, xaFinishTail(intail, ctx2, m7))
	} else {
		m7 := func() any { if (dstxmm > 0) { return xaEmit(m6, movsdXx(dstxmm, 0)) }; return m6 }()
		m8 := xaCgRestXmmsLoop(0, savecnt, m7)
		m9 := func() any { if ((savecnt > 0) && (stackbytes > 0)) { return xaEmit(m8, addRi(4, stackbytes)) }; return m8 }()
		return alCons(ctx2, m9)
	}
}

// Compile a direct non-inlined user call via self-TCO, `$f64` unboxed ABI, `$u` unchecked entry, fast 1-6 arg paths, or general spill.
func xaCgDefunCallDirect(hname any, flbl any, argc any, args any, intail any, ctx any, mod any) any {
	if alEqual(argc, 0) {
		return xaCgDefunCall0(hname, flbl, intail, ctx, mod)
	} else {
		isself := (alEqual(intail, true) &&
			alEqual(hname, xaFnctxXfcfn(ctx)) &&
			(alLen(xaFnctxXfcbodylbl(ctx)) > 0))
		if alTruthy(isself) {
			return xaCgSelfTcoSmart(args, ctx, mod)
		} else if (alTruthy(xaCmodO2P(mod)) &&
			(xaFnctxXfcleaf(ctx) == nil) &&
			(xaCmodXcmprof(mod) == nil) &&
			(xaCmodSandboxP(mod) == nil) &&
			(xaTraceActiveP(mod) == nil) &&
			alTruthy(xaO2FnF64abiP(hname, mod)) &&
			alTruthy(xaF64abiCallArgsUnboxOkP(xaTypFnParams(hname, mod), args, ctx, mod, 0))) {
			return xaCgF64abiCallEmit(flbl, xaTypFnParams(hname, mod), args, 0, 0, intail, true, ctx, mod)
		} else {
			tflbl := xaCallULbl(hname, flbl, argc, args, ctx, mod)
			tailMode := xaCgCallTailMode(hname, intail, ctx, mod)
			if alEqual(argc, 1) {
				return xaCgDefunCall1(tflbl, alHead(args), tailMode, ctx, mod)
			} else if (argc <= 6) {
				nonidx := xaCgFindNonatomIdx(args, 0, nil, ctx)
				if ((!(alEqual(nonidx, -1))) &&
					((argc < 6) || (xaCgAtomReadsRegP(nth(5, args), 8, ctx) == nil)) &&
					((nonidx == nil) ||
						alEqual(nonidx, 0) ||
						((nonidx <= 3) && alTruthy(xaCgLeadingCallSafeP(args, 0, nonidx, ctx))))) {
					return xaCgDefunCallFast(tflbl, args, nonidx, tailMode, ctx, mod)
				} else {
					saved := xaFnctxXfcslot(ctx)
					sp := xaCtxAllocSlots(argc, ctx)
					base := alHead(sp)
					ctx1 := alTail(sp)
					ev := xaCgEvalArgsToSlots(args, base, ctx1, mod)
					ctx2 := xaCtxRestoreCar(saved, ev)
					__th_1 := ev
					__th_2 := alTail(__th_1)
					__th_3 := xaCgSetupExtraArgsFrom(base, argc, __th_2)
					__th_4 := xaCgLoadCallRegsFrom(base, argc, 0, __th_3)
					return xaCgDefunFinish(tflbl, tailMode, ctx2, __th_4)
				}
			} else {
				saved := xaFnctxXfcslot(ctx)
				sp := xaCtxAllocSlots(argc, ctx)
				base := alHead(sp)
				ctx1 := alTail(sp)
				ev := xaCgEvalArgsToSlots(args, base, ctx1, mod)
				ctx2 := xaCtxRestoreCar(saved, ev)
				__th_1 := ev
				__th_2 := alTail(__th_1)
				__th_3 := xaCgSetupExtraArgsFrom(base, argc, __th_2)
				__th_4 := xaCgLoadCallRegsFrom(base, argc, 0, __th_3)
				return xaCgDefunFinish(tflbl, tailMode, ctx2, __th_4)
			}
		}
	}
}

// Compile a 0-argument direct user function call as a self-TCO loop jump or standard call/tail-jump.
func xaCgDefunCall0(hname any, flbl any, intail any, ctx any, mod any) any {
	isself := (alEqual(intail, true) &&
		alEqual(hname, xaFnctxXfcfn(ctx)) &&
		(alLen(xaFnctxXfcbodylbl(ctx)) > 0))
	if alTruthy(isself) {
		return alCons(ctx, xaEmit(mod, jmp(xaFnctxXfcbodylbl(ctx))))
	} else {
		return xaCgDefunFinish(flbl, xaCgCallTailMode(hname, intail, ctx, mod), ctx, mod)
	}
}

// Tear down the current stack frame (restoring `r15`, `r14`, `rbx`, `rbp`) and emit a tail `jmp` to the callee.
func xaEmitTailJmpTo(flbl any, mod any) any {
	return xaEmit(
		mod,
		movRm(15, 5, -32),
		movRm(14, 5, -24),
		movRm(3, 5, -16),
		movRr(4, 5),
		pop(5),
		jmp(flbl),
	)
}

// Compile a higher-order closure call, lowering unshadowed known-fn tail calls directly and using `rt_tail_guard` for O(1) tail calls.
func xaCgIndirectCall(fnexpr any, args any, intail any, ctx any, mod any) any {
	if (alEqual(intail, true) &&
		symbolp(fnexpr) &&
		(!(fnexpr == nil)) &&
		(!(alEq(fnexpr, true))) &&
		alTruthy(func() any {
			fnm := alStr(fnexpr)
			return alAnd(
				(!alTruthy(xaBiAliasP(fnm))),
				func() any {
					return alAnd(
						(xaLexLookup(fnm, xaFnctxXfcenv(ctx)) == nil),
						func() any {
							return func() any {
								frec := xaSbGetVal(fnm, xaCmodXcmfuns(mod))
								return ((!(frec == nil)) && alEqual(xaListLen(args), nth(1, frec)))
							}()
						},
					)
				},
			)
		}())) {
		fnm := alStr(fnexpr)
		return xaCgDefunCall(fnm, xaSbGetVal(fnm, xaCmodXcmfuns(mod)), args, intail, ctx, mod)
	} else {
		argc := xaListLen(args)
		saved := xaFnctxXfcslot(ctx)
		tot := (argc + 1)
		sp := xaCtxAllocSlots(tot, ctx)
		base := alHead(sp)
		ctx1 := alTail(sp)
		fnslot := (base + argc)
		arg0sl := (fnslot - 1)
		rfn := xaCgExpr(fnexpr, nil, ctx1, mod)
		ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), rfn)
		m1 := xaEmit(alTail(rfn), movMr(5, xaSlotOff(fnslot), 0))
		ev := xaCgEvalArgsRevSlots(args, arg0sl, ctx2, m1)
		ctx3 := xaCtxRestoreCar(saved, ev)
		m2 := alTail(ev)
		m3 := xaEmit(m2, movRm(7, 5, xaSlotOff(fnslot)))
		m4 := xaEmit(m3, movRi(6, argc))
		aoff := xaSlotOff(arg0sl)
		m5 := xaEmit(m4, leaRm(2, 5, aoff))
		if alEqual(intail, true) {
			tg := xaCgTailGuardCode(xaCmodRetguard(m5), xaCgScalarReturnP(ctx3, m5))
			if ((!(alEq(tg, alSym("unsupported")))) && (argc <= 1030) && (xaFnctxXfcleaf(ctx3) == nil)) {
				return xaCgIndirectTail(argc, fnslot, tg, ctx3, m5)
			} else {
				m6 := xaEmit(m5, call("rt_call_clo"))
				return alCons(ctx3, xaFinishTail(true, ctx3, m6))
			}
		} else {
			return alCons(ctx3, xaEmit(m5, xaClearMvIf2(intail), call("rt_call_clo")))
		}
	}
}

// Emit tail-call dispatch for indirect calls: jump directly (or via `rt_tail_guard`) on tag-4 exact-arity match, else call `rt_call_clo`.
func xaCgIndirectTail(argc any, fnslot any, tg any, ctx any, mod any) any {
	lp := xaCmodLabel(".Lit_v_", mod)
	lvar := alHead(lp)
	m1 := func() any {
		__th_1 := lp
		__th_2 := alTail(__th_1)
		__th_3 := xaCmodEmit([]any{1, 0, 7}, __th_2)
		__th_4 := xaCmodEmit([]any{31, 0, 7}, __th_3)
		__th_5 := xaCmodEmit([]any{10, 0, 4}, __th_4)
		__th_6 := xaCmodEmit([]any{5, "ne", lvar}, __th_5)
		__th_7 := xaCmodEmit([]any{2, 0, 7, 12}, __th_6)
		__th_8 := xaCmodEmit([]any{10, 0, argc}, __th_7)
		__th_9 := xaCmodEmit([]any{5, "ne", lvar}, __th_8)
		__th_10 := xaEmitProfExitIn(ctx, __th_9)
		__th_11 := xaCmodEmit([]any{1, 10, 7}, __th_10)
		__th_12 := xaCgIndTailExtra(argc, fnslot, __th_11)
		__th_13 := xaCgIndTailRegs(argc, fnslot, 0, __th_12)
		__th_14 := xaCmodEmit([]any{2, 11, 10, 4}, __th_13)
		__th_15 := xaCmodEmit([]any{2, 15, 5, -32}, __th_14)
		__th_16 := xaCmodEmit([]any{2, 14, 5, -24}, __th_15)
		__th_17 := xaCmodEmit([]any{2, 3, 5, -16}, __th_16)
		__th_18 := xaCmodEmit([]any{1, 4, 5}, __th_17)
		return xaCmodEmit([]any{19, 5}, __th_18)
	}()
	m2 := func() any {
		if (tg == nil) {
			return xaCmodEmit([]any{60, 11}, m1)
		} else {
			__th_1 := m1
			__th_2 := xaCmodEmit([]any{4, 0, tg}, __th_1)
			return xaCmodEmit([]any{7, "rt_tail_guard"}, __th_2)
		}
	}()
	__th_1 := m2
	__th_2 := xaCmodEmit([]any{0, lvar}, __th_1)
	__th_3 := xaCmodEmit([]any{9, "rt_call_clo"}, __th_2)
	__th_4 := xaFinishTail(true, ctx, __th_3)
	return alCons(ctx, __th_4)
}

// Stage arguments beyond index 5 into `gs:[512+]` for an indirect fixed-arity tail jump.
func xaCgIndTailExtra(argc any, fnslot any, mod any) any {
	if (argc <= 6) {
		return mod
	} else {
		xcnt := (argc - 6)
		if (xcnt > 1024) {
			panic("Too many call arguments (max 1030)")
		} else {
			return xaEmit(mod, movRgs(11, 0), xaCgIndTailXloop(argc, fnslot, 6), movRi(0, xcnt), movGsr(200, 0))
		}
	}
}

// Copy extra indirect-tail arguments from reverse-order frame slots into the thread-local extra-arg buffer.
func xaCgIndTailXloop(argc any, fnslot any, idx any, mod any) any {
	if (idx >= argc) {
		return mod
	} else {
		sl := ((fnslot - 1) - idx)
		xidx := (idx - 6)
		x8 := (xidx * 8)
		xoff := (512 + x8)
		return xaEmit(
			mod,
			movRm(0, 5, xaSlotOff(sl)),
			movMr(11, xoff, 0),
			xaCgIndTailXloop(argc, fnslot, (idx + 1)),
		)
	}
}

// Load the first up to 6 indirect-tail arguments from reverse-order frame slots into System V argument registers.
func xaCgIndTailRegs(argc any, fnslot any, idx any, mod any) any {
	if ((idx >= argc) || (idx >= 6)) {
		return mod
	} else {
		sl := ((fnslot - 1) - idx)
		reg := xaArgReg(idx)
		m1 := xaEmit(mod, movRm(reg, 5, xaSlotOff(sl)))
		return xaCgIndTailRegs(argc, fnslot, (idx + 1), m1)
	}
}

// Check whether a symbol is an unshadowed `t` or `nil` whose `equal` check reduces to pointer `eq`.
func xaEqOnlySymLitP(nm any, ctx any) any {
	if ((!(alEqual(nm, "t"))) && (!(alEqual(nm, "nil")))) {
		return nil
	} else {
		return (xaLexLookup(nm, xaFnctxXfcenv(ctx)) == nil)
	}
}

// Check whether an expression is an immediate/symbol literal for which structural `equal` is equivalent to bitwise `eq`.
func xaEqOnlyLitP(expr any, ctx any) any {
	if (expr == nil) {
		return true
	} else if numberp(expr) {
		return xaFixnumFits(expr)
	} else if symbolp(expr) {
		return xaEqOnlySymLitP(alStr(expr), ctx)
	} else if (pairp(expr) == nil) {
		return nil
	} else {
		hd := alHead(expr)
		if (symbolp(hd) && alEqual(alStr(hd), "quote")) {
			return xaEqOnlyQvalP(nth(1, expr))
		} else {
			return nil
		}
	}
}

// Check whether a quoted datum (nil, symbol, or fixnum) can be compared with bitwise `eq` instead of structural `equal`.
func xaEqOnlyQvalP(qv any) any {
	if (qv == nil) {
		return true
	} else if symbolp(qv) {
		return true
	} else if numberp(qv) {
		return xaFixnumFits(qv)
	} else {
		return nil
	}
}

// Extract a 32-bit immediate representation (`7` for nil or `n*8` for small fixnums) for `cmp reg, imm` equality tests.
func xaSmallEqImm(expr any, ctx any) any {
	if (expr == nil) {
		return alCons(true, 7)
	} else if (symbolp(expr) &&
		alEqual(alStr(expr), "nil") &&
		(xaLexLookup("nil", xaFnctxXfcenv(ctx)) == nil)) {
		return alCons(true, 7)
	} else if alTruthy(xaSmallFixImmP(expr)) {
		return alCons(true, (expr * 8))
	} else if (pairp(expr) && symbolp(alHead(expr)) && alEqual(alStr(alHead(expr)), "quote")) {
		return xaSmallEqQimm(nth(1, expr))
	} else {
		return nil
	}
}

// Extract a 32-bit immediate encoding for a quoted `nil` or small fixnum.
func xaSmallEqQimm(qv any) any {
	if (qv == nil) {
		return alCons(true, 7)
	} else if alTruthy(xaSmallFixImmP(qv)) {
		return alCons(true, (qv * 8))
	} else {
		return nil
	}
}

// Iteratively compute `log2(n)` for a positive integer, returning `nil` if `n` is not a power of two <= 2^31.
func xaPow2ExpLoop(n any, k any) any {
	if alEqual(n, 1) {
		return k
	} else if (k >= 32) {
		return nil
	} else if (!(alEqual(alMod(n, 2), 0))) {
		return nil
	} else {
		return xaPow2ExpLoop(alDiv(n, 2), (k + 1))
	}
}

// Return the integer exponent `k` when `n == 2^k` (`n >= 2`), enabling shift/mask lowering for multiply, divide, and mod.
func xaPow2Exp(n any) any {
	if (numberp(n) == nil) {
		return nil
	} else if (n < 2) {
		return nil
	} else {
		return xaPow2ExpLoop(n, 0)
	}
}

// Invert an x86-64 condition code string (`e`<->`ne`, `l`<->`ge`, `g`<->`le`).
func xaInvCc(cc any) any {
	if alEqual(cc, "e") {
		return "ne"
	} else if alEqual(cc, "ne") {
		return "e"
	} else if alEqual(cc, "l") {
		return "ge"
	} else if alEqual(cc, "ge") {
		return "l"
	} else if alEqual(cc, "g") {
		return "le"
	} else {
		return "g"
	}
}

// Select a condition code or its inverse according to whether the branch jumps on true or false.
func xaPickCc(cc any, wanttrue any) any {
	if alTruthy(wanttrue) {
		return cc
	} else {
		return xaInvCc(cc)
	}
}

// Verify a builtin name is neither lexically bound nor shadowed by a top-level user function in the module.
func xaUnshadowedBuiltinP(hname any, ctx any, mod any) any {
	if ((xaLexLookup(hname, xaFnctxXfcenv(ctx)) == nil) == nil) {
		return nil
	} else if alTruthy(xaSbHasP(hname, xaCmodXcmfuns(mod))) {
		return nil
	} else {
		return true
	}
}

// Fused conditional-branch codegen jumping directly to `lbl` without materializing `t`/`nil` for predicates, `and`/`or`, and comparisons.
func xaCgBranch(expr any, wanttrue any, lbl any, ctx any, mod any) any {
	if (expr == nil) {
		return xaCgBranchConst(nil, wanttrue, lbl, ctx, mod)
	} else if (numberp(expr) || stringp(expr)) {
		return xaCgBranchConst(true, wanttrue, lbl, ctx, mod)
	} else if symbolp(expr) {
		return xaCgBranchSym(alStr(expr), wanttrue, lbl, ctx, mod)
	} else if (pairp(expr) == nil) {
		return xaCgBranchConst(nil, wanttrue, lbl, ctx, mod)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod)
		} else {
			hname := alStr(hd)
			if alEqual(hname, "quote") {
				return xaCgBranchConst(nth(1, expr), wanttrue, lbl, ctx, mod)
			} else if alEqual(hname, "and") {
				return xaCgBranchAnd(args, wanttrue, lbl, ctx, mod)
			} else if alEqual(hname, "or") {
				return xaCgBranchOr(args, wanttrue, lbl, ctx, mod)
			} else if (xaUnshadowedBuiltinP(hname, ctx, mod) == nil) {
				return xaCgBranchUserOrFallback(expr, hname, args, wanttrue, lbl, ctx, mod)
			} else {
				argc := xaListLen(args)
				if (alEqual(argc, 1) && alEqual(hname, "null")) {
					return xaCgBranchFlip(alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "not")) {
					return xaCgBranchFlip(alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "pairp")) {
					return xaCgBranchTagp(1, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "stringp")) {
					return xaCgBranchTagp(2, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "symbolp")) {
					return xaCgBranchTagp(3, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "functionp")) {
					return xaCgBranchTagp(4, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "numberp")) {
					return xaCgBranchNumpOn(alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "vecp")) {
					return xaCgBranchTag5p(104, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "mapp")) {
					return xaCgBranchTag5p(168, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "pidp")) {
					return xaCgBranchTag5p(72, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "slicep")) {
					return xaCgBranchTag5p(200, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "f64p")) {
					return xaCgBranchTag5p(216, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "i64-vecp")) {
					return xaCgBranchTag5p(136, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "f32-vecp")) {
					return xaCgBranchTag5p(88, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && alEqual(hname, "i32-vecp")) {
					return xaCgBranchTag5p(184, alHead(args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 1) && (alEqual(hname, "u8-vecp") || alEqual(hname, "f64-vecp"))) {
					return xaCgBranchTag5p(
						func() any { if alEqual(hname, "f64-vecp") { return 56 }; return 248 }(),
						alHead(args),
						wanttrue,
						lbl,
						ctx,
						mod,
					)
				} else if (alEqual(argc, 2) && alEqual(hname, "eq")) {
					return xaCgBranchEq(alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "equal")) {
					return xaCgBranchEqual(alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "<")) {
					if alTruthy(xaAllF64P(args, ctx, mod)) {
						return xaCgBranchF64Cmp(expr, "f64<", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
					} else {
						return xaCgBranchCmp("l", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
					}
				} else if (alEqual(argc, 2) && alEqual(hname, ">")) {
					if alTruthy(xaAllF64P(args, ctx, mod)) {
						return xaCgBranchF64Cmp(expr, "f64>", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
					} else {
						return xaCgBranchCmp("g", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
					}
				} else if (alEqual(argc, 2) && alEqual(hname, "<=")) {
					return xaCgBranchCmp("le", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, ">=")) {
					return xaCgBranchCmp("ge", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "=")) {
					if alTruthy(xaAllF64P(args, ctx, mod)) {
						return xaCgBranchF64Cmp(expr, "f64=", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
					} else {
						return xaCgBranchCmp("e", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
					}
				} else if (alEqual(argc, 2) && alEqual(hname, "fx<")) {
					return xaCgBranchFxCmp("l", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "fx>")) {
					return xaCgBranchFxCmp("g", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "fx<=")) {
					return xaCgBranchFxCmp("le", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "fx>=")) {
					return xaCgBranchFxCmp("ge", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 2) && alEqual(hname, "fx=")) {
					return xaCgBranchFxCmp("e", alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
				} else if (alEqual(argc, 2) &&
					(alEqual(hname, "f64<") || alEqual(hname, "f64>") || alEqual(hname, "f64="))) {
					return xaCgBranchF64Cmp(expr, hname, alHead(args), nth(1, args), wanttrue, lbl, ctx, mod)
				} else {
					return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod)
				}
			}
		}
	}
}

// Emit unboxed `ucomisd` floating-point comparison branches (preserving NaN semantics) when both operands unbox to XMM.
func xaCgBranchF64Cmp(expr any, hname any, e1 any, e2 any, wanttrue any, lbl any, ctx any, mod any) any {
	if (alTruthy(xaF64UnboxableP(e1, ctx, mod, 0)) && alTruthy(xaF64UnboxableP(e2, ctx, mod, 1))) {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64Unboxed(e1, 0, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		r2 := xaCgF64Unboxed(e2, 1, ctx1, alTail(r1))
		ctx2 := xaCtxRestoreCar(saved, r2)
		m0 := alTail(r2)
		if alEqual(hname, "f64<") {
			m1 := xaEmit(m0, ucomisdXx(1, 0))
			cc := func() any { if alTruthy(wanttrue) { return "a" }; return "be" }()
			return alCons(ctx2, xaEmit(m1, jcc(cc, lbl)))
		} else if alEqual(hname, "f64>") {
			m1 := xaEmit(m0, ucomisdXx(0, 1))
			cc := func() any { if alTruthy(wanttrue) { return "a" }; return "be" }()
			return alCons(ctx2, xaEmit(m1, jcc(cc, lbl)))
		} else {
			m1 := xaEmit(m0, ucomisdXx(0, 1))
			if alTruthy(wanttrue) {
				lp := xaCmodLabel(".Lfe", m1)
				lskip := alHead(lp)
				return alCons(ctx2, xaEmit(xaEmit(alTail(lp), jcc("b", lskip)), jcc("e", lbl), label(lskip)))
			} else {
				m2 := xaEmit(m1, jcc("b", lbl))
				return alCons(ctx2, xaEmit(m2, jcc("ne", lbl)))
			}
		}
	} else {
		return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod)
	}
}

// Attempt to inline a small user predicate directly into branch context before falling back to value-then-test.
func xaCgBranchUserOrFallback(expr any, hname any, args any, wanttrue any, lbl any, ctx any, mod any) any {
	if ((xaLexLookup(hname, xaFnctxXfcenv(ctx)) == nil) == nil) {
		return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod)
	} else {
		maxd := func() any { if alTruthy(xaCmodO2P(mod)) { return 4 }; return 2 }()
		caninl := ((xaCmodXcmprof(mod) == nil) &&
			(xaFnctxXfcleaf(ctx) == nil) &&
			(xaFnctxXfcinlinedepth(ctx) < maxd) &&
			(!(alEqual(hname, xaFnctxXfcfn(ctx)))))
		if (caninl == nil) {
			return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod)
		} else {
			ihit := xaSbGet(hname, xaCmodXcminline(mod))
			if (ihit == nil) {
				return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod)
			} else {
				irec := alTail(ihit)
				if (alEqual(alHead(irec), xaListLen(args)) &&
					alTruthy(xaInlineArgsTypedOkP(xaTypFnParams(hname, mod), args, ctx, mod)) &&
					(xaFnNeedsRetGuardP(hname, mod) == nil)) {
					return xaCgInlineCallBranch(hname, irec, args, wanttrue, lbl, ctx, mod)
				} else {
					return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod)
				}
			}
		}
	}
}

// Compile `(not x)` / `(null x)` in branch context by inverting `wanttrue` without emitting extra instructions.
func xaCgBranchFlip(arg any, wanttrue any, lbl any, ctx any, mod any) any {
	inv := (wanttrue == nil)
	return xaCgBranch(arg, inv, lbl, ctx, mod)
}

// Constant-fold a known truthy/falsy branch condition into either an unconditional `jmp` or a no-op fallthrough.
func xaCgBranchConst(val any, wanttrue any, lbl any, ctx any, mod any) any {
	truthy := ((val == nil) == nil)
	if (alEqual(truthy, wanttrue) == nil) {
		return alCons(ctx, mod)
	} else {
		return alCons(ctx, xaEmit(mod, jmp(lbl)))
	}
}

// Fold unshadowed `t`/`nil` symbols in branch context and delegate bound variables to the general branch test.
func xaCgBranchSym(vname any, wanttrue any, lbl any, ctx any, mod any) any {
	loc := xaLexLookup(vname, xaFnctxXfcenv(ctx))
	if ((loc == nil) && alEqual(vname, "t")) {
		return xaCgBranchConst(true, wanttrue, lbl, ctx, mod)
	} else if ((loc == nil) && alEqual(vname, "nil")) {
		return xaCgBranchConst(nil, wanttrue, lbl, ctx, mod)
	} else {
		return xaCgBranchFallback(alSym(vname), wanttrue, lbl, ctx, mod)
	}
}

// General fallback for branch context: evaluate the expression into rax, compare against `nil` (7), and emit `jcc`.
func xaCgBranchFallback(expr any, wanttrue any, lbl any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	rr := xaCgExpr(expr, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, rr)
	m1 := xaEmit(alTail(rr), cmpRi(0, 7))
	cc := xaPickCc("ne", wanttrue)
	m2 := xaEmit(m1, jcc(cc, lbl))
	return alCons(ctx1, m2)
}

// Short-circuit `(and ...)` directly in branch context while propagating narrowed facts across conjuncts.
func xaCgBranchAnd(args any, wanttrue any, lbl any, ctx any, mod any) any {
	if (args == nil) {
		return xaCgBranchConst(true, wanttrue, lbl, ctx, mod)
	} else if (alTail(args) == nil) {
		return xaCgBranch(alHead(args), wanttrue, lbl, ctx, mod)
	} else {
		savedfix := xaFnctxXfcfix(ctx)
		if (wanttrue == nil) {
			r1 := xaCgBranchAndFalseLoop(args, lbl, ctx, mod)
			return alCons(xaCtxWithFix(alHead(r1), savedfix), alTail(r1))
		} else {
			lp := xaCmodLabel(".Ls", mod)
			lskip := alHead(lp)
			r1 := xaCgBranchAndTrueLoop(args, lbl, lskip, ctx, alTail(lp))
			m2 := xaEmit(alTail(r1), label(lskip))
			return alCons(xaCtxWithFix(alHead(r1), savedfix), m2)
		}
	}
}

// Emit jump-on-false short-circuit tests for `(and ...)`, narrowing each subsequent conjunct on the fallthrough path.
func xaCgBranchAndFalseLoop(args any, lbl any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgBranch(alHead(args), nil, lbl, ctx, mod)
		ctx1 := xaNarrowCtxForTest(alHead(args), xaCtxRestoreCar(saved, r1), alTail(r1))
		return xaCgBranchAndFalseLoop(alTail(args), lbl, ctx1, alTail(r1))
	}
}

// Emit jump-on-true short-circuit tests for `(and ...)`, bailing to a local skip label on any false conjunct.
func xaCgBranchAndTrueLoop(args any, lbl any, lskip any, ctx any, mod any) any {
	if (alTail(args) == nil) {
		return xaCgBranch(alHead(args), true, lbl, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgBranch(alHead(args), nil, lskip, ctx, mod)
		ctx1 := xaNarrowCtxForTest(alHead(args), xaCtxRestoreCar(saved, r1), alTail(r1))
		return xaCgBranchAndTrueLoop(alTail(args), lbl, lskip, ctx1, alTail(r1))
	}
}

// Short-circuit `(or ...)` directly in branch context while propagating false-branch facts across disjuncts.
func xaCgBranchOr(args any, wanttrue any, lbl any, ctx any, mod any) any {
	if (args == nil) {
		return xaCgBranchConst(nil, wanttrue, lbl, ctx, mod)
	} else if (alTail(args) == nil) {
		return xaCgBranch(alHead(args), wanttrue, lbl, ctx, mod)
	} else {
		savedfix := xaFnctxXfcfix(ctx)
		if alTruthy(wanttrue) {
			r1 := xaCgBranchOrTrueLoop(args, lbl, ctx, mod)
			return alCons(xaCtxWithFix(alHead(r1), savedfix), alTail(r1))
		} else {
			lp := xaCmodLabel(".Ls", mod)
			lskip := alHead(lp)
			r1 := xaCgBranchOrFalseLoop(args, lbl, lskip, ctx, alTail(lp))
			m2 := xaEmit(alTail(r1), label(lskip))
			return alCons(xaCtxWithFix(alHead(r1), savedfix), m2)
		}
	}
}

// Emit jump-on-true short-circuit tests for `(or ...)`, narrowing falsy facts for each remaining disjunct.
func xaCgBranchOrTrueLoop(args any, lbl any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgBranch(alHead(args), true, lbl, ctx, mod)
		ctx1 := xaNarrowCtxForFalse(alHead(args), xaCtxRestoreCar(saved, r1), alTail(r1))
		return xaCgBranchOrTrueLoop(alTail(args), lbl, ctx1, alTail(r1))
	}
}

// Emit jump-on-false short-circuit tests for `(or ...)`, bailing to a local skip label on any true disjunct.
func xaCgBranchOrFalseLoop(args any, lbl any, lskip any, ctx any, mod any) any {
	if (alTail(args) == nil) {
		return xaCgBranch(alHead(args), nil, lbl, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgBranch(alHead(args), true, lskip, ctx, mod)
		ctx1 := xaNarrowCtxForFalse(alHead(args), xaCtxRestoreCar(saved, r1), alTail(r1))
		return xaCgBranchOrFalseLoop(alTail(args), lbl, lskip, ctx1, alTail(r1))
	}
}

// Emit a 3-bit low-tag branch check (with static folding when the operand's type is already known).
func xaCgBranchTagp(tag any, arg any, wanttrue any, lbl any, ctx any, mod any) any {
	fold := xaStaticTagpFold(tag, arg, ctx, mod)
	if ((fold == nil) == nil) {
		return xaCgBranchConst(alEqual(fold, 1), wanttrue, lbl, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), leaRm(1, 0, (0 - tag)))
		m2 := xaEmit(m1, testRi(1, 7))
		cc := xaPickCc("e", wanttrue)
		m3 := xaEmit(m2, jcc(cc, lbl))
		return alCons(ctx1, m3)
	}
}

// Emit a branch check for `numberp` (fixnum low tag 0 or bignum low tag 6), folding statically when type is known.
func xaCgBranchNumpOn(arg any, wanttrue any, lbl any, ctx any, mod any) any {
	fold := xaStaticNumpFold(arg, ctx, mod)
	if ((fold == nil) == nil) {
		return xaCgBranchConst(alEqual(fold, 1), wanttrue, lbl, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m0 := alTail(r1)
		if alTruthy(wanttrue) {
			return xaCgBranchNumpTrueTo(lbl, ctx1, m0)
		} else {
			lp := xaCmodLabel(".Ln", m0)
			lok := alHead(lp)
			return alCons(ctx1, xaEmit(
				xaEmit(alTail(lp), testRi(0, 7)),
				jcc("e", lok),
				leaRm(1, 0, -6),
				testRi(1, 7),
				jcc("ne", lbl),
				label(lok),
			))
		}
	}
}

// Emit the jump-on-true sequence for `numberp` testing both fixnum (tag 0) and bignum (tag 6).
func xaCgBranchNumpTrueTo(lbl any, ctx any, mod any) any {
	return alCons(ctx, xaEmit(mod, testRi(0, 7), jcc("e", lbl), leaRm(1, 0, -6), testRi(1, 7), jcc("e", lbl)))
}

// Emit a fused `(eq a b)` conditional branch using immediate, register-direct, or single-load compares before falling back to `pair-args`.
func xaCgBranchEq(e1 any, e2 any, wanttrue any, lbl any, ctx any, mod any) any {
	imm2 := xaSmallEqImm(e2, ctx)
	if ((imm2 == nil) == nil) {
		return xaCgBranchEqImm(e1, alTail(imm2), wanttrue, lbl, ctx, mod)
	} else {
		imm1 := xaSmallEqImm(e1, ctx)
		if ((imm1 == nil) == nil) {
			return xaCgBranchEqImm(e2, alTail(imm1), wanttrue, lbl, ctx, mod)
		} else {
			r1 := xaCgRegAtom(e1, ctx)
			r2 := xaCgRegAtom(e2, ctx)
			cc := xaPickCc("e", wanttrue)
			if ((!(r1 == nil)) && (!(r2 == nil))) {
				return alCons(ctx, xaEmit(mod, cmpRr(r1, r2), jcc(cc, lbl)))
			} else if (!(r2 == nil)) {
				saved := xaFnctxXfcslot(ctx)
				res1 := xaCgExpr(e1, nil, ctx, mod)
				ctx1 := xaCtxRestoreCar(saved, res1)
				return alCons(ctx1, xaEmit(alTail(res1), cmpRr(0, r2), jcc(cc, lbl)))
			} else if ((!(r1 == nil)) && alTruthy(xaCgCalleeSavedP(r1))) {
				saved := xaFnctxXfcslot(ctx)
				res2 := xaCgExpr(e2, nil, ctx, mod)
				ctx1 := xaCtxRestoreCar(saved, res2)
				return alCons(ctx1, xaEmit(alTail(res2), cmpRr(0, r1), jcc(cc, lbl)))
			} else if alTruthy(xaAtomInP(e2, ctx)) {
				saved := xaFnctxXfcslot(ctx)
				res1 := xaCgExpr(e1, nil, ctx, mod)
				ctx1 := xaCtxRestoreCar(saved, res1)
				m1 := xaEmitAtomInto(e2, 1, ctx1, alTail(res1))
				return alCons(ctx1, xaEmit(m1, cmpRr(0, 1), jcc(cc, lbl)))
			} else {
				pr := xaCgPairArgs(e1, e2, ctx, mod)
				m1 := xaEmit(alTail(pr), cmpRr(7, 6))
				m2 := xaEmit(m1, jcc(cc, lbl))
				return alCons(alHead(pr), m2)
			}
		}
	}
}

// Emit a fused immediate equality branch (`cmp rax, imm` + `jcc`).
func xaCgBranchEqImm(expr any, imm any, wanttrue any, lbl any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(expr, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m1 := xaEmit(alTail(r1), cmpRi(0, imm))
	cc := xaPickCc("e", wanttrue)
	m2 := xaEmit(m1, jcc(cc, lbl))
	return alCons(ctx1, m2)
}

// Emit a fused `(equal a b)` branch, specializing for `eq`-only literals, empty/1-char/constant strings, or `rt_equal_bool`.
func xaCgBranchEqual(e1 any, e2 any, wanttrue any, lbl any, ctx any, mod any) any {
	if (alTruthy(xaEqOnlyLitP(e2, ctx)) || alTruthy(xaEqOnlyLitP(e1, ctx))) {
		return xaCgBranchEq(e1, e2, wanttrue, lbl, ctx, mod)
	} else if (stringp(e2) && alEqual(alLen(e2), 1)) {
		return xaCgBranchEqCh1(e1, charCode(e2), wanttrue, lbl, ctx, mod)
	} else if (stringp(e1) && alEqual(alLen(e1), 1)) {
		return xaCgBranchEqCh1(e2, charCode(e1), wanttrue, lbl, ctx, mod)
	} else if (stringp(e2) && alEqual(alLen(e2), 0)) {
		return xaCgBranchEqStr0(e1, wanttrue, lbl, ctx, mod)
	} else if (stringp(e1) && alEqual(alLen(e1), 0)) {
		return xaCgBranchEqStr0(e2, wanttrue, lbl, ctx, mod)
	} else if stringp(e2) {
		return xaCgBranchEqCstr(e1, e2, wanttrue, lbl, ctx, mod)
	} else if stringp(e1) {
		return xaCgBranchEqCstr(e2, e1, wanttrue, lbl, ctx, mod)
	} else {
		pr := xaCgPairArgs(e1, e2, ctx, mod)
		return alCons(alHead(pr), xaEmit(alTail(pr), call("rt_equal_bool"), cmpRi(0, 0), jcc(xaPickCc("ne", wanttrue), lbl)))
	}
}

// Emit an inline empty-string equality branch checking string low tag (2) and zero byte length without calling `rt_equal_bool`.
func xaCgBranchEqStr0(expr any, wanttrue any, lbl any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(expr, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m0 := alTail(r1)
	if (wanttrue == nil) {
		return xaCgBranchEqStr0FalseTo(lbl, ctx1, m0)
	} else {
		lp := xaCmodLabel(".Lf", m0)
		lfail := alHead(lp)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(lp), leaRm(1, 0, -2)),
			testRi(1, 7),
			jcc("ne", lfail),
			movRm(1, 0, 6),
			cmpRi(1, 0),
			jcc("e", lbl),
			label(lfail),
		))
	}
}

// Emit the jump-on-false sequence for empty-string equality (jump if non-string tag or non-zero byte length).
func xaCgBranchEqStr0FalseTo(lbl any, ctx any, mod any) any {
	return alCons(ctx, xaEmit(
		mod,
		leaRm(1, 0, -2),
		testRi(1, 7),
		jcc("ne", lbl),
		movRm(1, 0, 6),
		cmpRi(1, 0),
		jcc("ne", lbl),
	))
}

// Emit a fast-reject constant-string equality branch checking pointer eq, string tag, length, and first byte before `rt_equal_bool`.
func xaCgBranchEqCstr(expr any, lit any, wanttrue any, lbl any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(expr, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m0 := xaCgStrInto(lit, 6, alTail(r1))
	slen := alLen(lit)
	c0 := charCode(stringRef(lit, 0))
	if alTruthy(wanttrue) {
		return xaCgBranchEqCstrTrueWith(slen, c0, lbl, ctx1, m0)
	} else {
		lp := xaCmodLabel(".Lk", m0)
		lok := alHead(lp)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(lp), cmpRr(0, 6)),
			jcc("e", lok),
			leaRm(1, 0, -2),
			testRi(1, 7),
			jcc("ne", lbl),
			movRm(1, 0, 6),
			cmpRi(1, slen),
			jcc("ne", lbl),
			movzxRm8(1, 0, 14),
			cmpRi(1, c0),
			jcc("ne", lbl),
			movRr(7, 0),
			call("rt_equal_bool"),
			cmpRi(0, 0),
			jcc("e", lbl),
			label(lok),
		))
	}
}

// Emit the jump-on-true path of a constant-string equality branch using pointer, length, and first-byte prefilters.
func xaCgBranchEqCstrTrueWith(slen any, c0 any, lbl any, ctx any, mod any) any {
	lp := xaCmodLabel(".Lf", mod)
	lfail := alHead(lp)
	return alCons(ctx, xaEmit(
		xaEmit(alTail(lp), cmpRr(0, 6)),
		jcc("e", lbl),
		leaRm(1, 0, -2),
		testRi(1, 7),
		jcc("ne", lfail),
		movRm(1, 0, 6),
		cmpRi(1, slen),
		jcc("ne", lfail),
		movzxRm8(1, 0, 14),
		cmpRi(1, c0),
		jcc("ne", lfail),
		movRr(7, 0),
		call("rt_equal_bool"),
		cmpRi(0, 0),
		jcc("ne", lbl),
		label(lfail),
	))
}

// Emit a completely inline equality branch against a 1-byte string literal (checking string tag, len == 1, and byte 0).
func xaCgBranchEqCh1(expr any, chcode any, wanttrue any, lbl any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(expr, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m0 := alTail(r1)
	if (wanttrue == nil) {
		return xaCgBranchEqCh1FalseAgainst(chcode, lbl, ctx1, m0)
	} else {
		lp := xaCmodLabel(".Lf", m0)
		lfail := alHead(lp)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(lp), leaRm(1, 0, -2)),
			testRi(1, 7),
			jcc("ne", lfail),
			movRm(1, 0, 6),
			cmpRi(1, 1),
			jcc("ne", lfail),
			movzxRm8(1, 0, 14),
			cmpRi(1, chcode),
			jcc("e", lbl),
			label(lfail),
		))
	}
}

// Emit the jump-on-false path for 1-byte string equality without calling `rt_equal_bool`.
func xaCgBranchEqCh1FalseAgainst(chcode any, lbl any, ctx any, mod any) any {
	return alCons(ctx, xaEmit(
		mod,
		leaRm(1, 0, -2),
		testRi(1, 7),
		jcc("ne", lbl),
		movRm(1, 0, 6),
		cmpRi(1, 1),
		jcc("ne", lbl),
		movzxRm8(1, 0, 14),
		cmpRi(1, chcode),
		jcc("ne", lbl),
	))
}

// <= and >= never accept a pair of boxed f64 (typed f64 <= / >= is an error), so they use rt_cmp_i; < > = use rt_cmp.
func xaCmpCallee(cc any) any {
	if (alEqual(cc, "le") || alEqual(cc, "ge")) {
		return "rt_cmp_i"
	} else {
		return "rt_cmp"
	}
}

// Emit a fused numeric comparison branch with inline fixnum fast path and cold-path `rt_cmp`/`rt_cmp_i` fallback (handling NaN).
func xaCgBranchCmp(cc any, e1 any, e2 any, wanttrue any, lbl any, ctx any, mod any) any {
	jccuse := xaPickCc(cc, wanttrue)
	if alTruthy(xaSmallFixImmP(e2)) {
		return xaCgBranchCmpImm(jccuse, e1, e2, lbl, ctx, mod)
	} else if (alTruthy(xaExprFixnumP(e1, ctx, mod)) && alTruthy(xaExprFixnumP(e2, ctx, mod))) {
		return xaCgBranchCmpFast(jccuse, e1, e2, lbl, ctx, mod)
	} else {
		pr := xaCgPairArgs(e1, e2, ctx, mod)
		ctx1 := alHead(pr)
		lp1 := xaCmodLabel(".Ls", alTail(pr))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Lp", alTail(lp1))
		lpass := alHead(lp2)
		lp3 := xaCmodLabel(".Ln", alTail(lp2))
		lnan := alHead(lp3)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(lp3), movRr(0, 7)),
			orRr(0, 6),
			testRi(0, 7),
			jcc("ne", lslow),
			cmpRr(7, 6),
			jcc(jccuse, lbl),
			label(lpass),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{9, xaCmpCallee(cc)}),
			xaCmodEmitCold([]any{10, 0, 2}),
			xaCmodEmitCold([]any{5, "e", lnan}),
			xaCmodEmitCold([]any{10, 0, 0}),
			xaCmodEmitCold([]any{5, jccuse, lbl}),
			xaCmodEmitCold([]any{7, lpass}),
			xaCmodEmitCold([]any{0, lnan}),
			xaCmodEmitCold([]any{7, func() any { if alTruthy(wanttrue) { return lpass }; return lbl }()}),
		))
	}
}

// Fast path for fused comparison branches when both operands are statically proven fixnums.
func xaCgBranchCmpFast(jccuse any, e1 any, e2 any, lbl any, ctx any, mod any) any {
	r1 := xaCgRegAtom(e1, ctx)
	r2 := xaCgRegAtom(e2, ctx)
	if (((r1 == nil) == nil) && ((r2 == nil) == nil)) {
		return alCons(ctx, xaEmit(mod, cmpRr(r1, r2), jcc(jccuse, lbl)))
	} else if (((r2 == nil) == nil) && (alTruthy(xaAtomInP(e1, ctx)) || alTruthy(xaCgCalleeSavedP(r2)))) {
		saved := xaFnctxXfcslot(ctx)
		ev := func() any {
			if alTruthy(xaAtomInP(e1, ctx)) {
				return alCons(ctx, xaEmitAtomInto(e1, 0, ctx, mod))
			} else {
				rr := xaCgExpr(e1, nil, ctx, mod)
				return alCons(xaCtxRestoreCar(saved, rr), alTail(rr))
			}
		}()
		return alCons(alHead(ev), xaEmit(alTail(ev), cmpRr(0, r2), jcc(jccuse, lbl)))
	} else {
		pr := xaCgPairArgs(e1, e2, ctx, mod)
		return alCons(alHead(pr), xaEmit(xaEmit(alTail(pr), cmpRr(7, 6)), jcc(jccuse, lbl)))
	}
}

// Emit a fused comparison branch against a small fixnum immediate with a cold `rt_cmp` slow path for non-fixnums.
func xaCgBranchCmpImm(jccuse any, e1 any, k any, lbl any, ctx any, mod any) any {
	if alTruthy(xaExprFixnumP(e1, ctx, mod)) {
		return xaCgBranchCmpImmFast(jccuse, e1, k, lbl, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(e1, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		lp1 := xaCmodLabel(".Ls", alTail(r1))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Lp", alTail(lp1))
		lpass := alHead(lp2)
		k8 := (k * 8)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(lp2), testRi(0, 7)),
			jcc("ne", lslow),
			cmpRi(0, k8),
			jcc(jccuse, lbl),
			label(lpass),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{1, 7, 0}),
			xaCmodEmitCold([]any{4, 6, k8}),
			xaCmodEmitCold([]any{9, "rt_cmp"}),
			xaCmodEmitCold([]any{10, 0, 0}),
			xaCmodEmitCold([]any{5, jccuse, lbl}),
			xaCmodEmitCold([]any{7, lpass}),
		))
	}
}

// Fast path for immediate comparison branches when the operand is statically proven to be a fixnum.
func xaCgBranchCmpImmFast(jccuse any, e1 any, k any, lbl any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(e1, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	k8 := (k * 8)
	return alCons(ctx1, xaEmit(xaEmit(alTail(r1), cmpRi(0, k8)), jcc(jccuse, lbl)))
}

// Left-fold an n-ary `f64` arithmetic call into nested binary calls so unboxed XMM codegen can compile it.
func xaF64LeftFold(fsym any, acc any, rem any) any {
	if (rem == nil) {
		return acc
	} else {
		return xaF64LeftFold(fsym, []any{fsym, acc, alHead(rem)}, alTail(rem))
	}
}

// Compile an n-ary all-`f64` `+`, `*`, or `-` call by left-folding it into binary `f64` builtin expressions.
func xaCgF64ArithFold(fop any, args any, intail any, ctx any, mod any) any {
	folded := xaF64LeftFold(alSym(fop), alHead(args), alTail(args))
	return xaCgF64Builtin(fop, xaBuiltinInfo(fop), alTail(folded), 2, intail, ctx, mod)
}

// Specialize polymorphic `(len x)` by static operand type into inline string/vec/typed-vec/map/slice length loads or runtime calls.
func xaCgPolyLen(a0 any, args any, intail any, ctx any, mod any) any {
	ty := xaExprType(a0, ctx, mod)
	if alEqual(ty, "str") {
		return xaCgInlineStrlenOn(a0, intail, ctx, mod)
	} else if (alEqual(ty, "vec") ||
		alTruthy(xaAdtTypeP(ty, mod)) ||
		(stringp(ty) && numberp(xaTypStructNf(ty, mod)))) {
		return xaCgInlineVeclenOn(a0, intail, ctx, mod)
	} else if alEqual(ty, "i64-vec") {
		return xaCgInlineI64veclenOn(a0, intail, ctx, mod)
	} else if alEqual(ty, "f32-vec") {
		return xaCgInlinePveclenOn("f32-vec", 88, "rt_b_f32_vec_len", a0, intail, ctx, mod)
	} else if alEqual(ty, "i32-vec") {
		return xaCgInlinePveclenOn("i32-vec", 184, "rt_b_i32_vec_len", a0, intail, ctx, mod)
	} else if alEqual(ty, "u8-vec") {
		return xaCgInlinePveclenOn("u8-vec", 248, "rt_b_u8_vec_len", a0, intail, ctx, mod)
	} else if alEqual(ty, "map") {
		return xaCgInlineTag5len(168, "rt_b_map_len", a0, intail, ctx, mod)
	} else if alEqual(ty, "slice") {
		return xaCgInlineTag5lenOff(200, 19, "rt_b_slice_len", a0, intail, ctx, mod)
	} else if alEqual(ty, "f64-vec") {
		return xaCgFixed1("rt_b_f64_vec_len", args, intail, ctx, mod)
	} else if (alEqual(ty, "pair") || alEqual(ty, "list")) {
		return xaCgFixed1("rt_b_length", args, intail, ctx, mod)
	} else {
		return xaCgFixed1("rt_b_len", args, intail, ctx, mod)
	}
}

// Specialize polymorphic `(at c i)` by static container type into inline byte, vector, typed-vec, slice, `f64-vec`, or `nth` indexing.
func xaCgPolyAt(args any, intail any, ctx any, mod any) any {
	c := alHead(args)
	i := nth(1, args)
	ty := xaExprType(c, ctx, mod)
	if alEqual(ty, "str") {
		return xaCgInlineCcaOver(args, intail, ctx, mod)
	} else if (alEqual(ty, "vec") ||
		alTruthy(xaAdtTypeP(ty, mod)) ||
		(stringp(ty) && numberp(xaTypStructNf(ty, mod)))) {
		return xaCgInlineVecrefOver(args, intail, ctx, mod)
	} else if alEqual(ty, "i64-vec") {
		return xaCgInlineI64vecrefOver(args, intail, ctx, mod)
	} else if alEqual(ty, "f32-vec") {
		return xaCgFixed2("rt_b_f32_vec_ref", args, intail, ctx, mod)
	} else if alEqual(ty, "i32-vec") {
		return xaCgInlinePvecrefOver("i32-vec", 184, true, "rt_b_i32_vec_ref", args, intail, ctx, mod)
	} else if alEqual(ty, "u8-vec") {
		return xaCgInlinePvecrefOver("u8-vec", 248, nil, "rt_b_u8_vec_ref", args, intail, ctx, mod)
	} else if alEqual(ty, "slice") {
		return xaCgInlineSlicerefOver(args, intail, ctx, mod)
	} else if alEqual(ty, "f64-vec") {
		return xaCgF64Builtin("f64-vec-ref", xaBuiltinInfo("f64-vec-ref"), args, 2, intail, ctx, mod)
	} else if (alEqual(ty, "pair") || alEqual(ty, "list")) {
		return xaCgTryInlineNthOver([]any{i, c}, intail, ctx, mod)
	} else {
		return xaCgFixed2("rt_b_at", args, intail, ctx, mod)
	}
}

// Specialize polymorphic `(put c k v)` to FBIP in-place updates when uniquely owned, or to type-specific map/vector update helpers.
func xaCgPolyPut(args any, intail any, ctx any, mod any) any {
	flbl := xaCgFbipPutLbl(xaCgUniqueExprBase(alHead(args), ctx, mod))
	if (!(flbl == nil)) {
		return xaCgFixed3(flbl, args, intail, ctx, mod)
	} else {
		ty := xaExprType(alHead(args), ctx, mod)
		if alEqual(ty, "map") {
			return xaCgFixed3("rt_b_map_put", args, intail, ctx, mod)
		} else if alEqual(ty, "i64-vec") {
			return xaCgFixed3("rt_b_i64_vec_set", args, intail, ctx, mod)
		} else if alEqual(ty, "f64-vec") {
			return xaCgFixed3("rt_b_f64_vec_set", args, intail, ctx, mod)
		} else if alEqual(ty, "f32-vec") {
			return xaCgFixed3("rt_b_f32_vec_set", args, intail, ctx, mod)
		} else if alEqual(ty, "i32-vec") {
			return xaCgFixed3("rt_b_i32_vec_set", args, intail, ctx, mod)
		} else if alEqual(ty, "u8-vec") {
			return xaCgFixed3("rt_b_u8_vec_set", args, intail, ctx, mod)
		} else if (alEqual(ty, "vec") ||
			alTruthy(xaAdtTypeP(ty, mod)) ||
			(stringp(ty) && numberp(xaTypStructNf(ty, mod)))) {
			return xaCgFixed3("rt_b_vec_set", args, intail, ctx, mod)
		} else {
			return xaCgFixed3("rt_b_put", args, intail, ctx, mod)
		}
	}
}

// Specialize polymorphic `(str x)` by static type (no-op for strings, direct int/f64/sym/slice converters otherwise).
func xaCgPolyStr(a0 any, args any, intail any, ctx any, mod any) any {
	ty := xaExprType(a0, ctx, mod)
	if alEqual(ty, "str") {
		return xaCgExpr(a0, intail, ctx, mod)
	} else if alEqual(ty, 1) {
		return xaCgFixed1("rt_b_number_to_string", args, intail, ctx, mod)
	} else if alEqual(ty, "f64") {
		return xaCgFixed1("rt_b_f64_to_str", args, intail, ctx, mod)
	} else if alEqual(ty, "sym") {
		return xaCgFixed1("rt_b_symbol_to_string", args, intail, ctx, mod)
	} else if alEqual(ty, "slice") {
		return xaCgFixed1("rt_b_slice_to_string", args, intail, ctx, mod)
	} else {
		return xaCgFixed1("rt_b_str", args, intail, ctx, mod)
	}
}

// Specialize polymorphic `(sym x)` by static type (no-op for symbols, direct string/slice-to-symbol converters otherwise).
func xaCgPolySym(a0 any, args any, intail any, ctx any, mod any) any {
	ty := xaExprType(a0, ctx, mod)
	if alEqual(ty, "sym") {
		return xaCgExpr(a0, intail, ctx, mod)
	} else if alEqual(ty, "str") {
		return xaCgFixed1("rt_b_string_to_symbol", args, intail, ctx, mod)
	} else if alEqual(ty, "slice") {
		return xaCgFixed1("rt_b_slice_to_symbol", args, intail, ctx, mod)
	} else {
		return xaCgFixed1("rt_b_sym", args, intail, ctx, mod)
	}
}

// Specialize polymorphic `(int x)` by static type (no-op for fixnums, inline `f64->int`, or string parser).
func xaCgPolyInt(a0 any, args any, intail any, ctx any, mod any) any {
	ty := xaExprType(a0, ctx, mod)
	if alEqual(ty, 1) {
		return xaCgExpr(a0, intail, ctx, mod)
	} else if alEqual(ty, "f64") {
		return xaCgF64Builtin("f64->int", xaBuiltinInfo("f64->int"), args, 1, intail, ctx, mod)
	} else if alEqual(ty, "str") {
		return xaCgFixed1("rt_b_string_to_number", args, intail, ctx, mod)
	} else {
		return xaCgFixed1("rt_b_int", args, intail, ctx, mod)
	}
}

// Dispatch overloaded numeric operators (`+`, `-`, `*`, `/`, `<`, `>`, `=`) to unboxed `f64` codegen when all arguments are `f64`.
func xaCgBuiltinPolyF64(hname any, args any, argc any, intail any, ctx any, mod any) any {
	if (alEqual(hname, "+") && (argc >= 2) && alTruthy(xaAllF64P(args, ctx, mod))) {
		return xaCgF64ArithFold("f64+", args, intail, ctx, mod)
	} else if (alEqual(hname, "*") && (argc >= 2) && alTruthy(xaAllF64P(args, ctx, mod))) {
		return xaCgF64ArithFold("f64*", args, intail, ctx, mod)
	} else if (alEqual(hname, "-") && (argc >= 3) && alTruthy(xaAllF64P(args, ctx, mod))) {
		return xaCgF64ArithFold("f64-", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alTruthy(xaAllF64P(args, ctx, mod))) {
		if alEqual(hname, "-") {
			return xaCgF64Builtin("f64-", xaBuiltinInfo("f64-"), args, 2, intail, ctx, mod)
		} else if alEqual(hname, "/") {
			return xaCgF64Builtin("f64/", xaBuiltinInfo("f64/"), args, 2, intail, ctx, mod)
		} else if alEqual(hname, "<") {
			return xaCgF64Builtin("f64<", xaBuiltinInfo("f64<"), args, 2, intail, ctx, mod)
		} else if alEqual(hname, ">") {
			return xaCgF64Builtin("f64>", xaBuiltinInfo("f64>"), args, 2, intail, ctx, mod)
		} else if alEqual(hname, "=") {
			return xaCgF64Builtin("f64=", xaBuiltinInfo("f64="), args, 2, intail, ctx, mod)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Dispatch polymorphic and short-alias builtins (`cat`, `byte`, `sub`, `get`, `has`, `del`, `len`, `at`, `put`, `str`, `sym`, `int`, f64 ops).
func xaCgBuiltinPoly(hname any, args any, argc any, intail any, ctx any, mod any) any {
	if alEqual(hname, "cat") {
		if alEqual(argc, 0) {
			return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRrip(0, "rt_val_empty_str"))))
		} else if alEqual(argc, 1) {
			return xaCgCat1(alHead(args), intail, ctx, mod)
		} else if alEqual(argc, 2) {
			return xaCgFixed2("rt_str_append2", args, intail, ctx, mod)
		} else {
			return xaCgVariadicBuiltin("rt_b_string_append", args, intail, ctx, mod)
		}
	} else if (alEqual(argc, 2) && alEqual(hname, "byte")) {
		return xaCgInlineCcaOver(args, intail, ctx, mod)
	} else if (alEqual(argc, 3) && alEqual(hname, "sub")) {
		return xaCgFixed3("rt_b_substring", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "get")) {
		if (alTruthy(xaCmodO2P(mod)) && alEqual(xaExprType(alHead(args), ctx, mod), "map")) {
			return xaCgInlineMapGetHas("rt_b_map_get_raw", args, intail, ctx, mod)
		} else {
			return xaCgFixed2("rt_b_map_get", args, intail, ctx, mod)
		}
	} else if (alEqual(argc, 2) && alEqual(hname, "has")) {
		if (alTruthy(xaCmodO2P(mod)) && alEqual(xaExprType(alHead(args), ctx, mod), "map")) {
			return xaCgInlineMapGetHas("rt_b_map_has_raw", args, intail, ctx, mod)
		} else {
			return xaCgFixed2("rt_b_map_has", args, intail, ctx, mod)
		}
	} else if (alEqual(argc, 2) && alEqual(hname, "del")) {
		return xaCgFixed2("rt_b_map_del", args, intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "len")) {
		return xaCgPolyLen(alHead(args), args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "at")) {
		return xaCgPolyAt(args, intail, ctx, mod)
	} else if (alEqual(argc, 3) && alEqual(hname, "put")) {
		return xaCgPolyPut(args, intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "str")) {
		return xaCgPolyStr(alHead(args), args, intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "sym")) {
		return xaCgPolySym(alHead(args), args, intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "int")) {
		return xaCgPolyInt(alHead(args), args, intail, ctx, mod)
	} else {
		return xaCgBuiltinPolyF64(hname, args, argc, intail, ctx, mod)
	}
}

// Entry point for builtin call codegen: enforce fixed arity (emitting `rt_err_arity` on mismatch) before specialized lowering.
func xaCgBuiltin(hname any, binfo any, args any, intail any, ctx any, mod any) any {
	argc := xaListLen(args)
	barity := alHead(binfo)
	if (numberp(barity) && (barity >= 0) && (!(alEqual(argc, barity)))) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, call("rt_err_arity"))))
	} else {
		return xaCgBuiltinChecked(hname, binfo, args, argc, intail, ctx, mod)
	}
}

// Main builtin codegen dispatcher routing each builtin to its inline fast path, FBIP variant, `f64` path, or fixed/variadic runtime call.
func xaCgBuiltinChecked(hname any, binfo any, args any, argc any, intail any, ctx any, mod any) any {
	_chk_argc := argc
	poly := xaCgBuiltinPoly(hname, args, argc, intail, ctx, mod)
	if ((poly == nil) == nil) {
		return poly
	} else if alEqual(hname, "list") {
		return xaCgInlineList(args, intail, ctx, mod)
	} else if alEqual(hname, "vec") {
		return xaCgVec(args, intail, ctx, mod)
	} else if alEqual(hname, "+") {
		return xaCgArithAdd(args, intail, ctx, mod)
	} else if alEqual(hname, "-") {
		return xaCgArithSub(args, intail, ctx, mod)
	} else if alEqual(hname, "*") {
		return xaCgArithMul(args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "/")) {
		return xaCgArithDivmod(nil, alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "mod")) {
		return xaCgArithDivmod(true, alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(hname, "string-append") && alEqual(argc, 0)) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRrip(0, "rt_val_empty_str"))))
	} else if (alEqual(hname, "string-append") && alEqual(argc, 1)) {
		return xaCgCat1(alHead(args), intail, ctx, mod)
	} else if (alEqual(hname, "string-append") && alEqual(argc, 2)) {
		return xaCgFixed2("rt_str_append2", args, intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "car")) {
		return xaCgInlineCarcdr(7, "rt_b_car", alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "cdr")) {
		return xaCgInlineCarcdr(15, "rt_b_cdr", alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "cadr")) {
		return xaCgInlineCarcdr2(15, "rt_b_cdr", 7, "rt_b_car", alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "cddr")) {
		return xaCgInlineCarcdr2(15, "rt_b_cdr", 15, "rt_b_cdr", alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "caar")) {
		return xaCgInlineCarcdr2(7, "rt_b_car", 7, "rt_b_car", alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "cdar")) {
		return xaCgInlineCarcdr2(7, "rt_b_car", 15, "rt_b_cdr", alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "null")) {
		return xaCgInlineNullOn(alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "not")) {
		return xaCgInlineNullOn(alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "pairp")) {
		return xaCgInlineTagp(1, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "symbolp")) {
		return xaCgInlineTagp(3, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "stringp")) {
		return xaCgInlineTagp(2, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "numberp")) {
		return xaCgInlineNumpOn(alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "functionp")) {
		return xaCgInlineTagp(4, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "string-length")) {
		return xaCgInlineStrlenOn(alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "char-code")) {
		return xaCgInlineCharcodeOn(alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "nth")) {
		return xaCgTryInlineNthOver(args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "string-ref")) {
		return xaCgInlineSrefOver(args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "cons")) {
		return xaCgInlineConsOver(args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "eq")) {
		return xaCgInlineEqOver(args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "equal")) {
		return xaCgInlineEqualOver(args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "<")) {
		return xaCgInlineCmp("l", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, ">")) {
		return xaCgInlineCmp("g", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "<=")) {
		return xaCgInlineCmp("le", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, ">=")) {
		return xaCgInlineCmp("ge", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "=")) {
		return xaCgInlineCmp("e", args, intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "vecp")) {
		return xaCgInlineTag5p(104, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "mapp")) {
		return xaCgInlineTag5p(168, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "pidp")) {
		return xaCgInlineTag5p(72, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "slicep")) {
		return xaCgInlineTag5p(200, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "f64p")) {
		return xaCgInlineTag5p(216, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "i64-vecp")) {
		return xaCgInlineTag5p(136, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "f32-vecp")) {
		return xaCgInlineTag5p(88, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "i32-vecp")) {
		return xaCgInlineTag5p(184, alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && (alEqual(hname, "u8-vecp") || alEqual(hname, "f64-vecp"))) {
		return xaCgInlineTag5p(
			func() any { if alEqual(hname, "f64-vecp") { return 56 }; return 248 }(),
			alHead(args),
			intail,
			ctx,
			mod,
		)
	} else if (alEqual(argc, 1) && alEqual(hname, "vec-len")) {
		return xaCgInlineVeclenOn(alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "i64-vec-len")) {
		return xaCgInlineI64veclenOn(alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "f32-vec-len")) {
		return xaCgInlinePveclenOn("f32-vec", 88, "rt_b_f32_vec_len", alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "i32-vec-len")) {
		return xaCgInlinePveclenOn("i32-vec", 184, "rt_b_i32_vec_len", alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "u8-vec-len")) {
		return xaCgInlinePveclenOn("u8-vec", 248, "rt_b_u8_vec_len", alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "map-len")) {
		return xaCgInlineTag5len(168, "rt_b_map_len", alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 1) && alEqual(hname, "slice-len")) {
		return xaCgInlineTag5lenOff(200, 19, nth(1, binfo), alHead(args), intail, ctx, mod)
	} else if (alEqual(argc, 2) && (alEqual(hname, "vec-ref") || alEqual(hname, "__xa_par_ref"))) {
		return xaCgInlineVecrefOver(args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "i64-vec-ref")) {
		return xaCgInlineI64vecrefOver(args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "i32-vec-ref")) {
		return xaCgInlinePvecrefOver("i32-vec", 184, true, "rt_b_i32_vec_ref", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "u8-vec-ref")) {
		return xaCgInlinePvecrefOver("u8-vec", 248, nil, "rt_b_u8_vec_ref", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) &&
		alEqual(hname, "map-get") &&
		alTruthy(xaCmodO2P(mod)) &&
		alEqual(xaExprType(alHead(args), ctx, mod), "map")) {
		return xaCgInlineMapGetHas("rt_b_map_get_raw", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) &&
		alEqual(hname, "map-has") &&
		alTruthy(xaCmodO2P(mod)) &&
		alEqual(xaExprType(alHead(args), ctx, mod), "map")) {
		return xaCgInlineMapGetHas("rt_b_map_has_raw", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "slice-ref")) {
		return xaCgInlineSlicerefOver(args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "char-code-at")) {
		return xaCgInlineCcaOver(args, intail, ctx, mod)
	} else if (alEqual(argc, 3) && alEqual(hname, "string-eq-at")) {
		return xaCgFixed3("rt_b_string_eq_at", args, intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "slice-eq")) {
		return xaCgFixed2("rt_b_slice_eq", args, intail, ctx, mod)
	} else if (alEqual(hname, "fx+") && alEqual(argc, 2)) {
		return xaCgInlineFxaddsub(23, 11, alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(hname, "fx-") && alEqual(argc, 1)) {
		return xaCgInlineFxnegOn(alHead(args), intail, ctx, mod)
	} else if (alEqual(hname, "fx-") && alEqual(argc, 2)) {
		return xaCgInlineFxaddsub(24, 12, alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(hname, "fx*") && alEqual(argc, 2)) {
		return xaCgInlineFxmulOn(alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(hname, "fx/") && alEqual(argc, 2)) {
		return xaCgInlineFxdivmod(nil, alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(hname, "fxmod") && alEqual(argc, 2)) {
		return xaCgInlineFxdivmod(true, alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(hname, "fx<") && alEqual(argc, 2)) {
		return xaCgInlineFxcmp("l", args, intail, ctx, mod)
	} else if (alEqual(hname, "fx>") && alEqual(argc, 2)) {
		return xaCgInlineFxcmp("g", args, intail, ctx, mod)
	} else if (alEqual(hname, "fx<=") && alEqual(argc, 2)) {
		return xaCgInlineFxcmp("le", args, intail, ctx, mod)
	} else if (alEqual(hname, "fx>=") && alEqual(argc, 2)) {
		return xaCgInlineFxcmp("ge", args, intail, ctx, mod)
	} else if (alEqual(hname, "fx=") && alEqual(argc, 2)) {
		return xaCgInlineFxcmp("e", args, intail, ctx, mod)
	} else if (alEqual(hname, "fxand") && alEqual(argc, 2)) {
		return xaCgInlineFxbit(26, 31, alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(hname, "fxor") && alEqual(argc, 2)) {
		return xaCgInlineFxbit(25, 32, alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(hname, "fxxor") && alEqual(argc, 2)) {
		return xaCgInlineFxbit(27, 33, alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(hname, "fxshl") && alEqual(argc, 2)) {
		return xaCgInlineFxshlOn(alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(hname, "fxshr") && alEqual(argc, 2)) {
		return xaCgInlineFxshrOn(alHead(args), nth(1, args), intail, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "bytes-skip-ws")) {
		if alTruthy(xaCmodO2P(mod)) {
			return xaCgInlineBytesSkipWsOver(args, intail, ctx, mod)
		} else {
			return xaCgFixed2("rt_b_bytes_skip_ws", args, intail, ctx, mod)
		}
	} else if (alEqual(argc, 2) && alEqual(hname, "bytes-u32-at")) {
		if alTruthy(xaCmodO2P(mod)) {
			return xaCgInlineBytesAtOver(4, 0, args, intail, ctx, mod)
		} else {
			return xaCgFixed2("rt_b_bytes_u32_at", args, intail, ctx, mod)
		}
	} else if (alEqual(argc, 2) && alEqual(hname, "bytes-u64-at")) {
		if alTruthy(xaCmodO2P(mod)) {
			return xaCgInlineBytesAtOver(8, 1, args, intail, ctx, mod)
		} else {
			return xaCgFixed2("rt_b_bytes_u64_at", args, intail, ctx, mod)
		}
	} else if (alEqual(argc, 2) && alEqual(hname, "bytes-i64-at")) {
		if alTruthy(xaCmodO2P(mod)) {
			return xaCgInlineBytesAtOver(8, 2, args, intail, ctx, mod)
		} else {
			return xaCgFixed2("rt_b_bytes_i64_at", args, intail, ctx, mod)
		}
	} else if (alEqual(argc, 3) && alEqual(hname, "bytes-find-byte")) {
		if ((xaEnvHasXmmP(xaFnctxXfcenv(ctx)) == nil) &&
			alEqual(xaExprType(alHead(args), ctx, mod), "str") &&
			alTruthy(xaExprFixnumP(nth(1, args), ctx, mod)) &&
			alTruthy(xaExprFixnumP(nth(2, args), ctx, mod))) {
			return xaCgFixed3("rt_b_bytes_find_byte_raw", args, intail, ctx, mod)
		} else {
			return xaCgFixed3("rt_b_bytes_find_byte", args, intail, ctx, mod)
		}
	} else if (alEqual(argc, 1) && alEqual(hname, "reverse")) {
		if (alTruthy(xaCmodO2P(mod)) &&
			symbolp(alHead(args)) &&
			alTruthy(xaUnshadowedBuiltinP("reverse", ctx, mod)) &&
			alTruthy(func() any {
				pname := alStr(alHead(args))
				return alAnd(
					xaO2ParamRlinP(xaFnctxXfcfn(ctx), pname, mod),
					func() any {
						return alEqual(xaEnvCountName(pname, xaFnctxXfcenv(ctx), 0), 1)
					},
				)
			}())) {
			return xaCgFixed1("rt_fbip_reverse", args, intail, ctx, mod)
		} else {
			return xaCgFixed1("rt_b_reverse", args, intail, ctx, mod)
		}
	} else if (alEqual(hname, "funcall") && (argc >= 1)) {
		return xaCgIndirectCall(alHead(args), alTail(args), intail, ctx, mod)
	} else if alEqual(hname, "apply") {
		return xaCgApplyBuiltinOver(args, intail, ctx, mod)
	} else if alTruthy(xaF64BuiltinNameP(hname)) {
		return xaCgF64Builtin(hname, binfo, args, argc, intail, ctx, mod)
	} else {
		barity := alHead(binfo)
		flbl := nth(1, binfo)
		if alEqual(barity, -1) {
			return xaCgVariadicBuiltin(flbl, args, intail, ctx, mod)
		} else if alEqual(argc, 0) {
			return xaCgFixed0(flbl, intail, ctx, mod)
		} else if alEqual(argc, 1) {
			return xaCgFixed1(flbl, args, intail, ctx, mod)
		} else if alEqual(argc, 2) {
			return xaCgFixed2(flbl, args, intail, ctx, mod)
		} else if alEqual(argc, 4) {
			return xaCgFixed4(flbl, args, intail, ctx, mod)
		} else {
			fblbl := xaCgFbip3argLbl(hname, args, ctx, mod)
			return xaCgFixed3(
				func() any { if (fblbl == nil) { return flbl }; return fblbl }(),
				args,
				intail,
				ctx,
				mod,
			)
		}
	}
}

// Emit an inline HAMT root-level symbol-key probe for `-O2` `map-get`/`map-has` with cold-path fallbacks for collisions/non-symbols.
func xaCgInlineMapGetHas(rawlbl any, args any, intail any, ctx any, mod any) any {
	isget := alEqual(rawlbl, "rt_b_map_get_raw")
	symlbl := func() any { if alTruthy(isget) { return "rt_b_map_get_sym_raw" }; return "rt_b_map_has_sym_raw" }()
	issym := alEqual(xaExprType(nth(1, args), ctx, mod), "sym")
	pr := xaCgPairArgs(alHead(args), nth(1, args), ctx, mod)
	ctx1 := alHead(pr)
	lp1 := xaCmodLabel(".Lme", alTail(pr))
	lempty := alHead(lp1)
	lp2 := xaCmodLabel(".Lms", alTail(lp1))
	lslows := alHead(lp2)
	lp3 := xaCmodLabel(".Lmd", alTail(lp2))
	ldone := alHead(lp3)
	lp4 := func() any { if alTruthy(issym) { return alCons(nil, alTail(lp3)) }; return xaCmodLabel(".Lma", alTail(lp3)) }()
	lslowa := alHead(lp4)
	m0 := xaEmit(alTail(lp4), movRm(8, 7, 11))
	m1 := xaEmit(m0, cmpRi(8, 7))
	m2 := xaEmit(m1, jcc("e", lempty))
	m3 := func() any { if alTruthy(issym) { return m2 }; return xaEmit(m2, movRr(10, 6), andRi(10, 7), cmpRi(10, 3), jcc("ne", lslowa)) }()
	m4 := xaEmit(m3, movRm(9, 6, 13))
	m5 := xaEmit(m4, movRm(11, 8, 3))
	m6 := xaEmit(m5, movRi(10, 4294967296))
	m7 := xaEmit(m6, testRr(11, 10))
	m8 := xaEmit(m7, jcc("ne", lslows))
	m9 := xaEmit(m8, movRr(1, 9))
	m10 := xaEmit(m9, andRi(1, 31))
	m11 := xaEmit(m10, movRi(2, 1))
	m12 := xaEmit(m11, shlRcl(2))
	m13 := xaEmit(m12, testRr(11, 2))
	m14 := xaEmit(m13, jcc("e", lempty))
	m15 := xaEmit(m14, subRi(2, 1))
	m16 := xaEmit(m15, andRr(2, 11))
	m17 := xaEmit(m16, popcntRr(2, 2))
	m18 := xaEmit(m17, leaRm(0, 8, 11))
	m19 := xaEmit(m18, movRx64(2, 0, 2))
	m20 := xaEmit(m19, movRr(0, 2))
	m21 := xaEmit(m20, andRi(0, 7))
	m22 := xaEmit(m21, cmpRi(0, 1))
	m23 := xaEmit(m22, jcc("ne", lslows))
	m24 := xaEmit(m23, movRm(0, 2, 7))
	m25 := xaEmit(m24, cmpRr(0, 6))
	m26 := xaEmit(m25, jcc("ne", lempty))
	m27 := func() any { if alTruthy(isget) { return xaEmit(m26, movRm(0, 2, 15)) }; return xaEmit(m26, movRrip(0, "rt_val_t")) }()
	m28 := xaEmit(m27, label(ldone))
	mc1 := xaCmodEmitCold([]any{0, lempty}, m28)
	mc2 := xaCmodEmitCold([]any{4, 0, 7}, mc1)
	mc3 := xaCmodEmitCold([]any{7, ldone}, mc2)
	mc4 := xaCmodEmitCold([]any{0, lslows}, mc3)
	mc5 := xaCmodEmitCold([]any{9, symlbl}, mc4)
	mc6 := xaCmodEmitCold([]any{7, ldone}, mc5)
	mc7 := func() any {
		if alTruthy(issym) {
			return mc6
		} else {
			__th_1 := mc6
			__th_2 := xaCmodEmitCold([]any{0, lslowa}, __th_1)
			__th_3 := xaCmodEmitCold([]any{9, rawlbl}, __th_2)
			return xaCmodEmitCold([]any{7, ldone}, __th_3)
		}
	}()
	return alCons(ctx1, xaFinishTail(intail, ctx1, mc7))
}

// Emit inline `vec-len`: constant-fold raw structs, load raw length directly on proven boxed vectors, skip tag-5 on `"vec"`, or check tag-5 subtag 104.
func xaCgInlineVeclenOn(arg any, intail any, ctx any, mod any) any {
	vt := xaExprType(arg, ctx, mod)
	nf := func() any { if stringp(vt) { return xaTypStructNf(vt, mod) }; return nil }()
	if (numberp(nf) && alTruthy(xaRawStructP(vt, mod)) && alTruthy(xaAtomInP(arg, ctx))) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaCgInt((nf + 1), mod)))
	} else {
		isvec := alOr(xaBoxedVecTypeP(vt, mod), func() any { return xaBceBvecP(arg, ctx, mod) })
		if alTruthy(isvec) {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(arg, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			return alCons(ctx1, xaEmit(xaEmit(alTail(r1), movRm(0, 0, 3)), shlRi(0, 3), xaFinishTail(intail, ctx1)))
		} else {
			return xaCgInlineTag5len(104, "rt_b_vec_len", arg, intail, ctx, mod)
		}
	}
}

// Emit inline `i64-vec-len` (direct length load when statically proven `i64-vec`, else tag-5 subtag 136 guard).
func xaCgInlineI64veclenOn(arg any, intail any, ctx any, mod any) any {
	vt := xaExprType(arg, ctx, mod)
	if alEqual(vt, "i64-vec") {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return alCons(ctx1, xaEmit(xaEmit(alTail(r1), movRm(0, 0, 3)), shlRi(0, 3), xaFinishTail(intail, ctx1)))
	} else {
		return xaCgInlineTag5len(136, "rt_b_i64_vec_len", arg, intail, ctx, mod)
	}
}

// Emit a runtime tag-5 + subtag-136 (`i64-vec`) check jumping to `lslow` unless already statically proven.
func xaCgI64vecTag5Chk(isi64v any, reg any, lslow any, mod any) any {
	if alTruthy(isi64v) {
		return mod
	} else {
		return xaEmit(
			mod,
			leaRm(1, reg, -5),
			testRi(1, 7),
			jcc("ne", lslow),
			movRm(1, reg, -5),
			andRi(1, 248),
			cmpRi(1, 136),
			jcc("ne", lslow),
		)
	}
}

// Emit inline length load for packed numeric vectors (`f32-vec`, `i32-vec`, `u8-vec`), skipping the tag check when statically typed.
func xaCgInlinePveclenOn(ty any, sub any, slowlbl any, arg any, intail any, ctx any, mod any) any {
	vt := xaExprType(arg, ctx, mod)
	if alEqual(vt, ty) {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return alCons(ctx1, xaEmit(xaEmit(alTail(r1), movRm(0, 0, 3)), shlRi(0, 3), xaFinishTail(intail, ctx1)))
	} else {
		return xaCgInlineTag5len(sub, slowlbl, arg, intail, ctx, mod)
	}
}

// Emit a runtime tag-5 + packed-vector subtag guard jumping to `lslow` unless statically proven.
func xaCgPvecTag5Chk(ispv any, sub any, reg any, lslow any, mod any) any {
	if alTruthy(ispv) {
		return mod
	} else {
		return xaEmit(
			mod,
			leaRm(1, reg, -5),
			testRi(1, 7),
			jcc("ne", lslow),
			movRm(1, reg, -5),
			andRi(1, 248),
			cmpRi(1, sub),
			jcc("ne", lslow),
		)
	}
}

// Emit `-O2` zero-call inline `i32-vec-ref` / `u8-vec-ref` load for proven typed vector and fixnum index, handling negative wraparound in a cold stub.
func xaCgInlinePvecrefBodyO2(isi32 any, vreg any, ireg any, inb any, intail any, ctx any, mod any) any {
	if alTruthy(inb) {
		return alCons(ctx, xaEmit(
			mod,
			movRr(1, ireg),
			sarRi(1, 3),
			leaRm(2, vreg, 11),
			xaCmodEmit([]any{func() any { if alTruthy(isi32) { return 120 }; return 40 }(), 0, 2, 1}),
			shlRi(0, 3),
			xaFinishTail(intail, ctx),
		))
	} else {
		lp1 := xaCmodLabel(".Ln", mod)
		lneg := alHead(lp1)
		lp2 := xaCmodLabel(".Ll", alTail(lp1))
		lload := alHead(lp2)
		return alCons(ctx, xaEmit(
			alTail(lp2),
			movRr(1, ireg),
			sarRi(1, 3),
			movRm(2, vreg, 3),
			cmpRr(1, 2),
			jcc("ae", lneg),
			label(lload),
			leaRm(2, vreg, 11),
			xaCmodEmit([]any{func() any { if alTruthy(isi32) { return 120 }; return 40 }(), 0, 2, 1}),
			shlRi(0, 3),
			xaCmodEmitCold([]any{0, lneg}),
			xaCmodEmitCold([]any{10, 1, 0}),
			xaCmodEmitCold([]any{5, "ge", "rt_prim_oob"}),
			xaCmodEmitCold([]any{23, 1, 2}),
			xaCmodEmitCold([]any{10, 1, 0}),
			xaCmodEmitCold([]any{5, "l", "rt_prim_oob"}),
			xaCmodEmitCold([]any{7, lload}),
			xaFinishTail(intail, ctx),
		))
	}
}

// Emit inline `i32-vec-ref` / `u8-vec-ref` indexed element load, eliding tag and bounds checks when proven by static types and BCE.
func xaCgInlinePvecrefOver(ty any, sub any, isi32 any, slowlbl any, args any, intail any, ctx any, mod any) any {
	vexpr := alHead(args)
	iexpr := nth(1, args)
	vt := xaExprType(vexpr, ctx, mod)
	ispv := alEqual(vt, ty)
	ifix := xaExprFixnumP(iexpr, ctx, mod)
	inb := xaBceInboundsP(vexpr, iexpr, ctx, mod)
	if (alTruthy(xaCmodO2P(mod)) && alTruthy(ispv) && alTruthy(ifix)) {
		rv := xaCgRegAtom(vexpr, ctx)
		ri := xaCgRegAtom(iexpr, ctx)
		if ((!(rv == nil)) && (!(ri == nil))) {
			return xaCgInlinePvecrefBodyO2(isi32, rv, ri, inb, intail, ctx, mod)
		} else if ((!(rv == nil)) && alTruthy(xaAtomInP(iexpr, ctx))) {
			return xaCgInlinePvecrefBodyO2(isi32, rv, 0, inb, intail, ctx, xaEmitAtomInto(iexpr, 0, ctx, mod))
		} else if ((!(rv == nil)) && alTruthy(xaCgCalleeSavedP(rv))) {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(iexpr, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			return xaCgInlinePvecrefBodyO2(isi32, rv, 0, inb, intail, ctx1, alTail(r1))
		} else {
			pr := xaCgPairArgs(vexpr, iexpr, ctx, mod)
			return xaCgInlinePvecrefBodyO2(isi32, 7, 6, inb, intail, alHead(pr), alTail(pr))
		}
	} else {
		pr := xaCgPairArgs(vexpr, iexpr, ctx, mod)
		ctx1 := alHead(pr)
		if (alTruthy(ispv) && alTruthy(ifix) && alTruthy(inb)) {
			return alCons(ctx1, xaEmit(
				xaEmit(alTail(pr), movRr(1, 6)),
				sarRi(1, 3),
				leaRm(2, 7, 11),
				xaCmodEmit([]any{func() any { if alTruthy(isi32) { return 120 }; return 40 }(), 0, 2, 1}),
				shlRi(0, 3),
				xaFinishTail(intail, ctx1),
			))
		} else {
			lp1 := xaCmodLabel(".Ls", alTail(pr))
			lslow := alHead(lp1)
			lp2 := xaCmodLabel(".Ld", alTail(lp1))
			ldone := alHead(lp2)
			m7 := xaCgPvecTag5Chk(ispv, sub, 7, lslow, alTail(lp2))
			m8 := xaCgVecrefIdxTag(ifix, lslow, m7)
			m9 := xaEmit(m8, movRr(1, 6))
			m10 := xaEmit(m9, sarRi(1, 3))
			return alCons(ctx1, xaEmit(
				func() any { if alTruthy(inb) { return m10 }; return xaEmit(m10, movRm(2, 7, 3), cmpRr(1, 2), jcc("ae", lslow)) }(),
				leaRm(2, 7, 11),
				xaCmodEmit([]any{func() any { if alTruthy(isi32) { return 120 }; return 40 }(), 0, 2, 1}),
				shlRi(0, 3),
				label(ldone),
				xaCmodEmitCold([]any{0, lslow}),
				xaCmodEmitCold([]any{9, slowlbl}),
				xaCmodEmitCold([]any{7, ldone}),
				xaFinishTail(intail, ctx1),
			))
		}
	}
}

// Emit `-O2` typed `i64-vec` load with zero-call cold negative-index wraparound and either BigInt boxing or direct `rt_err_not_num` trap (`fxonly`).
func xaCgInlineI64vecrefBodyO2(vreg any, ireg any, inb any, fxonly any, intail any, ctx any, mod any) any {
	if alTruthy(inb) {
		m0 := xaEmit(mod, leaRm(2, vreg, 11), addRr(2, ireg), movRm(0, 2, 0))
		if alTruthy(fxonly) {
			return alCons(ctx, xaEmit(m0, imulRri(0, 0, 8), jcc("o", "rt_err_not_num"), xaFinishTail(intail, ctx)))
		} else {
			lp := xaCmodLabel(".Ld", m0)
			ldone := alHead(lp)
			return alCons(ctx, xaEmit(alTail(lp), xaCgRawI64BoxRax(ldone), xaFinishTail(intail, ctx)))
		}
	} else {
		m0 := func() any { if alEqual(ireg, 6) { return mod }; return xaEmit(mod, movRr(6, ireg)) }()
		lp1 := xaCmodLabel(".Ln", m0)
		lneg := alHead(lp1)
		lp2 := xaCmodLabel(".Ll", alTail(lp1))
		lload := alHead(lp2)
		m1 := xaEmit(
			alTail(lp2),
			movRm(1, vreg, 3),
			shlRi(1, 3),
			cmpRr(6, 1),
			jcc("ae", lneg),
			label(lload),
			leaRm(2, vreg, 11),
			addRr(2, 6),
			movRm(0, 2, 0),
		)
		m2 := func() any {
			if alTruthy(fxonly) {
				return xaEmit(m1, imulRri(0, 0, 8), jcc("o", "rt_err_not_num"))
			} else {
				lp3 := xaCmodLabel(".Ld", m1)
				ldone := alHead(lp3)
				return xaCgRawI64BoxRax(ldone, alTail(lp3))
			}
		}()
		return alCons(ctx, xaEmit(
			m2,
			xaCmodEmitCold([]any{0, lneg}),
			xaCmodEmitCold([]any{10, 6, 0}),
			xaCmodEmitCold([]any{5, "ge", "rt_prim_oob"}),
			xaCmodEmitCold([]any{23, 6, 1}),
			xaCmodEmitCold([]any{10, 6, 0}),
			xaCmodEmitCold([]any{5, "l", "rt_prim_oob"}),
			xaCmodEmitCold([]any{7, lload}),
			xaFinishTail(intail, ctx),
		))
	}
}

// Emit an `-O2` typed `i64-vec` element load that traps directly to `rt_err_not_num` on 61-bit fixnum overflow for fixnum-only consumers.
func xaCgInlineI64vecrefFxOver(args any, intail any, ctx any, mod any) any {
	vexpr := alHead(args)
	iexpr := nth(1, args)
	inb := xaBceInboundsP(vexpr, iexpr, ctx, mod)
	rv := xaCgRegAtom(vexpr, ctx)
	ri := xaCgRegAtom(iexpr, ctx)
	if ((!(rv == nil)) && (!(ri == nil))) {
		return xaCgInlineI64vecrefBodyO2(rv, ri, inb, true, intail, ctx, mod)
	} else if ((!(rv == nil)) && alTruthy(xaAtomInP(iexpr, ctx))) {
		return xaCgInlineI64vecrefBodyO2(rv, 6, inb, true, intail, ctx, xaEmitAtomInto(iexpr, 6, ctx, mod))
	} else if ((!(rv == nil)) && alTruthy(xaCgCalleeSavedP(rv))) {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(iexpr, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return xaCgInlineI64vecrefBodyO2(rv, 0, inb, true, intail, ctx1, alTail(r1))
	} else {
		pr := xaCgPairArgs(vexpr, iexpr, ctx, mod)
		return xaCgInlineI64vecrefBodyO2(7, 6, inb, true, intail, alHead(pr), alTail(pr))
	}
}

// Emits a checked packed i64 load, boxing it on fixnum overflow and eliding bounds checks when proven.
func xaCgInlineI64vecrefOver(args any, intail any, ctx any, mod any) any {
	vexpr := alHead(args)
	iexpr := nth(1, args)
	vt := xaExprType(vexpr, ctx, mod)
	isi64v := alEqual(vt, "i64-vec")
	ifix := xaExprFixnumP(iexpr, ctx, mod)
	inb := xaBceInboundsP(vexpr, iexpr, ctx, mod)
	if (alTruthy(xaCmodO2P(mod)) && alTruthy(isi64v) && alTruthy(ifix)) {
		rv := xaCgRegAtom(vexpr, ctx)
		ri := xaCgRegAtom(iexpr, ctx)
		if ((!(rv == nil)) && (!(ri == nil))) {
			return xaCgInlineI64vecrefBodyO2(rv, ri, inb, nil, intail, ctx, mod)
		} else if ((!(rv == nil)) && alTruthy(xaAtomInP(iexpr, ctx))) {
			return xaCgInlineI64vecrefBodyO2(rv, 6, inb, nil, intail, ctx, xaEmitAtomInto(iexpr, 6, ctx, mod))
		} else if ((!(rv == nil)) && alTruthy(xaCgCalleeSavedP(rv))) {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(iexpr, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			return xaCgInlineI64vecrefBodyO2(rv, 0, inb, nil, intail, ctx1, alTail(r1))
		} else {
			pr := xaCgPairArgs(vexpr, iexpr, ctx, mod)
			return xaCgInlineI64vecrefBodyO2(7, 6, inb, nil, intail, alHead(pr), alTail(pr))
		}
	} else {
		pr := xaCgPairArgs(vexpr, iexpr, ctx, mod)
		ctx1 := alHead(pr)
		lp := xaCmodLabel(".Ld", alTail(pr))
		ldone := alHead(lp)
		if (alTruthy(isi64v) && alTruthy(ifix) && alTruthy(inb)) {
			return alCons(ctx1, xaEmit(
				xaEmit(alTail(lp), leaRm(2, 7, 11)),
				addRr(2, 6),
				movRm(0, 2, 0),
				xaCgRawI64BoxRax(ldone),
				xaFinishTail(intail, ctx1),
			))
		} else {
			lp1 := xaCmodLabel(".Ls", alTail(lp))
			lslow := alHead(lp1)
			m7 := xaCgI64vecTag5Chk(isi64v, 7, lslow, alTail(lp1))
			m8 := xaCgVecrefIdxTag(ifix, lslow, m7)
			return alCons(ctx1, xaEmit(
				func() any { if alTruthy(inb) { return m8 }; return xaEmit(m8, movRm(1, 7, 3), shlRi(1, 3), cmpRr(6, 1), jcc("ae", lslow)) }(),
				leaRm(2, 7, 11),
				addRr(2, 6),
				movRm(0, 2, 0),
				xaCgRawI64BoxRax(ldone),
				xaCmodEmitCold([]any{0, lslow}),
				xaCmodEmitCold([]any{9, "rt_b_i64_vec_ref"}),
				xaCmodEmitCold([]any{7, ldone}),
				xaFinishTail(intail, ctx1),
			))
		}
	}
}

// Worklist verifier proving an integer subexpression compiles call-free without clobbering live XMM scratch registers.
func xaF64SafeFixexprLoop(wl any, ctx any, mod any) any {
	if (wl == nil) {
		return true
	} else {
		expr := alHead(wl)
		rem := alTail(wl)
		if numberp(expr) {
			if alTruthy(xaFixnumFits(expr)) {
				return xaF64SafeFixexprLoop(rem, ctx, mod)
			} else {
				return nil
			}
		} else if symbolp(expr) {
			vname := alStr(expr)
			if (((xaLexLookup(vname, xaFnctxXfcenv(ctx)) == nil) == nil) &&
				alEqual(xaLexLookup(vname, xaFnctxXfcfix(ctx)), 1)) {
				return xaF64SafeFixexprLoop(rem, ctx, mod)
			} else {
				return nil
			}
		} else if (pairp(expr) == nil) {
			return nil
		} else {
			hd := alHead(expr)
			if (symbolp(hd) == nil) {
				return nil
			} else {
				hname := alStr(hd)
				if (xaUnshadowedBuiltinP(hname, ctx, mod) == nil) {
					return nil
				} else {
					args := alTail(expr)
					argc := xaListLen(args)
					if (alEqual(argc, 1) && alEqual(hname, "fx-")) {
						return xaF64SafeFixexprLoop(alCons(alHead(args), rem), ctx, mod)
					} else if (alEqual(argc, 2) &&
						(alEqual(hname, "fx+") ||
							alEqual(hname, "fx-") ||
							alEqual(hname, "fx*") ||
							alEqual(hname, "fxand") ||
							alEqual(hname, "fxor") ||
							alEqual(hname, "fxxor") ||
							alEqual(hname, "fxshl") ||
							alEqual(hname, "fxshr"))) {
						return xaF64SafeFixexprLoop(alCons(alHead(args), alCons(nth(1, args), rem)), ctx, mod)
					} else if (alEqual(argc, 1) && alEqual(hname, "string-length")) {
						s := alHead(args)
						if (symbolp(s) &&
							((xaLexLookup(alStr(s), xaFnctxXfcenv(ctx)) == nil) == nil) &&
							alEqual(xaExprType(s, ctx, mod), "str")) {
							return xaF64SafeFixexprLoop(rem, ctx, mod)
						} else {
							return nil
						}
					} else if (alEqual(argc, 1) && alEqual(hname, "vec-len")) {
						v := alHead(args)
						if (symbolp(v) &&
							((xaLexLookup(alStr(v), xaFnctxXfcenv(ctx)) == nil) == nil) &&
							alTruthy(xaBoxedVecTypeP(xaExprType(v, ctx, mod), mod))) {
							return xaF64SafeFixexprLoop(rem, ctx, mod)
						} else {
							return nil
						}
					} else if (alEqual(argc, 1) &&
						(alEqual(hname, "i64-vec-len") ||
							alEqual(hname, "f32-vec-len") ||
							alEqual(hname, "i32-vec-len") ||
							alEqual(hname, "u8-vec-len"))) {
						v := alHead(args)
						want := func() any {
							if alEqual(hname, "i64-vec-len") {
								return "i64-vec"
							} else if alEqual(hname, "f32-vec-len") {
								return "f32-vec"
							} else if alEqual(hname, "i32-vec-len") {
								return "i32-vec"
							} else {
								return "u8-vec"
							}
						}()
						if (symbolp(v) &&
							((xaLexLookup(alStr(v), xaFnctxXfcenv(ctx)) == nil) == nil) &&
							alEqual(xaExprType(v, ctx, mod), want)) {
							return xaF64SafeFixexprLoop(rem, ctx, mod)
						} else {
							return nil
						}
					} else if (alEqual(argc, 1) && alEqual(hname, "len")) {
						x := alHead(args)
						if (symbolp(x) &&
							((xaLexLookup(alStr(x), xaFnctxXfcenv(ctx)) == nil) == nil) &&
							alTruthy(func() any {
								xt := xaExprType(x, ctx, mod)
								return alOr(
									alEqual(xt, "str"),
									func() any {
										return alOr(
											alEqual(xt, "i64-vec"),
											func() any {
												return alOr(
													alEqual(xt, "f32-vec"),
													func() any {
														return alOr(
															alEqual(xt, "i32-vec"),
															func() any {
																return alOr(alEqual(xt, "u8-vec"), func() any { return xaBoxedVecTypeP(xt, mod) })
															},
														)
													},
												)
											},
										)
									},
								)
							}())) {
							return xaF64SafeFixexprLoop(rem, ctx, mod)
						} else {
							return nil
						}
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Check whether an integer expression (for `(f64 n)` or `f64-vec-ref` index) can run safely inside an unboxed XMM expression tree.
func xaF64SafeFixexprP(expr any, ctx any, mod any) any {
	return xaF64SafeFixexprLoop([]any{expr}, ctx, mod)
}

// Check whether `(vec-ref v ci)` reads a valid field from a statically typed local raw all-`f64` struct.
func xaF64StructVecrefP(v any, ci any, ctx any, mod any) any {
	if (symbolp(v) &&
		((xaLexLookup(alStr(v), xaFnctxXfcenv(ctx)) == nil) == nil) &&
		numberp(ci) &&
		(ci >= 1)) {
		vt := xaExprType(v, ctx, mod)
		if (stringp(vt) && alTruthy(xaRawF64StructP(vt, mod))) {
			nf := xaTypStructNf(vt, mod)
			return (numberp(nf) && (ci <= nf))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Recognize 1-argument user struct field getter functions so unboxed `f64` codegen can load their field directly into XMM.
func xaF64StructAccIdx(hname any, args any, ctx any, mod any) any {
	if ((!(alEqual(xaListLen(args), 1))) ||
		((xaLexLookup(hname, xaFnctxXfcenv(ctx)) == nil) == nil) ||
		alTruthy(xaTraceMatchesP(xaCmodTraceFn(mod), hname))) {
		return nil
	} else {
		frec := xaSbGetVal(hname, xaCmodXcmfuns(mod))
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
					ba1 := nth(2, b0)
					if ((alEqual(bh, "__xa_raw_f64_ref") ||
							((alEqual(bh, "vec-ref") || alEqual(bh, "at")) &&
								(!(alEqual(bh, alStr(alHead(ps))))) &&
								(xaSbHasP(bh, xaCmodXcmfuns(mod)) == nil))) &&
						symbolp(ba0) &&
						alEqual(alStr(ba0), alStr(alHead(ps))) &&
						alTruthy(xaF64StructVecrefP(alHead(args), ba1, ctx, mod))) {
						if (alEqual(bh, "__xa_raw_f64_ref") ||
							alTruthy(xaRawF64StructP(xaExprType(alHead(args), ctx, mod), mod))) {
							return alCons(alSym("raw"), ba1)
						} else {
							return alCons(alSym("boxed"), ba1)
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
}

// Determine whether a builtin/arithmetic operation can execute directly in XMM registers within the 8-register scratch depth limit.
func xaF64UnboxableOpP(hname any, args any, argc any, ctx any, mod any, depth any) any {
	if (depth > 7) {
		return nil
	} else if (alEqual(argc, 1) && alEqual(hname, "f64sqrt")) {
		return xaF64UnboxableP(alHead(args), ctx, mod, depth)
	} else if (alEqual(argc, 1) && alEqual(hname, "quote") && f64p(alHead(args))) {
		return true
	} else if (alEqual(argc, 1) && alEqual(hname, "f64")) {
		return xaF64SafeFixexprP(alHead(args), ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hname, "__xa_raw_f64_ref")) {
		s := alHead(args)
		ci := nth(1, args)
		if (symbolp(s) &&
			((xaLexLookup(alStr(s), xaFnctxXfcenv(ctx)) == nil) == nil) &&
			numberp(ci) &&
			(ci >= 1) &&
			(ci <= 6)) {
			st := xaExprType(s, ctx, mod)
			if alTruthy(xaRawF64StructP(st, mod)) {
				nf := xaTypStructNf(st, mod)
				return (numberp(nf) && (ci <= nf))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if ((alEqual(argc, 2) && alEqual(hname, "f64-vec-ref")) ||
		(alEqual(argc, 2) &&
			alEqual(hname, "at") &&
			alEqual(xaExprType(alHead(args), ctx, mod), "f64-vec"))) {
		v := alHead(args)
		return alAnd(
			symbolp(v),
			func() any {
				return alAnd(
					((xaLexLookup(alStr(v), xaFnctxXfcenv(ctx)) == nil) == nil),
					func() any {
						return alAnd(
							alEqual(xaExprType(v, ctx, mod), "f64-vec"),
							func() any {
								return xaF64SafeFixexprP(nth(1, args), ctx, mod)
							},
						)
					},
				)
			},
		)
	} else if (alEqual(argc, 2) && (alEqual(hname, "vec-ref") || alEqual(hname, "at"))) {
		return xaF64StructVecrefP(alHead(args), nth(1, args), ctx, mod)
	} else if ((argc >= 3) &&
		(alEqual(hname, "+") || alEqual(hname, "*")) &&
		alTruthy(xaAllF64P(args, ctx, mod))) {
		folded := xaF64LeftFold(
			func() any { if alEqual(hname, "+") { return alSym("f64+") }; return alSym("f64*") }(),
			alHead(args),
			alTail(args),
		)
		return xaF64UnboxableP(folded, ctx, mod, depth)
	} else if (alEqual(argc, 2) &&
		(alEqual(hname, "f64+") ||
			alEqual(hname, "f64-") ||
			alEqual(hname, "f64*") ||
			alEqual(hname, "f64/") ||
			((alEqual(hname, "+") || alEqual(hname, "-") || alEqual(hname, "*") || alEqual(hname, "/")) &&
				alTruthy(xaAllF64P(args, ctx, mod))))) {
		if (depth >= 7) {
			return nil
		} else {
			return alAnd(
				xaF64UnboxableP(alHead(args), ctx, mod, depth),
				func() any {
					return xaF64UnboxableP(nth(1, args), ctx, mod, (depth + 1))
				},
			)
		}
	} else {
		return nil
	}
}

// Determine whether an expression (local, struct getter, `$f64` ABI call, or `f64` op tree) can be evaluated unboxed into an XMM register.
func xaF64UnboxableP(expr any, ctx any, mod any, depth any) any {
	if (depth > 7) {
		return nil
	} else if symbolp(expr) {
		vname := alStr(expr)
		return (((xaLexLookup(vname, xaFnctxXfcenv(ctx)) == nil) == nil) &&
			alEqual(xaLexLookup(vname, xaFnctxXfcfix(ctx)), "f64"))
	} else if (pairp(expr) == nil) {
		return nil
	} else {
		hd := alHead(expr)
		if (symbolp(hd) == nil) {
			return nil
		} else {
			hname := alStr(hd)
			args := alTail(expr)
			if (xaUnshadowedBuiltinP(hname, ctx, mod) == nil) {
				if pairp(xaF64StructAccIdx(hname, args, ctx, mod)) {
					return true
				} else {
					return alAnd(
						xaCmodO2P(mod),
						func() any {
							return alAnd(
								(xaFnctxXfcleaf(ctx) == nil),
								func() any {
									return alAnd(
										(xaCmodXcmprof(mod) == nil),
										func() any {
											return alAnd(
												(xaCmodSandboxP(mod) == nil),
												func() any {
													return alAnd(
														(xaTraceActiveP(mod) == nil),
														func() any {
															return alAnd(
																(xaLexLookup(hname, xaFnctxXfcenv(ctx)) == nil),
																func() any {
																	return alAnd(
																		(!(alEqual(hname, xaFnctxXfcfn(ctx)))),
																		func() any {
																			return alAnd(
																				xaO2FnF64abiP(hname, mod),
																				func() any {
																					return xaF64abiCallArgsUnboxOkP(xaTypFnParams(hname, mod), args, ctx, mod, (depth + 1))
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
			} else {
				return xaF64UnboxableOpP(hname, args, xaListLen(args), ctx, mod, depth)
			}
		}
	}
}

// Return the 0-based parameter index of a variable name in the current function's parameter list.
func xaPnamesFindIdx(pname any, pnames any, idx any) any {
	if (pnames == nil) {
		return nil
	} else if alEqual(alHead(pnames), pname) {
		return idx
	} else {
		return xaPnamesFindIdx(pname, alTail(pnames), (idx + 1))
	}
}

// Count how many times a variable name is bound in the lexical environment (to detect shadowing).
func xaEnvCountName(vname any, env any, cnt any) any {
	if (env == nil) {
		return cnt
	} else if alEqual(alHead(alHead(env)), vname) {
		return xaEnvCountName(vname, alTail(env), (cnt + 1))
	} else {
		return xaEnvCountName(vname, alTail(env), cnt)
	}
}

// Prove a local symbol refers directly to an unshadowed, immutable parameter whose entry guard already verified its raw struct tag/size.
func xaVerifiedRawStructParamP(s any, sub any, ci any, ctx any, mod any) any {
	if ((symbolp(s) == nil) || (numberp(ci) == nil) || (ci < 1)) {
		return nil
	} else {
		fn := xaFnctxXfcfn(ctx)
		if alEqual(alLen(fn), 0) {
			return nil
		} else {
			sname := alStr(s)
			if ((!(xaAvlGet(sname, xaFnctxXfcmut(ctx)) == nil)) ||
				(!(xaAvlGet(sname, xaFnctxXfcboxed(ctx)) == nil))) {
				return nil
			} else if (!(alEqual(xaEnvCountName(sname, xaFnctxXfcenv(ctx), 0), 1))) {
				return nil
			} else {
				pidx := xaPnamesFindIdx(sname, xaFnctxXfcparams(ctx), 0)
				if (pidx == nil) {
					return nil
				} else {
					parloc := nth(pidx, xaFnctxXfcparlocs(ctx))
					curloc := xaLexLookup(sname, xaFnctxXfcenv(ctx))
					if ((curloc == nil) || (!(alTruthy(xaLocEqP(curloc, parloc))))) {
						return nil
					} else {
						pt := nth(pidx, xaTypFnParams(fn, mod))
						isok := func() any { if alEqual(sub, 120) { return xaRawF64StructP(pt, mod) }; return xaRawI64StructP(pt, mod) }()
						if ((isok == nil) || (!(alEqual(xaLexLookup(sname, xaFnctxXfcfix(ctx)), pt)))) {
							return nil
						} else {
							nf := xaTypStructNf(pt, mod)
							if (numberp(nf) && (ci <= nf)) {
								return curloc
							} else {
								return nil
							}
						}
					}
				}
			}
		}
	}
}

// Emit a direct field load (and boxing) from an entry-verified raw `f64` or `i64` struct parameter without re-checking header tags.
func xaCgRawVerifiedRef(vloc any, sub any, ci any, intail any, ctx any, mod any) any {
	isreg := (alEqual(alHead(vloc), 0) && alEqual(nth(2, vloc), 0))
	fastreg := func() any { if alTruthy(isreg) { return nth(1, vloc) }; return 0 }()
	m0 := func() any { if alTruthy(isreg) { return mod }; return xaEmitReadVar(vloc, 0, mod) }()
	off := (11 + ((ci - 1) * 8))
	if alEqual(sub, 120) {
		return alCons(ctx, xaEmit(m0, movsdXm(0, fastreg, off), xaCgF64BoxXmm0, xaFinishTail(intail, ctx)))
	} else {
		lp := xaCmodLabel(".Ld", m0)
		ldone := alHead(lp)
		__th_1 := xaEmit(alTail(lp), movRm(0, fastreg, off))
		__th_2 := xaCgRawI64BoxRax(ldone, __th_1)
		__th_3 := xaFinishTail(intail, ctx, __th_2)
		return alCons(ctx, __th_3)
	}
}

// Load an unboxed `f64` struct field directly into `dstxmm`, skipping header checks on verified params and emitting cold fallback otherwise.
func xaCgF64LoadRawField(s any, ci any, dstxmm any, ctx any, mod any) any {
	vloc := xaVerifiedRawStructParamP(s, 120, ci, ctx, mod)
	if ((vloc == nil) == nil) {
		isreg := (alEqual(alHead(vloc), 0) && alEqual(nth(2, vloc), 0))
		fastreg := func() any { if alTruthy(isreg) { return nth(1, vloc) }; return 0 }()
		m0 := func() any { if alTruthy(isreg) { return mod }; return xaEmitReadVar(vloc, 0, mod) }()
		off := (11 + ((ci - 1) * 8))
		return alCons(ctx, xaEmit(m0, movsdXm(dstxmm, fastreg, off)))
	} else {
		loc := xaLexLookup(alStr(s), xaFnctxXfcenv(ctx))
		isreg := (alEqual(alHead(loc), 0) && alEqual(nth(2, loc), 0))
		fastreg := func() any { if alTruthy(isreg) { return nth(1, loc) }; return 0 }()
		m0 := func() any { if alTruthy(isreg) { return mod }; return xaEmitReadVar(loc, 0, mod) }()
		lp1 := xaCmodLabel(".Lrf", m0)
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Lrd", alTail(lp1))
		ldone := alHead(lp2)
		return alCons(ctx, xaEmit(
			xaEmit(alTail(lp2), leaRm(1, fastreg, -5)),
			testRi(1, 7),
			jcc("ne", lslow),
			movRm(1, fastreg, -5),
			movRr(2, 1),
			andRi(1, 248),
			cmpRi(1, 120),
			jcc("ne", lslow),
			shrRi(2, 8),
			cmpRi(2, (16 + (ci * 8))),
			jcc("b", lslow),
			movsdXm(dstxmm, fastreg, (11 + ((ci - 1) * 8))),
			label(ldone),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{1, 7, fastreg}),
			xaCmodEmitCold([]any{4, 6, (ci * 8)}),
			xaCmodEmitCold([]any{9, "rt_b_vec_ref"}),
			xaCmodEmitCold([]any{14, 1, 0, -5}),
			xaCmodEmitCold([]any{13, 1, 7}),
			xaCmodEmitCold([]any{5, "ne", "rt_err_type"}),
			xaCmodEmitCold([]any{2, 1, 0, -5}),
			xaCmodEmitCold([]any{31, 1, 248}),
			xaCmodEmitCold([]any{10, 1, 216}),
			xaCmodEmitCold([]any{5, "ne", "rt_err_type"}),
			xaCmodEmitCold([]any{2, 0, 0, 3}),
			xaCmodEmitCold([]any{79, dstxmm, 0}),
			xaCmodEmitCold([]any{7, ldone}),
		))
	}
}

// Emit SSE2/XMM instructions for unboxed `f64` operations (`+`/`-`/`*`/`/`/`sqrt`, struct/vec loads, `f64` casts, and `$f64` ABI calls).
func xaCgF64UnboxedOp(hname any, args any, dstxmm any, ctx any, mod any) any {
	accCi := func() any { if (xaUnshadowedBuiltinP(hname, ctx, mod) == nil) { return xaF64StructAccIdx(hname, args, ctx, mod) }; return nil }()
	if pairp(accCi) {
		if alEq(alHead(accCi), alSym("raw")) {
			return xaCgF64LoadRawField(alHead(args), alTail(accCi), dstxmm, ctx, mod)
		} else {
			return alCons(ctx, xaEmit(
				mod,
				xaEmitAtomInto(alHead(args), 0, ctx),
				movRm(0, 0, (11 + (alTail(accCi) * 8))),
				movRm(0, 0, 3),
				movqXr(dstxmm, 0),
			))
		}
	} else if ((xaUnshadowedBuiltinP(hname, ctx, mod) == nil) && alTruthy(xaO2FnF64abiP(hname, mod))) {
		frec := xaSbGetVal(hname, xaCmodXcmfuns(mod))
		flbl := xaFnLblOf(alHead(frec), hname, mod)
		return xaCgF64abiCallEmit(flbl, xaTypFnParams(hname, mod), args, dstxmm, dstxmm, nil, nil, ctx, mod)
	} else if alEqual(hname, "__xa_raw_f64_ref") {
		return xaCgF64LoadRawField(alHead(args), nth(1, args), dstxmm, ctx, mod)
	} else if (alEqual(hname, "quote") && f64p(alHead(args))) {
		__th_1 := mod
		__th_2 := xaCgQuoteInto(alHead(args), 0, __th_1)
		__th_3 := xaCmodEmit([]any{2, 0, 0, 3}, __th_2)
		__th_4 := xaCmodEmit([]any{79, dstxmm, 0}, __th_3)
		return alCons(ctx, __th_4)
	} else if alEqual(hname, "f64") {
		a0 := alHead(args)
		if (numberp(a0) && alTruthy(xaFixnumFits(a0))) {
			m1 := xaEmit(mod, movRi(0, a0))
			return alCons(ctx, xaEmit(m1, cvtsi2sdXr(dstxmm, 0)))
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(a0, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaEmit(alTail(r1), sarRi(0, 3))
			return alCons(ctx1, xaEmit(m1, cvtsi2sdXr(dstxmm, 0)))
		}
	} else if (alEqual(hname, "f64-vec-ref") ||
		(alEqual(hname, "at") && alEqual(xaExprType(alHead(args), ctx, mod), "f64-vec"))) {
		return xaCgF64VecrefUnboxed(alHead(args), nth(1, args), dstxmm, ctx, mod)
	} else if (alEqual(hname, "vec-ref") || alEqual(hname, "at")) {
		ci := nth(1, args)
		if alTruthy(xaRawF64StructP(xaExprType(alHead(args), ctx, mod), mod)) {
			return xaCgF64LoadRawField(alHead(args), ci, dstxmm, ctx, mod)
		} else {
			return alCons(ctx, xaEmit(
				mod,
				xaEmitAtomInto(alHead(args), 0, ctx),
				movRm(0, 0, (11 + (ci * 8))),
				movRm(0, 0, 3),
				movqXr(dstxmm, 0),
			))
		}
	} else if ((xaListLen(args) >= 3) && (alEqual(hname, "+") || alEqual(hname, "*"))) {
		folded := xaF64LeftFold(
			func() any { if alEqual(hname, "+") { return alSym("f64+") }; return alSym("f64*") }(),
			alHead(args),
			alTail(args),
		)
		return xaCgF64Unboxed(folded, dstxmm, ctx, mod)
	} else if alEqual(hname, "f64sqrt") {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64Unboxed(alHead(args), dstxmm, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return alCons(ctx1, xaEmit(alTail(r1), sqrtsdXx(dstxmm, dstxmm)))
	} else {
		sseop := func() any {
			if (alEqual(hname, "f64+") || alEqual(hname, "+")) {
				return 86
			} else if (alEqual(hname, "f64-") || alEqual(hname, "-")) {
				return 87
			} else if (alEqual(hname, "f64*") || alEqual(hname, "*")) {
				return 88
			} else {
				return 89
			}
		}()
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64Unboxed(alHead(args), dstxmm, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		r2 := xaCgF64Unboxed(nth(1, args), (dstxmm + 1), ctx1, alTail(r1))
		ctx2 := xaCtxRestoreCar(saved, r2)
		return alCons(ctx2, xaCmodEmit([]any{sseop, dstxmm, (dstxmm + 1)}, alTail(r2)))
	}
}

// Evaluate an unboxable `f64` expression into `dstxmm`, reading unboxed XMM locals, unboxing boxed locals, or dispatching ops.
func xaCgF64Unboxed(expr any, dstxmm any, ctx any, mod any) any {
	if symbolp(expr) {
		loc := xaLexLookup(alStr(expr), xaFnctxXfcenv(ctx))
		if alEqual(alHead(loc), 3) {
			return alCons(ctx, xaEmit(mod, movsdXx(dstxmm, nth(1, loc))))
		} else if (alEqual(alHead(loc), 0) && alEqual(nth(2, loc), 0)) {
			m1 := xaEmit(mod, movRm(0, nth(1, loc), 3))
			return alCons(ctx, xaEmit(m1, movqXr(dstxmm, 0)))
		} else {
			return alCons(ctx, xaEmit(mod, xaEmitReadVar(loc, 0), movRm(0, 0, 3), movqXr(dstxmm, 0)))
		}
	} else {
		return xaCgF64UnboxedOp(alStr(alHead(expr)), alTail(expr), dstxmm, ctx, mod)
	}
}

// Emit an unboxed `f64-vec-ref` directly into `dstxmm` with BCE bounds-check elision and negative-index support.
func xaCgF64VecrefUnboxed(v any, i any, dstxmm any, ctx any, mod any) any {
	inb := xaBceInboundsP(v, i, ctx, mod)
	if (numberp(i) && (i >= 0) && (i <= 268435455)) {
		m0 := xaEmitAtomInto(v, 0, ctx, mod)
		return alCons(ctx, xaEmit(
			func() any { if alTruthy(inb) { return m0 }; return xaEmit(m0, movRm(1, 0, 3), cmpRi(1, i), jcc("be", "rt_prim_oob")) }(),
			movRm(0, 0, (11 + (i * 8))),
			movqXr(dstxmm, 0),
		))
	} else {
		pr := xaCgPairArgs(v, i, ctx, mod)
		m3 := func() any {
			if alTruthy(inb) {
				return alTail(pr)
			} else {
				m1 := xaEmit(alTail(pr), movRm(1, 7, 3), shlRi(1, 3))
				lp := xaCmodLabel(".Lfvp", m1)
				lpos := alHead(lp)
				return xaEmit(
					xaEmit(alTail(lp), cmpRi(6, 0)),
					jcc("ge", lpos),
					addRr(6, 1),
					label(lpos),
					cmpRr(6, 1),
					jcc("ae", "rt_prim_oob"),
				)
			}
		}()
		m4 := xaEmit(m3, leaRm(2, 7, 11))
		m5 := xaEmit(m4, addRr(2, 6))
		m6 := xaEmit(m5, movRm(0, 2, 0))
		return alCons(alHead(pr), xaEmit(m6, movqXr(dstxmm, 0)))
	}
}

// Allocate a 16-byte tagged `f64` box (header 4312, tag 5) in the nursery from `xmm0` with a cold `rt_f64_box_slow` fallback.
func xaCgF64BoxXmm0(mod any) any {
	lp1 := xaCmodLabel(".Lfbs", mod)
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Lfbd", alTail(lp1))
	ldone := alHead(lp2)
	return xaEmit(
		xaEmit(alTail(lp2), movRr(0, 12)),
		addRi(0, 16),
		cmpRr(0, 13),
		jcc("a", lslow),
		movRi(1, 4312),
		movMr(12, 0, 1),
		movqRx(1, 0),
		movMr(12, 8, 1),
		leaRm(0, 12, 5),
		addRi(12, 16),
		label(ldone),
		xaCmodEmitCold([]any{0, lslow}),
		xaCmodEmitCold([]any{9, "rt_f64_box_slow"}),
		xaCmodEmitCold([]any{7, ldone}),
	)
}

// Recognize explicit `f64*` arithmetic, conversion, vector-ref, and comparison builtin names.
func xaF64BuiltinNameP(hname any) any {
	return (alEqual(hname, "f64+") ||
		alEqual(hname, "f64-") ||
		alEqual(hname, "f64*") ||
		alEqual(hname, "f64/") ||
		alEqual(hname, "f64sqrt") ||
		alEqual(hname, "f64") ||
		alEqual(hname, "f64-vec-ref") ||
		alEqual(hname, "f64->int") ||
		alEqual(hname, "f64<") ||
		alEqual(hname, "f64>") ||
		alEqual(hname, "f64="))
}

// Emit unboxed `ucomisd` comparisons materializing `t`/`nil` in rax while preserving IEEE-754 NaN-false semantics.
func xaCgF64CmpVal(hname any, e1 any, e2 any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgF64Unboxed(e1, 0, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	r2 := xaCgF64Unboxed(e2, 1, ctx1, alTail(r1))
	ctx2 := xaCtxRestoreCar(saved, r2)
	m0 := alTail(r2)
	if alEqual(hname, "f64<") {
		m1 := xaEmit(m0, ucomisdXx(1, 0))
		return alCons(ctx2, xaFinishTail(intail, ctx2, xaEmitBoolCmov("a", m1)))
	} else if alEqual(hname, "f64>") {
		m1 := xaEmit(m0, ucomisdXx(0, 1))
		return alCons(ctx2, xaFinishTail(intail, ctx2, xaEmitBoolCmov("a", m1)))
	} else {
		lp := xaCmodLabel(".Lfev", m0)
		ldone := alHead(lp)
		return alCons(ctx2, xaEmit(
			xaEmit(alTail(lp), ucomisdXx(0, 1)),
			movRi(0, 7),
			jcc("b", ldone),
			movRrip(1, "rt_val_t"),
			cmovcc("e", 0, 1),
			label(ldone),
			xaFinishTail(intail, ctx2),
		))
	}
}

// Compile `f64` builtins using unboxed XMM evaluation + boxing whenever operands unbox, else falling back to runtime helpers.
func xaCgF64Builtin(hname any, binfo any, args any, argc any, intail any, ctx any, mod any) any {
	barity := alHead(binfo)
	if (numberp(barity) && (barity >= 0) && (!(alEqual(argc, barity)))) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, call("rt_err_arity"))))
	} else if (alEqual(argc, 1) && alEqual(hname, "f64->int")) {
		if alTruthy(xaF64UnboxableP(alHead(args), ctx, mod, 0)) {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgF64Unboxed(alHead(args), 0, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaEmit(alTail(r1), call("rt_f64_xmm0_to_int"))
			return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
		} else {
			return xaCgFixed1(nth(1, binfo), args, intail, ctx, mod)
		}
	} else if (alEqual(argc, 2) &&
		(alEqual(hname, "f64<") || alEqual(hname, "f64>") || alEqual(hname, "f64="))) {
		if (alTruthy(xaF64UnboxableP(alHead(args), ctx, mod, 0)) &&
			alTruthy(xaF64UnboxableP(nth(1, args), ctx, mod, 1))) {
			return xaCgF64CmpVal(hname, alHead(args), nth(1, args), intail, ctx, mod)
		} else {
			return xaCgFixed2(nth(1, binfo), args, intail, ctx, mod)
		}
	} else if alTruthy(xaF64UnboxableOpP(hname, args, argc, ctx, mod, 0)) {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64Unboxed(alCons(alSym(hname), args), 0, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaCgF64BoxXmm0(alTail(r1))
		return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
	} else if alEqual(argc, 1) {
		return xaCgFixed1(nth(1, binfo), args, intail, ctx, mod)
	} else {
		return xaCgFixed2(nth(1, binfo), args, intail, ctx, mod)
	}
}

// Flatten prefix arguments and trailing `(list ...)` elements from an `apply` call into a direct argument list.
func xaCgApplySpreadArgs(args any, acc any) any {
	if (alTail(args) == nil) {
		return xaAppendFast(reverse(acc), alTail(alHead(args)))
	} else {
		return xaCgApplySpreadArgs(alTail(args), alCons(alHead(args), acc))
	}
}

// True when `(apply fn p... (list ...))` targets an unshadowed known user function with matching spread arity.
func xaCgApplyDirectFnP(args any, ctx any, mod any) any {
	if (pairp(args) &&
		pairp(alTail(args)) &&
		alTruthy(xaProperListP(args)) &&
		symbolp(alHead(args)) &&
		(!(alHead(args) == nil)) &&
		(!(alEq(alHead(args), true)))) {
		fnm := alStr(alHead(args))
		l := alHead(reverse(args))
		return alAnd(
			(!alTruthy(xaBiAliasP(fnm))),
			func() any {
				return alAnd(
					(xaLexLookup(fnm, xaFnctxXfcenv(ctx)) == nil),
					func() any {
						return alAnd(
							pairp(l),
							func() any {
								return alAnd(
									xaProperListP(l),
									func() any {
										return alAnd(
											symbolp(alHead(l)),
											func() any {
												return alAnd(
													alEqual(alStr(alHead(l)), "list"),
													func() any {
														return alAnd(
															xaUnshadowedBuiltinP("list", ctx, mod),
															func() any {
																return func() any {
																	frec := xaSbGetVal(fnm, xaCmodXcmfuns(mod))
																	return ((!(frec == nil)) && alEqual(xaListLen(xaCgApplySpreadArgs(alTail(args), nil)), nth(1, frec)))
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
	} else {
		return nil
	}
}

// Compile `(apply fn arg ... list)`, lowering known-fn `(list ...)` tail calls directly and using `xa-cg-apply-tail` for O(1) tail calls.
func xaCgApplyBuiltinOver(args any, intail any, ctx any, mod any) any {
	if (alEqual(intail, true) && alTruthy(xaCgApplyDirectFnP(args, ctx, mod))) {
		fnm := alStr(alHead(args))
		frec := xaSbGetVal(fnm, xaCmodXcmfuns(mod))
		sargs := xaCgApplySpreadArgs(alTail(args), nil)
		return xaCgDefunCall(fnm, frec, sargs, intail, ctx, mod)
	} else {
		argc := xaListLen(args)
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlots(argc, ctx)
		base := alHead(sp)
		ctx1 := alTail(sp)
		topsl := ((base + argc) - 1)
		ev := xaCgEvalArgsRevSlots(args, topsl, ctx1, mod)
		ctx2 := xaCtxRestoreCar(saved, ev)
		m0 := xaClearMvIf2(intail, alTail(ev))
		m1 := xaEmit(m0, movRi(7, argc))
		m2 := xaEmit(m1, leaRm(6, 5, xaSlotOff(topsl)))
		tg := xaCgTailGuardCode(xaCmodRetguard(m2), xaCgScalarReturnP(ctx2, m2))
		if (alEqual(intail, true) &&
			(argc >= 2) &&
			(!(alEq(tg, alSym("unsupported")))) &&
			(xaCmodXcmprof(m2) == nil) &&
			(xaFnctxXfcleaf(ctx2) == nil)) {
			return xaCgApplyTail(argc, topsl, tg, ctx2, m2)
		} else {
			m3 := xaEmit(m2, call("rt_b_apply"))
			if alEqual(intail, 2) {
				return alCons(ctx2, m3)
			} else {
				return alCons(ctx2, xaFinishTail(intail, ctx2, m3))
			}
		}
	}
}

// Tail-position apply: rt_apply_tp stages a fixed-arity closure call into the argument registers (r10 = closure);
// the frame is then torn down and entered with a jump (or via rt_tail_guard when a return-type guard or
// single-value truncation applies), keeping tail apply O(1) stack. Anything declined falls back to rt_b_apply.
func xaCgApplyTail(argc any, topsl any, tg any, ctx any, mod any) any {
	lp := xaCmodLabel(".Lap_fb_", mod)
	lfb := alHead(lp)
	lp2 := xaCmodLabel(".Lap_mv_", alTail(lp))
	lmv := alHead(lp2)
	m1 := xaEmit(
		xaEmit(alTail(lp2), call("rt_apply_tp")),
		cmpRi(0, 0),
		jcc("e", lfb),
		movRm(11, 10, 4),
		movRm(15, 5, -32),
		movRm(14, 5, -24),
		movRm(3, 5, -16),
		movRr(4, 5),
		pop(5),
	)
	m2 := func() any { if (tg == nil) { return xaEmit(m1, jmpR(11)) }; return xaEmit(m1, movRi(0, tg), jmp("rt_tail_guard")) }()
	m3 := xaEmit(m2, label(lfb), movRi(7, argc), leaRm(6, 5, xaSlotOff(topsl)), call("rt_b_apply"))
	m4 := func() any {
		if (tg == nil) {
			return xaEmit(
				m3,
				movRgs(9, 224),
				cmpRr(9, 4),
				jcc("ne", lmv),
				leaRm(9, 5, 16),
				movGsr(224, 9),
				label(lmv),
			)
		} else {
			return m3
		}
	}()
	return alCons(ctx, xaFinishTail(true, ctx, m4))
}

// Emit a 0-argument runtime helper call and finalize tail position.
func xaCgFixed0(flbl any, intail any, ctx any, mod any) any {
	m1 := xaEmit(mod, call(flbl))
	return alCons(ctx, xaFinishTail(intail, ctx, m1))
}

// Emit a 1-argument runtime helper call (staging arg in `rdi`), using the atomic fast path when applicable.
func xaCgFixed1(flbl any, args any, intail any, ctx any, mod any) any {
	arg0 := alHead(args)
	if alTruthy(xaAtomP(arg0)) {
		return xaCgFixed1Atom(flbl, arg0, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg0, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return alCons(ctx1, xaEmit(xaEmit(alTail(r1), movRr(7, 0)), call(flbl), xaFinishTail(intail, ctx1)))
	}
}

// Fast path loading an atomic single argument directly into `rdi` before calling a runtime helper.
func xaCgFixed1Atom(flbl any, arg0 any, intail any, ctx any, mod any) any {
	return alCons(ctx, xaEmit(mod, xaEmitAtomInto(arg0, 7, ctx), call(flbl), xaFinishTail(intail, ctx)))
}

// Emit a 2-argument runtime helper call with operands evaluated into `rdi` and `rsi`.
func xaCgFixed2(flbl any, args any, intail any, ctx any, mod any) any {
	pr := xaCgPairArgs(alHead(args), nth(1, args), ctx, mod)
	m1 := xaEmit(alTail(pr), call(flbl))
	return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m1))
}

// Check whether an atomic expression is pure, non-mutable, and guaranteed not to trap as an unbound global.
func xaCgAtomPureLocalP(expr any, ctx any) any {
	if ((expr == nil) || numberp(expr) || stringp(expr)) {
		return true
	} else if symbolp(expr) {
		sname := alStr(expr)
		return (((xaLexLookup(sname, xaFnctxXfcenv(ctx)) == nil) == nil) &&
			(xaAvlGet(sname, xaFnctxXfcmut(ctx)) == nil) &&
			(xaAvlGet(sname, xaFnctxXfcboxed(ctx)) == nil))
	} else if (pairp(expr) && symbolp(alHead(expr)) && alEqual(alStr(alHead(expr)), "quote")) {
		return true
	} else {
		return nil
	}
}

// Evaluate 3 arguments into `rdi` (7), `rsi` (6), `rdx` (2), avoiding stack spills when `a3` or both `(a1, a2)` are pure atoms.
func xaCgLoad3Args(a1 any, a2 any, a3 any, ctx any, mod any) any {
	if alTruthy(xaAtomInP(a3, ctx)) {
		pr := xaCgPairArgs(a1, a2, ctx, mod)
		m1 := xaEmitAtomInto(a3, 2, alHead(pr), alTail(pr))
		return alCons(alHead(pr), m1)
	} else if (alTruthy(xaAtomInP(a1, ctx)) &&
		alTruthy(xaCgAtomPureLocalP(a1, ctx)) &&
		alTruthy(xaAtomInP(a2, ctx)) &&
		alTruthy(xaCgAtomPureLocalP(a2, ctx))) {
		saved := xaFnctxXfcslot(ctx)
		r3 := xaCgExpr(a3, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r3)
		__th_1 := xaEmit(alTail(r3), movRr(2, 0))
		__th_2 := xaEmitAtomInto(a1, 7, ctx1, __th_1)
		__th_3 := xaEmitAtomInto(a2, 6, ctx1, __th_2)
		return alCons(ctx1, __th_3)
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlots(2, ctx)
		s0 := alHead(sp)
		s1 := (s0 + 1)
		ctx1 := alTail(sp)
		r1 := xaCgExpr(a1, nil, ctx1, mod)
		ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1)
		m1 := xaEmit(alTail(r1), movMr(5, xaSlotOff(s0), 0))
		r2 := xaCgExpr(a2, nil, ctx2, m1)
		ctx3 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r2)
		m2 := xaEmit(alTail(r2), movMr(5, xaSlotOff(s1), 0))
		r3 := xaCgExpr(a3, nil, ctx3, m2)
		ctx4 := xaCtxRestoreCar(saved, r3)
		return alCons(ctx4, xaEmit(xaEmit(alTail(r3), movRr(2, 0)), movRm(7, 5, xaSlotOff(s0)), movRm(6, 5, xaSlotOff(s1))))
	}
}

// Emit an `-O2` inline nursery fast path for FBIP `i64-vec-set` / `put`, falling back to cold `rt_fbip_i64_vec_set` when tenured/OOB/negative.
func xaCgInlineFbipI64vecset(a1 any, a2 any, a3 any, intail any, ctx any, mod any) any {
	isi64v := alEqual(xaExprType(a1, ctx, mod), "i64-vec")
	ifix := xaExprFixnumP(a2, ctx, mod)
	vfix := xaExprFixnumP(a3, ctx, mod)
	inb := xaBceInboundsP(a1, a2, ctx, mod)
	pr := xaCgLoad3Args(a1, a2, a3, ctx, mod)
	ctx1 := alHead(pr)
	lp1 := xaCmodLabel(".Ls", alTail(pr))
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Ld", alTail(lp1))
	ldone := alHead(lp2)
	m1 := xaCgI64vecTag5Chk(isi64v, 7, lslow, alTail(lp2))
	m2 := func() any { if alTruthy(ifix) { return m1 }; return xaEmit(m1, testRi(6, 7), jcc("ne", lslow)) }()
	m3 := func() any { if alTruthy(vfix) { return m2 }; return xaEmit(m2, testRi(2, 7), jcc("ne", lslow)) }()
	m4 := xaEmit(
		m3,
		movRgs(10, 320),
		cmpRi(10, 2),
		jcc("e", lslow),
		movRgs(10, 16),
		movRgs(11, 65488),
		cmpRr(10, 11),
		cmovcc("b", 10, 11),
		leaRm(11, 7, -5),
		cmpRr(11, 10),
		jcc("b", lslow),
		movRgs(10, 24),
		cmpRr(11, 10),
		jcc("ae", lslow),
	)
	m5 := func() any { if alTruthy(inb) { return m4 }; return xaEmit(m4, movRm(1, 7, 3), shlRi(1, 3), cmpRr(6, 1), jcc("ae", lslow)) }()
	return alCons(ctx1, xaEmit(
		m5,
		leaRm(1, 7, 11),
		addRr(1, 6),
		movRr(0, 2),
		sarRi(0, 3),
		movMr(1, 0, 0),
		movRr(0, 7),
		label(ldone),
		xaCmodEmitCold([]any{0, lslow}),
		xaCmodEmitCold([]any{9, "rt_fbip_i64_vec_set"}),
		xaCmodEmitCold([]any{7, ldone}),
		xaFinishTail(intail, ctx1),
	))
}

// Emit a 3-argument runtime helper call (`rdi`, `rsi`, `rdx`), specializing `-O2` FBIP `i64-vec-set` inline and avoiding unnecessary spills.
func xaCgFixed3(flbl any, args any, intail any, ctx any, mod any) any {
	a1 := alHead(args)
	a2 := nth(1, args)
	a3 := nth(2, args)
	if (alTruthy(xaCmodO2P(mod)) &&
		alEqual(flbl, "rt_fbip_i64_vec_set") &&
		(xaFnctxXfcleaf(ctx) == nil)) {
		return xaCgInlineFbipI64vecset(a1, a2, a3, intail, ctx, mod)
	} else {
		pr := xaCgLoad3Args(a1, a2, a3, ctx, mod)
		m1 := xaEmit(alTail(pr), call(flbl))
		return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m1))
	}
}

// Emit a 4-argument runtime helper call (`rdi`, `rsi`, `rdx`, `rcx`), spilling earlier args when args 3-4 are non-atomic.
func xaCgFixed4(flbl any, args any, intail any, ctx any, mod any) any {
	a1 := alHead(args)
	a2 := nth(1, args)
	a3 := nth(2, args)
	a4 := nth(3, args)
	if (alTruthy(xaAtomInP(a3, ctx)) && alTruthy(xaAtomInP(a4, ctx))) {
		return xaCgFixed4Atoms(flbl, a1, a2, a3, a4, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlots(3, ctx)
		s0 := alHead(sp)
		s1 := (s0 + 1)
		s2 := (s0 + 2)
		ctx1 := alTail(sp)
		r1 := xaCgExpr(a1, nil, ctx1, mod)
		ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1)
		m1 := xaEmit(alTail(r1), movMr(5, xaSlotOff(s0), 0))
		r2 := xaCgExpr(a2, nil, ctx2, m1)
		ctx3 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r2)
		m2 := xaEmit(alTail(r2), movMr(5, xaSlotOff(s1), 0))
		r3 := xaCgExpr(a3, nil, ctx3, m2)
		ctx4 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r3)
		m3 := xaEmit(alTail(r3), movMr(5, xaSlotOff(s2), 0))
		r4 := xaCgExpr(a4, nil, ctx4, m3)
		ctx5 := xaCtxRestoreCar(saved, r4)
		return alCons(ctx5, xaEmit(
			xaEmit(alTail(r4), movRr(1, 0)),
			movRm(7, 5, xaSlotOff(s0)),
			movRm(6, 5, xaSlotOff(s1)),
			movRm(2, 5, xaSlotOff(s2)),
			call(flbl),
			xaFinishTail(intail, ctx5),
		))
	}
}

// Fast path for 4-argument runtime calls when arguments 3 and 4 are atomic.
func xaCgFixed4Atoms(flbl any, a1 any, a2 any, a3 any, a4 any, intail any, ctx any, mod any) any {
	pr := xaCgPairArgs(a1, a2, ctx, mod)
	ctx1 := alHead(pr)
	__th_1 := pr
	__th_2 := alTail(__th_1)
	__th_3 := xaEmitAtomInto(a3, 2, ctx1, __th_2)
	__th_4 := xaEmitAtomInto(a4, 1, ctx1, __th_3)
	__th_5 := xaCmodEmit([]any{9, flbl}, __th_4)
	__th_6 := xaFinishTail(intail, ctx1, __th_5)
	return alCons(ctx1, __th_6)
}

// Emit a variadic runtime builtin call passing argc in `rdi` and a pointer to reverse-order spilled args in `rsi`.
func xaCgVariadicBuiltin(flbl any, args any, intail any, ctx any, mod any) any {
	argc := xaListLen(args)
	if alEqual(argc, 0) {
		return xaCgVariadic0(flbl, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlots(argc, ctx)
		base := alHead(sp)
		ctx1 := alTail(sp)
		topsl := ((base + argc) - 1)
		ev := xaCgEvalArgsRevSlots(args, topsl, ctx1, mod)
		ctx2 := xaCtxRestoreCar(saved, ev)
		return alCons(ctx2, xaEmit(
			xaEmit(alTail(ev), movRi(7, argc)),
			leaRm(6, 5, xaSlotOff(topsl)),
			call(flbl),
			xaFinishTail(intail, ctx2),
		))
	}
}

// Fast path for 0-argument calls to variadic runtime builtins (`rdi = 0`, `rsi = 0`).
func xaCgVariadic0(flbl any, intail any, ctx any, mod any) any {
	return alCons(ctx, xaEmit(mod, movRi(7, 0), movRi(6, 0), call(flbl), xaFinishTail(intail, ctx)))
}

// Emit one inline `car`/`cdr` dereference step (passing `nil` through, checking tag 1, and cold-calling on type error).
func xaCgCarcdrStep(off any, slowlbl any, mod any) any {
	lp1 := xaCmodLabel(".Ld", mod)
	ldone := alHead(lp1)
	lp2 := xaCmodLabel(".Ls", alTail(lp1))
	lslow := alHead(lp2)
	return xaEmit(
		xaEmit(alTail(lp2), cmpRi(0, 7)),
		jcc("e", ldone),
		leaRm(1, 0, -1),
		testRi(1, 7),
		jcc("ne", lslow),
		movRm(0, 0, off),
		label(ldone),
		xaCmodEmitCold([]any{0, lslow}),
		xaCmodEmitCold([]any{1, 7, 0}),
		xaCmodEmitCold([]any{9, slowlbl}),
		xaCmodEmitCold([]any{7, ldone}),
	)
}

// Emit one inline `car`/`cdr` dereference step for a value already proven non-nil (omitting the `cmp rax, 7` guard).
func xaCgCarcdrStepNonnil(off any, slowlbl any, mod any) any {
	lp1 := xaCmodLabel(".Ld", mod)
	ldone := alHead(lp1)
	lp2 := xaCmodLabel(".Ls", alTail(lp1))
	lslow := alHead(lp2)
	return xaEmit(
		alTail(lp2),
		leaRm(1, 0, -1),
		testRi(1, 7),
		jcc("ne", lslow),
		movRm(0, 0, off),
		label(ldone),
		xaCmodEmitCold([]any{0, lslow}),
		xaCmodEmitCold([]any{1, 7, 0}),
		xaCmodEmitCold([]any{9, slowlbl}),
		xaCmodEmitCold([]any{7, ldone}),
	)
}

// Emit inline `car` or `cdr`, eliding tag checks on proven `pair` and nil checks on proven non-nil locals.
func xaCgInlineCarcdr(off any, slowlbl any, arg any, intail any, ctx any, mod any) any {
	ispair := alEqual(xaExprType(arg, ctx, mod), "pair")
	isnonnil := func() any { if alTruthy(ispair) { return nil }; return xaBceNonnilP(arg, ctx) }()
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(arg, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m1 := func() any {
		if alTruthy(ispair) {
			return xaEmit(alTail(r1), movRm(0, 0, off))
		} else if alTruthy(isnonnil) {
			return xaCgCarcdrStepNonnil(off, slowlbl, alTail(r1))
		} else {
			return xaCgCarcdrStep(off, slowlbl, alTail(r1))
		}
	}()
	return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
}

// Emit fused two-step inline `caar`/`cadr`/`cdar`/`cddr` dereferences without intermediate function calls.
func xaCgInlineCarcdr2(off1 any, slow1 any, off2 any, slow2 any, arg any, intail any, ctx any, mod any) any {
	ispair := alEqual(xaExprType(arg, ctx, mod), "pair")
	isnonnil := func() any { if alTruthy(ispair) { return nil }; return xaBceNonnilP(arg, ctx) }()
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(arg, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	__th_1 := func() any {
		if alTruthy(ispair) {
			return xaEmit(alTail(r1), movRm(0, 0, off1))
		} else if alTruthy(isnonnil) {
			return xaCgCarcdrStepNonnil(off1, slow1, alTail(r1))
		} else {
			return xaCgCarcdrStep(off1, slow1, alTail(r1))
		}
	}()
	__th_2 := xaCgCarcdrStep(off2, slow2, __th_1)
	__th_3 := xaFinishTail(intail, ctx1, __th_2)
	return alCons(ctx1, __th_3)
}

// Unroll `(nth k lst)` inline for constant indices `0 <= k <= 7`, falling back to `rt_b_nth` otherwise.
func xaCgTryInlineNthOver(args any, intail any, ctx any, mod any) any {
	k := alHead(args)
	lst := nth(1, args)
	if (numberp(k) && (k >= 0) && (k <= 7)) {
		return xaCgInlineNth(k, lst, intail, ctx, mod)
	} else {
		return xaCgFixed2("rt_b_nth", args, intail, ctx, mod)
	}
}

// Emit `k` unrolled pair-tag checks and `cdr` loads for inline `(nth k lst)`.
func xaCgNthCdrSteps(k any, lnil any, mod any) any {
	if (k <= 0) {
		return mod
	} else {
		return xaEmit(
			mod,
			leaRm(1, 0, -1),
			testRi(1, 7),
			jcc("ne", lnil),
			movRm(0, 0, 15),
			xaCgNthCdrSteps((k - 1), lnil),
		)
	}
}

// Compile `(nth k lst)` for small constant `k` into unrolled `cdr` steps followed by `car`, returning `nil` if the list ends early.
func xaCgInlineNth(k any, lst any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(lst, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	lp1 := xaCmodLabel(".Ln", alTail(r1))
	lnil := alHead(lp1)
	lp2 := xaCmodLabel(".Ld", alTail(lp1))
	ldone := alHead(lp2)
	__th_1 := lp2
	__th_2 := alTail(__th_1)
	__th_3 := xaCgNthCdrSteps(k, lnil, __th_2)
	__th_4 := xaCmodEmit([]any{14, 1, 0, -1}, __th_3)
	__th_5 := xaCmodEmit([]any{13, 1, 7}, __th_4)
	__th_6 := xaCmodEmit([]any{5, "ne", lnil}, __th_5)
	__th_7 := xaCmodEmit([]any{2, 0, 0, 7}, __th_6)
	__th_8 := xaCmodEmit([]any{7, ldone}, __th_7)
	__th_9 := xaCmodEmit([]any{0, lnil}, __th_8)
	__th_10 := xaCmodEmit([]any{4, 0, 7}, __th_9)
	__th_11 := xaCmodEmit([]any{0, ldone}, __th_10)
	__th_12 := xaFinishTail(intail, ctx1, __th_11)
	return alCons(ctx1, __th_12)
}

// Materialize a Lisp boolean (`rt_val_t` vs `nil` = 7) into rax from CPU flags using branchless `cmovcc`.
func xaEmitBoolCmov(cc any, mod any) any {
	return xaEmit(mod, movRi(0, 7), movRrip(1, "rt_val_t"), cmovcc(cc, 0, 1))
}

// Emit the branchless `cmovcc` boolean materialization sequence into the cold code buffer.
func xaEmitBoolCmovCold(cc any, mod any) any {
	__th_1 := mod
	__th_2 := xaCmodEmitCold([]any{4, 0, 7}, __th_1)
	__th_3 := xaCmodEmitCold([]any{16, 1, "rt_val_t"}, __th_2)
	return xaCmodEmitCold([]any{76, cc, 0, 1}, __th_3)
}

// Emit inline `(null x)` / `(not x)` comparing rax against `nil` (7) and selecting boolean via `cmov`.
func xaCgInlineNullOn(arg any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(arg, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	__th_1 := xaEmit(alTail(r1), cmpRi(0, 7))
	__th_2 := xaEmitBoolCmov("e", __th_1)
	__th_3 := xaFinishTail(intail, ctx1, __th_2)
	return alCons(ctx1, __th_3)
}

// Canonicalize inferred expression types into coarse runtime tag kinds for static predicate folding.
func xaStaticTypeKind(ty any, mod any) any {
	if alEqual(ty, 1) {
		return "num"
	} else if (stringp(ty) == nil) {
		return nil
	} else if (alEqual(ty, "bool") || alEqual(ty, "list")) {
		return nil
	} else if (alEqual(ty, "str") || alEqual(ty, "sym") || alEqual(ty, "pair") || alEqual(ty, "fn")) {
		return ty
	} else if (alEqual(ty, "f64-vec") || alEqual(ty, "vec") || alEqual(ty, "map") || alEqual(ty, "slice")) {
		return ty
	} else if (alEqual(ty, "f64") || alEqual(ty, "pid") || alEqual(ty, "i64-vec")) {
		return ty
	} else if (alEqual(ty, "f32-vec") || alEqual(ty, "i32-vec") || alEqual(ty, "u8-vec")) {
		return ty
	} else if alTruthy(xaRawF64StructP(ty, mod)) {
		return "raw-f64-struct"
	} else if alTruthy(xaRawI64StructP(ty, mod)) {
		return "raw-i64-struct"
	} else if (alTruthy(xaAdtTypeP(ty, mod)) || numberp(xaTypStructNf(ty, mod))) {
		return "vec"
	} else {
		return nil
	}
}

// Statically fold low-tag predicates (`pairp`, `stringp`, `symbolp`, `functionp`) on atomic operands to `1`/`0` when type is known.
func xaStaticTagpFold(tag any, arg any, ctx any, mod any) any {
	if (xaAtomP(arg) == nil) {
		return nil
	} else {
		k := xaStaticTypeKind(xaExprType(arg, ctx, mod), mod)
		if (k == nil) {
			return nil
		} else if alEqual(tag, 1) {
			if alEqual(k, "pair") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(tag, 2) {
			if alEqual(k, "str") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(tag, 3) {
			if alEqual(k, "sym") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(tag, 4) {
			if alEqual(k, "fn") {
				return 1
			} else {
				return 0
			}
		} else {
			return nil
		}
	}
}

// Statically fold `numberp` on atomic operands to `1` or `0` when the operand's runtime kind is known.
func xaStaticNumpFold(arg any, ctx any, mod any) any {
	if (xaAtomP(arg) == nil) {
		return nil
	} else {
		k := xaStaticTypeKind(xaExprType(arg, ctx, mod), mod)
		if (k == nil) {
			return nil
		} else if alEqual(k, "num") {
			return 1
		} else {
			return 0
		}
	}
}

// Statically fold tag-5 heap subtag predicates (`vecp`, `mapp`, `f64p`, typed-vec predicates, etc.) on atomic operands.
func xaStaticTag5pFold(sub any, arg any, ctx any, mod any) any {
	if (xaAtomP(arg) == nil) {
		return nil
	} else {
		k := xaStaticTypeKind(xaExprType(arg, ctx, mod), mod)
		if (k == nil) {
			return nil
		} else if alEqual(sub, 104) {
			if (alEqual(k, "vec") || alEqual(k, "raw-f64-struct") || alEqual(k, "raw-i64-struct")) {
				return 1
			} else {
				return 0
			}
		} else if alEqual(sub, 168) {
			if alEqual(k, "map") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(sub, 200) {
			if alEqual(k, "slice") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(sub, 216) {
			if alEqual(k, "f64") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(sub, 72) {
			if alEqual(k, "pid") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(sub, 136) {
			if alEqual(k, "i64-vec") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(sub, 88) {
			if alEqual(k, "f32-vec") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(sub, 184) {
			if alEqual(k, "i32-vec") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(sub, 248) {
			if alEqual(k, "u8-vec") {
				return 1
			} else {
				return 0
			}
		} else if alEqual(sub, 56) {
			if alEqual(k, "f64-vec") {
				return 1
			} else {
				return 0
			}
		} else {
			return nil
		}
	}
}

// Materialize a statically folded boolean constant (`rt_val_t` or `nil`) into rax and apply tail handling.
func xaCgEmitStaticBool(isone any, intail any, ctx any, mod any) any {
	m1 := func() any { if alEqual(isone, 1) { return xaEmit(mod, movRrip(0, "rt_val_t")) }; return xaEmit(mod, movRi(0, 7)) }()
	return alCons(ctx, xaFinishTail(intail, ctx, m1))
}

// Emit inline 3-bit low-tag predicate check (`pairp`/`stringp`/`symbolp`/`functionp`) with static folding.
func xaCgInlineTagp(tag any, arg any, intail any, ctx any, mod any) any {
	fold := xaStaticTagpFold(tag, arg, ctx, mod)
	if ((fold == nil) == nil) {
		return xaCgEmitStaticBool(fold, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(r1), leaRm(1, 0, (0 - tag))),
			testRi(1, 7),
			xaEmitBoolCmov("e"),
			xaFinishTail(intail, ctx1),
		))
	}
}

// Emit branchless inline `numberp` testing both fixnum (tag 0) and bignum (tag 6) via two `cmov` instructions.
func xaCgInlineNumpOn(arg any, intail any, ctx any, mod any) any {
	fold := xaStaticNumpFold(arg, ctx, mod)
	if ((fold == nil) == nil) {
		return xaCgEmitStaticBool(fold, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(r1), movRr(2, 0)),
			movRi(0, 7),
			movRrip(1, "rt_val_t"),
			testRi(2, 7),
			cmovcc("e", 0, 1),
			leaRm(2, 2, -6),
			testRi(2, 7),
			cmovcc("e", 0, 1),
			xaFinishTail(intail, ctx1),
		))
	}
}

// Emit a string low-tag (2) guard on rax jumping to `rt_bytes_notstr` unless statically known to be a string.
func xaCgStrTagChkRax(isstr any, mod any) any {
	if alTruthy(isstr) {
		return mod
	} else {
		return xaEmit(mod, leaRm(1, 0, -2), testRi(1, 7), jcc("ne", "rt_bytes_notstr"))
	}
}

// Emit a string low-tag (2) guard on rdi jumping to `rt_bytes_notstr` unless statically known to be a string.
func xaCgStrTagChkRdi(isstr any, mod any) any {
	if alTruthy(isstr) {
		return mod
	} else {
		return xaEmit(mod, leaRm(1, 7, -2), testRi(1, 7), jcc("ne", "rt_bytes_notstr"))
	}
}

// Compile 1-argument `(cat x)` / `(string-append x)` as a type-checked identity (zero-cost when already statically `str`).
func xaCgCat1(arg any, intail any, ctx any, mod any) any {
	if alEqual(xaExprType(arg, ctx, mod), "str") {
		return xaCgExpr(arg, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaCgStrTagChkRax(nil, alTail(r1))
		return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
	}
}

// Emit inline `string-length` loading the byte length at `[rax+6]` and tagging it, with cold fallback unless statically `str`.
func xaCgInlineStrlenOn(arg any, intail any, ctx any, mod any) any {
	isstr := alEqual(xaExprType(arg, ctx, mod), "str")
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(arg, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	if alTruthy(isstr) {
		return alCons(ctx1, xaEmit(xaEmit(alTail(r1), movRm(0, 0, 6)), shlRi(0, 3), xaFinishTail(intail, ctx1)))
	} else {
		lp1 := xaCmodLabel(".Ls", alTail(r1))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(lp2), leaRm(1, 0, -2)),
			testRi(1, 7),
			jcc("ne", lslow),
			movRm(0, 0, 6),
			shlRi(0, 3),
			label(ldone),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{1, 7, 0}),
			xaCmodEmitCold([]any{9, "rt_b_string_length"}),
			xaCmodEmitCold([]any{7, ldone}),
			xaFinishTail(intail, ctx1),
		))
	}
}

// Emit a string low-tag guard on rax jumping to a local slow label unless statically proven `str`.
func xaCgRaxStrChk(isstr any, lslow any, mod any) any {
	if alTruthy(isstr) {
		return mod
	} else {
		return xaEmit(mod, leaRm(1, 0, -2), testRi(1, 7), jcc("ne", lslow))
	}
}

// Emit inline `char-code` (fusing `(char-code (string-ref s i))` into `char-code-at` to avoid allocating a 1-char string).
func xaCgInlineCharcodeOn(arg any, intail any, ctx any, mod any) any {
	if (pairp(arg) &&
		symbolp(alHead(arg)) &&
		alEqual(alStr(alHead(arg)), "string-ref") &&
		alEqual(xaListLen(alTail(arg)), 2) &&
		alTruthy(xaUnshadowedBuiltinP("string-ref", ctx, mod))) {
		return xaCgInlineCcaOver([]any{nth(1, arg), nth(2, arg)}, intail, ctx, mod)
	} else {
		isstr := alEqual(xaExprType(arg, ctx, mod), "str")
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		lp1 := xaCmodLabel(".Ls", alTail(r1))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		__th_1 := lp2
		__th_2 := alTail(__th_1)
		__th_3 := xaCgRaxStrChk(isstr, lslow, __th_2)
		__th_4 := xaCmodEmit([]any{2, 1, 0, 6}, __th_3)
		__th_5 := xaCmodEmit([]any{10, 1, 0}, __th_4)
		__th_6 := xaCmodEmit([]any{5, "le", lslow}, __th_5)
		__th_7 := xaCmodEmit([]any{38, 0, 0, 14}, __th_6)
		__th_8 := xaCmodEmit([]any{34, 0, 3}, __th_7)
		__th_9 := xaCmodEmit([]any{0, ldone}, __th_8)
		__th_10 := xaCmodEmitCold([]any{0, lslow}, __th_9)
		__th_11 := xaCmodEmitCold([]any{1, 7, 0}, __th_10)
		__th_12 := xaCmodEmitCold([]any{9, "rt_b_char_code"}, __th_11)
		__th_13 := xaCmodEmitCold([]any{7, ldone}, __th_12)
		__th_14 := xaFinishTail(intail, ctx1, __th_13)
		return alCons(ctx1, __th_14)
	}
}

// Emit inline `string-ref` indexing directly into the preallocated 256-entry single-byte string table in `xa_bss_base`.
func xaCgInlineSrefOver(args any, intail any, ctx any, mod any) any {
	sexpr := alHead(args)
	iexpr := nth(1, args)
	isstr := alEqual(xaExprType(sexpr, ctx, mod), "str")
	isidx := xaExprFixnumP(iexpr, ctx, mod)
	pr := xaCgPairArgs(sexpr, iexpr, ctx, mod)
	ctx1 := alHead(pr)
	lp1 := xaCmodLabel(".Ls", alTail(pr))
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Ld", alTail(lp1))
	ldone := alHead(lp2)
	__th_1 := lp2
	__th_2 := alTail(__th_1)
	__th_3 := xaCgCcaStrChk(isstr, lslow, __th_2)
	__th_4 := xaCgCcaIdxChk(isidx, lslow, __th_3)
	__th_5 := xaCmodEmit([]any{1, 1, 6}, __th_4)
	__th_6 := xaCmodEmit([]any{36, 1, 3}, __th_5)
	__th_7 := xaCmodEmit([]any{2, 2, 7, 6}, __th_6)
	__th_8 := xaCmodEmit([]any{22, 1, 2}, __th_7)
	__th_9 := xaCmodEmit([]any{5, "ae", lslow}, __th_8)
	__th_10 := xaCmodEmit([]any{14, 2, 7, 14}, __th_9)
	__th_11 := xaCmodEmit([]any{40, 1, 2, 1}, __th_10)
	__th_12 := xaCmodEmit([]any{15, 2, "xa_bss_base"}, __th_11)
	__th_13 := xaCmodEmit([]any{11, 2, 33280}, __th_12)
	__th_14 := xaCmodEmit([]any{44, 0, 2, 1}, __th_13)
	__th_15 := xaCmodEmit([]any{0, ldone}, __th_14)
	__th_16 := xaCmodEmitCold([]any{0, lslow}, __th_15)
	__th_17 := xaCmodEmitCold([]any{9, "rt_b_string_ref"}, __th_16)
	__th_18 := xaCmodEmitCold([]any{7, ldone}, __th_17)
	__th_19 := xaFinishTail(intail, ctx1, __th_18)
	return alCons(ctx1, __th_19)
}

// Match an unshadowed `(cons a b)` with atomic operands eligible for `-O2` batched 2-cons nursery allocation.
func xaO2ConsCallP(expr any, ctx any, mod any) any {
	if (pairp(expr) &&
		symbolp(alHead(expr)) &&
		alEqual(alStr(alHead(expr)), "cons") &&
		alEqual(xaListLen(alTail(expr)), 2) &&
		alTruthy(xaUnshadowedBuiltinP("cons", ctx, mod))) {
		return alAnd(xaAtomInP(nth(1, expr), ctx), func() any { return xaAtomInP(nth(2, expr), ctx) })
	} else {
		return nil
	}
}

// Emit a single 48-byte nursery bump allocation for nested `(cons (cons a b) c)` or `(cons a (cons b c))` at `-O2`.
func xaCgCons2Batch(outerfirst any, a any, b any, c any, intail any, ctx any, mod any) any {
	lp1 := xaCmodLabel(".Ls", mod)
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Lg", alTail(lp1))
	lgo := alHead(lp2)
	m1 := xaEmit(alTail(lp2), movRr(10, 12))
	m2 := xaEmit(m1, leaRm(0, 12, 48))
	m3 := xaEmit(m2, cmpRr(0, 13))
	m4 := xaEmit(m3, jcc("a", lslow))
	m5 := xaEmit(m4, movRr(12, 0))
	m6 := xaEmit(m5, label(lgo))
	m7 := xaCmodEmitCold([]any{0, lslow}, m6)
	m8 := xaCmodEmitCold([]any{4, 7, 48}, m7)
	m9 := xaCmodEmitCold([]any{9, "rt_alloc"}, m8)
	m10 := xaCmodEmitCold([]any{1, 10, 0}, m9)
	m11 := xaCmodEmitCold([]any{7, lgo}, m10)
	m12 := xaEmit(m11, movRi(1, 6152))
	m13 := xaEmit(m12, movMr(10, 0, 1))
	if alTruthy(outerfirst) {
		return alCons(ctx, xaEmit(
			m13,
			xaEmitAtomInto(a, 0, ctx),
			movMr(10, 8, 0),
			leaRm(0, 10, 25),
			movMr(10, 16, 0),
			movMr(10, 24, 1),
			xaEmitAtomInto(b, 0, ctx),
			movMr(10, 32, 0),
			xaEmitAtomInto(c, 0, ctx),
			movMr(10, 40, 0),
			leaRm(0, 10, 1),
			xaFinishTail(intail, ctx),
		))
	} else {
		return alCons(ctx, xaEmit(
			m13,
			xaEmitAtomInto(a, 0, ctx),
			movMr(10, 8, 0),
			xaEmitAtomInto(b, 0, ctx),
			movMr(10, 16, 0),
			movMr(10, 24, 1),
			leaRm(0, 10, 1),
			movMr(10, 32, 0),
			xaEmitAtomInto(c, 0, ctx),
			movMr(10, 40, 0),
			leaRm(0, 10, 25),
			xaFinishTail(intail, ctx),
		))
	}
}

// Emit inline 24-byte nursery bump allocation for `(cons a b)` (or 48-byte `-O2` pair batching) with cold `rt_cons_slow` fallback.
func xaCgInlineConsOver(args any, intail any, ctx any, mod any) any {
	e0 := alHead(args)
	e1 := nth(1, args)
	if (alTruthy(xaCmodO2P(mod)) &&
		alTruthy(xaO2ConsCallP(e0, ctx, mod)) &&
		alTruthy(xaAtomInP(e1, ctx))) {
		return xaCgCons2Batch(nil, nth(1, e0), nth(2, e0), e1, intail, ctx, mod)
	} else if (alTruthy(xaCmodO2P(mod)) &&
		alTruthy(xaAtomInP(e0, ctx)) &&
		alTruthy(xaO2ConsCallP(e1, ctx, mod))) {
		return xaCgCons2Batch(true, e0, nth(1, e1), nth(2, e1), intail, ctx, mod)
	} else {
		pr := xaCgPairArgs(e0, e1, ctx, mod)
		ctx3 := alHead(pr)
		lp1 := xaCmodLabel(".Ls", alTail(pr))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		return alCons(ctx3, xaEmit(
			xaEmit(alTail(lp2), movRr(0, 12)),
			addRi(0, 24),
			cmpRr(0, 13),
			jcc("a", lslow),
			movRi(1, 6152),
			movMr(12, 0, 1),
			movMr(12, 8, 7),
			movMr(12, 16, 6),
			leaRm(0, 12, 1),
			addRi(12, 24),
			label(ldone),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{9, "rt_cons_slow"}),
			xaCmodEmitCold([]any{7, ldone}),
			xaFinishTail(intail, ctx3),
		))
	}
}

// Check that every expression in a list is syntactically atomic (`xa-atom-p`).
func xaAllAtomsP(xs any) any {
	if (xs == nil) {
		return true
	} else if (xaAtomP(alHead(xs)) == nil) {
		return nil
	} else {
		return xaAllAtomsP(alTail(xs))
	}
}

// Fill pre-allocated contiguous 24-byte cons cells for an atomic `(list ...)` batch, linking each cell's `cdr` to the next.
func xaCgBatchListFill(args any, off any, ctx any, mod any) any {
	if (args == nil) {
		return mod
	} else {
		a0 := alHead(args)
		rem := alTail(args)
		m1 := xaEmit(mod, movMr(10, off, 1))
		m2 := xaEmitAtomInto(a0, 0, ctx, m1)
		m3 := xaEmit(m2, movMr(10, (off + 8), 0))
		if (rem == nil) {
			return xaCgBatchListLastAt(off, m3)
		} else {
			nextoff := (off + 25)
			return xaEmit(
				m3,
				leaRm(0, 10, nextoff),
				movMr(10, (off + 16), 0),
				xaCgBatchListFill(rem, (off + 24), ctx),
			)
		}
	}
}

// Terminate the final cons cell of a batched `(list ...)` allocation by storing `nil` (7) in its `cdr` slot.
func xaCgBatchListLastAt(off any, mod any) any {
	m1 := xaEmit(mod, movRi(0, 7))
	return xaEmit(m1, movMr(10, (off + 16), 0))
}

// Allocate and initialize an atomic `(list ...)` of up to 6 elements with a single nursery bump check.
func xaCgInlineListBatch(args any, argc any, intail any, ctx any, mod any) any {
	totb := (argc * 24)
	lp1 := xaCmodLabel(".Ls", mod)
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Lg", alTail(lp1))
	lgo := alHead(lp2)
	return alCons(ctx, xaEmit(
		xaEmit(alTail(lp2), movRr(10, 12)),
		leaRm(0, 12, totb),
		cmpRr(0, 13),
		jcc("a", lslow),
		movRr(12, 0),
		label(lgo),
		xaCmodEmitCold([]any{0, lslow}),
		xaCmodEmitCold([]any{4, 7, totb}),
		xaCmodEmitCold([]any{9, "rt_alloc"}),
		xaCmodEmitCold([]any{1, 10, 0}),
		xaCmodEmitCold([]any{7, lgo}),
		movRi(1, 6152),
		xaCgBatchListFill(args, 0, ctx),
		leaRm(0, 10, 1),
		xaFinishTail(intail, ctx),
	))
}

// Compile `(list ...)` via `nil`, single `cons`, batched 2-6 atomic conses, or spilled reverse `rt_b_cons` loop.
func xaCgInlineList(args any, intail any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0, 7))))
	} else {
		argc := xaListLen(args)
		if alEqual(argc, 1) {
			return xaCgInlineConsOver([]any{alHead(args), nil}, intail, ctx, mod)
		} else if ((argc <= 6) && alTruthy(xaAllAtomsInP(args, ctx))) {
			return xaCgInlineListBatch(args, argc, intail, ctx, mod)
		} else {
			saved := xaFnctxXfcslot(ctx)
			sp := xaCtxAllocSlots(argc, ctx)
			base := alHead(sp)
			ctx1 := alTail(sp)
			ev := xaCgEvalArgsToSlots(args, base, ctx1, mod)
			ctx2 := xaCtxRestoreCar(saved, ev)
			__th_1 := xaEmit(alTail(ev), movRi(0, 7))
			__th_2 := xaCgListConsLoopFrom(base, (argc - 1), __th_1)
			__th_3 := xaFinishTail(intail, ctx2, __th_2)
			return alCons(ctx2, __th_3)
		}
	}
}

// Build a list right-to-left from spilled element slots via repeated `rt_b_cons` calls.
func xaCgListConsLoopFrom(base any, idx any, mod any) any {
	if (idx < 0) {
		return mod
	} else {
		sl := (base + idx)
		return xaEmit(
			mod,
			movRr(6, 0),
			movRm(7, 5, xaSlotOff(sl)),
			call("rt_b_cons"),
			xaCgListConsLoopFrom(base, (idx - 1)),
		)
	}
}

// Emit an inline nursery bump allocation and header/length initialization for a boxed vector (tag-5 subtag 104).
func xaCgVecAllocBump(totb any, argc any, mod any) any {
	hdr := ((totb * 256) + 104)
	lp1 := xaCmodLabel(".Ls", mod)
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Lg", alTail(lp1))
	lgo := alHead(lp2)
	return xaEmit(
		xaEmit(alTail(lp2), movRr(10, 12)),
		leaRm(0, 12, totb),
		cmpRr(0, 13),
		jcc("a", lslow),
		movRr(12, 0),
		label(lgo),
		xaCmodEmitCold([]any{0, lslow}),
		xaCmodEmitCold([]any{4, 7, totb}),
		xaCmodEmitCold([]any{9, "rt_alloc"}),
		xaCmodEmitCold([]any{1, 10, 0}),
		xaCmodEmitCold([]any{7, lgo}),
		movRi(1, hdr),
		movMr(10, 0, 1),
		movRi(1, argc),
		movMr(10, 8, 1),
	)
}

// Populate a freshly bump-allocated vector directly from atomic element expressions.
func xaCgVecFillAtoms(args any, off any, ctx any, mod any) any {
	if (args == nil) {
		return mod
	} else {
		return xaEmit(
			mod,
			xaEmitAtomInto(alHead(args), 0, ctx),
			movMr(10, off, 0),
			xaCgVecFillAtoms(alTail(args), (off + 8), ctx),
		)
	}
}

// Populate a freshly bump-allocated vector from previously spilled element stack slots.
func xaCgVecFillSlots(base any, idx any, argc any, off any, mod any) any {
	if (idx >= argc) {
		return mod
	} else {
		return xaEmit(
			mod,
			movRm(0, 5, xaSlotOff((base + idx))),
			movMr(10, off, 0),
			xaCgVecFillSlots(base, (idx + 1), argc, (off + 8)),
		)
	}
}

// Compile `(vec ...)` inline with a single nursery bump allocation for up to 12 elements.
func xaCgInlineVec(args any, argc any, intail any, ctx any, mod any) any {
	totb := (16 + (argc * 8))
	if (alEqual(argc, 0) || alTruthy(xaAllAtomsInP(args, ctx))) {
		return alCons(ctx, xaEmit(
			mod,
			xaCgVecAllocBump(totb, argc),
			xaCgVecFillAtoms(args, 16, ctx),
			leaRm(0, 10, 5),
			xaFinishTail(intail, ctx),
		))
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlots(argc, ctx)
		base := alHead(sp)
		ctx1 := alTail(sp)
		ev := xaCgEvalArgsToSlots(args, base, ctx1, mod)
		ctx2 := alHead(ev)
		m1 := xaCgVecAllocBump(totb, argc, alTail(ev))
		m2 := xaCgVecFillSlots(base, 0, argc, 16, m1)
		ctx3 := xaCtxRestoreSlot(saved, ctx2)
		m3 := xaEmit(m2, leaRm(0, 10, 5))
		return alCons(ctx3, xaFinishTail(intail, ctx3, m3))
	}
}

// Check whether all field expressions of a raw `f64` struct constructor can be evaluated unboxed into `xmm0..k-1`.
func xaRawF64AllUnboxableP(es any, idx any, ctx any, mod any) any {
	if (es == nil) {
		return true
	} else if alTruthy(xaF64UnboxableP(alHead(es), ctx, mod, idx)) {
		return xaRawF64AllUnboxableP(alTail(es), (idx + 1), ctx, mod)
	} else {
		return nil
	}
}

// Evaluate raw `f64` struct field expressions sequentially into `xmm0..k-1` before allocating the struct.
func xaCgRawF64EvalXmm(es any, idx any, ctx any, mod any) any {
	if (es == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64Unboxed(alHead(es), idx, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return xaCgRawF64EvalXmm(alTail(es), (idx + 1), ctx1, alTail(r1))
	}
}

// Emit an inline nursery bump allocation for a raw unboxed struct (`sub` 120 for f64, 152 for i64) and store its tag symbol.
func xaCgRawStructAlloc(sub any, totb any, tagQ any, mod any) any {
	hdr := ((totb * 256) + sub)
	lp1 := xaCmodLabel(".Ls", mod)
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Lg", alTail(lp1))
	lgo := alHead(lp2)
	m1 := xaEmit(alTail(lp2), movRr(10, 12))
	m2 := xaEmit(m1, leaRm(0, 12, totb))
	m3 := xaEmit(m2, cmpRr(0, 13))
	m4 := xaEmit(m3, jcc("a", lslow))
	m5 := xaEmit(m4, movRr(12, 0))
	m6 := xaEmit(m5, label(lgo))
	m7 := xaCmodEmitCold([]any{0, lslow}, m6)
	m8 := xaCmodEmitCold([]any{4, 7, totb}, m7)
	m9 := xaCmodEmitCold([]any{9, "rt_alloc"}, m8)
	m10 := xaCmodEmitCold([]any{1, 10, 0}, m9)
	m11 := xaCmodEmitCold([]any{7, lgo}, m10)
	m12 := xaEmit(m11, movRi(0, hdr))
	m13 := xaEmit(m12, movMr(10, 0, 0))
	qv := func() any { if (pairp(tagQ) && symbolp(alHead(tagQ)) && alEqual(alStr(alHead(tagQ)), "quote")) { return nth(1, tagQ) }; return tagQ }()
	m14 := xaCgQuoteInto(qv, 0, m13)
	return xaEmit(m14, movMr(10, 8, 0))
}

// Convenience wrapper allocating a raw all-`f64` struct header (subtag 120) with its struct tag symbol.
func xaCgRawF64StructAlloc(totb any, tagQ any, mod any) any {
	return xaCgRawStructAlloc(120, totb, tagQ, mod)
}

// Store unboxed `xmm0..k-1` values directly into raw `f64` struct payload offsets `[r10+16+8*i]`.
func xaCgRawF64StoreXmm(idx any, k any, mod any) any {
	if (idx >= k) {
		return mod
	} else {
		m1 := xaEmit(mod, movsdMx(10, (16 + (idx * 8)), idx))
		return xaCgRawF64StoreXmm((idx + 1), k, m1)
	}
}

// Type-check and unbox spilled `f64` arguments into raw `f64` struct payload slots when expressions could not stay in XMM.
func xaCgRawF64StoreSlots(base any, idx any, k any, mod any) any {
	if (idx >= k) {
		return mod
	} else {
		return xaEmit(
			mod,
			movRm(0, 5, xaSlotOff((base + idx))),
			leaRm(1, 0, -5),
			testRi(1, 7),
			jcc("ne", "rt_err_type"),
			movRm(1, 0, -5),
			andRi(1, 248),
			cmpRi(1, 216),
			jcc("ne", "rt_err_type"),
			movRm(0, 0, 3),
			movMr(10, (16 + (idx * 8)), 0),
			xaCgRawF64StoreSlots(base, (idx + 1), k),
		)
	}
}

// Compile internal `__xa_raw_f64_struct` constructor using direct XMM field evaluation when possible, else spill+unbox.
func xaCgRawF64Struct(args any, intail any, ctx any, mod any) any {
	tagQ := alHead(args)
	fexprs := alTail(args)
	k := xaListLen(fexprs)
	totb := (16 + (k * 8))
	if ((k >= 1) && (k <= 6) && alTruthy(xaRawF64AllUnboxableP(fexprs, 0, ctx, mod))) {
		ev := xaCgRawF64EvalXmm(fexprs, 0, ctx, mod)
		ctx1 := alHead(ev)
		__th_1 := ev
		__th_2 := alTail(__th_1)
		__th_3 := xaCgRawF64StructAlloc(totb, tagQ, __th_2)
		__th_4 := xaCgRawF64StoreXmm(0, k, __th_3)
		__th_5 := xaCmodEmit([]any{14, 0, 10, 5}, __th_4)
		__th_6 := xaFinishTail(intail, ctx1, __th_5)
		return alCons(ctx1, __th_6)
	} else if alEqual(k, 0) {
		return alCons(ctx, xaEmit(mod, xaCgRawF64StructAlloc(16, tagQ), leaRm(0, 10, 5), xaFinishTail(intail, ctx)))
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlots(k, ctx)
		base := alHead(sp)
		ctx1 := alTail(sp)
		ev := xaCgEvalArgsToSlots(fexprs, base, ctx1, mod)
		ctx2 := xaCtxRestoreCar(saved, ev)
		__th_1 := ev
		__th_2 := alTail(__th_1)
		__th_3 := xaCgRawF64StructAlloc(totb, tagQ, __th_2)
		__th_4 := xaCgRawF64StoreSlots(base, 0, k, __th_3)
		__th_5 := xaCmodEmit([]any{14, 0, 10, 5}, __th_4)
		__th_6 := xaFinishTail(intail, ctx2, __th_5)
		return alCons(ctx2, __th_6)
	}
}

// Emit a tag-5 + raw-struct subtag and minimum byte-size guard on rax, branching to `lslow` on mismatch.
func xaCgEmitRawVecChk(sub any, reqb any, lslow any, mod any) any {
	return xaEmit(
		mod,
		leaRm(1, 0, -5),
		testRi(1, 7),
		jcc("ne", lslow),
		movRm(1, 0, -5),
		movRr(2, 1),
		andRi(1, 248),
		cmpRi(1, sub),
		jcc("ne", lslow),
		shrRi(2, 8),
		cmpRi(2, reqb),
		jcc("b", lslow),
	)
}

// Emit the cold-path `rt_b_vec_ref` fallback for a raw struct field access when the runtime tag/size check fails.
func xaCgEmitRawVecrefCold(idx any, lslow any, ldone any, mod any) any {
	__th_1 := mod
	__th_2 := xaCmodEmitCold([]any{0, lslow}, __th_1)
	__th_3 := xaCmodEmitCold([]any{1, 7, 0}, __th_2)
	__th_4 := xaCmodEmitCold([]any{4, 6, (idx * 8)}, __th_3)
	__th_5 := xaCmodEmitCold([]any{9, "rt_b_vec_ref"}, __th_4)
	return xaCmodEmitCold([]any{7, ldone}, __th_5)
}

// Emit a guarded raw struct field read (tag symbol at idx 0, or unboxed f64/i64 payload boxed on return) with cold fallback.
func xaCgRawCheckedRef(sub any, idx any, intail any, ctx1 any, mod any) any {
	lp1 := xaCmodLabel(".Ls", mod)
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Ld", alTail(lp1))
	ldone := alHead(lp2)
	reqb := func() any { if alEqual(idx, 0) { return 16 }; return (16 + (idx * 8)) }()
	mc := xaCgEmitRawVecChk(sub, reqb, lslow, alTail(lp2))
	if alEqual(idx, 0) {
		return alCons(ctx1, xaEmit(
			mc,
			movRm(0, 0, 3),
			label(ldone),
			xaCgEmitRawVecrefCold(0, lslow, ldone),
			xaFinishTail(intail, ctx1),
		))
	} else {
		off := (11 + ((idx - 1) * 8))
		if alEqual(sub, 120) {
			return alCons(ctx1, xaEmit(
				mc,
				movsdXm(0, 0, off),
				xaCgF64BoxXmm0,
				label(ldone),
				xaCgEmitRawVecrefCold(idx, lslow, ldone),
				xaFinishTail(intail, ctx1),
			))
		} else {
			return alCons(ctx1, xaEmit(
				mc,
				movRm(0, 0, off),
				xaCgRawI64BoxRax(ldone),
				xaCgEmitRawVecrefCold(idx, lslow, ldone),
				xaFinishTail(intail, ctx1),
			))
		}
	}
}

// Compile internal `__xa_raw_f64_ref`, eliding header checks on entry-verified parameters and guarding dynamic values.
func xaCgRawF64Ref(args any, intail any, ctx any, mod any) any {
	s := alHead(args)
	ci := nth(1, args)
	if ((numberp(ci) == nil) || (ci < 1) || (ci > 6)) {
		return xaCgFixed2("rt_b_vec_ref", args, intail, ctx, mod)
	} else {
		vloc := xaVerifiedRawStructParamP(s, 120, ci, ctx, mod)
		if ((vloc == nil) == nil) {
			return xaCgRawVerifiedRef(vloc, 120, ci, intail, ctx, mod)
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(s, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			return xaCgRawCheckedRef(120, ci, intail, ctx1, alTail(r1))
		}
	}
}

// Unbox rax into a raw 64-bit integer field via inline fixnum shift or checked bignum conversion.
func xaCgRawI64UnboxRax(isfix any, off any, mod any) any {
	if alTruthy(isfix) {
		m1 := xaEmit(mod, sarRi(0, 3))
		return xaEmit(m1, movMr(10, off, 0))
	} else {
		lp1 := xaCmodLabel(".Li64u", mod)
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Li64s", alTail(lp1))
		lstore := alHead(lp2)
		return xaEmit(
			xaEmit(alTail(lp2), testRi(0, 7)),
			jcc("ne", lslow),
			sarRi(0, 3),
			label(lstore),
			movMr(10, off, 0),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{1, 7, 0}),
			xaCmodEmitCold([]any{18, 10}),
			xaCmodEmitCold([]any{18, 10}),
			xaCmodEmitCold([]any{9, "rt_val_to_raw_i64"}),
			xaCmodEmitCold([]any{19, 10}),
			xaCmodEmitCold([]any{19, 10}),
			xaCmodEmitCold([]any{7, lstore}),
		)
	}
}

// Unbox and store atomic field expressions directly into a freshly allocated raw `i64` struct.
func xaCgRawI64StoreAtoms(fexprs any, idx any, ctx any, mod any) any {
	if (fexprs == nil) {
		return mod
	} else {
		fk := alHead(fexprs)
		off := (16 + (idx * 8))
		m1 := func() any {
			if (numberp(fk) && alTruthy(xaFixnumFits(fk))) {
				ma := xaEmit(mod, movRi(0, fk))
				return xaEmit(ma, movMr(10, off, 0))
			} else {
				ma := xaEmitAtomInto(fk, 0, ctx, mod)
				return xaCgRawI64UnboxRax(nil, off, ma)
			}
		}()
		return xaCgRawI64StoreAtoms(alTail(fexprs), (idx + 1), ctx, m1)
	}
}

// Unbox and store spilled field slots into a freshly allocated raw `i64` struct.
func xaCgRawI64StoreSlots(fexprs any, base any, idx any, ctx any, mod any) any {
	if (fexprs == nil) {
		return mod
	} else {
		return xaEmit(
			mod,
			movRm(0, 5, xaSlotOff((base + idx))),
			xaCgRawI64UnboxRax(nil, (16 + (idx * 8))),
			xaCgRawI64StoreSlots(alTail(fexprs), base, (idx + 1), ctx),
		)
	}
}

// Compile internal `__xa_raw_i64_struct` constructor (subtag 152) with fast paths for empty and all-atomic field lists.
func xaCgRawI64Struct(args any, intail any, ctx any, mod any) any {
	tagQ := alHead(args)
	fexprs := alTail(args)
	k := xaListLen(fexprs)
	totb := (16 + (k * 8))
	if alEqual(k, 0) {
		return alCons(ctx, xaEmit(mod, xaCgRawStructAlloc(152, 16, tagQ), leaRm(0, 10, 5), xaFinishTail(intail, ctx)))
	} else if alTruthy(xaAllAtomsInP(fexprs, ctx)) {
		return alCons(ctx, xaEmit(
			mod,
			xaCgRawStructAlloc(152, totb, tagQ),
			xaCgRawI64StoreAtoms(fexprs, 0, ctx),
			leaRm(0, 10, 5),
			xaFinishTail(intail, ctx),
		))
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlots(k, ctx)
		base := alHead(sp)
		ctx1 := alTail(sp)
		ev := xaCgEvalArgsToSlots(fexprs, base, ctx1, mod)
		ctx2 := xaCtxRestoreCar(saved, ev)
		__th_1 := ev
		__th_2 := alTail(__th_1)
		__th_3 := xaCgRawStructAlloc(152, totb, tagQ, __th_2)
		__th_4 := xaCgRawI64StoreSlots(fexprs, base, 0, ctx2, __th_3)
		__th_5 := xaCmodEmit([]any{14, 0, 10, 5}, __th_4)
		__th_6 := xaFinishTail(intail, ctx2, __th_5)
		return alCons(ctx2, __th_6)
	}
}

// Tag a raw 64-bit signed integer in rax as a fixnum (`imul rax, 8`) with cold `rt_i64_to_val` fallback on overflow.
func xaCgRawI64BoxRax(ldone any, mod any) any {
	lp1 := xaCmodLabel(".Li64b", mod)
	lcold := alHead(lp1)
	return xaEmit(
		xaEmit(alTail(lp1), movRr(7, 0)),
		imulRri(0, 0, 8),
		jcc("o", lcold),
		label(ldone),
		xaCmodEmitCold([]any{0, lcold}),
		xaCmodEmitCold([]any{9, "rt_i64_to_val"}),
		xaCmodEmitCold([]any{7, ldone}),
	)
}

// Compile internal `__xa_raw_i64_ref`, eliding header checks on entry-verified parameters and guarding dynamic values.
func xaCgRawI64Ref(args any, intail any, ctx any, mod any) any {
	s := alHead(args)
	ci := nth(1, args)
	if ((numberp(ci) == nil) || (ci < 1) || (ci > 6)) {
		return xaCgFixed2("rt_b_vec_ref", args, intail, ctx, mod)
	} else {
		vloc := xaVerifiedRawStructParamP(s, 152, ci, ctx, mod)
		if ((vloc == nil) == nil) {
			return xaCgRawVerifiedRef(vloc, 152, ci, intail, ctx, mod)
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(s, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			return xaCgRawCheckedRef(152, ci, intail, ctx1, alTail(r1))
		}
	}
}

// Compile internal `__xa_plain_vec_p`, matching tag-5 boxed vector subtag 104 only (excluding raw structs 120/152).
func xaCgPlainVecP(args any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(alHead(args), nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	lp := xaCmodLabel(".Lpv", alTail(r1))
	ldone := alHead(lp)
	return alCons(ctx1, xaEmit(
		alTail(lp),
		movRr(2, 0),
		movRi(0, 7),
		leaRm(1, 2, -5),
		testRi(1, 7),
		jcc("ne", ldone),
		movRm(1, 2, -5),
		andRi(1, 248),
		cmpRi(1, 104),
		movRrip(1, "rt_val_t"),
		cmovcc("e", 0, 1),
		label(ldone),
		xaFinishTail(intail, ctx1),
	))
}

// Compile internal `__xa_raw_{f64,i64}_struct_p`, matching tag-5 subtag (`120`/`152`), byte size (`16 + nf*8`),
// and slot-0 interned struct tag symbol using only `rax`/`rcx`/`rdx`.
func xaCgRawStructP(sub any, args any, intail any, ctx any, mod any) any {
	nf := nth(1, args)
	totb := (16 + (nf * 8))
	tagQ := nth(2, args)
	qv := func() any { if (pairp(tagQ) && symbolp(alHead(tagQ)) && alEqual(alStr(alHead(tagQ)), "quote")) { return nth(1, tagQ) }; return tagQ }()
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(alHead(args), nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	lp := xaCmodLabel(".Lrp", alTail(r1))
	ldone := alHead(lp)
	m1 := xaEmit(
		alTail(lp),
		movRr(2, 0),
		movRi(0, 7),
		leaRm(1, 2, -5),
		testRi(1, 7),
		jcc("ne", ldone),
		movRm(1, 2, -5),
		andRi(1, 248),
		cmpRi(1, sub),
		jcc("ne", ldone),
		movRm(1, 2, -5),
		shrRi(1, 8),
		cmpRi(1, totb),
		jcc("ne", ldone),
		movRm(1, 2, 3),
	)
	m2 := xaCgSymLitInto(alStr(qv), 2, m1)
	return alCons(ctx1, xaEmit(
		m2,
		cmpRr(1, 2),
		movRrip(1, "rt_val_t"),
		cmovcc("e", 0, 1),
		label(ldone),
		xaFinishTail(intail, ctx1),
	))
}

// Compile `(eq a b)` inline via immediate, register-direct, or single-load compare + `cmovcc` boolean materialization.
func xaCgInlineEqOver(args any, intail any, ctx any, mod any) any {
	e1 := alHead(args)
	e2 := nth(1, args)
	imm2 := xaSmallEqImm(e2, ctx)
	if ((imm2 == nil) == nil) {
		return xaCgInlineEqImm(e1, alTail(imm2), intail, ctx, mod)
	} else {
		imm1 := xaSmallEqImm(e1, ctx)
		if ((imm1 == nil) == nil) {
			return xaCgInlineEqImm(e2, alTail(imm1), intail, ctx, mod)
		} else {
			r1 := xaCgRegAtom(e1, ctx)
			r2 := xaCgRegAtom(e2, ctx)
			if ((!(r1 == nil)) && (!(r2 == nil))) {
				return alCons(ctx, xaFinishTail(intail, ctx, xaEmitBoolCmov("e", xaEmit(mod, cmpRr(r1, r2)))))
			} else if (!(r2 == nil)) {
				saved := xaFnctxXfcslot(ctx)
				res1 := xaCgExpr(e1, nil, ctx, mod)
				ctx1 := xaCtxRestoreCar(saved, res1)
				return alCons(ctx1, xaFinishTail(intail, ctx1, xaEmitBoolCmov("e", xaEmit(alTail(res1), cmpRr(0, r2)))))
			} else if ((!(r1 == nil)) && alTruthy(xaCgCalleeSavedP(r1))) {
				saved := xaFnctxXfcslot(ctx)
				res2 := xaCgExpr(e2, nil, ctx, mod)
				ctx1 := xaCtxRestoreCar(saved, res2)
				return alCons(ctx1, xaFinishTail(intail, ctx1, xaEmitBoolCmov("e", xaEmit(alTail(res2), cmpRr(0, r1)))))
			} else if alTruthy(xaAtomInP(e2, ctx)) {
				saved := xaFnctxXfcslot(ctx)
				res1 := xaCgExpr(e1, nil, ctx, mod)
				ctx1 := xaCtxRestoreCar(saved, res1)
				m1 := xaEmitAtomInto(e2, 1, ctx1, alTail(res1))
				return alCons(ctx1, xaFinishTail(intail, ctx1, xaEmitBoolCmov("e", xaEmit(m1, cmpRr(0, 1)))))
			} else {
				pr := xaCgPairArgs(e1, e2, ctx, mod)
				m3 := xaEmit(alTail(pr), cmpRr(7, 6))
				m4 := xaEmitBoolCmov("e", m3)
				return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m4))
			}
		}
	}
}

// Fast path for `(eq expr imm)` comparing rax against a 32-bit immediate and materializing `t`/`nil`.
func xaCgInlineEqImm(expr any, imm any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(expr, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	__th_1 := xaEmit(alTail(r1), cmpRi(0, imm))
	__th_2 := xaEmitBoolCmov("e", __th_1)
	__th_3 := xaFinishTail(intail, ctx1, __th_2)
	return alCons(ctx1, __th_3)
}

// Reduce `equal` against immediate or symbol literals to `eq`, using structural equality otherwise.
func xaCgInlineEqualOver(args any, intail any, ctx any, mod any) any {
	e1 := alHead(args)
	e2 := nth(1, args)
	if (alTruthy(xaEqOnlyLitP(e2, ctx)) || alTruthy(xaEqOnlyLitP(e1, ctx))) {
		return xaCgInlineEqOver(args, intail, ctx, mod)
	} else {
		pr := xaCgPairArgs(e1, e2, ctx, mod)
		ctx1 := alHead(pr)
		m1 := xaEmit(alTail(pr), call("rt_equal_bool"), cmpRi(0, 0))
		return alCons(ctx1, xaFinishTail(intail, ctx1, xaEmitBoolCmov("ne", m1)))
	}
}

// Compile generic numeric comparison (`<`, `>`, `<=`, `>=`, `=`) with inline fixnum fast path and cold `rt_cmp`/`rt_cmp_i` fallback.
func xaCgInlineCmp(cc any, args any, intail any, ctx any, mod any) any {
	e1 := alHead(args)
	e2 := nth(1, args)
	if alTruthy(xaSmallFixImmP(e2)) {
		return xaCgInlineCmpImm(cc, e1, e2, intail, ctx, mod)
	} else if (alTruthy(xaExprFixnumP(e1, ctx, mod)) && alTruthy(xaExprFixnumP(e2, ctx, mod))) {
		return xaCgInlineCmpFast(cc, e1, e2, intail, ctx, mod)
	} else {
		pr := xaCgPairArgs(e1, e2, ctx, mod)
		lp1 := xaCmodLabel(".Ls", alTail(pr))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		lp3 := xaCmodLabel(".Ln", alTail(lp2))
		lnan := alHead(lp3)
		m4 := xaEmit(alTail(lp3), movRr(0, 7))
		m5 := xaEmit(m4, orRr(0, 6))
		m6 := xaEmit(m5, testRi(0, 7))
		m7 := xaEmit(m6, jcc("ne", lslow))
		m8 := xaEmit(m7, cmpRr(7, 6))
		m9 := xaEmitBoolCmov(cc, m8)
		m10 := xaEmit(m9, label(ldone))
		m11 := xaCmodEmitCold([]any{0, lslow}, m10)
		m12 := xaCmodEmitCold([]any{9, xaCmpCallee(cc)}, m11)
		m12a := xaCmodEmitCold([]any{10, 0, 2}, m12)
		m12b := xaCmodEmitCold([]any{5, "e", lnan}, m12a)
		m13 := xaCmodEmitCold([]any{10, 0, 0}, m12b)
		m14 := xaEmitBoolCmovCold(cc, m13)
		m15 := xaCmodEmitCold([]any{7, ldone}, m14)
		m16 := xaCmodEmitCold([]any{0, lnan}, m15)
		m17 := xaCmodEmitCold([]any{4, 0, 7}, m16)
		m18 := xaCmodEmitCold([]any{7, ldone}, m17)
		return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m18))
	}
}

// Fast path for value-producing numeric comparisons when both operands are statically proven fixnums.
func xaCgInlineCmpFast(cc any, e1 any, e2 any, intail any, ctx any, mod any) any {
	pr := xaCgPairArgs(e1, e2, ctx, mod)
	m1 := xaEmit(alTail(pr), cmpRr(7, 6))
	m2 := xaEmitBoolCmov(cc, m1)
	return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m2))
}

// Compile value-producing numeric comparison against a small fixnum immediate with cold `rt_cmp` fallback for non-fixnums.
func xaCgInlineCmpImm(cc any, e1 any, k any, intail any, ctx any, mod any) any {
	if alTruthy(xaExprFixnumP(e1, ctx, mod)) {
		return xaCgInlineCmpImmFast(cc, e1, k, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(e1, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		lp1 := xaCmodLabel(".Ls", alTail(r1))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		k8 := (k * 8)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(lp2), testRi(0, 7)),
			jcc("ne", lslow),
			cmpRi(0, k8),
			xaEmitBoolCmov(cc),
			label(ldone),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{1, 7, 0}),
			xaCmodEmitCold([]any{4, 6, k8}),
			xaCmodEmitCold([]any{9, "rt_cmp"}),
			xaCmodEmitCold([]any{10, 0, 0}),
			xaEmitBoolCmovCold(cc),
			xaCmodEmitCold([]any{7, ldone}),
			xaFinishTail(intail, ctx1),
		))
	}
}

// Fast path for value-producing immediate comparison when the operand is statically proven to be a fixnum.
func xaCgInlineCmpImmFast(cc any, e1 any, k any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(e1, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	k8 := (k * 8)
	__th_1 := xaEmit(alTail(r1), cmpRi(0, k8))
	__th_2 := xaEmitBoolCmov(cc, __th_1)
	__th_3 := xaFinishTail(intail, ctx1, __th_2)
	return alCons(ctx1, __th_3)
}

// Check whether an integer literal's shifted tagged value (`n * 8`) fits in a signed 32-bit x86-64 immediate.
func xaSmallFixImmP(expr any) any {
	if (numberp(expr) == nil) {
		return nil
	} else {
		return ((expr >= -268435456) && (expr <= 268435455))
	}
}

// Compute the bit length of a non-negative integer for magic-multiplier constant-division codegen.
func xaBitLenLoop(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaBitLenLoop(alDiv(n, 2), (acc + 1))
	}
}

// Compute `2^k` by repeated doubling for magic-multiplier constant-division codegen.
func xaPow2NLoop(k any, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xaPow2NLoop((k - 1), (acc * 2))
	}
}

// Compile `/` or `mod` via constant folding, power-of-two shift/mask, Granlund-Montgomery magic multiply, or `rt_div2`/`rt_mod2`.
func xaCgArithDivmod(ismod any, e1 any, e2 any, intail any, ctx any, mod any) any {
	if (numberp(e1) && numberp(e2) && (!(alEqual(e2, 0)))) {
		return xaCgFoldDivmod(ismod, e1, e2, intail, ctx, mod)
	} else {
		p2 := xaPow2Exp(e2)
		if ((p2 == nil) == nil) {
			return xaCgDivmodPow2(ismod, e1, e2, p2, intail, ctx, mod)
		} else if (numberp(e2) && (e2 >= 1) && (e2 <= 2147483647)) {
			return xaCgDivmodPosconst(ismod, e1, e2, intail, ctx, mod)
		} else if alTruthy(ismod) {
			return xaCgFixed2("rt_mod2", []any{e1, e2}, intail, ctx, mod)
		} else {
			return xaCgFixed2("rt_div2", []any{e1, e2}, intail, ctx, mod)
		}
	}
}

// Constant-fold integer division or modulo when both operands are numeric literals (divisor non-zero).
func xaCgFoldDivmod(ismod any, n1 any, n2 any, intail any, ctx any, cmod any) any {
	if alTruthy(ismod) {
		return xaCgFoldConst(alMod(n1, n2), intail, ctx, cmod)
	} else {
		return xaCgFoldConst(alDiv(n1, n2), intail, ctx, cmod)
	}
}

// Compile division or modulo by a constant power of two with a fixnum fast path and cold `rt_div2`/`rt_mod2` fallback.
func xaCgDivmodPow2(ismod any, e1 any, d any, k any, intail any, ctx any, mod any) any {
	if alTruthy(xaExprFixnumP(e1, ctx, mod)) {
		return xaCgDivmodPow2Fast(ismod, e1, d, k, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(e1, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		lp1 := xaCmodLabel(".Ls", alTail(r1))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		m1 := xaEmit(alTail(lp2), testRi(0, 7))
		m2 := xaEmit(m1, jcc("ne", lslow))
		m3 := xaCgDivmodPow2Body(ismod, d, k, m2)
		m4 := xaEmit(m3, label(ldone))
		m5 := xaCmodEmitCold([]any{0, lslow}, m4)
		m6 := xaCmodEmitCold([]any{1, 7, 0}, m5)
		d8 := (d * 8)
		m7 := xaCmodEmitCold([]any{4, 6, d8}, m6)
		if alTruthy(ismod) {
			return xaCgDivmodFinishCold("rt_mod2", ldone, intail, ctx1, m7)
		} else {
			return xaCgDivmodFinishCold("rt_div2", ldone, intail, ctx1, m7)
		}
	}
}

// Fast path for power-of-two division or modulo when the dividend is statically proven to be a fixnum.
func xaCgDivmodPow2Fast(ismod any, e1 any, d any, k any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(e1, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m1 := xaCgDivmodPow2Body(ismod, d, k, alTail(r1))
	return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
}

// Emit shift/mask instructions for tagged fixnum floor-division or modulo by `2^k`.
func xaCgDivmodPow2Body(ismod any, d any, k any, mod any) any {
	if (ismod == nil) {
		return xaCgDivPow2Body(k, mod)
	} else if (k <= 28) {
		return xaCgModPow2Mask(d, mod)
	} else {
		sh := (61 - k)
		m1 := xaEmit(mod, shlRi(0, sh))
		return xaEmit(m1, shrRi(0, sh))
	}
}

// Emit tagged fixnum arithmetic right-shift by `k` followed by tag-bit clear (`and rax, -8`) for floor division by `2^k`.
func xaCgDivPow2Body(k any, mod any) any {
	m1 := xaEmit(mod, sarRi(0, k))
	return xaEmit(m1, andRi(0, -8))
}

// Emit single-instruction bitmask (`and rax, (d-1)*8`) for tagged fixnum modulo by a small power of two.
func xaCgModPow2Mask(d any, mod any) any {
	dm1 := (d - 1)
	mask := (dm1 * 8)
	return xaEmit(mod, andRi(0, mask))
}

// Compile division or modulo by a positive 32-bit constant via magic multiplication with cold fallback for non-fixnums.
func xaCgDivmodPosconst(ismod any, e1 any, d any, intail any, ctx any, mod any) any {
	if alTruthy(xaExprFixnumP(e1, ctx, mod)) {
		return xaCgDivmodPosconstFast(ismod, e1, d, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(e1, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		lp1 := xaCmodLabel(".Ls", alTail(r1))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		m1 := xaEmit(alTail(lp2), testRi(0, 7))
		m2 := xaEmit(m1, jcc("ne", lslow))
		m3 := xaCgDivmodPosconstBody(ismod, d, m2)
		m4 := xaEmit(m3, label(ldone))
		m5 := xaCmodEmitCold([]any{0, lslow}, m4)
		m6 := xaCmodEmitCold([]any{1, 7, 0}, m5)
		d8 := (d * 8)
		m7 := xaCmodEmitCold([]any{4, 6, d8}, m6)
		if alTruthy(ismod) {
			return xaCgDivmodFinishCold("rt_mod2", ldone, intail, ctx1, m7)
		} else {
			return xaCgDivmodFinishCold("rt_div2", ldone, intail, ctx1, m7)
		}
	}
}

// Fast path for positive-constant division/modulo when the dividend is statically proven to be a fixnum.
func xaCgDivmodPosconstFast(ismod any, e1 any, d any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(e1, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m1 := xaCgDivmodPosconstBody(ismod, d, alTail(r1))
	return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
}

// Emit optional post-multiply arithmetic right shift on `rdx` when the magic-division shift count is positive.
func xaCgOptSarRdx(sh any, mod any) any {
	if (sh <= 0) {
		return mod
	} else {
		return xaEmit(mod, sarRi(2, sh))
	}
}

// Compute the 64-bit magic multiplier and emit `imul` + floor-division/modulo adjustment for a positive constant divisor.
func xaCgDivmodPosconstBody(ismod any, d any, mod any) any {
	if (alEqual(d, 1) && alTruthy(ismod)) {
		return xaEmit(mod, movRi(0, 0))
	} else if alEqual(d, 1) {
		return mod
	} else {
		dm1 := (d - 1)
		bl := xaBitLenLoop(dm1, 0)
		sh := (bl - 2)
		k64 := (64 + sh)
		p2 := xaPow2NLoop(k64, 1)
		qm := alDiv(p2, d)
		magic := (qm + 1)
		m1 := xaEmit(mod, sarRi(0, 3))
		m2 := xaEmit(m1, movRr(8, 0))
		m3 := xaEmit(m2, movRi(1, magic))
		m4 := xaEmit(m3, imulR(1))
		m5 := xaCgOptSarRdx(sh, m4)
		if alTruthy(ismod) {
			return xaCgMagicModTailBy(d, m5)
		} else {
			return xaCgMagicDivTailBy(d, m5)
		}
	}
}

// Finish magic-multiplier modulo by subtracting `q * d` and adjusting in a cold path if the remainder overshoots `d`.
func xaCgMagicModTailBy(d any, mod any) any {
	lp1 := xaCmodLabel(".Lm", mod)
	ladj := alHead(lp1)
	lp2 := xaCmodLabel(".Lk", alTail(lp1))
	lok := alHead(lp2)
	return xaEmit(
		xaEmit(alTail(lp2), imulRri(0, 2, d)),
		subRr(8, 0),
		cmpRi(8, d),
		jcc("ge", ladj),
		label(lok),
		movRr(0, 8),
		shlRi(0, 3),
		xaCmodEmitCold([]any{0, ladj}),
		xaCmodEmitCold([]any{12, 8, d}),
		xaCmodEmitCold([]any{7, lok}),
	)
}

// Finish magic-multiplier floor division with a cold-path fixup when the negative dividend remainder reaches `d`.
func xaCgMagicDivTailBy(d any, mod any) any {
	lp1 := xaCmodLabel(".Lm", mod)
	lneg := alHead(lp1)
	lp2 := xaCmodLabel(".Lk", alTail(lp1))
	lok := alHead(lp2)
	return xaEmit(
		xaEmit(alTail(lp2), cmpRi(8, 0)),
		jcc("l", lneg),
		label(lok),
		movRr(0, 2),
		shlRi(0, 3),
		xaCmodEmitCold([]any{0, lneg}),
		xaCmodEmitCold([]any{77, 0, 2, d}),
		xaCmodEmitCold([]any{24, 8, 0}),
		xaCmodEmitCold([]any{10, 8, d}),
		xaCmodEmitCold([]any{5, "l", lok}),
		xaCmodEmitCold([]any{11, 2, 1}),
		xaCmodEmitCold([]any{7, lok}),
	)
}

// Append the cold slow-path call (`rt_div2` or `rt_mod2`) and jump back to `ldone`.
func xaCgDivmodFinishCold(slbl any, ldone any, intail any, ctx any, mod any) any {
	__th_1 := mod
	__th_2 := xaCmodEmitCold([]any{9, slbl}, __th_1)
	__th_3 := xaCmodEmitCold([]any{7, ldone}, __th_2)
	__th_4 := xaFinishTail(intail, ctx, __th_3)
	return alCons(ctx, __th_4)
}

// Compile unary `(+ x)` / `(* x)` with a runtime fixnum/bignum tag check unless statically proven a fixnum.
func xaCgNum1Checked(arg any, intail any, ctx any, mod any) any {
	if alTruthy(xaExprFixnumP(arg, ctx, mod)) {
		return xaCgExpr(arg, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		lp := xaCmodLabel(".Ln", alTail(r1))
		lok := alHead(lp)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(lp), testRi(0, 7)),
			jcc("e", lok),
			leaRm(1, 0, -6),
			testRi(1, 7),
			jcc("ne", "rt_err_not_num"),
			label(lok),
			xaFinishTail(intail, ctx1),
		))
	}
}

// Compile n-ary `+` (0-arg -> `0`, 1-arg checked identity, 2-arg inline add, >2 left-folded).
func xaCgArithAdd(args any, intail any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0, 0))))
	} else if (alTail(args) == nil) {
		return xaCgNum1Checked(alHead(args), intail, ctx, mod)
	} else if (alTail(alTail(args)) == nil) {
		return xaCgAdd2(alHead(args), nth(1, args), intail, ctx, mod)
	} else {
		fold := []any{alSym("+"), alHead(args), nth(1, args)}
		return xaCgArithAdd(alCons(fold, alTail(alTail(args))), intail, ctx, mod)
	}
}

// Compile binary `+` via constant folding, small-immediate add, or binary fixnum add with cold `rt_add2` fallback.
func xaCgAdd2(e1 any, e2 any, intail any, ctx any, mod any) any {
	if (numberp(e1) && numberp(e2)) {
		return xaCgFoldConst((e1 + e2), intail, ctx, mod)
	} else if alTruthy(xaSmallFixImmP(e2)) {
		return xaCgAddsubImm(11, "rt_add2", e1, e2, intail, ctx, mod)
	} else if alTruthy(xaSmallFixImmP(e1)) {
		return xaCgAddsubImm(11, "rt_add2", e2, e1, intail, ctx, mod)
	} else {
		return xaCgBinfix(23, "rt_add2", e1, e2, intail, ctx, mod)
	}
}

// Emit a constant-folded integer result into rax and apply tail handling.
func xaCgFoldConst(val any, intail any, ctx any, mod any) any {
	m1 := xaCgInt(val, mod)
	return alCons(ctx, xaFinishTail(intail, ctx, m1))
}

// Compile n-ary `-` (0-arg arity error, 1-arg `rt_neg`, 2-arg inline sub, >2 left-folded).
func xaCgArithSub(args any, intail any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, call("rt_err_arity"))))
	} else if (alTail(args) == nil) {
		return xaCgFixed1("rt_neg", args, intail, ctx, mod)
	} else if (alTail(alTail(args)) == nil) {
		return xaCgSub2(alHead(args), nth(1, args), intail, ctx, mod)
	} else {
		fold := []any{alSym("-"), alHead(args), nth(1, args)}
		return xaCgArithSub(alCons(fold, alTail(alTail(args))), intail, ctx, mod)
	}
}

// Compile binary `-` via constant folding, small-immediate subtract, or binary fixnum sub with cold `rt_sub2` fallback.
func xaCgSub2(e1 any, e2 any, intail any, ctx any, mod any) any {
	if (numberp(e1) && numberp(e2)) {
		return xaCgFoldConst((e1 - e2), intail, ctx, mod)
	} else if alTruthy(xaSmallFixImmP(e2)) {
		return xaCgAddsubImm(12, "rt_sub2", e1, e2, intail, ctx, mod)
	} else {
		return xaCgBinfix(24, "rt_sub2", e1, e2, intail, ctx, mod)
	}
}

// Compile n-ary `*` (0-arg -> `1`, 1-arg checked identity, 2-arg inline mul, >2 left-folded).
func xaCgArithMul(args any, intail any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0, 8))))
	} else if (alTail(args) == nil) {
		return xaCgNum1Checked(alHead(args), intail, ctx, mod)
	} else if (alTail(alTail(args)) == nil) {
		return xaCgMul2(alHead(args), nth(1, args), intail, ctx, mod)
	} else {
		fold := []any{alSym("*"), alHead(args), nth(1, args)}
		return xaCgArithMul(alCons(fold, alTail(alTail(args))), intail, ctx, mod)
	}
}

// Check whether an integer literal is within the range usable for inline constant-multiplier codegen.
func xaMulConstOkP(expr any) any {
	if (numberp(expr) == nil) {
		return nil
	} else {
		return ((expr >= -2147483648) && (expr <= 4294967295))
	}
}

// Compile binary `*` via constant folding, constant multiply, or inline tagged `imul` with overflow/tag fallback to `rt_mul2`.
func xaCgMul2(e1 any, e2 any, intail any, ctx any, mod any) any {
	if (numberp(e1) && numberp(e2)) {
		return xaCgFoldConst((e1 * e2), intail, ctx, mod)
	} else if alTruthy(xaMulConstOkP(e2)) {
		return xaCgMulConstOn(e1, e2, intail, ctx, mod)
	} else if alTruthy(xaMulConstOkP(e1)) {
		return xaCgMulConstOn(e2, e1, intail, ctx, mod)
	} else if (alTruthy(xaExprFixnumP(e1, ctx, mod)) && alTruthy(xaExprFixnumP(e2, ctx, mod))) {
		return xaCgMul2FastOn(e1, e2, intail, ctx, mod)
	} else {
		pr := xaCgPairArgs(e1, e2, ctx, mod)
		lp1 := xaCmodLabel(".Ls", alTail(pr))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		m4 := xaEmit(alTail(lp2), movRr(0, 7))
		m5 := xaEmit(m4, orRr(0, 6))
		m6 := xaEmit(m5, testRi(0, 7))
		m7 := xaEmit(m6, jcc("ne", lslow))
		m8 := xaEmit(m7, movRr(0, 7))
		m9 := xaEmit(m8, sarRi(0, 3))
		m10 := xaEmit(m9, imulRr(0, 6))
		m11 := xaEmit(m10, jcc("o", lslow))
		m12 := xaEmit(m11, label(ldone))
		m13 := xaCmodEmitCold([]any{0, lslow}, m12)
		m14 := xaCmodEmitCold([]any{9, "rt_mul2"}, m13)
		m15 := xaCmodEmitCold([]any{7, ldone}, m14)
		return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m15))
	}
}

// Fast path for binary `*` on two proven fixnums: skip tag checks and trap only signed overflow to `rt_mul2`.
func xaCgMul2FastOn(e1 any, e2 any, intail any, ctx any, mod any) any {
	pr := xaCgPairArgs(e1, e2, ctx, mod)
	lp1 := xaCmodLabel(".Ls", alTail(pr))
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Ld", alTail(lp1))
	ldone := alHead(lp2)
	m8 := xaEmit(alTail(lp2), movRr(0, 7))
	m9 := xaEmit(m8, sarRi(0, 3))
	m10 := xaEmit(m9, imulRr(0, 6))
	m11 := xaEmit(m10, jcc("o", lslow))
	m12 := xaEmit(m11, label(ldone))
	m13 := xaCmodEmitCold([]any{0, lslow}, m12)
	m14 := xaCmodEmitCold([]any{9, "rt_mul2"}, m13)
	m15 := xaCmodEmitCold([]any{7, ldone}, m14)
	return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m15))
}

// Compile `*` with one constant factor via inline `imul` and cold `rt_mul2` fallback on non-fixnum or overflow.
func xaCgMulConstOn(e1 any, k any, intail any, ctx any, mod any) any {
	if alTruthy(xaExprFixnumP(e1, ctx, mod)) {
		return xaCgMulConstFastOn(e1, k, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(e1, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		lp1 := xaCmodLabel(".Ls", alTail(r1))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		m1 := xaEmit(alTail(lp2), movRr(7, 0))
		m2 := xaEmit(m1, testRi(0, 7))
		m3 := xaEmit(m2, jcc("ne", lslow))
		m4 := xaCgMulConstBody(k, lslow, m3)
		m5 := xaEmit(m4, label(ldone))
		m6 := xaCmodEmitCold([]any{0, lslow}, m5)
		k8 := (k * 8)
		__th_1 := m6
		__th_2 := xaCmodEmitCold([]any{4, 6, k8}, __th_1)
		__th_3 := xaCmodEmitCold([]any{9, "rt_mul2"}, __th_2)
		__th_4 := xaCmodEmitCold([]any{7, ldone}, __th_3)
		__th_5 := xaFinishTail(intail, ctx1, __th_4)
		return alCons(ctx1, __th_5)
	}
}

// Fast path for multiplying a proven fixnum by a constant (handling `0`, `1`, and overflow-checked `imul`).
func xaCgMulConstFastOn(e1 any, k any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(e1, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m0 := alTail(r1)
	if alEqual(k, 1) {
		return alCons(ctx1, xaFinishTail(intail, ctx1, m0))
	} else if alEqual(k, 0) {
		return alCons(ctx1, xaFinishTail(intail, ctx1, xaEmit(m0, movRi(0, 0))))
	} else {
		lp1 := xaCmodLabel(".Ls", m0)
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		m1 := xaEmit(alTail(lp2), movRr(7, 0))
		m4 := xaCgMulConstBody(k, lslow, m1)
		m5 := xaEmit(m4, label(ldone))
		m6 := xaCmodEmitCold([]any{0, lslow}, m5)
		k8 := (k * 8)
		__th_1 := m6
		__th_2 := xaCmodEmitCold([]any{4, 6, k8}, __th_1)
		__th_3 := xaCmodEmitCold([]any{9, "rt_mul2"}, __th_2)
		__th_4 := xaCmodEmitCold([]any{7, ldone}, __th_3)
		__th_5 := xaFinishTail(intail, ctx1, __th_4)
		return alCons(ctx1, __th_5)
	}
}

// Emit the core constant multiply instruction (`mov 0`, no-op for `1`, `imul-rri`, or 64-bit `imul-rr`) with overflow jump.
func xaCgMulConstBody(k any, lslow any, mod any) any {
	if alEqual(k, 0) {
		return xaEmit(mod, movRi(0, 0))
	} else if alEqual(k, 1) {
		return mod
	} else if alTruthy(xaI32Fits(k)) {
		m1 := xaEmit(mod, imulRri(0, 0, k))
		return xaEmit(m1, jcc("o", lslow))
	} else {
		return xaEmit(mod, movRi(1, k), imulRr(0, 1), jcc("o", lslow))
	}
}

// Compile binary `+`/`-` with a small immediate, checking fixnum tag and signed overflow with cold slow-path fallback.
func xaCgAddsubImm(op any, slowlbl any, e1 any, k any, intail any, ctx any, mod any) any {
	if alTruthy(xaExprFixnumP(e1, ctx, mod)) {
		return xaCgAddsubImmFast(op, slowlbl, e1, k, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(e1, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		lp1 := xaCmodLabel(".Ls", alTail(r1))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		k8 := (k * 8)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(lp2), movRr(7, 0)),
			testRi(0, 7),
			jcc("ne", lslow),
			xaCmodEmit([]any{op, 0, k8}),
			jcc("o", lslow),
			label(ldone),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{4, 6, k8}),
			xaCmodEmitCold([]any{9, slowlbl}),
			xaCmodEmitCold([]any{7, ldone}),
			xaFinishTail(intail, ctx1),
		))
	}
}

// Fast path for adding/subtracting a small immediate on a proven fixnum (eliding `+ 0` and tag check, keeping overflow check).
func xaCgAddsubImmFast(op any, slowlbl any, e1 any, k any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(e1, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m0 := alTail(r1)
	if alEqual(k, 0) {
		return alCons(ctx1, xaFinishTail(intail, ctx1, m0))
	} else {
		lp1 := xaCmodLabel(".Ls", m0)
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		k8 := (k * 8)
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(lp2), movRr(7, 0)),
			xaCmodEmit([]any{op, 0, k8}),
			jcc("o", lslow),
			label(ldone),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{4, 6, k8}),
			xaCmodEmitCold([]any{9, slowlbl}),
			xaCmodEmitCold([]any{7, ldone}),
			xaFinishTail(intail, ctx1),
		))
	}
}

// Compile binary fixnum add/sub checking both tags and signed overflow with cold fallback to `rt_add2`/`rt_sub2`.
func xaCgBinfix(op any, slowlbl any, e1 any, e2 any, intail any, ctx any, mod any) any {
	if (alTruthy(xaExprFixnumP(e1, ctx, mod)) && alTruthy(xaExprFixnumP(e2, ctx, mod))) {
		return xaCgBinfixFast(op, slowlbl, e1, e2, intail, ctx, mod)
	} else {
		pr := xaCgPairArgs(e1, e2, ctx, mod)
		lp1 := xaCmodLabel(".Ls", alTail(pr))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		m4 := xaEmit(alTail(lp2), movRr(0, 7))
		m5 := xaEmit(m4, orRr(0, 6))
		m6 := xaEmit(m5, testRi(0, 7))
		m7 := xaEmit(m6, jcc("ne", lslow))
		m8 := xaEmit(m7, movRr(0, 7))
		m9 := xaCmodEmit([]any{op, 0, 6}, m8)
		m10 := xaEmit(m9, jcc("o", lslow))
		m11 := xaEmit(m10, label(ldone))
		m12 := xaCmodEmitCold([]any{0, lslow}, m11)
		m13 := xaCmodEmitCold([]any{9, slowlbl}, m12)
		m14 := xaCmodEmitCold([]any{7, ldone}, m13)
		return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m14))
	}
}

// Fast path for binary add/sub on two proven fixnums, checking only signed overflow.
func xaCgBinfixFast(op any, slowlbl any, e1 any, e2 any, intail any, ctx any, mod any) any {
	pr := xaCgPairArgs(e1, e2, ctx, mod)
	lp1 := xaCmodLabel(".Ls", alTail(pr))
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Ld", alTail(lp1))
	ldone := alHead(lp2)
	m8 := xaEmit(alTail(lp2), movRr(0, 7))
	m9 := xaCmodEmit([]any{op, 0, 6}, m8)
	m10 := xaEmit(m9, jcc("o", lslow))
	m11 := xaEmit(m10, label(ldone))
	m12 := xaCmodEmitCold([]any{0, lslow}, m11)
	m13 := xaCmodEmitCold([]any{9, slowlbl}, m12)
	m14 := xaCmodEmitCold([]any{7, ldone}, m13)
	return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m14))
}

// Map extra multi-value return indices 4..7 to their thread-local GC-rooted spill offsets in `gs:[232..256]`.
func xaMvRootOff(idx any) any {
	if alEqual(idx, 4) {
		return 232
	} else if alEqual(idx, 5) {
		return 240
	} else if alEqual(idx, 6) {
		return 248
	} else if alEqual(idx, 7) {
		return 256
	} else {
		panic("values: more than 8 return values not supported")
	}
}

// Finalize `(values ...)` according to caller position (scalar drop, tail return, mv-let direct, or normal single-value).
func xaCgValuesFinish(nv any, intail any, ctx any, mod any) any {
	if (alEqual(intail, true) && alTruthy(xaCgScalarReturnP(ctx, mod))) {
		return alCons(ctx, xaFinishTail(true, ctx, mod))
	} else if alEqual(intail, true) {
		return xaCgValuesFinishTail(nv, ctx, mod)
	} else if alEqual(intail, 2) {
		return xaCgValuesFinishMv(nv, ctx, mod)
	} else {
		return alCons(ctx, mod)
	}
}

// Publish the multi-value frame marker (`gs:[224] = rsp`) and count (`gs:[216] = nv`) for an enclosing `mv-let`.
func xaCgValuesFinishMv(nv any, ctx any, mod any) any {
	return alCons(ctx, xaEmit(mod, movGsr(224, 4), movRi(9, nv), movGsr(216, 9)))
}

// Tear down a non-leaf frame and stamp `gs:[224]` with the caller's post-`ret` `rsp` so `mv-let` recognizes the multi-value return.
func xaCgValuesFinishTail(nv any, ctx any, mod any) any {
	rg := xaCmodRetguard(mod)
	mg := func() any { if (rg == nil) { return mod }; return xaCgEmitTypeGuard(rg, 0, 11, 10, nil, mod) }()
	if alTruthy(xaFnctxXfcleaf(ctx)) {
		return xaCgValuesFinishLeaf(nv, ctx, mg)
	} else {
		return alCons(ctx, xaEmit(
			mg,
			xaEmitProfExitIn(ctx),
			movRm(15, 5, -32),
			movRm(14, 5, -24),
			movRm(3, 5, -16),
			movRr(4, 5),
			pop(5),
			leaRm(9, 4, 8),
			movGsr(224, 9),
			movRi(9, nv),
			movGsr(216, 9),
			ret(),
		))
	}
}

// Publish multi-value metadata for a leaf function returning directly via `ret`.
func xaCgValuesFinishLeaf(nv any, ctx any, mod any) any {
	return alCons(ctx, xaEmit(mod, leaRm(9, 4, 8), movGsr(224, 9), movRi(9, nv), movGsr(216, 9), ret()))
}

// Load spilled `(values ...)` results into return registers (`rax`, `rdx`, `rcx`, `r8`) and extra TLS slots (indices 4..7).
func xaCgValuesLoadRegsFrom(base any, nv any, idx any, mod any) any {
	if (idx >= nv) {
		return mod
	} else {
		sl := (base + idx)
		off := xaSlotOff(sl)
		if alEqual(idx, 0) {
			return xaCgValuesLoadRegsFrom(base, nv, 1, xaEmit(mod, movRm(0, 5, off)))
		} else if alEqual(idx, 1) {
			return xaCgValuesLoadRegsFrom(base, nv, 2, xaEmit(mod, movRm(2, 5, off)))
		} else if alEqual(idx, 2) {
			return xaCgValuesLoadRegsFrom(base, nv, 3, xaEmit(mod, movRm(1, 5, off)))
		} else if alEqual(idx, 3) {
			return xaCgValuesLoadRegsFrom(base, nv, 4, xaEmit(mod, movRm(8, 5, off)))
		} else if (idx <= 7) {
			return xaCgValuesLoadExtraFrom(base, off, nv, idx, mod)
		} else {
			panic("values: more than 8 return values not supported")
		}
	}
}

// Store a 5th-8th multi-value result from its stack spill slot into its TLS GC-rooted slot.
func xaCgValuesLoadExtraFrom(base any, off any, nv any, idx any, mod any) any {
	return xaEmit(
		mod,
		movRm(11, 5, off),
		movGsr(xaMvRootOff(idx), 11),
		xaCgValuesLoadRegsFrom(base, nv, (idx + 1)),
	)
}

// Compile `(values e0 ...)` supporting 0-8 return values with fast paths for 0, 1, and 2-with-atomic-second arguments.
func xaCgValues(args any, intail any, ctx any, mod any) any {
	nv := xaListLen(args)
	if (nv > 8) {
		panic("values: more than 8 return values not supported")
	} else if alEqual(nv, 0) {
		return xaCgValuesFinish(0, intail, ctx, xaEmit(mod, movRi(0, 7)))
	} else if alEqual(nv, 1) {
		return xaCgValues1(alHead(args), intail, ctx, mod)
	} else if (alEqual(nv, 2) && alTruthy(xaAtomInP(nth(1, args), ctx))) {
		return xaCgValues2Atom(alHead(args), nth(1, args), intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlots(nv, ctx)
		base := alHead(sp)
		ctx1 := alTail(sp)
		ev := xaCgEvalArgsToSlots(args, base, ctx1, mod)
		ctx2 := xaCtxRestoreCar(saved, ev)
		m1 := xaCgValuesLoadRegsFrom(base, nv, 0, alTail(ev))
		return xaCgValuesFinish(nv, intail, ctx2, m1)
	}
}

// Fast path for 2-value `(values e0 a1)` when `a1` is atomic, loading `a1` directly into `rdx` without spilling.
func xaCgValues2Atom(e0 any, a1 any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	rr := xaCgExpr(e0, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, rr)
	m1 := xaEmitAtomInto(a1, 2, ctx1, alTail(rr))
	return xaCgValuesFinish(2, intail, ctx1, m1)
}

// Fast path for 1-value `(values e0)` avoiding stack spill slots.
func xaCgValues1(arg any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	rr := xaCgExpr(arg, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, rr)
	return xaCgValuesFinish(1, intail, ctx1, alTail(rr))
}

// Map secondary multi-value indices 1..3 to their ABI return registers (`rdx`, `rcx`, `r8`).
func xaCgMvletValReg(idx any) any {
	if alEqual(idx, 1) {
		return 2
	} else if alEqual(idx, 2) {
		return 1
	} else {
		return 8
	}
}

// Load the `idx`-th multi-value result into `dst`, defaulting missing values (when `r10 < idx + 1`) to `nil` (7).
func xaCgMvletLoadInto(idx any, dst any, mod any) any {
	if alEqual(idx, 0) {
		return xaEmit(mod, movRr(dst, 0))
	} else if (idx <= 3) {
		src := xaCgMvletValReg(idx)
		need := (idx + 1)
		return xaEmit(mod, movRi(dst, 7), cmpRi(10, need), cmovcc("ge", dst, src))
	} else if (idx <= 7) {
		lp := xaCmodLabel(".Lmvs", mod)
		lskip := alHead(lp)
		m0 := xaEmit(alTail(lp), movRi(dst, 7))
		need := (idx + 1)
		return xaEmit(m0, cmpRi(10, need), jcc("l", lskip), movRgs(dst, xaMvRootOff(idx)), label(lskip))
	} else {
		return xaEmit(mod, movRi(dst, 7))
	}
}

// Store one dynamic multi-value result into its target local stack slot, defaulting missing values to `nil`.
func xaCgMvletStoreOne(idx any, sl any, mod any) any {
	off := xaSlotOff(sl)
	if alEqual(idx, 0) {
		return xaEmit(mod, movMr(5, off, 0))
	} else {
		m1 := xaCgMvletLoadInto(idx, 11, mod)
		return xaEmit(m1, movMr(5, off, 11))
	}
}

// Return the ABI register (`rax`/`rdx`/`rcx`/`r8`) holding result `idx` for exact-arity `-O2` `mv-let`.
func xaCgMvletExactSrc(idx any) any {
	if alEqual(idx, 0) {
		return 0
	} else {
		return xaCgMvletValReg(idx)
	}
}

// Store an `mv-let` result into a stack slot either directly (exact-arity fast path) or with runtime count checking.
func xaCgMvletEmitSlot(exactp any, idx any, sl any, mod any) any {
	if alTruthy(exactp) {
		return xaEmit(mod, movMr(5, xaSlotOff(sl), xaCgMvletExactSrc(idx)))
	} else {
		return xaCgMvletStoreOne(idx, sl, mod)
	}
}

// Move an `mv-let` result into a callee-saved register either directly (exact-arity fast path) or with runtime count checking.
func xaCgMvletEmitReg(exactp any, idx any, reg any, mod any) any {
	if alTruthy(exactp) {
		src := xaCgMvletExactSrc(idx)
		if alEqual(reg, src) {
			return mod
		} else {
			return xaEmit(mod, movRr(reg, src))
		}
	} else {
		return xaCgMvletLoadInto(idx, reg, mod)
	}
}

// Assign `mv-let` bound variables to free callee-saved registers or stack slots and emit moves from the MV return locations.
func xaCgMvletStoreLoop(exactp any, vars any, idx any, ctx any, mod any, acc any) any {
	if (vars == nil) {
		return []any{reverse(acc), ctx, mod}
	} else {
		vname := alStr(alHead(vars))
		fregs := xaFnctxXfcfreeregs(ctx)
		isbox := ((xaAvlGet(vname, xaFnctxXfcboxed(ctx)) == nil) == nil)
		ismut := ((xaAvlGet(vname, xaFnctxXfcmut(ctx)) == nil) == nil)
		if (((fregs == nil) == nil) && (isbox == nil) && (ismut == nil)) {
			return xaCgMvletStoreReg(exactp, vname, idx, alHead(fregs), alTail(fregs), alTail(vars), ctx, mod, acc)
		} else {
			sp := xaCtxAllocSlot(ctx)
			sl := alHead(sp)
			ctx1 := alTail(sp)
			m1 := xaCgMvletEmitSlot(exactp, idx, sl, mod)
			loc := []any{1, sl, 0}
			ent := []any{vname, loc, 0}
			return xaCgMvletStoreLoop(exactp, alTail(vars), (idx + 1), ctx1, m1, alCons(ent, acc))
		}
	}
}

// Store one `mv-let` variable into a free callee-saved register and continue processing remaining bindings.
func xaCgMvletStoreReg(exactp any, vname any, idx any, reg any, remregs any, remvars any, ctx any, mod any, acc any) any {
	m1 := xaCgMvletEmitReg(exactp, idx, reg, mod)
	ctx1 := xaFnctxUpd(ctx, _freeregs, remregs)
	loc := []any{0, reg, 0}
	ent := []any{vname, loc, 0}
	return xaCgMvletStoreLoop(exactp, remvars, (idx + 1), ctx1, m1, alCons(ent, acc))
}

// Bind stored `mv-let` variables (invalidating shadowed FBIP uniqueness), compile the body, and restore outer scope.
func xaCgMvletFinish(exactp any, vars any, body any, intail any, savedenv any, savedslot any, savedregs any, savedfix any, ctx1 any, m1 any) any {
	st := xaCgMvletStoreLoop(exactp, vars, 0, ctx1, m1, nil)
	pairs := alHead(st)
	ctx2 := nth(1, st)
	m2 := nth(2, st)
	ctx2u := xaCtxWithFix(ctx2, xaUqShadowFixVars(vars, xaFnctxXfcfix(ctx2)))
	bd := xaCgLetBind(pairs, ctx2u, m2)
	ctx3 := alHead(bd)
	m3 := alTail(bd)
	rb := xaCgSeq(body, intail, ctx3, m3)
	ctx4 := func() any {
		__rec := alHead(rb)
		return xaFnctxUpd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix)
	}()
	return alCons(ctx4, alTail(rb))
}

// Fast `-O2` `mv-let` path when the producer is statically proven to return the exact arity (1..4), skipping TLS MV protocol.
func xaCgMvletExact(vars any, prod any, body any, intail any, ctx any, mod any) any {
	savedenv := xaFnctxXfcenv(ctx)
	savedslot := xaFnctxXfcslot(ctx)
	savedregs := xaFnctxXfcfreeregs(ctx)
	savedfix := xaFnctxXfcfix(ctx)
	rp := xaCgExpr(prod, 3, ctx, mod)
	ctx1 := xaCtxRestoreCar(savedslot, rp)
	return xaCgMvletFinish(
		true,
		vars,
		body,
		intail,
		savedenv,
		savedslot,
		savedregs,
		savedfix,
		ctx1,
		alTail(rp),
	)
}

// General `mv-let` path using thread-local `gs:[224]`/`gs:[216]` frame-matched count validation and clearing `gs:[224]` after capture.
func xaCgMvletTls(vars any, prod any, body any, intail any, ctx any, mod any) any {
	savedenv := xaFnctxXfcenv(ctx)
	savedslot := xaFnctxXfcslot(ctx)
	savedregs := xaFnctxXfcfreeregs(ctx)
	savedfix := xaFnctxXfcfix(ctx)
	m0 := xaClearMvIf2(2, mod)
	rp := xaCgExpr(prod, 2, ctx, m0)
	ctx1 := xaCtxRestoreCar(savedslot, rp)
	m1 := alTail(rp)
	lp := xaCmodLabel(".Lmvc", m1)
	lsng := alHead(lp)
	return xaEmit(
		xaEmit(alTail(lp), movRi(10, 1)),
		movRgs(9, 224),
		cmpRr(9, 4),
		jcc("ne", lsng),
		movRgs(10, 216),
		label(lsng),
		movRi(9, 0),
		movGsr(224, 9),
		xaCgMvletFinish(nil, vars, body, intail, savedenv, savedslot, savedregs, savedfix, ctx1),
	)
}

// Compile `(mv-let (vars...) producer body...)`, selecting the register-only exact path at `-O2` or the general TLS protocol.
func xaCgMvlet(args any, intail any, ctx any, mod any) any {
	vars := alHead(args)
	prod := nth(1, args)
	body := alTail(alTail(args))
	nv := xaListLen(vars)
	if (alTruthy(xaCmodO2P(mod)) &&
		(xaCmodTraceFn(mod) == nil) &&
		(nv >= 1) &&
		(nv <= 4) &&
		alTruthy(xaO2ExactMvP(prod, nv, mod, xaFnctxXfcenv(ctx)))) {
		return xaCgMvletExact(vars, prod, body, intail, ctx, mod)
	} else {
		return xaCgMvletTls(vars, prod, body, intail, ctx, mod)
	}
}

// Normalize a `case` clause head (single datum or list of datums) into a flat list of match keys.
func xaCaseNormDatums(hd any) any {
	if (hd == nil) {
		return nil
	} else if pairp(hd) {
		return hd
	} else {
		return []any{hd}
	}
}

// Track distinct fixnum keys, min/max bounds, and arm mapping while checking whether a `case` qualifies for a dense jump table.
func xaCaseDenseAddKeys(ks any, arm any, state any) any {
	if (ks == nil) {
		return state
	} else if (alHead(state) == nil) {
		return state
	} else {
		k := alHead(ks)
		if (numberp(k) == nil) {
			return []any{nil, 0, 0, 0, nil}
		} else if (xaFixnumFits(k) == nil) {
			return []any{nil, 0, 0, 0, nil}
		} else {
			cnt := nth(1, state)
			mink := nth(2, state)
			maxk := nth(3, state)
			kmap := nth(4, state)
			kstr := alStr(k)
			if alTruthy(xaSbHasP(kstr, kmap)) {
				return xaCaseDenseAddKeys(alTail(ks), arm, state)
			} else {
				nkmap := xaSbPut(kstr, arm, kmap)
				if alEqual(cnt, 0) {
					return xaCaseDenseAddKeys(alTail(ks), arm, []any{true, 1, k, k, nkmap})
				} else {
					nmin := mink
					if (k < mink) {
						return xaCaseDenseAddKeys(alTail(ks), arm, []any{true, (cnt + 1), k, maxk, nkmap})
					} else if (k > maxk) {
						return xaCaseDenseAddKeys(alTail(ks), arm, []any{true, (cnt + 1), mink, k, nkmap})
					} else {
						return xaCaseDenseAddKeys(alTail(ks), arm, []any{true, (cnt + 1), nmin, maxk, nkmap})
					}
				}
			}
		}
	}
}

// Scan `case` clauses to collect integer jump-table metadata, arm bodies, and any trailing default clause.
func xaCaseScanDense(cls any, arm any, state any, arms any, defbody any) any {
	if (cls == nil) {
		return []any{state, reverse(arms), defbody}
	} else {
		cl := alHead(cls)
		hd := alHead(cl)
		body := alTail(cl)
		if alTruthy(xaCaseIsDefHeadP(hd)) {
			return []any{state, reverse(arms), alCons(true, body)}
		} else {
			ks := xaCaseNormDatums(hd)
			nstate := xaCaseDenseAddKeys(ks, arm, state)
			return xaCaseScanDense(alTail(cls), (arm + 1), nstate, alCons(alCons(arm, body), arms), defbody)
		}
	}
}

// Emit the `.data` pointer table for a dense integer `case` jump table, filling gaps with the default label.
func xaCaseEmitJtblData(tid any, cur any, lim any, kmap any, dlbl any, mod any) any {
	if (cur >= lim) {
		return mod
	} else {
		arm := xaSbGetVal(alStr(cur), kmap)
		if (arm == nil) {
			return xaCaseEmitJtblData(tid, (cur + 1), lim, kmap, dlbl, xaCmodEmitData([]any{47, dlbl}, mod))
		} else {
			albl := xaCat3(xaObjSym(".Lcta_", tid, mod), "_", alStr(arm))
			return xaCaseEmitJtblData(tid, (cur + 1), lim, kmap, dlbl, xaCmodEmitData([]any{47, albl}, mod))
		}
	}
}

// Emit labeled arm bodies for a jump-table `case` (used by both dense integer and perfect-hash symbol jump tables).
func xaCaseEmitArms(arms any, tid any, ldone any, intail any, ctx any, mod any) any {
	if (arms == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		ent := alHead(arms)
		arm := alHead(ent)
		body := alTail(ent)
		albl := xaCat3(xaObjSym(".Lcta_", tid, mod), "_", alStr(arm))
		m1 := xaEmit(mod, label(albl))
		rb := xaCgSeq(body, intail, ctx, m1)
		ctx1 := xaCtxRestoreCar(saved, rb)
		m2 := xaCgCondJmpdone(intail, ldone, alTail(rb))
		return xaCaseEmitArms(alTail(arms), tid, ldone, intail, ctx1, m2)
	}
}

// Subtract the minimum key from the untagged discriminant in rax to zero-base the dense jump-table index.
func xaCgCaseSubMin(mink any, mod any) any {
	if alEqual(mink, 0) {
		return mod
	} else if alTruthy(xaI32Fits(mink)) {
		return xaEmit(mod, subRi(0, mink))
	} else {
		m1 := xaEmit(mod, movRi(1, mink))
		return xaEmit(m1, subRr(0, 1))
	}
}

// Compile a dense integer `case` (`cnt >= 4`, `span <= 256`) into an O(1) bounds-checked indirect jump table.
func xaCgCaseJtbl(keye any, mink any, span any, kmap any, arms any, defbody any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	idp := xaCmodNextId(mod)
	tid := alHead(idp)
	m0 := alTail(idp)
	tlbl := xaObjSym(".Lctbl_", tid, m0)
	dlbl := xaObjSym(".Lctd_", tid, m0)
	ldp := xaCmodLabel(".Lce", m0)
	ldone := alHead(ldp)
	m1 := alTail(ldp)
	rk := xaCgExpr(keye, nil, ctx, m1)
	ctx1 := xaCtxRestoreCar(saved, rk)
	m2 := xaEmit(alTail(rk), testRi(0, 7))
	m3 := xaEmit(m2, jcc("ne", dlbl))
	m4 := xaEmit(m3, sarRi(0, 3))
	m5 := xaCgCaseSubMin(mink, m4)
	m6 := xaEmit(m5, cmpRi(0, span))
	m7 := xaEmit(m6, jcc("ae", dlbl))
	m8 := xaEmit(m7, leaRip(1, tlbl))
	m9 := xaEmit(m8, movRx64(2, 1, 0))
	m10 := xaEmit(m9, jmpR(2))
	m11 := xaCmodEmitData([]any{50}, m10)
	m12 := xaCmodEmitData([]any{0, tlbl}, m11)
	lim := (mink + span)
	m13 := xaCaseEmitJtblData(tid, mink, lim, kmap, dlbl, m12)
	ra := xaCaseEmitArms(arms, tid, ldone, intail, ctx1, m13)
	ctx2 := xaCtxRestoreCar(saved, ra)
	m14 := xaEmit(alTail(ra), label(dlbl))
	rd := xaCgCaseDefBody(defbody, intail, ctx2, m14)
	ctx3 := xaCtxRestoreCar(saved, rd)
	if alEqual(intail, true) {
		return alCons(ctx3, alTail(rd))
	} else {
		m15 := xaEmit(alTail(rd), label(ldone))
		return alCons(ctx3, m15)
	}
}

// Emit the default arm of a jump-table `case`, returning `nil` (7) when no default clause is present.
func xaCgCaseDefBody(defbody any, intail any, ctx any, mod any) any {
	if (defbody == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0, 7))))
	} else {
		return xaCgSeq(alTail(defbody), intail, ctx, mod)
	}
}

// Emit a match test for one datum in a sequential `case` chain (immediate, fixnum, symbol pointer eq, or `rt_equal_bool`).
func xaCgCaseCmpOne(datum any, koff any, lhit any, ctx any, mod any) any {
	if (datum == nil) {
		return xaCgCaseCmpImm(7, koff, lhit, mod)
	} else if (numberp(datum) && alTruthy(xaSmallFixImmP(datum))) {
		return xaCgCaseCmpImm((datum * 8), koff, lhit, mod)
	} else if (numberp(datum) && alTruthy(xaFixnumFits(datum))) {
		return xaCgCaseCmpEqreg(xaCgIntInto(datum, 6, mod), koff, lhit)
	} else if symbolp(datum) {
		return xaCgCaseCmpEqreg(xaCgSymLitInto(alStr(datum), 6, mod), koff, lhit)
	} else {
		return xaEmit(
			mod,
			xaCgQuoteInto(datum, 6),
			movRm(7, 5, koff),
			cmpRr(7, 6),
			jcc("e", lhit),
			call("rt_equal_bool"),
			cmpRi(0, 0),
			jcc("ne", lhit),
		)
	}
}

// Emit a stack-slot load and immediate comparison jumping to `lhit` on match.
func xaCgCaseCmpImm(imm any, koff any, lhit any, mod any) any {
	return xaEmit(mod, movRm(0, 5, koff), cmpRi(0, imm), jcc("e", lhit))
}

// Emit a stack-slot load and register `eq` comparison against `rsi` jumping to `lhit` on match.
func xaCgCaseCmpEqreg(mod any, koff any, lhit any) any {
	return xaEmit(mod, movRm(7, 5, koff), cmpRr(7, 6), jcc("e", lhit))
}

// Emit sequential match tests for all datums belonging to one `case` clause.
func xaCgCaseCmpList(ks any, koff any, lhit any, ctx any, mod any) any {
	if (ks == nil) {
		return mod
	} else {
		m1 := xaCgCaseCmpOne(alHead(ks), koff, lhit, ctx, mod)
		return xaCgCaseCmpList(alTail(ks), koff, lhit, ctx, m1)
	}
}

// Compile fallback `case` clauses as a sequential test-and-branch chain against the spilled discriminant slot.
func xaCgCaseChainLoop(cls any, koff any, ldone any, intail any, ctx any, mod any) any {
	if (cls == nil) {
		return alCons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0, 7))))
	} else {
		cl := alHead(cls)
		hd := alHead(cl)
		body := alTail(cl)
		if alTruthy(xaCaseIsDefHeadP(hd)) {
			return xaCgSeq(body, intail, ctx, mod)
		} else {
			ks := xaCaseNormDatums(hd)
			lp1 := xaCmodLabel(".Lch", mod)
			lhit := alHead(lp1)
			lp2 := xaCmodLabel(".Lcn", alTail(lp1))
			lnxt := alHead(lp2)
			m1 := xaCgCaseCmpList(ks, koff, lhit, ctx, alTail(lp2))
			m2 := xaEmit(m1, jmp(lnxt))
			m3 := xaEmit(m2, label(lhit))
			saved := xaFnctxXfcslot(ctx)
			rb := xaCgSeq(body, intail, ctx, m3)
			ctx1 := xaCtxRestoreCar(saved, rb)
			return xaEmit(
				alTail(rb),
				xaCgCondJmpdone(intail, ldone),
				label(lnxt),
				xaCgCaseChainLoop(alTail(cls), koff, ldone, intail, ctx1),
			)
		}
	}
}

// Validate distinct non-empty symbol keys (< 256 bytes) and track min/max name lengths for perfect-hash symbol `case` dispatch.
func xaSymcaseAddKeys(ks any, arm any, state any) any {
	if (ks == nil) {
		return state
	} else if (alHead(state) == nil) {
		return state
	} else {
		k := alHead(ks)
		if (symbolp(k) == nil) {
			return []any{nil, 0, 0, 0, nil, nil}
		} else {
			low := stringDowncase(alStr(k))
			slen := alLen(low)
			if ((slen < 1) || (slen >= 256)) {
				return []any{nil, 0, 0, 0, nil, nil}
			} else {
				cnt := nth(1, state)
				minlen := nth(2, state)
				maxlen := nth(3, state)
				kmap := nth(4, state)
				syms := nth(5, state)
				if alTruthy(xaSbHasP(low, kmap)) {
					return []any{nil, 0, 0, 0, nil, nil}
				} else {
					nkmap := xaSbPut(low, arm, kmap)
					nsyms := alCons(alCons(low, arm), syms)
					if alEqual(cnt, 0) {
						return xaSymcaseAddKeys(alTail(ks), arm, []any{true, 1, slen, slen, nkmap, nsyms})
					} else {
						nmin := func() any { if (slen < minlen) { return slen }; return minlen }()
						nmax := func() any { if (slen > maxlen) { return slen }; return maxlen }()
						return xaSymcaseAddKeys(alTail(ks), arm, []any{true, (cnt + 1), nmin, nmax, nkmap, nsyms})
					}
				}
			}
		}
	}
}

// Scan `case` clauses to verify all non-default arms are distinct symbols eligible for O(1) perfect-hash dispatch.
func xaCaseScanSym(cls any, arm any, state any, arms any, defbody any) any {
	if (cls == nil) {
		return []any{state, reverse(arms), defbody}
	} else if (alHead(state) == nil) {
		return []any{state, reverse(arms), defbody}
	} else {
		cl := alHead(cls)
		hd := alHead(cl)
		body := alTail(cl)
		if alTruthy(xaCaseIsDefHeadP(hd)) {
			return []any{state, reverse(arms), alCons(true, body)}
		} else if (hd == nil) {
			return []any{[]any{nil, 0, 0, 0, nil, nil}, reverse(arms), defbody}
		} else {
			ks := xaCaseNormDatums(hd)
			nstate := xaSymcaseAddKeys(ks, arm, state)
			return xaCaseScanSym(alTail(cls), (arm + 1), nstate, alCons(alCons(arm, body), arms), defbody)
		}
	}
}

// Sample a discriminating byte from a symbol name at index `sel` (`>=0` fixed offset, `-1` last byte, `-2` middle byte,
// `-3` second-to-last byte or `0` for 1-byte names, `<= -100` clamped offset `k = -100 - sel`: byte `min(k, len-1)`).
func xaSymcaseByteAt(s any, sel any) any {
	if (sel >= 0) {
		return alAt(s, sel)
	} else if alEqual(sel, -1) {
		return alAt(s, alWrap((alLen(s) - 1)))
	} else if alEqual(sel, -3) {
		if (alLen(s) < 2) {
			return 0
		} else {
			return alAt(s, alWrap((alLen(s) - 2)))
		}
	} else if (sel <= -100) {
		k := alWrap((-100 - sel))
		lst := alWrap((alLen(s) - 1))
		return alAt(s, func() any { if (k < lst) { return k }; return lst }())
	} else {
		return alAt(s, alShr(alLen(s), 1))
	}
}

// Pack symbol length and up to two discriminating bytes into a compact integer hash pre-key.
func xaSymcaseKey(s any, sel1 any, sel2 any) any {
	n := alLen(s)
	b1 := func() any { if (sel1 == nil) { return 0 }; return xaSymcaseByteAt(s, sel1) }()
	b2 := func() any { if (sel2 == nil) { return 0 }; return xaSymcaseByteAt(s, sel2) }()
	return alWrap((alWrap(alShl(n, 16)) + alWrap((alWrap(alShl(b1, 8)) + b2))))
}

// Build candidate byte-offset selectors `0..lim-1` plus `-1` (last byte) and `-2` (midpoint) for symbol discrimination.
func xaSymcaseCandsLoop(cur any, lim any, acc any) any {
	if (cur >= lim) {
		return reverse(alCons(-2, alCons(-1, acc)))
	} else {
		return xaSymcaseCandsLoop((cur + 1), lim, alCons(cur, acc))
	}
}

// Append clamped selectors (`-100 - k`) for offsets `k` in `cur..lim-1`, which only some (longer) names reach, so
// sets mixing short and long names (e.g. `+` with `map-get`/`map-put`) can still be told apart.
func xaSymcaseClampCandsLoop(cur any, lim any, acc any) any {
	if (cur >= lim) {
		return reverse(acc)
	} else {
		return xaSymcaseClampCandsLoop((cur + 1), lim, alCons((-100 - cur), acc))
	}
}

// Search selector triples `a < b < c` drawn in order from `cs` for a collision-free 3-byte pre-key; nil if none.
func xaSymcaseFindSels3(syms any, c1 any, c2 any, c3 any) any {
	if (c1 == nil) {
		return nil
	} else if ((c2 == nil) || (alTail(c2) == nil)) {
		if (alTail(c1) == nil) {
			return nil
		} else {
			return xaSymcaseFindSels3(
				syms,
				alTail(c1),
				alTail(alTail(c1)),
				func() any { if pairp(alTail(alTail(c1))) { return alTail(alTail(alTail(c1))) }; return nil }(),
			)
		}
	} else if (c3 == nil) {
		return xaSymcaseFindSels3(syms, c1, alTail(c2), alTail(alTail(c2)))
	} else {
		r := xaSymcasePairKeys3(syms, alHead(c1), alHead(c2), alHead(c3), nil, nil)
		if ((r == nil) == nil) {
			return []any{alHead(c1), alHead(c2), alHead(c3), r}
		} else {
			return xaSymcaseFindSels3(syms, c1, c2, alTail(c3))
		}
	}
}

// Take at most `n` leading items of `xs` (bounds the selector-triple search).
func xaSymcaseTake(xs any, n any, acc any) any {
	if ((xs == nil) || (n <= 0)) {
		return reverse(acc)
	} else {
		return xaSymcaseTake(alTail(xs), (n - 1), alCons(alHead(xs), acc))
	}
}

// Test whether a 1- or 2-byte selector pair assigns a unique pre-key to every symbol in the `case`.
func xaSymcasePairKeys(syms any, sel1 any, sel2 any, seen any, acc any) any {
	if (syms == nil) {
		return reverse(acc)
	} else {
		it := alHead(syms)
		k := xaSymcaseKey(alHead(it), sel1, sel2)
		kstr := alStr(k)
		if alTruthy(xaSbHasP(kstr, seen)) {
			return nil
		} else {
			return xaSymcasePairKeys(
				alTail(syms),
				sel1,
				sel2,
				xaSbPut(kstr, true, seen),
				alCons(alCons(k, it), acc),
			)
		}
	}
}

// Search pairs of byte-offset selectors for a collision-free symbol pre-key.
func xaSymcaseFindSels2(syms any, c1 any, rem2 any, allc any) any {
	if (c1 == nil) {
		return nil
	} else if (rem2 == nil) {
		nx := alTail(c1)
		if ((nx == nil) || (alTail(nx) == nil)) {
			return nil
		} else {
			return xaSymcaseFindSels2(syms, nx, alTail(nx), allc)
		}
	} else {
		res := xaSymcasePairKeys(syms, alHead(c1), alHead(rem2), nil, nil)
		if ((res == nil) == nil) {
			return []any{alHead(c1), alHead(rem2), res}
		} else {
			return xaSymcaseFindSels2(syms, c1, alTail(rem2), allc)
		}
	}
}

// Try single byte-offset selectors first before falling back to 2-byte selector pairs.
func xaSymcaseFindSels1(syms any, cands any, allc any) any {
	if (cands == nil) {
		return xaSymcaseFindSels2(
			syms,
			allc,
			func() any { if pairp(allc) { return alTail(allc) }; return nil }(),
			allc,
		)
	} else {
		res := xaSymcasePairKeys(syms, alHead(cands), nil, nil, nil)
		if ((res == nil) == nil) {
			return []any{alHead(cands), nil, res}
		} else {
			return xaSymcaseFindSels1(syms, alTail(cands), allc)
		}
	}
}

// Combine symbol length and three sampled bytes (`0`, mid, last) via shifts/XOR when 2 bytes cannot disambiguate all symbols.
func xaSymcaseKey3(s any, sel1 any, sel2 any, sel3 any) any {
	n := alLen(s)
	b1 := xaSymcaseByteAt(s, sel1)
	b2 := xaSymcaseByteAt(s, sel2)
	b3 := xaSymcaseByteAt(s, sel3)
	return (((alWrap(alShl(n, 18)) ^ alWrap(alShl(b1, 11))) ^ alWrap(alShl(b2, 5))) ^ b3)
}

// Verify that the 3-byte hash pre-key produces unique keys across all case symbols.
func xaSymcasePairKeys3(syms any, sel1 any, sel2 any, sel3 any, seen any, acc any) any {
	if (syms == nil) {
		return reverse(acc)
	} else {
		it := alHead(syms)
		k := xaSymcaseKey3(alHead(it), sel1, sel2, sel3)
		kstr := alStr(k)
		if alTruthy(xaSbHasP(kstr, seen)) {
			return nil
		} else {
			return xaSymcasePairKeys3(
				alTail(syms),
				sel1,
				sel2,
				sel3,
				xaSbPut(kstr, true, seen),
				alCons(alCons(k, it), acc),
			)
		}
	}
}

// Find the simplest collision-free byte-selector tuple (0, 1, 2, or 3 bytes) distinguishing all case symbols: in-range
// offsets first, then clamped offsets (`xa-symcase-byte-at`) up to `min(maxlen, 16)`, then a bounded triple search.
func xaSymcaseFindSels(syms any, minlen any, maxlen any) any {
	res0 := xaSymcasePairKeys(syms, nil, nil, nil, nil)
	if ((res0 == nil) == nil) {
		return []any{nil, nil, nil, res0}
	} else {
		lim := func() any { if (minlen < 16) { return minlen }; return 16 }()
		clim := func() any { if (maxlen < 16) { return maxlen }; return 16 }()
		cands := append(xaSymcaseCandsLoop(0, lim, nil), xaSymcaseClampCandsLoop(lim, clim, nil))
		r12 := xaSymcaseFindSels1(syms, cands, cands)
		if ((r12 == nil) == nil) {
			return []any{alHead(r12), nth(1, r12), nil, nth(2, r12)}
		} else {
			r3a := func() any { if ((minlen >= 1) && (maxlen <= 255)) { return xaSymcasePairKeys3(syms, 0, -3, -1, nil, nil) }; return nil }()
			if ((r3a == nil) == nil) {
				return []any{0, -3, -1, r3a}
			} else {
				r3 := xaSymcasePairKeys3(syms, 0, -2, -1, nil, nil)
				if ((r3 == nil) == nil) {
					return []any{0, -2, -1, r3}
				} else {
					tc := xaSymcaseTake(cands, 12, nil)
					return xaSymcaseFindSels3(
						syms,
						tc,
						alTail(tc),
						func() any { if pairp(alTail(tc)) { return alTail(alTail(tc)) }; return nil }(),
					)
				}
			}
		}
	}
}

// Round a count up to the next power of two (minimum 4) for perfect-hash table sizing.
func xaSymcaseNextPow2(n any, p any) any {
	if (p >= n) {
		return p
	} else {
		return xaSymcaseNextPow2(n, (p * 2))
	}
}

// Test whether `(key * mult >> sh) & mask` maps every symbol pre-key to a distinct hash-table slot.
func xaSymcaseTrySlots(klist any, mask any, mult any, sh any, smap any) any {
	if (klist == nil) {
		return smap
	} else {
		it := alHead(klist)
		key := alHead(it)
		slot := (alShr(alWrap((key * mult)), sh) & mask)
		sstr := alStr(slot)
		if alTruthy(xaSbHasP(sstr, smap)) {
			return nil
		} else {
			return xaSymcaseTrySlots(alTail(klist), mask, mult, sh, xaSbPut(sstr, alTail(it), smap))
		}
	}
}

// Search shift amounts for a collision-free multiplicative perfect hash with a given multiplier and table mask.
func xaSymcaseTryShifts(klist any, mask any, mult any, shifts any) any {
	if (shifts == nil) {
		return nil
	} else {
		sh := alHead(shifts)
		hit := xaSymcaseTrySlots(klist, mask, mult, sh, nil)
		if ((hit == nil) == nil) {
			return alCons(sh, hit)
		} else {
			return xaSymcaseTryShifts(klist, mask, mult, alTail(shifts))
		}
	}
}

// Search candidate hash multipliers for a collision-free slot mapping.
func xaSymcaseTryMults(klist any, mask any, mults any, shifts any) any {
	if (mults == nil) {
		return nil
	} else {
		mult := alHead(mults)
		hit := xaSymcaseTryShifts(klist, mask, mult, shifts)
		if ((hit == nil) == nil) {
			return alCons(mult, hit)
		} else {
			return xaSymcaseTryMults(klist, mask, alTail(mults), shifts)
		}
	}
}

// Search candidate power-of-two table sizes (up to 256) to find a minimal collision-free perfect hash.
func xaSymcaseTryMs(klist any, ms any, mults any, shifts any) any {
	if (ms == nil) {
		return nil
	} else {
		m := alHead(ms)
		hit := xaSymcaseTryMults(klist, (m - 1), mults, shifts)
		if ((hit == nil) == nil) {
			return []any{m, alHead(hit), alHead(alTail(hit)), alTail(alTail(hit))}
		} else {
			return xaSymcaseTryMs(klist, alTail(ms), mults, shifts)
		}
	}
}

// Solve an O(1) multiplicative perfect hash `(sel1, sel2, sel3, size, mult, shift, slotmap)` for a symbol `case`.
func xaSymcaseSolve(syms any, cnt any, minlen any, maxlen any) any {
	sels := xaSymcaseFindSels(syms, minlen, maxlen)
	if (sels == nil) {
		return nil
	} else {
		sel1 := alHead(sels)
		sel2 := nth(1, sels)
		sel3 := nth(2, sels)
		klist := nth(3, sels)
		m0 := xaSymcaseNextPow2(cnt, 4)
		m1 := func() any { if ((m0 * 2) < 256) { return (m0 * 2) }; return 256 }()
		m2 := func() any { if ((m0 * 4) < 256) { return (m0 * 4) }; return 256 }()
		ms := func() any {
			if alEqual(m0, 256) {
				return []any{256}
			} else if alEqual(m1, m2) {
				return []any{m0, m1}
			} else {
				return []any{m0, m1, m2}
			}
		}()
		s1 := []any{16, 8, 0, 12, 4, 20, 24, 28, 22, 18, 14, 10, 6, 2, 26, 30, 32, 34, 36}
		h1 := xaSymcaseTryMs(klist, ms, []any{1}, []any{0, 8, 16, 1, 2, 4, 12, 20})
		sol := func() any {
			if ((h1 == nil) == nil) {
				return h1
			} else {
				return xaSymcaseTryMs(
					klist,
					ms,
					[]any{
						1103515245,
						1664525,
						2147483629,
						1597334677,
						2050157723,
						1839767929,
						134775813,
						2000000033,
						1013904223,
						48271,
					},
					s1,
				)
			}
		}()
		if (sol == nil) {
			return nil
		} else {
			return []any{sel1, sel2, alHead(sol), nth(1, sol), nth(2, sol), nth(3, sol), sel3}
		}
	}
}

// Intern all symbol literals referenced by a symbol-`case` dispatch table and return their `xsym_*` label map.
func xaSymcaseInternAll(syms any, map_ any, mod any) any {
	if (syms == nil) {
		return alCons(map_, mod)
	} else {
		low := alHead(alHead(syms))
		pair := xaCmodInternSym(low, mod)
		slbl := xaObjSym("xsym_", alHead(pair), alTail(pair))
		return xaSymcaseInternAll(alTail(syms), xaSbPut(low, slbl, map_), alTail(pair))
	}
}

// Emit machine code loading one discriminating byte from a symbol's name string (rsi, length rcx) into `rdx`.
func xaSymcaseEmitLoadByte(sel any, mod any) any {
	if (sel >= 0) {
		return xaEmit(mod, movzxRm8(2, 6, (14 + sel)))
	} else if (sel <= -100) {
		k := (-100 - sel)
		lp := xaCmodLabel(".Lcsk", mod)
		lok := alHead(lp)
		return xaEmit(
			alTail(lp),
			leaRm(2, 1, -1),
			cmpRi(2, k),
			jcc("be", lok),
			movRi(2, k),
			label(lok),
			addRi(2, 14),
			movzxRx8(2, 6, 2),
		)
	} else if alEqual(sel, -1) {
		m1 := xaEmit(mod, leaRm(2, 1, 13))
		return xaEmit(m1, movzxRx8(2, 6, 2))
	} else if alEqual(sel, -3) {
		m1 := xaEmit(mod, leaRm(2, 1, 12))
		return xaEmit(m1, movzxRx8(2, 6, 2))
	} else {
		return xaEmit(mod, movRr(2, 1), shrRi(2, 1), addRi(2, 14), movzxRx8(2, 6, 2))
	}
}

// Emit instructions computing the packed length+bytes hash pre-key into `r10` matching `xa-symcase-key`/`xa-symcase-key3`.
func xaSymcaseEmitKeyBuild(sel1 any, sel2 any, sel3 any, mod any) any {
	if ((sel3 == nil) == nil) {
		return xaEmit(
			mod,
			movRr(10, 1),
			shlRi(10, 18),
			xaSymcaseEmitLoadByte(sel1),
			shlRi(2, 11),
			xorRr(10, 2),
			xaSymcaseEmitLoadByte(sel2),
			shlRi(2, 5),
			xorRr(10, 2),
			xaSymcaseEmitLoadByte(sel3),
			xorRr(10, 2),
		)
	} else {
		m1 := xaEmit(mod, movRr(10, 1))
		m2 := xaEmit(m1, shlRi(10, 16))
		m3 := func() any { if (sel1 == nil) { return m2 }; return xaEmit(m2, xaSymcaseEmitLoadByte(sel1), shlRi(2, 8), orRr(10, 2)) }()
		if (sel2 == nil) {
			return m3
		} else {
			mc := xaSymcaseEmitLoadByte(sel2, m3)
			return xaEmit(mc, orRr(10, 2))
		}
	}
}

// Emit the `.data` verification table of expected `xsym_*` addresses (or 0 for empty slots) for perfect-hash symbol `case`.
func xaSymcaseEmitSymtbl(cur any, lim any, smap any, symmap any, mod any) any {
	if (cur >= lim) {
		return mod
	} else {
		hit := xaSbGetVal(alStr(cur), smap)
		if (hit == nil) {
			return xaSymcaseEmitSymtbl((cur + 1), lim, smap, symmap, xaCmodEmitData([]any{46, 0}, mod))
		} else {
			slbl := xaSbGetVal(alHead(hit), symmap)
			return xaSymcaseEmitSymtbl((cur + 1), lim, smap, symmap, xaCmodEmitData([]any{47, slbl}, mod))
		}
	}
}

// Emit the `.data` jump-target table for a perfect-hash symbol `case`, pointing empty slots to the default label.
func xaSymcaseEmitJtbl(tid any, cur any, lim any, smap any, dlbl any, mod any) any {
	if (cur >= lim) {
		return mod
	} else {
		hit := xaSbGetVal(alStr(cur), smap)
		if (hit == nil) {
			return xaSymcaseEmitJtbl(tid, (cur + 1), lim, smap, dlbl, xaCmodEmitData([]any{47, dlbl}, mod))
		} else {
			arm := alTail(hit)
			albl := xaCat3(xaObjSym(".Lcta_", tid, mod), "_", alStr(arm))
			return xaSymcaseEmitJtbl(tid, (cur + 1), lim, smap, dlbl, xaCmodEmitData([]any{47, albl}, mod))
		}
	}
}

// Compile a symbol `case` (`4..128` symbols) into O(1) perfect-hash dispatch with exact interned-symbol pointer verification.
func xaCgCaseSymjtbl(keye any, minlen any, maxlen any, syms any, arms any, defbody any, sol any, intail any, ctx any, mod any) any {
	sel1 := nth(0, sol)
	sel2 := nth(1, sol)
	msz := nth(2, sol)
	mult := nth(3, sol)
	sh := nth(4, sol)
	smap := nth(5, sol)
	issym := alEqual(xaExprType(keye, ctx, mod), "sym")
	saved := xaFnctxXfcslot(ctx)
	sip := xaSymcaseInternAll(syms, nil, mod)
	symmap := alHead(sip)
	idp := xaCmodNextId(alTail(sip))
	tid := alHead(idp)
	m0 := alTail(idp)
	symlbl := xaObjSym(".Lcsy_", tid, m0)
	tlbl := xaObjSym(".Lctbl_", tid, m0)
	dlbl := xaObjSym(".Lctd_", tid, m0)
	ldp := xaCmodLabel(".Lce", m0)
	ldone := alHead(ldp)
	rk := xaCgExpr(keye, nil, ctx, alTail(ldp))
	ctx1 := xaCtxRestoreCar(saved, rk)
	m4 := func() any { if alTruthy(issym) { return alTail(rk) }; return xaEmit(alTail(rk), movRr(10, 0), andRi(10, 7), cmpRi(10, 3), jcc("ne", dlbl)) }()
	m5 := xaEmit(m4, movRm(6, 0, 5))
	m6 := xaEmit(m5, movRm(1, 6, 6))
	m7 := func() any { if alEqual(minlen, maxlen) { return xaEmit(m6, cmpRi(1, minlen), jcc("ne", dlbl)) }; return xaEmit(m6, cmpRi(1, minlen), jcc("b", dlbl), cmpRi(1, maxlen), jcc("a", dlbl)) }()
	m8 := xaSymcaseEmitKeyBuild(sel1, sel2, nth(6, sol), m7)
	m9 := func() any { if alEqual(mult, 1) { return m8 }; return xaEmit(m8, imulRri(10, 10, mult)) }()
	m10 := func() any { if alEqual(sh, 0) { return m9 }; return xaEmit(m9, shrRi(10, sh)) }()
	m11 := xaEmit(m10, andRi(10, (msz - 1)))
	m12 := xaEmit(m11, leaRip(6, symlbl))
	m13 := xaEmit(m12, movRx64(2, 6, 10))
	m14 := xaEmit(m13, testRr(2, 2))
	m15 := xaEmit(m14, jcc("e", dlbl))
	m16 := xaEmit(m15, movRm(2, 2, 0))
	m17 := xaEmit(m16, cmpRr(0, 2))
	m18 := xaEmit(m17, jcc("ne", dlbl))
	m19 := xaEmit(m18, leaRip(6, tlbl))
	m20 := xaEmit(m19, movRx64(2, 6, 10))
	m21 := xaEmit(m20, jmpR(2))
	md1 := xaCmodEmitData([]any{50}, m21)
	md2 := xaCmodEmitData([]any{0, symlbl}, md1)
	md3 := xaSymcaseEmitSymtbl(0, msz, smap, symmap, md2)
	md4 := xaCmodEmitData([]any{50}, md3)
	md5 := xaCmodEmitData([]any{0, tlbl}, md4)
	md6 := xaSymcaseEmitJtbl(tid, 0, msz, smap, dlbl, md5)
	ra := xaCaseEmitArms(arms, tid, ldone, intail, ctx1, md6)
	ctx2 := xaCtxRestoreCar(saved, ra)
	me1 := xaEmit(alTail(ra), label(dlbl))
	rd := xaCgCaseDefBody(defbody, intail, ctx2, me1)
	ctx3 := xaCtxRestoreCar(saved, rd)
	if alEqual(intail, true) {
		return alCons(ctx3, alTail(rd))
	} else {
		return alCons(ctx3, xaEmit(alTail(rd), label(ldone)))
	}
}

// Attempt to compile a `case` expression as an O(1) perfect-hash symbol jump table, returning `nil` if ineligible.
func xaCgCaseTrySym(keye any, cls any, intail any, ctx any, mod any) any {
	sc := xaCaseScanSym(cls, 0, []any{true, 0, 0, 0, nil, nil}, nil, nil)
	st := alHead(sc)
	ok := alHead(st)
	cnt := nth(1, st)
	if (alTruthy(ok) && (cnt >= 4) && (cnt <= 128)) {
		syms := reverse(nth(5, st))
		sol := xaSymcaseSolve(syms, cnt, nth(2, st), nth(3, st))
		if (sol == nil) {
			return nil
		} else {
			return xaCgCaseSymjtbl(
				keye,
				nth(2, st),
				nth(3, st),
				syms,
				nth(1, sc),
				nth(2, sc),
				sol,
				intail,
				ctx,
				mod,
			)
		}
	} else {
		return nil
	}
}

// Compile `(case key clause ...)` via dense integer jump table, perfect-hash symbol jump table, or sequential chain.
func xaCgCase(args any, intail any, ctx any, mod any) any {
	keye := alHead(args)
	cls := alTail(args)
	if (cls == nil) {
		return xaCgCaseEmpty(keye, intail, ctx, mod)
	} else {
		initst := []any{true, 0, 0, 0, nil}
		sc := xaCaseScanDense(cls, 0, initst, nil, nil)
		st := alHead(sc)
		ok := alHead(st)
		cnt := nth(1, st)
		mink := nth(2, st)
		maxk := nth(3, st)
		kmap := nth(4, st)
		span := ((maxk - mink) + 1)
		if (alTruthy(ok) && (cnt >= 4) && (span <= 256)) {
			return xaCgCaseJtbl(keye, mink, span, kmap, nth(1, sc), nth(2, sc), intail, ctx, mod)
		} else {
			sres := xaCgCaseTrySym(keye, cls, intail, ctx, mod)
			if ((sres == nil) == nil) {
				return sres
			} else {
				saved := xaFnctxXfcslot(ctx)
				sp := xaCtxAllocSlot(ctx)
				ks := alHead(sp)
				ctx1 := alTail(sp)
				koff := xaSlotOff(ks)
				rk := xaCgExpr(keye, nil, ctx1, mod)
				ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), rk)
				m1 := xaEmit(alTail(rk), movMr(5, koff, 0))
				lp := xaCmodLabel(".Lce", m1)
				ldone := alHead(lp)
				rc := xaCgCaseChainLoop(cls, koff, ldone, intail, ctx2, alTail(lp))
				ctx3 := xaCtxRestoreCar(saved, rc)
				if alEqual(intail, true) {
					return alCons(ctx3, alTail(rc))
				} else {
					m2 := xaEmit(alTail(rc), label(ldone))
					return alCons(ctx3, m2)
				}
			}
		}
	}
}

// Compile a clausal-less `(case key)` by evaluating `key` for side effects and returning `nil`.
func xaCgCaseEmpty(keye any, intail any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	rk := xaCgExpr(keye, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, rk)
	m1 := xaEmit(alTail(rk), movRi(0, 7))
	return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
}

// Emit a fused tag-5 + header-subtag conditional branch (matching raw structs 120/152 alongside boxed vec 104 for `vecp`).
func xaCgBranchTag5p(sub any, arg any, wanttrue any, lbl any, ctx any, mod any) any {
	fold := xaStaticTag5pFold(sub, arg, ctx, mod)
	if ((fold == nil) == nil) {
		return xaCgBranchConst(alEqual(fold, 1), wanttrue, lbl, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m0 := alTail(r1)
		if (wanttrue == nil) {
			return xaCgBranchTag5pFalse(sub, lbl, ctx1, m0)
		} else {
			lp := xaCmodLabel(".Lf", m0)
			lfail := alHead(lp)
			m1 := xaEmit(alTail(lp), leaRm(1, 0, -5))
			m2 := xaEmit(m1, testRi(1, 7))
			m3 := xaEmit(m2, jcc("ne", lfail))
			m4 := xaEmit(m3, movRm(1, 0, -5))
			if alEqual(sub, 104) {
				return alCons(ctx1, xaEmit(
					m4,
					movRr(2, 1),
					andRi(1, 232),
					cmpRi(1, 104),
					jcc("e", lbl),
					andRi(2, 248),
					cmpRi(2, 152),
					jcc("e", lbl),
					label(lfail),
				))
			} else {
				return alCons(ctx1, xaEmit(m4, andRi(1, 248), cmpRi(1, sub), jcc("e", lbl), label(lfail)))
			}
		}
	}
}

// Emit the jump-on-false path of a tag-5 + header-subtag branch check.
func xaCgBranchTag5pFalse(sub any, lbl any, ctx any, mod any) any {
	m1 := xaEmit(mod, leaRm(1, 0, -5))
	m2 := xaEmit(m1, testRi(1, 7))
	m3 := xaEmit(m2, jcc("ne", lbl))
	m4 := xaEmit(m3, movRm(1, 0, -5))
	if alEqual(sub, 104) {
		lp := xaCmodLabel(".Lok", m4)
		lok := alHead(lp)
		return alCons(ctx, xaEmit(
			xaEmit(alTail(lp), movRr(2, 1)),
			andRi(1, 232),
			cmpRi(1, 104),
			jcc("e", lok),
			andRi(2, 248),
			cmpRi(2, 152),
			jcc("ne", lbl),
			label(lok),
		))
	} else {
		return alCons(ctx, xaEmit(m4, andRi(1, 248), cmpRi(1, sub), jcc("ne", lbl)))
	}
}

// Compile a value-producing tag-5 heap-subtag predicate (`vecp`, `mapp`, `f64p`, etc.) with static folding and branchless `cmov`.
func xaCgInlineTag5p(sub any, arg any, intail any, ctx any, mod any) any {
	fold := xaStaticTag5pFold(sub, arg, ctx, mod)
	if ((fold == nil) == nil) {
		return xaCgEmitStaticBool(fold, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(arg, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		lp := xaCmodLabel(".Ld", alTail(r1))
		ldone := alHead(lp)
		m0 := xaEmit(alTail(lp), movRr(2, 0))
		m1 := xaEmit(m0, movRi(0, 7))
		m2 := xaEmit(m1, leaRm(1, 2, -5))
		m3 := xaEmit(m2, testRi(1, 7))
		m4 := xaEmit(m3, jcc("ne", ldone))
		m5 := xaEmit(m4, movRm(1, 2, -5))
		if alEqual(sub, 104) {
			lp2 := xaCmodLabel(".Lh", m5)
			lhit := alHead(lp2)
			return alCons(ctx1, xaEmit(
				xaEmit(alTail(lp2), andRi(1, 232)),
				cmpRi(1, 104),
				jcc("e", lhit),
				movRm(1, 2, -5),
				andRi(1, 248),
				cmpRi(1, 152),
				jcc("ne", ldone),
				label(lhit),
				movRrip(0, "rt_val_t"),
				label(ldone),
				xaFinishTail(intail, ctx1),
			))
		} else {
			return alCons(ctx1, xaEmit(
				m5,
				andRi(1, 248),
				cmpRi(1, sub),
				movRrip(1, "rt_val_t"),
				cmovcc("e", 0, 1),
				label(ldone),
				xaFinishTail(intail, ctx1),
			))
		}
	}
}

// Emit an inline tag-5 length load from object payload offset +3 with cold slow-path fallback.
func xaCgInlineTag5len(sub any, slowlbl any, arg any, intail any, ctx any, mod any) any {
	return xaCgInlineTag5lenOff(sub, 3, slowlbl, arg, intail, ctx, mod)
}

// Emit an inline tag-5 length load from a caller-specified payload offset (e.g., `+19` for `slice-len`) with cold fallback.
func xaCgInlineTag5lenOff(sub any, off any, slowlbl any, arg any, intail any, ctx any, mod any) any {
	at := xaExprType(arg, ctx, mod)
	isslice := (alEqual(sub, 200) && alEqual(at, "slice"))
	istag5 := (alEqual(sub, 104) && alEqual(at, "vec"))
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExpr(arg, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	if alTruthy(isslice) {
		return alCons(ctx1, xaEmit(xaEmit(alTail(r1), movRm(0, 0, off)), shlRi(0, 3), xaFinishTail(intail, ctx1)))
	} else {
		lp1 := xaCmodLabel(".Ls", alTail(r1))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		m0 := func() any { if alTruthy(istag5) { return alTail(lp2) }; return xaEmit(alTail(lp2), leaRm(1, 0, -5), testRi(1, 7), jcc("ne", lslow)) }()
		return alCons(ctx1, xaEmit(
			m0,
			movRm(1, 0, -5),
			andRi(1, 248),
			cmpRi(1, sub),
			jcc("ne", lslow),
			movRm(0, 0, off),
			shlRi(0, 3),
			label(ldone),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{1, 7, 0}),
			xaCmodEmitCold([]any{9, slowlbl}),
			xaCmodEmitCold([]any{7, ldone}),
			xaFinishTail(intail, ctx1),
		))
	}
}

// Emit a fixnum tag check on index register `rsi` unless statically proven a fixnum.
func xaCgVecrefIdxTag(isfix any, lslow any, mod any) any {
	if alTruthy(isfix) {
		return mod
	} else {
		m1 := xaEmit(mod, testRi(6, 7))
		return xaEmit(m1, jcc("ne", lslow))
	}
}

// Emit a tag-5 + boxed-vector subtag (104) check on `reg`, skipping tag-5 when `istag5` (`"vec"`) or all checks when `isvec`.
func xaCgVecrefTag5ChkEx(isvec any, istag5 any, reg any, lslow any, mod any) any {
	if alTruthy(isvec) {
		return mod
	} else if alTruthy(istag5) {
		return xaEmit(mod, movRm(1, reg, -5), andRi(1, 248), cmpRi(1, 104), jcc("ne", lslow))
	} else {
		return xaEmit(
			mod,
			leaRm(1, reg, -5),
			testRi(1, 7),
			jcc("ne", lslow),
			movRm(1, reg, -5),
			andRi(1, 248),
			cmpRi(1, 104),
			jcc("ne", lslow),
		)
	}
}

// Emit a tag-5 + boxed-vector subtag (104) check on `reg` unless statically proven a boxed vector.
func xaCgVecrefTag5Chk(isvec any, reg any, lslow any, mod any) any {
	return xaCgVecrefTag5ChkEx(isvec, nil, reg, lslow, mod)
}

// Compile `vec-ref` inline, specializing constant indices and eliding tag/bounds checks when proven by static types and BCE.
func xaCgInlineVecrefOver(args any, intail any, ctx any, mod any) any {
	vexpr := alHead(args)
	iexpr := nth(1, args)
	if (numberp(iexpr) && (iexpr >= 0) && (iexpr <= 1000000)) {
		return xaCgInlineVecrefConst(vexpr, iexpr, intail, ctx, mod)
	} else {
		vt := xaExprType(vexpr, ctx, mod)
		isvec := alOr(xaBoxedVecTypeP(vt, mod), func() any { return xaBceBvecP(vexpr, ctx, mod) })
		istag5 := alEqual(vt, "vec")
		ifix := xaExprFixnumP(iexpr, ctx, mod)
		inb := xaBceInboundsP(vexpr, iexpr, ctx, mod)
		pr := xaCgPairArgs(vexpr, iexpr, ctx, mod)
		ctx1 := alHead(pr)
		if (alTruthy(isvec) && alTruthy(ifix) && alTruthy(inb)) {
			return alCons(ctx1, xaEmit(
				xaEmit(alTail(pr), leaRm(2, 7, 11)),
				addRr(2, 6),
				movRm(0, 2, 0),
				xaFinishTail(intail, ctx1),
			))
		} else {
			lp1 := xaCmodLabel(".Ls", alTail(pr))
			lslow := alHead(lp1)
			lp2 := xaCmodLabel(".Ld", alTail(lp1))
			ldone := alHead(lp2)
			m7 := xaCgVecrefTag5ChkEx(isvec, istag5, 7, lslow, alTail(lp2))
			m8 := xaCgVecrefIdxTag(ifix, lslow, m7)
			return alCons(ctx1, xaEmit(
				func() any { if alTruthy(inb) { return m8 }; return xaEmit(m8, movRm(1, 7, 3), shlRi(1, 3), cmpRr(6, 1), jcc("ae", lslow)) }(),
				leaRm(2, 7, 11),
				addRr(2, 6),
				movRm(0, 2, 0),
				label(ldone),
				xaCmodEmitCold([]any{0, lslow}),
				xaCmodEmitCold([]any{9, "rt_b_vec_ref"}),
				xaCmodEmitCold([]any{7, ldone}),
				xaFinishTail(intail, ctx1),
			))
		}
	}
}

// Compile `vec-ref` with a non-negative constant index for ADT tags, raw/boxed structs, and BCE-verified vectors.
func xaCgInlineVecrefConst(vexpr any, idx any, intail any, ctx any, mod any) any {
	vt := xaExprType(vexpr, ctx, mod)
	nf := func() any { if stringp(vt) { return xaTypStructNf(vt, mod) }; return nil }()
	israw := func() any { if numberp(nf) { return xaRawF64StructP(vt, mod) }; return nil }()
	isi64raw := func() any { if numberp(nf) { return xaRawI64StructP(vt, mod) }; return nil }()
	if (alEqual(idx, 0) && alTruthy(xaAdtTypeP(vt, mod))) {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(vexpr, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), movRm(0, 0, 11))
		return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
	} else if (numberp(nf) && (idx >= 0) && (idx <= nf)) {
		if alTruthy(israw) {
			vloc := func() any { if (idx >= 1) { return xaVerifiedRawStructParamP(vexpr, 120, idx, ctx, mod) }; return nil }()
			if ((vloc == nil) == nil) {
				return xaCgRawVerifiedRef(vloc, 120, idx, intail, ctx, mod)
			} else {
				saved := xaFnctxXfcslot(ctx)
				r1 := xaCgExpr(vexpr, nil, ctx, mod)
				ctx1 := xaCtxRestoreCar(saved, r1)
				return xaCgRawCheckedRef(120, idx, intail, ctx1, alTail(r1))
			}
		} else if alTruthy(isi64raw) {
			vloc := func() any { if (idx >= 1) { return xaVerifiedRawStructParamP(vexpr, 152, idx, ctx, mod) }; return nil }()
			if ((vloc == nil) == nil) {
				return xaCgRawVerifiedRef(vloc, 152, idx, intail, ctx, mod)
			} else {
				saved := xaFnctxXfcslot(ctx)
				r1 := xaCgExpr(vexpr, nil, ctx, mod)
				ctx1 := xaCtxRestoreCar(saved, r1)
				return xaCgRawCheckedRef(152, idx, intail, ctx1, alTail(r1))
			}
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(vexpr, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaEmit(alTail(r1), movRm(0, 0, (11 + (idx * 8))))
			return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
		}
	} else {
		isvec := alOr(
			xaBceBvecP(vexpr, ctx, mod),
			func() any {
				return alAnd(
					(israw == nil),
					func() any {
						return alAnd(
							(isi64raw == nil),
							func() any {
								return alOr(xaAdtTypeP(vt, mod), func() any { return numberp(nf) })
							},
						)
					},
				)
			},
		)
		istag5 := alEqual(vt, "vec")
		inb := xaBceInboundsP(vexpr, idx, ctx, mod)
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(vexpr, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		i8 := (idx * 8)
		if (alTruthy(isvec) && alTruthy(inb)) {
			m11 := xaEmit(alTail(r1), movRm(0, 0, (11 + i8)))
			return alCons(ctx1, xaFinishTail(intail, ctx1, m11))
		} else {
			lp1 := xaCmodLabel(".Ls", alTail(r1))
			lslow := alHead(lp1)
			lp2 := xaCmodLabel(".Ld", alTail(lp1))
			ldone := alHead(lp2)
			m7 := xaCgVecrefTag5ChkEx(isvec, istag5, 0, lslow, alTail(lp2))
			return alCons(ctx1, xaEmit(
				func() any { if alTruthy(inb) { return m7 }; return xaEmit(m7, movRm(1, 0, 3), cmpRi(1, idx), jcc("be", lslow)) }(),
				movRm(0, 0, (11 + i8)),
				label(ldone),
				xaCmodEmitCold([]any{0, lslow}),
				xaCmodEmitCold([]any{1, 7, 0}),
				xaCmodEmitCold([]any{4, 6, i8}),
				xaCmodEmitCold([]any{9, "rt_b_vec_ref"}),
				xaCmodEmitCold([]any{7, ldone}),
				xaFinishTail(intail, ctx1),
			))
		}
	}
}

// Emit a string low-tag (2) check on `rdi` jumping to `lslow` unless statically known to be `str`.
func xaCgCcaStrChk(isstr any, lslow any, mod any) any {
	if alTruthy(isstr) {
		return mod
	} else {
		return xaEmit(mod, leaRm(1, 7, -2), testRi(1, 7), jcc("ne", lslow))
	}
}

// Emit a fixnum tag check on `rsi` jumping to `lslow` unless statically known to be a fixnum.
func xaCgCcaIdxChk(isidx any, lslow any, mod any) any {
	if alTruthy(isidx) {
		return mod
	} else {
		m1 := xaEmit(mod, testRi(6, 7))
		return xaEmit(m1, jcc("ne", lslow))
	}
}

// Compile `char-code-at` / `byte` inline with optional static type and BCE bounds-check elision.
func xaCgInlineCcaOver(args any, intail any, ctx any, mod any) any {
	isstr := alEqual(xaExprType(alHead(args), ctx, mod), "str")
	isidx := xaExprFixnumP(nth(1, args), ctx, mod)
	inb := xaBceInboundsP(alHead(args), nth(1, args), ctx, mod)
	pr := xaCgPairArgs(alHead(args), nth(1, args), ctx, mod)
	ctx1 := alHead(pr)
	if (alTruthy(isstr) && alTruthy(isidx) && alTruthy(inb)) {
		return alCons(ctx1, xaEmit(
			xaEmit(alTail(pr), movRr(1, 6)),
			sarRi(1, 3),
			leaRm(2, 7, 14),
			movzxRx8(0, 2, 1),
			shlRi(0, 3),
			xaFinishTail(intail, ctx1),
		))
	} else {
		lp1 := xaCmodLabel(".Ls", alTail(pr))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		m3 := xaCgCcaIdxChk(isidx, lslow, xaCgCcaStrChk(isstr, lslow, alTail(lp2)))
		m4 := xaEmit(m3, movRr(1, 6))
		m5 := xaEmit(m4, sarRi(1, 3))
		return alCons(ctx1, xaEmit(
			func() any { if alTruthy(inb) { return m5 }; return xaEmit(m5, movRm(2, 7, 6), cmpRr(1, 2), jcc("ae", lslow)) }(),
			leaRm(2, 7, 14),
			movzxRx8(0, 2, 1),
			shlRi(0, 3),
			label(ldone),
			xaCmodEmitCold([]any{0, lslow}),
			xaCmodEmitCold([]any{9, "rt_b_char_code_at"}),
			xaCmodEmitCold([]any{7, ldone}),
			xaFinishTail(intail, ctx1),
		))
	}
}

// Emit an `-O2` inline fast path for `bytes-skip-ws` handling 0 or 1 leading ASCII space without a runtime call.
func xaCgInlineBytesSkipWsOver(args any, intail any, ctx any, mod any) any {
	sexpr := alHead(args)
	iexpr := nth(1, args)
	isstr := alEqual(xaExprType(sexpr, ctx, mod), "str")
	isfix := xaExprFixnumP(iexpr, ctx, mod)
	pr := xaCgPairArgs(sexpr, iexpr, ctx, mod)
	ctx1 := alHead(pr)
	lp1 := xaCmodLabel(".Ls", alTail(pr))
	lslow := alHead(lp1)
	lp2 := xaCmodLabel(".Lr", alTail(lp1))
	lret0 := alHead(lp2)
	lp3 := xaCmodLabel(".Ld", alTail(lp2))
	ldone := alHead(lp3)
	__th_1 := lp3
	__th_2 := alTail(__th_1)
	__th_3 := xaCgCcaStrChk(isstr, lslow, __th_2)
	__th_4 := xaCgCcaIdxChk(isfix, lslow, __th_3)
	__th_5 := xaCmodEmit([]any{1, 1, 6}, __th_4)
	__th_6 := xaCmodEmit([]any{36, 1, 3}, __th_5)
	__th_7 := xaCmodEmit([]any{2, 2, 7, 6}, __th_6)
	__th_8 := xaCmodEmit([]any{22, 1, 2}, __th_7)
	__th_9 := xaCmodEmit([]any{5, "e", lret0}, __th_8)
	__th_10 := xaCmodEmit([]any{5, "a", lslow}, __th_9)
	__th_11 := xaCmodEmit([]any{14, 11, 7, 14}, __th_10)
	__th_12 := xaCmodEmit([]any{40, 0, 11, 1}, __th_11)
	__th_13 := xaCmodEmit([]any{10, 0, 32}, __th_12)
	__th_14 := xaCmodEmit([]any{5, "a", lret0}, __th_13)
	__th_15 := xaCmodEmit([]any{5, "ne", lslow}, __th_14)
	__th_16 := xaCmodEmit([]any{11, 1, 1}, __th_15)
	__th_17 := xaCmodEmit([]any{22, 1, 2}, __th_16)
	__th_18 := xaCmodEmit([]any{5, "a", lslow}, __th_17)
	__th_19 := xaCmodEmit([]any{5, "e", lslow}, __th_18)
	__th_20 := xaCmodEmit([]any{40, 0, 11, 1}, __th_19)
	__th_21 := xaCmodEmit([]any{10, 0, 32}, __th_20)
	__th_22 := xaCmodEmit([]any{5, "be", lslow}, __th_21)
	__th_23 := xaCmodEmit([]any{14, 0, 6, 8}, __th_22)
	__th_24 := xaCmodEmit([]any{7, ldone}, __th_23)
	__th_25 := xaCmodEmit([]any{0, lret0}, __th_24)
	__th_26 := xaCmodEmit([]any{1, 0, 6}, __th_25)
	__th_27 := xaCmodEmit([]any{0, ldone}, __th_26)
	__th_28 := xaCmodEmitCold([]any{0, lslow}, __th_27)
	__th_29 := xaCmodEmitCold([]any{9, "rt_b_bytes_skip_ws"}, __th_28)
	__th_30 := xaCmodEmitCold([]any{7, ldone}, __th_29)
	__th_31 := xaFinishTail(intail, ctx1, __th_30)
	return alCons(ctx1, __th_31)
}

// Emit direct-trap tag checks and bounds-checked inline load for `-O2` `bytes-u32-at` (0), `bytes-u64-at` (1), and `bytes-i64-at` (2).
func xaCgInlineBytesAtBody(width any, kind any, sreg any, ireg any, isstr any, isidx any, intail any, ctx any, mod any) any {
	m1 := func() any { if alTruthy(isstr) { return mod }; return xaEmit(mod, leaRm(1, sreg, -2), testRi(1, 7), jcc("ne", "rt_bytes_notstr")) }()
	m2 := func() any { if alTruthy(isidx) { return m1 }; return xaEmit(m1, testRi(ireg, 7), jcc("ne", "rt_prim_oob")) }()
	m3 := xaEmit(
		m2,
		movRr(1, ireg),
		sarRi(1, 3),
		movRm(2, sreg, 6),
		subRi(2, width),
		jcc("b", "rt_prim_oob"),
		cmpRr(1, 2),
		jcc("a", "rt_prim_oob"),
		leaRm(2, sreg, 14),
		addRr(2, 1),
	)
	if alEqual(kind, 0) {
		return alCons(ctx, xaEmit(m3, movRm32(0, 2, 0), shlRi(0, 3), xaFinishTail(intail, ctx)))
	} else if alEqual(kind, 1) {
		lp1 := xaCmodLabel(".Lu64b", m3)
		lcold := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		return alCons(ctx, xaEmit(
			alTail(lp2),
			movRm(0, 2, 0),
			movRr(1, 0),
			shrRi(1, 60),
			jcc("ne", lcold),
			shlRi(0, 3),
			label(ldone),
			xaCmodEmitCold([]any{0, lcold}),
			xaCmodEmitCold([]any{9, "rt_b_bytes_u64_at"}),
			xaCmodEmitCold([]any{7, ldone}),
			xaFinishTail(intail, ctx),
		))
	} else {
		lp := xaCmodLabel(".Ld", m3)
		ldone := alHead(lp)
		return alCons(ctx, xaEmit(alTail(lp), movRm(0, 2, 0), xaCgRawI64BoxRax(ldone), xaFinishTail(intail, ctx)))
	}
}

// Compile `-O2` `bytes-u32-at`, `bytes-u64-at`, and `bytes-i64-at` inline with zero-call bounds checks and cold BigInt boxing.
func xaCgInlineBytesAtOver(width any, kind any, args any, intail any, ctx any, mod any) any {
	sexpr := alHead(args)
	iexpr := nth(1, args)
	isstr := alEqual(xaExprType(sexpr, ctx, mod), "str")
	isidx := xaExprFixnumP(iexpr, ctx, mod)
	rs := func() any { if alEqual(kind, 0) { return xaCgRegAtom(sexpr, ctx) }; return nil }()
	ri := func() any { if alEqual(kind, 0) { return xaCgRegAtom(iexpr, ctx) }; return nil }()
	if (alEqual(kind, 0) &&
		(!(rs == nil)) &&
		numberp(iexpr) &&
		(iexpr >= 0) &&
		alTruthy(xaI32Fits((iexpr + 14)))) {
		m1 := func() any { if alTruthy(isstr) { return mod }; return xaEmit(mod, leaRm(1, rs, -2), testRi(1, 7), jcc("ne", "rt_bytes_notstr")) }()
		return alCons(ctx, xaEmit(
			m1,
			movRm(2, rs, 6),
			cmpRi(2, (iexpr + 4)),
			jcc("b", "rt_prim_oob"),
			movRm32(0, rs, (iexpr + 14)),
			shlRi(0, 3),
			xaFinishTail(intail, ctx),
		))
	} else if (((rs == nil) == nil) && ((ri == nil) == nil)) {
		return xaCgInlineBytesAtBody(width, kind, rs, ri, isstr, isidx, intail, ctx, mod)
	} else if (alEqual(kind, 0) && (!(rs == nil)) && alTruthy(xaAtomInP(iexpr, ctx))) {
		return xaCgInlineBytesAtBody(
			width,
			kind,
			rs,
			0,
			isstr,
			isidx,
			intail,
			ctx,
			xaEmitAtomInto(iexpr, 0, ctx, mod),
		)
	} else if (alEqual(kind, 0) && (!(rs == nil)) && alTruthy(xaCgCalleeSavedP(rs))) {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgExpr(iexpr, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return xaCgInlineBytesAtBody(width, kind, rs, 0, isstr, isidx, intail, ctx1, alTail(r1))
	} else {
		pr := xaCgPairArgs(sexpr, iexpr, ctx, mod)
		ctx1 := alHead(pr)
		return xaCgInlineBytesAtBody(width, kind, 7, 6, isstr, isidx, intail, ctx1, alTail(pr))
	}
}

// Emit a slice tag-5 + subtag-200 guard on `rdi` jumping to `rt_err_not_slice` unless statically typed `slice`.
func xaCgSlicerefTagChk(isslice any, mod any) any {
	if alTruthy(isslice) {
		return mod
	} else {
		return xaEmit(
			mod,
			movRr(0, 7),
			andRi(0, 7),
			cmpRi(0, 5),
			jcc("ne", "rt_err_not_slice"),
			movRm(0, 7, -5),
			andRi(0, 248),
			cmpRi(0, 200),
			jcc("ne", "rt_err_not_slice"),
		)
	}
}

// Emit a fixnum tag guard on `rsi` for `slice-ref` unless statically proven a fixnum.
func xaCgSlicerefIdxChk(isfix any, mod any) any {
	if alTruthy(isfix) {
		return mod
	} else {
		m1 := xaEmit(mod, testRi(6, 7))
		return xaEmit(m1, jcc("ne", "rt_prim_oob"))
	}
}

// Emit Python-style negative-index wraparound and underflow guard for `slice-ref` unless the index is a non-negative literal.
func xaCgSlicerefNegAdj(nonneglit any, mod any) any {
	if alTruthy(nonneglit) {
		return mod
	} else {
		lp := xaCmodLabel(".Lp", mod)
		lpos := alHead(lp)
		return xaEmit(
			xaEmit(alTail(lp), cmpRi(6, 0)),
			jcc("ge", lpos),
			addRr(6, 1),
			label(lpos),
			cmpRi(6, 0),
			jcc("l", "rt_prim_oob"),
		)
	}
}

// Compile `slice-ref` inline by reading the backing string, start offset, and slice length with full bounds checking.
func xaCgInlineSlicerefOver(args any, intail any, ctx any, mod any) any {
	slexpr := alHead(args)
	iexpr := nth(1, args)
	isslice := alEqual(xaExprType(slexpr, ctx, mod), "slice")
	isfix := xaExprFixnumP(iexpr, ctx, mod)
	nonneglit := alAnd(
		numberp(iexpr),
		func() any {
			return alAnd((iexpr >= 0), func() any { return xaFixnumFits(iexpr) })
		},
	)
	pr := xaCgPairArgs(slexpr, iexpr, ctx, mod)
	ctx1 := alHead(pr)
	__th_1 := pr
	__th_2 := alTail(__th_1)
	__th_3 := xaCgSlicerefTagChk(isslice, __th_2)
	__th_4 := xaCgSlicerefIdxChk(isfix, __th_3)
	__th_5 := xaCmodEmit([]any{36, 6, 3}, __th_4)
	__th_6 := xaCmodEmit([]any{2, 1, 7, 19}, __th_5)
	__th_7 := xaCgSlicerefNegAdj(nonneglit, __th_6)
	__th_8 := xaCmodEmit([]any{22, 6, 1}, __th_7)
	__th_9 := xaCmodEmit([]any{5, "ge", "rt_prim_oob"}, __th_8)
	__th_10 := xaCmodEmit([]any{2, 2, 7, 3}, __th_9)
	__th_11 := xaCmodEmit([]any{2, 1, 7, 11}, __th_10)
	__th_12 := xaCmodEmit([]any{14, 2, 2, 14}, __th_11)
	__th_13 := xaCmodEmit([]any{23, 2, 1}, __th_12)
	__th_14 := xaCmodEmit([]any{40, 0, 2, 6}, __th_13)
	__th_15 := xaCmodEmit([]any{34, 0, 3}, __th_14)
	__th_16 := xaFinishTail(intail, ctx1, __th_15)
	return alCons(ctx1, __th_16)
}

// Emit a fixnum low-tag check on one register jumping to `rt_err_not_num` unless statically proven a fixnum.
func xaCgChkFixReg(reg any, isfix any, mod any) any {
	if alTruthy(isfix) {
		return mod
	} else {
		m1 := xaEmit(mod, testRi(reg, 7))
		return xaEmit(m1, jcc("ne", "rt_err_not_num"))
	}
}

// Emit a combined fixnum tag check on `rdi` and `rsi` (`or` + `test`) skipping operands already proven fixnums.
func xaCgChkFix2(isf1 any, isf2 any, mod any) any {
	if (alTruthy(isf1) && alTruthy(isf2)) {
		return mod
	} else if alTruthy(isf1) {
		return xaCgChkFixReg(6, nil, mod)
	} else if alTruthy(isf2) {
		return xaCgChkFixReg(7, nil, mod)
	} else {
		return xaEmit(mod, movRr(0, 7), orRr(0, 6), testRi(0, 7), jcc("ne", "rt_err_not_num"))
	}
}

// Emit fixnum tag checks for binary ALU operands residing in `rax` (0) and `rsi` (6).
func xaCgChkFixAlu(isf1 any, isf2 any, mod any) any {
	if (alTruthy(isf1) && alTruthy(isf2)) {
		return mod
	} else if alTruthy(isf1) {
		return xaCgChkFixReg(6, nil, mod)
	} else if alTruthy(isf2) {
		return xaCgChkFixReg(0, nil, mod)
	} else {
		return xaEmit(mod, xaCgChkFixReg(0, nil), xaCgChkFixReg(6, nil))
	}
}

// Emit a fused branch for `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` with inline fixnum tag guards (erroring on non-fixnums).
func xaCgBranchFxCmp(cc any, e1 any, e2 any, wanttrue any, lbl any, ctx any, mod any) any {
	jccuse := xaPickCc(cc, wanttrue)
	if alTruthy(xaSmallFixImmP(e2)) {
		if alTruthy(xaExprFixnumP(e1, ctx, mod)) {
			return xaCgBranchCmpImmFast(jccuse, e1, e2, lbl, ctx, mod)
		} else if alTruthy(xaO2TypedI64vecrefP(e1, ctx, mod)) {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExprFx(e1, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			k8 := (e2 * 8)
			return alCons(ctx1, xaEmit(alTail(r1), cmpRi(0, k8), jcc(jccuse, lbl)))
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(e1, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m0 := xaCgChkFixReg(0, nil, alTail(r1))
			k8 := (e2 * 8)
			return alCons(ctx1, xaEmit(m0, cmpRi(0, k8), jcc(jccuse, lbl)))
		}
	} else {
		usefx1 := alAnd(xaAtomInP(e2, ctx), func() any { return xaO2TypedI64vecrefP(e1, ctx, mod) })
		usefx2 := xaO2TypedI64vecrefP(e2, ctx, mod)
		isf1 := alOr(xaExprFixnumP(e1, ctx, mod), func() any { return usefx1 })
		isf2 := alOr(xaExprFixnumP(e2, ctx, mod), func() any { return usefx2 })
		if (alTruthy(isf1) && alTruthy(isf2) && (usefx1 == nil) && (usefx2 == nil)) {
			return xaCgBranchCmpFast(jccuse, e1, e2, lbl, ctx, mod)
		} else {
			pr := xaCgPairArgsFx(e1, e2, ctx, mod)
			return alCons(alHead(pr), xaEmit(alTail(pr), xaCgChkFix2(isf1, isf2), cmpRr(7, 6), jcc(jccuse, lbl)))
		}
	}
}

// Compile value-producing `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` with inline tag checks and branchless `cmov`.
func xaCgInlineFxcmp(cc any, args any, intail any, ctx any, mod any) any {
	e1 := alHead(args)
	e2 := nth(1, args)
	if alTruthy(xaSmallFixImmP(e2)) {
		if alTruthy(xaExprFixnumP(e1, ctx, mod)) {
			return xaCgInlineCmpImmFast(cc, e1, e2, intail, ctx, mod)
		} else if alTruthy(xaO2TypedI64vecrefP(e1, ctx, mod)) {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExprFx(e1, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			k8 := (e2 * 8)
			return alCons(ctx1, xaEmit(alTail(r1), cmpRi(0, k8), xaEmitBoolCmov(cc), xaFinishTail(intail, ctx1)))
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(e1, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m0 := xaCgChkFixReg(0, nil, alTail(r1))
			k8 := (e2 * 8)
			return alCons(ctx1, xaEmit(m0, cmpRi(0, k8), xaEmitBoolCmov(cc), xaFinishTail(intail, ctx1)))
		}
	} else {
		usefx1 := alAnd(xaAtomInP(e2, ctx), func() any { return xaO2TypedI64vecrefP(e1, ctx, mod) })
		usefx2 := xaO2TypedI64vecrefP(e2, ctx, mod)
		isf1 := alOr(xaExprFixnumP(e1, ctx, mod), func() any { return usefx1 })
		isf2 := alOr(xaExprFixnumP(e2, ctx, mod), func() any { return usefx2 })
		if (alTruthy(isf1) && alTruthy(isf2) && (usefx1 == nil) && (usefx2 == nil)) {
			return xaCgInlineCmpFast(cc, e1, e2, intail, ctx, mod)
		} else {
			pr := xaCgPairArgsFx(e1, e2, ctx, mod)
			m0 := xaCgChkFix2(isf1, isf2, alTail(pr))
			m1 := xaEmit(m0, cmpRr(7, 6))
			m2 := xaEmitBoolCmov(cc, m1)
			return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m2))
		}
	}
}

// Compile unary `(fx- x)` inline with a fixnum tag check and wrapping `neg rax`.
func xaCgInlineFxnegOn(e1 any, intail any, ctx any, mod any) any {
	usefx1 := xaO2TypedI64vecrefP(e1, ctx, mod)
	isf1 := alOr(xaExprFixnumP(e1, ctx, mod), func() any { return usefx1 })
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExprFx(e1, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	__th_1 := r1
	__th_2 := alTail(__th_1)
	__th_3 := xaCgChkFixReg(0, isf1, __th_2)
	__th_4 := xaCmodEmit([]any{61, 0}, __th_3)
	__th_5 := xaFinishTail(intail, ctx1, __th_4)
	return alCons(ctx1, __th_5)
}

// Emit a binary fixnum ALU op (`add`/`sub`/`or`/`and`/`xor`) using direct reg-reg or reserved scratch-reg (`r10`/`r9`/`r11`) targeting when safe.
func xaCgInlineFxbinAlu(rrop any, comm any, e1 any, e2 any, intail any, ctx any, mod any) any {
	usefx1 := alAnd(xaAtomInP(e2, ctx), func() any { return xaO2TypedI64vecrefP(e1, ctx, mod) })
	usefx2 := xaO2TypedI64vecrefP(e2, ctx, mod)
	isf1 := alOr(xaExprFixnumP(e1, ctx, mod), func() any { return usefx1 })
	isf2 := alOr(xaExprFixnumP(e2, ctx, mod), func() any { return usefx2 })
	r1 := func() any { if alTruthy(comm) { return xaCgRegAtom(e1, ctx) }; return nil }()
	r2 := xaCgRegAtom(e2, ctx)
	if (((r2 == nil) == nil) &&
		(alTruthy(xaAtomInP(e1, ctx)) ||
			alTruthy(xaCgCalleeSavedP(r2)) ||
			(alTruthy(xaCmodO2P(mod)) && alTruthy(xaCgFxTreeP(e1, ctx, mod))))) {
		saved := xaFnctxXfcslot(ctx)
		ev := func() any {
			if alTruthy(xaAtomInP(e1, ctx)) {
				return alCons(ctx, xaEmitAtomInto(e1, 0, ctx, mod))
			} else {
				rr := xaCgExprFx(e1, ctx, mod)
				return alCons(xaCtxRestoreCar(saved, rr), alTail(rr))
			}
		}()
		ctx1 := alHead(ev)
		__th_1 := ev
		__th_2 := alTail(__th_1)
		__th_3 := xaCgChkFixReg(0, isf1, __th_2)
		__th_4 := xaCgChkFixReg(r2, isf2, __th_3)
		__th_5 := xaCmodEmit([]any{rrop, 0, r2}, __th_4)
		__th_6 := xaFinishTail(intail, ctx1, __th_5)
		return alCons(ctx1, __th_6)
	} else if (alTruthy(comm) &&
		((r1 == nil) == nil) &&
		(alTruthy(xaAtomInP(e2, ctx)) ||
			alTruthy(xaCgCalleeSavedP(r1)) ||
			(alTruthy(xaCmodO2P(mod)) && alTruthy(xaCgFxTreeP(e2, ctx, mod))))) {
		saved := xaFnctxXfcslot(ctx)
		ev := func() any {
			if alTruthy(xaAtomInP(e2, ctx)) {
				return alCons(ctx, xaEmitAtomInto(e2, 0, ctx, mod))
			} else {
				rr := xaCgExprFx(e2, ctx, mod)
				return alCons(xaCtxRestoreCar(saved, rr), alTail(rr))
			}
		}()
		ctx1 := alHead(ev)
		__th_1 := ev
		__th_2 := alTail(__th_1)
		__th_3 := xaCgChkFixReg(0, isf2, __th_2)
		__th_4 := xaCgChkFixReg(r1, isf1, __th_3)
		__th_5 := xaCmodEmit([]any{rrop, 0, r1}, __th_4)
		__th_6 := xaFinishTail(intail, ctx1, __th_5)
		return alCons(ctx1, __th_6)
	} else if (alTruthy(xaCmodO2P(mod)) &&
		(xaFnctxXfcleaf(ctx) == nil) &&
		(xaAtomInP(e1, ctx) == nil) &&
		(xaAtomInP(e2, ctx) == nil) &&
		(!(xaCgPickAluTreg(xaFnctxXfcenv(ctx)) == nil)) &&
		alTruthy(xaCgFxTreeP(e2, ctx, mod))) {
		treg := xaCgPickAluTreg(xaFnctxXfcenv(ctx))
		saved := xaFnctxXfcslot(ctx)
		r1ev := xaCgExpr(e1, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1ev)
		oldenv := xaFnctxXfcenv(ctx1)
		resctx := xaCtxReserveReg(ctx1, treg)
		m1 := xaEmit(alTail(r1ev), movRr(treg, 0))
		r2ev := xaCgExprFx(e2, resctx, m1)
		ctx2 := xaCtxWithEnv(xaCtxRestoreCar(saved, r2ev), oldenv)
		m2 := xaCgChkFixReg(0, isf2, xaCgChkFixReg(treg, xaExprFixnumP(e1, ctx, mod), alTail(r2ev)))
		m3 := func() any { if alTruthy(comm) { return xaCmodEmit([]any{rrop, 0, treg}, m2) }; return xaCmodEmit([]any{rrop, 0, 6}, xaEmit(xaEmit(m2, movRr(6, 0)), movRr(0, treg))) }()
		return alCons(ctx2, xaFinishTail(intail, ctx2, m3))
	} else {
		pr := xaCgPairArgsAluFx(e1, e2, ctx, mod)
		m0 := xaCgChkFixAlu(isf1, isf2, alTail(pr))
		m1 := xaCmodEmit([]any{rrop, 0, 6}, m0)
		return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m1))
	}
}

// Compile wrapping fixnum `fx+`/`fx-` inline, folding small immediate operands and eliding proven tag checks.
func xaCgInlineFxaddsub(rrop any, riop any, e1 any, e2 any, intail any, ctx any, mod any) any {
	if alTruthy(xaSmallFixImmP(e2)) {
		return xaCgInlineFxRiop(riop, e1, e2, intail, ctx, mod)
	} else if (alEqual(rrop, 23) && alTruthy(xaSmallFixImmP(e1))) {
		return xaCgInlineFxRiop(riop, e2, e1, intail, ctx, mod)
	} else {
		return xaCgInlineFxbinAlu(rrop, alEqual(rrop, 23), e1, e2, intail, ctx, mod)
	}
}

// Emit an immediate fixnum arithmetic or bitwise instruction (`add`/`sub`/`and`/`or`/`xor` with `k * 8`), eliding no-op 0.
func xaCgInlineFxRiop(riop any, e1 any, k any, intail any, ctx any, mod any) any {
	usefx1 := xaO2TypedI64vecrefP(e1, ctx, mod)
	isf1 := alOr(xaExprFixnumP(e1, ctx, mod), func() any { return usefx1 })
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExprFx(e1, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m0 := xaCgChkFixReg(0, isf1, alTail(r1))
	if (alEqual(k, 0) && (!(alEqual(riop, 31)))) {
		return alCons(ctx1, xaFinishTail(intail, ctx1, m0))
	} else {
		k8 := (k * 8)
		m1 := xaCmodEmit([]any{riop, 0, k8}, m0)
		return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
	}
}

// Compile `fxand`/`fxor`/`fxxor` inline on tagged fixnums (low 3 tag bits remain 0) with small-immediate specialization.
func xaCgInlineFxbit(rrop any, riop any, e1 any, e2 any, intail any, ctx any, mod any) any {
	if alTruthy(xaSmallFixImmP(e2)) {
		return xaCgInlineFxRiop(riop, e1, e2, intail, ctx, mod)
	} else if alTruthy(xaSmallFixImmP(e1)) {
		return xaCgInlineFxRiop(riop, e2, e1, intail, ctx, mod)
	} else {
		return xaCgInlineFxbinAlu(rrop, true, e1, e2, intail, ctx, mod)
	}
}

// Compile wrapping fixnum `fx*` inline, specializing constant factors or untagging one operand before `imul`.
func xaCgInlineFxmulOn(e1 any, e2 any, intail any, ctx any, mod any) any {
	if alTruthy(xaMulConstOkP(e2)) {
		return xaCgInlineFxmulConstOn(e1, e2, intail, ctx, mod)
	} else if alTruthy(xaMulConstOkP(e1)) {
		return xaCgInlineFxmulConstOn(e2, e1, intail, ctx, mod)
	} else {
		usefx1 := alAnd(xaAtomInP(e2, ctx), func() any { return xaO2TypedI64vecrefP(e1, ctx, mod) })
		usefx2 := xaO2TypedI64vecrefP(e2, ctx, mod)
		isf1 := alOr(xaExprFixnumP(e1, ctx, mod), func() any { return usefx1 })
		isf2 := alOr(xaExprFixnumP(e2, ctx, mod), func() any { return usefx2 })
		pr := xaCgPairArgsAluFx(e1, e2, ctx, mod)
		m0 := xaCgChkFixAlu(isf1, isf2, alTail(pr))
		m1 := xaEmit(m0, sarRi(0, 3))
		m2 := xaEmit(m1, imulRr(0, 6))
		return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m2))
	}
}

// Compile wrapping `fx*` by a constant using `0`/`1`/`-1`, power-of-two `shl`, `imul-rri`, or 64-bit `imul-rr`.
func xaCgInlineFxmulConstOn(e1 any, k any, intail any, ctx any, mod any) any {
	usefx1 := xaO2TypedI64vecrefP(e1, ctx, mod)
	isf1 := alOr(xaExprFixnumP(e1, ctx, mod), func() any { return usefx1 })
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExprFx(e1, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m0 := xaCgChkFixReg(0, isf1, alTail(r1))
	if alEqual(k, 1) {
		return alCons(ctx1, xaFinishTail(intail, ctx1, m0))
	} else if alEqual(k, 0) {
		return alCons(ctx1, xaFinishTail(intail, ctx1, xaEmit(m0, movRi(0, 0))))
	} else if alEqual(k, -1) {
		return alCons(ctx1, xaFinishTail(intail, ctx1, xaEmit(m0, negR(0))))
	} else {
		p2 := func() any { if (k > 0) { return xaPow2Exp(k) }; return nil }()
		if ((p2 == nil) == nil) {
			return alCons(ctx1, xaFinishTail(intail, ctx1, xaEmit(m0, shlRi(0, p2))))
		} else if alTruthy(xaI32Fits(k)) {
			return alCons(ctx1, xaFinishTail(intail, ctx1, xaEmit(m0, imulRri(0, 0, k))))
		} else {
			return alCons(ctx1, xaEmit(m0, movRi(1, k), imulRr(0, 1), xaFinishTail(intail, ctx1)))
		}
	}
}

// Compile `fx/` and `fxmod` inline via power-of-two shift/mask or magic-multiplier division, else calling `rt_b_fx_div`/`mod`.
func xaCgInlineFxdivmod(ismod any, e1 any, e2 any, intail any, ctx any, mod any) any {
	isf1 := xaExprFixnumP(e1, ctx, mod)
	p2 := xaPow2Exp(e2)
	if ((p2 == nil) == nil) {
		if alTruthy(isf1) {
			return xaCgDivmodPow2Fast(ismod, e1, e2, p2, intail, ctx, mod)
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(e1, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			__th_1 := r1
			__th_2 := alTail(__th_1)
			__th_3 := xaCgChkFixReg(0, nil, __th_2)
			__th_4 := xaCgDivmodPow2Body(ismod, e2, p2, __th_3)
			__th_5 := xaFinishTail(intail, ctx1, __th_4)
			return alCons(ctx1, __th_5)
		}
	} else if (numberp(e2) && (e2 >= 1) && (e2 <= 2147483647)) {
		if alTruthy(isf1) {
			return xaCgDivmodPosconstFast(ismod, e1, e2, intail, ctx, mod)
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgExpr(e1, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			__th_1 := r1
			__th_2 := alTail(__th_1)
			__th_3 := xaCgChkFixReg(0, nil, __th_2)
			__th_4 := xaCgDivmodPosconstBody(ismod, e2, __th_3)
			__th_5 := xaFinishTail(intail, ctx1, __th_4)
			return alCons(ctx1, __th_5)
		}
	} else if alTruthy(ismod) {
		return xaCgFixed2("rt_b_fx_mod", []any{e1, e2}, intail, ctx, mod)
	} else {
		return xaCgFixed2("rt_b_fx_div", []any{e1, e2}, intail, ctx, mod)
	}
}

// Compile `fxshl` inline via constant `shl` (mod 64) or variable `shl-rcl` (preserving 0 tag bits).
func xaCgInlineFxshlOn(e1 any, e2 any, intail any, ctx any, cmod any) any {
	if numberp(e2) {
		return xaCgInlineFxshlConstOn(e1, alMod(e2, 64), intail, ctx, cmod)
	} else {
		usefx1 := alAnd(xaAtomInP(e2, ctx), func() any { return xaO2TypedI64vecrefP(e1, ctx, cmod) })
		usefx2 := xaO2TypedI64vecrefP(e2, ctx, cmod)
		isf1 := alOr(xaExprFixnumP(e1, ctx, cmod), func() any { return usefx1 })
		isf2 := alOr(xaExprFixnumP(e2, ctx, cmod), func() any { return usefx2 })
		pr := xaCgPairArgsFx(e1, e2, ctx, cmod)
		m0 := xaCgChkFix2(isf1, isf2, alTail(pr))
		m1 := xaEmit(m0, movRr(1, 6))
		m2 := xaEmit(m1, sarRi(1, 3))
		m3 := xaEmit(m2, movRr(0, 7))
		m4 := xaEmit(m3, shlRcl(0))
		return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m4))
	}
}

// Emit a constant-shift `fxshl` on a tag-checked fixnum (no-op when shift is 0).
func xaCgInlineFxshlConstOn(e1 any, sh any, intail any, ctx any, mod any) any {
	usefx1 := xaO2TypedI64vecrefP(e1, ctx, mod)
	isf1 := alOr(xaExprFixnumP(e1, ctx, mod), func() any { return usefx1 })
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExprFx(e1, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m0 := xaCgChkFixReg(0, isf1, alTail(r1))
	if alEqual(sh, 0) {
		return alCons(ctx1, xaFinishTail(intail, ctx1, m0))
	} else {
		m1 := xaEmit(m0, shlRi(0, sh))
		return alCons(ctx1, xaFinishTail(intail, ctx1, m1))
	}
}

// Compile arithmetic `fxshr` inline via constant shift or variable untag-shift-retag sequence.
func xaCgInlineFxshrOn(e1 any, e2 any, intail any, ctx any, cmod any) any {
	if numberp(e2) {
		return xaCgInlineFxshrConstOn(e1, alMod(e2, 64), intail, ctx, cmod)
	} else {
		usefx1 := alAnd(xaAtomInP(e2, ctx), func() any { return xaO2TypedI64vecrefP(e1, ctx, cmod) })
		usefx2 := xaO2TypedI64vecrefP(e2, ctx, cmod)
		isf1 := alOr(xaExprFixnumP(e1, ctx, cmod), func() any { return usefx1 })
		isf2 := alOr(xaExprFixnumP(e2, ctx, cmod), func() any { return usefx2 })
		pr := xaCgPairArgsFx(e1, e2, ctx, cmod)
		m0 := xaCgChkFix2(isf1, isf2, alTail(pr))
		m1 := xaEmit(m0, movRr(1, 6))
		m2 := xaEmit(m1, sarRi(1, 3))
		m3 := xaEmit(m2, movRr(0, 7))
		m4 := xaEmit(m3, sarRi(0, 3))
		m5 := xaEmit(m4, sarRcl(0))
		m6 := xaEmit(m5, shlRi(0, 3))
		return alCons(alHead(pr), xaFinishTail(intail, alHead(pr), m6))
	}
}

// Emit a constant arithmetic right shift on a fixnum using fast shift+mask when `sh <= 60`.
func xaCgInlineFxshrConstOn(e1 any, sh any, intail any, ctx any, mod any) any {
	usefx1 := xaO2TypedI64vecrefP(e1, ctx, mod)
	isf1 := alOr(xaExprFixnumP(e1, ctx, mod), func() any { return usefx1 })
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgExprFx(e1, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	m0 := xaCgChkFixReg(0, isf1, alTail(r1))
	if alEqual(sh, 0) {
		return alCons(ctx1, xaFinishTail(intail, ctx1, m0))
	} else if (sh <= 60) {
		return xaCgInlineFxshrFast(sh, ctx1, m0, intail)
	} else {
		return alCons(ctx1, xaEmit(m0, sarRi(0, 3), sarRi(0, sh), shlRi(0, 3), xaFinishTail(intail, ctx1)))
	}
}

// Fast path for `(fxshr x sh)` (`1 <= sh <= 60`): shift tagged fixnum directly and clear the low 3 tag bits.
func xaCgInlineFxshrFast(sh any, ctx any, mod any, intail any) any {
	return alCons(ctx, xaEmit(mod, sarRi(0, sh), andRi(0, -8), xaFinishTail(intail, ctx)))
}

// Check whether a parameter name is still marked true (loop-invariant) in the LICM AVL set.
func xaLicmInSetP(nm any, set any) any {
	hit := xaAvlGet(nm, set)
	return alAnd(((hit == nil) == nil), func() any { return alTail(hit) })
}

// Initialize the LICM candidate set with all non-mutable, non-boxed function parameters.
func xaLicmInvInit(pnames any, mset any, boxed any, acc any) any {
	if (pnames == nil) {
		return acc
	} else {
		pn := alHead(pnames)
		if ((xaAvlGet(pn, mset) == nil) && (xaAvlGet(pn, boxed) == nil)) {
			return xaLicmInvInit(alTail(pnames), mset, boxed, xaAvlPut(pn, true, acc))
		} else {
			return xaLicmInvInit(alTail(pnames), mset, boxed, acc)
		}
	}
}

// Remove any parameter from the LICM invariant set whose corresponding argument changes in a self-recursive call.
func xaLicmDropSelfArgs(args any, pnames any, shad any, cands any) any {
	if (pnames == nil) {
		return cands
	} else {
		pn := alHead(pnames)
		a := alHead(args)
		if (symbolp(a) && alEqual(alStr(a), pn) && (xaAvlGet(pn, shad) == nil)) {
			return xaLicmDropSelfArgs(alTail(args), alTail(pnames), shad, cands)
		} else {
			return xaLicmDropSelfArgs(alTail(args), alTail(pnames), shad, xaAvlPut(pn, nil, cands))
		}
	}
}

// Walk a function body to detect self-recursion and determine which parameters are passed unchanged on every self-call.
func xaLicmInvLoop(stk any, fname any, arity any, pnames any, hasTco any, cands any) any {
	if (stk == nil) {
		if alTruthy(hasTco) {
			return cands
		} else {
			return nil
		}
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		shad := alTail(top)
		if (pairp(expr) == nil) {
			return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaLicmInvLoop(xaPushExprsWith(shad, rem, expr), fname, arity, pnames, hasTco, cands)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands)
				} else if alEqual(hn, "let") {
					if (pairp(args) && pairp(alTail(args))) {
						bnds := alHead(args)
						s1 := xaPushLetRhss(bnds, shad, rem)
						nshad := xaSymSetAddList(xaLetBindNames(bnds, nil), shad)
						return xaLicmInvLoop(xaPushExprsWith(nshad, s1, alTail(args)), fname, arity, pnames, hasTco, cands)
					} else {
						return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands)
					}
				} else if alEqual(hn, "let*") {
					if (pairp(args) && pairp(alTail(args))) {
						res := xaO2OrdPushLetstar(alHead(args), shad, rem)
						return xaLicmInvLoop(
							xaPushExprsWith(alHead(res), alTail(res), alTail(args)),
							fname,
							arity,
							pnames,
							hasTco,
							cands,
						)
					} else {
						return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands)
					}
				} else if alEqual(hn, "mv-let") {
					if (pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
						s1 := alCons(alCons(nth(1, args), shad), rem)
						nshad := xaSymSetAddList(alHead(args), shad)
						return xaLicmInvLoop(
							xaPushExprsWith(nshad, s1, alTail(alTail(args))),
							fname,
							arity,
							pnames,
							hasTco,
							cands,
						)
					} else {
						return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands)
					}
				} else if alEqual(hn, "lambda") {
					if pairp(args) {
						nshad := xaSymSetAddList(alHead(args), shad)
						return xaLicmInvLoop(xaPushExprsWith(nshad, rem, alTail(args)), fname, arity, pnames, hasTco, cands)
					} else {
						return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands)
					}
				} else if alEqual(hn, "case") {
					if pairp(args) {
						return xaLicmInvLoop(
							alCons(alCons(alHead(args), shad), xaPushCaseClauses(alTail(args), shad, rem)),
							fname,
							arity,
							pnames,
							hasTco,
							cands,
						)
					} else {
						return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands)
					}
				} else if alEqual(hn, "cond") {
					return xaLicmInvLoop(xaPushCondClauses(args, shad, rem), fname, arity, pnames, hasTco, cands)
				} else if alEqual(hn, "__xa_setq") {
					if (pairp(args) && pairp(alTail(args))) {
						return xaLicmInvLoop(alCons(alCons(nth(1, args), shad), rem), fname, arity, pnames, hasTco, cands)
					} else {
						return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands)
					}
				} else if (alEqual(hn, fname) && (xaAvlGet(hn, shad) == nil) && alEqual(xaListLen(args), arity)) {
					nc := xaLicmDropSelfArgs(args, pnames, shad, cands)
					return xaLicmInvLoop(xaPushExprsWith(shad, rem, args), fname, arity, pnames, true, nc)
				} else {
					return xaLicmInvLoop(xaPushExprsWith(shad, rem, args), fname, arity, pnames, hasTco, cands)
				}
			}
		}
	}
}

// Identify the set of loop-invariant parameters for a self-TCO function eligible for `-O2` LICM hoisting.
func xaLicmInvParams(fname any, pnames any, mset any, boxed any, body any) any {
	init := xaLicmInvInit(pnames, mset, boxed, nil)
	if (init == nil) {
		return nil
	} else {
		return xaLicmInvLoop(xaPushExprsWith(nil, nil, body), fname, xaListLen(pnames), pnames, nil, init)
	}
}

// Verify an integer subexpression inside an `f64` LICM candidate uses only invariant fixnums and trap-free `fx*` ops.
func xaLicmSafeFixLoop(wl any, invset any, shad any, ctx any, mod any) any {
	if (wl == nil) {
		return true
	} else {
		expr := alHead(wl)
		rem := alTail(wl)
		if numberp(expr) {
			if alTruthy(xaFixnumFits(expr)) {
				return xaLicmSafeFixLoop(rem, invset, shad, ctx, mod)
			} else {
				return nil
			}
		} else if symbolp(expr) {
			nm := alStr(expr)
			if ((xaAvlGet(nm, shad) == nil) &&
				alTruthy(xaLicmInSetP(nm, invset)) &&
				alEqual(xaLexLookup(nm, xaFnctxXfcfix(ctx)), 1)) {
				return xaLicmSafeFixLoop(rem, invset, shad, ctx, mod)
			} else {
				return nil
			}
		} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			if ((!(xaAvlGet(hn, shad) == nil)) || (xaUnshadowedBuiltinP(hn, ctx, mod) == nil)) {
				return nil
			} else {
				args := alTail(expr)
				argc := xaListLen(args)
				if (alEqual(argc, 1) && alEqual(hn, "fx-")) {
					return xaLicmSafeFixLoop(alCons(alHead(args), rem), invset, shad, ctx, mod)
				} else if (alEqual(argc, 2) &&
					(alEqual(hn, "fx+") ||
						alEqual(hn, "fx-") ||
						alEqual(hn, "fx*") ||
						alEqual(hn, "fxand") ||
						alEqual(hn, "fxor") ||
						alEqual(hn, "fxxor") ||
						alEqual(hn, "fxshl") ||
						alEqual(hn, "fxshr"))) {
					return xaLicmSafeFixLoop(alCons(alHead(args), alCons(nth(1, args), rem)), invset, shad, ctx, mod)
				} else {
					return nil
				}
			}
		}
	}
}

// Check whether an expression is a trap-free field read from a loop-invariant, entry-verified raw `f64` struct parameter.
func xaLicmVerifiedF64AccP(hname any, args any, invset any, shad any, ctx any, mod any) any {
	argc := xaListLen(args)
	if (alEqual(argc, 1) && (xaAvlGet(hname, shad) == nil)) {
		accCi := func() any { if (xaUnshadowedBuiltinP(hname, ctx, mod) == nil) { return xaF64StructAccIdx(hname, args, ctx, mod) }; return nil }()
		if (pairp(accCi) && alEq(alHead(accCi), alSym("raw"))) {
			s := alHead(args)
			return alAnd(
				symbolp(s),
				func() any {
					return alAnd(
						(xaAvlGet(alStr(s), shad) == nil),
						func() any {
							return alAnd(
								xaLicmInSetP(alStr(s), invset),
								func() any {
									return ((xaVerifiedRawStructParamP(s, 120, alTail(accCi), ctx, mod) == nil) == nil)
								},
							)
						},
					)
				},
			)
		} else {
			return nil
		}
	} else if (alEqual(argc, 2) &&
		(alEqual(hname, "__xa_raw_f64_ref") ||
			((alEqual(hname, "vec-ref") || alEqual(hname, "at")) &&
				(xaAvlGet(hname, shad) == nil) &&
				alTruthy(xaUnshadowedBuiltinP(hname, ctx, mod))))) {
		s := alHead(args)
		return alAnd(
			symbolp(s),
			func() any {
				return alAnd(
					(xaAvlGet(alStr(s), shad) == nil),
					func() any {
						return alAnd(
							xaLicmInSetP(alStr(s), invset),
							func() any {
								return ((xaVerifiedRawStructParamP(s, 120, nth(1, args), ctx, mod) == nil) == nil)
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

// Verify an `f64` LICM candidate expression is completely trap-free and depends solely on loop-invariant parameters.
func xaLicmTrapfreeLoop(wl any, invset any, shad any, ctx any, mod any) any {
	if (wl == nil) {
		return true
	} else {
		it := alHead(wl)
		rem := alTail(wl)
		expr := alHead(it)
		depth := alTail(it)
		if (depth > 7) {
			return nil
		} else if symbolp(expr) {
			nm := alStr(expr)
			if ((xaAvlGet(nm, shad) == nil) &&
				alTruthy(xaLicmInSetP(nm, invset)) &&
				alEqual(xaLexLookup(nm, xaFnctxXfcfix(ctx)), "f64")) {
				return xaLicmTrapfreeLoop(rem, invset, shad, ctx, mod)
			} else {
				return nil
			}
		} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			args := alTail(expr)
			if alTruthy(xaLicmVerifiedF64AccP(hn, args, invset, shad, ctx, mod)) {
				return xaLicmTrapfreeLoop(rem, invset, shad, ctx, mod)
			} else if ((!(xaAvlGet(hn, shad) == nil)) || (xaUnshadowedBuiltinP(hn, ctx, mod) == nil)) {
				return nil
			} else {
				argc := xaListLen(args)
				if (alEqual(argc, 1) && alEqual(hn, "f64")) {
					if alTruthy(xaLicmSafeFixLoop([]any{alHead(args)}, invset, shad, ctx, mod)) {
						return xaLicmTrapfreeLoop(rem, invset, shad, ctx, mod)
					} else {
						return nil
					}
				} else if (alEqual(argc, 2) && (alEqual(hn, "f64+") || alEqual(hn, "f64-") || alEqual(hn, "f64*"))) {
					if (depth >= 7) {
						return nil
					} else {
						return xaLicmTrapfreeLoop(
							alCons(alCons(alHead(args), depth), alCons(alCons(nth(1, args), (depth + 1)), rem)),
							invset,
							shad,
							ctx,
							mod,
						)
					}
				} else if ((alEqual(hn, "+") || alEqual(hn, "-") || alEqual(hn, "*")) &&
					alTruthy(xaAllF64P(args, ctx, mod))) {
					if alEqual(argc, 2) {
						if (depth >= 7) {
							return nil
						} else {
							return xaLicmTrapfreeLoop(
								alCons(alCons(alHead(args), depth), alCons(alCons(nth(1, args), (depth + 1)), rem)),
								invset,
								shad,
								ctx,
								mod,
							)
						}
					} else if ((argc >= 3) && (alEqual(hn, "+") || alEqual(hn, "*"))) {
						fop := func() any { if alEqual(hn, "+") { return "f64+" }; return "f64*" }()
						if ((!(xaAvlGet(fop, shad) == nil)) || (xaUnshadowedBuiltinP(fop, ctx, mod) == nil)) {
							return nil
						} else {
							folded := xaF64LeftFold(alSym(fop), alHead(args), alTail(args))
							return xaLicmTrapfreeLoop(alCons(alCons(folded, depth), rem), invset, shad, ctx, mod)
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
}

// Gate checking whether an `f64` subexpression is trap-free, invariant, and unboxable into `xmm12..xmm15` for LICM.
func xaLicmHoistableP(expr any, invset any, shad any, ctx any, mod any) any {
	if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else if (!(alEqual(xaExprType(expr, ctx, mod), "f64"))) {
		return nil
	} else {
		return alAnd(
			xaLicmTrapfreeLoop([]any{alCons(expr, 0)}, invset, shad, ctx, mod),
			func() any {
				return xaF64UnboxableP(expr, ctx, mod, 0)
			},
		)
	}
}

// Check whether an expression is already present in the collected LICM candidate list.
func xaLicmCandHasP(expr any, cands any) any {
	if (cands == nil) {
		return nil
	} else if alEqual(expr, alHead(alHead(cands))) {
		return true
	} else {
		return xaLicmCandHasP(expr, alTail(cands))
	}
}

// Check whether an AST node is an unshadowed reference to a loop-invariant parameter of the current function.
func xaLicmInvParamP(e any, invset any, shad any, ctx any) any {
	if (symbolp(e) == nil) {
		return nil
	} else {
		nm := alStr(e)
		return alAnd(
			(xaAvlGet(nm, shad) == nil),
			func() any {
				return alAnd(
					xaLicmInSetP(nm, invset),
					func() any {
						return (((xaPnamesFindIdx(nm, xaFnctxXfcparams(ctx), 0) == nil) == nil) &&
							alEqual(xaEnvCountName(nm, xaFnctxXfcenv(ctx), 0), 1))
					},
				)
			},
		)
	}
}

// Verify a GPR fixnum LICM candidate uses only constants, invariant fixnum params, and trap-free wrapping `fx*` ops.
func xaLicmGprFixLoop(wl any, invset any, shad any, ctx any, mod any) any {
	if (wl == nil) {
		return true
	} else {
		it := alHead(wl)
		rem := alTail(wl)
		expr := alHead(it)
		depth := alTail(it)
		if (depth > 7) {
			return nil
		} else if numberp(expr) {
			if alTruthy(xaFixnumFits(expr)) {
				return xaLicmGprFixLoop(rem, invset, shad, ctx, mod)
			} else {
				return nil
			}
		} else if symbolp(expr) {
			if (alTruthy(xaLicmInvParamP(expr, invset, shad, ctx)) &&
				alEqual(xaLexLookup(alStr(expr), xaFnctxXfcfix(ctx)), 1)) {
				return xaLicmGprFixLoop(rem, invset, shad, ctx, mod)
			} else {
				return nil
			}
		} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			if ((!(xaAvlGet(hn, shad) == nil)) || (xaUnshadowedBuiltinP(hn, ctx, mod) == nil)) {
				return nil
			} else {
				args := alTail(expr)
				argc := xaListLen(args)
				if (alEqual(argc, 1) && alEqual(hn, "fx-")) {
					if (depth >= 7) {
						return nil
					} else {
						return xaLicmGprFixLoop(alCons(alCons(alHead(args), (depth + 1)), rem), invset, shad, ctx, mod)
					}
				} else if (alEqual(argc, 2) &&
					(alEqual(hn, "fx+") ||
						alEqual(hn, "fx-") ||
						alEqual(hn, "fx*") ||
						alEqual(hn, "fxand") ||
						alEqual(hn, "fxor") ||
						alEqual(hn, "fxxor") ||
						alEqual(hn, "fxshl") ||
						alEqual(hn, "fxshr"))) {
					if (depth >= 7) {
						return nil
					} else {
						return xaLicmGprFixLoop(
							alCons(alCons(alHead(args), (depth + 1)), alCons(alCons(nth(1, args), (depth + 1)), rem)),
							invset,
							shad,
							ctx,
							mod,
						)
					}
				} else {
					return nil
				}
			}
		}
	}
}

// Check whether a length call on a typed, loop-invariant container parameter is trap-free and hoistable into a GPR.
func xaLicmGprLenOkP(hn any, args any, invset any, shad any, ctx any, mod any, hasCfext any) any {
	if (!(alEqual(xaListLen(args), 1))) {
		return nil
	} else if ((!(xaAvlGet(hn, shad) == nil)) || (xaUnshadowedBuiltinP(hn, ctx, mod) == nil)) {
		return nil
	} else {
		p := alHead(args)
		if (xaLicmInvParamP(p, invset, shad, ctx) == nil) {
			return nil
		} else {
			pt := xaExprType(p, ctx, mod)
			if (!(alEqual(xaLexLookup(alStr(p), xaFnctxXfcfix(ctx)), pt))) {
				return nil
			} else if alEqual(hn, "string-length") {
				return alEqual(pt, "str")
			} else if alEqual(hn, "vec-len") {
				return alOr(xaBoxedVecTypeP(pt, mod), func() any { return (alEqual(pt, "vec") && (hasCfext == nil)) })
			} else if alEqual(hn, "i64-vec-len") {
				return alEqual(pt, "i64-vec")
			} else if alEqual(hn, "f32-vec-len") {
				return alEqual(pt, "f32-vec")
			} else if alEqual(hn, "i32-vec-len") {
				return alEqual(pt, "i32-vec")
			} else if alEqual(hn, "u8-vec-len") {
				return alEqual(pt, "u8-vec")
			} else if alEqual(hn, "f64-vec-len") {
				return (alEqual(pt, "f64-vec") && (hasCfext == nil))
			} else if alEqual(hn, "map-len") {
				return alEqual(pt, "map")
			} else if alEqual(hn, "slice-len") {
				return alEqual(pt, "slice")
			} else if alEqual(hn, "len") {
				return alOr(
					alEqual(pt, "str"),
					func() any {
						return alOr(
							xaBoxedVecTypeP(pt, mod),
							func() any {
								return (alEqual(pt, "i64-vec") ||
									alEqual(pt, "f32-vec") ||
									alEqual(pt, "i32-vec") ||
									alEqual(pt, "u8-vec") ||
									alEqual(pt, "map") ||
									alEqual(pt, "slice") ||
									((hasCfext == nil) && (alEqual(pt, "vec") || alEqual(pt, "f64-vec"))))
							},
						)
					},
				)
			} else {
				return nil
			}
		}
	}
}

// Match a 1-arg inlineable struct getter whose body is a trap-free `vec-ref`/`at` on a boxed struct for GPR LICM.
func xaLicmGprAccIdx(hn any, pt any, nf any, mod any) any {
	frec := xaSbGetVal(hn, xaCmodXcmfuns(mod))
	ihit := xaSbGet(hn, xaCmodXcminline(mod))
	if ((frec == nil) || (ihit == nil)) {
		return nil
	} else if ((nth(3, frec) == nil) ||
		(!(alEqual(nth(1, frec), 1))) ||
		alTruthy(xaFnNeedsRetGuardP(hn, mod)) ||
		alTruthy(xaFnReturnsRawI64P(hn, mod))) {
		return nil
	} else {
		fptypes := xaTypFnParams(hn, mod)
		if ((fptypes == nil) || (!(alEqual(alHead(fptypes), pt)))) {
			return nil
		} else {
			fparams := nth(2, frec)
			fbody := nth(3, frec)
			if ((!(alEqual(xaListLen(fparams), 1))) || (pairp(fbody) == nil) || (!(alTail(fbody) == nil))) {
				return nil
			} else {
				fpname := alStr(alHead(fparams))
				e := alHead(fbody)
				if ((pairp(e) == nil) || (symbolp(alHead(e)) == nil) || (!(alEqual(xaListLen(alTail(e)), 2)))) {
					return nil
				} else {
					bhn := alStr(alHead(e))
					bargs := alTail(e)
					if ((alEqual(bhn, "vec-ref") || alEqual(bhn, "at")) &&
						(!(alEqual(bhn, fpname))) &&
						(xaSbHasP(bhn, xaCmodXcmfuns(mod)) == nil) &&
						symbolp(alHead(bargs)) &&
						alEqual(alStr(alHead(bargs)), fpname)) {
						idx := nth(1, bargs)
						if (numberp(idx) && (idx >= 0) && (idx <= nf)) {
							return idx
						} else {
							return nil
						}
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Check whether a constant field read or getter call on a typed, loop-invariant boxed struct is hoistable into a GPR.
func xaLicmGprStructRefOkP(hn any, args any, invset any, shad any, ctx any, mod any) any {
	argc := xaListLen(args)
	if (alEqual(argc, 2) && (alEqual(hn, "vec-ref") || alEqual(hn, "at"))) {
		if ((!(xaAvlGet(hn, shad) == nil)) || (xaUnshadowedBuiltinP(hn, ctx, mod) == nil)) {
			return nil
		} else {
			p := alHead(args)
			idx := nth(1, args)
			if ((xaLicmInvParamP(p, invset, shad, ctx) == nil) || (numberp(idx) == nil)) {
				return nil
			} else {
				pt := xaExprType(p, ctx, mod)
				if ((stringp(pt) == nil) || (!(alEqual(xaLexLookup(alStr(p), xaFnctxXfcfix(ctx)), pt)))) {
					return nil
				} else {
					nf := xaTypStructNf(pt, mod)
					return (numberp(nf) &&
						(xaRawStructP(pt, mod) == nil) &&
						(xaAdtTypeP(pt, mod) == nil) &&
						(idx >= 0) &&
						(idx <= nf))
				}
			}
		}
	} else if (alEqual(argc, 1) &&
		(xaAvlGet(hn, shad) == nil) &&
		(xaLexLookup(hn, xaFnctxXfcenv(ctx)) == nil) &&
		(xaBuiltinInfo(hn) == nil)) {
		p := alHead(args)
		if (xaLicmInvParamP(p, invset, shad, ctx) == nil) {
			return nil
		} else {
			pt := xaExprType(p, ctx, mod)
			if ((stringp(pt) == nil) || (!(alEqual(xaLexLookup(alStr(p), xaFnctxXfcfix(ctx)), pt)))) {
				return nil
			} else {
				nf := xaTypStructNf(pt, mod)
				if ((numberp(nf) == nil) || alTruthy(xaRawStructP(pt, mod)) || alTruthy(xaAdtTypeP(pt, mod))) {
					return nil
				} else {
					return (!(xaLicmGprAccIdx(hn, pt, nf, mod) == nil))
				}
			}
		}
	} else {
		return nil
	}
}

// Check whether an argument to a pure hoistable call is a loop-invariant parameter or a compile-time literal.
func xaLicmArgInvOrLitP(a any, invset any, shad any, ctx any) any {
	if alTruthy(xaLicmInvParamP(a, invset, shad, ctx)) {
		return true
	} else if (numberp(a) && alTruthy(xaFixnumFits(a))) {
		return true
	} else if ((a == nil) || stringp(a)) {
		return true
	} else if symbolp(a) {
		nm := alStr(a)
		return ((alEqual(nm, "nil") || alEqual(nm, "t")) &&
			(xaAvlGet(nm, shad) == nil) &&
			(xaLexLookup(nm, xaFnctxXfcenv(ctx)) == nil))
	} else {
		return (pairp(a) &&
			symbolp(alHead(a)) &&
			alEqual(alStr(alHead(a)), "quote") &&
			pairp(alTail(a)) &&
			(alTail(alTail(a)) == nil))
	}
}

// Check that every argument in a list is a loop-invariant parameter or literal for LICM pure-call hoisting.
func xaLicmArgsInvOrLitP(args any, invset any, shad any, ctx any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xaLicmArgInvOrLitP(alHead(args), invset, shad, ctx)) {
		return xaLicmArgsInvOrLitP(alTail(args), invset, shad, ctx)
	} else {
		return nil
	}
}

// Check whether an expression is an unquoted or quoted integer literal that fits in a tagged fixnum.
func xaLicmFixnumLitP(a any) any {
	if numberp(a) {
		return xaFixnumFits(a)
	} else {
		return alAnd(
			pairp(a),
			func() any {
				return alAnd(
					symbolp(alHead(a)),
					func() any {
						return alAnd(
							alEqual(alStr(alHead(a)), "quote"),
							func() any {
								return alAnd(
									pairp(alTail(a)),
									func() any {
										return alAnd(
											(alTail(alTail(a)) == nil),
											func() any {
												return alAnd(numberp(nth(1, a)), func() any { return xaFixnumFits(nth(1, a)) })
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

// Verify an argument to a hoistable pure call is either a fixnum literal or an unshadowed fixnum-typed local.
func xaLicmVerifiedFixnumArgP(a any, shad any, ctx any) any {
	if alTruthy(xaLicmFixnumLitP(a)) {
		return true
	} else if symbolp(a) {
		nm := alStr(a)
		return ((xaAvlGet(nm, shad) == nil) &&
			(!(xaLexLookup(nm, xaFnctxXfcenv(ctx)) == nil)) &&
			alEqual(xaLexLookup(nm, xaFnctxXfcfix(ctx)), 1))
	} else {
		return nil
	}
}

// Match a quoted datum against a callee parameter's declared type (`list`, `str`, `sym`, `pair`) for LICM safety.
func xaLicmQvalMatchesPtypeP(qv any, pt any) any {
	if (qv == nil) {
		return alEqual(pt, "list")
	} else if stringp(qv) {
		return alEqual(pt, "str")
	} else if symbolp(qv) {
		return alEqual(pt, "sym")
	} else if pairp(qv) {
		return (alEqual(pt, "pair") || alEqual(pt, "list"))
	} else {
		return nil
	}
}

// Check whether a local variable's static type satisfies a callee parameter's declared type (handling `vec`/`list` subtypes).
func xaLicmLocalTypeMatchesP(lt any, pt any, mod any) any {
	if alEqual(lt, pt) {
		return true
	} else if alEqual(pt, "vec") {
		return alOr(xaBoxedVecTypeP(lt, mod), func() any { return xaRawStructP(lt, mod) })
	} else if alEqual(pt, "list") {
		return alEqual(lt, "pair")
	} else {
		return nil
	}
}

// Verify a call argument statically satisfies a callee parameter type so a hoisted total call cannot fail entry guards.
func xaLicmArgMatchesPtypeP(arg any, pt any, shad any, ctx any, mod any) any {
	if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
		return true
	} else if alEqual(pt, 1) {
		return xaLicmVerifiedFixnumArgP(arg, shad, ctx)
	} else if (stringp(pt) == nil) {
		return nil
	} else if (arg == nil) {
		return alEqual(pt, "list")
	} else if stringp(arg) {
		return alEqual(pt, "str")
	} else if symbolp(arg) {
		nm := alStr(arg)
		if (alEqual(nm, "nil") &&
			(xaAvlGet(nm, shad) == nil) &&
			(xaLexLookup(nm, xaFnctxXfcenv(ctx)) == nil)) {
			return alEqual(pt, "list")
		} else {
			return alAnd(
				(xaAvlGet(nm, shad) == nil),
				func() any {
					return alAnd(
						(!(xaLexLookup(nm, xaFnctxXfcenv(ctx)) == nil)),
						func() any {
							return xaLicmLocalTypeMatchesP(xaLexLookup(nm, xaFnctxXfcfix(ctx)), pt, mod)
						},
					)
				},
			)
		}
	} else if (pairp(arg) && symbolp(alHead(arg))) {
		hn := alStr(alHead(arg))
		if alEqual(hn, "__xa_vec_lit") {
			return alEqual(pt, "vec")
		} else if (alEqual(hn, "quote") && pairp(alTail(arg)) && (alTail(alTail(arg)) == nil)) {
			return xaLicmQvalMatchesPtypeP(nth(1, arg), pt)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Verify every argument of a candidate pure call satisfies the callee's declared parameter types.
func xaLicmCallArgsMatchPtypesP(args any, ptypes any, shad any, ctx any, mod any) any {
	if (args == nil) {
		return true
	} else {
		pt := func() any { if (ptypes == nil) { return 0 }; return alHead(ptypes) }()
		rpt := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		if alTruthy(xaLicmArgMatchesPtypeP(alHead(args), pt, shad, ctx, mod)) {
			return xaLicmCallArgsMatchPtypesP(alTail(args), rpt, shad, ctx, mod)
		} else {
			return nil
		}
	}
}

// Return the type of a scalar, total, non-allocating call whose arguments are safe to hoist.
func xaLicmPureCallType(hn any, args any, invset any, shad any, ctx any, mod any, hasCfext any, hasXmm any) any {
	if (alTruthy(hasCfext) ||
		alTruthy(hasXmm) ||
		alTruthy(xaCmodSandboxP(mod)) ||
		(!(xaCmodXcmprof(mod) == nil)) ||
		alTruthy(xaTraceActiveP(mod))) {
		return nil
	} else if (alEqual(hn, xaFnctxXfcfn(ctx)) ||
		(!(xaAvlGet(hn, shad) == nil)) ||
		(!(xaLexLookup(hn, xaFnctxXfcenv(ctx)) == nil))) {
		return nil
	} else {
		frec := xaSbGetVal(hn, xaCmodXcmfuns(mod))
		if (frec == nil) {
			return nil
		} else if ((!(alEqual(xaListLen(args), nth(1, frec)))) ||
			(xaO2FnPureP(hn, mod) == nil) ||
			(xaO2FnNoallocP(hn, mod) == nil)) {
			return nil
		} else {
			uhit := xaSbGet(hn, xaCmodUtbl(mod))
			if ((!(uhit == nil)) && (!(alTail(uhit) == nil))) {
				return nil
			} else if (xaLicmArgsInvOrLitP(args, invset, shad, ctx) == nil) {
				return nil
			} else if ((xaO2FnTotalP(hn, mod) == nil) ||
				(xaLicmCallArgsMatchPtypesP(args, xaTypFnParams(hn, mod), shad, ctx, mod) == nil) ||
				(xaO2CalleeSingleRetP(hn, mod) == nil)) {
				return nil
			} else if alTruthy(xaFnReturnsRawI64P(hn, mod)) {
				return nil
			} else {
				rt := xaTypFnRet(hn, mod)
				if alEqual(rt, "f64") {
					return nil
				} else if (rt == nil) {
					return 0
				} else {
					return rt
				}
			}
		}
	}
}

// Classify an expression as a hoistable GPR LICM candidate (length, invariant fixnum expr, struct field read, or pure call).
func xaLicmGprCandType(expr any, invset any, shad any, ctx any, mod any, hasCfext any, hasXmm any) any {
	if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		if alTruthy(xaLicmGprLenOkP(hn, args, invset, shad, ctx, mod, hasCfext)) {
			return 1
		} else if alTruthy(xaLicmGprFixLoop([]any{alCons(expr, 0)}, invset, shad, ctx, mod)) {
			return 1
		} else if alTruthy(xaLicmGprStructRefOkP(hn, args, invset, shad, ctx, mod)) {
			return xaExprType(expr, ctx, mod)
		} else {
			return xaLicmPureCallType(hn, args, invset, shad, ctx, mod, hasCfext, hasXmm)
		}
	}
}

// Push a reversed list of expressions onto the LICM collection worklist preserving left-to-right execution order.
func xaLicmPushSeqRev(rxs any, shad any, stk any) any {
	if (rxs == nil) {
		return stk
	} else {
		return xaLicmPushSeqRev(alTail(rxs), shad, alCons(alCons(alHead(rxs), shad), stk))
	}
}

// Push a sequence of expressions onto the LICM worklist with shared lexical shadowing.
func xaLicmPushSeq(xs any, shad any, stk any) any {
	return xaLicmPushSeqRev(reverse(xs), shad, stk)
}

// Collect parallel `let` RHS expressions in reverse order for pushing onto the LICM worklist.
func xaLicmLetRhssRev(bnds any, acc any) any {
	if (bnds == nil) {
		return acc
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			return xaLicmLetRhssRev(alTail(bnds), alCons(nth(1, b), acc))
		} else {
			return xaLicmLetRhssRev(alTail(bnds), acc)
		}
	}
}

// Collect `let*` RHS expressions paired with their incrementally shadowed sets in reverse order for LICM traversal.
func xaLicmLetstarRev(bnds any, shad any, acc any) any {
	if (bnds == nil) {
		return alCons(shad, acc)
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			nacc := alCons(alCons(nth(1, b), shad), acc)
			nshad := func() any { if symbolp(alHead(b)) { return xaAvlPut(alStr(alHead(b)), true, shad) }; return shad }()
			return xaLicmLetstarRev(alTail(bnds), nshad, nacc)
		} else {
			return xaLicmLetstarRev(alTail(bnds), shad, acc)
		}
	}
}

// Push `(expr . shad)` pairs onto the LICM worklist in evaluation order.
func xaLicmPushPairs(ps any, stk any) any {
	if (ps == nil) {
		return stk
	} else {
		p := alHead(ps)
		return xaLicmPushPairs(alTail(ps), alCons(p, stk))
	}
}

// Push `case` clause bodies onto the LICM worklist.
func xaLicmPushCaseRev(rcls any, shad any, stk any) any {
	if (rcls == nil) {
		return stk
	} else {
		cl := alHead(rcls)
		ns := func() any { if pairp(cl) { return xaLicmPushSeq(alTail(cl), shad, stk) }; return stk }()
		return xaLicmPushCaseRev(alTail(rcls), shad, ns)
	}
}

// Push `cond` clause expressions onto the LICM worklist.
func xaLicmPushCondRev(rcls any, shad any, stk any) any {
	if (rcls == nil) {
		return stk
	} else {
		cl := alHead(rcls)
		ns := func() any { if pairp(cl) { return xaLicmPushSeq(cl, shad, stk) }; return stk }()
		return xaLicmPushCondRev(alTail(rcls), shad, ns)
	}
}

// Descend through expression positions while preserving lexical scopes and excluding syntax data.
func xaLicmPushForm(hn any, args any, shad any, rem any) any {
	if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
		return rem
	} else if alEqual(hn, "let") {
		bnds := alHead(args)
		nshad := xaSymSetAddList(xaLetBindNames(bnds, nil), shad)
		s1 := xaLicmPushSeq(alTail(args), nshad, rem)
		return xaLicmPushSeqRev(xaLicmLetRhssRev(bnds, nil), shad, s1)
	} else if alEqual(hn, "let*") {
		res := xaLicmLetstarRev(alHead(args), shad, nil)
		return xaLicmPushPairs(alTail(res), xaLicmPushSeq(alTail(args), alHead(res), rem))
	} else if alEqual(hn, "mv-let") {
		nshad := xaSymSetAddList(alHead(args), shad)
		s1 := xaLicmPushSeq(alTail(alTail(args)), nshad, rem)
		return alCons(alCons(nth(1, args), shad), s1)
	} else if alEqual(hn, "lambda") {
		nshad := xaSymSetAddList(xaParamNamesList(alHead(args), nil), shad)
		return xaLicmPushSeq(alTail(args), nshad, rem)
	} else if alEqual(hn, "case") {
		return alCons(alCons(alHead(args), shad), xaLicmPushCaseRev(reverse(alTail(args)), shad, rem))
	} else if alEqual(hn, "cond") {
		return xaLicmPushCondRev(reverse(args), shad, rem)
	} else if (alEqual(hn, "__xa_uniq") || alEqual(hn, "__xa_setq")) {
		if pairp(alTail(args)) {
			return alCons(alCons(nth(1, args), shad), rem)
		} else {
			return rem
		}
	} else {
		return xaLicmPushSeq(args, shad, rem)
	}
}

// Collect trap-free, single-value expressions for the self-TCO preheader.
func xaLicmCollectLoop(stk any, invset any, ctx any, mod any, hasXmm any, hasCfext any, nf64 any, ngpr any, cands any) any {
	if ((stk == nil) || (((hasXmm == nil) || (nf64 >= 4)) && (ngpr >= 6))) {
		return reverse(cands)
	} else {
		expr := alHead(alHead(stk))
		shad := alTail(alHead(stk))
		rem := alTail(stk)
		if (pairp(expr) == nil) {
			return xaLicmCollectLoop(rem, invset, ctx, mod, hasXmm, hasCfext, nf64, ngpr, cands)
		} else if (symbolp(alHead(expr)) == nil) {
			return xaLicmCollectLoop(
				xaLicmPushSeq(expr, shad, rem),
				invset,
				ctx,
				mod,
				hasXmm,
				hasCfext,
				nf64,
				ngpr,
				cands,
			)
		} else if (alTruthy(hasXmm) && (nf64 < 4) && alTruthy(xaLicmHoistableP(expr, invset, shad, ctx, mod))) {
			if alTruthy(xaLicmCandHasP(expr, cands)) {
				return xaLicmCollectLoop(rem, invset, ctx, mod, hasXmm, hasCfext, nf64, ngpr, cands)
			} else {
				return xaLicmCollectLoop(
					rem,
					invset,
					ctx,
					mod,
					hasXmm,
					hasCfext,
					(nf64 + 1),
					ngpr,
					alCons([]any{expr, 3, 0, "f64"}, cands),
				)
			}
		} else {
			gty := func() any { if (ngpr < 6) { return xaLicmGprCandType(expr, invset, shad, ctx, mod, hasCfext, hasXmm) }; return nil }()
			if (gty == nil) {
				return xaLicmCollectLoop(
					xaLicmPushForm(alStr(alHead(expr)), alTail(expr), shad, rem),
					invset,
					ctx,
					mod,
					hasXmm,
					hasCfext,
					nf64,
					ngpr,
					cands,
				)
			} else if alTruthy(xaLicmCandHasP(expr, cands)) {
				return xaLicmCollectLoop(rem, invset, ctx, mod, hasXmm, hasCfext, nf64, ngpr, cands)
			} else {
				return xaLicmCollectLoop(
					rem,
					invset,
					ctx,
					mod,
					hasXmm,
					hasCfext,
					nf64,
					(ngpr + 1),
					alCons([]any{expr, 1, 0, gty}, cands),
				)
			}
		}
	}
}

// Entry point collecting hoistable `f64` (XMM) and GPR loop-invariant expressions for a self-TCO function.
func xaLicmCollectCands(body any, invset any, ctx any, mod any) any {
	parlocs := xaFnctxXfcparlocs(ctx)
	hasXmm := xaParlocsHasKind3P(parlocs)
	hasCfext := xaParlocsHasExtNonleafP(parlocs, nil, nil)
	return xaLicmCollectLoop(xaLicmPushSeq(body, nil, nil), invset, ctx, mod, hasXmm, hasCfext, 0, 0, nil)
}

// Verify no symbol occurring inside a candidate expression is shadowed at a substitution site.
func xaLicmAllSymsUnshadLoop(wl any, shad any) any {
	if (wl == nil) {
		return true
	} else {
		e := alHead(wl)
		rem := alTail(wl)
		if symbolp(e) {
			if (xaAvlGet(alStr(e), shad) == nil) {
				return xaLicmAllSymsUnshadLoop(rem, shad)
			} else {
				return nil
			}
		} else if pairp(e) {
			if (symbolp(alHead(e)) && alEqual(alStr(alHead(e)), "quote")) {
				return xaLicmAllSymsUnshadLoop(rem, shad)
			} else {
				return xaLicmAllSymsUnshadLoop(xaRevPrepend(e, rem), shad)
			}
		} else {
			return xaLicmAllSymsUnshadLoop(rem, shad)
		}
	}
}

// Check whether a symbol name starts with the reserved `__xa_licm_` synthetic binding prefix.
func xaStrIsLicmP(s any) any {
	if (alLen(s) < 10) {
		return nil
	} else {
		return alEqual(alSub(stringDowncase(s), 0, 10), "__xa_licm_")
	}
}

// Check whether any name in a string list collides with the reserved `__xa_licm_` prefix.
func xaStrListMentionsLicmP(xs any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaStrIsLicmP(alHead(xs))) {
		return true
	} else {
		return xaStrListMentionsLicmP(alTail(xs))
	}
}

// Iteratively scan an S-expression for any occurrence of a `__xa_licm_*` symbol.
func xaExprMentionsLicmLoop(wl any) any {
	if (wl == nil) {
		return nil
	} else {
		e := alHead(wl)
		rem := alTail(wl)
		if symbolp(e) {
			if alTruthy(xaStrIsLicmP(alStr(e))) {
				return true
			} else {
				return xaExprMentionsLicmLoop(rem)
			}
		} else if pairp(e) {
			return xaExprMentionsLicmLoop(alCons(alHead(e), alCons(alTail(e), rem)))
		} else {
			return xaExprMentionsLicmLoop(rem)
		}
	}
}

// Guard checking whether user source already mentions any `__xa_licm_*` identifier before LICM runs.
func xaExprMentionsLicmP(expr any) any {
	return xaExprMentionsLicmLoop([]any{expr})
}

// Match an AST subexpression against hoisted LICM candidates (respecting shadowing) and return its synthetic `__xa_licm_N` symbol.
func xaLicmFindCand(expr any, cands any, idx any, shad any) any {
	if (cands == nil) {
		return nil
	} else if (alEqual(expr, alHead(cands)) && alTruthy(xaLicmAllSymsUnshadLoop([]any{expr}, shad))) {
		nm := alCat("__xa_licm_", alStr(idx))
		if (xaAvlGet(nm, shad) == nil) {
			return alSym(nm)
		} else {
			return nil
		}
	} else {
		return xaLicmFindCand(expr, alTail(cands), (idx + 1), shad)
	}
}

// CPS-style tail-recursive helper substituting LICM candidates across a list of expressions.
func xaLicmSubstList(xs any, shad any, kstk any, cands any) any {
	if (xs == nil) {
		return xaLicmSubstCont(nil, kstk, cands)
	} else {
		return xaLicmSubstEval(alHead(xs), shad, alCons([]any{0, nil, alTail(xs), shad}, kstk), cands)
	}
}

// CPS-style helper substituting LICM candidates across `case` clause bodies while leaving datum heads untouched.
func xaLicmSubstClauses(cls any, shad any, kstk any, cands any) any {
	if (cls == nil) {
		return xaLicmSubstCont(nil, kstk, cands)
	} else {
		cl0 := alHead(cls)
		return xaLicmSubstList(
			alTail(cl0),
			shad,
			alCons([]any{4, nil, alTail(cls), alHead(cl0), shad}, kstk),
			cands,
		)
	}
}

// CPS-style helper substituting LICM candidates in `let`/`let*` bindings and bodies while tracking lexical shadowing.
func xaLicmSubstLet(hd any, args any, shad any, kstk any, cands any) any {
	bnds := alHead(args)
	body := alTail(args)
	if (bnds == nil) {
		return xaLicmSubstList(body, shad, alCons([]any{1, []any{hd, nil}}, kstk), cands)
	} else {
		b0 := alHead(bnds)
		isstar := alEqual(alStr(hd), "let*")
		return xaLicmSubstEval(
			nth(1, b0),
			shad,
			alCons([]any{2, hd, nil, alTail(bnds), body, alHead(b0), shad, isstar}, kstk),
			cands,
		)
	}
}

// CPS-style helper substituting LICM candidates across `cond` clauses.
func xaLicmSubstCond(hd any, args any, shad any, kstk any, cands any) any {
	if (args == nil) {
		return xaLicmSubstCont([]any{hd}, kstk, cands)
	} else {
		return xaLicmSubstList(alHead(args), shad, alCons([]any{3, nil, alTail(args), shad}, kstk), cands)
	}
}

// CPS-style AST rewriter replacing every unshadowed occurrence of a hoisted LICM expression with its `__xa_licm_N` temp symbol.
func xaLicmSubstEval(expr any, shad any, kstk any, cands any) any {
	if (pairp(expr) == nil) {
		return xaLicmSubstCont(expr, kstk, cands)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaLicmSubstList(expr, shad, kstk, cands)
		} else {
			hn := alStr(hd)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaLicmSubstCont(expr, kstk, cands)
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				if (pairp(args) && pairp(alTail(args))) {
					return xaLicmSubstLet(hd, args, shad, kstk, cands)
				} else {
					return xaLicmSubstCont(expr, kstk, cands)
				}
			} else if alEqual(hn, "cond") {
				return xaLicmSubstCond(hd, args, shad, kstk, cands)
			} else if alEqual(hn, "mv-let") {
				if (pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
					return xaLicmSubstEval(
						nth(1, args),
						shad,
						alCons([]any{6, hd, alHead(args), alTail(alTail(args)), xaSymSetAddList(alHead(args), shad)}, kstk),
						cands,
					)
				} else {
					return xaLicmSubstCont(expr, kstk, cands)
				}
			} else if alEqual(hn, "lambda") {
				if pairp(args) {
					nshad := xaSymSetAddList(alHead(args), shad)
					return xaLicmSubstList(alTail(args), nshad, alCons([]any{1, []any{hd, alHead(args)}}, kstk), cands)
				} else {
					return xaLicmSubstCont(expr, kstk, cands)
				}
			} else if alEqual(hn, "__xa_setq") {
				if (pairp(args) && pairp(alTail(args))) {
					return xaLicmSubstList(alTail(args), shad, alCons([]any{1, []any{hd, alHead(args)}}, kstk), cands)
				} else {
					return xaLicmSubstCont(expr, kstk, cands)
				}
			} else if alEqual(hn, "case") {
				if (pairp(args) && pairp(alTail(args))) {
					return xaLicmSubstEval(alHead(args), shad, alCons([]any{5, hd, alTail(args), shad}, kstk), cands)
				} else {
					return xaLicmSubstCont(expr, kstk, cands)
				}
			} else {
				hit := xaLicmFindCand(expr, cands, 0, shad)
				if ((hit == nil) == nil) {
					return xaLicmSubstCont(hit, kstk, cands)
				} else {
					return xaLicmSubstList(args, shad, alCons([]any{8, hd}, kstk), cands)
				}
			}
		}
	}
}

// Continuation dispatcher for the tail-recursive CPS LICM AST substitution pass.
func xaLicmSubstCont(val any, kstk any, cands any) any {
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
				return xaLicmSubstCont(reverse(ndone), rem, cands)
			} else {
				return xaLicmSubstEval(
					alHead(todo),
					nth(3, fr),
					alCons([]any{0, ndone, alTail(todo), nth(3, fr)}, rem),
					cands,
				)
			}
		} else if alEqual(kind, 1) {
			return xaLicmSubstCont(xaAppendFast(nth(1, fr), val), rem, cands)
		} else if alEqual(kind, 2) {
			hd := nth(1, fr)
			bvar := nth(5, fr)
			ndone := alCons([]any{bvar, val}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			cshad := nth(6, fr)
			isstar := nth(7, fr)
			nshad := func() any { if alTruthy(isstar) { return xaAvlPut(alStr(bvar), true, cshad) }; return cshad }()
			if (btodo == nil) {
				rbnds := reverse(ndone)
				fshad := func() any { if alTruthy(isstar) { return nshad }; return xaSymSetAddList(xaO2LetBndNames(rbnds, nil), cshad) }()
				return xaLicmSubstList(body, fshad, alCons([]any{1, []any{hd, rbnds}}, rem), cands)
			} else {
				bn := alHead(btodo)
				return xaLicmSubstEval(
					nth(1, bn),
					nshad,
					alCons([]any{2, hd, ndone, alTail(btodo), body, alHead(bn), nshad, isstar}, rem),
					cands,
				)
			}
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaLicmSubstCont(alCons(alSym("cond"), reverse(ndone)), rem, cands)
			} else {
				return xaLicmSubstList(
					alHead(todo),
					nth(3, fr),
					alCons([]any{3, ndone, alTail(todo), nth(3, fr)}, rem),
					cands,
				)
			}
		} else if alEqual(kind, 4) {
			ncl := alCons(nth(3, fr), val)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaLicmSubstCont(reverse(ndone), rem, cands)
			} else {
				nxt := alHead(todo)
				return xaLicmSubstList(
					alTail(nxt),
					nth(4, fr),
					alCons([]any{4, ndone, alTail(todo), alHead(nxt), nth(4, fr)}, rem),
					cands,
				)
			}
		} else if alEqual(kind, 5) {
			return xaLicmSubstClauses(nth(2, fr), nth(3, fr), alCons([]any{1, []any{nth(1, fr), val}}, rem), cands)
		} else if alEqual(kind, 6) {
			return xaLicmSubstList(
				nth(3, fr),
				nth(4, fr),
				alCons([]any{1, []any{nth(1, fr), nth(2, fr), val}}, rem),
				cands,
			)
		} else {
			return xaLicmSubstCont(alCons(nth(1, fr), val), rem, cands)
		}
	}
}

// Rewrite a function body sequence by replacing all hoisted LICM candidate expressions with their synthetic temp variables.
func xaLicmSubstSeq(xs any, cands any) any {
	return xaLicmSubstList(xs, nil, nil, cands)
}

// Assign hoisted LICM candidates to unboxed `xmm12..xmm15` registers (`kind 3`) or dedicated frame spill slots (`kind 1`).
func xaLicmAssignLocs(cands any, fidx any, ctx any, acc any) any {
	if (cands == nil) {
		return alCons(reverse(acc), ctx)
	} else {
		it := alHead(cands)
		expr := nth(0, it)
		kind := nth(1, it)
		ty := nth(3, it)
		if alEqual(kind, 3) {
			loc := []any{3, (12 + fidx), 0}
			return xaLicmAssignLocs(alTail(cands), (fidx + 1), ctx, alCons([]any{expr, 3, loc, ty}, acc))
		} else {
			sp := xaCtxAllocSlot(ctx)
			loc := []any{1, alHead(sp), 0}
			return xaLicmAssignLocs(alTail(cands), fidx, alTail(sp), alCons([]any{expr, 1, loc, ty}, acc))
		}
	}
}

// Project the original candidate expressions from the location-assigned LICM descriptor list.
func xaLicmExtractExprs(acands any, acc any) any {
	if (acands == nil) {
		return reverse(acc)
	} else {
		return xaLicmExtractExprs(alTail(acands), alCons(alHead(alHead(acands)), acc))
	}
}

// Emit loop-preheader code evaluating each hoisted LICM candidate once into its assigned `xmm12..15` register or frame slot.
func xaLicmEmitPreheader(cands any, saved any, ctx any, mod any) any {
	if (cands == nil) {
		return alCons(ctx, mod)
	} else {
		it := alHead(cands)
		expr := nth(0, it)
		kind := nth(1, it)
		loc := nth(2, it)
		if alEqual(kind, 3) {
			r1 := xaCgF64Unboxed(expr, 0, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaEmit(alTail(r1), movsdXx(nth(1, loc), 0))
			return xaLicmEmitPreheader(alTail(cands), saved, ctx1, m1)
		} else {
			r1 := xaCgExpr(expr, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaEmit(alTail(r1), movMr(5, xaSlotOff(nth(1, loc)), 0))
			return xaLicmEmitPreheader(alTail(cands), saved, ctx1, m1)
		}
	}
}

// Register hoisted `__xa_licm_N` synthetic variables, their static types, and derived BCE facts into the loop body context.
func xaLicmBindCtx(acands any, idx any, ctx any, mod any) any {
	if (acands == nil) {
		return ctx
	} else {
		it := alHead(acands)
		expr := nth(0, it)
		loc := nth(2, it)
		ty := nth(3, it)
		nm := alCat("__xa_licm_", alStr(idx))
		nenv := alCons(alCons(nm, loc), xaFnctxXfcenv(ctx))
		nfix0 := alCons(alCons(nm, ty), xaFnctxXfcfix(ctx))
		nfix := xaBceAddBnd(nm, loc, expr, ctx, nenv, nfix0, mod)
		ctx1 := xaCtxWithFix(xaCtxWithEnv(ctx, nenv), nfix)
		return xaLicmBindCtx(alTail(acands), (idx + 1), ctx1, mod)
	}
}

// Match a counted-loop induction update `(+ i 1)`/`(fx+ i 1)` (`+1`) or `(- i 1)`/`(fx- i 1)` (`-1`).
func xaO2UnrollStepDir(expr any, iname any, ctx any, mod any) any {
	if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else {
		op := alStr(alHead(expr))
		args := alTail(expr)
		if ((!(alEqual(xaListLen(args), 2))) || (xaUnshadowedBuiltinP(op, ctx, mod) == nil)) {
			return nil
		} else if (alEqual(op, "fx+") || alEqual(op, "+")) {
			if ((alTruthy(xaO2IsVarP(alHead(args), iname)) && alEqual(nth(1, args), 1)) ||
				(alEqual(alHead(args), 1) && alTruthy(xaO2IsVarP(nth(1, args), iname)))) {
				return 1
			} else {
				return nil
			}
		} else if ((alEqual(op, "fx-") || alEqual(op, "-")) &&
			alTruthy(xaO2IsVarP(alHead(args), iname)) &&
			alEqual(nth(1, args), 1)) {
			return -1
		} else {
			return nil
		}
	}
}

// Derive the iteration direction (`+1` upward, `-1` downward) implied by a loop-exit fixnum comparison.
func xaO2UnrollCmpDir(op any, wanttrue any, e1 any, e2 any, ctx any, mod any) any {
	isfx := (alEqual(op, "fx<") || alEqual(op, "fx>") || alEqual(op, "fx<=") || alEqual(op, "fx>="))
	isgen := (alEqual(op, "<") || alEqual(op, ">") || alEqual(op, "<=") || alEqual(op, ">="))
	if ((isfx == nil) &&
		((isgen == nil) || (xaExprFixnumP(e1, ctx, mod) == nil) || (xaExprFixnumP(e2, ctx, mod) == nil))) {
		return nil
	} else if (alEqual(op, "fx>=") || alEqual(op, ">=")) {
		if (wanttrue == nil) {
			return 1
		} else {
			return nil
		}
	} else if (alEqual(op, "fx<") || alEqual(op, "<")) {
		if alTruthy(wanttrue) {
			return 1
		} else {
			return nil
		}
	} else if (alEqual(op, "fx<=") || alEqual(op, "<=")) {
		if (wanttrue == nil) {
			return -1
		} else {
			return nil
		}
	} else if ((alEqual(op, "fx>") || alEqual(op, ">")) && alTruthy(wanttrue)) {
		return -1
	} else {
		return nil
	}
}

// Flip a comparison operator name when swapping operands to normalize `(cmp lim i)` into `(cmp i lim)`.
func xaO2UnrollFlipOp(op any) any {
	if alEqual(op, "fx>=") {
		return "fx<="
	} else if alEqual(op, "fx<=") {
		return "fx>="
	} else if alEqual(op, "fx<") {
		return "fx>"
	} else if alEqual(op, "fx>") {
		return "fx<"
	} else if alEqual(op, ">=") {
		return "<="
	} else if alEqual(op, "<=") {
		return ">="
	} else if alEqual(op, "<") {
		return ">"
	} else if alEqual(op, ">") {
		return "<"
	} else {
		return nil
	}
}

// Verify a loop index or bound variable is an unshadowed, fixnum-typed function parameter and return its location.
func xaO2UnrollParamLoc(nm any, ctx any) any {
	pidx := xaPnamesFindIdx(nm, xaFnctxXfcparams(ctx), 0)
	if (pidx == nil) {
		return nil
	} else if (!(alEqual(xaEnvCountName(nm, xaFnctxXfcenv(ctx), 0), 1))) {
		return nil
	} else if (!(alEqual(xaLexLookup(nm, xaFnctxXfcfix(ctx)), 1))) {
		return nil
	} else {
		parloc := nth(pidx, xaFnctxXfcparlocs(ctx))
		curloc := xaLexLookup(nm, xaFnctxXfcenv(ctx))
		if ((curloc == nil) || (!(alTruthy(xaLocEqP(curloc, parloc))))) {
			return nil
		} else {
			return curloc
		}
	}
}

// Validate that a loop bound is either an invariant fixnum parameter or a small immediate safe to offset by `+/- 4`.
func xaO2UnrollLimOk(limexpr any, iname any, selfargs any, ctx any) any {
	if symbolp(limexpr) {
		lname := alStr(limexpr)
		if alEqual(lname, iname) {
			return nil
		} else {
			lloc := xaO2UnrollParamLoc(lname, ctx)
			if (lloc == nil) {
				return nil
			} else if ((!(alEqual(alHead(lloc), 0))) && (!(alEqual(alHead(lloc), 1)))) {
				return nil
			} else {
				lidx := xaPnamesFindIdx(lname, xaFnctxXfcparams(ctx), 0)
				if alTruthy(xaO2IsVarP(nth(lidx, selfargs), lname)) {
					return alCons(alSym("param"), []any{lname, lloc})
				} else {
					return nil
				}
			}
		}
	} else if (numberp(limexpr) &&
		alTruthy(xaSmallFixImmP(limexpr)) &&
		alTruthy(xaSmallFixImmP((limexpr - 4))) &&
		alTruthy(xaSmallFixImmP((limexpr + 4)))) {
		return alCons(alSym("imm"), limexpr)
	} else {
		return nil
	}
}

// Match a direct self-tail-call of exact arity and return its argument list for tight-loop unrolling analysis.
func xaO2UnrollMatchSelf(expr any, fname any, arity any, ctx any) any {
	if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(expr))
		if (alEqual(hn, fname) &&
			(xaLexLookup(hn, xaFnctxXfcenv(ctx)) == nil) &&
			alEqual(xaListLen(alTail(expr)), arity)) {
			return alTail(expr)
		} else {
			return nil
		}
	}
}

// Attempt to identify `(iname, iloc, dir, liminfo)` for one operand orientation of a tight-loop test.
func xaO2UnrollTryOrient(op any, wanttrue any, iexpr any, limexpr any, selfargs any, ctx any, mod any) any {
	if (symbolp(iexpr) == nil) {
		return nil
	} else {
		iname := alStr(iexpr)
		iloc := xaO2UnrollParamLoc(iname, ctx)
		if ((iloc == nil) || (!(alEqual(alHead(iloc), 0))) || alEqual(nth(1, iloc), 0)) {
			return nil
		} else {
			cdir := xaO2UnrollCmpDir(op, wanttrue, iexpr, limexpr, ctx, mod)
			if (cdir == nil) {
				return nil
			} else {
				iidx := xaPnamesFindIdx(iname, xaFnctxXfcparams(ctx), 0)
				sdir := xaO2UnrollStepDir(nth(iidx, selfargs), iname, ctx, mod)
				if ((sdir == nil) || (!(alEqual(cdir, sdir)))) {
					return nil
				} else {
					liminfo := xaO2UnrollLimOk(limexpr, iname, selfargs, ctx)
					if (liminfo == nil) {
						return nil
					} else {
						return []any{iname, iloc, cdir, liminfo}
					}
				}
			}
		}
	}
}

// Verify every changed parameter in a tight-loop self-call resides in a GPR (`kind 0`) or unboxed XMM (`kind 3`).
func xaO2UnrollAllRegsP(chg any) any {
	if (chg == nil) {
		return true
	} else {
		k := alHead(nth(2, alHead(chg)))
		if (alEqual(k, 0) || alEqual(k, 3)) {
			return xaO2UnrollAllRegsP(alTail(chg))
		} else {
			return nil
		}
	}
}

// Filter out the induction variable from the changed self-TCO list, leaving only loop-carried accumulators.
func xaO2UnrollOtherChg(chg any, iname any, acc any) any {
	if (chg == nil) {
		return reverse(acc)
	} else {
		it := alHead(chg)
		if alEqual(nth(1, it), iname) {
			return xaO2UnrollOtherChg(alTail(chg), iname, acc)
		} else {
			return xaO2UnrollOtherChg(alTail(chg), iname, alCons(it, acc))
		}
	}
}

// Recognize call-free, trap-free GPR fixnum/equality/boolean builtins safe inside a 4x-unrolled tight loop body.
func xaO2UnrollGprOpOkP(hn any, args any, argc any, ctx any, mod any) any {
	if (alEqual(argc, 1) && alEqual(hn, "fx-")) {
		return xaExprFixnumP(alHead(args), ctx, mod)
	} else if (alEqual(argc, 1) && (alEqual(hn, "null") || alEqual(hn, "not"))) {
		return true
	} else if (alEqual(argc, 2) && alEqual(hn, "eq")) {
		return true
	} else if (alEqual(argc, 2) && alEqual(hn, "equal")) {
		return alOr(xaEqOnlyLitP(alHead(args), ctx), func() any { return xaEqOnlyLitP(nth(1, args), ctx) })
	} else if (alEqual(argc, 2) &&
		(alEqual(hn, "fx+") ||
			alEqual(hn, "fx-") ||
			alEqual(hn, "fx*") ||
			alEqual(hn, "fxand") ||
			alEqual(hn, "fxor") ||
			alEqual(hn, "fxxor") ||
			alEqual(hn, "fxshl") ||
			alEqual(hn, "fxshr"))) {
		return alAnd(
			xaExprFixnumP(alHead(args), ctx, mod),
			func() any {
				return xaExprFixnumP(nth(1, args), ctx, mod)
			},
		)
	} else if (alEqual(argc, 2) &&
		(alEqual(hn, "fx<") ||
			alEqual(hn, "fx>") ||
			alEqual(hn, "fx<=") ||
			alEqual(hn, "fx>=") ||
			alEqual(hn, "fx="))) {
		return alAnd(
			xaExprFixnumP(alHead(args), ctx, mod),
			func() any {
				return xaExprFixnumP(nth(1, args), ctx, mod)
			},
		)
	} else {
		return nil
	}
}

// Worklist verifier proving a GPR accumulator update compiles call-free and trap-free for tight-loop unrolling.
func xaO2UnrollSafeGprLoop(stk any, mod any) any {
	if (stk == nil) {
		return true
	} else {
		item := alHead(stk)
		rem := alTail(stk)
		expr := alHead(item)
		ctx := alTail(item)
		if (expr == nil) {
			return xaO2UnrollSafeGprLoop(rem, mod)
		} else if numberp(expr) {
			if alTruthy(xaFixnumFits(expr)) {
				return xaO2UnrollSafeGprLoop(rem, mod)
			} else {
				return nil
			}
		} else if stringp(expr) {
			return xaO2UnrollSafeGprLoop(rem, mod)
		} else if symbolp(expr) {
			sn := alStr(expr)
			if alEqual(sn, "t") {
				return xaO2UnrollSafeGprLoop(rem, mod)
			} else {
				loc := xaLexLookup(sn, xaFnctxXfcenv(ctx))
				if (((loc == nil) == nil) && (!(alEqual(alHead(loc), 3)))) {
					return xaO2UnrollSafeGprLoop(rem, mod)
				} else {
					return nil
				}
			}
		} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hname := alStr(alHead(expr))
			args := alTail(expr)
			if (alEqual(hname, "quote") || alEqual(hname, "__xa_vec_lit")) {
				return xaO2UnrollSafeGprLoop(rem, mod)
			} else if (alEqual(hname, "and") || alEqual(hname, "or") || alEqual(hname, "progn")) {
				return xaO2UnrollSafeGprLoop(xaO2CfPushList(args, ctx, rem), mod)
			} else if alEqual(hname, "if") {
				argc := xaListLen(args)
				if ((argc < 2) || (argc > 3)) {
					return nil
				} else {
					ctxThn := xaNarrowCtxForTest(alHead(args), ctx, mod)
					wl1 := alCons(alCons(alHead(args), ctx), alCons(alCons(nth(1, args), ctxThn), rem))
					wl2 := func() any { if alEqual(argc, 3) { return alCons(alCons(nth(2, args), ctx), wl1) }; return wl1 }()
					return xaO2UnrollSafeGprLoop(wl2, mod)
				}
			} else if alEqual(hname, "let") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return nil
				} else {
					pr := xaO2CfPushBnds(alHead(args), ctx, rem)
					if (pr == nil) {
						return nil
					} else {
						ctx2 := xaExprTypeBindLet(alHead(args), ctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), mod)
						return xaO2UnrollSafeGprLoop(xaO2CfPushList(alTail(args), ctx2, alTail(pr)), mod)
					}
				}
			} else if alEqual(hname, "let*") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return nil
				} else {
					pr := xaO2CfLetstarStep(alHead(args), ctx, mod, rem)
					if (pr == nil) {
						return nil
					} else {
						return xaO2UnrollSafeGprLoop(xaO2CfPushList(alTail(args), alHead(pr), alTail(pr)), mod)
					}
				}
			} else if (alTruthy(xaUnshadowedBuiltinP(hname, ctx, mod)) &&
				alTruthy(xaO2UnrollGprOpOkP(hname, args, xaListLen(args), ctx, mod))) {
				return xaO2UnrollSafeGprLoop(xaO2CfPushList(args, ctx, rem), mod)
			} else {
				return nil
			}
		}
	}
}

// Worklist verifier proving an XMM `f64` accumulator update uses only unboxed XMM ops and safe `f64` casts.
func xaO2UnrollSafeF64Loop(wl any, ctx any, mod any) any {
	if (wl == nil) {
		return true
	} else {
		expr := alHead(wl)
		rem := alTail(wl)
		if symbolp(expr) {
			nm := alStr(expr)
			loc := xaLexLookup(nm, xaFnctxXfcenv(ctx))
			if (((loc == nil) == nil) &&
				alEqual(alHead(loc), 3) &&
				alEqual(xaLexLookup(nm, xaFnctxXfcfix(ctx)), "f64")) {
				return xaO2UnrollSafeF64Loop(rem, ctx, mod)
			} else {
				return nil
			}
		} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
			return nil
		} else {
			hn := alStr(alHead(expr))
			args := alTail(expr)
			if (xaUnshadowedBuiltinP(hn, ctx, mod) == nil) {
				return nil
			} else {
				argc := xaListLen(args)
				if (alEqual(argc, 1) && alEqual(hn, "f64")) {
					if (alTruthy(xaO2UnrollSafeGprLoop([]any{alCons(alHead(args), ctx)}, mod)) &&
						alTruthy(xaF64SafeFixexprP(alHead(args), ctx, mod))) {
						return xaO2UnrollSafeF64Loop(rem, ctx, mod)
					} else {
						return nil
					}
				} else if (alEqual(argc, 1) && alEqual(hn, "f64sqrt")) {
					return xaO2UnrollSafeF64Loop(alCons(alHead(args), rem), ctx, mod)
				} else if ((alEqual(argc, 2) &&
						(alEqual(hn, "f64+") || alEqual(hn, "f64-") || alEqual(hn, "f64*") || alEqual(hn, "f64/"))) ||
					((alEqual(argc, 2) || ((argc >= 3) && (alEqual(hn, "+") || alEqual(hn, "*")))) &&
						(alEqual(hn, "+") || alEqual(hn, "-") || alEqual(hn, "*") || alEqual(hn, "/")) &&
						alTruthy(xaAllF64P(args, ctx, mod)))) {
					return xaO2UnrollSafeF64Loop(xaAppendFast(args, rem), ctx, mod)
				} else {
					return nil
				}
			}
		}
	}
}

// Verify a single loop-carried accumulator update is pure, trap-free, and safe to duplicate 4x.
func xaO2UnrollSafeExprP(expr any, loc any, ctx any, mod any) any {
	if (xaO2TrulyPureExprP(expr, ctx, mod) == nil) {
		return nil
	} else if alEqual(alHead(loc), 3) {
		return alAnd(
			xaF64UnboxableP(expr, ctx, mod, 0),
			func() any {
				return xaO2UnrollSafeF64Loop([]any{expr}, ctx, mod)
			},
		)
	} else {
		return xaO2UnrollSafeGprLoop([]any{alCons(expr, ctx)}, mod)
	}
}

// Check that every non-induction accumulator update in a tight loop is safe for 4x unrolling.
func xaO2UnrollAllSafeP(ochg any, ctx any, mod any) any {
	if (ochg == nil) {
		return true
	} else {
		it := alHead(ochg)
		if alTruthy(xaO2UnrollSafeExprP(alHead(it), nth(2, it), ctx, mod)) {
			return xaO2UnrollAllSafeP(alTail(ochg), ctx, mod)
		} else {
			return nil
		}
	}
}

// Check whether any accumulator update reads the induction variable (requiring per-step `i` increments instead of `+4` once).
func xaO2UnrollOtherUseIP(ochg any, iname any) any {
	if (ochg == nil) {
		return nil
	} else if alTruthy(xaExprUsesVarP(alHead(alHead(ochg)), iname)) {
		return true
	} else {
		return xaO2UnrollOtherUseIP(alTail(ochg), iname)
	}
}

// Pick a free scratch register (`r10` or `r11`) to hold the precomputed `limit -/+ 4` bound in the unrolled loop.
func xaO2UnrollPickLimreg(env any) any {
	if (xaEnvUsesRegP(env, 10) == nil) {
		return 10
	} else if (xaEnvUsesRegP(env, 11) == nil) {
		return 11
	} else {
		return nil
	}
}

// Remove a reserved register from a free-register list.
func xaO2UnrollDropReg(regs any, r any, acc any) any {
	if (regs == nil) {
		return reverse(acc)
	} else if alEqual(alHead(regs), r) {
		return xaO2UnrollDropReg(alTail(regs), r, acc)
	} else {
		return xaO2UnrollDropReg(alTail(regs), r, alCons(alHead(regs), acc))
	}
}

// Map a binary `f64` arithmetic builtin name to its SSE2 IR opcode (`86`=addsd, `87`=subsd, `88`=mulsd, `89`=divsd).
func xaO2TightSseOp(hname any, args any, argc any, ctx any, mod any) any {
	if (!(alEqual(argc, 2))) {
		return nil
	} else if alEqual(hname, "f64+") {
		return 86
	} else if alEqual(hname, "f64-") {
		return 87
	} else if alEqual(hname, "f64*") {
		return 88
	} else if alEqual(hname, "f64/") {
		return 89
	} else if (xaAllF64P(args, ctx, mod) == nil) {
		return nil
	} else if alEqual(hname, "+") {
		return 86
	} else if alEqual(hname, "-") {
		return 87
	} else if alEqual(hname, "*") {
		return 88
	} else if alEqual(hname, "/") {
		return 89
	} else {
		return nil
	}
}

// Match an accumulator chain `acc = acc op rhs1 op rhs2 ...` so tight-loop steps update `txmm` in place without temp copies.
func xaO2TightXmmCollect(expr any, pname any, ctx any, mod any, acc any) any {
	if alTruthy(xaO2IsVarP(expr, pname)) {
		if (acc == nil) {
			return nil
		} else {
			return alCons(true, acc)
		}
	} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		argc := xaListLen(args)
		if ((argc >= 3) &&
			(alEqual(hn, "+") || alEqual(hn, "*")) &&
			alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod)) &&
			alTruthy(xaAllF64P(args, ctx, mod))) {
			folded := xaF64LeftFold(
				func() any { if alEqual(hn, "+") { return alSym("f64+") }; return alSym("f64*") }(),
				alHead(args),
				alTail(args),
			)
			return xaO2TightXmmCollect(folded, pname, ctx, mod, acc)
		} else {
			sop := func() any { if alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod)) { return xaO2TightSseOp(hn, args, argc, ctx, mod) }; return nil }()
			if (sop == nil) {
				return nil
			} else {
				rhs := nth(1, args)
				if (alTruthy(xaF64UnboxableP(rhs, ctx, mod, 0)) && (xaExprUsesVarP(rhs, pname) == nil)) {
					return xaO2TightXmmCollect(alHead(args), pname, ctx, mod, alCons(alCons(sop, rhs), acc))
				} else {
					return nil
				}
			}
		}
	}
}

// Emit in-place SSE2 operations directly into an XMM accumulator register along a collected accumulator chain.
func xaCgTightXmmChainEmit(items any, txmm any, ctx any, mod any) any {
	if (items == nil) {
		return alCons(ctx, mod)
	} else {
		it := alHead(items)
		sop := alHead(it)
		rhs := alTail(it)
		rloc := func() any { if symbolp(rhs) { return xaLexLookup(alStr(rhs), xaFnctxXfcenv(ctx)) }; return nil }()
		if (((rloc == nil) == nil) && alEqual(alHead(rloc), 3) && (!(alEqual(nth(1, rloc), txmm)))) {
			return xaCgTightXmmChainEmit(alTail(items), txmm, ctx, xaCmodEmit([]any{sop, txmm, nth(1, rloc)}, mod))
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgF64Unboxed(rhs, 0, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaCmodEmit([]any{sop, txmm, 0}, alTail(r1))
			return xaCgTightXmmChainEmit(alTail(items), txmm, ctx1, m1)
		}
	}
}

// Emit single-instruction in-place `add`/`sub` directly on a GPR accumulator (`acc = fx+/- acc delta`) in a tight loop.
func xaCgTightDirectGpr(item any, ctx any, mod any) any {
	expr := alHead(item)
	pname := nth(1, item)
	loc := nth(2, item)
	rdst := nth(1, loc)
	if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else {
		op := alStr(alHead(expr))
		args := alTail(expr)
		if ((!(alEqual(xaListLen(args), 2))) || (xaUnshadowedBuiltinP(op, ctx, mod) == nil)) {
			return nil
		} else if alEqual(op, "fx+") {
			if (alTruthy(xaO2IsVarP(alHead(args), pname)) && alTruthy(xaSmallFixImmP(nth(1, args)))) {
				return alCons(ctx, func() any { if alEqual(nth(1, args), 0) { return mod }; return xaEmit(mod, addRi(rdst, (nth(1, args) * 8))) }())
			} else if (alTruthy(xaO2IsVarP(nth(1, args), pname)) && alTruthy(xaSmallFixImmP(alHead(args)))) {
				return alCons(ctx, func() any { if alEqual(alHead(args), 0) { return mod }; return xaEmit(mod, addRi(rdst, (alHead(args) * 8))) }())
			} else if (alTruthy(xaO2IsVarP(alHead(args), pname)) && symbolp(nth(1, args))) {
				vl := xaLexLookup(alStr(nth(1, args)), xaFnctxXfcenv(ctx))
				if (((vl == nil) == nil) && alEqual(alHead(vl), 0) && (!(alEqual(nth(1, vl), rdst)))) {
					return alCons(ctx, xaEmit(mod, addRr(rdst, nth(1, vl))))
				} else {
					return nil
				}
			} else if (alTruthy(xaO2IsVarP(nth(1, args), pname)) && symbolp(alHead(args))) {
				vl := xaLexLookup(alStr(alHead(args)), xaFnctxXfcenv(ctx))
				if (((vl == nil) == nil) && alEqual(alHead(vl), 0) && (!(alEqual(nth(1, vl), rdst)))) {
					return alCons(ctx, xaEmit(mod, addRr(rdst, nth(1, vl))))
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if alEqual(op, "fx-") {
			if (alTruthy(xaO2IsVarP(alHead(args), pname)) && alTruthy(xaSmallFixImmP(nth(1, args)))) {
				return alCons(ctx, func() any { if alEqual(nth(1, args), 0) { return mod }; return xaEmit(mod, subRi(rdst, (nth(1, args) * 8))) }())
			} else if (alTruthy(xaO2IsVarP(alHead(args), pname)) && symbolp(nth(1, args))) {
				vl := xaLexLookup(alStr(nth(1, args)), xaFnctxXfcenv(ctx))
				if (((vl == nil) == nil) && alEqual(alHead(vl), 0) && (!(alEqual(nth(1, vl), rdst)))) {
					return alCons(ctx, xaEmit(mod, subRr(rdst, nth(1, vl))))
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

// Emit one unrolled iteration of a tight loop's accumulator updates, using direct XMM/GPR in-place updates when applicable.
func xaCgTightOneStep(k3s any, otherGprs any, ctx any, mod any) any {
	if ((k3s == nil) && (otherGprs == nil)) {
		return alCons(ctx, mod)
	} else if (alEqual(xaListLen(k3s), 1) && (otherGprs == nil)) {
		k0 := alHead(k3s)
		ch := xaO2TightXmmCollect(alHead(k0), nth(1, k0), ctx, mod, nil)
		if (ch == nil) {
			ek := xaCgSelfK3EvalXmm(k3s, 0, ctx, mod)
			return alCons(alHead(ek), xaCgSelfK3CopyXmm(k3s, 0, alTail(ek)))
		} else {
			return xaCgTightXmmChainEmit(alTail(ch), nth(1, nth(2, k0)), ctx, mod)
		}
	} else if ((k3s == nil) && alEqual(xaListLen(otherGprs), 1)) {
		dr := xaCgTightDirectGpr(alHead(otherGprs), ctx, mod)
		if (dr == nil) {
			return xaCgSelfTcoGprBody(otherGprs, ctx, mod)
		} else {
			return dr
		}
	} else {
		ek := func() any { if (k3s == nil) { return alCons(ctx, mod) }; return xaCgSelfK3EvalXmm(k3s, 0, ctx, mod) }()
		rg := func() any { if (otherGprs == nil) { return ek }; return xaCgSelfTcoGprBody(otherGprs, alHead(ek), alTail(ek)) }()
		m1 := func() any { if (k3s == nil) { return alTail(rg) }; return xaCgSelfK3CopyXmm(k3s, 0, alTail(rg)) }()
		return alCons(alHead(rg), m1)
	}
}

// Emit `cnt` unrolled body steps, optionally stepping the induction register by `+/- 8` (tagged 1) after each step.
func xaCgTightRepeatStep(cnt any, withI any, rI any, iop any, k3s any, otherGprs any, ctx any, mod any) any {
	if (cnt <= 0) {
		return alCons(ctx, mod)
	} else {
		r1 := xaCgTightOneStep(k3s, otherGprs, ctx, mod)
		m1 := func() any { if alTruthy(withI) { return xaCmodEmit([]any{iop, rI, 8}, alTail(r1)) }; return alTail(r1) }()
		return xaCgTightRepeatStep((cnt - 1), withI, rI, iop, k3s, otherGprs, alHead(r1), m1)
	}
}

// Emit the 4x-unrolled body block, advancing `i` either after every step (when read) or once by `+/- 32` at the end.
func xaCgTight4steps(useI any, rI any, dir any, k3s any, otherGprs any, ctx any, mod any) any {
	iop := func() any { if alEqual(dir, 1) { return 11 }; return 12 }()
	if alTruthy(useI) {
		return xaCgTightRepeatStep(4, true, rI, iop, k3s, otherGprs, ctx, mod)
	} else {
		r1 := xaCgTightRepeatStep(4, nil, rI, iop, k3s, otherGprs, ctx, mod)
		return alCons(alHead(r1), xaCmodEmit([]any{iop, rI, 32}, alTail(r1)))
	}
}

// Emit a comparison and conditional jump between the induction register and an immediate, register, or slot loop bound.
func xaCgTightCmpJcc(rI any, liminfo any, limreg any, cc any, lbl any, mod any) any {
	if alEq(alHead(liminfo), alSym("imm")) {
		m1 := xaEmit(mod, cmpRi(rI, (alTail(liminfo) * 8)))
		return xaEmit(m1, jcc(cc, lbl))
	} else {
		lloc := nth(1, alTail(liminfo))
		if alEqual(alHead(lloc), 0) {
			m1 := xaEmit(mod, cmpRr(rI, nth(1, lloc)))
			return xaEmit(m1, jcc(cc, lbl))
		} else {
			scr := func() any { if (limreg == nil) { return 0 }; return limreg }()
			return xaEmit(mod, movRm(scr, 5, xaSlotOff(nth(1, lloc))), cmpRr(rI, scr), jcc(cc, lbl))
		}
	}
}

// Emit the loop-inversion entry check jumping straight to the exit expression when the loop runs zero iterations.
func xaCgTightEntryGuard(rI any, liminfo any, limreg any, dir any, lexit any, mod any) any {
	exitCc := func() any { if alEqual(dir, 1) { return "ge" }; return "le" }()
	if alEq(alHead(liminfo), alSym("param")) {
		lloc := nth(1, alTail(liminfo))
		if alEqual(alHead(lloc), 1) {
			return xaEmit(mod, movRm(limreg, 5, xaSlotOff(nth(1, lloc))), cmpRr(rI, limreg), jcc(exitCc, lexit))
		} else {
			return xaCgTightCmpJcc(rI, liminfo, limreg, exitCc, lexit, mod)
		}
	} else {
		return xaCgTightCmpJcc(rI, liminfo, limreg, exitCc, lexit, mod)
	}
}

// Emit the 4x-unroll preheader test checking whether at least 4 iterations remain (handling signed overflow on `lim -/+ 4`).
func xaCgTightPreheader(rI any, liminfo any, limreg any, dir any, l4body any, l1body any, mod any) any {
	if alEq(alHead(liminfo), alSym("imm")) {
		k := alTail(liminfo)
		k4 := func() any { if alEqual(dir, 1) { return (k - 4) }; return (k + 4) }()
		m1 := xaEmit(mod, cmpRi(rI, (k4 * 8)))
		return xaEmit(m1, jcc(func() any { if alEqual(dir, 1) { return "g" }; return "l" }(), l1body))
	} else {
		lloc := nth(1, alTail(liminfo))
		if (limreg == nil) {
			rN := nth(1, lloc)
			return xaEmit(
				mod,
				movRr(0, func() any { if alEqual(dir, 1) { return rN }; return rI }()),
				subRr(0, func() any { if alEqual(dir, 1) { return rI }; return rN }()),
				jcc("o", l4body),
				cmpRi(0, 32),
				jcc("l", l1body),
			)
		} else {
			return xaEmit(
				func() any { if alEqual(alHead(lloc), 0) { return xaEmit(mod, movRr(limreg, nth(1, lloc))) }; return mod }(),
				xaCmodEmit([]any{func() any { if alEqual(dir, 1) { return 12 }; return 11 }(), limreg, 32}),
				jcc("o", l1body),
				cmpRr(rI, limreg),
				jcc(func() any { if alEqual(dir, 1) { return "g" }; return "l" }(), l1body),
			)
		}
	}
}

// Emit the 4x-unrolled loop backedge comparison and jump back to the 16-byte-aligned 4x body.
func xaCgTight4back(rI any, liminfo any, limreg any, dir any, l4body any, mod any) any {
	if alEq(alHead(liminfo), alSym("imm")) {
		k := alTail(liminfo)
		k4 := func() any { if alEqual(dir, 1) { return (k - 4) }; return (k + 4) }()
		m1 := xaEmit(mod, cmpRi(rI, (k4 * 8)))
		return xaEmit(m1, jcc(func() any { if alEqual(dir, 1) { return "le" }; return "ge" }(), l4body))
	} else if (limreg == nil) {
		rN := nth(1, nth(1, alTail(liminfo)))
		return xaEmit(
			mod,
			movRr(0, func() any { if alEqual(dir, 1) { return rN }; return rI }()),
			subRr(0, func() any { if alEqual(dir, 1) { return rI }; return rN }()),
			jcc("o", l4body),
			cmpRi(0, 32),
			jcc("ge", l4body),
		)
	} else {
		m1 := xaEmit(mod, cmpRr(rI, limreg))
		return xaEmit(m1, jcc(func() any { if alEqual(dir, 1) { return "le" }; return "ge" }(), l4body))
	}
}

// Emit the complete inverted 4x-unrolled main loop, 1x epilogue tail loop, and tail-compiled exit expression.
func xaCgTightEmitLoop(iname any, iloc any, dir any, liminfo any, exitExpr any, k3s any, otherGprs any, otherChg any, ctx any, mod any) any {
	limreg := func() any { if alEq(alHead(liminfo), alSym("param")) { return xaO2UnrollPickLimreg(xaFnctxXfcenv(ctx)) }; return nil }()
	if (alEq(alHead(liminfo), alSym("param")) &&
		alEqual(alHead(nth(1, alTail(liminfo))), 1) &&
		(limreg == nil)) {
		return nil
	} else {
		ctxLoop := func() any {
			if (limreg == nil) {
				return ctx
			} else {
				return xaCtxReserveReg(
					xaCtxWithFreeregs(ctx, xaO2UnrollDropReg(xaFnctxXfcfreeregs(ctx), limreg, nil)),
					limreg,
				)
			}
		}()
		rI := nth(1, iloc)
		lp1 := xaCmodLabel(".Luex", mod)
		lexit := alHead(lp1)
		lp2 := xaCmodLabel(".Lu4", alTail(lp1))
		l4body := alHead(lp2)
		lp3 := xaCmodLabel(".Lu1", alTail(lp2))
		l1body := alHead(lp3)
		m1 := xaCgTightEntryGuard(rI, liminfo, limreg, dir, lexit, alTail(lp3))
		m2 := xaCgTightPreheader(rI, liminfo, limreg, dir, l4body, l1body, m1)
		m3 := xaEmit(m2, align16())
		m4 := xaEmit(m3, label(l4body))
		useI := xaO2UnrollOtherUseIP(otherChg, iname)
		r4 := xaCgTight4steps(useI, rI, dir, k3s, otherGprs, ctxLoop, m4)
		m5 := xaCgTight4back(rI, liminfo, limreg, dir, l4body, alTail(r4))
		m6 := xaCgTightCmpJcc(
			rI,
			liminfo,
			nil,
			func() any { if alEqual(dir, 1) { return "ge" }; return "le" }(),
			lexit,
			m5,
		)
		m7 := xaEmit(m6, label(l1body))
		r1 := xaCgTightRepeatStep(
			1,
			true,
			rI,
			func() any { if alEqual(dir, 1) { return 11 }; return 12 }(),
			k3s,
			otherGprs,
			alHead(r4),
			m7,
		)
		m8 := xaCgTightCmpJcc(
			rI,
			liminfo,
			nil,
			func() any { if alEqual(dir, 1) { return "l" }; return "g" }(),
			l1body,
			alTail(r1),
		)
		m9 := xaEmit(m8, label(lexit))
		mx := xaMax2(xaFnctxXfcmaxslot(ctx), xaFnctxXfcmaxslot(alHead(r1)))
		ctxEx := xaFnctxUpd(ctx, _maxslot, mx)
		return xaCgExpr(exitExpr, true, ctxEx, m9)
	}
}

// Analyze a tail `(if tst thn els)` form to extract counted-loop induction variable, direction, bound, exit, and self-call args.
func xaO2UnrollAnalyze(tst any, thn any, els any, ctx any, mod any) any {
	if ((pairp(tst) == nil) || (symbolp(alHead(tst)) == nil)) {
		return nil
	} else {
		op := alStr(alHead(tst))
		targs := alTail(tst)
		if ((!(alEqual(xaListLen(targs), 2))) || (xaUnshadowedBuiltinP(op, ctx, mod) == nil)) {
			return nil
		} else {
			fname := xaFnctxXfcfn(ctx)
			arity := xaListLen(xaFnctxXfcparams(ctx))
			sEls := xaO2UnrollMatchSelf(els, fname, arity, ctx)
			sThn := func() any { if (sEls == nil) { return xaO2UnrollMatchSelf(thn, fname, arity, ctx) }; return nil }()
			wanttrue := (sEls == nil)
			selfargs := func() any { if alTruthy(wanttrue) { return sThn }; return sEls }()
			exitExpr := func() any { if alTruthy(wanttrue) { return els }; return thn }()
			if ((selfargs == nil) || alTruthy(xaExprUsesVarP(exitExpr, fname))) {
				return nil
			} else {
				o1 := xaO2UnrollTryOrient(op, wanttrue, alHead(targs), nth(1, targs), selfargs, ctx, mod)
				res := func() any {
					if (o1 == nil) {
						fop := xaO2UnrollFlipOp(op)
						if (fop == nil) {
							return nil
						} else {
							return xaO2UnrollTryOrient(fop, wanttrue, nth(1, targs), alHead(targs), selfargs, ctx, mod)
						}
					} else {
						return o1
					}
				}()
				if (res == nil) {
					return nil
				} else {
					return []any{nth(0, res), nth(1, res), nth(2, res), nth(3, res), exitExpr, selfargs}
				}
			}
		}
	}
}

// Push expressions with current nested-let count onto the tight-loop register-pressure estimator stack.
func xaO2TightPushList(es any, cur any, stk any) any {
	if (es == nil) {
		return stk
	} else {
		return xaO2TightPushList(alTail(es), cur, alCons(alCons(alHead(es), cur), stk))
	}
}

// Push `let` binding RHSs onto the tight-loop let-depth estimator stack while incrementing the binding count.
func xaO2TightPushBnds(bnds any, cur any, stk any) any {
	if (bnds == nil) {
		return alCons(cur, stk)
	} else {
		b := alHead(bnds)
		s1 := func() any { if (pairp(b) && pairp(alTail(b))) { return alCons(alCons(nth(1, b), cur), stk) }; return stk }()
		return xaO2TightPushBnds(alTail(bnds), (cur + 1), s1)
	}
}

// Push `cond` clause expressions onto the tight-loop let-depth estimator stack.
func xaO2TightPushCond(cls any, cur any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaO2TightPushCond(alTail(cls), cur, xaO2TightPushList(cl, cur, stk))
		} else {
			return xaO2TightPushCond(alTail(cls), cur, stk)
		}
	}
}

// Push `case` clause bodies onto the tight-loop let-depth estimator stack.
func xaO2TightPushCase(cls any, cur any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaO2TightPushCase(alTail(cls), cur, xaO2TightPushList(alTail(cl), cur, stk))
		} else {
			return xaO2TightPushCase(alTail(cls), cur, stk)
		}
	}
}

// Compute the maximum simultaneous `let`/`let*`/`mv-let` binding depth across tight-loop expressions.
func xaO2TightMaxLetsLoop(stk any, mx any) any {
	if (stk == nil) {
		return mx
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		cur := alTail(top)
		nmx := xaMax2(mx, cur)
		if (pairp(expr) == nil) {
			return xaO2TightMaxLetsLoop(rem, nmx)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaO2TightMaxLetsLoop(xaO2TightPushList(expr, cur, rem), nmx)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit") || alEqual(hn, "lambda")) {
					return xaO2TightMaxLetsLoop(rem, nmx)
				} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
					if (pairp(args) && pairp(alTail(args))) {
						pr := xaO2TightPushBnds(alHead(args), cur, rem)
						ncur := alHead(pr)
						return xaO2TightMaxLetsLoop(xaO2TightPushList(alTail(args), ncur, alTail(pr)), xaMax2(nmx, ncur))
					} else {
						return xaO2TightMaxLetsLoop(rem, nmx)
					}
				} else if alEqual(hn, "mv-let") {
					if (pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
						ncur := (cur + xaListLen(alHead(args)))
						s1 := alCons(alCons(nth(1, args), cur), rem)
						return xaO2TightMaxLetsLoop(xaO2TightPushList(alTail(alTail(args)), ncur, s1), xaMax2(nmx, ncur))
					} else {
						return xaO2TightMaxLetsLoop(rem, nmx)
					}
				} else if alEqual(hn, "cond") {
					return xaO2TightMaxLetsLoop(xaO2TightPushCond(args, cur, rem), nmx)
				} else if alEqual(hn, "case") {
					if pairp(args) {
						return xaO2TightMaxLetsLoop(
							alCons(alCons(alHead(args), cur), xaO2TightPushCase(alTail(args), cur, rem)),
							nmx,
						)
					} else {
						return xaO2TightMaxLetsLoop(rem, nmx)
					}
				} else {
					return xaO2TightMaxLetsLoop(xaO2TightPushList(args, cur, rem), nmx)
				}
			}
		}
	}
}

// Estimate peak local-binding register demand to ensure leaf tight loops never exhaust callee-saved registers.
func xaO2TightMaxLets(exprs any) any {
	return xaO2TightMaxLetsLoop(xaO2TightPushList(exprs, 0, nil), 0)
}

// Verify XMM unboxability, call-freedom, and leaf register headroom before emitting a 4x-unrolled tight loop.
func xaCgTightTcoEmitIfOk(iname any, iloc any, dir any, liminfo any, exitExpr any, otherChg any, ctx any, mod any) any {
	sp := xaSelfSplitK3(otherChg, nil, nil)
	k3s := alHead(sp)
	otherGprs := alTail(sp)
	if ((xaListLen(k3s) > 4) || (xaSelfK3AllUnboxableP(k3s, 0, ctx, mod) == nil)) {
		return nil
	} else if ((!(k3s == nil)) &&
		(!(otherGprs == nil)) &&
		(xaO2CallfreeExprsP(xaSelfExtractArgs(otherGprs, nil), ctx, mod) == nil)) {
		return nil
	} else if (alTruthy(xaFnctxXfcleaf(ctx)) &&
		alTruthy(func() any {
			needLim := func() any {
				if (alEq(alHead(liminfo), alSym("param")) &&
					((xaO2UnrollPickLimreg(xaFnctxXfcenv(ctx)) == nil) == nil)) {
					return 1
				} else {
					return 0
				}
			}()
			maxLets := xaO2TightMaxLets(alCons(exitExpr, xaSelfExtractArgs(otherGprs, nil)))
			return (xaListLen(xaFnctxXfcfreeregs(ctx)) < (needLim + maxLets))
		}())) {
		return nil
	} else {
		return xaCgTightEmitLoop(iname, iloc, dir, liminfo, exitExpr, k3s, otherGprs, otherChg, ctx, mod)
	}
}

// Attempt to recognize and compile a counted self-TCO `(if ...)` function body as a 4x-unrolled inverted loop.
func xaCgTightTcoTry(e0 any, ctx any, mod any) any {
	args := alTail(e0)
	info := xaO2UnrollAnalyze(alHead(args), nth(1, args), nth(2, args), ctx, mod)
	if (info == nil) {
		return nil
	} else {
		iname := nth(0, info)
		iloc := nth(1, info)
		dir := nth(2, info)
		liminfo := nth(3, info)
		exitExpr := nth(4, info)
		selfargs := nth(5, info)
		chg := xaSelfCollectChanged(selfargs, xaFnctxXfcparams(ctx), xaFnctxXfcparlocs(ctx), ctx, nil)
		if ((chg == nil) || (xaO2UnrollAllRegsP(chg) == nil)) {
			return nil
		} else {
			ptypes := xaTypFnParams(xaFnctxXfcfn(ctx), mod)
			guards := func() any {
				if (ptypes == nil) {
					return nil
				} else {
					return xaSelfCollectGuards(
						selfargs,
						xaFnctxXfcparams(ctx),
						xaFnctxXfcparlocs(ctx),
						ptypes,
						ctx,
						mod,
						nil,
					)
				}
			}()
			if ((guards == nil) == nil) {
				return nil
			} else {
				otherChg := xaO2UnrollOtherChg(chg, iname, nil)
				if (xaO2UnrollAllSafeP(otherChg, ctx, mod) == nil) {
					return nil
				} else {
					return xaCgTightTcoEmitIfOk(iname, iloc, dir, liminfo, exitExpr, otherChg, ctx, mod)
				}
			}
		}
	}
}

// Entry gate for `-O2` tight self-TCO loop inversion + 4x unrolling, falling back to normal `xa-cg-seq` if ineligible.
func xaCgTightTcoSeq(forms any, intail any, ctx any, mod any) any {
	if (alEqual(intail, true) &&
		alTruthy(xaCmodO2P(mod)) &&
		(xaCmodXcmprof(mod) == nil) &&
		(xaCmodSandboxP(mod) == nil) &&
		alEqual(xaFnctxXfcinlinedepth(ctx), 0) &&
		(alLen(xaFnctxXfcfn(ctx)) > 0) &&
		(alLen(xaFnctxXfcbodylbl(ctx)) > 0) &&
		(xaFnctxXfcboxed(ctx) == nil) &&
		(xaFnctxXfccapt(ctx) == nil) &&
		(xaFnctxXfcmut(ctx) == nil)) {
		if (pairp(forms) && (alTail(forms) == nil)) {
			e0 := alHead(forms)
			if (pairp(e0) &&
				symbolp(alHead(e0)) &&
				alEqual(alStr(alHead(e0)), "if") &&
				alEqual(xaListLen(alTail(e0)), 3)) {
				res := xaCgTightTcoTry(e0, ctx, mod)
				if (res == nil) {
					return xaCgSeq(forms, intail, ctx, mod)
				} else {
					return res
				}
			} else {
				return xaCgSeq(forms, intail, ctx, mod)
			}
		} else {
			return xaCgSeq(forms, intail, ctx, mod)
		}
	} else {
		return xaCgSeq(forms, intail, ctx, mod)
	}
}

// Load a GPR value from an `rsp`-relative slot inside a frameless `$f64` ABI function.
func xaF64abiEmitLoadSlot(sl any, reg any, mod any) any {
	return xaEmit(mod, movRm(reg, 4, (sl * 8)))
}

// Store a GPR value into an `rsp`-relative slot inside a frameless `$f64` ABI function.
func xaF64abiEmitStoreSlot(sl any, reg any, mod any) any {
	return xaEmit(mod, movMr(4, (sl * 8), reg))
}

// Load an unboxed `f64` from an `rsp`-relative slot into an XMM register in `$f64` ABI codegen.
func xaF64abiEmitLoadXmm(sl any, xreg any, mod any) any {
	return xaEmit(mod, movsdXm(xreg, 4, (sl * 8)))
}

// Store an unboxed `f64` from an XMM register into an `rsp`-relative slot in `$f64` ABI codegen.
func xaF64abiEmitStoreXmm(sl any, xreg any, mod any) any {
	return xaEmit(mod, movsdMx(4, (sl * 8), xreg))
}

// Read the shared epilogue return label stored in the `$f64` ABI context's `capt` slot.
func xaF64abiCtxRetlbl(ctx any) any {
	return alHead(xaFnctxXfccapt(ctx))
}

// Read the list of deferred `$f64` tail-call trampolines accumulated in the `$f64` ABI context.
func xaF64abiCtxThunks(ctx any) any {
	return alTail(xaFnctxXfccapt(ctx))
}

// Register a deferred `(thunk-label . target-label)` tail-call trampoline for a frameless `$f64` ABI function.
func xaF64abiCtxAddThunk(ctx any, tlbl any, dest any) any {
	c := xaFnctxXfccapt(ctx)
	nc := alCons(alHead(c), alCons(alCons(tlbl, dest), alTail(c)))
	return xaFnctxUpd(ctx, _capt, nc)
}

// Merge max-slot watermark and accumulated tail-call thunks back into an outer `$f64` ABI context.
func xaF64abiCtxMerge(dstctx any, srcctx any) any {
	mx := xaMax2(xaFnctxXfcmaxslot(dstctx), xaFnctxXfcmaxslot(srcctx))
	return xaFnctxUpd(dstctx, _maxslot, mx, _capt, xaFnctxXfccapt(srcctx))
}

// Propagate the high-water max-slot count into the updated sequential `$f64` ABI context.
func xaF64abiCtxMergeOpen(dstctx any, srcctx any) any {
	mx := xaMax2(xaFnctxXfcmaxslot(dstctx), xaFnctxXfcmaxslot(srcctx))
	return xaFnctxUpd(srcctx, _maxslot, mx)
}

// Emit a jump to the shared `$f64` ABI epilogue label when finishing a tail-position expression.
func xaF64abiFinishRet(intail any, ctx any, mod any) any {
	if alEqual(intail, true) {
		return xaEmit(mod, jmp(xaF64abiCtxRetlbl(ctx)))
	} else {
		return mod
	}
}

// Check whether an expression is a non-`f64` atom loadable directly into a GPR inside `$f64` ABI codegen.
func xaF64abiAtomOkP(expr any, ctx any) any {
	if symbolp(expr) {
		return (!(alEqual(xaLexLookup(alStr(expr), xaFnctxXfcfix(ctx)), "f64")))
	} else {
		return xaAtomP(expr)
	}
}

// Evaluate a binary GPR argument pair into `rdi`/`rsi` using `rsp`-relative spills inside `$f64` ABI functions.
func xaF64abiPairArgs(e1 any, e2 any, ctx any, mod any) any {
	if alTruthy(xaF64abiAtomOkP(e2, ctx)) {
		if alTruthy(xaAtomP(e1)) {
			m1 := xaEmitAtomInto(e1, 7, ctx, mod)
			return alCons(ctx, xaEmitAtomInto(e2, 6, ctx, m1))
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgF64abiEmitGpr(e1, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaEmit(alTail(r1), movRr(7, 0))
			return alCons(ctx1, xaEmitAtomInto(e2, 6, ctx1, m1))
		}
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlot(ctx)
		s0 := alHead(sp)
		ctx1 := alTail(sp)
		r1 := xaCgF64abiEmitGpr(e1, ctx1, mod)
		ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1)
		m1 := xaEmit(alTail(r1), movMr(4, (s0 * 8), 0))
		r2 := xaCgF64abiEmitGpr(e2, ctx2, m1)
		ctx3 := xaCtxRestoreCar(saved, r2)
		return alCons(ctx3, xaEmit(xaEmit(alTail(r2), movRr(6, 0)), movRm(7, 4, (s0 * 8))))
	}
}

// Emit a 1-argument GPR runtime call inside a `$f64` ABI function.
func xaF64abiFixed1(flbl any, a0 any, ctx any, mod any) any {
	if alTruthy(xaAtomP(a0)) {
		m1 := xaEmitAtomInto(a0, 7, ctx, mod)
		return alCons(ctx, xaEmit(m1, call(flbl)))
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitGpr(a0, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), movRr(7, 0))
		return alCons(ctx1, xaEmit(m1, call(flbl)))
	}
}

// Emit a 2-argument GPR runtime call inside a `$f64` ABI function.
func xaF64abiFixed2(flbl any, a0 any, a1 any, ctx any, mod any) any {
	pr := xaF64abiPairArgs(a0, a1, ctx, mod)
	return alCons(alHead(pr), xaEmit(alTail(pr), call(flbl)))
}

// Emit a 3-argument GPR runtime call (`rdi`/`rsi`/`rdx`) using `rsp`-relative spills inside a `$f64` ABI function.
func xaF64abiFixed3(flbl any, a0 any, a1 any, a2 any, ctx any, mod any) any {
	if alTruthy(xaF64abiAtomOkP(a2, ctx)) {
		pr := xaF64abiPairArgs(a0, a1, ctx, mod)
		m1 := xaEmitAtomInto(a2, 2, alHead(pr), alTail(pr))
		return alCons(alHead(pr), xaEmit(m1, call(flbl)))
	} else {
		saved := xaFnctxXfcslot(ctx)
		sp := xaCtxAllocSlots(2, ctx)
		s0 := alHead(sp)
		ctx1 := alTail(sp)
		r1 := xaCgF64abiEmitGpr(a0, ctx1, mod)
		ctx2 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1)
		m1 := xaEmit(alTail(r1), movMr(4, (s0 * 8), 0))
		r2 := xaCgF64abiEmitGpr(a1, ctx2, m1)
		ctx3 := xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r2)
		m2 := xaEmit(alTail(r2), movMr(4, ((s0 + 1) * 8), 0))
		r3 := xaCgF64abiEmitGpr(a2, ctx3, m2)
		ctx4 := xaCtxRestoreCar(saved, r3)
		return alCons(ctx4, xaEmit(
			xaEmit(alTail(r3), movRr(2, 0)),
			movRm(7, 4, (s0 * 8)),
			movRm(6, 4, ((s0 + 1) * 8)),
			call(flbl),
		))
	}
}

// Check whether every argument expression produces an unboxed `f64` under `$f64` ABI type rules.
func xaF64abiAllF64P(args any, ctx any, mod any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xaF64abiRtIsF64P(alHead(args), ctx, mod)) {
		return xaF64abiAllF64P(alTail(args), ctx, mod)
	} else {
		return nil
	}
}

// Extend a `$f64` ABI context's type map with `let` or `let*` bindings to classify whether the body produces an `f64`.
func xaF64abiRtLetExtend(isstar any, bnds any, origctx any, ctx any, mod any) any {
	if (bnds == nil) {
		return ctx
	} else {
		b := alHead(bnds)
		vn := alStr(alHead(b))
		rhs := nth(1, b)
		evalctx := func() any { if alTruthy(isstar) { return ctx }; return origctx }()
		isf := xaF64abiRtIsF64P(rhs, evalctx, mod)
		vt := func() any { if alTruthy(isf) { return "f64" }; return xaExprType(rhs, evalctx, mod) }()
		nctx := xaCtxWithFix(
			xaCtxWithEnv(ctx, alCons(alCons(vn, []any{4, 0, 0}), xaFnctxXfcenv(ctx))),
			alCons(alCons(vn, vt), xaFnctxXfcfix(ctx)),
		)
		return xaF64abiRtLetExtend(isstar, alTail(bnds), origctx, nctx, mod)
	}
}

// Verify every `cond` clause body produces an unboxed `f64` under `$f64` ABI codegen.
func xaF64abiRtCondF64P(cls any, ctx any, mod any) any {
	if (cls == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (pairp(alTail(cl)) && alTruthy(xaF64abiRtIsF64P(xaTypeLastExpr(alTail(cl)), ctx, mod))) {
			return xaF64abiRtCondF64P(alTail(cls), ctx, mod)
		} else {
			return nil
		}
	}
}

// Determine whether an expression evaluates directly to an unboxed `f64` inside a `$f64` ABI function.
func xaF64abiRtIsF64P(expr any, ctx any, mod any) any {
	if symbolp(expr) {
		return alEqual(xaLexLookup(alStr(expr), xaFnctxXfcfix(ctx)), "f64")
	} else if ((pairp(expr) == nil) || (symbolp(alHead(expr)) == nil)) {
		return nil
	} else {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		argc := xaListLen(args)
		if (!(xaLexLookup(hn, xaFnctxXfcenv(ctx)) == nil)) {
			return nil
		} else if alEqual(hn, "progn") {
			return alAnd(pairp(args), func() any { return xaF64abiRtIsF64P(xaTypeLastExpr(args), ctx, mod) })
		} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
			return alAnd(
				pairp(args),
				func() any {
					return alAnd(
						pairp(alTail(args)),
						func() any {
							return func() any {
								ectx := xaF64abiRtLetExtend(alEqual(hn, "let*"), alHead(args), ctx, ctx, mod)
								return xaF64abiRtIsF64P(xaTypeLastExpr(alTail(args)), ectx, mod)
							}()
						},
					)
				},
			)
		} else if alEqual(hn, "cond") {
			return alAnd(pairp(args), func() any { return xaF64abiRtCondF64P(args, ctx, mod) })
		} else if (alEqual(hn, "if") && alEqual(argc, 3)) {
			return xaF64abiAllF64P(alTail(args), ctx, mod)
		} else {
			if alTruthy(xaSbHasP(hn, xaCmodXcmfuns(mod))) {
				return alOr(xaO2FnF64abiP(hn, mod), func() any { return pairp(xaF64StructAccIdx(hn, args, ctx, mod)) })
			} else {
				return alOr(
					(alEqual(argc, 1) && (alEqual(hn, "f64") || alEqual(hn, "f64sqrt"))),
					func() any {
						return alOr(
							(alEqual(argc, 2) &&
								(alEqual(hn, "f64+") || alEqual(hn, "f64-") || alEqual(hn, "f64*") || alEqual(hn, "f64/"))),
							func() any {
								return alOr(
									(alEqual(argc, 2) && (alEqual(hn, "__xa_raw_f64_ref") || alEqual(hn, "f64-vec-ref"))),
									func() any {
										return alOr(
											(alEqual(argc, 2) &&
												alEqual(hn, "at") &&
												alEqual(xaExprType(alHead(args), ctx, mod), "f64-vec")),
											func() any {
												return alAnd(
													(argc >= 2),
													func() any {
														return alAnd(
															(alEqual(hn, "+") || alEqual(hn, "-") || alEqual(hn, "*") || alEqual(hn, "/")),
															func() any {
																return xaF64abiAllF64P(args, ctx, mod)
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
}

// Check whether evaluating an `f64` RHS subexpression may issue a call that clobbers caller-saved XMM registers.
func xaF64abiHasCallLoop(stk any, ctx any, mod any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (symbolp(e) || numberp(e)) {
			return xaF64abiHasCallLoop(rem, ctx, mod)
		} else if ((pairp(e) == nil) || (symbolp(alHead(e)) == nil)) {
			return true
		} else {
			hn := alStr(alHead(e))
			args := alTail(e)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaF64abiHasCallLoop(rem, ctx, mod)
			} else if (alTruthy(xaUnshadowedBuiltinP(hn, ctx, mod)) &&
				(alEqual(hn, "f64+") ||
					alEqual(hn, "f64-") ||
					alEqual(hn, "f64*") ||
					alEqual(hn, "f64/") ||
					alEqual(hn, "f64sqrt") ||
					alEqual(hn, "+") ||
					alEqual(hn, "-") ||
					alEqual(hn, "*") ||
					alEqual(hn, "/"))) {
				return xaF64abiHasCallLoop(xaAppendFast(args, rem), ctx, mod)
			} else {
				return true
			}
		}
	}
}

// Allocate `cnt` `rsp`-relative spill slots and return their slot indices paired with the updated context.
func xaCgF64abiAllocLocs(cnt any, ctx any, acc any) any {
	if (cnt <= 0) {
		return alCons(reverse(acc), ctx)
	} else {
		sp := xaCtxAllocSlot(ctx)
		return xaCgF64abiAllocLocs((cnt - 1), alTail(sp), alCons(alHead(sp), acc))
	}
}

// Evaluate mixed `f64` and GPR arguments for a nested `$f64` ABI call into their allocated `rsp`-relative staging slots.
func xaCgF64abiInEvalArgs(ptypes any, args any, flocs any, glocs any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, mod)
	} else {
		pt := alHead(ptypes)
		arg := alHead(args)
		saved := xaFnctxXfcslot(ctx)
		if alEqual(pt, "f64") {
			rr := xaCgF64abiEmitF64(arg, 0, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, rr)
			m1 := xaF64abiEmitStoreXmm(alHead(flocs), 0, alTail(rr))
			return xaCgF64abiInEvalArgs(alTail(ptypes), alTail(args), alTail(flocs), glocs, ctx1, m1)
		} else {
			rr := xaCgF64abiEmitGpr(arg, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, rr)
			m1 := xaF64abiEmitStoreSlot(alHead(glocs), 0, alTail(rr))
			return xaCgF64abiInEvalArgs(alTail(ptypes), alTail(args), flocs, alTail(glocs), ctx1, m1)
		}
	}
}

// Load staged unboxed `f64` call arguments from `rsp`-relative slots into `xmm0..k-1`.
func xaCgF64abiLoadXmmList(flocs any, idx any, mod any) any {
	if (flocs == nil) {
		return mod
	} else {
		return xaCgF64abiLoadXmmList(alTail(flocs), (idx + 1), xaF64abiEmitLoadXmm(alHead(flocs), idx, mod))
	}
}

// Load staged GPR call arguments from `rsp`-relative slots into System V argument registers.
func xaCgF64abiLoadGprList(glocs any, idx any, mod any) any {
	if (glocs == nil) {
		return mod
	} else {
		return xaCgF64abiLoadGprList(
			alTail(glocs),
			(idx + 1),
			xaF64abiEmitLoadSlot(alHead(glocs), xaArgReg(idx), mod),
		)
	}
}

// Save live caller XMM registers `xmm0..k-1` into `rsp`-relative spill slots before a nested call.
func xaCgF64abiSaveXmms(idx any, slocs any, mod any) any {
	if (slocs == nil) {
		return mod
	} else {
		return xaCgF64abiSaveXmms((idx + 1), alTail(slocs), xaF64abiEmitStoreXmm(alHead(slocs), idx, mod))
	}
}

// Restore caller XMM registers `xmm0..k-1` from `rsp`-relative spill slots after a nested call.
func xaCgF64abiRestXmms(idx any, slocs any, mod any) any {
	if (slocs == nil) {
		return mod
	} else {
		return xaCgF64abiRestXmms((idx + 1), alTail(slocs), xaF64abiEmitLoadXmm(alHead(slocs), idx, mod))
	}
}

// Emit a call (or deferred epilogue tail-jump thunk) to another function's `$f64` unboxed-ABI entry point.
func xaCgF64abiCallOther(hname any, args any, dstxmm any, intail any, ctx any, mod any) any {
	frec := xaSbGetVal(hname, xaCmodXcmfuns(mod))
	flbl := xaFnLblOf(alHead(frec), hname, mod)
	ptypes := xaTypFnParams(hname, mod)
	cts := xaF64abiCountParts(ptypes, 0, 0)
	ngpr := alHead(cts)
	nf64 := alTail(cts)
	savecnt := func() any { if alEqual(intail, true) { return 0 }; return dstxmm }()
	saved := xaFnctxXfcslot(ctx)
	sa := xaCgF64abiAllocLocs(savecnt, ctx, nil)
	fa := xaCgF64abiAllocLocs(nf64, alTail(sa), nil)
	ga := xaCgF64abiAllocLocs(ngpr, alTail(fa), nil)
	slocs := alHead(sa)
	flocs := alHead(fa)
	glocs := alHead(ga)
	ctx0 := alTail(ga)
	m0 := xaCgF64abiSaveXmms(0, slocs, mod)
	ev := xaCgF64abiInEvalArgs(ptypes, args, flocs, glocs, ctx0, m0)
	ctx1 := xaCtxRestoreCar(saved, ev)
	m1 := xaCgF64abiLoadXmmList(flocs, 0, alTail(ev))
	m2 := xaCgF64abiLoadGprList(glocs, 0, m1)
	dest := alCat(flbl, "$f64")
	if alEqual(intail, true) {
		lp := xaCmodLabel(".Ltc", m2)
		tlbl := alHead(lp)
		m3 := xaEmit(alTail(lp), jmp(tlbl))
		return alCons(xaF64abiCtxAddThunk(ctx1, tlbl, dest), m3)
	} else {
		m3 := xaEmit(m2, call(dest))
		__th_1 := func() any { if (dstxmm > 0) { return xaEmit(m3, movsdXx(dstxmm, 0)) }; return m3 }()
		__th_2 := xaCgF64abiRestXmms(0, slocs, __th_1)
		return alCons(ctx1, __th_2)
	}
}

// Evaluate multiple changed self-TCO arguments into temporary `rsp`-relative slots inside a `$f64` ABI function.
func xaCgF64abiSelfEvalChg(chg any, tmplocs any, ctx any, mod any) any {
	if (chg == nil) {
		return alCons(ctx, mod)
	} else {
		it := alHead(chg)
		arg := nth(0, it)
		pname := nth(1, it)
		tsl := alHead(tmplocs)
		saved := xaFnctxXfcslot(ctx)
		if alEqual(xaLexLookup(pname, xaFnctxXfcfix(ctx)), "f64") {
			rr := xaCgF64abiEmitF64(arg, 0, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, rr)
			m1 := xaF64abiEmitStoreXmm(tsl, 0, alTail(rr))
			return xaCgF64abiSelfEvalChg(alTail(chg), alTail(tmplocs), ctx1, m1)
		} else {
			rr := xaCgF64abiEmitGpr(arg, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, rr)
			m1 := xaF64abiEmitStoreSlot(tsl, 0, alTail(rr))
			return xaCgF64abiSelfEvalChg(alTail(chg), alTail(tmplocs), ctx1, m1)
		}
	}
}

// Copy evaluated self-TCO temporaries into parameter `rsp`-relative slots inside a `$f64` ABI function.
func xaCgF64abiSelfCopyChg(chg any, tmplocs any, ctx any, mod any) any {
	if (chg == nil) {
		return mod
	} else {
		it := alHead(chg)
		pname := nth(1, it)
		loc := nth(2, it)
		tsl := alHead(tmplocs)
		psl := nth(1, loc)
		m1 := func() any { if alEqual(xaLexLookup(pname, xaFnctxXfcfix(ctx)), "f64") { return xaF64abiEmitStoreXmm(psl, 0, xaF64abiEmitLoadXmm(tsl, 0, mod)) }; return xaF64abiEmitStoreSlot(psl, 0, xaF64abiEmitLoadSlot(tsl, 0, mod)) }()
		return xaCgF64abiSelfCopyChg(alTail(chg), alTail(tmplocs), ctx, m1)
	}
}

// Compile a self-recursive tail call inside a `$f64` ABI function by updating changed `rsp` slots and jumping to the body label.
func xaCgF64abiSelfTco(args any, ctx any, mod any) any {
	chg := xaSelfCollectChanged(args, xaFnctxXfcparams(ctx), xaFnctxXfcparlocs(ctx), ctx, nil)
	if (chg == nil) {
		return alCons(ctx, xaEmit(mod, jmp(xaFnctxXfcbodylbl(ctx))))
	} else if (alTail(chg) == nil) {
		it := alHead(chg)
		arg := nth(0, it)
		pname := nth(1, it)
		psl := nth(1, nth(2, it))
		saved := xaFnctxXfcslot(ctx)
		if alEqual(xaLexLookup(pname, xaFnctxXfcfix(ctx)), "f64") {
			rr := xaCgF64abiEmitF64(arg, 0, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, rr)
			m1 := xaF64abiEmitStoreXmm(psl, 0, alTail(rr))
			return alCons(ctx1, xaEmit(m1, jmp(xaFnctxXfcbodylbl(ctx1))))
		} else {
			rr := xaCgF64abiEmitGpr(arg, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, rr)
			m1 := xaF64abiEmitStoreSlot(psl, 0, alTail(rr))
			return alCons(ctx1, xaEmit(m1, jmp(xaFnctxXfcbodylbl(ctx1))))
		}
	} else {
		nchg := xaListLen(chg)
		saved := xaFnctxXfcslot(ctx)
		ta := xaCgF64abiAllocLocs(nchg, ctx, nil)
		tmplocs := alHead(ta)
		ev := xaCgF64abiSelfEvalChg(chg, tmplocs, alTail(ta), mod)
		ctx1 := xaCtxRestoreCar(saved, ev)
		m1 := xaCgF64abiSelfCopyChg(chg, tmplocs, ctx1, alTail(ev))
		return alCons(ctx1, xaEmit(m1, jmp(xaFnctxXfcbodylbl(ctx1))))
	}
}

// Evaluate parallel `let` RHSs into `rsp`-relative slots (unboxed `f64` or tagged GPR) inside a `$f64` ABI function.
func xaCgF64abiBindLetEval(bnds any, outerctx any, ctx any, mod any, acc any) any {
	if (bnds == nil) {
		return []any{reverse(acc), ctx, mod}
	} else {
		b := alHead(bnds)
		vn := alStr(alHead(b))
		rhs := nth(1, b)
		sp := xaCtxAllocSlot(ctx)
		sl := alHead(sp)
		ctx1 := alTail(sp)
		evctx := xaCtxWithFix(
			xaCtxWithEnv(xaCtxRestoreSlot(xaFnctxXfcslot(ctx1), outerctx), xaFnctxXfcenv(outerctx)),
			xaFnctxXfcfix(outerctx),
		)
		evctx2 := xaFnctxUpd(
			evctx,
			_maxslot,
			xaFnctxXfcmaxslot(ctx1),
			_boxed,
			nil,
			_capt,
			xaFnctxXfccapt(ctx1),
			_mut,
			nil,
			_leaf,
			nil,
			_freeregs,
			nil,
			_inlinedepth,
			0,
		)
		if alTruthy(xaF64abiRtIsF64P(rhs, outerctx, mod)) {
			rr := xaCgF64abiEmitF64(rhs, 0, nil, evctx2, mod)
			ctx2 := xaF64abiCtxMerge(ctx1, alHead(rr))
			m1 := xaF64abiEmitStoreXmm(sl, 0, alTail(rr))
			return xaCgF64abiBindLetEval(
				alTail(bnds),
				outerctx,
				ctx2,
				m1,
				alCons([]any{vn, []any{4, sl, 0}, "f64", rhs}, acc),
			)
		} else {
			rr := xaCgF64abiEmitGpr(rhs, evctx2, mod)
			ctx2 := xaF64abiCtxMerge(ctx1, alHead(rr))
			m1 := xaF64abiEmitStoreSlot(sl, 0, alTail(rr))
			ty := xaExprType(rhs, outerctx, mod)
			return xaCgF64abiBindLetEval(
				alTail(bnds),
				outerctx,
				ctx2,
				m1,
				alCons([]any{vn, []any{4, sl, 0}, ty, rhs}, acc),
			)
		}
	}
}

// Install parallel `let` bindings and derived BCE facts into a `$f64` ABI body context.
func xaCgF64abiBindLetApplyLoop(pairs any, allpairs any, origctx any, origfix any, ctx any, mod any) any {
	if (pairs == nil) {
		return ctx
	} else {
		p := alHead(pairs)
		vn := nth(0, p)
		loc := nth(1, p)
		ty := nth(2, p)
		rhs := nth(3, p)
		nenv := alCons(alCons(vn, loc), xaFnctxXfcenv(ctx))
		nfix0 := alCons(alCons(vn, ty), xaFnctxXfcfix(ctx))
		nfix := func() any {
			if alTruthy(xaBceNameInPairsP(vn, alTail(pairs))) {
				return nfix0
			} else {
				rhsctx := xaCtxWithFix(origctx, origfix)
				urhs := func() any { if alTruthy(xaUqWrapP(rhs)) { return nth(1, alTail(rhs)) }; return rhs }()
				lv := xaBceLenArg(urhs, rhsctx, mod)
				shadp := func() any { if (lv == nil) { return nil }; return xaBceNameInPairsP(lv, allpairs) }()
				return xaBceAddBndChk(vn, loc, rhs, rhsctx, nenv, nfix0, shadp, mod)
			}
		}()
		nctx := xaCtxWithFix(xaCtxWithEnv(ctx, nenv), nfix)
		return xaCgF64abiBindLetApplyLoop(alTail(pairs), allpairs, origctx, origfix, nctx, mod)
	}
}

// Entry point binding evaluated parallel `let` slots into a `$f64` ABI body context.
func xaCgF64abiBindLetApply(pairs any, origctx any, origfix any, ctx any, mod any) any {
	return xaCgF64abiBindLetApplyLoop(pairs, pairs, origctx, origfix, ctx, mod)
}

// Sequentially evaluate and bind `let*` slots (unboxed `f64` or tagged GPR with BCE facts) inside a `$f64` ABI function.
func xaCgF64abiBindLetstar(bnds any, ctx any, mod any) any {
	if (bnds == nil) {
		return alCons(ctx, mod)
	} else {
		b := alHead(bnds)
		vn := alStr(alHead(b))
		rhs := nth(1, b)
		sp := xaCtxAllocSlot(ctx)
		sl := alHead(sp)
		ctx1 := alTail(sp)
		loc := []any{4, sl, 0}
		if alTruthy(xaF64abiRtIsF64P(rhs, ctx, mod)) {
			rr := xaCgF64abiEmitF64(rhs, 0, nil, ctx1, mod)
			ctx2 := xaF64abiCtxMergeOpen(ctx1, alHead(rr))
			m1 := xaF64abiEmitStoreXmm(sl, 0, alTail(rr))
			nenv := alCons(alCons(vn, loc), xaFnctxXfcenv(ctx2))
			nfix := alCons(alCons(vn, "f64"), xaFnctxXfcfix(ctx2))
			ctx3 := xaCtxWithFix(xaCtxWithEnv(ctx2, nenv), nfix)
			return xaCgF64abiBindLetstar(alTail(bnds), ctx3, m1)
		} else {
			rr := xaCgF64abiEmitGpr(rhs, ctx1, mod)
			ctx2 := xaF64abiCtxMergeOpen(ctx1, alHead(rr))
			m1 := xaF64abiEmitStoreSlot(sl, 0, alTail(rr))
			ty := xaExprType(rhs, ctx, mod)
			nenv := alCons(alCons(vn, loc), xaFnctxXfcenv(ctx2))
			nfix0 := alCons(alCons(vn, ty), xaFnctxXfcfix(ctx2))
			nfix := xaBceAddBnd(vn, loc, rhs, ctx, nenv, nfix0, m1)
			ctx3 := xaCtxWithFix(xaCtxWithEnv(ctx2, nenv), nfix)
			return xaCgF64abiBindLetstar(alTail(bnds), ctx3, m1)
		}
	}
}

// Compile an expression sequence whose final expression yields an unboxed `f64` in `dstxmm`.
func xaCgF64abiEmitF64Seq(forms any, dstxmm any, intail any, ctx any, mod any) any {
	if (forms == nil) {
		return alCons(ctx, mod)
	} else if (alTail(forms) == nil) {
		return xaCgF64abiEmitF64(alHead(forms), dstxmm, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitGpr(alHead(forms), ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return xaCgF64abiEmitF64Seq(alTail(forms), dstxmm, intail, ctx1, alTail(r1))
	}
}

// Compile a `cond` returning an unboxed `f64` inside a `$f64` ABI function.
func xaCgF64abiEmitF64Cond(cls any, dstxmm any, intail any, ctx any, mod any) any {
	if (cls == nil) {
		return alCons(ctx, mod)
	} else {
		savedfix := xaFnctxXfcfix(ctx)
		lp := xaCmodLabel(".Lfc", mod)
		ldone := alHead(lp)
		rr := xaCgF64abiEmitF64CondLoop(cls, ldone, dstxmm, intail, ctx, alTail(lp))
		ctxf := xaCtxWithFix(alHead(rr), savedfix)
		if alEqual(intail, true) {
			return alCons(ctxf, alTail(rr))
		} else {
			return alCons(ctxf, xaEmit(alTail(rr), label(ldone)))
		}
	}
}

// Emit sequential branches for an unboxed `f64`-returning `cond` with flow-sensitive true/false narrowing.
func xaCgF64abiEmitF64CondLoop(cls any, ldone any, dstxmm any, intail any, ctx any, mod any) any {
	cl := alHead(cls)
	tst := alHead(cl)
	body := alTail(cl)
	if (alEqual(tst, true) && (xaLexLookup("t", xaFnctxXfcenv(ctx)) == nil)) {
		return xaCgF64abiEmitF64Seq(body, dstxmm, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		np := xaCmodLabel(".Lfn", mod)
		lnxt := alHead(np)
		rtst := xaCgF64abiBranch(tst, nil, lnxt, ctx, alTail(np))
		ctx1 := xaCtxRestoreCar(saved, rtst)
		ctxThn := xaNarrowCtxForTest(tst, ctx1, alTail(rtst))
		rb := xaCgF64abiEmitF64Seq(body, dstxmm, intail, ctxThn, alTail(rtst))
		ctx2 := xaCtxWithFix(xaCtxRestoreCar(saved, rb), xaFnctxXfcfix(ctx1))
		m1 := func() any { if alEqual(intail, true) { return alTail(rb) }; return xaEmit(alTail(rb), jmp(ldone)) }()
		m2 := xaEmit(m1, label(lnxt))
		ctxEls := xaNarrowCtxForFalse(tst, ctx2, m2)
		return xaCgF64abiEmitF64CondLoop(alTail(cls), ldone, dstxmm, intail, ctxEls, m2)
	}
}

// Emit an unboxed `f64-vec-ref` directly into `dstxmm` inside a `$f64` ABI function with BCE bounds-check elision.
func xaCgF64abiVecref(v any, i any, dstxmm any, ctx any, mod any) any {
	inb := xaBceInboundsP(v, i, ctx, mod)
	if (numberp(i) && (i >= 0) && (i <= 268435455)) {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitGpr(v, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return alCons(ctx1, xaEmit(
			func() any { if alTruthy(inb) { return alTail(r1) }; return xaEmit(xaEmit(alTail(r1), movRm(1, 0, 3)), cmpRi(1, i), jcc("be", "rt_prim_oob")) }(),
			movRm(0, 0, (11 + (i * 8))),
			movqXr(dstxmm, 0),
		))
	} else {
		pr := xaF64abiPairArgs(v, i, ctx, mod)
		m3 := func() any {
			if alTruthy(inb) {
				return alTail(pr)
			} else {
				m1 := xaEmit(alTail(pr), movRm(1, 7, 3), shlRi(1, 3))
				lp := xaCmodLabel(".Lfvp", m1)
				lpos := alHead(lp)
				return xaEmit(
					xaEmit(alTail(lp), cmpRi(6, 0)),
					jcc("ge", lpos),
					addRr(6, 1),
					label(lpos),
					cmpRr(6, 1),
					jcc("ae", "rt_prim_oob"),
				)
			}
		}()
		m4 := xaEmit(m3, leaRm(2, 7, 11))
		m5 := xaEmit(m4, addRr(2, 6))
		m6 := xaEmit(m5, movRm(0, 2, 0))
		return alCons(alHead(pr), xaEmit(m6, movqXr(dstxmm, 0)))
	}
}

// Emit unboxed `f64` compound forms (`if`/`cond`/`let`/`let*`/struct getters/self-TCO/`$f64` calls/SSE2 arithmetic) into `dstxmm`.
func xaCgF64abiEmitF64Op(expr any, dstxmm any, intail any, ctx any, mod any) any {
	hn := alStr(alHead(expr))
	args := alTail(expr)
	argc := xaListLen(args)
	if alEqual(hn, "if") {
		saved := xaFnctxXfcslot(ctx)
		savedfix := xaFnctxXfcfix(ctx)
		lepair := xaCmodLabel(".Lfe", mod)
		lels := alHead(lepair)
		rtst := xaCgF64abiBranch(alHead(args), nil, lels, ctx, alTail(lepair))
		ctx1 := xaCtxRestoreCar(saved, rtst)
		ctxThn := xaNarrowCtxForTest(alHead(args), ctx1, alTail(rtst))
		rthn := xaCgF64abiEmitF64(nth(1, args), dstxmm, intail, ctxThn, alTail(rtst))
		ctx2 := xaCtxWithFix(xaCtxRestoreCar(saved, rthn), savedfix)
		ctxEls := xaNarrowCtxForFalse(alHead(args), ctx2, alTail(rthn))
		if alEqual(intail, true) {
			m1 := xaEmit(alTail(rthn), label(lels))
			rels := xaCgF64abiEmitF64(nth(2, args), dstxmm, true, ctxEls, m1)
			return alCons(xaCtxWithFix(xaCtxRestoreCar(saved, rels), savedfix), alTail(rels))
		} else {
			ldpair := xaCmodLabel(".Lfd", alTail(rthn))
			ldone := alHead(ldpair)
			m1 := xaEmit(alTail(ldpair), jmp(ldone))
			m2 := xaEmit(m1, label(lels))
			rels := xaCgF64abiEmitF64(nth(2, args), dstxmm, nil, ctxEls, m2)
			ctx3 := xaCtxWithFix(xaCtxRestoreCar(saved, rels), savedfix)
			return alCons(ctx3, xaEmit(alTail(rels), label(ldone)))
		}
	} else if alEqual(hn, "progn") {
		return xaCgF64abiEmitF64Seq(args, dstxmm, intail, ctx, mod)
	} else if alEqual(hn, "cond") {
		return xaCgF64abiEmitF64Cond(args, dstxmm, intail, ctx, mod)
	} else if alEqual(hn, "let") {
		savedenv := xaFnctxXfcenv(ctx)
		savedslot := xaFnctxXfcslot(ctx)
		savedfix := xaFnctxXfcfix(ctx)
		ev := xaCgF64abiBindLetEval(alHead(args), ctx, ctx, mod, nil)
		ctx1 := xaCgF64abiBindLetApply(nth(0, ev), ctx, savedfix, nth(1, ev), nth(2, ev))
		rb := xaCgF64abiEmitF64Seq(alTail(args), dstxmm, intail, ctx1, nth(2, ev))
		ctxf := xaCtxWithFix(xaCtxWithEnv(xaCtxRestoreCar(savedslot, rb), savedenv), savedfix)
		return alCons(ctxf, alTail(rb))
	} else if alEqual(hn, "let*") {
		savedenv := xaFnctxXfcenv(ctx)
		savedslot := xaFnctxXfcslot(ctx)
		savedfix := xaFnctxXfcfix(ctx)
		bd := xaCgF64abiBindLetstar(alHead(args), ctx, mod)
		rb := xaCgF64abiEmitF64Seq(alTail(args), dstxmm, intail, alHead(bd), alTail(bd))
		ctxf := xaCtxWithFix(xaCtxWithEnv(xaCtxRestoreCar(savedslot, rb), savedenv), savedfix)
		return alCons(ctxf, alTail(rb))
	} else if ((xaUnshadowedBuiltinP(hn, ctx, mod) == nil) && alTruthy(xaSbHasP(hn, xaCmodXcmfuns(mod)))) {
		accCi := xaF64StructAccIdx(hn, args, ctx, mod)
		if pairp(accCi) {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgF64abiEmitGpr(alHead(args), ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaEmit(alTail(r1), movsdXm(dstxmm, 0, (11 + ((alTail(accCi) - 1) * 8))))
			return alCons(ctx1, xaF64abiFinishRet(intail, ctx1, m1))
		} else if (alEqual(intail, true) && alEqual(hn, xaFnctxXfcfn(ctx))) {
			return xaCgF64abiSelfTco(args, ctx, mod)
		} else {
			cr := xaCgF64abiCallOther(hn, args, dstxmm, intail, ctx, mod)
			return alCons(alHead(cr), alTail(cr))
		}
	} else if alEqual(hn, "__xa_raw_f64_ref") {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitGpr(alHead(args), ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), movsdXm(dstxmm, 0, (11 + ((nth(1, args) - 1) * 8))))
		return alCons(ctx1, xaF64abiFinishRet(intail, ctx1, m1))
	} else if (alEqual(hn, "f64-vec-ref") || alEqual(hn, "at")) {
		vr := xaCgF64abiVecref(alHead(args), nth(1, args), dstxmm, ctx, mod)
		return alCons(alHead(vr), xaF64abiFinishRet(intail, alHead(vr), alTail(vr)))
	} else if alEqual(hn, "f64") {
		a0 := alHead(args)
		if alTruthy(xaF64abiRtIsF64P(a0, ctx, mod)) {
			return xaCgF64abiEmitF64(a0, dstxmm, intail, ctx, mod)
		} else if (numberp(a0) && alTruthy(xaFixnumFits(a0))) {
			m1 := xaEmit(mod, movRi(0, a0), cvtsi2sdXr(dstxmm, 0))
			return alCons(ctx, xaF64abiFinishRet(intail, ctx, m1))
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgF64abiEmitGpr(a0, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			return alCons(ctx1, xaEmit(xaEmit(alTail(r1), sarRi(0, 3)), cvtsi2sdXr(dstxmm, 0), xaF64abiFinishRet(intail, ctx1)))
		}
	} else if alEqual(hn, "f64sqrt") {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitF64(alHead(args), dstxmm, nil, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), sqrtsdXx(dstxmm, dstxmm))
		return alCons(ctx1, xaF64abiFinishRet(intail, ctx1, m1))
	} else if ((argc >= 3) && (alEqual(hn, "+") || alEqual(hn, "*"))) {
		return xaCgF64abiEmitF64(
			xaF64LeftFold(
				func() any { if alEqual(hn, "+") { return alSym("f64+") }; return alSym("f64*") }(),
				alHead(args),
				alTail(args),
			),
			dstxmm,
			intail,
			ctx,
			mod,
		)
	} else {
		sseop := func() any {
			if (alEqual(hn, "f64+") || alEqual(hn, "+")) {
				return 86
			} else if (alEqual(hn, "f64-") || alEqual(hn, "-")) {
				return 87
			} else if (alEqual(hn, "f64*") || alEqual(hn, "*")) {
				return 88
			} else {
				return 89
			}
		}()
		lhs := alHead(args)
		rhs := nth(1, args)
		saved := xaFnctxXfcslot(ctx)
		if ((dstxmm >= 7) || alTruthy(xaF64abiHasCallLoop([]any{rhs}, ctx, mod))) {
			sa := xaCgF64abiAllocLocs(dstxmm, ctx, nil)
			slocs := alHead(sa)
			sp := xaCtxAllocSlot(alTail(sa))
			tmp := alHead(sp)
			m0 := xaCgF64abiSaveXmms(0, slocs, mod)
			r1 := xaCgF64abiEmitF64(lhs, 0, nil, alTail(sp), m0)
			ctx1 := xaCtxRestoreCar(xaFnctxXfcslot(alTail(sp)), r1)
			m1 := xaF64abiEmitStoreXmm(tmp, 0, alTail(r1))
			r2 := xaCgF64abiEmitF64(rhs, 0, nil, ctx1, m1)
			ctx2 := xaCtxRestoreCar(saved, r2)
			m2 := xaEmit(alTail(r2), movsdXx(1, 0))
			m3 := xaF64abiEmitLoadXmm(tmp, 0, m2)
			m4 := xaCmodEmit([]any{sseop, 0, 1}, m3)
			__th_1 := func() any { if alEqual(dstxmm, 0) { return m4 }; return xaEmit(m4, movsdXx(dstxmm, 0)) }()
			__th_2 := xaCgF64abiRestXmms(0, slocs, __th_1)
			__th_3 := xaF64abiFinishRet(intail, ctx2, __th_2)
			return alCons(ctx2, __th_3)
		} else {
			r1 := xaCgF64abiEmitF64(lhs, dstxmm, nil, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			r2 := xaCgF64abiEmitF64(rhs, (dstxmm + 1), nil, ctx1, alTail(r1))
			ctx2 := xaCtxRestoreCar(saved, r2)
			m1 := xaCmodEmit([]any{sseop, dstxmm, (dstxmm + 1)}, alTail(r2))
			return alCons(ctx2, xaF64abiFinishRet(intail, ctx2, m1))
		}
	}
}

// Entry point compiling an unboxed `f64` expression into `dstxmm` inside a `$f64` ABI function.
func xaCgF64abiEmitF64(expr any, dstxmm any, intail any, ctx any, mod any) any {
	if symbolp(expr) {
		loc := xaLexLookup(alStr(expr), xaFnctxXfcenv(ctx))
		m1 := xaF64abiEmitLoadXmm(nth(1, loc), dstxmm, mod)
		return alCons(ctx, xaF64abiFinishRet(intail, ctx, m1))
	} else {
		return xaCgF64abiEmitF64Op(expr, dstxmm, intail, ctx, mod)
	}
}

// Short-circuit `(and ...)` in branch context inside a `$f64` ABI function.
func xaCgF64abiBranchAnd(args any, wt any, lbl any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, func() any { if alTruthy(wt) { return xaEmit(mod, jmp(lbl)) }; return mod }())
	} else if (alTail(args) == nil) {
		return xaCgF64abiBranch(alHead(args), wt, lbl, ctx, mod)
	} else {
		savedfix := xaFnctxXfcfix(ctx)
		if (wt == nil) {
			r1 := xaCgF64abiBranchAndFalse(args, lbl, ctx, mod)
			return alCons(xaCtxWithFix(alHead(r1), savedfix), alTail(r1))
		} else {
			lp := xaCmodLabel(".Lfs", mod)
			lskip := alHead(lp)
			r1 := xaCgF64abiBranchAndTrue(args, lbl, lskip, ctx, alTail(lp))
			return alCons(xaCtxWithFix(alHead(r1), savedfix), xaEmit(alTail(r1), label(lskip)))
		}
	}
}

// Emit jump-on-false short-circuit tests for `(and ...)` inside a `$f64` ABI function.
func xaCgF64abiBranchAndFalse(args any, lbl any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiBranch(alHead(args), nil, lbl, ctx, mod)
		ctx1 := xaNarrowCtxForTest(alHead(args), xaCtxRestoreCar(saved, r1), alTail(r1))
		return xaCgF64abiBranchAndFalse(alTail(args), lbl, ctx1, alTail(r1))
	}
}

// Emit jump-on-true short-circuit tests for `(and ...)` inside a `$f64` ABI function.
func xaCgF64abiBranchAndTrue(args any, lbl any, lskip any, ctx any, mod any) any {
	if (alTail(args) == nil) {
		return xaCgF64abiBranch(alHead(args), true, lbl, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiBranch(alHead(args), nil, lskip, ctx, mod)
		ctx1 := xaNarrowCtxForTest(alHead(args), xaCtxRestoreCar(saved, r1), alTail(r1))
		return xaCgF64abiBranchAndTrue(alTail(args), lbl, lskip, ctx1, alTail(r1))
	}
}

// Short-circuit `(or ...)` in branch context inside a `$f64` ABI function.
func xaCgF64abiBranchOr(args any, wt any, lbl any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, func() any { if alTruthy(wt) { return mod }; return xaEmit(mod, jmp(lbl)) }())
	} else if (alTail(args) == nil) {
		return xaCgF64abiBranch(alHead(args), wt, lbl, ctx, mod)
	} else {
		savedfix := xaFnctxXfcfix(ctx)
		if alTruthy(wt) {
			r1 := xaCgF64abiBranchOrTrue(args, lbl, ctx, mod)
			return alCons(xaCtxWithFix(alHead(r1), savedfix), alTail(r1))
		} else {
			lp := xaCmodLabel(".Lfs", mod)
			lskip := alHead(lp)
			r1 := xaCgF64abiBranchOrFalse(args, lbl, lskip, ctx, alTail(lp))
			return alCons(xaCtxWithFix(alHead(r1), savedfix), xaEmit(alTail(r1), label(lskip)))
		}
	}
}

// Emit jump-on-true short-circuit tests for `(or ...)` inside a `$f64` ABI function.
func xaCgF64abiBranchOrTrue(args any, lbl any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiBranch(alHead(args), true, lbl, ctx, mod)
		ctx1 := xaNarrowCtxForFalse(alHead(args), xaCtxRestoreCar(saved, r1), alTail(r1))
		return xaCgF64abiBranchOrTrue(alTail(args), lbl, ctx1, alTail(r1))
	}
}

// Emit jump-on-false short-circuit tests for `(or ...)` inside a `$f64` ABI function.
func xaCgF64abiBranchOrFalse(args any, lbl any, lskip any, ctx any, mod any) any {
	if (alTail(args) == nil) {
		return xaCgF64abiBranch(alHead(args), nil, lbl, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiBranch(alHead(args), true, lskip, ctx, mod)
		ctx1 := xaNarrowCtxForFalse(alHead(args), xaCtxRestoreCar(saved, r1), alTail(r1))
		return xaCgF64abiBranchOrFalse(alTail(args), lbl, lskip, ctx1, alTail(r1))
	}
}

// Emit unboxed `ucomisd` comparison branches (preserving NaN semantics) inside a `$f64` ABI function.
func xaCgF64abiBranchF64cmp(hn any, e1 any, e2 any, wt any, lbl any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	r1 := xaCgF64abiEmitF64(e1, 0, nil, ctx, mod)
	ctx1 := xaCtxRestoreCar(saved, r1)
	sp := xaCtxAllocSlot(ctx1)
	sl := alHead(sp)
	m1 := xaF64abiEmitStoreXmm(sl, 0, alTail(r1))
	r2 := xaCgF64abiEmitF64(e2, 0, nil, alTail(sp), m1)
	ctx2 := xaCtxRestoreCar(saved, r2)
	m2 := xaEmit(alTail(r2), movsdXx(1, 0))
	m3 := xaF64abiEmitLoadXmm(sl, 0, m2)
	if (alEqual(hn, "f64<") || alEqual(hn, "<")) {
		if alTruthy(wt) {
			return alCons(ctx2, xaEmit(m3, ucomisdXx(1, 0), jcc("a", lbl)))
		} else {
			return alCons(ctx2, xaEmit(m3, ucomisdXx(1, 0), jcc("be", lbl)))
		}
	} else if (alEqual(hn, "f64<=") || alEqual(hn, "<=")) {
		if alTruthy(wt) {
			return alCons(ctx2, xaEmit(m3, ucomisdXx(1, 0), jcc("ae", lbl)))
		} else {
			return alCons(ctx2, xaEmit(m3, ucomisdXx(1, 0), jcc("b", lbl)))
		}
	} else if (alEqual(hn, "f64>") || alEqual(hn, ">")) {
		if alTruthy(wt) {
			return alCons(ctx2, xaEmit(m3, ucomisdXx(0, 1), jcc("a", lbl)))
		} else {
			return alCons(ctx2, xaEmit(m3, ucomisdXx(0, 1), jcc("be", lbl)))
		}
	} else if (alEqual(hn, "f64>=") || alEqual(hn, ">=")) {
		if alTruthy(wt) {
			return alCons(ctx2, xaEmit(m3, ucomisdXx(0, 1), jcc("ae", lbl)))
		} else {
			return alCons(ctx2, xaEmit(m3, ucomisdXx(0, 1), jcc("b", lbl)))
		}
	} else if alTruthy(wt) {
		lp := xaCmodLabel(".Lfbf", m3)
		lfail := alHead(lp)
		return alCons(ctx2, xaEmit(xaEmit(alTail(lp), ucomisdXx(0, 1)), jcc("b", lfail), jcc("e", lbl), label(lfail)))
	} else {
		return alCons(ctx2, xaEmit(m3, ucomisdXx(0, 1), jcc("b", lbl), jcc("ne", lbl)))
	}
}

// Fused conditional-branch codegen inside a `$f64` ABI function handling `and`/`or`/`not`, `f64` and fixnum comparisons, and GPR tests.
func xaCgF64abiBranch(expr any, wt any, lbl any, ctx any, mod any) any {
	if (expr == nil) {
		return alCons(ctx, func() any { if alTruthy(wt) { return mod }; return xaEmit(mod, jmp(lbl)) }())
	} else if (numberp(expr) || alEq(expr, true)) {
		return alCons(ctx, func() any { if alTruthy(wt) { return xaEmit(mod, jmp(lbl)) }; return mod }())
	} else if (symbolp(expr) && (xaLexLookup(alStr(expr), xaFnctxXfcenv(ctx)) == nil)) {
		isT := alEqual(alStr(expr), "t")
		return alCons(ctx, func() any { if alEqual(isT, wt) { return xaEmit(mod, jmp(lbl)) }; return mod }())
	} else if (pairp(expr) && symbolp(alHead(expr))) {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		argc := xaListLen(args)
		if alEqual(hn, "and") {
			return xaCgF64abiBranchAnd(args, wt, lbl, ctx, mod)
		} else if alEqual(hn, "or") {
			return xaCgF64abiBranchOr(args, wt, lbl, ctx, mod)
		} else if (alEqual(argc, 1) && (alEqual(hn, "not") || alEqual(hn, "null"))) {
			return xaCgF64abiBranch(alHead(args), (wt == nil), lbl, ctx, mod)
		} else if (alEqual(argc, 2) &&
			(alEqual(hn, "f64<") ||
				alEqual(hn, "f64<=") ||
				alEqual(hn, "f64>") ||
				alEqual(hn, "f64>=") ||
				alEqual(hn, "f64=") ||
				((alEqual(hn, "<") || alEqual(hn, ">") || alEqual(hn, "=")) &&
					alTruthy(xaF64abiRtIsF64P(alHead(args), ctx, mod)) &&
					alTruthy(xaF64abiRtIsF64P(nth(1, args), ctx, mod))))) {
			return xaCgF64abiBranchF64cmp(hn, alHead(args), nth(1, args), wt, lbl, ctx, mod)
		} else if (alEqual(argc, 2) &&
			(alEqual(hn, "fx<") ||
				alEqual(hn, "<") ||
				alEqual(hn, "fx<=") ||
				alEqual(hn, "<=") ||
				alEqual(hn, "fx>") ||
				alEqual(hn, ">") ||
				alEqual(hn, "fx>=") ||
				alEqual(hn, ">=") ||
				alEqual(hn, "fx=") ||
				alEqual(hn, "="))) {
			cc := func() any {
				if (alEqual(hn, "fx<") || alEqual(hn, "<")) {
					return "l"
				} else if (alEqual(hn, "fx<=") || alEqual(hn, "<=")) {
					return "le"
				} else if (alEqual(hn, "fx>") || alEqual(hn, ">")) {
					return "g"
				} else if (alEqual(hn, "fx>=") || alEqual(hn, ">=")) {
					return "ge"
				} else {
					return "e"
				}
			}()
			jcc := xaPickCc(cc, wt)
			e1 := alHead(args)
			e2 := nth(1, args)
			if (alTruthy(xaSmallFixImmP(e2)) && alTruthy(xaExprFixnumP(e1, ctx, mod))) {
				saved := xaFnctxXfcslot(ctx)
				r1 := xaCgF64abiEmitGpr(e1, ctx, mod)
				ctx1 := xaCtxRestoreCar(saved, r1)
				m1 := xaEmit(alTail(r1), cmpRi(0, (e2 * 8)))
				return alCons(ctx1, xaEmit(m1, jcc(jcc, lbl)))
			} else {
				isf1 := xaExprFixnumP(e1, ctx, mod)
				isf2 := xaExprFixnumP(e2, ctx, mod)
				pr := xaF64abiPairArgs(e1, e2, ctx, mod)
				m0 := xaCgChkFix2(isf1, isf2, alTail(pr))
				m1 := xaEmit(m0, cmpRr(7, 6))
				return alCons(alHead(pr), xaEmit(m1, jcc(jcc, lbl)))
			}
		} else {
			saved := xaFnctxXfcslot(ctx)
			r1 := xaCgF64abiEmitGpr(expr, ctx, mod)
			ctx1 := xaCtxRestoreCar(saved, r1)
			m1 := xaEmit(alTail(r1), cmpRi(0, 7))
			return alCons(ctx1, xaEmit(m1, jcc(xaPickCc("ne", wt), lbl)))
		}
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitGpr(expr, ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), cmpRi(0, 7))
		return alCons(ctx1, xaEmit(m1, jcc(xaPickCc("ne", wt), lbl)))
	}
}

// Compile an expression sequence yielding a tagged GPR value in rax inside a `$f64` ABI function.
func xaCgF64abiEmitGprSeq(forms any, ctx any, mod any) any {
	if (forms == nil) {
		return alCons(ctx, xaEmit(mod, movRi(0, 7)))
	} else if (alTail(forms) == nil) {
		return xaCgF64abiEmitGpr(alHead(forms), ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitGpr(alHead(forms), ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return xaCgF64abiEmitGprSeq(alTail(forms), ctx1, alTail(r1))
	}
}

// Compile value-producing short-circuiting `and`/`or` yielding a tagged GPR value inside a `$f64` ABI function.
func xaCgF64abiEmitAndor(isand any, args any, ctx any, mod any) any {
	if (args == nil) {
		return alCons(ctx, func() any { if alTruthy(isand) { return xaEmit(mod, movRrip(0, "rt_val_t")) }; return xaEmit(mod, movRi(0, 7)) }())
	} else if (alTail(args) == nil) {
		return xaCgF64abiEmitGpr(alHead(args), ctx, mod)
	} else {
		savedfix := xaFnctxXfcfix(ctx)
		lp := xaCmodLabel(".Lfao", mod)
		ldone := alHead(lp)
		rr := xaCgF64abiEmitAndorLoop(isand, args, ldone, ctx, alTail(lp))
		ctxf := xaCtxWithFix(alHead(rr), savedfix)
		return alCons(ctxf, xaEmit(alTail(rr), label(ldone)))
	}
}

// Emit short-circuit steps with true/false flow narrowing for GPR `and`/`or` inside a `$f64` ABI function.
func xaCgF64abiEmitAndorLoop(isand any, args any, ldone any, ctx any, mod any) any {
	if (alTail(args) == nil) {
		return xaCgF64abiEmitGpr(alHead(args), ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitGpr(alHead(args), ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m1 := xaEmit(alTail(r1), cmpRi(0, 7))
		m2 := xaEmit(m1, jcc(func() any { if alTruthy(isand) { return "e" }; return "ne" }(), ldone))
		ctx2 := func() any { if alTruthy(isand) { return xaNarrowCtxForTest(alHead(args), ctx1, m2) }; return xaNarrowCtxForFalse(alHead(args), ctx1, m2) }()
		return xaCgF64abiEmitAndorLoop(isand, alTail(args), ldone, ctx2, m2)
	}
}

// Compile a tagged GPR-returning `cond` inside a `$f64` ABI function.
func xaCgF64abiEmitGprCond(cls any, ctx any, mod any) any {
	if (cls == nil) {
		return alCons(ctx, xaEmit(mod, movRi(0, 7)))
	} else {
		savedfix := xaFnctxXfcfix(ctx)
		lp := xaCmodLabel(".Lfcg", mod)
		ldone := alHead(lp)
		rr := xaCgF64abiEmitGprCondLoop(cls, ldone, ctx, alTail(lp))
		return alCons(xaCtxWithFix(alHead(rr), savedfix), xaEmit(alTail(rr), label(ldone)))
	}
}

// Emit clauses of a GPR-returning `cond` with branch fusion and flow narrowing inside a `$f64` ABI function.
func xaCgF64abiEmitGprCondLoop(cls any, ldone any, ctx any, mod any) any {
	if (cls == nil) {
		return alCons(ctx, xaEmit(mod, movRi(0, 7)))
	} else {
		cl := alHead(cls)
		tst := alHead(cl)
		body := alTail(cl)
		if (alEqual(tst, true) && (xaLexLookup("t", xaFnctxXfcenv(ctx)) == nil)) {
			return xaCgF64abiEmitGprSeq(body, ctx, mod)
		} else {
			saved := xaFnctxXfcslot(ctx)
			np := xaCmodLabel(".Lfcn", mod)
			lnxt := alHead(np)
			rtst := xaCgF64abiBranch(tst, nil, lnxt, ctx, alTail(np))
			ctx1 := xaCtxRestoreCar(saved, rtst)
			ctxThn := xaNarrowCtxForTest(tst, ctx1, alTail(rtst))
			rb := xaCgF64abiEmitGprSeq(body, ctxThn, alTail(rtst))
			ctx2 := xaCtxWithFix(xaCtxRestoreCar(saved, rb), xaFnctxXfcfix(ctx1))
			m1 := xaEmit(alTail(rb), jmp(ldone))
			m2 := xaEmit(m1, label(lnxt))
			ctxEls := xaNarrowCtxForFalse(tst, ctx2, m2)
			return xaCgF64abiEmitGprCondLoop(alTail(cls), ldone, ctxEls, m2)
		}
	}
}

// Emit inline `u8-vec-ref`/`i32-vec-ref`/`vec-ref` inside a `$f64` ABI function using `rsp`-relative spills and BCE.
func xaCgF64abiGprPvecref(ty any, sub any, isbytes any, isi32 any, slowlbl any, args any, ctx any, mod any) any {
	vexpr := alHead(args)
	iexpr := nth(1, args)
	ispv := alEqual(xaExprType(vexpr, ctx, mod), ty)
	ifix := xaExprFixnumP(iexpr, ctx, mod)
	inb := xaBceInboundsP(vexpr, iexpr, ctx, mod)
	pr := xaF64abiPairArgs(vexpr, iexpr, ctx, mod)
	ctx1 := alHead(pr)
	if (alTruthy(ispv) && alTruthy(ifix) && alTruthy(inb)) {
		if alTruthy(isbytes) {
			return alCons(ctx1, xaEmit(
				xaEmit(alTail(pr), movRr(1, 6)),
				sarRi(1, 3),
				leaRm(2, 7, 11),
				xaCmodEmit([]any{func() any { if alTruthy(isi32) { return 120 }; return 40 }(), 0, 2, 1}),
				shlRi(0, 3),
			))
		} else {
			return alCons(ctx1, xaEmit(xaEmit(alTail(pr), leaRm(2, 7, 11)), addRr(2, 6), movRm(0, 2, 0)))
		}
	} else {
		lp1 := xaCmodLabel(".Ls", alTail(pr))
		lslow := alHead(lp1)
		lp2 := xaCmodLabel(".Ld", alTail(lp1))
		ldone := alHead(lp2)
		m7 := xaCgPvecTag5Chk(ispv, sub, 7, lslow, alTail(lp2))
		m8 := xaCgVecrefIdxTag(ifix, lslow, m7)
		if alTruthy(isbytes) {
			m9 := xaEmit(m8, movRr(1, 6))
			m10 := xaEmit(m9, sarRi(1, 3))
			return alCons(ctx1, xaEmit(
				func() any { if alTruthy(inb) { return m10 }; return xaEmit(m10, movRm(2, 7, 3), cmpRr(1, 2), jcc("ae", lslow)) }(),
				leaRm(2, 7, 11),
				xaCmodEmit([]any{func() any { if alTruthy(isi32) { return 120 }; return 40 }(), 0, 2, 1}),
				shlRi(0, 3),
				label(ldone),
				xaCmodEmitCold([]any{0, lslow}),
				xaCmodEmitCold([]any{9, slowlbl}),
				xaCmodEmitCold([]any{7, ldone}),
			))
		} else {
			return alCons(ctx1, xaEmit(
				func() any { if alTruthy(inb) { return m8 }; return xaEmit(m8, movRm(1, 7, 3), shlRi(1, 3), cmpRr(6, 1), jcc("ae", lslow)) }(),
				leaRm(2, 7, 11),
				addRr(2, 6),
				movRm(0, 2, 0),
				label(ldone),
				xaCmodEmitCold([]any{0, lslow}),
				xaCmodEmitCold([]any{9, slowlbl}),
				xaCmodEmitCold([]any{7, ldone}),
			))
		}
	}
}

// Dispatch compound GPR-valued expressions (`if`/`cond`/`let`/`let*`/`and`/`or`/`$f64` calls/builtins) inside a `$f64` ABI function.
func xaCgF64abiEmitGprForm(expr any, ctx any, mod any) any {
	hn := alStr(alHead(expr))
	args := alTail(expr)
	argc := xaListLen(args)
	if alEqual(hn, "quote") {
		return alCons(ctx, xaCgQuoteInto(alHead(args), 0, mod))
	} else if alEqual(hn, "progn") {
		return xaCgF64abiEmitGprSeq(args, ctx, mod)
	} else if alEqual(hn, "and") {
		return xaCgF64abiEmitAndor(true, args, ctx, mod)
	} else if alEqual(hn, "or") {
		return xaCgF64abiEmitAndor(nil, args, ctx, mod)
	} else if alEqual(hn, "cond") {
		return xaCgF64abiEmitGprCond(args, ctx, mod)
	} else if alEqual(hn, "if") {
		saved := xaFnctxXfcslot(ctx)
		savedfix := xaFnctxXfcfix(ctx)
		lepair := xaCmodLabel(".Lfge", mod)
		lels := alHead(lepair)
		rtst := xaCgF64abiBranch(alHead(args), nil, lels, ctx, alTail(lepair))
		ctx1 := xaCtxRestoreCar(saved, rtst)
		ctxThn := xaNarrowCtxForTest(alHead(args), ctx1, alTail(rtst))
		rthn := xaCgF64abiEmitGpr(nth(1, args), ctxThn, alTail(rtst))
		ctx2 := xaCtxWithFix(xaCtxRestoreCar(saved, rthn), savedfix)
		ldpair := xaCmodLabel(".Lfgd", alTail(rthn))
		ldone := alHead(ldpair)
		m1 := xaEmit(alTail(ldpair), jmp(ldone))
		m2 := xaEmit(m1, label(lels))
		ctxEls := xaNarrowCtxForFalse(alHead(args), ctx2, m2)
		rels := func() any { if alEqual(argc, 3) { return xaCgF64abiEmitGpr(nth(2, args), ctxEls, m2) }; return alCons(ctxEls, xaEmit(m2, movRi(0, 7))) }()
		ctx3 := xaCtxWithFix(xaCtxRestoreCar(saved, rels), savedfix)
		return alCons(ctx3, xaEmit(alTail(rels), label(ldone)))
	} else if alEqual(hn, "let") {
		savedenv := xaFnctxXfcenv(ctx)
		savedslot := xaFnctxXfcslot(ctx)
		savedfix := xaFnctxXfcfix(ctx)
		ev := xaCgF64abiBindLetEval(alHead(args), ctx, ctx, mod, nil)
		ctx1 := xaCgF64abiBindLetApply(nth(0, ev), ctx, savedfix, nth(1, ev), nth(2, ev))
		rb := xaCgF64abiEmitGprSeq(alTail(args), ctx1, nth(2, ev))
		ctxf := xaCtxWithFix(xaCtxWithEnv(xaCtxRestoreCar(savedslot, rb), savedenv), savedfix)
		return alCons(ctxf, alTail(rb))
	} else if alEqual(hn, "let*") {
		savedenv := xaFnctxXfcenv(ctx)
		savedslot := xaFnctxXfcslot(ctx)
		savedfix := xaFnctxXfcfix(ctx)
		bd := xaCgF64abiBindLetstar(alHead(args), ctx, mod)
		rb := xaCgF64abiEmitGprSeq(alTail(args), alHead(bd), alTail(bd))
		ctxf := xaCtxWithFix(xaCtxWithEnv(xaCtxRestoreCar(savedslot, rb), savedenv), savedfix)
		return alCons(ctxf, alTail(rb))
	} else if ((xaUnshadowedBuiltinP(hn, ctx, mod) == nil) && alTruthy(xaO2FnF64abiP(hn, mod))) {
		return xaCgF64abiCallOther(hn, args, 0, nil, ctx, mod)
	} else {
		return xaCgF64abiEmitGprBi(hn, args, argc, ctx, mod)
	}
}

// Entry point compiling a tagged GPR expression into rax inside a `$f64` ABI function.
func xaCgF64abiEmitGpr(expr any, ctx any, mod any) any {
	if (symbolp(expr) && alEqual(xaLexLookup(alStr(expr), xaFnctxXfcfix(ctx)), "f64")) {
		return alCons(ctx, mod)
	} else if ((expr == nil) || numberp(expr) || symbolp(expr) || alEq(expr, true)) {
		return alCons(ctx, xaEmitAtomInto(expr, 0, ctx, mod))
	} else if (pairp(expr) == nil) {
		return alCons(ctx, xaEmit(mod, movRi(0, 7)))
	} else {
		return xaCgF64abiEmitGprForm(expr, ctx, mod)
	}
}

// Whitelist pure 1-3 argument builtins callable via `xa-f64abi-fixed*` inside a `$f64` ABI function.
func xaF64abiSafeFixedBiP(hn any, argc any) any {
	if alEqual(argc, 1) {
		return (alEqual(hn, "car") ||
			alEqual(hn, "cdr") ||
			alEqual(hn, "pairp") ||
			alEqual(hn, "symbolp") ||
			alEqual(hn, "stringp") ||
			alEqual(hn, "numberp") ||
			alEqual(hn, "vecp") ||
			alEqual(hn, "mapp") ||
			alEqual(hn, "slicep") ||
			alEqual(hn, "f64p") ||
			alEqual(hn, "i64-vecp") ||
			alEqual(hn, "f64-vecp") ||
			alEqual(hn, "f32-vecp") ||
			alEqual(hn, "i32-vecp") ||
			alEqual(hn, "u8-vecp") ||
			alEqual(hn, "string-length") ||
			alEqual(hn, "vec-len") ||
			alEqual(hn, "f64-vec-len") ||
			alEqual(hn, "i64-vec-len") ||
			alEqual(hn, "f32-vec-len") ||
			alEqual(hn, "i32-vec-len") ||
			alEqual(hn, "u8-vec-len") ||
			alEqual(hn, "u8-vec-sum") ||
			alEqual(hn, "slice-len") ||
			alEqual(hn, "len") ||
			alEqual(hn, "length"))
	} else if alEqual(argc, 2) {
		return (alEqual(hn, "fx/") ||
			alEqual(hn, "fxmod") ||
			alEqual(hn, "char-code-at") ||
			alEqual(hn, "byte"))
	} else {
		return (alEqual(argc, 3) && alEqual(hn, "u8-vec-find"))
	}
}

// Compile inline fixnum ops, boolean/eq ops, packed-vec refs, and whitelisted runtime builtins in `$f64` ABI GPR mode.
func xaCgF64abiEmitGprBi(hn any, args any, argc any, ctx any, mod any) any {
	if (alEqual(argc, 1) && alEqual(hn, "fx-")) {
		isf := xaExprFixnumP(alHead(args), ctx, mod)
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitGpr(alHead(args), ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m0 := xaCgChkFixReg(0, isf, alTail(r1))
		return alCons(ctx1, xaEmit(m0, negR(0)))
	} else if (alEqual(argc, 2) &&
		(alEqual(hn, "fx+") ||
			alEqual(hn, "fx-") ||
			alEqual(hn, "fxand") ||
			alEqual(hn, "fxor") ||
			alEqual(hn, "fxxor"))) {
		op := func() any {
			if alEqual(hn, "fx+") {
				return 23
			} else if alEqual(hn, "fx-") {
				return 24
			} else if alEqual(hn, "fxand") {
				return 26
			} else if alEqual(hn, "fxor") {
				return 25
			} else {
				return 27
			}
		}()
		isf1 := xaExprFixnumP(alHead(args), ctx, mod)
		isf2 := xaExprFixnumP(nth(1, args), ctx, mod)
		pr := xaF64abiPairArgs(alHead(args), nth(1, args), ctx, mod)
		m0 := xaCgChkFix2(isf1, isf2, alTail(pr))
		m1 := xaEmit(m0, movRr(0, 7))
		return alCons(alHead(pr), xaCmodEmit([]any{op, 0, 6}, m1))
	} else if (alEqual(argc, 2) && alEqual(hn, "fx*")) {
		isf1 := xaExprFixnumP(alHead(args), ctx, mod)
		isf2 := xaExprFixnumP(nth(1, args), ctx, mod)
		pr := xaF64abiPairArgs(alHead(args), nth(1, args), ctx, mod)
		m0 := xaCgChkFix2(isf1, isf2, alTail(pr))
		m1 := xaEmit(m0, movRr(0, 7))
		m2 := xaEmit(m1, sarRi(0, 3))
		return alCons(alHead(pr), xaEmit(m2, imulRr(0, 6)))
	} else if (alEqual(argc, 2) && alEqual(hn, "fxshl")) {
		isf1 := xaExprFixnumP(alHead(args), ctx, mod)
		isf2 := xaExprFixnumP(nth(1, args), ctx, mod)
		pr := xaF64abiPairArgs(alHead(args), nth(1, args), ctx, mod)
		m0 := xaCgChkFix2(isf1, isf2, alTail(pr))
		m1 := xaEmit(m0, movRr(1, 6))
		m2 := xaEmit(m1, sarRi(1, 3))
		m3 := xaEmit(m2, movRr(0, 7))
		return alCons(alHead(pr), xaEmit(m3, shlRcl(0)))
	} else if (alEqual(argc, 2) && alEqual(hn, "fxshr")) {
		isf1 := xaExprFixnumP(alHead(args), ctx, mod)
		isf2 := xaExprFixnumP(nth(1, args), ctx, mod)
		pr := xaF64abiPairArgs(alHead(args), nth(1, args), ctx, mod)
		m0 := xaCgChkFix2(isf1, isf2, alTail(pr))
		m1 := xaEmit(m0, movRr(1, 6))
		m2 := xaEmit(m1, sarRi(1, 3))
		m3 := xaEmit(m2, movRr(0, 7))
		m4 := xaEmit(m3, sarRi(0, 3))
		m5 := xaEmit(m4, sarRcl(0))
		return alCons(alHead(pr), xaEmit(m5, shlRi(0, 3)))
	} else if (alEqual(argc, 1) && (alEqual(hn, "not") || alEqual(hn, "null"))) {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitGpr(alHead(args), ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		m0 := xaEmit(alTail(r1), cmpRi(0, 7))
		return alCons(ctx1, xaEmitBoolCmov("e", m0))
	} else if (alEqual(argc, 2) && alEqual(hn, "eq")) {
		pr := xaF64abiPairArgs(alHead(args), nth(1, args), ctx, mod)
		m1 := xaEmit(alTail(pr), cmpRr(7, 6))
		return alCons(alHead(pr), xaEmitBoolCmov("e", m1))
	} else if (alEqual(argc, 2) && alEqual(hn, "u8-vec-ref")) {
		return xaCgF64abiGprPvecref("u8-vec", 248, true, nil, "rt_b_u8_vec_ref", args, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hn, "i32-vec-ref")) {
		return xaCgF64abiGprPvecref("i32-vec", 184, true, true, "rt_b_i32_vec_ref", args, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hn, "vec-ref")) {
		return xaCgF64abiGprPvecref("vec", 104, nil, nil, "rt_b_vec_ref", args, ctx, mod)
	} else if (alEqual(argc, 2) && alEqual(hn, "at")) {
		at := xaExprType(alHead(args), ctx, mod)
		if alEqual(at, "u8-vec") {
			return xaCgF64abiGprPvecref("u8-vec", 248, true, nil, "rt_b_u8_vec_ref", args, ctx, mod)
		} else if alEqual(at, "i32-vec") {
			return xaCgF64abiGprPvecref("i32-vec", 184, true, true, "rt_b_i32_vec_ref", args, ctx, mod)
		} else if alEqual(at, "vec") {
			return xaCgF64abiGprPvecref("vec", 104, nil, nil, "rt_b_vec_ref", args, ctx, mod)
		} else {
			return xaF64abiFixed2("rt_b_at", alHead(args), nth(1, args), ctx, mod)
		}
	} else if ((alEqual(argc, 2) &&
			(alEqual(hn, "f64<") ||
				alEqual(hn, "f64<=") ||
				alEqual(hn, "f64>") ||
				alEqual(hn, "f64>=") ||
				alEqual(hn, "f64="))) ||
		(alEqual(argc, 2) &&
			(alEqual(hn, "fx<") ||
				alEqual(hn, "fx<=") ||
				alEqual(hn, "fx>") ||
				alEqual(hn, "fx>=") ||
				alEqual(hn, "fx=") ||
				alEqual(hn, "<") ||
				alEqual(hn, "<=") ||
				alEqual(hn, ">") ||
				alEqual(hn, ">=") ||
				alEqual(hn, "=")))) {
		lp1 := xaCmodLabel(".Lbt", mod)
		ltrue := alHead(lp1)
		lp2 := xaCmodLabel(".Lbd", alTail(lp1))
		ldone := alHead(lp2)
		rb := xaCgF64abiBranch(alCons(alSym(hn), args), true, ltrue, ctx, alTail(lp2))
		m1 := xaEmit(alTail(rb), movRi(0, 7))
		m2 := xaEmit(m1, jmp(ldone))
		m3 := xaEmit(m2, label(ltrue))
		m4 := xaEmit(m3, movRrip(0, "rt_val_t"))
		return alCons(alHead(rb), xaEmit(m4, label(ldone)))
	} else if (xaF64abiSafeFixedBiP(hn, argc) == nil) {
		panic(alCat("f64abi: forbidden runtime call in $f64 body: ", hn))
	} else {
		binfo := xaBuiltinInfo(hn)
		flbl := nth(1, binfo)
		if alEqual(argc, 1) {
			return xaF64abiFixed1(flbl, alHead(args), ctx, mod)
		} else if alEqual(argc, 2) {
			return xaF64abiFixed2(flbl, alHead(args), nth(1, args), ctx, mod)
		} else {
			return xaF64abiFixed3(flbl, alHead(args), nth(1, args), nth(2, args), ctx, mod)
		}
	}
}

// Compile a top-level `$f64` ABI function body sequence, emitting intermediate forms for GPR effects and the final form into `xmm0`.
func xaCgF64abiSeq(forms any, intail any, ctx any, mod any) any {
	if (forms == nil) {
		return alCons(ctx, mod)
	} else if (alTail(forms) == nil) {
		return xaCgF64abiEmitF64(alHead(forms), 0, intail, ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaCgF64abiEmitGpr(alHead(forms), ctx, mod)
		ctx1 := xaCtxRestoreCar(saved, r1)
		return xaCgF64abiSeq(alTail(forms), intail, ctx1, alTail(r1))
	}
}

// Top-level driver compiling an unboxed `$f64` ABI function body and returning its final context, tail thunks, and updated module.
func xaCgF64abiFn(body any, retlbl any, ctx0 any, mod any) any {
	ctxin := xaFnctxUpd(
		ctx0,
		_boxed,
		nil,
		_capt,
		[]any{retlbl},
		_mut,
		nil,
		_leaf,
		nil,
		_freeregs,
		nil,
		_inlinedepth,
		0,
	)
	res := xaCgF64abiSeq(body, true, ctxin, mod)
	ctxf := alHead(res)
	return []any{ctxf, xaF64abiCtxThunks(ctxf), alTail(res)}
}

