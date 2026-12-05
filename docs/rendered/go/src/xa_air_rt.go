// [Alien pure view (go) | 330 fns, 0 structs | 0 effectful]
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
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Normalizes an Alien-S v2 keyword (symbol, string, or nil) to a lowercase string for dispatch.
func xaAirRtKwStr(x any) any {
	if (x == nil) {
		return "nil"
	} else if symbolp(x) {
		return symbolToString(x)
	} else if stringp(x) {
		return stringDowncase(x)
	} else {
		return nil
	}
}

// Extracts a routine, data, or symbol label name verbatim from a string or symbol.
func xaAirRtLblStr(x any) any {
	if stringp(x) {
		return x
	} else if symbolp(x) {
		return symbolToString(x)
	} else {
		return nil
	}
}

// Parses and validates an Alien-S v2 type designator against the AIR type system: a scalar type name, or a
// `(vec ELEM LANES)` SIMD vector type (canonicalized by the AIR type parser).
func xaAirRtParseTy(x any) any {
	if symbolp(x) {
		s := symbolToString(x)
		if alTruthy(xaAirTypeValidP(s)) {
			return s
		} else {
			panic(alCat("xa-air-rt: invalid type ", s))
		}
	} else if stringp(x) {
		if alTruthy(xaAirTypeValidP(x)) {
			return x
		} else {
			panic(alCat("xa-air-rt: invalid type ", x))
		}
	} else if pairp(x) {
		r := xaAirParseType(x)
		if alTruthy(xaAirErrP(r)) {
			panic(alTail(r))
		} else {
			return alTail(r)
		}
	} else {
		panic("xa-air-rt: type must be symbol, string or (vec ELEM LANES)")
	}
}

// Wraps a list of SSA variable names into (var name) AIR operands in original order.
func xaAirRtRevMapVars(vnames any, acc any) any {
	if (vnames == nil) {
		return reverse(acc)
	} else {
		return xaAirRtRevMapVars(alTail(vnames), alCons([]any{alSym("var"), alHead(vnames)}, acc))
	}
}

// Tail-recursive equality membership check for small Stage-0 slot-ID and symbol lists.
func xaAirRtInListP(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return xaAirRtInListP(x, alTail(xs))
	}
}

// Removes all occurrences of a symbol from a list while preserving relative order.
func xaAirRtDelSymLoop(xs any, nm any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if alEqual(alHead(xs), nm) {
		return xaAirRtDelSymLoop(alTail(xs), nm, acc)
	} else {
		return xaAirRtDelSymLoop(alTail(xs), nm, alCons(alHead(xs), acc))
	}
}

// Allocates a fresh 7-slot hot / 9-slot cold SSA lowering state for one Alien-S v2 routine.
func xaAirRtMkSt(target any, fnSigs any, fnRets any) any {
	return []any{
		0,
		nil,
		nil,
		[]any{0, map[any]any{}, map[any]any{}, map[any]any{}, nil, target, fnSigs, fnRets, nil},
		0,
		map[any]any{},
		nil,
	}
}

// Reports whether the lowerer currently has an open basic block accepting instructions.
func xaAirRtStOpenP(st any) any {
	return (!(alVecRef(st, 6) == nil))
}

// Returns the label name of the currently open basic block, or nil when closed.
func xaAirRtStBname(st any) any {
	b := alVecRef(st, 6)
	if (b == nil) {
		return nil
	} else {
		return alVecRef(b, 0)
	}
}

// Returns the SSA block-parameter list of the currently open basic block, or nil when closed.
func xaAirRtStBparams(st any) any {
	b := alVecRef(st, 6)
	if (b == nil) {
		return nil
	} else {
		return alVecRef(b, 1)
	}
}

// Returns the attribute list (e.g. loop-header) of the currently open basic block.
func xaAirRtStBattrs(st any) any {
	b := alVecRef(st, 6)
	if (b == nil) {
		return nil
	} else {
		return alVecRef(b, 2)
	}
}

// Returns the reversed instruction accumulator for the currently open basic block.
func xaAirRtStInsts(st any) any {
	return alVecRef(st, 1)
}

// Returns the reversed list of already-closed raw basic blocks for the current routine.
func xaAirRtStFblks(st any) any {
	return alVecRef(st, 2)
}

// Returns the next monotonically increasing SSA value-ID counter from the hot state.
func xaAirRtStVid(st any) any {
	return alVecRef(st, 0)
}

// Returns the next basic-block-ID counter from the hot state.
func xaAirRtStBid(st any) any {
	return alVecRef(st, 4)
}

// Returns the map of already-allocated SSA value and block names to prevent collisions.
func xaAirRtStUsed(st any) any {
	return alVecRef(st, 5)
}

// Returns the next lexical variable slot-ID counter from the cold state.
func xaAirRtStSid(st any) any {
	return alVecRef(alVecRef(st, 3), 0)
}

// Returns the lexical variable-name to slot-ID map active at the current program point.
func xaAirRtStEnv(st any) any {
	return alVecRef(alVecRef(st, 3), 1)
}

// Returns the slot-ID to AIR type map for all lexical variables in the current routine.
func xaAirRtStStys(st any) any {
	return alVecRef(alVecRef(st, 3), 2)
}

// Returns the current SSA operand map (slot-ID -> AIR operand) tracking mutable variable versions.
func xaAirRtStSvals(st any) any {
	return alVecRef(alVecRef(st, 3), 3)
}

// Returns the stack of enclosing while-loop descriptors used to lower break and continue.
func xaAirRtStLoops(st any) any {
	return alVecRef(alVecRef(st, 3), 4)
}

// Returns the compilation target string ("x86-64", "aarch64", or "portable") for impl selection.
func xaAirRtStTarget(st any) any {
	return alVecRef(alVecRef(st, 3), 5)
}

// Returns the module-wide routine-name to return-type-list map for call lowering.
func xaAirRtStSigs(st any) any {
	return alVecRef(alVecRef(st, 3), 6)
}

// Returns the declared return-type list of the routine currently being lowered.
func xaAirRtStRets(st any) any {
	return alVecRef(alVecRef(st, 3), 7)
}

// Returns the ordered list of in-scope lexical slot IDs eligible for join-point block parameters.
func xaAirRtStAsids(st any) any {
	return alVecRef(alVecRef(st, 3), 8)
}

// Functionally replaces the 9-slot cold state vector while keeping all hot slots.
func xaAirRtStWithCold(st any, ncold any) any {
	return []any{
		alVecRef(st, 0),
		alVecRef(st, 1),
		alVecRef(st, 2),
		ncold,
		alVecRef(st, 4),
		alVecRef(st, 5),
		alVecRef(st, 6),
	}
}

// Updates the open basic block descriptor, current instruction list, and closed block list.
func xaAirRtStSetBlk(st any, cbid any, bname any, bparams any, battrs any, instsRev any, fblksRev any) any {
	return []any{
		alVecRef(st, 0),
		instsRev,
		fblksRev,
		alVecRef(st, 3),
		alVecRef(st, 4),
		alVecRef(st, 5),
		func() any { if (cbid == nil) { return nil }; return []any{bname, bparams, battrs} }(),
	}
}

// Updates the SSA value/block ID counters and reserved-name set after allocating a fresh name.
func xaAirRtStSetIds(st any, vid any, bid any, used any) any {
	return []any{vid, alVecRef(st, 1), alVecRef(st, 2), alVecRef(st, 3), bid, used, alVecRef(st, 6)}
}

// Replaces lexical environment, slot-type/value maps, and active slot-ID list on scope changes.
func xaAirRtStSetVars(st any, sidCnt any, env any, stys any, svals any, asids any) any {
	c := alVecRef(st, 3)
	return xaAirRtStWithCold(
		st,
		[]any{
			sidCnt,
			env,
			stys,
			svals,
			alVecRef(c, 4),
			alVecRef(c, 5),
			alVecRef(c, 6),
			alVecRef(c, 7),
			asids,
		},
	)
}

// Replaces only the current slot-ID to SSA-operand map (used on set! and CFG joins).
func xaAirRtStSetSvals(st any, svals any) any {
	c := alVecRef(st, 3)
	return xaAirRtStWithCold(
		st,
		[]any{
			alVecRef(c, 0),
			alVecRef(c, 1),
			alVecRef(c, 2),
			svals,
			alVecRef(c, 4),
			alVecRef(c, 5),
			alVecRef(c, 6),
			alVecRef(c, 7),
			alVecRef(c, 8),
		},
	)
}

// Replaces the active while-loop stack when entering or leaving a loop body.
func xaAirRtStSetLoops(st any, loops any) any {
	c := alVecRef(st, 3)
	return xaAirRtStWithCold(
		st,
		[]any{
			alVecRef(c, 0),
			alVecRef(c, 1),
			alVecRef(c, 2),
			alVecRef(c, 3),
			loops,
			alVecRef(c, 5),
			alVecRef(c, 6),
			alVecRef(c, 7),
			alVecRef(c, 8),
		},
	)
}

// Probes prefixed numeric candidates until finding an unused SSA value or block name.
func xaAirRtFreshNameLoop(pfx any, id any, used any) any {
	cand := alCat(pfx, numberToString(id))
	if alTruthy(xaSbHasP(cand, used)) {
		return xaAirRtFreshNameLoop(pfx, alWrap((id + 1)), used)
	} else {
		return []any{cand, alWrap((id + 1)), xaSbPut(cand, true, used)}
	}
}

// Allocates a collision-free SSA value name with the given prefix and advances the value counter.
func xaAirRtFreshVal(pfx any, st any) any {
	r := xaAirRtFreshNameLoop(pfx, xaAirRtStVid(st), xaAirRtStUsed(st))
	return alCons(nth(0, r), xaAirRtStSetIds(st, nth(1, r), xaAirRtStBid(st), nth(2, r)))
}

// Allocates a collision-free basic block label with the given prefix and advances the block counter.
func xaAirRtFreshBlk(pfx any, st any) any {
	r := xaAirRtFreshNameLoop(pfx, xaAirRtStBid(st), xaAirRtStUsed(st))
	return alCons(nth(0, r), xaAirRtStSetIds(st, xaAirRtStVid(st), nth(1, r), nth(2, r)))
}

// Opens a new basic block with empty instruction list, ready to receive lowered AIR instructions.
func xaAirRtOpenBlk(bname any, bparams any, battrs any, st any) any {
	return xaAirRtStSetBlk(st, 1, bname, bparams, battrs, nil, xaAirRtStFblks(st))
}

// Appends an AIR instruction to the currently open block, dropping instructions in unreachable code.
func xaAirRtPushInst(ins any, st any) any {
	if (!alTruthy(xaAirRtStOpenP(st))) {
		return st
	} else {
		return []any{
			alVecRef(st, 0),
			alCons(ins, alVecRef(st, 1)),
			alVecRef(st, 2),
			alVecRef(st, 3),
			alVecRef(st, 4),
			alVecRef(st, 5),
			alVecRef(st, 6),
		}
	}
}

// Finalizes the open basic block with its terminator and pushes it onto the closed-blocks list.
func xaAirRtCloseBlk(term any, st any) any {
	if (!alTruthy(xaAirRtStOpenP(st))) {
		return st
	} else {
		fb := []any{
			xaAirRtStBname(st),
			xaAirRtStBparams(st),
			reverse(xaAirRtStInsts(st)),
			term,
			xaAirRtStBattrs(st),
		}
		return xaAirRtStSetBlk(st, nil, nil, nil, nil, nil, alCons(fb, xaAirRtStFblks(st)))
	}
}

// Emits a single-result AIR instruction with attributes, returning ((var . ty) . next-state); the fresh
// name and the instruction push share one hot-state rebuild (the push is dropped in unreachable code).
func xaAirRtEmit1Attrs(pfx any, ty any, op any, args any, attrs any, st any) any {
	r := xaAirRtFreshNameLoop(pfx, alVecRef(st, 0), alVecRef(st, 5))
	vn := alHead(r)
	ins := xaAirMkInst([]any{[]any{vn, ty}}, op, args, nil, nil, attrs)
	insts := func() any { if (alVecRef(st, 6) == nil) { return alVecRef(st, 1) }; return alCons(ins, alVecRef(st, 1)) }()
	return alCons(alCons([]any{alSym("var"), vn}, ty), []any{
		nth(1, r),
		insts,
		alVecRef(st, 2),
		alVecRef(st, 3),
		alVecRef(st, 4),
		nth(2, r),
		alVecRef(st, 6),
	})
}

// Emits a single-result AIR instruction without extra attributes, returning ((var . ty) . next-state).
func xaAirRtEmit1(pfx any, ty any, op any, args any, st any) any {
	return xaAirRtEmit1Attrs(pfx, ty, op, args, nil, st)
}

// Emits a zero-result side-effecting AIR instruction carrying explicit attributes (e.g. memory ordering).
func xaAirRtEmit0Attrs(op any, args any, attrs any, st any) any {
	return xaAirRtPushInst(xaAirMkInst(nil, op, args, nil, nil, attrs), st)
}

// Emits a zero-result side-effecting AIR instruction (stores, fences, memcpy, void calls).
func xaAirRtEmit0(op any, args any, st any) any {
	return xaAirRtEmit0Attrs(op, args, nil, st)
}

// Allocates a new lexical slot ID, binding a source variable name to its AIR type and initial operand.
func xaAirRtBindSlot(nm any, ty any, op any, st any) any {
	sid := xaAirRtStSid(st)
	env := xaSbPut(nm, sid, xaAirRtStEnv(st))
	stys := xaSbPut(sid, ty, xaAirRtStStys(st))
	svals := xaSbPut(sid, op, xaAirRtStSvals(st))
	asids := alCons(sid, xaAirRtStAsids(st))
	return xaAirRtStSetVars(st, alWrap((sid + 1)), env, stys, svals, asids)
}

// Collects identifier names introduced by a let/let*/let-mv binding list for shadowing analysis.
func xaAirRtExtractBindingsNames(bs any, acc any) any {
	if (bs == nil) {
		return acc
	} else {
		b := alHead(bs)
		if (pairp(b) && pairp(alTail(b))) {
			nm := xaAirIdentStr(alHead(b))
			return xaAirRtExtractBindingsNames(
				alTail(bs),
				func() any { if stringp(nm) { return alCons(nm, acc) }; return acc }(),
			)
		} else {
			return xaAirRtExtractBindingsNames(alTail(bs), acc)
		}
	}
}

// Masks shadowed local variable names to nil in a scan environment so inner set! forms are ignored.
func xaAirRtShadowEnv(names any, env any) any {
	if (names == nil) {
		return env
	} else {
		return xaAirRtShadowEnv(alTail(names), xaSbPut(alHead(names), nil, env))
	}
}

// Worklist-scans a while-loop body for outer slot IDs mutated by set! to determine loop-header SSA params.
func xaAirRtScanMutLoop(wl any, sidsRev any, seen any) any {
	if (wl == nil) {
		return reverse(sidsRev)
	} else {
		item := alHead(wl)
		rem := alTail(wl)
		form := alHead(item)
		env := alTail(item)
		if (!(pairp(form) && alTruthy(xaAirProperListP(form)))) {
			return xaAirRtScanMutLoop(rem, sidsRev, seen)
		} else {
			hd := xaAirRtKwStr(alHead(form))
			if alEqual(hd, "set!") {
				nm := xaAirIdentStr(nth(1, form))
				h := func() any { if stringp(nm) { return xaSbGet(nm, env) }; return nil }()
				sid := func() any { if (h == nil) { return nil }; return alTail(h) }()
				if ((!(sid == nil)) && (xaAirRtInListP(sid, seen) == nil)) {
					return xaAirRtScanMutLoop(rem, alCons(sid, sidsRev), alCons(sid, seen))
				} else {
					return xaAirRtScanMutLoop(rem, sidsRev, seen)
				}
			} else if (alEqual(hd, "let") || alEqual(hd, "let*")) {
				bnames := xaAirRtExtractBindingsNames(nth(1, form), nil)
				nenv := xaAirRtShadowEnv(bnames, env)
				body := alTail(alTail(form))
				wl1 := xaAirRtPushForms(body, nenv, rem)
				return xaAirRtScanMutLoop(wl1, sidsRev, seen)
			} else if alEqual(hd, "let-mv") {
				bnames := xaAirRtExtractBindingsNames(nth(1, form), nil)
				nenv := xaAirRtShadowEnv(bnames, env)
				body := alTail(alTail(alTail(form)))
				wl1 := xaAirRtPushForms(body, nenv, rem)
				return xaAirRtScanMutLoop(wl1, sidsRev, seen)
			} else if alEqual(hd, "if") {
				w0 := func() any { if (xaListLen(form) >= 4) { return alCons(alCons(nth(3, form), env), rem) }; return rem }()
				w1 := func() any { if (xaListLen(form) >= 3) { return alCons(alCons(nth(2, form), env), w0) }; return w0 }()
				return xaAirRtScanMutLoop(w1, sidsRev, seen)
			} else if (alEqual(hd, "progn") || alEqual(hd, "when") || alEqual(hd, "unless") || alEqual(hd, "while")) {
				sub := func() any { if alEqual(hd, "progn") { return alTail(form) }; return alTail(alTail(form)) }()
				return xaAirRtScanMutLoop(xaAirRtPushForms(sub, env, rem), sidsRev, seen)
			} else if alEqual(hd, "impl") {
				wl1 := xaAirRtPushImplBodies(alTail(form), env, rem)
				return xaAirRtScanMutLoop(wl1, sidsRev, seen)
			} else {
				return xaAirRtScanMutLoop(rem, sidsRev, seen)
			}
		}
	}
}

// Pairs each form with its lexical scan environment and prepends them onto the mutation-scan worklist.
func xaAirRtPushFormsAcc(xs any, env any, acc any, wl any) any {
	if (xs == nil) {
		return xaRevPrepend(acc, wl)
	} else {
		return xaAirRtPushFormsAcc(alTail(xs), env, alCons(alCons(alHead(xs), env), acc), wl)
	}
}

// Enqueues a sequence of AST forms under one scan environment onto the mutation-scan worklist.
func xaAirRtPushForms(xs any, env any, wl any) any {
	return xaAirRtPushFormsAcc(xs, env, nil, wl)
}

// Enqueues all target-conditional (impl ...) arm bodies for conservative loop-mutation analysis.
func xaAirRtPushImplBodies(arms any, env any, wl any) any {
	if (arms == nil) {
		return wl
	} else {
		arm := alHead(arms)
		return xaAirRtPushImplBodies(
			alTail(arms),
			env,
			func() any { if pairp(arm) { return xaAirRtPushForms(alTail(arm), env, wl) }; return wl }(),
		)
	}
}

// Parses an Alien-S v2 routine parameter list ((name ty) ...) into AIR parameter descriptors.
func xaAirRtParseParamList(pforms any, acc any) any {
	if (pforms == nil) {
		return reverse(acc)
	} else {
		p := alHead(pforms)
		if (!(pairp(p) && alEqual(xaListLen(p), 2))) {
			panic("xa-air-rt: routine param must be (name ty)")
		} else {
			nm := xaAirIdentStr(nth(0, p))
			ty := xaAirRtParseTy(nth(1, p))
			return xaAirRtParseParamList(alTail(pforms), alCons([]any{nm, ty, nil}, acc))
		}
	}
}

// Parses and validates a routine's (-> (ty ...)) return-type list.
func xaAirRtParseRetList(rforms any, acc any) any {
	if (rforms == nil) {
		return reverse(acc)
	} else {
		return xaAirRtParseRetList(alTail(rforms), alCons(xaAirRtParseTy(alHead(rforms)), acc))
	}
}

// Extracts string label aliases from an (entry ...) routine attribute.
func xaAirRtParseEntryNames(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		s := xaAirRtLblStr(alHead(xs))
		if stringp(s) {
			return xaAirRtParseEntryNames(alTail(xs), alCons(s, acc))
		} else {
			panic("xa-air-rt: invalid entry alias name")
		}
	}
}

// Parses a routine's (attrs ...) clause into normalized AIR attribute strings and (entry ...) pairs.
func xaAirRtParseAttrs(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		a := alHead(xs)
		if (symbolp(a) || stringp(a)) {
			return xaAirRtParseAttrs(alTail(xs), alCons(xaAirRtKwStr(a), acc))
		} else if (pairp(a) && alTruthy(xaAirProperListP(a))) {
			hd := xaAirRtKwStr(alHead(a))
			if alEqual(hd, "entry") {
				return xaAirRtParseAttrs(
					alTail(xs),
					alCons(alCons("entry", xaAirRtParseEntryNames(alTail(a), nil)), acc),
				)
			} else {
				return xaAirRtParseAttrs(alTail(xs), alCons(alCons(hd, alTail(a)), acc))
			}
		} else {
			panic("xa-air-rt: invalid routine attr")
		}
	}
}

// Parses a top-level (routine name params [-> rets] [(attrs ...)] body...) header.
func xaAirRtParseRoutineHdr(form any) any {
	if (!(pairp(form) && alTruthy(xaAirProperListP(form)) && (xaListLen(form) >= 3))) {
		panic("xa-air-rt: malformed routine form")
	} else {
		hd := xaAirRtKwStr(nth(0, form))
		fname := xaAirRtLblStr(nth(1, form))
		params := xaAirRtParseParamList(nth(2, form), nil)
		tail0 := alTail(alTail(alTail(form)))
		hasArrow := (pairp(tail0) && alEqual(xaAirRtKwStr(alHead(tail0)), "->"))
		rets := func() any {
			if alTruthy(hasArrow) {
				rf := nth(1, tail0)
				if (rf == nil) {
					return nil
				} else {
					return xaAirRtParseRetList(rf, nil)
				}
			} else {
				return nil
			}
		}()
		tail1 := func() any { if alTruthy(hasArrow) { return alTail(alTail(tail0)) }; return tail0 }()
		hasAttrs := (pairp(tail1) && pairp(alHead(tail1)) && alEqual(xaAirRtKwStr(alHead(alHead(tail1))), "attrs"))
		attrs := func() any { if alTruthy(hasAttrs) { return xaAirRtParseAttrs(alTail(alHead(tail1)), nil) }; return nil }()
		body := func() any { if alTruthy(hasAttrs) { return alTail(tail1) }; return tail1 }()
		if ((!(alEqual(hd, "routine"))) || (!stringp(fname))) {
			panic("xa-air-rt: expected (routine name ...)")
		} else {
			return []any{fname, params, rets, attrs, body}
		}
	}
}

// Reports whether an external hand-assembled trampoline symbol is a non-GC leaf (read/write only).
func xaAirRtNogcExtP(fnm any) any {
	return alEqual(fnm, "rt_sha256_blocks_shani")
}

// Seeds the routine signature map with return types for hand-assembled trampolines and GC/allocator entries.
func xaAirRtDefaultSigs() any {
	m := map[any]any{}
	m_2 := xaSbPut("rt_gc_entry", nil, m)
	m_3 := xaSbPut("rt_alloc", []any{"i64"}, m_2)
	m_4 := xaSbPut("rt_alloc_slow", []any{"i64"}, m_3)
	m_5 := xaSbPut("rt_call_clo", []any{"val"}, m_4)
	m_6 := xaSbPut("rt_call_clo_vec", []any{"val"}, m_5)
	m_7 := xaSbPut("rt_clone_thread", []any{"i64"}, m_6)
	m_8 := xaSbPut("rt_jit_invoke_tramp", []any{"val"}, m_7)
	m_9 := xaSbPut("rt_sb_longjmp", nil, m_8)
	m_10 := xaSbPut("rt_sha256_blocks_shani", nil, m_9)
	m_11 := xaSbPut("rt_b_xa_try", []any{"val"}, m_10)
	m_12 := xaSbPut("rt_unwind_return", nil, m_11)
	m_13 := xaSbPut("rt_lib_run_init_on_tc", []any{"i64"}, m_12)
	m_14 := xaSbPut("xa_init_program", nil, m_13)
	return m_14
}

// Pre-scans module forms to collect every routine's declared return-type list before lowering calls.
func xaAirRtScanModSigs(forms any, sigs any) any {
	if (forms == nil) {
		return sigs
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			hdr := xaAirRtParseRoutineHdr(f)
			return xaAirRtScanModSigs(alTail(forms), xaSbPut(nth(0, hdr), nth(2, hdr), sigs))
		} else {
			return xaAirRtScanModSigs(alTail(forms), sigs)
		}
	}
}

// Returns true if form x is a proper list of exact length n.
func xaAirRtSFormP(x any, n any) any {
	return alAnd(
		pairp(x),
		func() any {
			return alAnd(xaAirProperListP(x), func() any { return (xaListLen(x) == n) })
		},
	)
}

// Validates a typed Alien-S identifier symbol, rejecting empty, nil/t, and reserved xa-s- names.
func xaAirRtSName(x any) any {
	if (symbolp(x) && (!(x == nil)) && (!(alEq(x, true)))) {
		s := symbolToString(x)
		if (alLen(s) == 0) {
			panic("Alien-S: empty identifier")
		} else if ((alLen(s) >= 5) && alEqual(alSub(s, 0, 5), "xa-s-")) {
			panic("Alien-S: names beginning with xa-s- are reserved")
		} else {
			return s
		}
	} else {
		panic("Alien-S: expected an identifier")
	}
}

// Looks up an identifier in the typed Alien-S lexical environment or fails on unbound names.
func xaAirRtSBinding(x any, env any) any {
	nm := xaAirRtSName(x)
	entry := xaSbGet(nm, env)
	if (entry == nil) {
		panic(alCat("Alien-S: unbound name ", nm))
	} else {
		return alTail(entry)
	}
}

// Resolves a borrowed byte-slice parameter binding, rejecting scalar i64 locals.
func xaAirRtSSlice(x any, env any) any {
	b := xaAirRtSBinding(x, env)
	if pairp(b) {
		return b
	} else {
		panic("Alien-S: expected a (slice u8) parameter")
	}
}

// Resolve a writable (slice u8 mut) parameter binding, rejecting read-only slices and scalars.
func xaAirRtSMutSlice(x any, env any) any {
	b := xaAirRtSBinding(x, env)
	if (pairp(b) && alTruthy(nth(2, b))) {
		return b
	} else {
		panic("Alien-S: put! requires a (slice u8 mut) parameter")
	}
}

// Parses typed Alien-S parameters into the lexical env, flattened 64-bit ABI params, and hoisted ptr binds.
func xaAirRtSParams(ps any, env any, abiRev any, ptrRev any) any {
	if (ps == nil) {
		return []any{env, reverse(abiRev), reverse(ptrRev)}
	} else {
		p := alHead(ps)
		valid := func() any { if alTruthy(xaAirRtSFormP(p, 2)) { return true }; return func() any { panic("Alien-S: expected (name type) parameter") }() }()
		nm := xaAirRtSName(alHead(p))
		ty := nth(1, p)
		if (!(xaSbGet(nm, env) == nil)) {
			panic(alCat("Alien-S: duplicate parameter ", nm))
		} else if alEq(ty, alSym("i64")) {
			return xaAirRtSParams(alTail(ps), xaSbPut(nm, alSym("i64"), env), alCons(p, abiRev), ptrRev)
		} else if (alEqual(ty, []any{alSym("slice"), alSym("u8")}) ||
			alEqual(ty, []any{alSym("slice"), alSym("u8"), alSym("mut")})) {
			base := alSym(alCat("xa-s-base-", nm))
			len_2 := alSym(alCat("xa-s-len-", nm))
			ptr := alSym(alCat("xa-s-ptr-", nm))
			mut := alEqual(ty, []any{alSym("slice"), alSym("u8"), alSym("mut")})
			return xaAirRtSParams(
				alTail(ps),
				xaSbPut(nm, []any{ptr, len_2, mut}, env),
				alCons([]any{len_2, alSym("i64")}, alCons([]any{base, alSym("i64")}, abiRev)),
				alCons([]any{ptr, alSym("ptr"), []any{alSym("i64->ptr"), base}}, ptrRev),
			)
		} else {
			panic("Alien-S: expected i64, (slice u8), or (slice u8 mut) parameter")
		}
	}
}

// Atom naming the constant zero in bounds facts.
func xaAirRtSZero() any {
	return "xa-s-zero"
}

// Returns true if k is an integer with |k| < 2^31, the only constants bounds facts carry.
func xaAirRtSSmallP(k any) any {
	return (numberp(k) && (!f64p(k)) && (k >= -2147483648) && (k <= 2147483647))
}

// Records fact a - b <= c, dropping trivial or oversized facts and keeping only the tightest c per (a, b).
func xaAirRtSFactAdd(fs any, a any, b any, c any) any {
	if (!alTruthy(xaAirRtSSmallP(c))) {
		return fs
	} else if (alEqual(a, b) && (c >= 0)) {
		return fs
	} else {
		return xaAirRtSFactAddLoop(fs, fs, a, b, c, nil)
	}
}

// Scans for an existing (a b c') fact: keeps fs when c' <= c, replaces it when c is tighter, else prepends.
func xaAirRtSFactAddLoop(fs any, xs any, a any, b any, c any, acc any) any {
	if (xs == nil) {
		return alCons([]any{a, b, c}, fs)
	} else if (alEqual(nth(0, alHead(xs)), a) && alEqual(nth(1, alHead(xs)), b)) {
		if (nth(2, alHead(xs)) <= c) {
			return fs
		} else {
			return xaRevPrepend(acc, alCons([]any{a, b, c}, alTail(xs)))
		}
	} else {
		return xaAirRtSFactAddLoop(fs, alTail(xs), a, b, c, alCons(alHead(xs), acc))
	}
}

// Records every fact of xs into fs.
func xaAirRtSFactAddAll(fs any, xs any) any {
	if (xs == nil) {
		return fs
	} else {
		return xaAirRtSFactAddAll(
			xaAirRtSFactAdd(fs, nth(0, alHead(xs)), nth(1, alHead(xs)), nth(2, alHead(xs))),
			alTail(xs),
		)
	}
}

// One Bellman-Ford pass: each fact (a b c) relaxes edge b -> a with weight c; returns (changed . dist).
func xaAirRtSRelax(cs any, dist any, changed any) any {
	if (cs == nil) {
		return alCons(changed, dist)
	} else {
		c := alHead(cs)
		db := xaSbGetVal(nth(1, c), dist)
		if (db == nil) {
			return xaAirRtSRelax(alTail(cs), dist, changed)
		} else {
			nd := (db + nth(2, c))
			da := xaSbGetVal(nth(0, c), dist)
			if ((da == nil) || (nd < da)) {
				return xaAirRtSRelax(alTail(cs), xaSbPut(nth(0, c), nd, dist), true)
			} else {
				return xaAirRtSRelax(alTail(cs), dist, changed)
			}
		}
	}
}

// Repeats relaxation passes until stable; returns nil if a pass still changes after the bound (contradictory facts).
func xaAirRtSDistsLoop(fs any, dist any, rounds any) any {
	r := xaAirRtSRelax(fs, dist, nil)
	if (alHead(r) == nil) {
		return alTail(r)
	} else if (rounds <= 0) {
		return nil
	} else {
		return xaAirRtSDistsLoop(fs, alTail(r), alWrap((rounds - 1)))
	}
}

// Maps each atom x reachable from src to the tightest c with x - src <= c, or nil when the facts contradict.
func xaAirRtSDists(fs any, src any) any {
	return xaAirRtSDistsLoop(fs, xaSbPut(src, 0, map[any]any{}), xaListLen(fs))
}

// Returns the tightest derivable c with a - b <= c, or nil when unbounded or contradictory.
func xaAirRtSBound(fs any, a any, b any) any {
	if alEqual(a, b) {
		return 0
	} else {
		d := xaAirRtSDists(fs, b)
		if (d == nil) {
			return nil
		} else {
			return xaSbGetVal(a, d)
		}
	}
}

// Returns true if fs holds a direct fact (a b c') with c' <= c (the common one-step case, no path search).
func xaAirRtSDirectP(fs any, a any, b any, c any) any {
	if (fs == nil) {
		return nil
	} else if (alEqual(nth(0, alHead(fs)), a) && alEqual(nth(1, alHead(fs)), b) && (nth(2, alHead(fs)) <= c)) {
		return true
	} else {
		return xaAirRtSDirectP(alTail(fs), a, b, c)
	}
}

// Returns true if a - b <= c follows from fs.
func xaAirRtSProve(fs any, a any, b any, c any) any {
	if alTruthy(xaAirRtSDirectP(fs, a, b, c)) {
		return true
	} else {
		k := xaAirRtSBound(fs, a, b)
		return ((!(k == nil)) && (k <= c))
	}
}

// Reverses every fact edge, so distances from x give bounds of x - y instead of y - x.
func xaAirRtSRev(fs any, acc any) any {
	if (fs == nil) {
		return acc
	} else {
		return xaAirRtSRev(
			alTail(fs),
			alCons([]any{nth(1, alHead(fs)), nth(0, alHead(fs)), nth(2, alHead(fs))}, acc),
		)
	}
}

// Collects the distinct atoms mentioned by fs onto acc.
func xaAirRtSAtoms(fs any, acc any) any {
	if (fs == nil) {
		return acc
	} else {
		a := nth(0, alHead(fs))
		b := nth(1, alHead(fs))
		acc1 := func() any { if alTruthy(xaAirRtInListP(a, acc)) { return acc }; return alCons(a, acc) }()
		return xaAirRtSAtoms(
			alTail(fs),
			func() any { if alTruthy(xaAirRtInListP(b, acc1)) { return acc1 }; return alCons(b, acc1) }(),
		)
	}
}

// Adds edge (atom src 0) for every atom, giving one source that reaches the whole fact graph.
func xaAirRtSSrcEdges(atoms any, src any, acc any) any {
	if (atoms == nil) {
		return acc
	} else {
		return xaAirRtSSrcEdges(alTail(atoms), src, alCons([]any{alHead(atoms), src, 0}, acc))
	}
}

// Returns true unless fs is contradictory (a negative cycle, i.e. an unreachable program point).
func xaAirRtSFeasibleP(fs any) any {
	return (!(xaAirRtSDists(xaAirRtSSrcEdges(xaAirRtSAtoms(fs, nil), "xa-s-src", fs), "xa-s-src") == nil))
}

// Splits fs around atom x into (ins outs rest): ins are (u x c) facts and outs are (x v c) facts. A self-loop
// (x x c) (c < 0: contradictory facts, an unreachable point) moves to rest as (zero zero c), keeping the
// contradiction without mentioning x.
func xaAirRtSSplit(fs any, x any, ins any, outs any, rest any) any {
	if (fs == nil) {
		return []any{ins, outs, rest}
	} else if (alEqual(nth(0, alHead(fs)), x) && alEqual(nth(1, alHead(fs)), x)) {
		return xaAirRtSSplit(
			alTail(fs),
			x,
			ins,
			outs,
			alCons([]any{xaAirRtSZero(), xaAirRtSZero(), nth(2, alHead(fs))}, rest),
		)
	} else if alEqual(nth(1, alHead(fs)), x) {
		return xaAirRtSSplit(alTail(fs), x, alCons(alHead(fs), ins), outs, rest)
	} else if alEqual(nth(0, alHead(fs)), x) {
		return xaAirRtSSplit(alTail(fs), x, ins, alCons(alHead(fs), outs), rest)
	} else {
		return xaAirRtSSplit(alTail(fs), x, ins, outs, alCons(alHead(fs), rest))
	}
}

// Combines one (u x c1) fact with every (x v c2) fact into u - v <= c1 + c2.
func xaAirRtSElimPair(in any, outs any, fs any) any {
	if (outs == nil) {
		return fs
	} else {
		return xaAirRtSElimPair(
			in,
			alTail(outs),
			xaAirRtSFactAdd(fs, nth(0, in), nth(1, alHead(outs)), (nth(2, in) + nth(2, alHead(outs)))),
		)
	}
}

// Combines every (u x c1) fact with every (x v c2) fact.
func xaAirRtSElimIns(ins any, outs any, fs any) any {
	if (ins == nil) {
		return fs
	} else {
		return xaAirRtSElimIns(alTail(ins), outs, xaAirRtSElimPair(alHead(ins), outs, fs))
	}
}

// Forgets atom x but keeps every fact it implied between other atoms (Fourier-Motzkin elimination).
func xaAirRtSElim(fs any, x any) any {
	sp := xaAirRtSSplit(fs, x, nil, nil, nil)
	return xaAirRtSElimIns(nth(0, sp), nth(1, sp), nth(2, sp))
}

// Eliminates every atom named in xs.
func xaAirRtSElimAll(fs any, xs any) any {
	if (xs == nil) {
		return fs
	} else {
		return xaAirRtSElimAll(xaAirRtSElim(fs, alHead(xs)), alTail(xs))
	}
}

// Rewrites facts for x := x + k: (x b c) becomes (x b c+k) and (a x c) becomes (a x c-k); a self-loop
// (x x c) is unchanged by the shift.
func xaAirRtSShift(fs any, x any, k any, acc any) any {
	if (fs == nil) {
		return acc
	} else {
		f := alHead(fs)
		a := nth(0, f)
		b := nth(1, f)
		c := nth(2, f)
		return xaAirRtSShift(
			alTail(fs),
			x,
			k,
			func() any {
				if (alEqual(a, x) && alEqual(b, x)) {
					return xaAirRtSFactAdd(acc, a, b, c)
				} else if alEqual(a, x) {
					return xaAirRtSFactAdd(acc, a, b, (c + k))
				} else if alEqual(b, x) {
					return xaAirRtSFactAdd(acc, a, b, (c - k))
				} else {
					return xaAirRtSFactAdd(acc, a, b, c)
				}
			}(),
		)
	}
}

// Returns the larger of two bounds.
func xaAirRtSMax(a any, b any) any {
	if (a > b) {
		return a
	} else {
		return b
	}
}

// Adds the join of both paths' bounds of each a - src (a in atoms) to acc.
func xaAirRtSJoinDst(atoms any, src any, d1 any, d2 any, acc any) any {
	if (atoms == nil) {
		return acc
	} else {
		a := alHead(atoms)
		e1 := func() any { if ((d1 == nil) || alEqual(a, src)) { return nil }; return xaSbGetVal(a, d1) }()
		e2 := func() any { if ((d2 == nil) || alEqual(a, src)) { return nil }; return xaSbGetVal(a, d2) }()
		return xaAirRtSJoinDst(
			alTail(atoms),
			src,
			d1,
			d2,
			func() any { if ((e1 == nil) || (e2 == nil)) { return acc }; return xaAirRtSFactAdd(acc, a, src, xaAirRtSMax(e1, e2)) }(),
		)
	}
}

// Adds joined bounds for every source atom in srcs.
func xaAirRtSJoinSrc(srcs any, atoms any, f1 any, f2 any, acc any) any {
	if (srcs == nil) {
		return acc
	} else {
		b := alHead(srcs)
		return xaAirRtSJoinSrc(
			alTail(srcs),
			atoms,
			f1,
			f2,
			xaAirRtSJoinDst(atoms, b, xaAirRtSDists(f1, b), xaAirRtSDists(f2, b), acc),
		)
	}
}

// Keeps the atoms of xs that also occur in ys.
func xaAirRtSCommon(xs any, ys any, acc any) any {
	if (xs == nil) {
		return acc
	} else if alTruthy(xaAirRtInListP(alHead(xs), ys)) {
		return xaAirRtSCommon(alTail(xs), ys, alCons(alHead(xs), acc))
	} else {
		return xaAirRtSCommon(alTail(xs), ys, acc)
	}
}

// Facts holding after either of two paths: every bound derivable on both, at the weaker constant
// (only atoms mentioned on both paths can be bounded on both; a contradictory path contributes nothing).
func xaAirRtSJoin(f1 any, f2 any) any {
	if alEqual(f1, f2) {
		return f1
	} else if (!alTruthy(xaAirRtSFeasibleP(f1))) {
		return f2
	} else if (!alTruthy(xaAirRtSFeasibleP(f2))) {
		return f1
	} else {
		atoms := xaAirRtSCommon(xaAirRtSAtoms(f1, nil), xaAirRtSAtoms(f2, nil), nil)
		return xaAirRtSJoinSrc(atoms, atoms, f1, f2, nil)
	}
}

// Joins a list of break-point fact sets into fs.
func xaAirRtSJoinAll(fss any, fs any) any {
	if (fss == nil) {
		return fs
	} else {
		return xaAirRtSJoinAll(alTail(fss), xaAirRtSJoin(alHead(fss), fs))
	}
}

// Returns true if the source expression x mentions any symbol in names.
func xaAirRtSMentionsP(stk any, names any) any {
	if (stk == nil) {
		return nil
	} else if symbolp(alHead(stk)) {
		if alTruthy(xaAirRtInListP(alHead(stk), names)) {
			return true
		} else {
			return xaAirRtSMentionsP(alTail(stk), names)
		}
	} else if pairp(alHead(stk)) {
		return xaAirRtSMentionsP(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))), names)
	} else {
		return xaAirRtSMentionsP(alTail(stk), names)
	}
}

// Collects the names assigned by set! anywhere in a statement worklist (conservatively ignoring shadowing).
func xaAirRtSAssigned(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else if (!pairp(alHead(stk))) {
		return xaAirRtSAssigned(alTail(stk), acc)
	} else if (alEq(alHead(alHead(stk)), alSym("set!")) &&
		pairp(alTail(alHead(stk))) &&
		symbolp(nth(1, alHead(stk)))) {
		nm := symbolToString(nth(1, alHead(stk)))
		return xaAirRtSAssigned(
			alTail(stk),
			func() any { if alTruthy(xaAirRtInListP(nm, acc)) { return acc }; return alCons(nm, acc) }(),
		)
	} else {
		return xaAirRtSAssigned(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))), acc)
	}
}

// Returns true if atom p plus constant k stays in i64 range: some fact bounds p away from the end k moves toward.
// Against zero the bound itself must leave room (k > 0: p <= e needs e <= INT64_MAX - k; k < 0: p >= -e needs
// e <= 2^63 + k); against another atom y (itself in i64 range) it must keep a margin of |k|.
func xaAirRtSRoomP(fs any, p any, k any) any {
	if (alEqual(p, xaAirRtSZero()) || (k == 0)) {
		return true
	} else if (k > 0) {
		return xaAirRtSRoomKeys(
			xaAirRtSAtoms(fs, nil),
			xaAirRtSDists(xaAirRtSRev(fs, nil), p),
			p,
			(0 - k),
			(9223372036854775807 - k),
		)
	} else {
		return xaAirRtSRoomKeys(
			xaAirRtSAtoms(fs, nil),
			xaAirRtSDists(fs, p),
			p,
			k,
			(alBigInt("9223372036854775808") + k),
		)
	}
}

// Scans atoms ks for zero bounded by at most zcap in distance map d, or another non-p atom bounded by at most lim.
func xaAirRtSRoomKeys(ks any, d any, p any, lim any, zcap any) any {
	if ((ks == nil) || (d == nil)) {
		return nil
	} else {
		e := func() any { if alEqual(alHead(ks), p) { return nil }; return xaSbGetVal(alHead(ks), d) }()
		if (e == nil) {
			return xaAirRtSRoomKeys(alTail(ks), d, p, lim, zcap)
		} else if alEqual(alHead(ks), xaAirRtSZero()) {
			if (e <= zcap) {
				return true
			} else {
				return xaAirRtSRoomKeys(alTail(ks), d, p, lim, zcap)
			}
		} else if (e <= lim) {
			return true
		} else {
			return xaAirRtSRoomKeys(alTail(ks), d, p, lim, zcap)
		}
	}
}

// Collects the symbols occurring anywhere in the forms of worklist stk onto acc.
func xaAirRtSSyms(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else if symbolp(alHead(stk)) {
		return xaAirRtSSyms(
			alTail(stk),
			func() any { if ((alHead(stk) == nil) || alTruthy(xaAirRtInListP(alHead(stk), acc))) { return acc }; return alCons(alHead(stk), acc) }(),
		)
	} else if pairp(alHead(stk)) {
		return xaAirRtSSyms(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))), acc)
	} else {
		return xaAirRtSSyms(alTail(stk), acc)
	}
}

// Collects the symbols of the forms in stk that can carry an index-relevant value onto acc: subforms headed by
// at, at-unchecked or load-u64 yield loaded data, so neither their slice nor their index symbols count.
func xaAirRtSFlowSyms(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else if symbolp(alHead(stk)) {
		return xaAirRtSFlowSyms(
			alTail(stk),
			func() any { if ((alHead(stk) == nil) || alTruthy(xaAirRtInListP(alHead(stk), acc))) { return acc }; return alCons(alHead(stk), acc) }(),
		)
	} else if (pairp(alHead(stk)) &&
		alTruthy(xaAirRtInListP(
			alHead(alHead(stk)),
			[]any{alSym("at"), alSym("at-unchecked"), alSym("load-u64")},
		))) {
		return xaAirRtSFlowSyms(alTail(stk), acc)
	} else if pairp(alHead(stk)) {
		return xaAirRtSFlowSyms(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))), acc)
	} else {
		return xaAirRtSFlowSyms(alTail(stk), acc)
	}
}

// Collects the symbols a value can be a linear alias of: locals and slices of (len s) reached through +, -
// and the arms of an if-expression (other operators and loads cannot alias an index for the prover).
func xaAirRtSValueSyms(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		if symbolp(x) {
			return xaAirRtSValueSyms(
				alTail(stk),
				func() any { if ((x == nil) || alTruthy(xaAirRtInListP(x, acc))) { return acc }; return alCons(x, acc) }(),
			)
		} else if (alTruthy(xaAirRtSFormP(x, 2)) && alEq(alHead(x), alSym("len"))) {
			return xaAirRtSValueSyms(alCons(nth(1, x), alTail(stk)), acc)
		} else if (alTruthy(xaAirRtSFormP(x, 3)) && (alEq(alHead(x), alSym("+")) || alEq(alHead(x), alSym("-")))) {
			return xaAirRtSValueSyms(alCons(nth(1, x), alCons(nth(2, x), alTail(stk))), acc)
		} else if (alTruthy(xaAirRtSFormP(x, 4)) && alEq(alHead(x), alSym("if"))) {
			return xaAirRtSValueSyms(alCons(nth(2, x), alCons(nth(3, x), alTail(stk))), acc)
		} else {
			return xaAirRtSValueSyms(alTail(stk), acc)
		}
	}
}

// Adds the symbols of xs missing from rel; returns (changed . rel).
func xaAirRtSRelAdd(xs any, rel any, changed any) any {
	if (xs == nil) {
		return alCons(changed, rel)
	} else if alTruthy(xaAirRtInListP(alHead(xs), rel)) {
		return xaAirRtSRelAdd(alTail(xs), rel, changed)
	} else {
		return xaAirRtSRelAdd(alTail(xs), alCons(alHead(xs), rel), true)
	}
}

// Returns true if any symbol of xs is in rel.
func xaAirRtSRelAnyP(xs any, rel any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaAirRtInListP(alHead(xs), rel)) {
		return true
	} else {
		return xaAirRtSRelAnyP(alTail(xs), rel)
	}
}

// Relevance flows both ways across one assignment or binding of name x to e: a relevant x makes the symbols
// e may alias relevant, and a relevant one of them makes x relevant (x may alias it). Returns (changed . rel).
func xaAirRtSRelFlow(x any, e any, rel any, changed any) any {
	xs := xaAirRtSValueSyms([]any{e}, nil)
	if alTruthy(xaAirRtInListP(x, rel)) {
		return xaAirRtSRelAdd(xs, rel, changed)
	} else if alTruthy(xaAirRtSRelAnyP(xs, rel)) {
		return xaAirRtSRelAdd([]any{x}, rel, changed)
	} else {
		return alCons(changed, rel)
	}
}

// Applies the relevance flow rule to every (name i64 init) binding of a let/let* list.
func xaAirRtSRelBinds(bs any, rel any, changed any) any {
	if (!pairp(bs)) {
		return alCons(changed, rel)
	} else if (alTruthy(xaAirRtSFormP(alHead(bs), 3)) && symbolp(alHead(alHead(bs)))) {
		r := xaAirRtSRelFlow(alHead(alHead(bs)), nth(2, alHead(bs)), rel, changed)
		return xaAirRtSRelBinds(alTail(bs), alTail(r), alHead(r))
	} else {
		return xaAirRtSRelBinds(alTail(bs), rel, changed)
	}
}

// One relevance pass over a worklist of source forms: index operands of at/load-u64/put! are relevant; relevance
// flows both ways across assignments and bindings and to every symbol of a comparison that mentions a relevant
// one. Returns (changed . rel).
func xaAirRtSRelPass(stk any, rel any, changed any) any {
	if (stk == nil) {
		return alCons(changed, rel)
	} else {
		f := alHead(stk)
		if (!(pairp(f) && alTruthy(xaAirProperListP(f)))) {
			return xaAirRtSRelPass(alTail(stk), rel, changed)
		} else {
			op := alHead(f)
			n := xaListLen(f)
			r := func() any {
				if ((alEq(op, alSym("at")) || alEq(op, alSym("load-u64")) || alEq(op, alSym("put!"))) && (n >= 3)) {
					return xaAirRtSRelAdd(xaAirRtSSyms([]any{nth(2, f)}, nil), rel, changed)
				} else if (alEq(op, alSym("set!")) && (n == 3) && symbolp(nth(1, f))) {
					return xaAirRtSRelFlow(nth(1, f), nth(2, f), rel, changed)
				} else if ((alEq(op, alSym("let")) || alEq(op, alSym("let*"))) && (n >= 2)) {
					return xaAirRtSRelBinds(nth(1, f), rel, changed)
				} else if ((n == 3) &&
					alTruthy(xaAirRtInListP(
						op,
						[]any{
							alSym("<"),
							alSym("<="),
							alSym(">"),
							alSym(">="),
							alSym("="),
							alSym("!="),
							alSym("u<"),
							alSym("u<="),
							alSym("u>"),
							alSym("u>="),
						},
					))) {
					xs := xaAirRtSFlowSyms(alTail(f), nil)
					if alTruthy(xaAirRtSRelAnyP(xs, rel)) {
						return xaAirRtSRelAdd(xs, rel, changed)
					} else {
						return alCons(changed, rel)
					}
				} else {
					return alCons(changed, rel)
				}
			}()
			return xaAirRtSRelPass(
				xaAppendFast(func() any { if pairp(op) { return f }; return alTail(f) }(), alTail(stk)),
				alTail(r),
				alHead(r),
			)
		}
	}
}

// Repeats relevance passes over the body until no symbol is added.
func xaAirRtSRelFix(body any, rel any) any {
	r := xaAirRtSRelPass(body, rel, nil)
	if alTruthy(alHead(r)) {
		return xaAirRtSRelFix(body, alTail(r))
	} else {
		return alTail(r)
	}
}

// Map of locals that can matter to a bounds proof (by name, flow-insensitively), seeded with the slice
// parameter names so locals tied to a length count; facts about other locals are never recorded, which keeps
// the fact graph small and only ever loses precision.
func xaAirRtSRelevant(body any, seeds any) any {
	return xaAirRtSRelMap(xaAirRtSRelFix(body, seeds), map[any]any{})
}

// Symbols of the slice parameters in a typed parameter list (the relevance seeds).
func xaAirRtSSliceSyms(ps any, acc any) any {
	if (!pairp(ps)) {
		return acc
	} else if (alTruthy(xaAirRtSFormP(alHead(ps), 2)) &&
		pairp(nth(1, alHead(ps))) &&
		symbolp(alHead(alHead(ps)))) {
		return xaAirRtSSliceSyms(alTail(ps), alCons(alHead(alHead(ps)), acc))
	} else {
		return xaAirRtSSliceSyms(alTail(ps), acc)
	}
}

// Converts a symbol list into a name-string set.
func xaAirRtSRelMap(syms any, m any) any {
	if (syms == nil) {
		return m
	} else {
		return xaAirRtSRelMap(alTail(syms), xaSbPut(symbolToString(alHead(syms)), true, m))
	}
}

// Returns true if fact atom a may carry facts: zero, slice lengths, and relevant locals (all, if no set is known).
func xaAirRtSRelP(a any, env any) any {
	rel := xaSbGetVal("xa-s-rel", env)
	return alOr(
		(rel == nil),
		func() any {
			return alOr(
				alEqual(a, xaAirRtSZero()),
				func() any {
					return alOr(
						((alLen(a) >= 9) && alEqual(alSub(a, 0, 9), "xa-s-len-")),
						func() any {
							return xaSbHasP(a, rel)
						},
					)
				},
			)
		},
	)
}

// Returns k when x is an integer literal usable as a bounds-fact constant (|k| < 2^31), else nil.
func xaAirRtSSmallLit(x any) any {
	if (numberp(x) && (!f64p(x)) && alTruthy(xaAirRtSSmallP(x))) {
		return x
	} else {
		return nil
	}
}

// Resolves the innermost term of a constant chain: an i64 local, a slice length (len s), or a literal.
func xaAirRtSLinAtom(x any, env any) any {
	if (!(xaAirRtSSmallLit(x) == nil)) {
		return alCons(xaAirRtSZero(), x)
	} else if symbolp(x) {
		e := func() any { if (x == nil) { return nil }; return xaSbGet(symbolToString(x), env) }()
		if ((!(e == nil)) && alEq(alTail(e), alSym("i64"))) {
			return alCons(symbolToString(x), 0)
		} else {
			return nil
		}
	} else if (alTruthy(xaAirRtSFormP(x, 2)) && alEq(alHead(x), alSym("len")) && symbolp(nth(1, x))) {
		e := func() any { if (nth(1, x) == nil) { return nil }; return xaSbGet(symbolToString(nth(1, x)), env) }()
		if ((!(e == nil)) && pairp(alTail(e))) {
			return alCons(symbolToString(nth(1, alTail(e))), 0)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Peels `(+ e k)`, `(+ k e)` and `(- e k)` layers off x, pushing each constant (outermost last) onto ks.
// Returns (innermost-term . constants innermost-first).
func xaAirRtSLinPeel(x any, ks any) any {
	if (alTruthy(xaAirRtSFormP(x, 3)) && (alEq(alHead(x), alSym("+")) || alEq(alHead(x), alSym("-")))) {
		kr := xaAirRtSSmallLit(nth(2, x))
		kl := func() any { if alEq(alHead(x), alSym("+")) { return xaAirRtSSmallLit(nth(1, x)) }; return nil }()
		if (!(kr == nil)) {
			return xaAirRtSLinPeel(
				nth(1, x),
				alCons(func() any { if alEq(alHead(x), alSym("+")) { return kr }; return (0 - kr) }(), ks),
			)
		} else if (!(kl == nil)) {
			return xaAirRtSLinPeel(nth(2, x), alCons(kl, ks))
		} else {
			return alCons(x, ks)
		}
	} else {
		return alCons(x, ks)
	}
}

// Adds the peeled constants innermost-first, requiring each partial sum atom + k to stay in i64 range.
func xaAirRtSLinSum(fs any, p any, k any, ks any) any {
	if (ks == nil) {
		return alCons(p, k)
	} else {
		k1 := (k + alHead(ks))
		if (alTruthy(xaAirRtSSmallP(k1)) && alTruthy(xaAirRtSRoomP(fs, p, k1))) {
			return xaAirRtSLinSum(fs, p, k1, alTail(ks))
		} else {
			return nil
		}
	}
}

// Returns (atom . k) when expression x equals atom + k without wrapping, or nil when x is not such a linear term.
func xaAirRtSLin(x any, env any, fs any) any {
	pk := xaAirRtSLinPeel(x, nil)
	base := xaAirRtSLinAtom(alHead(pk), env)
	if (base == nil) {
		return nil
	} else {
		return xaAirRtSLinSum(fs, alHead(base), alTail(base), alTail(pk))
	}
}

// Records lin(a) - lin(b) <= c when both sides are linear terms.
func xaAirRtSFactLin(fs any, la any, lb any, c any) any {
	if ((la == nil) || (lb == nil)) {
		return fs
	} else {
		return xaAirRtSFactAdd(fs, alHead(la), alHead(lb), ((c - alTail(la)) + alTail(lb)))
	}
}

// Linear term of x when its atom may carry facts (see xa-air-rt-s-rel-p), else nil.
func xaAirRtSRelLin(x any, env any, fs any) any {
	l := xaAirRtSLin(x, env, fs)
	if ((!(l == nil)) && alTruthy(xaAirRtSRelP(alHead(l), env))) {
		return l
	} else {
		return nil
	}
}

// Returns true if linear term l is provably >= 0.
func xaAirRtSNonnegP(fs any, l any) any {
	return alAnd(
		(!(l == nil)),
		func() any {
			return xaAirRtSProve(fs, xaAirRtSZero(), alHead(l), alTail(l))
		},
	)
}

// Adds the facts implied by comparison `(op a b)` evaluating to pol.
func xaAirRtSCmpFacts(op any, a any, b any, pol any, env any, fs any) any {
	if alEq(op, alSym(">")) {
		return xaAirRtSCmpFactsLin(alSym("<"), b, a, pol, env, fs)
	} else if alEq(op, alSym(">=")) {
		return xaAirRtSCmpFactsLin(alSym("<="), b, a, pol, env, fs)
	} else if alEq(op, alSym("u>")) {
		return xaAirRtSCmpFactsLin(alSym("u<"), b, a, pol, env, fs)
	} else if alEq(op, alSym("u>=")) {
		return xaAirRtSCmpFactsLin(alSym("u<="), b, a, pol, env, fs)
	} else {
		return xaAirRtSCmpFactsLin(op, a, b, pol, env, fs)
	}
}

// Adds the facts of a normalized comparison (op is <, <=, =, !=, u< or u<=) evaluating to pol.
func xaAirRtSCmpFactsLin(op any, a any, b any, pol any, env any, fs any) any {
	la := xaAirRtSRelLin(a, env, fs)
	lb := xaAirRtSRelLin(b, env, fs)
	z := alCons(xaAirRtSZero(), 0)
	if alEq(op, alSym("<")) {
		if alTruthy(pol) {
			return xaAirRtSFactLin(fs, la, lb, -1)
		} else {
			return xaAirRtSFactLin(fs, lb, la, 0)
		}
	} else if alEq(op, alSym("<=")) {
		if alTruthy(pol) {
			return xaAirRtSFactLin(fs, la, lb, 0)
		} else {
			return xaAirRtSFactLin(fs, lb, la, -1)
		}
	} else if ((alEq(op, alSym("=")) && alTruthy(pol)) || (alEq(op, alSym("!=")) && (!alTruthy(pol)))) {
		return xaAirRtSFactLin(xaAirRtSFactLin(fs, la, lb, 0), lb, la, 0)
	} else if (alEq(op, alSym("u<")) || alEq(op, alSym("u<="))) {
		strict := func() any { if alEq(op, alSym("u<")) { return -1 }; return 0 }()
		if (alTruthy(pol) && alTruthy(xaAirRtSNonnegP(fs, lb))) {
			return xaAirRtSFactLin(xaAirRtSFactLin(fs, z, la, 0), la, lb, strict)
		} else if ((!alTruthy(pol)) && alTruthy(xaAirRtSNonnegP(fs, la)) && alTruthy(xaAirRtSNonnegP(fs, lb))) {
			return xaAirRtSFactLin(fs, lb, la, (-1 - strict))
		} else {
			return fs
		}
	} else {
		return fs
	}
}

// Adds the facts implied by bool condition c evaluating to pol (and/or/not follow short-circuit order).
func xaAirRtSCondFacts(c any, pol any, env any, fs any) any {
	if (!(pairp(c) && alTruthy(xaAirProperListP(c)))) {
		return fs
	} else {
		op := alHead(c)
		n := xaListLen(c)
		if (alEq(op, alSym("not")) && (n == 2)) {
			return xaAirRtSCondFacts(nth(1, c), (!alTruthy(pol)), env, fs)
		} else if alEq(op, alSym("and")) {
			if alTruthy(pol) {
				return xaAirRtSConjFacts(alTail(c), true, env, fs)
			} else {
				return fs
			}
		} else if alEq(op, alSym("or")) {
			if alTruthy(pol) {
				return fs
			} else {
				return xaAirRtSConjFacts(alTail(c), nil, env, fs)
			}
		} else if ((n == 3) &&
			alTruthy(xaAirRtInListP(
				op,
				[]any{
					alSym("<"),
					alSym("<="),
					alSym(">"),
					alSym(">="),
					alSym("="),
					alSym("!="),
					alSym("u<"),
					alSym("u<="),
					alSym("u>"),
					alSym("u>="),
				},
			))) {
			return xaAirRtSCmpFacts(op, nth(1, c), nth(2, c), pol, env, fs)
		} else {
			return fs
		}
	}
}

// Adds the facts of every operand of an and (pol true) or or (pol false) in evaluation order.
func xaAirRtSConjFacts(cs any, pol any, env any, fs any) any {
	if (cs == nil) {
		return fs
	} else {
		return xaAirRtSConjFacts(alTail(cs), pol, env, xaAirRtSCondFacts(alHead(cs), pol, env, fs))
	}
}

// Facts after local x takes the value of an if-expression: the join of both arms under their conditions.
func xaAirRtSAssignIf(fs any, x any, e any, env any) any {
	return xaAirRtSJoin(
		xaAirRtSAssign(xaAirRtSCondFacts(nth(1, e), true, env, fs), x, nth(2, e), env),
		xaAirRtSAssign(xaAirRtSCondFacts(nth(1, e), nil, env, fs), x, nth(3, e), env),
	)
}

// Facts after local x takes the value of source expression e (if-expressions join both arms);
// a local that cannot matter to a bounds proof just loses its facts.
func xaAirRtSAssign(fs any, x any, e any, env any) any {
	if (!(alTruthy(xaAirRtSRelP(x, env)))) {
		return xaAirRtSElim(fs, x)
	} else if (alTruthy(xaAirRtSFormP(e, 4)) && alEq(alHead(e), alSym("if"))) {
		return xaAirRtSAssignIf(fs, x, e, env)
	} else {
		return xaAirRtSAssignLin(fs, x, xaAirRtSRelLin(e, env, fs))
	}
}

// Facts after local x takes the value lin l = (atom . k) (or an unknown value when l is nil).
func xaAirRtSAssignLin(fs any, x any, l any) any {
	if (l == nil) {
		return xaAirRtSElim(fs, x)
	} else if alEqual(alHead(l), x) {
		return xaAirRtSShift(fs, x, alTail(l), nil)
	} else {
		fs1 := xaAirRtSElim(fs, x)
		return xaAirRtSFactAdd(xaAirRtSFactAdd(fs1, x, alHead(l), alTail(l)), alHead(l), x, (0 - alTail(l)))
	}
}

// Chooses which index checks a w-byte access at source index idx must keep: both, neg, end, or none.
func xaAirRtSCheckMode(idx any, sl any, w any, env any, fs any) any {
	l := xaAirRtSLin(idx, env, fs)
	lo := xaAirRtSNonnegP(fs, l)
	hi := alAnd(
		(!(l == nil)),
		func() any {
			return xaAirRtSProve(fs, alHead(l), symbolToString(nth(1, sl)), (0 - (alTail(l) + w)))
		},
	)
	if (alTruthy(lo) && alTruthy(hi)) {
		return alSym("none")
	} else if alTruthy(lo) {
		return alSym("end")
	} else if alTruthy(hi) {
		return alSym("neg")
	} else {
		return alSym("both")
	}
}

// Keeps the facts of cands that still follow from fs.
func xaAirRtSProvable(fs any, cands any, acc any) any {
	if (cands == nil) {
		return reverse(acc)
	} else {
		c := alHead(cands)
		return xaAirRtSProvable(
			fs,
			alTail(cands),
			func() any { if alTruthy(xaAirRtSProve(fs, nth(0, c), nth(1, c), nth(2, c))) { return alCons(c, acc) }; return acc }(),
		)
	}
}

// Adds candidate invariants relating assigned local x to every atom y the loop leaves unchanged.
func xaAirRtSCandsYs(ys any, x any, dfw any, dbw any, assigned any, acc any) any {
	if (ys == nil) {
		return acc
	} else {
		y := alHead(ys)
		ef := func() any { if ((dfw == nil) || alTruthy(xaAirRtInListP(y, assigned))) { return nil }; return xaSbGetVal(y, dfw) }()
		eb := func() any { if ((dbw == nil) || alTruthy(xaAirRtInListP(y, assigned))) { return nil }; return xaSbGetVal(y, dbw) }()
		acc1 := func() any { if (ef == nil) { return acc }; return xaAirRtSFactAdd(acc, y, x, ef) }()
		return xaAirRtSCandsYs(
			alTail(ys),
			x,
			dfw,
			dbw,
			assigned,
			func() any { if (eb == nil) { return acc1 }; return xaAirRtSFactAdd(acc1, x, y, eb) }(),
		)
	}
}

// Candidate loop invariants: every bound between an assigned local and an atom the loop leaves unchanged.
func xaAirRtSLoopCands(xs any, fs any, assigned any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		x := alHead(xs)
		return xaAirRtSLoopCands(
			alTail(xs),
			fs,
			assigned,
			xaAirRtSCandsYs(
				xaAirRtSAtoms(fs, nil),
				x,
				xaAirRtSDists(fs, x),
				xaAirRtSDists(xaAirRtSRev(fs, nil), x),
				assigned,
				acc,
			),
		)
	}
}

// Drops facts about names from the break-point fact sets recorded since old (they leave a let scope).
func xaAirRtSBrkElim(brk any, old any, names any, acc any) any {
	if (alEq(brk, old) || (!pairp(brk))) {
		return xaRevPrepend(acc, brk)
	} else {
		return xaAirRtSBrkElim(alTail(brk), old, names, alCons(xaAirRtSElimAll(alHead(brk), names), acc))
	}
}

// Typechecks and expands a typed Alien-S expression, enforcing that its inferred type equals want.
func xaAirRtSExpr(x any, want any, env any, fs any) any {
	typed := xaAirRtSExprType(x, env, fs)
	actual := alHead(typed)
	if alEq(actual, want) {
		return alTail(typed)
	} else {
		panic(alCat("Alien-S: expected ", symbolToString(want), ", got ", symbolToString(actual)))
	}
}

// Expands and/or operands in order, each under the facts its evaluation implies (and: earlier true, or: earlier false).
func xaAirRtSBoolArgs(xs any, pol any, env any, fs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		e := xaAirRtSExpr(alHead(xs), alSym("bool"), env, fs)
		return xaAirRtSBoolArgs(
			alTail(xs),
			pol,
			env,
			xaAirRtSCondFacts(alHead(xs), pol, env, fs),
			alCons(e, acc),
		)
	}
}

// Infers type ('i64 or 'bool) and expands a whitelisted typed Alien-S expression into routine-DSL form.
func xaAirRtSExprType(x any, env any, fs any) any {
	if (numberp(x) && (!f64p(x))) {
		if ((x < -9223372036854775808) || (x > 9223372036854775807)) {
			panic("Alien-S: i64 literal out of range")
		} else {
			return alCons(alSym("i64"), x)
		}
	} else if symbolp(x) {
		if alEq(xaAirRtSBinding(x, env), alSym("i64")) {
			return alCons(alSym("i64"), x)
		} else {
			panic("Alien-S: a slice isn't a scalar; use len or at")
		}
	} else if (pairp(x) && alTruthy(xaAirProperListP(x))) {
		op := alHead(x)
		if (alEq(op, alSym("len")) && alTruthy(xaAirRtSFormP(x, 2))) {
			return alCons(alSym("i64"), nth(1, xaAirRtSSlice(nth(1, x), env)))
		} else if (alEq(op, alSym("at")) && alTruthy(xaAirRtSFormP(x, 3))) {
			sl := xaAirRtSSlice(nth(1, x), env)
			idx := xaAirRtSExpr(nth(2, x), alSym("i64"), env, fs)
			mode := xaAirRtSCheckMode(nth(2, x), sl, 1, env, fs)
			return alCons(alSym("i64"), func() any { if alEq(mode, alSym("none")) { return []any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alHead(sl), idx}} }; return []any{alSym("xa-s-byte-at"), mode, alHead(sl), nth(1, sl), idx} }())
		} else if (alEq(op, alSym("at-unchecked")) && alTruthy(xaAirRtSFormP(x, 3))) {
			sl := xaAirRtSSlice(nth(1, x), env)
			idx := xaAirRtSExpr(nth(2, x), alSym("i64"), env, fs)
			return alCons(alSym("i64"), []any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alHead(sl), idx}})
		} else if (alEq(op, alSym("load-u64")) && alTruthy(xaAirRtSFormP(x, 3))) {
			sl := xaAirRtSSlice(nth(1, x), env)
			idx := xaAirRtSExpr(nth(2, x), alSym("i64"), env, fs)
			mode := xaAirRtSCheckMode(nth(2, x), sl, 8, env, fs)
			return alCons(alSym("i64"), func() any { if alEq(mode, alSym("none")) { return []any{alSym("load"), alSym("i64"), alHead(sl), idx} }; return []any{alSym("xa-s-load-u64"), mode, alHead(sl), nth(1, sl), idx} }())
		} else if (alEq(op, alSym("ctz")) && alTruthy(xaAirRtSFormP(x, 2))) {
			return alCons(alSym("i64"), []any{alSym("ctz"), xaAirRtSExpr(nth(1, x), alSym("i64"), env, fs)})
		} else if (alEq(op, alSym("if")) && alTruthy(xaAirRtSFormP(x, 4))) {
			c := xaAirRtSExpr(nth(1, x), alSym("bool"), env, fs)
			a := xaAirRtSExpr(nth(2, x), alSym("i64"), env, xaAirRtSCondFacts(nth(1, x), true, env, fs))
			b := xaAirRtSExpr(nth(3, x), alSym("i64"), env, xaAirRtSCondFacts(nth(1, x), nil, env, fs))
			return alCons(alSym("i64"), []any{alSym("if"), c, a, b})
		} else if ((alEq(op, alSym("and")) || alEq(op, alSym("or"))) && (xaListLen(x) >= 2)) {
			return alCons(alSym("bool"), alCons(op, xaAirRtSBoolArgs(alTail(x), alEq(op, alSym("and")), env, fs, nil)))
		} else if (alEq(op, alSym("not")) && alTruthy(xaAirRtSFormP(x, 2))) {
			return alCons(alSym("bool"), []any{alSym("not"), xaAirRtSExpr(nth(1, x), alSym("bool"), env, fs)})
		} else if (alTruthy(xaAirRtSFormP(x, 3)) && alTruthy(xaAirRtSBinopP(op))) {
			math := xaAirRtInListP(
				op,
				[]any{alSym("+"), alSym("-"), alSym("*"), alSym("bit-and"), alSym("bit-or"), alSym("bit-xor")},
			)
			a := xaAirRtSExpr(nth(1, x), alSym("i64"), env, fs)
			b := xaAirRtSExpr(nth(2, x), alSym("i64"), env, fs)
			return alCons(func() any { if alTruthy(math) { return alSym("i64") }; return alSym("bool") }(), []any{xaAirRtSBinopTarget(op), a, b})
		} else if (alTruthy(xaAirRtSFormP(x, 3)) && alTruthy(xaAirRtSShiftP(op))) {
			a := xaAirRtSExpr(nth(1, x), alSym("i64"), env, fs)
			b := xaAirRtSExpr(nth(2, x), alSym("i64"), env, fs)
			return alCons(alSym("i64"), []any{op, a, xaAirRtSShiftCnt(b)})
		} else {
			panic("Alien-S: unsupported expression or wrong operand count")
		}
	} else {
		panic("Alien-S: expected an i64 expression")
	}
}

// Returns true if op is a whitelisted binary arithmetic, bitwise, or signed/unsigned comparison operator.
func xaAirRtSBinopP(op any) any {
	return xaAirRtInListP(
		op,
		[]any{
			alSym("+"),
			alSym("-"),
			alSym("*"),
			alSym("bit-and"),
			alSym("bit-or"),
			alSym("bit-xor"),
			alSym("="),
			alSym("!="),
			alSym("<"),
			alSym("<="),
			alSym(">"),
			alSym(">="),
			alSym("u<"),
			alSym("u<="),
			alSym("u>"),
			alSym("u>="),
		},
	)
}

// Map a typed Alien-S binary operator symbol to the underlying routine-DSL operator.
func xaAirRtSBinopTarget(op any) any {
	if alEq(op, alSym("bit-and")) {
		return alSym("and")
	} else if alEq(op, alSym("bit-or")) {
		return alSym("or")
	} else if alEq(op, alSym("bit-xor")) {
		return alSym("xor")
	} else if alEq(op, alSym("=")) {
		return alSym("==")
	} else {
		return op
	}
}

// Return true if op is one of the 64-bit i64 shift operators (shl, shr, sar).
func xaAirRtSShiftP(op any) any {
	return xaAirRtInListP(op, []any{alSym("shl"), alSym("shr"), alSym("sar")})
}

// Mask an i64 shift count modulo 64 (0..63), folding integer literals at expansion time.
func xaAirRtSShiftCnt(b any) any {
	if numberp(b) {
		return alMod((alMod(b, 64) + 64), 64)
	} else {
		return []any{alSym("and"), b, 63}
	}
}

// Expands sequential let* scalar bindings left-to-right, returning (bindings env facts names).
func xaAirRtSBindings(bs any, env any, fs any, acc any, names any) any {
	if (bs == nil) {
		return []any{reverse(acc), env, fs, names}
	} else {
		b := alHead(bs)
		valid := func() any { if (alTruthy(xaAirRtSFormP(b, 3)) && alEq(nth(1, b), alSym("i64"))) { return true }; return func() any { panic("Alien-S: expected (name i64 initializer)") }() }()
		nm := xaAirRtSName(alHead(b))
		init := xaAirRtSExpr(nth(2, b), alSym("i64"), env, fs)
		return xaAirRtSBindings(
			alTail(bs),
			xaSbPut(nm, alSym("i64"), env),
			xaAirRtSAssign(fs, nm, nth(2, b), env),
			alCons([]any{alHead(b), alSym("i64"), init}, acc),
			alCons(nm, names),
		)
	}
}

// Expand parallel let bindings in outer-env, rejecting duplicate names in the same binding list.
// Initializers expand under the entry facts fs0 (they read the outer scope); fs accumulates the bindings.
// Returns (bindings body-env facts names); an initializer naming an earlier sibling records no facts.
func xaAirRtSLetBindings(bs any, outerEnv any, bodyEnv any, fs0 any, fs any, seen any, acc any, syms any) any {
	if (bs == nil) {
		return []any{reverse(acc), bodyEnv, fs, xaAirRtSSymNames(syms, nil)}
	} else {
		b := alHead(bs)
		valid := func() any { if (alTruthy(xaAirRtSFormP(b, 3)) && alEq(nth(1, b), alSym("i64"))) { return true }; return func() any { panic("Alien-S: expected (name i64 initializer)") }() }()
		nm := xaAirRtSName(alHead(b))
		dup := func() any { if (xaSbGet(nm, seen) == nil) { return true }; return func() any { panic(alCat("Alien-S: duplicate let binding ", nm)) }() }()
		init := xaAirRtSExpr(nth(2, b), alSym("i64"), outerEnv, fs0)
		fs1 := func() any { if alTruthy(xaAirRtSMentionsP([]any{nth(2, b)}, syms)) { return xaAirRtSElim(fs, nm) }; return xaAirRtSAssign(fs, nm, nth(2, b), outerEnv) }()
		return xaAirRtSLetBindings(
			alTail(bs),
			outerEnv,
			xaSbPut(nm, alSym("i64"), bodyEnv),
			fs0,
			fs1,
			xaSbPut(nm, true, seen),
			alCons([]any{alHead(b), alSym("i64"), init}, acc),
			alCons(alHead(b), syms),
		)
	}
}

// Converts bound symbols to their name strings.
func xaAirRtSSymNames(syms any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xaAirRtSSymNames(alTail(syms), alCons(symbolToString(alHead(syms)), acc))
	}
}

// Expands statements in order, threading facts; returns (stmts facts exits brk).
// After a statement that never falls through, the rest is unreachable and keeps the earlier facts.
func xaAirRtSStmts(xs any, env any, fs any, brk any, acc any, exits any) any {
	if (xs == nil) {
		return []any{reverse(acc), fs, exits, brk}
	} else {
		r := xaAirRtSStmt(alHead(xs), env, fs, brk)
		return xaAirRtSStmts(
			alTail(xs),
			env,
			func() any { if alTruthy(nth(2, r)) { return fs }; return nth(1, r) }(),
			nth(3, r),
			alCons(nth(0, r), acc),
			alOr(exits, func() any { return nth(2, r) }),
		)
	}
}

// Expands a let/let* body and leaves its scope: facts about the bound names are forgotten (also at breaks inside).
func xaAirRtSScope(head any, b any, body any, brk any) any {
	r := xaAirRtSStmts(body, nth(1, b), nth(2, b), brk, nil, nil)
	names := nth(3, b)
	return []any{
		alCons(head, alCons(nth(0, b), nth(0, r))),
		xaAirRtSElimAll(nth(1, r), names),
		nth(2, r),
		xaAirRtSBrkElim(nth(3, r), brk, names, nil),
	}
}

// Expands one if arm as a single statement, returning (stmt facts exits brk) like xa-air-rt-s-stmt.
func xaAirRtSArm(x any, env any, fs any, brk any) any {
	r := xaAirRtSStmts([]any{x}, env, fs, brk, nil, nil)
	return []any{alHead(nth(0, r)), nth(1, r), nth(2, r), nth(3, r)}
}

// Expands a while loop: candidate invariants that fail at the end of the body are dropped and the body re-expanded.
func xaAirRtSWhileFix(x any, env any, base any, cands any, brk any) any {
	head := xaAirRtSFactAddAll(base, cands)
	c := xaAirRtSExpr(nth(1, x), alSym("bool"), env, head)
	r := xaAirRtSStmts(
		alTail(alTail(x)),
		env,
		xaAirRtSCondFacts(nth(1, x), true, env, head),
		nil,
		nil,
		nil,
	)
	kept := func() any { if alTruthy(nth(2, r)) { return cands }; return xaAirRtSProvable(nth(1, r), cands, nil) }()
	if (xaListLen(kept) < xaListLen(cands)) {
		return xaAirRtSWhileFix(x, env, base, kept, brk)
	} else {
		return []any{
			alCons(alSym("while"), alCons(c, nth(0, r))),
			xaAirRtSJoinAll(nth(3, r), xaAirRtSCondFacts(nth(1, x), nil, env, head)),
			nil,
			brk,
		}
	}
}

// Typechecks and expands one statement; returns (stmt facts exits brk), where brk lists break-point facts
// of the innermost while (or is 'none outside loops) and exits is true when control never falls through.
func xaAirRtSStmt(x any, env any, fs any, brk any) any {
	if (!(pairp(x) && alTruthy(xaAirProperListP(x)))) {
		panic("Alien-S: expected a statement")
	} else {
		op := alHead(x)
		n := xaListLen(x)
		if (alEq(op, alSym("return")) && (n == 2)) {
			return []any{[]any{alSym("ret"), xaAirRtSExpr(nth(1, x), alSym("i64"), env, fs)}, fs, true, brk}
		} else if (alEq(op, alSym("set!")) && (n == 3)) {
			v := nth(1, x)
			if alEq(xaAirRtSBinding(v, env), alSym("i64")) {
				return []any{
					[]any{alSym("set!"), v, xaAirRtSExpr(nth(2, x), alSym("i64"), env, fs)},
					xaAirRtSAssign(fs, symbolToString(v), nth(2, x), env),
					nil,
					brk,
				}
			} else {
				panic("Alien-S: slice parameters cannot be assigned")
			}
		} else if (alEq(op, alSym("put!")) && (n == 4)) {
			sl := xaAirRtSMutSlice(nth(1, x), env)
			idx := xaAirRtSExpr(nth(2, x), alSym("i64"), env, fs)
			val := xaAirRtSExpr(nth(3, x), alSym("i64"), env, fs)
			mode := xaAirRtSCheckMode(nth(2, x), sl, 1, env, fs)
			return []any{[]any{alSym("xa-s-byte-put"), mode, alHead(sl), nth(1, sl), idx, val}, fs, nil, brk}
		} else if (alEq(op, alSym("break")) && (n == 1)) {
			if alEq(brk, alSym("none")) {
				panic("Alien-S: break outside while")
			} else {
				return []any{[]any{alSym("break")}, fs, true, alCons(fs, brk)}
			}
		} else if (alEq(op, alSym("let")) && (n >= 3) && alTruthy(xaAirProperListP(nth(1, x)))) {
			return xaAirRtSScope(
				alSym("let"),
				xaAirRtSLetBindings(nth(1, x), env, env, fs, fs, map[any]any{}, nil, nil),
				alTail(alTail(x)),
				brk,
			)
		} else if (alEq(op, alSym("let*")) && (n >= 3) && alTruthy(xaAirProperListP(nth(1, x)))) {
			return xaAirRtSScope(
				alSym("let*"),
				xaAirRtSBindings(nth(1, x), env, fs, nil, nil),
				alTail(alTail(x)),
				brk,
			)
		} else if (alEq(op, alSym("if")) && ((n == 3) || (n == 4))) {
			c := xaAirRtSExpr(nth(1, x), alSym("bool"), env, fs)
			rt := xaAirRtSArm(nth(2, x), env, xaAirRtSCondFacts(nth(1, x), true, env, fs), brk)
			fe := xaAirRtSCondFacts(nth(1, x), nil, env, fs)
			re := func() any { if (n == 4) { return xaAirRtSArm(nth(3, x), env, fe, nth(3, rt)) }; return []any{nil, fe, nil, nth(3, rt)} }()
			ext := nth(2, rt)
			exe := nth(2, re)
			return []any{
				func() any { if (n == 4) { return []any{alSym("if"), c, nth(0, rt), nth(0, re)} }; return []any{alSym("if"), c, nth(0, rt)} }(),
				func() any {
					if (alTruthy(ext) && alTruthy(exe)) {
						return fs
					} else if alTruthy(ext) {
						return nth(1, re)
					} else if alTruthy(exe) {
						return nth(1, rt)
					} else {
						return xaAirRtSJoin(nth(1, rt), nth(1, re))
					}
				}(),
				alAnd(ext, func() any { return exe }),
				nth(3, re),
			}
		} else if (alEq(op, alSym("while")) && (n >= 3)) {
			assigned := xaAirRtSAssigned(alTail(alTail(x)), nil)
			return xaAirRtSWhileFix(
				x,
				env,
				xaAirRtSElimAll(fs, assigned),
				xaAirRtSLoopCands(assigned, fs, assigned, nil),
				brk,
			)
		} else if alEq(op, alSym("progn")) {
			r := xaAirRtSStmts(alTail(x), env, fs, brk, nil, nil)
			return []any{alCons(alSym("progn"), nth(0, r)), nth(1, r), nth(2, r), nth(3, r)}
		} else {
			panic("Alien-S: unsupported statement or wrong operand count")
		}
	}
}

// Expands a typed Alien-S leaf `(def name (params...) -> i64 stmts...)` into a noguard routine form.
func xaAirRtSExpand(form any) any {
	if (!(pairp(form) &&
		alTruthy(xaAirProperListP(form)) &&
		(xaListLen(form) >= 6) &&
		alEq(alHead(form), alSym("def")) &&
		alTruthy(xaAirProperListP(nth(2, form))) &&
		alEq(nth(3, form), alSym("->")) &&
		alEq(nth(4, form), alSym("i64")))) {
		panic("Alien-S: expected (def name (params...) -> i64 statements...)")
	} else {
		name := xaAirRtSName(nth(1, form))
		p := xaAirRtSParams(nth(2, form), map[any]any{}, nil, nil)
		src := alTail(alTail(alTail(alTail(alTail(form)))))
		env := xaSbPut("xa-s-rel", xaAirRtSRelevant(src, xaAirRtSSliceSyms(nth(2, form), nil)), nth(0, p))
		body := nth(0, xaAirRtSStmts(src, env, nil, alSym("none"), nil, nil))
		ptrs := nth(2, p)
		stmts := func() any { if (ptrs == nil) { return body }; return []any{alCons(alSym("let"), alCons(ptrs, body))} }()
		return append(
			[]any{
				alSym("routine"),
				name,
				nth(1, p),
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
			},
			stmts,
		)
	}
}

// Maps an Alien-S v2 integer/bitwise binary operator keyword to its AIR-L opcode.
func xaAirRtBinAluOp(hd any) any {
	if alEqual(hd, "+") {
		return "l.add"
	} else if alEqual(hd, "-") {
		return "l.sub"
	} else if alEqual(hd, "*") {
		return "l.mul"
	} else if alEqual(hd, "sdiv") {
		return "l.sdiv"
	} else if alEqual(hd, "srem") {
		return "l.srem"
	} else if alEqual(hd, "udiv") {
		return "l.udiv"
	} else if alEqual(hd, "urem") {
		return "l.urem"
	} else if alEqual(hd, "and") {
		return "l.and"
	} else if alEqual(hd, "or") {
		return "l.or"
	} else if alEqual(hd, "xor") {
		return "l.xor"
	} else if alEqual(hd, "shl") {
		return "l.shl"
	} else if alEqual(hd, "shr") {
		return "l.shr"
	} else if alEqual(hd, "sar") {
		return "l.sar"
	} else {
		return nil
	}
}

// Maps an Alien-S v2 signed or unsigned integer comparison keyword to its AIR-L opcode.
func xaAirRtCmpOp(hd any) any {
	if alEqual(hd, "==") {
		return "l.eq"
	} else if alEqual(hd, "!=") {
		return "l.ne"
	} else if alEqual(hd, "<") {
		return "l.lt"
	} else if alEqual(hd, "<=") {
		return "l.le"
	} else if alEqual(hd, ">") {
		return "l.gt"
	} else if alEqual(hd, ">=") {
		return "l.ge"
	} else if alEqual(hd, "u<") {
		return "l.ult"
	} else if alEqual(hd, "u<=") {
		return "l.ule"
	} else if alEqual(hd, "u>") {
		return "l.ugt"
	} else if alEqual(hd, "u>=") {
		return "l.uge"
	} else {
		return nil
	}
}

// Maps an Alien-S v2 f64 or f32 binary arithmetic keyword to its (AIR-L-opcode result-type) pair.
func xaAirRtFbinOp(hd any) any {
	if alEqual(hd, "fadd") {
		return []any{"l.fadd", "f64"}
	} else if alEqual(hd, "fsub") {
		return []any{"l.fsub", "f64"}
	} else if alEqual(hd, "fmul") {
		return []any{"l.fmul", "f64"}
	} else if alEqual(hd, "fdiv") {
		return []any{"l.fdiv", "f64"}
	} else if alEqual(hd, "f32-add") {
		return []any{"l.fadd", "f32"}
	} else if alEqual(hd, "f32-sub") {
		return []any{"l.fsub", "f32"}
	} else if alEqual(hd, "f32-mul") {
		return []any{"l.fmul", "f32"}
	} else if alEqual(hd, "f32-div") {
		return []any{"l.fdiv", "f32"}
	} else {
		return nil
	}
}

// Maps an Alien-S v2 floating-point comparison keyword to its AIR l.fcmp predicate symbol.
func xaAirRtFcmpOp(hd any) any {
	if alEqual(hd, "f==") {
		return "oeq"
	} else if alEqual(hd, "f!=") {
		return "une"
	} else if alEqual(hd, "f<") {
		return "olt"
	} else if alEqual(hd, "f<=") {
		return "ole"
	} else if alEqual(hd, "f>") {
		return "ogt"
	} else if alEqual(hd, "f>=") {
		return "oge"
	} else if alEqual(hd, "f-ord") {
		return "ord"
	} else {
		return nil
	}
}

// Resolves an ISA string, canonical target triple, or target descriptor to its ordered (impl ...) fallback chain.
// Legacy ISA strings ("x86-64", "aarch64") prepend "static" so zero-libc --out-elf builds emit zero external C calls.
func xaAirRtTargetChain(target any) any {
	if (pairp(target) && (xaListLen(target) >= 8)) {
		return xaTgtImplChain(target)
	} else if alEqual(target, "x86-64") {
		return []any{"static", "x86-64-linux", "linux-glibc", "linux", "linux-kernel", "x86-64", "portable"}
	} else if alEqual(target, "aarch64") {
		return []any{"static", "aarch64-linux", "linux-glibc", "linux", "linux-kernel", "aarch64", "portable"}
	} else if stringp(target) {
		td := xaTgtLookup(target)
		if (!(td == nil)) {
			return xaTgtImplChain(td)
		} else {
			return []any{target, "portable"}
		}
	} else {
		return []any{"portable"}
	}
}

// Reports whether a target string or descriptor belongs to the Apple (Darwin/iOS) target family.
func xaAirRtTargetAppleP(target any) any {
	return (!(xaAirRtInListP("apple", xaAirRtTargetChain(target)) == nil))
}

// Reports whether a target string or descriptor belongs to the Windows target family.
func xaAirRtTargetWindowsP(target any) any {
	return (!(xaAirRtInListP("windows", xaAirRtTargetChain(target)) == nil))
}

// Reports whether a target lowers Linux (sys ...) forms through PAL bridge routines (Apple or Windows).
func xaAirRtTargetPalSysP(target any) any {
	return alOr(xaAirRtTargetAppleP(target), func() any { return xaAirRtTargetWindowsP(target) })
}

// Maps a Linux syscall name to its PAL compatibility bridge routine when lowering for Apple or Windows.
func xaAirRtSysPalName(sname any) any {
	if alEqual(sname, "mmap") {
		return "rt_pal_sys_mmap"
	} else if alEqual(sname, "munmap") {
		return "rt_pal_munmap"
	} else if alEqual(sname, "mprotect") {
		return "rt_pal_mprotect"
	} else if alEqual(sname, "madvise") {
		return "rt_pal_madvise"
	} else if alEqual(sname, "close") {
		return "rt_pal_close"
	} else if alEqual(sname, "read") {
		return "rt_pal_read"
	} else if alEqual(sname, "write") {
		return "rt_pal_write"
	} else if alEqual(sname, "openat") {
		return "rt_pal_sys_openat"
	} else if alEqual(sname, "exit_group") {
		return "rt_pal_exit"
	} else if alEqual(sname, "sched_yield") {
		return "rt_pal_sched_yield"
	} else if alEqual(sname, "gettid") {
		return "rt_pal_tid"
	} else if alEqual(sname, "getrandom") {
		return "rt_pal_sys_getrandom"
	} else if alEqual(sname, "clock_gettime") {
		return "rt_pal_sys_clock_gettime"
	} else if alEqual(sname, "nanosleep") {
		return "rt_pal_sys_nanosleep"
	} else if alEqual(sname, "futex") {
		return "rt_pal_sys_futex"
	} else if alEqual(sname, "fcntl") {
		return "rt_pal_sys_fcntl"
	} else if alEqual(sname, "socket") {
		return "rt_pal_socket"
	} else if alEqual(sname, "bind") {
		return "rt_pal_bind"
	} else if alEqual(sname, "listen") {
		return "rt_pal_listen"
	} else if alEqual(sname, "accept4") {
		return "rt_pal_sys_accept4"
	} else if alEqual(sname, "connect") {
		return "rt_pal_connect"
	} else if alEqual(sname, "sendto") {
		return "rt_pal_sendto"
	} else if alEqual(sname, "recvfrom") {
		return "rt_pal_recvfrom"
	} else if alEqual(sname, "setsockopt") {
		return "rt_pal_setsockopt"
	} else if alEqual(sname, "shutdown") {
		return "rt_pal_shutdown"
	} else if alEqual(sname, "ppoll") {
		return "rt_pal_sys_ppoll"
	} else if alEqual(sname, "pipe2") {
		return "rt_pal_sys_pipe2"
	} else if alEqual(sname, "mkdirat") {
		return "rt_pal_sys_mkdirat"
	} else if alEqual(sname, "unlinkat") {
		return "rt_pal_sys_unlinkat"
	} else if alEqual(sname, "renameat") {
		return "rt_pal_sys_renameat"
	} else if alEqual(sname, "readlinkat") {
		return "rt_pal_sys_readlinkat"
	} else if alEqual(sname, "getcwd") {
		return "rt_pal_getcwd"
	} else if alEqual(sname, "fchmod") {
		return "rt_pal_sys_fchmod"
	} else if alEqual(sname, "fchmodat") {
		return "rt_pal_sys_fchmodat"
	} else if alEqual(sname, "wait4") {
		return "rt_pal_sys_wait4"
	} else if alEqual(sname, "kill") {
		return "rt_pal_sys_kill"
	} else if alEqual(sname, "dup3") {
		return "rt_pal_sys_dup3"
	} else if alEqual(sname, "ioctl") {
		return "rt_pal_sys_ioctl"
	} else if alEqual(sname, "rt_sigaction") {
		return "rt_pal_sys_sigaction"
	} else if alEqual(sname, "prlimit64") {
		return "rt_pal_sys_prlimit64"
	} else if alEqual(sname, "getrlimit") {
		return "rt_pal_sys_getrlimit"
	} else if alEqual(sname, "prctl") {
		return "rt_pal_sys_enosys5"
	} else if alEqual(sname, "seccomp") {
		return "rt_pal_sys_enosys3"
	} else if alEqual(sname, "close_range") {
		return "rt_pal_sys_enosys3"
	} else if alEqual(sname, "clone") {
		return "rt_pal_sys_enosys5"
	} else if alEqual(sname, "execve") {
		return "rt_pal_sys_enosys3"
	} else if alEqual(sname, "statx") {
		return "rt_pal_sys_statx"
	} else if alEqual(sname, "newfstatat") {
		return "rt_pal_sys_fstatat"
	} else if alEqual(sname, "getdents64") {
		return "rt_pal_sys_enosys3"
	} else {
		return "rt_pal_sys_enosys0"
	}
}

// Compatibility alias mapping a Linux syscall name to its PAL bridge routine on Apple or Windows targets.
func xaAirRtAppleSysPalName(sname any) any {
	return xaAirRtSysPalName(sname)
}

// Searches (impl ...) arms for the exact key string and returns its body list or nil.
func xaAirRtFindImplArm(arms any, key any) any {
	if (arms == nil) {
		return nil
	} else {
		a := alHead(arms)
		k := func() any { if pairp(a) { return xaAirRtKwStr(alHead(a)) }; return nil }()
		if alEqual(k, key) {
			return alTail(a)
		} else {
			return xaAirRtFindImplArm(alTail(arms), key)
		}
	}
}

// Walks an ordered target-chain list, returning the first matching (impl ...) arm body or nil.
func xaAirRtPickImplChain(arms any, chain any) any {
	if (chain == nil) {
		return nil
	} else {
		hit := xaAirRtFindImplArm(arms, alHead(chain))
		if (!(hit == nil)) {
			return hit
		} else {
			return xaAirRtPickImplChain(arms, alTail(chain))
		}
	}
}

// Selects the highest-priority matching target arm from an (impl ...) form using the target's impl-chain.
func xaAirRtPickImpl(arms any, target any) any {
	return xaAirRtPickImplChain(arms, xaAirRtTargetChain(target))
}

// Snapshots the current SSA operand for each listed slot ID to form branch/jump block arguments.
func xaAirRtSidsOps(sids any, svals any, acc any) any {
	if (sids == nil) {
		return reverse(acc)
	} else {
		sid := alHead(sids)
		h := xaSbGet(sid, svals)
		return xaAirRtSidsOps(
			alTail(sids),
			svals,
			alCons(func() any { if (h == nil) { return []any{alSym("imm-i"), 0} }; return alTail(h) }(), acc),
		)
	}
}

// Finds active slot IDs whose SSA operands differ between two branches and therefore need join parameters.
func xaAirRtDiffSidsLoop(sids any, v1 any, v2 any, acc any) any {
	if (sids == nil) {
		return reverse(acc)
	} else {
		sid := alHead(sids)
		h1 := xaSbGet(sid, v1)
		h2 := xaSbGet(sid, v2)
		o1 := func() any { if (h1 == nil) { return nil }; return alTail(h1) }()
		o2 := func() any { if (h2 == nil) { return nil }; return alTail(h2) }()
		return xaAirRtDiffSidsLoop(
			alTail(sids),
			v1,
			v2,
			func() any { if alEqual(o1, o2) { return acc }; return alCons(sid, acc) }(),
		)
	}
}

// Creates fresh SSA block parameters for mutated slots and returns the updated slot-to-operand map.
func xaAirRtMkBlkParams(sids any, pfx any, stys any, st any, paramsAcc any, valsMap any) any {
	if (sids == nil) {
		return []any{reverse(paramsAcc), valsMap, st}
	} else {
		sid := alHead(sids)
		ty := alTail(xaSbGet(sid, stys))
		vr := xaAirRtFreshVal(pfx, st)
		vn := alHead(vr)
		st1 := alTail(vr)
		return xaAirRtMkBlkParams(
			alTail(sids),
			pfx,
			stys,
			st1,
			alCons([]any{vn, ty, nil}, paramsAcc),
			xaSbPut(sid, []any{alSym("var"), vn}, valsMap),
		)
	}
}

// Backpatches a branch's placeholder "__pending__" jump terminator once the join block and phi args are known.
func xaAirRtPatchLastJump(fblks any, targetBid any, jblkName any, args any) any {
	return xaAirRtPatchFblksLoop(fblks, targetBid, jblkName, args, nil)
}

// Searches closed blocks for a specific predecessor block and replaces its terminator with a finalized jump.
func xaAirRtPatchFblksLoop(fblks any, targetBname any, jblkName any, args any, acc any) any {
	if (fblks == nil) {
		return reverse(acc)
	} else {
		fb := alHead(fblks)
		if alEqual(nth(0, fb), targetBname) {
			nfb := []any{
				nth(0, fb),
				nth(1, fb),
				nth(2, fb),
				xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), jblkName, args}}, nil, nil),
				nth(4, fb),
			}
			return xaRevPrepend(acc, alCons(nfb, alTail(fblks)))
		} else {
			return xaAirRtPatchFblksLoop(alTail(fblks), targetBname, jblkName, args, alCons(fb, acc))
		}
	}
}

// Closes the current open block with an unconditional jump carrying block arguments.
func xaAirRtCloseWithJump(bname any, args any, st any) any {
	return xaAirRtCloseBlk(xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), bname, args}}, nil, nil), st)
}

// Distinguishes integer literals from f64 constants during condition and memory-address folding.
func xaAirRtIntLitP(x any) any {
	return (numberp(x) && (!f64p(x)))
}

// Detects statically true integer `==`/`!=` literal comparisons so `while` and `step-cond` can elide dead tests.
func xaAirRtConstTrueP(form any) any {
	if (pairp(form) &&
		alTruthy(xaAirProperListP(form)) &&
		alEqual(xaListLen(form), 3) &&
		alTruthy(xaAirRtIntLitP(nth(1, form))) &&
		alTruthy(xaAirRtIntLitP(nth(2, form)))) {
		hd := xaAirRtKwStr(alHead(form))
		return ((alEqual(hd, "==") && (nth(1, form) == nth(2, form))) ||
			(alEqual(hd, "!=") && (!(nth(1, form) == nth(2, form)))))
	} else {
		return nil
	}
}

// Recognizes expressions guaranteed to yield an AIR `b1` value for direct short-circuit branching and `select`-to-`zext` lowering.
func xaAirRtB1ExprP(form any) any {
	if (!(pairp(form) && alTruthy(xaAirProperListP(form)))) {
		return nil
	} else {
		hd := xaAirRtKwStr(alHead(form))
		if (!(xaAirRtCmpOp(hd) == nil)) {
			return true
		} else if (!(xaAirRtFcmpOp(hd) == nil)) {
			return true
		} else if alEqual(hd, "not") {
			return true
		} else if (alEqual(hd, "and") || alEqual(hd, "or")) {
			if (alTail(form) == nil) {
				return true
			} else {
				return xaAirRtB1ExprP(nth(1, form))
			}
		} else {
			return nil
		}
	}
}

// Scans a loop body worklist (skipping nested `while`s and picking the active `impl` branch) to detect
// whether any `break` exits the enclosing loop.
func xaAirRtScanBreakLoop(wl any, target any) any {
	if (wl == nil) {
		return nil
	} else {
		f := alHead(wl)
		rest := alTail(wl)
		if (!(pairp(f) && alTruthy(xaAirProperListP(f)))) {
			return xaAirRtScanBreakLoop(rest, target)
		} else {
			hd := xaAirRtKwStr(alHead(f))
			if alEqual(hd, "break") {
				return true
			} else if alEqual(hd, "while") {
				return xaAirRtScanBreakLoop(rest, target)
			} else if alEqual(hd, "progn") {
				return xaAirRtScanBreakLoop(xaAppendFast(alTail(f), rest), target)
			} else if (alEqual(hd, "let") || alEqual(hd, "let*")) {
				return xaAirRtScanBreakLoop(xaAppendFast(alTail(alTail(f)), rest), target)
			} else if alEqual(hd, "let-mv") {
				return xaAirRtScanBreakLoop(xaAppendFast(alTail(alTail(alTail(f))), rest), target)
			} else if alEqual(hd, "if") {
				wl1 := func() any { if (xaListLen(f) >= 4) { return alCons(nth(3, f), rest) }; return rest }()
				return xaAirRtScanBreakLoop(alCons(nth(2, f), wl1), target)
			} else if (alEqual(hd, "when") || alEqual(hd, "unless")) {
				return xaAirRtScanBreakLoop(xaAppendFast(alTail(alTail(f)), rest), target)
			} else if alEqual(hd, "impl") {
				br := xaAirRtPickImpl(alTail(f), target)
				if (br == nil) {
					return xaAirRtScanBreakLoop(rest, target)
				} else {
					return xaAirRtScanBreakLoop(xaAppendFast(br, rest), target)
				}
			} else {
				return xaAirRtScanBreakLoop(rest, target)
			}
		}
	}
}

// Guards folded memory displacements within +/-1 MiB so combined offsets stay safely within native addressing-mode limits.
func xaAirRtDispOkP(d any) any {
	return ((d >= -1048576) && (d <= 1048576))
}

// Peels constant integer offsets out of nested `+`/`-` chains into a `(residual . disp)` pair whenever
// the accumulated displacement stays in range.
func xaAirRtPeelI64Const(expr any, acc any) any {
	if (pairp(expr) && alTruthy(xaAirProperListP(expr)) && alEqual(xaListLen(expr), 3)) {
		hd := xaAirRtKwStr(alHead(expr))
		a := nth(1, expr)
		b := nth(2, expr)
		if (alEqual(hd, "+") && alTruthy(xaAirRtIntLitP(b)) && alTruthy(xaAirRtDispOkP((acc + b)))) {
			return xaAirRtPeelI64Const(a, (acc + b))
		} else if (alEqual(hd, "+") && alTruthy(xaAirRtIntLitP(a)) && alTruthy(xaAirRtDispOkP((acc + a)))) {
			return xaAirRtPeelI64Const(b, (acc + a))
		} else if (alEqual(hd, "-") && alTruthy(xaAirRtIntLitP(b)) && alTruthy(xaAirRtDispOkP((acc - b)))) {
			return xaAirRtPeelI64Const(a, (acc - b))
		} else {
			return alCons(expr, acc)
		}
	} else {
		return alCons(expr, acc)
	}
}

// Extracts a constant byte displacement from `i64->ptr` (canceling `val->i64` round-trips) or constant `ptr+`
// bases, returning `(base . disp)`.
func xaAirRtPeelBase(baseForm any) any {
	if (pairp(baseForm) && alTruthy(xaAirProperListP(baseForm))) {
		hd := xaAirRtKwStr(alHead(baseForm))
		n := xaListLen(baseForm)
		if (alEqual(hd, "i64->ptr") && alEqual(n, 2)) {
			pr := xaAirRtPeelI64Const(nth(1, baseForm), 0)
			e0 := alHead(pr)
			k0 := alTail(pr)
			if (pairp(e0) &&
				alTruthy(xaAirProperListP(e0)) &&
				alEqual(xaListLen(e0), 2) &&
				alEqual(xaAirRtKwStr(alHead(e0)), "val->i64")) {
				return alCons(nth(1, e0), k0)
			} else if (k0 == 0) {
				return alCons(baseForm, 0)
			} else {
				return alCons([]any{alSym("i64->ptr"), e0}, k0)
			}
		} else if (alEqual(hd, "ptr+") &&
			alEqual(n, 3) &&
			alTruthy(xaAirRtIntLitP(nth(2, baseForm))) &&
			alTruthy(xaAirRtDispOkP(nth(2, baseForm)))) {
			return alCons(nth(1, baseForm), nth(2, baseForm))
		} else {
			return alCons(baseForm, 0)
		}
	} else {
		return alCons(baseForm, 0)
	}
}

// Matches scaled-index expressions (`*` by scale, or `shl` by 2/3 for scale 4/8) and returns the unscaled
// index expression or `nil` for SIB folding.
func xaAirRtMatchScaled(expr any, scale any) any {
	if (pairp(expr) && alTruthy(xaAirProperListP(expr)) && alEqual(xaListLen(expr), 3)) {
		hd := xaAirRtKwStr(alHead(expr))
		a := nth(1, expr)
		b := nth(2, expr)
		if (alEqual(hd, "*") && alTruthy(xaAirRtIntLitP(b)) && (b == scale)) {
			return a
		} else if (alEqual(hd, "*") && alTruthy(xaAirRtIntLitP(a)) && (a == scale)) {
			return b
		} else if (alEqual(hd, "shl") && (scale == 8) && alTruthy(xaAirRtIntLitP(b)) && (b == 3)) {
			return a
		} else if (alEqual(hd, "shl") && (scale == 4) && alTruthy(xaAirRtIntLitP(b)) && (b == 2)) {
			return a
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Maps an AIR memory element type to its native SIB index scale (8, 4, 1) or 0 when indexed addressing is unsupported.
func xaAirRtNativeSibScale(mty any) any {
	if (alEqual(mty, "i64") || alEqual(mty, "val") || alEqual(mty, "ptr")) {
		return 8
	} else if alEqual(mty, "i32") {
		return 4
	} else if alEqual(mty, "i8") {
		return 1
	} else {
		return 0
	}
}

// Returns either (list 'load base-form off-form) or (list 'loadx base-form idx-form scale disp)
func xaAirRtFoldMem(mty any, baseForm any, offForm any) any {
	bp := xaAirRtPeelBase(baseForm)
	b0 := alHead(bp)
	k0 := alTail(bp)
	op := xaAirRtPeelI64Const(offForm, 0)
	o0 := alHead(op)
	k1 := alTail(op)
	tot := (k0 + k1)
	sc := xaAirRtNativeSibScale(mty)
	if (alTruthy(xaAirRtIntLitP(o0)) && alTruthy(xaAirRtDispOkP((o0 + tot)))) {
		cdisp := (o0 + tot)
		if ((sc > 0) &&
			pairp(b0) &&
			alTruthy(xaAirProperListP(b0)) &&
			alEqual(xaListLen(b0), 2) &&
			alEqual(xaAirRtKwStr(alHead(b0)), "i64->ptr") &&
			pairp(nth(1, b0)) &&
			alTruthy(xaAirProperListP(nth(1, b0))) &&
			alEqual(xaListLen(nth(1, b0)), 3) &&
			alEqual(xaAirRtKwStr(alHead(nth(1, b0))), "+")) {
			a1 := nth(1, nth(1, b0))
			a2 := nth(2, nth(1, b0))
			idx2 := func() any { if (sc == 1) { return a2 }; return xaAirRtMatchScaled(a2, sc) }()
			idx1 := func() any {
				if (!(idx2 == nil)) {
					return nil
				} else if (sc == 1) {
					return nil
				} else {
					return xaAirRtMatchScaled(a1, sc)
				}
			}()
			if (!(idx2 == nil)) {
				bp2 := xaAirRtPeelBase([]any{alSym("i64->ptr"), a1})
				if alTruthy(xaAirRtDispOkP((cdisp + alTail(bp2)))) {
					return []any{alSym("loadx"), alHead(bp2), idx2, sc, (cdisp + alTail(bp2))}
				} else {
					return []any{alSym("load"), b0, cdisp}
				}
			} else if ((!(idx1 == nil)) && symbolp(a2)) {
				bp2 := xaAirRtPeelBase([]any{alSym("i64->ptr"), a2})
				if alTruthy(xaAirRtDispOkP((cdisp + alTail(bp2)))) {
					return []any{alSym("loadx"), alHead(bp2), idx1, sc, (cdisp + alTail(bp2))}
				} else {
					return []any{alSym("load"), b0, cdisp}
				}
			} else {
				return []any{alSym("load"), b0, cdisp}
			}
		} else {
			return []any{alSym("load"), b0, cdisp}
		}
	} else if ((sc > 1) && alTruthy(xaAirRtDispOkP(tot))) {
		idx := xaAirRtMatchScaled(o0, sc)
		if (!(idx == nil)) {
			return []any{alSym("loadx"), b0, idx, sc, tot}
		} else if (k0 == 0) {
			return []any{alSym("load"), b0, offForm}
		} else {
			return []any{alSym("load"), b0, []any{alSym("+"), offForm, k0}}
		}
	} else if ((sc == 1) && alTruthy(xaAirRtDispOkP(tot))) {
		return []any{alSym("loadx"), b0, o0, 1, tot}
	} else {
		if (k0 == 0) {
			return []any{alSym("load"), b0, offForm}
		} else {
			return []any{alSym("load"), baseForm, offForm}
		}
	}
}

// Lowers boolean conditions directly into CFG branches (inverting `not`, short-circuiting `b1` `and`/`or`,
// and eliding constant-true tests) before falling back to value evaluation.
func xaAirRtStepCond(condE any, tb any, targs any, fb any, fargs any, kstk any, st any) any {
	if alTruthy(xaAirRtConstTrueP(condE)) {
		return xaAirRtApplyKUnit(kstk, xaAirRtCloseWithJump(tb, targs, st))
	} else if (pairp(condE) && alTruthy(xaAirProperListP(condE))) {
		hd := xaAirRtKwStr(alHead(condE))
		n := xaListLen(condE)
		if (alEqual(hd, "not") && alEqual(n, 2)) {
			return xaAirRtStepCond(nth(1, condE), fb, fargs, tb, targs, kstk, st)
		} else if (alEqual(hd, "and") && alEqual(n, 1)) {
			return xaAirRtApplyKUnit(kstk, xaAirRtCloseWithJump(tb, targs, st))
		} else if (alEqual(hd, "and") && alEqual(n, 2)) {
			return xaAirRtStepCond(nth(1, condE), tb, targs, fb, fargs, kstk, st)
		} else if (alEqual(hd, "and") && (n >= 3) && alTruthy(xaAirRtB1ExprP(nth(1, condE)))) {
			brm := xaAirRtFreshBlk("ca_", st)
			mid := alHead(brm)
			restE := func() any { if alEqual(n, 3) { return nth(2, condE) }; return alCons(alSym("and"), alTail(alTail(condE))) }()
			return xaAirRtStepCond(
				nth(1, condE),
				mid,
				nil,
				fb,
				fargs,
				alCons([]any{alSym("k-cond-next"), mid, restE, tb, targs, fb, fargs}, kstk),
				alTail(brm),
			)
		} else if (alEqual(hd, "or") && alEqual(n, 1)) {
			return xaAirRtApplyKUnit(kstk, xaAirRtCloseWithJump(fb, fargs, st))
		} else if (alEqual(hd, "or") && alEqual(n, 2)) {
			return xaAirRtStepCond(nth(1, condE), tb, targs, fb, fargs, kstk, st)
		} else if (alEqual(hd, "or") && (n >= 3) && alTruthy(xaAirRtB1ExprP(nth(1, condE)))) {
			brm := xaAirRtFreshBlk("co_", st)
			mid := alHead(brm)
			restE := func() any { if alEqual(n, 3) { return nth(2, condE) }; return alCons(alSym("or"), alTail(alTail(condE))) }()
			return xaAirRtStepCond(
				nth(1, condE),
				tb,
				targs,
				mid,
				nil,
				alCons([]any{alSym("k-cond-next"), mid, restE, tb, targs, fb, fargs}, kstk),
				alTail(brm),
			)
		} else {
			return xaAirRtStep(
				[]any{alSym("expr"), condE},
				alCons([]any{alSym("k-br-cond"), tb, targs, fb, fargs}, kstk),
				st,
			)
		}
	} else {
		return xaAirRtStep(
			[]any{alSym("expr"), condE},
			alCons([]any{alSym("k-br-cond"), tb, targs, fb, fargs}, kstk),
			st,
		)
	}
}

// Resolves a thread-context (TC) slot's AIR type ("val" for GC-traced slots, "i64" for raw slots).
func xaAirRtTcSlotTy(sname any) any {
	info := xaAirTcSlotInfo(sname)
	if (info == nil) {
		panic(alCat("xa-air-rt: unknown TC slot ", sname))
	} else if alTruthy(nth(1, info)) {
		return "val"
	} else {
		return "i64"
	}
}

// Looks up a lexical variable's current SSA operand and AIR type, erroring if unbound.
func xaAirRtEvalVar(nm any, st any) any {
	key := func() any { if stringp(nm) { return nm }; return formatSexp(nm) }()
	h := xaSbGet(key, xaAirRtStEnv(st))
	sid := func() any { if (h == nil) { return nil }; return alTail(h) }()
	if (sid == nil) {
		panic(alCat("xa-air-rt: unbound variable ", key))
	} else {
		vop := alTail(xaSbGet(sid, xaAirRtStSvals(st)))
		ty := alTail(xaSbGet(sid, xaAirRtStStys(st)))
		return alCons(vop, ty)
	}
}

// Parses (let-mv ((name ty) ...) ...) multi-value result bindings into (name . ty) pairs.
func xaAirRtParseMvBindings(bs any, acc any) any {
	if (bs == nil) {
		return reverse(acc)
	} else {
		b := alHead(bs)
		if (!(pairp(b) && alEqual(xaListLen(b), 2))) {
			panic("xa-air-rt: let-mv binding must be (name ty)")
		} else {
			nm := xaAirIdentStr(nth(0, b))
			ty := xaAirRtParseTy(nth(1, b))
			if (!stringp(nm)) {
				panic("xa-air-rt: let-mv binding name must be identifier")
			} else {
				return xaAirRtParseMvBindings(alTail(bs), alCons(alCons(nm, ty), acc))
			}
		}
	}
}

// Allocates fresh SSA destination names for a multi-value instruction (ovf arithmetic, CAS, multi-ret call).
func xaAirRtFreshMvDsts(bs any, pfx any, st any, dstsRev any, varsRev any) any {
	if (bs == nil) {
		return []any{reverse(dstsRev), reverse(varsRev), st}
	} else {
		b := alHead(bs)
		nm := alHead(b)
		ty := alTail(b)
		vr := xaAirRtFreshVal(pfx, st)
		vn := alHead(vr)
		return xaAirRtFreshMvDsts(
			alTail(bs),
			pfx,
			alTail(vr),
			alCons([]any{vn, ty}, dstsRev),
			alCons([]any{nm, ty, []any{alSym("var"), vn}}, varsRev),
		)
	}
}

// Emits the AIR-L instruction for a unary Alien-S v2 operator (casts, bitops, float converts, boolean not).
func xaAirRtApplyUnop(hd any, pairOp any, st any) any {
	op := alHead(pairOp)
	if alEqual(hd, "val->i64") {
		return xaAirRtEmit1("vb_", "i64", "l.val.bits", []any{op}, st)
	} else if alEqual(hd, "i64->val") {
		return xaAirRtEmit1("iv_", "val", "l.val.from.i64", []any{op}, st)
	} else if alEqual(hd, "ptr->i64") {
		return xaAirRtEmit1("pi_", "i64", "l.ptr.to.i64", []any{op}, st)
	} else if alEqual(hd, "i64->ptr") {
		return xaAirRtEmit1("ip_", "ptr", "l.i64.to.ptr", []any{op}, st)
	} else if alEqual(hd, "fix-word") {
		return xaAirRtEmit1("fx_", "val", "l.fix.word", []any{op}, st)
	} else if alEqual(hd, "neg") {
		return xaAirRtEmit1("ng_", "i64", "l.neg", []any{op}, st)
	} else if alEqual(hd, "fsqrt") {
		return xaAirRtEmit1("sq_", "f64", "l.fsqrt", []any{op}, st)
	} else if alEqual(hd, "i64->f64") {
		return xaAirRtEmit1("cf_", "f64", "l.cvt.f64.i64", []any{op}, st)
	} else if alEqual(hd, "f64->i64") {
		return xaAirRtEmit1("ci_", "i64", "l.cvt.i64.f64", []any{op}, st)
	} else if alEqual(hd, "f32->f64") {
		return xaAirRtEmit1("cf_", "f64", "l.cvt.f64.f32", []any{op}, st)
	} else if alEqual(hd, "f64->f32") {
		return xaAirRtEmit1("cf_", "f32", "l.cvt.f32.f64", []any{op}, st)
	} else if alEqual(hd, "popcnt") {
		return xaAirRtEmit1("pc_", "i64", "l.popcnt", []any{op}, st)
	} else if alEqual(hd, "clz") {
		return xaAirRtEmit1("lz_", "i64", "l.clz", []any{op}, st)
	} else if alEqual(hd, "ctz") {
		return xaAirRtEmit1("tz_", "i64", "l.ctz", []any{op}, st)
	} else if alEqual(hd, "bswap32") {
		return xaAirRtEmit1("bs_", "i32", "l.bswap", []any{op}, st)
	} else if alEqual(hd, "bswap64") {
		return xaAirRtEmit1("bs_", "i64", "l.bswap", []any{op}, st)
	} else if alEqual(hd, "not") {
		r1 := xaAirRtEmit1("nz_", "i64", "l.zext", []any{[]any{alSym("imm-type"), "i64"}, op}, st)
		return xaAirRtEmit1(
			"nt_",
			"b1",
			"l.eq",
			[]any{alHead(alHead(r1)), []any{alSym("imm-i"), 0}},
			alTail(r1),
		)
	} else {
		panic(alCat("xa-air-rt: unknown unary op ", hd))
	}
}

// Emits `opc a b` (true means out of bounds) in the open block and closes it with a branch to err-ref
// or a fresh continuation block; returns (continuation-block . st) with the continuation still unopened.
func xaAirRtSGuard(opc any, a any, b any, errRef any, st any) any {
	c := xaAirRtEmit1("ck_", "b1", opc, []any{a, b}, st)
	nx := xaAirRtFreshBlk("sck_", alTail(c))
	br := xaAirMkTerm(
		"br",
		[]any{alHead(alHead(c)), errRef, []any{alSym("blk-ref"), alHead(nx), nil}},
		nil,
		nil,
	)
	return alCons(alHead(nx), xaAirRtCloseBlk(br, alTail(nx)))
}

// Emits guard specs in order: `(opc a b)` traps when true (b may be 'tmp), `("sub8" x)` sets tmp = x - 8.
// Returns (pending-block . st): pending, when non-nil, is the closed predecessor's unopened continuation.
func xaAirRtSGuardsLoop(specs any, tmp any, errRef any, nxt any, st any) any {
	if (specs == nil) {
		return alCons(nxt, st)
	} else {
		st1 := func() any { if (nxt == nil) { return st }; return xaAirRtOpenBlk(nxt, nil, nil, st) }()
		sp := alHead(specs)
		if alEqual(alHead(sp), "sub8") {
			r := xaAirRtEmit1("lm_", "i64", "l.sub", []any{nth(1, sp), []any{alSym("imm-i"), 8}}, st1)
			return xaAirRtSGuardsLoop(alTail(specs), alHead(alHead(r)), errRef, nil, alTail(r))
		} else {
			g := xaAirRtSGuard(
				alHead(sp),
				nth(1, sp),
				func() any { if alEq(nth(2, sp), alSym("tmp")) { return tmp }; return nth(2, sp) }(),
				errRef,
				st1,
			)
			return xaAirRtSGuardsLoop(alTail(specs), tmp, errRef, alHead(g), alTail(g))
		}
	}
}

// Emits typed Alien-S bounds guards (ending in a guard), one shared cold `trap bounds` block, and
// opens the in-bounds continuation block.
func xaAirRtSGuarded(specs any, st any) any {
	chk := func() any { if (specs == nil) { return func() any { panic("xa-air-rt: checked access without guards") }() }; return true }()
	err := xaAirRtFreshBlk("soob_", st)
	r := xaAirRtSGuardsLoop(specs, nil, []any{alSym("blk-ref"), alHead(err), nil}, nil, alTail(err))
	__th_1 := xaAirRtOpenBlk(alHead(err), nil, []any{"cold"}, alTail(r))
	__th_2 := xaAirRtCloseBlk(xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), "bounds"}}, nil, nil), __th_1)
	return xaAirRtOpenBlk(alHead(r), nil, nil, __th_2)
}

// Guard specs for a w-byte (1 or 8) access at idx under check mode "both", "neg" (only idx >= 0 unproven),
// "end" (only idx + w <= len unproven) or "none" (index proven; put! keeps its value guard); other modes are
// rejected. Signed compares fail closed on negative lengths: idx >= len traps for w = 1; for w = 8, len < 8
// traps and then idx u> len - 8 rejects both negative and too-large idx.
func xaAirRtSIdxSpecs(mode any, len_2 any, idx any, w any) any {
	neg := []any{"l.lt", idx, []any{alSym("imm-i"), 0}}
	hasEnd := (alEqual(mode, "both") || alEqual(mode, "end"))
	if (!(alTruthy(hasEnd) || alEqual(mode, "neg") || alEqual(mode, "none"))) {
		panic(alCat("xa-air-rt: unknown typed Alien-S check mode ", alStr(mode)))
	} else if ((w == 8) && alTruthy(hasEnd)) {
		return []any{
			[]any{"l.lt", len_2, []any{alSym("imm-i"), 8}},
			[]any{"sub8", len_2},
			[]any{"l.ugt", idx, alSym("tmp")},
		}
	} else if alEqual(mode, "none") {
		return nil
	} else if (w == 8) {
		return []any{neg}
	} else if alEqual(mode, "both") {
		return []any{neg, []any{"l.ge", idx, len_2}}
	} else if alEqual(mode, "end") {
		return []any{[]any{"l.ge", idx, len_2}}
	} else {
		return []any{neg}
	}
}

// Checked byte read for typed Alien-S `at`: emits the index guards mode requires, then zero-extends the byte.
func xaAirRtSByteAt(mode any, ptr any, len_2 any, idx any, st any) any {
	st1 := xaAirRtSGuarded(xaAirRtSIdxSpecs(mode, len_2, idx, 1), st)
	byte_2 := xaAirRtEmit1("ld_", "i8", "l.load", []any{[]any{alSym("imm-type"), "i8"}, ptr, idx}, st1)
	return xaAirRtEmit1(
		"cv_",
		"i64",
		"l.zext",
		[]any{[]any{alSym("imm-type"), "i64"}, alHead(alHead(byte_2))},
		alTail(byte_2),
	)
}

// Checked little-endian 8-byte read for typed Alien-S `load-u64` (unaligned; both targets are little-endian).
func xaAirRtSLoadU64(mode any, ptr any, len_2 any, idx any, st any) any {
	st1 := xaAirRtSGuarded(xaAirRtSIdxSpecs(mode, len_2, idx, 8), st)
	return xaAirRtEmit1("ld_", "i64", "l.load", []any{[]any{alSym("imm-type"), "i64"}, ptr, idx}, st1)
}

// Checked byte store for typed Alien-S `put!`: the index guards mode requires, then a value guard
// (unsigned val > 255) before truncating and storing i8.
func xaAirRtSBytePut(mode any, ptr any, len_2 any, idx any, val any, st any) any {
	specs := xaAppendFast(
		xaAirRtSIdxSpecs(mode, len_2, idx, 1),
		[]any{[]any{"l.ugt", val, []any{alSym("imm-i"), 255}}},
	)
	st1 := xaAirRtSGuarded(specs, st)
	bval := xaAirRtEmit1("cv_", "i8", "l.trunc", []any{[]any{alSym("imm-type"), "i8"}, val}, st1)
	return xaAirRtEmit0(
		"l.store",
		[]any{[]any{alSym("imm-type"), "i8"}, ptr, idx, alHead(alHead(bval))},
		alTail(bval),
	)
}

// Emits the AIR instruction for a value-producing Alien-S v2 form once all argument expressions are lowered.
func xaAirRtFinishExprCall(kind any, extra any, vals any, st any) any {
	if alEqual(kind, alSym("unop")) {
		return xaAirRtApplyUnop(extra, nth(0, vals), st)
	} else if alEqual(kind, alSym("ty-unop")) {
		op := alHead(nth(0, vals))
		dty := extra
		airOp := alHead(extra)
		mty := alTail(extra)
		return xaAirRtEmit1("cv_", mty, airOp, []any{[]any{alSym("imm-type"), mty}, op}, st)
	} else if alEqual(kind, alSym("binop")) {
		a := alHead(nth(0, vals))
		b := alHead(nth(1, vals))
		return xaAirRtEmit1("op_", nth(1, extra), nth(0, extra), []any{a, b}, st)
	} else if alEqual(kind, alSym("fcmp")) {
		return xaAirRtEmit1(
			"fc_",
			"b1",
			"l.fcmp",
			[]any{[]any{alSym("imm-sym"), extra}, alHead(nth(0, vals)), alHead(nth(1, vals))},
			st,
		)
	} else if alEqual(kind, alSym("rotr32")) {
		rty := func() any { if alEqual(alTail(nth(0, vals)), "i32") { return "i32" }; return "i64" }()
		return xaAirRtEmit1("rr_", rty, "l.rotr32", []any{alHead(nth(0, vals)), alHead(nth(1, vals))}, st)
	} else if alEqual(kind, alSym("alloca")) {
		return xaAirRtEmit1("al_", "ptr", "l.alloca", []any{alHead(nth(0, vals))}, st)
	} else if alEqual(kind, alSym("ptr+")) {
		return xaAirRtEmit1("pa_", "ptr", "l.ptr.add", []any{alHead(nth(0, vals)), alHead(nth(1, vals))}, st)
	} else if alEqual(kind, alSym("select")) {
		return xaAirRtEmit1(
			"sl_",
			alTail(nth(1, vals)),
			"l.select",
			[]any{alHead(nth(0, vals)), alHead(nth(1, vals)), alHead(nth(2, vals))},
			st,
		)
	} else if alEqual(kind, alSym("fma")) {
		return xaAirRtEmit1(
			"fm_",
			extra,
			"l.fma",
			[]any{alHead(nth(0, vals)), alHead(nth(1, vals)), alHead(nth(2, vals))},
			st,
		)
	} else if alEqual(kind, alSym("s-byte-at")) {
		return xaAirRtSByteAt(extra, alHead(nth(0, vals)), alHead(nth(1, vals)), alHead(nth(2, vals)), st)
	} else if alEqual(kind, alSym("s-load-u64")) {
		return xaAirRtSLoadU64(extra, alHead(nth(0, vals)), alHead(nth(1, vals)), alHead(nth(2, vals)), st)
	} else if alEqual(kind, alSym("load")) {
		return xaAirRtEmit1(
			"ld_",
			extra,
			"l.load",
			[]any{[]any{alSym("imm-type"), extra}, alHead(nth(0, vals)), alHead(nth(1, vals))},
			st,
		)
	} else if alEqual(kind, alSym("load-acq")) {
		return xaAirRtEmit1Attrs(
			"la_",
			extra,
			"l.load.acq",
			[]any{[]any{alSym("imm-type"), extra}, alHead(nth(0, vals)), alHead(nth(1, vals))},
			[]any{[]any{"ord", "acq"}},
			st,
		)
	} else if alEqual(kind, alSym("load-vol")) {
		return xaAirRtEmit1(
			"lv_",
			extra,
			"l.load.vol",
			[]any{[]any{alSym("imm-type"), extra}, alHead(nth(0, vals)), alHead(nth(1, vals))},
			st,
		)
	} else if alEqual(kind, alSym("xadd")) {
		return xaAirRtEmit1Attrs(
			"xa_",
			extra,
			"l.xadd",
			[]any{
				[]any{alSym("imm-type"), extra},
				alHead(nth(0, vals)),
				alHead(nth(1, vals)),
				alHead(nth(2, vals)),
			},
			[]any{[]any{"ord", "sc"}},
			st,
		)
	} else if alEqual(kind, alSym("xchg")) {
		return xaAirRtEmit1Attrs(
			"xx_",
			extra,
			"l.xchg",
			[]any{
				[]any{alSym("imm-type"), extra},
				alHead(nth(0, vals)),
				alHead(nth(1, vals)),
				alHead(nth(2, vals)),
			},
			[]any{[]any{"ord", "sc"}},
			st,
		)
	} else if alEqual(kind, alSym("loadx")) {
		mty := nth(0, extra)
		sc := nth(1, extra)
		disp := nth(2, extra)
		return xaAirRtEmit1(
			"lx_",
			mty,
			"l.loadx",
			[]any{
				[]any{alSym("imm-type"), mty},
				alHead(nth(0, vals)),
				alHead(nth(1, vals)),
				[]any{alSym("imm-i"), sc},
				[]any{alSym("imm-i"), disp},
			},
			st,
		)
	} else if alEqual(kind, alSym("call-expr")) {
		fnm := extra
		h := xaSbGet(fnm, xaAirRtStSigs(st))
		rets := func() any { if (h == nil) { return nil }; return alTail(h) }()
		rty := func() any { if pairp(rets) { return alHead(rets) }; return func() any { panic(alCat("xa-air-rt: void/unknown call in expr: ", fnm)) }() }()
		ops := xaAirRtCollectOps(vals, nil)
		return xaAirRtEmit1("cr_", rty, "call", alCons([]any{alSym("imm-sym"), fnm}, ops), st)
	} else if alEqual(kind, alSym("call-clo-expr")) {
		ops := xaAirRtCollectOps(vals, nil)
		return xaAirRtEmit1("cc_", "val", "call.clo", ops, st)
	} else if alEqual(kind, alSym("call-rt-expr")) {
		fnm := extra
		h := xaSbGet(fnm, xaAirRtStSigs(st))
		rets := func() any { if (h == nil) { return []any{"val"} }; return alTail(h) }()
		rty := func() any { if pairp(rets) { return alHead(rets) }; return "val" }()
		ops := xaAirRtCollectOps(vals, nil)
		return xaAirRtEmit1("rt_", rty, "call.rt", alCons([]any{alSym("imm-sym"), fnm}, ops), st)
	} else if alEqual(kind, alSym("call-ext-expr")) {
		csym := nth(0, extra)
		nfixed := nth(1, extra)
		rty := nth(2, extra)
		ops := xaAirRtCollectOps(vals, nil)
		return xaAirRtEmit1(
			"cx_",
			rty,
			"call.ext",
			alCons([]any{alSym("imm-sym"), csym}, alCons([]any{alSym("imm-i"), nfixed}, ops)),
			st,
		)
	} else if alEqual(kind, alSym("call-ext-raw-expr")) {
		csym := nth(0, extra)
		nfixed := nth(1, extra)
		rty := nth(2, extra)
		ops := xaAirRtCollectOps(vals, nil)
		return xaAirRtEmit1(
			"cr_",
			rty,
			"call.ext.raw",
			alCons([]any{alSym("imm-sym"), csym}, alCons([]any{alSym("imm-i"), nfixed}, ops)),
			st,
		)
	} else if alEqual(kind, alSym("sys-expr")) {
		ops := xaAirRtCollectOps(vals, nil)
		if alTruthy(xaAirRtTargetPalSysP(xaAirRtStTarget(st))) {
			return xaAirRtEmit1(
				"sy_",
				"i64",
				"call",
				alCons([]any{alSym("imm-sym"), xaAirRtSysPalName(extra)}, ops),
				st,
			)
		} else {
			return xaAirRtEmit1("sy_", "i64", "l.sys", alCons([]any{alSym("imm-sym"), extra}, ops), st)
		}
	} else if alEqual(kind, alSym("vload")) {
		return xaAirRtEmit1(
			"vl_",
			extra,
			"v.load",
			[]any{[]any{alSym("imm-type"), extra}, alHead(nth(0, vals)), alHead(nth(1, vals))},
			st,
		)
	} else if alEqual(kind, alSym("vbin")) {
		return xaAirRtEmit1(
			"vb_",
			alTail(nth(0, vals)),
			extra,
			[]any{alHead(nth(0, vals)), alHead(nth(1, vals))},
			st,
		)
	} else if alEqual(kind, alSym("vfma")) {
		return xaAirRtEmit1(
			"vf_",
			alTail(nth(2, vals)),
			"v.fma",
			[]any{alHead(nth(0, vals)), alHead(nth(1, vals)), alHead(nth(2, vals))},
			st,
		)
	} else if alEqual(kind, alSym("vbcast")) {
		return xaAirRtEmit1(
			"vc_",
			extra,
			"v.broadcast",
			[]any{[]any{alSym("imm-type"), extra}, alHead(nth(0, vals))},
			st,
		)
	} else if alEqual(kind, alSym("vmask")) {
		return xaAirRtEmit1(
			"vm_",
			"i64",
			"v.movemask",
			[]any{[]any{alSym("imm-type"), alTail(nth(0, vals))}, alHead(nth(0, vals))},
			st,
		)
	} else if alEqual(kind, alSym("vred")) {
		vty := alTail(nth(0, vals))
		if (!alTruthy(xaAirVVecTypeP(vty))) {
			panic("xa-air-rt: vred expects a (vec ELEM LANES) operand")
		} else if (alTruthy(xaAirVFloatTypeP(nth(1, vty))) &&
			(alEqual(extra, "and") || alEqual(extra, "or") || alEqual(extra, "xor"))) {
			panic("xa-air-rt: vred and/or/xor needs integer lanes")
		} else {
			return xaAirRtEmit1(
				"vr_",
				nth(1, vty),
				"v.reduce",
				[]any{[]any{alSym("imm-sym"), extra}, []any{alSym("imm-type"), vty}, alHead(nth(0, vals))},
				st,
			)
		}
	} else if alEqual(kind, alSym("vwiden")) {
		return xaAirRtEmit1(
			"vw_",
			extra,
			"v.widen",
			[]any{[]any{alSym("imm-type"), extra}, alHead(nth(0, vals))},
			st,
		)
	} else if alEqual(kind, alSym("vget")) {
		return xaAirRtEmit1(
			"vg_",
			alHead(extra),
			"v.extract",
			[]any{
				[]any{alSym("imm-type"), alHead(extra)},
				alHead(nth(0, vals)),
				[]any{alSym("imm-i"), alTail(extra)},
			},
			st,
		)
	} else {
		panic("xa-air-rt: unknown expr call kind")
	}
}

// Strips type tags from evaluated (operand . type) pairs to produce a flat AIR argument operand list.
func xaAirRtCollectOps(vals any, acc any) any {
	if (vals == nil) {
		return reverse(acc)
	} else {
		return xaAirRtCollectOps(alTail(vals), alCons(alHead(alHead(vals)), acc))
	}
}

// Emits the AIR instruction or block terminator for a statement form once all argument expressions are lowered.
func xaAirRtFinishStmtCall(kind any, extra any, vals any, st any) any {
	if alEqual(kind, alSym("s-byte-put")) {
		return xaAirRtSBytePut(
			extra,
			alHead(nth(0, vals)),
			alHead(nth(1, vals)),
			alHead(nth(2, vals)),
			alHead(nth(3, vals)),
			st,
		)
	} else if alEqual(kind, alSym("store")) {
		return xaAirRtEmit0(
			"l.store",
			[]any{
				[]any{alSym("imm-type"), extra},
				alHead(nth(0, vals)),
				alHead(nth(1, vals)),
				alHead(nth(2, vals)),
			},
			st,
		)
	} else if alEqual(kind, alSym("store-rel")) {
		return xaAirRtEmit0Attrs(
			"l.store.rel",
			[]any{
				[]any{alSym("imm-type"), extra},
				alHead(nth(0, vals)),
				alHead(nth(1, vals)),
				alHead(nth(2, vals)),
			},
			[]any{[]any{"ord", "rel"}},
			st,
		)
	} else if alEqual(kind, alSym("xadd-void")) {
		return alTail(xaAirRtEmit1Attrs(
			"xa_",
			extra,
			"l.xadd",
			[]any{
				[]any{alSym("imm-type"), extra},
				alHead(nth(0, vals)),
				alHead(nth(1, vals)),
				alHead(nth(2, vals)),
			},
			[]any{[]any{"ord", "sc"}},
			st,
		))
	} else if alEqual(kind, alSym("xchg-void")) {
		return alTail(xaAirRtEmit1Attrs(
			"xx_",
			extra,
			"l.xchg",
			[]any{
				[]any{alSym("imm-type"), extra},
				alHead(nth(0, vals)),
				alHead(nth(1, vals)),
				alHead(nth(2, vals)),
			},
			[]any{[]any{"ord", "sc"}},
			st,
		))
	} else if alEqual(kind, alSym("storex")) {
		mty := nth(0, extra)
		sc := nth(1, extra)
		disp := nth(2, extra)
		return xaAirRtEmit0(
			"l.storex",
			[]any{
				[]any{alSym("imm-type"), mty},
				alHead(nth(0, vals)),
				alHead(nth(1, vals)),
				[]any{alSym("imm-i"), sc},
				[]any{alSym("imm-i"), disp},
				alHead(nth(2, vals)),
			},
			st,
		)
	} else if alEqual(kind, alSym("tc-store")) {
		sname := extra
		sty := xaAirRtTcSlotTy(sname)
		ops := xaAirRtCollectOps(vals, nil)
		return xaAirRtEmit0(
			"l.tc.store",
			alCons([]any{alSym("imm-type"), sty}, alCons([]any{alSym("imm-sym"), sname}, ops)),
			st,
		)
	} else if alEqual(kind, alSym("hp-set")) {
		return xaAirRtEmit0("l.hp.set", []any{alHead(nth(0, vals))}, st)
	} else if alEqual(kind, alSym("hl-set")) {
		return xaAirRtEmit0("l.hl.set", []any{alHead(nth(0, vals))}, st)
	} else if alEqual(kind, alSym("memcpy")) {
		return xaAirRtEmit0("l.memcpy", xaAirRtCollectOps(vals, nil), st)
	} else if alEqual(kind, alSym("memset")) {
		return xaAirRtEmit0("l.memset", xaAirRtCollectOps(vals, nil), st)
	} else if alEqual(kind, alSym("icache-flush")) {
		return xaAirRtEmit0("l.icache.flush", xaAirRtCollectOps(vals, nil), st)
	} else if alEqual(kind, alSym("let-mv")) {
		bs := nth(0, extra)
		aop := nth(1, extra)
		mty := nth(2, extra)
		attrs := nth(3, extra)
		ops0 := xaAirRtCollectOps(vals, nil)
		ops := func() any { if (mty == nil) { return ops0 }; return alCons([]any{alSym("imm-type"), mty}, ops0) }()
		mr := xaAirRtFreshMvDsts(bs, "mv_", st, nil, nil)
		dsts := nth(0, mr)
		vars := nth(1, mr)
		st1 := xaAirRtPushInst(xaAirMkInst(dsts, aop, ops, nil, nil, attrs), nth(2, mr))
		return xaAirRtBindListSlots(vars, st1)
	} else if alEqual(kind, alSym("let-mv-call")) {
		bs := nth(0, extra)
		fnm := nth(1, extra)
		ops := alCons([]any{alSym("imm-sym"), fnm}, xaAirRtCollectOps(vals, nil))
		mr := xaAirRtFreshMvDsts(bs, "mv_", st, nil, nil)
		dsts := nth(0, mr)
		vars := nth(1, mr)
		st1 := xaAirRtPushInst(xaAirMkInst(dsts, "call", ops, nil, nil, nil), nth(2, mr))
		return xaAirRtBindListSlots(vars, st1)
	} else if alEqual(kind, alSym("let-mv-clo")) {
		bs := nth(0, extra)
		ops := xaAirRtCollectOps(vals, nil)
		mr := xaAirRtFreshMvDsts(bs, "mv_", st, nil, nil)
		dsts := nth(0, mr)
		vars := nth(1, mr)
		st1 := xaAirRtPushInst(xaAirMkInst(dsts, "call.clo", ops, nil, nil, nil), nth(2, mr))
		return xaAirRtBindListSlots(vars, st1)
	} else if alEqual(kind, alSym("sys-void")) {
		ops := xaAirRtCollectOps(vals, nil)
		if alTruthy(xaAirRtTargetPalSysP(xaAirRtStTarget(st))) {
			pnm := xaAirRtSysPalName(extra)
			h := xaSbGet(pnm, xaAirRtStSigs(st))
			rets := func() any { if (h == nil) { return nil }; return alTail(h) }()
			if pairp(rets) {
				return alTail(xaAirRtEmit1("sv_", alHead(rets), "call", alCons([]any{alSym("imm-sym"), pnm}, ops), st))
			} else {
				return xaAirRtEmit0("call", alCons([]any{alSym("imm-sym"), pnm}, ops), st)
			}
		} else {
			return alTail(xaAirRtEmit1("sv_", "i64", "l.sys", alCons([]any{alSym("imm-sym"), extra}, ops), st))
		}
	} else if alEqual(kind, alSym("call-ext-void")) {
		csym := nth(0, extra)
		nfixed := nth(1, extra)
		ops := xaAirRtCollectOps(vals, nil)
		return xaAirRtEmit0(
			"call.ext",
			alCons([]any{alSym("imm-sym"), csym}, alCons([]any{alSym("imm-i"), nfixed}, ops)),
			st,
		)
	} else if alEqual(kind, alSym("call-ext-raw-void")) {
		csym := nth(0, extra)
		nfixed := nth(1, extra)
		ops := xaAirRtCollectOps(vals, nil)
		return xaAirRtEmit0(
			"call.ext.raw",
			alCons([]any{alSym("imm-sym"), csym}, alCons([]any{alSym("imm-i"), nfixed}, ops)),
			st,
		)
	} else if alEqual(kind, alSym("call-void")) {
		fnm := extra
		h := xaSbGet(fnm, xaAirRtStSigs(st))
		rets := func() any { if (h == nil) { return nil }; return alTail(h) }()
		ops := xaAirRtCollectOps(vals, nil)
		if alTruthy(xaAirRtNogcExtP(fnm)) {
			return xaAirRtEmit0Attrs(
				"call.rt",
				alCons([]any{alSym("imm-sym"), fnm}, ops),
				[]any{[]any{"nogc", true}, []any{"eff", 3}},
				st,
			)
		} else if pairp(rets) {
			return alTail(xaAirRtEmit1("cv_", alHead(rets), "call", alCons([]any{alSym("imm-sym"), fnm}, ops), st))
		} else {
			return xaAirRtEmit0("call", alCons([]any{alSym("imm-sym"), fnm}, ops), st)
		}
	} else if alEqual(kind, alSym("call-clo-void")) {
		ops := xaAirRtCollectOps(vals, nil)
		return alTail(xaAirRtEmit1("cv_", "val", "call.clo", ops, st))
	} else if alEqual(kind, alSym("ret")) {
		return xaAirRtCloseBlk(xaAirMkTerm("ret", xaAirRtCollectOps(vals, nil), nil, nil), st)
	} else if alEqual(kind, alSym("tailcall")) {
		ops := xaAirRtCollectOps(vals, nil)
		if alTruthy(xaAirRtNogcExtP(extra)) {
			return xaAirRtCloseBlk(
				xaAirMkTerm(
					"tailcall.rt",
					alCons([]any{alSym("imm-sym"), extra}, ops),
					nil,
					[]any{[]any{"nogc", true}, []any{"eff", 3}},
				),
				st,
			)
		} else {
			return xaAirRtCloseBlk(
				xaAirMkTerm("tailcall", alCons([]any{alSym("imm-sym"), extra}, ops), nil, nil),
				st,
			)
		}
	} else if alEqual(kind, alSym("tailcall-clo")) {
		return xaAirRtCloseBlk(xaAirMkTerm("tailcall.clo", xaAirRtCollectOps(vals, nil), nil, nil), st)
	} else if alEqual(kind, alSym("vstore")) {
		return xaAirRtEmit0(
			"v.store",
			[]any{
				[]any{alSym("imm-type"), extra},
				alHead(nth(0, vals)),
				alHead(nth(1, vals)),
				alHead(nth(2, vals)),
			},
			st,
		)
	} else {
		panic("xa-air-rt: unknown stmt call kind")
	}
}

// Tail-recursive CPS trampoline dispatching statement, expression, value-continuation, and unit-continuation steps.
func xaAirRtStep(task any, kstk any, st any) any {
	tag := alHead(task)
	if alEq(tag, alSym("unit")) {
		return xaAirRtApplyKUnit(kstk, st)
	} else if alEq(tag, alSym("val")) {
		return xaAirRtApplyKVal(nth(1, task), kstk, st)
	} else if alEq(tag, alSym("expr")) {
		return xaAirRtStepExpr(nth(1, task), kstk, st)
	} else if alEq(tag, alSym("stmt")) {
		if (!alTruthy(xaAirRtStOpenP(st))) {
			return xaAirRtApplyKUnit(kstk, st)
		} else {
			return xaAirRtStepStmt(nth(1, task), kstk, st)
		}
	} else {
		panic("xa-air-rt: invalid CPS task")
	}
}

// Resumes unit-returning continuations for sequencing, lexical scope exit, statement if-joins, and while exits.
func xaAirRtApplyKUnit(kstk any, st any) any {
	if (kstk == nil) {
		return st
	} else {
		k := alHead(kstk)
		krem := alTail(kstk)
		kt := alHead(k)
		if alEq(kt, alSym("k-seq")) {
			stmts := nth(1, k)
			if ((stmts == nil) || (!alTruthy(xaAirRtStOpenP(st)))) {
				return xaAirRtApplyKUnit(krem, st)
			} else {
				return xaAirRtStep(
					[]any{alSym("stmt"), alHead(stmts)},
					alCons([]any{alSym("k-seq"), alTail(stmts)}, krem),
					st,
				)
			}
		} else if alEq(kt, alSym("k-let-end")) {
			savedEnv := nth(1, k)
			savedAsids := nth(2, k)
			return xaAirRtApplyKUnit(
				krem,
				xaAirRtStSetVars(
					st,
					xaAirRtStSid(st),
					savedEnv,
					xaAirRtStStys(st),
					xaAirRtStSvals(st),
					savedAsids,
				),
			)
		} else if alEq(kt, alSym("k-if-then")) {
			elseS := nth(1, k)
			hasElse := nth(2, k)
			preSids := nth(3, k)
			preVals := nth(4, k)
			elseB := nth(6, k)
			thenOpen := xaAirRtStOpenP(st)
			thenEndB := xaAirRtStBname(st)
			thenEndVals := xaAirRtStSvals(st)
			if (!alTruthy(hasElse)) {
				if (!alTruthy(thenOpen)) {
					st1 := xaAirRtStSetSvals(st, preVals)
					return xaAirRtApplyKUnit(krem, xaAirRtOpenBlk(elseB, nil, nil, st1))
				} else {
					jr := xaAirRtFreshBlk("ifj_", st)
					joinB := alHead(jr)
					st1 := alTail(jr)
					diffSids := xaAirRtDiffSidsLoop(preSids, preVals, thenEndVals, nil)
					thenArgs := xaAirRtSidsOps(diffSids, thenEndVals, nil)
					falseArgs := xaAirRtSidsOps(diffSids, preVals, nil)
					st2 := xaAirRtCloseWithJump(joinB, thenArgs, st1)
					st3 := xaAirRtOpenBlk(elseB, nil, nil, st2)
					st4 := xaAirRtCloseWithJump(joinB, falseArgs, st3)
					jpr := xaAirRtMkBlkParams(diffSids, "jp_", xaAirRtStStys(st4), st4, nil, preVals)
					return xaAirRtApplyKUnit(
						krem,
						xaAirRtOpenBlk(joinB, nth(0, jpr), nil, xaAirRtStSetSvals(nth(2, jpr), nth(1, jpr))),
					)
				}
			} else {
				st0 := func() any { if alTruthy(thenOpen) { return xaAirRtCloseWithJump("__pending__", nil, st) }; return st }()
				st1 := xaAirRtOpenBlk(elseB, nil, nil, xaAirRtStSetSvals(st0, preVals))
				return xaAirRtStep(
					[]any{alSym("stmt"), elseS},
					alCons([]any{alSym("k-if-else"), preSids, preVals, thenOpen, thenEndB, thenEndVals}, krem),
					st1,
				)
			}
		} else if alEq(kt, alSym("k-if-else")) {
			preSids := nth(1, k)
			preVals := nth(2, k)
			thenOpen := nth(3, k)
			thenEndB := nth(4, k)
			thenEndVals := nth(5, k)
			elseOpen := xaAirRtStOpenP(st)
			elseEndB := xaAirRtStBname(st)
			elseEndVals := xaAirRtStSvals(st)
			if ((!alTruthy(thenOpen)) && (!alTruthy(elseOpen))) {
				return xaAirRtApplyKUnit(krem, st)
			} else if (alTruthy(thenOpen) && (!alTruthy(elseOpen))) {
				jr := xaAirRtFreshBlk("ifj_", st)
				joinB := alHead(jr)
				st1 := alTail(jr)
				nfblks := xaAirRtPatchLastJump(xaAirRtStFblks(st1), thenEndB, joinB, nil)
				st2 := xaAirRtStSetBlk(st1, nil, nil, nil, nil, nil, nfblks)
				st3 := xaAirRtStSetSvals(st2, thenEndVals)
				return xaAirRtApplyKUnit(krem, xaAirRtOpenBlk(joinB, nil, nil, st3))
			} else if ((!alTruthy(thenOpen)) && alTruthy(elseOpen)) {
				jr := xaAirRtFreshBlk("ifj_", st)
				joinB := alHead(jr)
				st1 := alTail(jr)
				st2 := xaAirRtCloseWithJump(joinB, nil, st1)
				st3 := xaAirRtStSetSvals(st2, elseEndVals)
				return xaAirRtApplyKUnit(krem, xaAirRtOpenBlk(joinB, nil, nil, st3))
			} else {
				jr := xaAirRtFreshBlk("ifj_", st)
				joinB := alHead(jr)
				st1 := alTail(jr)
				diffSids := xaAirRtDiffSidsLoop(preSids, thenEndVals, elseEndVals, nil)
				thenArgs := xaAirRtSidsOps(diffSids, thenEndVals, nil)
				elseArgs := xaAirRtSidsOps(diffSids, elseEndVals, nil)
				st2 := xaAirRtCloseWithJump(joinB, elseArgs, st1)
				nfblks := xaAirRtPatchLastJump(xaAirRtStFblks(st2), thenEndB, joinB, thenArgs)
				st3 := xaAirRtStSetBlk(st2, nil, nil, nil, nil, nil, nfblks)
				jpr := xaAirRtMkBlkParams(diffSids, "jp_", xaAirRtStStys(st3), st3, nil, thenEndVals)
				return xaAirRtApplyKUnit(
					krem,
					xaAirRtOpenBlk(joinB, nth(0, jpr), nil, xaAirRtStSetSvals(nth(2, jpr), nth(1, jpr))),
				)
			}
		} else if alEq(kt, alSym("k-cond-next")) {
			midB := nth(1, k)
			restE := nth(2, k)
			tb := nth(3, k)
			targs := nth(4, k)
			fb := nth(5, k)
			fargs := nth(6, k)
			return xaAirRtStepCond(restE, tb, targs, fb, fargs, krem, xaAirRtOpenBlk(midB, nil, nil, st))
		} else if alEq(kt, alSym("k-if-enter")) {
			thenS := nth(1, k)
			elseS := nth(2, k)
			hasElse := nth(3, k)
			preSids := nth(4, k)
			preVals := nth(5, k)
			thenB := nth(6, k)
			elseB := nth(7, k)
			return xaAirRtStep(
				[]any{alSym("stmt"), thenS},
				alCons([]any{alSym("k-if-then"), elseS, hasElse, preSids, preVals, thenB, elseB}, krem),
				xaAirRtOpenBlk(thenB, nil, nil, st),
			)
		} else if alEq(kt, alSym("k-if-expr-enter")) {
			thenE := nth(1, k)
			elseE := nth(2, k)
			preSids := nth(3, k)
			preVals := nth(4, k)
			thenB := nth(5, k)
			elseB := nth(6, k)
			return xaAirRtStep(
				[]any{alSym("expr"), thenE},
				alCons([]any{alSym("k-if-expr-then"), elseE, elseB, preSids, preVals}, krem),
				xaAirRtOpenBlk(thenB, nil, nil, st),
			)
		} else if alEq(kt, alSym("k-while-enter")) {
			hdrB := nth(1, k)
			bodyB := nth(2, k)
			afterB := nth(3, k)
			mutSids := nth(4, k)
			afterParams := nth(5, k)
			afterSvals := nth(6, k)
			savedLoops := nth(7, k)
			body := nth(8, k)
			hasBrk := nth(9, k)
			loopRec := []any{hdrB, afterB, mutSids}
			st2 := xaAirRtOpenBlk(bodyB, nil, nil, xaAirRtStSetLoops(st, alCons(loopRec, savedLoops)))
			return xaAirRtStep(
				[]any{alSym("stmt"), alCons(alSym("progn"), body)},
				alCons([]any{
					alSym("k-while-body-end"),
					hdrB,
					afterB,
					mutSids,
					afterParams,
					afterSvals,
					savedLoops,
					hasBrk,
				}, krem),
				st2,
			)
		} else if alEq(kt, alSym("k-while-body-end")) {
			hdrB := nth(1, k)
			afterB := nth(2, k)
			mutSids := nth(3, k)
			afterParams := nth(4, k)
			afterSvals := nth(5, k)
			savedLoops := nth(6, k)
			hasBrk := nth(7, k)
			st0 := xaAirRtStSetLoops(st, savedLoops)
			st1 := func() any { if alTruthy(xaAirRtStOpenP(st0)) { return xaAirRtCloseWithJump(hdrB, xaAirRtSidsOps(mutSids, xaAirRtStSvals(st0), nil), st0) }; return st0 }()
			if alTruthy(hasBrk) {
				return xaAirRtApplyKUnit(
					krem,
					xaAirRtOpenBlk(afterB, afterParams, nil, xaAirRtStSetSvals(st1, afterSvals)),
				)
			} else {
				return xaAirRtApplyKUnit(krem, st1)
			}
		} else {
			panic("xa-air-rt: unexpected unit kont")
		}
	}
}

// Resumes value-receiving continuations for argument evaluation, n-ary folds, short-circuit logic, set!, let, if, and while.
func xaAirRtApplyKVal(valPair any, kstk any, st any) any {
	k := alHead(kstk)
	krem := alTail(kstk)
	kt := alHead(k)
	op := alHead(valPair)
	ty := alTail(valPair)
	if alEq(kt, alSym("k-args")) {
		fnKind := nth(1, k)
		extra := nth(2, k)
		remExprs := nth(3, k)
		accPairs := alCons(valPair, nth(4, k))
		isStmt := nth(5, k)
		if pairp(remExprs) {
			return xaAirRtStep(
				[]any{alSym("expr"), alHead(remExprs)},
				alCons([]any{alSym("k-args"), fnKind, extra, alTail(remExprs), accPairs, isStmt}, krem),
				st,
			)
		} else {
			vals := reverse(accPairs)
			if alTruthy(isStmt) {
				return xaAirRtApplyKUnit(krem, xaAirRtFinishStmtCall(fnKind, extra, vals, st))
			} else {
				res := xaAirRtFinishExprCall(fnKind, extra, vals, st)
				return xaAirRtApplyKVal(alHead(res), krem, alTail(res))
			}
		}
	} else if alEq(kt, alSym("k-fold")) {
		airOp := nth(1, k)
		outTy := nth(2, k)
		remExprs := nth(3, k)
		prevPair := nth(4, k)
		res := func() any { if (prevPair == nil) { return alCons(valPair, st) }; return xaAirRtEmit1("fl_", outTy, airOp, []any{alHead(prevPair), op}, st) }()
		if pairp(remExprs) {
			return xaAirRtStep(
				[]any{alSym("expr"), alHead(remExprs)},
				alCons([]any{alSym("k-fold"), airOp, outTy, alTail(remExprs), alHead(res)}, krem),
				alTail(res),
			)
		} else {
			return xaAirRtApplyKVal(alHead(res), krem, alTail(res))
		}
	} else if alEq(kt, alSym("k-and-first")) {
		remExprs := nth(1, k)
		if (remExprs == nil) {
			return xaAirRtApplyKVal(valPair, krem, st)
		} else if alEqual(ty, "b1") {
			brt := xaAirRtFreshBlk("andt_", st)
			tb := alHead(brt)
			brj := xaAirRtFreshBlk("andj_", alTail(brt))
			jb := alHead(brj)
			__th_1 := brj
			__th_2 := alTail(__th_1)
			__th_3 := xaAirRtCloseBlk(
				xaAirMkTerm(
					"br",
					[]any{op, []any{alSym("blk-ref"), tb, nil}, []any{alSym("blk-ref"), jb, []any{op}}},
					nil,
					nil,
				),
				__th_2,
			)
			__th_4 := xaAirRtOpenBlk(tb, nil, nil, __th_3)
			return xaAirRtStep(
				[]any{alSym("expr"), alHead(remExprs)},
				alCons([]any{alSym("k-logic-rest"), alSym("and"), alTail(remExprs), jb}, krem),
				__th_4,
			)
		} else {
			return xaAirRtStep(
				[]any{alSym("expr"), alHead(remExprs)},
				alCons([]any{alSym("k-fold"), "l.and", ty, alTail(remExprs), valPair}, krem),
				st,
			)
		}
	} else if alEq(kt, alSym("k-or-first")) {
		remExprs := nth(1, k)
		if (remExprs == nil) {
			return xaAirRtApplyKVal(valPair, krem, st)
		} else if alEqual(ty, "b1") {
			brf := xaAirRtFreshBlk("orf_", st)
			fb := alHead(brf)
			brj := xaAirRtFreshBlk("orj_", alTail(brf))
			jb := alHead(brj)
			__th_1 := brj
			__th_2 := alTail(__th_1)
			__th_3 := xaAirRtCloseBlk(
				xaAirMkTerm(
					"br",
					[]any{op, []any{alSym("blk-ref"), jb, []any{op}}, []any{alSym("blk-ref"), fb, nil}},
					nil,
					nil,
				),
				__th_2,
			)
			__th_4 := xaAirRtOpenBlk(fb, nil, nil, __th_3)
			return xaAirRtStep(
				[]any{alSym("expr"), alHead(remExprs)},
				alCons([]any{alSym("k-logic-rest"), alSym("or"), alTail(remExprs), jb}, krem),
				__th_4,
			)
		} else {
			return xaAirRtStep(
				[]any{alSym("expr"), alHead(remExprs)},
				alCons([]any{alSym("k-fold"), "l.or", ty, alTail(remExprs), valPair}, krem),
				st,
			)
		}
	} else if alEq(kt, alSym("k-logic-rest")) {
		lkind := nth(1, k)
		remExprs := nth(2, k)
		jb := nth(3, k)
		if (remExprs == nil) {
			vr := xaAirRtFreshVal("lg_", st)
			vn := alHead(vr)
			__th_1 := xaAirRtCloseWithJump(jb, []any{op}, alTail(vr))
			__th_2 := xaAirRtOpenBlk(jb, []any{[]any{vn, "b1", nil}}, nil, __th_1)
			return xaAirRtApplyKVal(alCons([]any{alSym("var"), vn}, "b1"), krem, __th_2)
		} else {
			brn := xaAirRtFreshBlk("lgn_", st)
			nb := alHead(brn)
			st1 := alTail(brn)
			tref := func() any { if alEq(lkind, alSym("and")) { return []any{alSym("blk-ref"), nb, nil} }; return []any{alSym("blk-ref"), jb, []any{op}} }()
			fref := func() any { if alEq(lkind, alSym("and")) { return []any{alSym("blk-ref"), jb, []any{op}} }; return []any{alSym("blk-ref"), nb, nil} }()
			__th_1 := st1
			__th_2 := xaAirRtCloseBlk(xaAirMkTerm("br", []any{op, tref, fref}, nil, nil), __th_1)
			__th_3 := xaAirRtOpenBlk(nb, nil, nil, __th_2)
			return xaAirRtStep(
				[]any{alSym("expr"), alHead(remExprs)},
				alCons([]any{alSym("k-logic-rest"), lkind, alTail(remExprs), jb}, krem),
				__th_3,
			)
		}
	} else if alEq(kt, alSym("k-set")) {
		nm := nth(1, k)
		h := xaSbGet(nm, xaAirRtStEnv(st))
		sid := func() any { if (h == nil) { return func() any { panic(alCat("xa-air-rt: set! unbound ", nm)) }() }; return alTail(h) }()
		st1 := xaAirRtStSetSvals(st, xaSbPut(sid, op, xaAirRtStSvals(st)))
		return xaAirRtApplyKUnit(krem, st1)
	} else if alEq(kt, alSym("k-let-step")) {
		isSeq := nth(1, k)
		remBs := nth(2, k)
		doneBs := alCons([]any{nth(7, k), nth(8, k), op}, nth(3, k))
		body := nth(4, k)
		savedEnv := nth(5, k)
		savedAsids := nth(6, k)
		st1 := func() any { if alTruthy(isSeq) { return xaAirRtBindSlot(nth(7, k), nth(8, k), op, st) }; return st }()
		if pairp(remBs) {
			nb := alHead(remBs)
			nnm := xaAirIdentStr(nth(0, nb))
			nty := xaAirRtParseTy(nth(1, nb))
			return xaAirRtStep(
				[]any{alSym("expr"), nth(2, nb)},
				alCons([]any{alSym("k-let-step"), isSeq, alTail(remBs), doneBs, body, savedEnv, savedAsids, nnm, nty}, krem),
				st1,
			)
		} else {
			st2 := func() any { if alTruthy(isSeq) { return st1 }; return xaAirRtBindListSlots(reverse(doneBs), st1) }()
			return xaAirRtStep(
				[]any{alSym("stmt"), alCons(alSym("progn"), body)},
				alCons([]any{alSym("k-let-end"), savedEnv, savedAsids}, krem),
				st2,
			)
		}
	} else if alEq(kt, alSym("k-br-cond")) {
		tb := nth(1, k)
		targs := nth(2, k)
		fb := nth(3, k)
		fargs := nth(4, k)
		return xaAirRtApplyKUnit(
			krem,
			xaAirRtCloseBlk(
				xaAirMkTerm(
					"br",
					[]any{op, []any{alSym("blk-ref"), tb, targs}, []any{alSym("blk-ref"), fb, fargs}},
					nil,
					nil,
				),
				st,
			),
		)
	} else if alEq(kt, alSym("k-if-expr-then")) {
		elseE := nth(1, k)
		elseB := nth(2, k)
		preSids := nth(3, k)
		preVals := nth(4, k)
		thenEndB := xaAirRtStBname(st)
		thenEndVals := xaAirRtStSvals(st)
		st0 := xaAirRtCloseWithJump("__pending__", nil, st)
		st1 := xaAirRtOpenBlk(elseB, nil, nil, xaAirRtStSetSvals(st0, preVals))
		return xaAirRtStep(
			[]any{alSym("expr"), elseE},
			alCons([]any{alSym("k-if-expr-else"), preSids, preVals, thenEndB, thenEndVals, valPair}, krem),
			st1,
		)
	} else if alEq(kt, alSym("k-if-expr-else")) {
		preSids := nth(1, k)
		preVals := nth(2, k)
		thenEndB := nth(3, k)
		thenEndVals := nth(4, k)
		thenPair := nth(5, k)
		thenOp := alHead(thenPair)
		rty := alTail(thenPair)
		jr := xaAirRtFreshBlk("iej_", st)
		joinB := alHead(jr)
		st1 := alTail(jr)
		diffSids := xaAirRtDiffSidsLoop(preSids, thenEndVals, xaAirRtStSvals(st1), nil)
		thenArgs := alCons(thenOp, xaAirRtSidsOps(diffSids, thenEndVals, nil))
		elseArgs := alCons(op, xaAirRtSidsOps(diffSids, xaAirRtStSvals(st1), nil))
		st2 := xaAirRtCloseWithJump(joinB, elseArgs, st1)
		nfblks := xaAirRtPatchLastJump(xaAirRtStFblks(st2), thenEndB, joinB, thenArgs)
		st3 := xaAirRtStSetBlk(st2, nil, nil, nil, nil, nil, nfblks)
		vr := xaAirRtFreshVal("ie_", st3)
		rvn := alHead(vr)
		jpr := xaAirRtMkBlkParams(diffSids, "jep_", xaAirRtStStys(alTail(vr)), alTail(vr), nil, thenEndVals)
		jparams := alCons([]any{rvn, rty, nil}, nth(0, jpr))
		st4 := xaAirRtOpenBlk(joinB, jparams, nil, xaAirRtStSetSvals(nth(2, jpr), nth(1, jpr)))
		return xaAirRtApplyKVal(alCons([]any{alSym("var"), rvn}, rty), krem, st4)
	} else {
		panic("xa-air-rt: unexpected val kont")
	}
}

// Commits a batch of evaluated (name ty operand) bindings into the lexical environment (parallel let / let-mv).
func xaAirRtBindListSlots(items any, st any) any {
	if (items == nil) {
		return st
	} else {
		it := alHead(items)
		return xaAirRtBindListSlots(alTail(items), xaAirRtBindSlot(nth(0, it), nth(1, it), nth(2, it), st))
	}
}

// Evaluates an argument expression list left-to-right in CPS before finalizing a statement or expression call.
func xaAirRtEvalArgs(kind any, extra any, exprs any, isStmt any, kstk any, st any) any {
	if (exprs == nil) {
		if alTruthy(isStmt) {
			return xaAirRtApplyKUnit(kstk, xaAirRtFinishStmtCall(kind, extra, nil, st))
		} else {
			res := xaAirRtFinishExprCall(kind, extra, nil, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		}
	} else {
		return xaAirRtStep(
			[]any{alSym("expr"), alHead(exprs)},
			alCons([]any{alSym("k-args"), kind, extra, alTail(exprs), nil, isStmt}, kstk),
			st,
		)
	}
}

// Lowers one value-producing Alien-S v2 expression (literals, vars, TC/heap regs, ALU, loads, calls, if-expr) via CPS.
func xaAirRtStepExpr(form any, kstk any, st any) any {
	if f64p(form) {
		return xaAirRtApplyKVal(alCons([]any{alSym("imm-f"), f64ToStr(form)}, "f64"), kstk, st)
	} else if numberp(form) {
		return xaAirRtApplyKVal(alCons([]any{alSym("imm-i"), form}, "i64"), kstk, st)
	} else if symbolp(form) {
		nm := symbolToString(form)
		res := xaAirRtEvalVar(nm, st)
		return xaAirRtApplyKVal(res, kstk, st)
	} else if stringp(form) {
		res := xaAirRtEmit1("cs_", "val", "h.const", []any{[]any{alSym("imm-str"), form}}, st)
		return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
	} else if (!(pairp(form) && alTruthy(xaAirProperListP(form)))) {
		panic("xa-air-rt: invalid expr")
	} else {
		hd := xaAirRtKwStr(alHead(form))
		if alEqual(hd, "nil") {
			res := xaAirRtEmit1("cn_", "val", "h.const", []any{[]any{alSym("imm-nil")}}, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "true") {
			res := xaAirRtEmit1("ct_", "val", "h.const", []any{[]any{alSym("imm-t")}}, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "f") {
			fr := xaAirParseOperandF(nth(1, form))
			if alTruthy(xaAirErrP(fr)) {
				panic(alTail(fr))
			} else {
				return xaAirRtApplyKVal(alCons(alTail(fr), "f64"), kstk, st)
			}
		} else if alEqual(hd, "arch-id") {
			aid := func() any { if alTruthy(xaAirRtInListP("aarch64", xaAirRtTargetChain(xaAirRtStTarget(st)))) { return 1 }; return 0 }()
			return xaAirRtApplyKVal(alCons([]any{alSym("imm-i"), aid}, "i64"), kstk, st)
		} else if alEqual(hd, "alloca") {
			sz := nth(1, form)
			if (numberp(sz) && (!f64p(sz))) {
				return xaAirRtEvalArgs(alSym("alloca"), nil, []any{sz}, nil, kstk, st)
			} else {
				panic("xa-air-rt: alloca size must be integer constant")
			}
		} else if alEqual(hd, "sym") {
			sn := xaAirRtLblStr(nth(1, form))
			res := xaAirRtEmit1("cs_", "val", "h.const", []any{[]any{alSym("imm-sym"), sn}}, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "data") {
			dn := xaAirRtLblStr(nth(1, form))
			res := xaAirRtEmit1("cd_", "val", "h.const", []any{[]any{alSym("imm-data"), dn}}, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "hp-get") {
			res := xaAirRtEmit1("hp_", "i64", "l.hp.get", nil, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "hl-get") {
			res := xaAirRtEmit1("hl_", "i64", "l.hl.get", nil, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "fp-get") {
			res := xaAirRtEmit1("fp_", "i64", "l.fp.get", nil, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "cycles") {
			res := xaAirRtEmit1("cy_", "i64", "l.cycles", nil, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "clo-self") {
			res := xaAirRtEmit1("cs_", "val", "l.clo.self", nil, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "sym-addr") {
			lbl := xaAirRtLblStr(nth(1, form))
			res := xaAirRtEmit1("sa_", "i64", "l.sym.addr", []any{[]any{alSym("imm-sym"), lbl}}, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "tc-load") {
			sname := xaAirRtKwStr(nth(1, form))
			sty := xaAirRtTcSlotTy(sname)
			res := xaAirRtEmit1(
				"tc_",
				sty,
				"l.tc.load",
				[]any{[]any{alSym("imm-type"), sty}, []any{alSym("imm-sym"), sname}},
				st,
			)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if (alEqual(hd, "val->i64") ||
			alEqual(hd, "i64->val") ||
			alEqual(hd, "ptr->i64") ||
			alEqual(hd, "i64->ptr") ||
			alEqual(hd, "fix-word") ||
			alEqual(hd, "neg") ||
			alEqual(hd, "not") ||
			alEqual(hd, "fsqrt") ||
			alEqual(hd, "i64->f64") ||
			alEqual(hd, "f64->i64") ||
			alEqual(hd, "f32->f64") ||
			alEqual(hd, "f64->f32") ||
			alEqual(hd, "popcnt") ||
			alEqual(hd, "clz") ||
			alEqual(hd, "ctz") ||
			alEqual(hd, "bswap32") ||
			alEqual(hd, "bswap64")) {
			return xaAirRtEvalArgs(alSym("unop"), hd, []any{nth(1, form)}, nil, kstk, st)
		} else if alEqual(hd, "f64->bits") {
			return xaAirRtEvalArgs(
				alSym("ty-unop"),
				alCons("l.bitcast", "i64"),
				[]any{nth(1, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "bits->f64") {
			return xaAirRtEvalArgs(
				alSym("ty-unop"),
				alCons("l.bitcast", "f64"),
				[]any{nth(1, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "f32->bits") {
			return xaAirRtEvalArgs(
				alSym("ty-unop"),
				alCons("l.bitcast", "i32"),
				[]any{nth(1, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "bits->f32") {
			return xaAirRtEvalArgs(
				alSym("ty-unop"),
				alCons("l.bitcast", "f32"),
				[]any{nth(1, form)},
				nil,
				kstk,
				st,
			)
		} else if (alEqual(hd, "zext") || alEqual(hd, "sext") || alEqual(hd, "trunc")) {
			mty := xaAirRtParseTy(nth(1, form))
			aop := alCat("l.", hd)
			return xaAirRtEvalArgs(alSym("ty-unop"), alCons(aop, mty), []any{nth(2, form)}, nil, kstk, st)
		} else if (alEqual(hd, "-") && alEqual(xaListLen(form), 2)) {
			return xaAirRtEvalArgs(alSym("unop"), "neg", []any{nth(1, form)}, nil, kstk, st)
		} else if alEqual(hd, "and") {
			if (alTail(form) == nil) {
				res := xaAirRtEmit1("tr_", "b1", "l.eq", []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}}, st)
				return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
			} else {
				return xaAirRtStep(
					[]any{alSym("expr"), nth(1, form)},
					alCons([]any{alSym("k-and-first"), alTail(alTail(form))}, kstk),
					st,
				)
			}
		} else if alEqual(hd, "or") {
			if (alTail(form) == nil) {
				res := xaAirRtEmit1("fl_", "b1", "l.eq", []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 1}}, st)
				return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
			} else {
				return xaAirRtStep(
					[]any{alSym("expr"), nth(1, form)},
					alCons([]any{alSym("k-or-first"), alTail(alTail(form))}, kstk),
					st,
				)
			}
		} else if (!(xaAirRtBinAluOp(hd) == nil)) {
			aop := xaAirRtBinAluOp(hd)
			if (xaListLen(form) > 3) {
				return xaAirRtStep(
					[]any{alSym("expr"), nth(1, form)},
					alCons([]any{alSym("k-fold"), aop, "i64", alTail(alTail(form)), nil}, kstk),
					st,
				)
			} else {
				return xaAirRtEvalArgs(
					alSym("binop"),
					[]any{aop, "i64"},
					[]any{nth(1, form), nth(2, form)},
					nil,
					kstk,
					st,
				)
			}
		} else if (!(xaAirRtFbinOp(hd) == nil)) {
			fpair := xaAirRtFbinOp(hd)
			if (xaListLen(form) > 3) {
				return xaAirRtStep(
					[]any{alSym("expr"), nth(1, form)},
					alCons([]any{alSym("k-fold"), nth(0, fpair), nth(1, fpair), alTail(alTail(form)), nil}, kstk),
					st,
				)
			} else {
				return xaAirRtEvalArgs(alSym("binop"), fpair, []any{nth(1, form), nth(2, form)}, nil, kstk, st)
			}
		} else if (!(xaAirRtCmpOp(hd) == nil)) {
			return xaAirRtEvalArgs(
				alSym("binop"),
				[]any{xaAirRtCmpOp(hd), "b1"},
				[]any{nth(1, form), nth(2, form)},
				nil,
				kstk,
				st,
			)
		} else if (!(xaAirRtFcmpOp(hd) == nil)) {
			return xaAirRtEvalArgs(
				alSym("fcmp"),
				xaAirRtFcmpOp(hd),
				[]any{nth(1, form), nth(2, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "rotr32") {
			return xaAirRtEvalArgs(alSym("rotr32"), nil, []any{nth(1, form), nth(2, form)}, nil, kstk, st)
		} else if alEqual(hd, "mulh") {
			return xaAirRtEvalArgs(
				alSym("binop"),
				[]any{"l.mulh", "i64"},
				[]any{nth(1, form), nth(2, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "umulh") {
			return xaAirRtEvalArgs(
				alSym("binop"),
				[]any{"l.umulh", "i64"},
				[]any{nth(1, form), nth(2, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "ptr+") {
			return xaAirRtEvalArgs(alSym("ptr+"), nil, []any{nth(1, form), nth(2, form)}, nil, kstk, st)
		} else if alEqual(hd, "select") {
			if (alEqual(xaListLen(form), 4) &&
				alTruthy(xaAirRtB1ExprP(nth(1, form))) &&
				alTruthy(xaAirRtIntLitP(nth(2, form))) &&
				alTruthy(xaAirRtIntLitP(nth(3, form))) &&
				(nth(2, form) == 1) &&
				(nth(3, form) == 0)) {
				return xaAirRtEvalArgs(alSym("ty-unop"), alCons("l.zext", "i64"), []any{nth(1, form)}, nil, kstk, st)
			} else {
				return xaAirRtEvalArgs(
					alSym("select"),
					nil,
					[]any{nth(1, form), nth(2, form), nth(3, form)},
					nil,
					kstk,
					st,
				)
			}
		} else if alEqual(hd, "fma") {
			return xaAirRtEvalArgs(
				alSym("fma"),
				"f64",
				[]any{nth(1, form), nth(2, form), nth(3, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "f32-fma") {
			return xaAirRtEvalArgs(
				alSym("fma"),
				"f32",
				[]any{nth(1, form), nth(2, form), nth(3, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "if") {
			ce := nth(1, form)
			te := nth(2, form)
			ee := nth(3, form)
			if (alTruthy(xaAirRtIntLitP(te)) &&
				alTruthy(xaAirRtIntLitP(ee)) &&
				(te == 1) &&
				(ee == 0) &&
				pairp(ce) &&
				alTruthy(xaAirProperListP(ce)) &&
				((!(xaAirRtCmpOp(xaAirRtKwStr(alHead(ce))) == nil)) ||
					(!(xaAirRtFcmpOp(xaAirRtKwStr(alHead(ce))) == nil)))) {
				return xaAirRtEvalArgs(alSym("ty-unop"), alCons("l.zext", "i64"), []any{ce}, nil, kstk, st)
			} else {
				preSids := xaAirRtStAsids(st)
				preVals := xaAirRtStSvals(st)
				brt := xaAirRtFreshBlk("iet_", st)
				thenB := alHead(brt)
				bre := xaAirRtFreshBlk("iee_", alTail(brt))
				elseB := alHead(bre)
				return xaAirRtStepCond(
					ce,
					thenB,
					nil,
					elseB,
					nil,
					alCons([]any{alSym("k-if-expr-enter"), te, ee, preSids, preVals, thenB, elseB}, kstk),
					alTail(bre),
				)
			}
		} else if alEqual(hd, "xa-s-byte-at") {
			return xaAirRtEvalArgs(
				alSym("s-byte-at"),
				xaAirRtKwStr(nth(1, form)),
				alTail(alTail(form)),
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "xa-s-load-u64") {
			return xaAirRtEvalArgs(
				alSym("s-load-u64"),
				xaAirRtKwStr(nth(1, form)),
				alTail(alTail(form)),
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "load") {
			mty := xaAirRtParseTy(nth(1, form))
			fm := xaAirRtFoldMem(mty, nth(2, form), nth(3, form))
			if alEq(alHead(fm), alSym("loadx")) {
				return xaAirRtEvalArgs(
					alSym("loadx"),
					[]any{mty, nth(3, fm), nth(4, fm)},
					[]any{nth(1, fm), nth(2, fm)},
					nil,
					kstk,
					st,
				)
			} else {
				return xaAirRtEvalArgs(alSym("load"), mty, []any{nth(1, fm), nth(2, fm)}, nil, kstk, st)
			}
		} else if alEqual(hd, "load-acq") {
			mty := xaAirRtParseTy(nth(1, form))
			return xaAirRtEvalArgs(alSym("load-acq"), mty, []any{nth(2, form), nth(3, form)}, nil, kstk, st)
		} else if alEqual(hd, "load-vol") {
			mty := xaAirRtParseTy(nth(1, form))
			return xaAirRtEvalArgs(alSym("load-vol"), mty, []any{nth(2, form), nth(3, form)}, nil, kstk, st)
		} else if alEqual(hd, "xadd") {
			mty := xaAirRtParseTy(nth(1, form))
			return xaAirRtEvalArgs(
				alSym("xadd"),
				mty,
				[]any{nth(2, form), nth(3, form), nth(4, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "xchg") {
			mty := xaAirRtParseTy(nth(1, form))
			return xaAirRtEvalArgs(
				alSym("xchg"),
				mty,
				[]any{nth(2, form), nth(3, form), nth(4, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "loadx") {
			mty := xaAirRtParseTy(nth(1, form))
			sc := nth(4, form)
			disp := nth(5, form)
			return xaAirRtEvalArgs(
				alSym("loadx"),
				[]any{mty, sc, disp},
				[]any{nth(2, form), nth(3, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "call") {
			return xaAirRtEvalArgs(
				alSym("call-expr"),
				xaAirRtLblStr(nth(1, form)),
				alTail(alTail(form)),
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "call-clo") {
			return xaAirRtEvalArgs(alSym("call-clo-expr"), nil, alTail(form), nil, kstk, st)
		} else if alEqual(hd, "call-rt") {
			return xaAirRtEvalArgs(
				alSym("call-rt-expr"),
				xaAirRtLblStr(nth(1, form)),
				alTail(alTail(form)),
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "call-ext") {
			return xaAirRtEvalArgs(
				alSym("call-ext-expr"),
				[]any{xaAirRtLblStr(nth(1, form)), nth(2, form), "i64"},
				alTail(alTail(alTail(form))),
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "call-ext-raw") {
			return xaAirRtEvalArgs(
				alSym("call-ext-raw-expr"),
				[]any{xaAirRtLblStr(nth(1, form)), nth(2, form), "i64"},
				alTail(alTail(alTail(form))),
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "call-ext-ty") {
			return xaAirRtEvalArgs(
				alSym("call-ext-expr"),
				[]any{xaAirRtLblStr(nth(2, form)), nth(3, form), xaAirRtParseTy(nth(1, form))},
				alTail(alTail(alTail(alTail(form)))),
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "call-ext-raw-ty") {
			return xaAirRtEvalArgs(
				alSym("call-ext-raw-expr"),
				[]any{xaAirRtLblStr(nth(2, form)), nth(3, form), xaAirRtParseTy(nth(1, form))},
				alTail(alTail(alTail(alTail(form)))),
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "sys") {
			return xaAirRtEvalArgs(
				alSym("sys-expr"),
				xaAirRtLblStr(nth(1, form)),
				alTail(alTail(form)),
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "vload") {
			return xaAirRtEvalArgs(
				alSym("vload"),
				xaAirRtParseTy(nth(1, form)),
				[]any{nth(2, form), nth(3, form)},
				nil,
				kstk,
				st,
			)
		} else if (alEqual(hd, "vadd") || alEqual(hd, "vmul") || alEqual(hd, "veq") || alEqual(hd, "vor")) {
			return xaAirRtEvalArgs(
				alSym("vbin"),
				func() any {
					if alEqual(hd, "vadd") {
						return "v.add"
					} else if alEqual(hd, "vmul") {
						return "v.mul"
					} else if alEqual(hd, "vor") {
						return "v.or"
					} else {
						return "v.cmpeq"
					}
				}(),
				[]any{nth(1, form), nth(2, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "vfma") {
			return xaAirRtEvalArgs(
				alSym("vfma"),
				nil,
				[]any{nth(1, form), nth(2, form), nth(3, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "vbcast") {
			return xaAirRtEvalArgs(
				alSym("vbcast"),
				xaAirRtParseTy(nth(1, form)),
				[]any{nth(2, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "vzero") {
			vty := xaAirRtParseTy(nth(1, form))
			chk := func() any { if alTruthy(xaAirVVecTypeP(vty)) { return true }; return func() any { panic("xa-air-rt: vzero expects (vec ELEM LANES)") }() }()
			z := func() any { if alTruthy(xaAirVFloatTypeP(nth(1, vty))) { return []any{alSym("imm-f"), "0.0"} }; return []any{alSym("imm-i"), 0} }()
			res := xaAirRtEmit1("vz_", vty, "v.broadcast", []any{[]any{alSym("imm-type"), vty}, z}, st)
			return xaAirRtApplyKVal(alHead(res), kstk, alTail(res))
		} else if alEqual(hd, "vmask") {
			return xaAirRtEvalArgs(alSym("vmask"), nil, []any{nth(1, form)}, nil, kstk, st)
		} else if alEqual(hd, "vred") {
			rop := func() any { if symbolp(nth(1, form)) { return symbolToString(nth(1, form)) }; return "" }()
			if (!(xaListLen(form) == 3)) {
				panic("xa-air-rt: vred expects (vred OP v)")
			} else if (!(alEqual(rop, "add") ||
				alEqual(rop, "mul") ||
				alEqual(rop, "min") ||
				alEqual(rop, "max") ||
				alEqual(rop, "and") ||
				alEqual(rop, "or") ||
				alEqual(rop, "xor"))) {
				panic("xa-air-rt: vred op must be add, mul, min, max, and, or or xor")
			} else {
				return xaAirRtEvalArgs(alSym("vred"), rop, []any{nth(2, form)}, nil, kstk, st)
			}
		} else if alEqual(hd, "vwiden") {
			return xaAirRtEvalArgs(
				alSym("vwiden"),
				xaAirRtParseTy(nth(1, form)),
				[]any{nth(2, form)},
				nil,
				kstk,
				st,
			)
		} else if alEqual(hd, "vget") {
			k := nth(3, form)
			if (!(numberp(k) && (k >= 0) && (k < 64))) {
				panic("xa-air-rt: vget lane/half index must be a literal 0..63")
			} else {
				return xaAirRtEvalArgs(
					alSym("vget"),
					alCons(xaAirRtParseTy(nth(1, form)), k),
					[]any{nth(2, form)},
					nil,
					kstk,
					st,
				)
			}
		} else {
			panic(alCat("xa-air-rt: unsupported expr op ", func() any { if stringp(hd) { return hd }; return formatSexp(form) }()))
		}
	}
}

// Lowers one Alien-S v2 statement (progn, let/let*/let-mv, set!, if/when/unless, while/break/continue, stores, ret/tailcall, impl).
func xaAirRtStepStmt(form any, kstk any, st any) any {
	if (!(pairp(form) && alTruthy(xaAirProperListP(form)))) {
		panic("xa-air-rt: invalid stmt")
	} else {
		hd := xaAirRtKwStr(alHead(form))
		if alEqual(hd, "progn") {
			return xaAirRtApplyKUnit(alCons([]any{alSym("k-seq"), alTail(form)}, kstk), st)
		} else if (alEqual(hd, "let") || alEqual(hd, "let*")) {
			isSeq := alEqual(hd, "let*")
			bs := nth(1, form)
			body := alTail(alTail(form))
			savedEnv := xaAirRtStEnv(st)
			savedAsids := xaAirRtStAsids(st)
			if (bs == nil) {
				return xaAirRtStep([]any{alSym("stmt"), alCons(alSym("progn"), body)}, kstk, st)
			} else {
				b0 := alHead(bs)
				nm0 := xaAirIdentStr(nth(0, b0))
				ty0 := xaAirRtParseTy(nth(1, b0))
				return xaAirRtStep(
					[]any{alSym("expr"), nth(2, b0)},
					alCons([]any{alSym("k-let-step"), isSeq, alTail(bs), nil, body, savedEnv, savedAsids, nm0, ty0}, kstk),
					st,
				)
			}
		} else if alEqual(hd, "let-mv") {
			bs := xaAirRtParseMvBindings(nth(1, form), nil)
			expr := nth(2, form)
			body := alTail(alTail(alTail(form)))
			savedEnv := xaAirRtStEnv(st)
			savedAsids := xaAirRtStAsids(st)
			kstk1 := alCons([]any{alSym("k-seq"), body}, alCons([]any{alSym("k-let-end"), savedEnv, savedAsids}, kstk))
			ehd := func() any { if (pairp(expr) && alTruthy(xaAirProperListP(expr))) { return xaAirRtKwStr(alHead(expr)) }; return func() any { panic("xa-air-rt: let-mv expr must be a form") }() }()
			if alEqual(ehd, "add-ovf") {
				return xaAirRtEvalArgs(
					alSym("let-mv"),
					[]any{bs, "l.add.ovf", nil, nil},
					[]any{nth(1, expr), nth(2, expr)},
					true,
					kstk1,
					st,
				)
			} else if alEqual(ehd, "sub-ovf") {
				return xaAirRtEvalArgs(
					alSym("let-mv"),
					[]any{bs, "l.sub.ovf", nil, nil},
					[]any{nth(1, expr), nth(2, expr)},
					true,
					kstk1,
					st,
				)
			} else if alEqual(ehd, "mul-ovf") {
				return xaAirRtEvalArgs(
					alSym("let-mv"),
					[]any{bs, "l.mul.ovf", nil, nil},
					[]any{nth(1, expr), nth(2, expr)},
					true,
					kstk1,
					st,
				)
			} else if alEqual(ehd, "cas") {
				mty := xaAirRtParseTy(nth(1, expr))
				return xaAirRtEvalArgs(
					alSym("let-mv"),
					[]any{bs, "l.cas", mty, []any{[]any{"ord", "sc"}}},
					[]any{nth(2, expr), nth(3, expr), nth(4, expr), nth(5, expr)},
					true,
					kstk1,
					st,
				)
			} else if alEqual(ehd, "call") {
				return xaAirRtEvalArgs(
					alSym("let-mv-call"),
					[]any{bs, xaAirRtLblStr(nth(1, expr))},
					alTail(alTail(expr)),
					true,
					kstk1,
					st,
				)
			} else if alEqual(ehd, "call-clo") {
				return xaAirRtEvalArgs(alSym("let-mv-clo"), []any{bs}, alTail(expr), true, kstk1, st)
			} else {
				panic(alCat("xa-air-rt: unsupported let-mv expr ", func() any { if stringp(ehd) { return ehd }; return formatSexp(expr) }()))
			}
		} else if alEqual(hd, "set!") {
			nm := xaAirIdentStr(nth(1, form))
			return xaAirRtStep([]any{alSym("expr"), nth(2, form)}, alCons([]any{alSym("k-set"), nm}, kstk), st)
		} else if alEqual(hd, "if") {
			n := xaListLen(form)
			condE := nth(1, form)
			thenS := nth(2, form)
			hasElse := (n >= 4)
			elseS := func() any { if alTruthy(hasElse) { return nth(3, form) }; return nil }()
			preSids := xaAirRtStAsids(st)
			preVals := xaAirRtStSvals(st)
			brt := xaAirRtFreshBlk("ift_", st)
			thenB := alHead(brt)
			bre := xaAirRtFreshBlk("ife_", alTail(brt))
			elseB := alHead(bre)
			return xaAirRtStepCond(
				condE,
				thenB,
				nil,
				elseB,
				nil,
				alCons([]any{alSym("k-if-enter"), thenS, elseS, hasElse, preSids, preVals, thenB, elseB}, kstk),
				alTail(bre),
			)
		} else if alEqual(hd, "when") {
			return xaAirRtStepStmt(
				[]any{alSym("if"), nth(1, form), alCons(alSym("progn"), alTail(alTail(form)))},
				kstk,
				st,
			)
		} else if alEqual(hd, "unless") {
			return xaAirRtStepStmt(
				[]any{
					alSym("if"),
					[]any{alSym("not"), nth(1, form)},
					alCons(alSym("progn"), alTail(alTail(form))),
				},
				kstk,
				st,
			)
		} else if alEqual(hd, "while") {
			condE := nth(1, form)
			body := alTail(alTail(form))
			env := xaAirRtStEnv(st)
			mutSids := xaAirRtScanMutLoop(xaAirRtPushForms(body, env, nil), nil, nil)
			preVals := xaAirRtStSvals(st)
			stys := xaAirRtStStys(st)
			initArgs := xaAirRtSidsOps(mutSids, preVals, nil)
			isInf := xaAirRtConstTrueP(condE)
			hasBrk := func() any { if alTruthy(isInf) { return xaAirRtScanBreakLoop(body, xaAirRtStTarget(st)) }; return true }()
			brh := xaAirRtFreshBlk("wh_", st)
			hdrB := alHead(brh)
			brb := func() any { if alTruthy(isInf) { return alCons(hdrB, alTail(brh)) }; return xaAirRtFreshBlk("wb_", alTail(brh)) }()
			bodyB := alHead(brb)
			bra := xaAirRtFreshBlk("wa_", alTail(brb))
			afterB := alHead(bra)
			st1 := xaAirRtCloseWithJump(hdrB, initArgs, alTail(bra))
			hpr := xaAirRtMkBlkParams(mutSids, "whp_", stys, st1, nil, preVals)
			hdrParams := nth(0, hpr)
			hdrSvals := nth(1, hpr)
			hdrOps := xaAirRtSidsOps(mutSids, hdrSvals, nil)
			apr := xaAirRtMkBlkParams(mutSids, "wap_", stys, nth(2, hpr), nil, preVals)
			afterParams := nth(0, apr)
			afterSvals := nth(1, apr)
			st2 := xaAirRtOpenBlk(hdrB, hdrParams, []any{"loop-header"}, xaAirRtStSetSvals(nth(2, apr), hdrSvals))
			savedLoops := xaAirRtStLoops(st2)
			if alTruthy(isInf) {
				loopRec := []any{hdrB, afterB, mutSids}
				st3 := xaAirRtStSetLoops(st2, alCons(loopRec, savedLoops))
				return xaAirRtStep(
					[]any{alSym("stmt"), alCons(alSym("progn"), body)},
					alCons([]any{
						alSym("k-while-body-end"),
						hdrB,
						afterB,
						mutSids,
						afterParams,
						afterSvals,
						savedLoops,
						hasBrk,
					}, kstk),
					st3,
				)
			} else {
				return xaAirRtStepCond(
					condE,
					bodyB,
					nil,
					afterB,
					hdrOps,
					alCons([]any{
						alSym("k-while-enter"),
						hdrB,
						bodyB,
						afterB,
						mutSids,
						afterParams,
						afterSvals,
						savedLoops,
						body,
						true,
					}, kstk),
					st2,
				)
			}
		} else if alEqual(hd, "break") {
			loops := xaAirRtStLoops(st)
			if (loops == nil) {
				panic("xa-air-rt: break outside while")
			} else {
				lp := alHead(loops)
				afterB := nth(1, lp)
				mutSids := nth(2, lp)
				args := xaAirRtSidsOps(mutSids, xaAirRtStSvals(st), nil)
				return xaAirRtApplyKUnit(kstk, xaAirRtCloseWithJump(afterB, args, st))
			}
		} else if alEqual(hd, "continue") {
			loops := xaAirRtStLoops(st)
			if (loops == nil) {
				panic("xa-air-rt: continue outside while")
			} else {
				lp := alHead(loops)
				hdrB := nth(0, lp)
				mutSids := nth(2, lp)
				args := xaAirRtSidsOps(mutSids, xaAirRtStSvals(st), nil)
				return xaAirRtApplyKUnit(kstk, xaAirRtCloseWithJump(hdrB, args, st))
			}
		} else if alEqual(hd, "ret") {
			return xaAirRtEvalArgs(alSym("ret"), nil, alTail(form), true, kstk, st)
		} else if (alEqual(hd, "call") || alEqual(hd, "call-void")) {
			return xaAirRtEvalArgs(
				alSym("call-void"),
				xaAirRtLblStr(nth(1, form)),
				alTail(alTail(form)),
				true,
				kstk,
				st,
			)
		} else if (alEqual(hd, "call-ext") || alEqual(hd, "call-ext-void")) {
			return xaAirRtEvalArgs(
				alSym("call-ext-void"),
				[]any{xaAirRtLblStr(nth(1, form)), nth(2, form)},
				alTail(alTail(alTail(form))),
				true,
				kstk,
				st,
			)
		} else if (alEqual(hd, "call-ext-raw") || alEqual(hd, "call-ext-raw-void")) {
			return xaAirRtEvalArgs(
				alSym("call-ext-raw-void"),
				[]any{xaAirRtLblStr(nth(1, form)), nth(2, form)},
				alTail(alTail(alTail(form))),
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "call-clo") {
			return xaAirRtEvalArgs(alSym("call-clo-void"), nil, alTail(form), true, kstk, st)
		} else if alEqual(hd, "tailcall") {
			return xaAirRtEvalArgs(
				alSym("tailcall"),
				xaAirRtLblStr(nth(1, form)),
				alTail(alTail(form)),
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "tailcall-clo") {
			return xaAirRtEvalArgs(alSym("tailcall-clo"), nil, alTail(form), true, kstk, st)
		} else if alEqual(hd, "xa-s-byte-put") {
			return xaAirRtEvalArgs(
				alSym("s-byte-put"),
				xaAirRtKwStr(nth(1, form)),
				alTail(alTail(form)),
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "store") {
			mty := xaAirRtParseTy(nth(1, form))
			fm := xaAirRtFoldMem(mty, nth(2, form), nth(3, form))
			if alEq(alHead(fm), alSym("loadx")) {
				return xaAirRtEvalArgs(
					alSym("storex"),
					[]any{mty, nth(3, fm), nth(4, fm)},
					[]any{nth(1, fm), nth(2, fm), nth(4, form)},
					true,
					kstk,
					st,
				)
			} else {
				return xaAirRtEvalArgs(
					alSym("store"),
					mty,
					[]any{nth(1, fm), nth(2, fm), nth(4, form)},
					true,
					kstk,
					st,
				)
			}
		} else if alEqual(hd, "store-rel") {
			mty := xaAirRtParseTy(nth(1, form))
			return xaAirRtEvalArgs(
				alSym("store-rel"),
				mty,
				[]any{nth(2, form), nth(3, form), nth(4, form)},
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "xadd") {
			mty := xaAirRtParseTy(nth(1, form))
			return xaAirRtEvalArgs(
				alSym("xadd-void"),
				mty,
				[]any{nth(2, form), nth(3, form), nth(4, form)},
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "xchg") {
			mty := xaAirRtParseTy(nth(1, form))
			return xaAirRtEvalArgs(
				alSym("xchg-void"),
				mty,
				[]any{nth(2, form), nth(3, form), nth(4, form)},
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "fence") {
			ord := func() any { if pairp(alTail(form)) { return xaAirRtKwStr(nth(1, form)) }; return "sc" }()
			return xaAirRtApplyKUnit(kstk, xaAirRtEmit0Attrs("l.fence", nil, []any{[]any{"ord", ord}}, st))
		} else if alEqual(hd, "spin-hint") {
			return xaAirRtApplyKUnit(kstk, xaAirRtEmit0("l.spin-hint", nil, st))
		} else if alEqual(hd, "storex") {
			mty := xaAirRtParseTy(nth(1, form))
			sc := nth(4, form)
			disp := nth(5, form)
			return xaAirRtEvalArgs(
				alSym("storex"),
				[]any{mty, sc, disp},
				[]any{nth(2, form), nth(3, form), nth(6, form)},
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "tc-store") {
			return xaAirRtEvalArgs(
				alSym("tc-store"),
				xaAirRtKwStr(nth(1, form)),
				alTail(alTail(form)),
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "hp-set") {
			return xaAirRtEvalArgs(alSym("hp-set"), nil, []any{nth(1, form)}, true, kstk, st)
		} else if alEqual(hd, "hl-set") {
			return xaAirRtEvalArgs(alSym("hl-set"), nil, []any{nth(1, form)}, true, kstk, st)
		} else if alEqual(hd, "memcpy") {
			return xaAirRtEvalArgs(
				alSym("memcpy"),
				nil,
				[]any{nth(1, form), nth(2, form), nth(3, form)},
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "memset") {
			return xaAirRtEvalArgs(
				alSym("memset"),
				nil,
				[]any{nth(1, form), nth(2, form), nth(3, form)},
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "icache-flush") {
			return xaAirRtEvalArgs(alSym("icache-flush"), nil, []any{nth(1, form), nth(2, form)}, true, kstk, st)
		} else if alEqual(hd, "sys-void") {
			return xaAirRtEvalArgs(
				alSym("sys-void"),
				xaAirRtLblStr(nth(1, form)),
				alTail(alTail(form)),
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "trap") {
			tk := xaAirRtKwStr(nth(1, form))
			return xaAirRtApplyKUnit(
				kstk,
				xaAirRtCloseBlk(xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), tk}}, nil, nil), st),
			)
		} else if alEqual(hd, "impl") {
			branch := xaAirRtPickImpl(alTail(form), xaAirRtStTarget(st))
			if (branch == nil) {
				return xaAirRtApplyKUnit(kstk, st)
			} else {
				return xaAirRtStep([]any{alSym("stmt"), alCons(alSym("progn"), branch)}, kstk, st)
			}
		} else if alEqual(hd, "vstore") {
			return xaAirRtEvalArgs(
				alSym("vstore"),
				xaAirRtParseTy(nth(1, form)),
				[]any{nth(2, form), nth(3, form), nth(4, form)},
				true,
				kstk,
				st,
			)
		} else if alEqual(hd, "vzeroupper") {
			return xaAirRtApplyKUnit(kstk, xaAirRtEmit0("v.zeroupper", nil, st))
		} else {
			panic(alCat("xa-air-rt: unsupported stmt op ", hd))
		}
	}
}

// Reserves routine parameter names in the used-name map and binds their initial SSA slots before lowering the body.
func xaAirRtSeedParams(params any, st any) any {
	if (params == nil) {
		return st
	} else {
		p := alHead(params)
		nm := nth(0, p)
		ty := nth(1, p)
		__th_1 := st
		__th_2 := xaAirRtStUsed(__th_1)
		__th_3 := xaSbPut(nm, true, __th_2)
		__th_4 := xaAirRtStSetIds(st, xaAirRtStVid(st), xaAirRtStBid(st), __th_3)
		__th_5 := xaAirRtBindSlot(nm, ty, []any{alSym("var"), nm}, __th_4)
		return xaAirRtSeedParams(alTail(params), __th_5)
	}
}

// Lowers one Alien-S v2 (routine ...) form into a verified AIR-L function record using the module signature map.
func xaAirRtLowerRoutineSigs(form any, target any, sigMap any) any {
	hdr := xaAirRtParseRoutineHdr(form)
	fname := nth(0, hdr)
	params := nth(1, hdr)
	rets := nth(2, hdr)
	attrs := nth(3, hdr)
	body := nth(4, hdr)
	st0 := xaAirRtSeedParams(params, xaAirRtMkSt(target, sigMap, rets))
	st1 := xaAirRtOpenBlk("entry", params, nil, st0)
	st2 := xaAirRtStep([]any{alSym("stmt"), alCons(alSym("progn"), body)}, nil, st1)
	st3 := func() any { if alTruthy(xaAirRtStOpenP(st2)) { return func() any { if (rets == nil) { return xaAirRtCloseBlk(xaAirMkTerm("ret", nil, nil, nil), st2) }; return func() any { panic(alCat("xa-air-rt: missing ret in non-void routine ", fname)) }() }() }; return st2 }()
	rawBlks := reverse(xaAirRtStFblks(st3))
	bi := xaAirLBuildBlksLoop(rawBlks, 0, nil, nil, nil, map[any]any{}, nil, 0, map[any]any{})
	return xaAirMkFn(
		fname,
		params,
		rets,
		0,
		0,
		xaAirListToVec(nth(0, bi)),
		nth(1, bi),
		nth(2, bi),
		nth(3, bi),
		attrs,
	)
}

// Standalone entry point lowering a single Alien-S v2 routine with default trampoline signatures.
func xaAirRtLowerRoutine(form any, target any) any {
	hdr := xaAirRtParseRoutineHdr(form)
	sigs := xaSbPut(nth(0, hdr), nth(2, hdr), xaAirRtDefaultSigs())
	return xaAirRtLowerRoutineSigs(form, target, sigs)
}

// Partitions module forms into parsed static (data ...) records and raw (routine ...) forms.
func xaAirRtSplitModItems(forms any, dataRev any, rformsRev any) any {
	if (forms == nil) {
		return alCons(reverse(dataRev), reverse(rformsRev))
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "data")) {
			dr := xaAirParseData(f)
			if alTruthy(xaAirErrP(dr)) {
				panic(alTail(dr))
			} else {
				return xaAirRtSplitModItems(alTail(forms), alCons(alTail(dr), dataRev), rformsRev)
			}
		} else if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			return xaAirRtSplitModItems(alTail(forms), dataRev, alCons(f, rformsRev))
		} else {
			panic("xa-air-rt: unknown module form")
		}
	}
}

// Tail-recursively lowers a list of Alien-S v2 routine forms into AIR-L functions.
func xaAirRtLowerRoutinesSeq(rforms any, target any, sigs any, acc any) any {
	if (rforms == nil) {
		return reverse(acc)
	} else {
		fn := xaAirRtLowerRoutineSigs(alHead(rforms), target, sigs)
		return xaAirRtLowerRoutinesSeq(alTail(rforms), target, sigs, alCons(fn, acc))
	}
}

// Lowers a list of Alien-S v2 routines under shared module signatures.
func xaAirRtLowerRoutines(rforms any, target any, sigs any) any {
	return xaAirRtLowerRoutinesSeq(rforms, target, sigs, nil)
}

// Splits and lowers a module's static data and routines into a (data . funcs) pair.
func xaAirRtLowerModItems(forms any, target any, sigs any, dataRev any, fnsRev any) any {
	dr := xaAirRtSplitModItems(forms, dataRev, nil)
	data := alHead(dr)
	fns := xaAirRtLowerRoutines(alTail(dr), target, sigs)
	return alCons(data, func() any { if (fnsRev == nil) { return fns }; return xaAppendFast(reverse(fnsRev), fns) }())
}

// Lowers an Alien-S v2 module into a privileged AIR-L module, optionally running fixed-point effect inference.
func xaAirRtLowerModOpts(name any, forms any, target any, fixEffP any) any {
	mn := xaAirRtLblStr(name)
	sigs := xaAirRtScanModSigs(forms, xaAirRtDefaultSigs())
	df := xaAirRtLowerModItems(forms, target, sigs, nil, nil)
	fns := func() any { if alTruthy(fixEffP) { return xaAirLFixEffectsOpts(alTail(df), true) }; return alTail(df) }()
	return xaAirMkMod(mn, alHead(df), fns, []any{"privileged"})
}

// Public entry lowering an Alien-S v2 module with full effect inference enabled.
func xaAirRtLowerMod(name any, forms any, target any) any {
	return xaAirRtLowerModOpts(name, forms, target, true)
}

// Extracts the string name of a raw (routine ...) form, or nil for non-routine forms.
func xaAirRtRoutineName(f any) any {
	if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine") && pairp(alTail(f))) {
		return xaAirRtLblStr(nth(1, f))
	} else {
		return nil
	}
}

// Indexes an override routine list by routine name so later waves replace M4a core stubs in place.
func xaAirRtBuildOvMap(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		f := alHead(xs)
		nm := xaAirRtRoutineName(f)
		if stringp(nm) {
			return xaAirRtBuildOvMap(alTail(xs), xaSbPut(nm, f, m))
		} else {
			return xaAirRtBuildOvMap(alTail(xs), m)
		}
	}
}

// Replaces matching base routines with their override definitions while preserving base declaration order.
func xaAirRtMergeBaseLoop(base any, ovMap any, seen any, acc any) any {
	if (base == nil) {
		return alCons(seen, acc)
	} else {
		f := alHead(base)
		nm := xaAirRtRoutineName(f)
		h := func() any { if stringp(nm) { return xaSbGet(nm, ovMap) }; return nil }()
		if (!(h == nil)) {
			return xaAirRtMergeBaseLoop(alTail(base), ovMap, xaSbPut(nm, true, seen), alCons(alTail(h), acc))
		} else {
			return xaAirRtMergeBaseLoop(alTail(base), ovMap, seen, alCons(f, acc))
		}
	}
}

// Appends newly introduced override routines that did not replace an existing base routine.
func xaAirRtMergeOvLoop(ovs any, ovMap any, seen any, acc any) any {
	if (ovs == nil) {
		return reverse(acc)
	} else {
		f := alHead(ovs)
		nm := xaAirRtRoutineName(f)
		if (!stringp(nm)) {
			return xaAirRtMergeOvLoop(alTail(ovs), ovMap, seen, alCons(f, acc))
		} else if (!(xaSbGet(nm, seen) == nil)) {
			return xaAirRtMergeOvLoop(alTail(ovs), ovMap, seen, acc)
		} else {
			h := xaSbGet(nm, ovMap)
			return xaAirRtMergeOvLoop(
				alTail(ovs),
				ovMap,
				xaSbPut(nm, true, seen),
				alCons(func() any { if (h == nil) { return f }; return alTail(h) }(), acc),
			)
		}
	}
}

// Merges two routine lists by name so later runtime waves cleanly override earlier core stubs.
func xaAirRtMergeRoutines(baseRoutines any, overrideRoutines any) any {
	if (overrideRoutines == nil) {
		return baseRoutines
	} else {
		ovMap := xaAirRtBuildOvMap(overrideRoutines, map[any]any{})
		r0 := xaAirRtMergeBaseLoop(baseRoutines, ovMap, map[any]any{}, nil)
		return xaAirRtMergeOvLoop(overrideRoutines, ovMap, alHead(r0), alTail(r0))
	}
}

// Merges raw routine layers, keeping the pairwise semantics for an explicitly supplied base list.
func xaAirRtMergeRoutineGroups(routineLists any, acc any) any {
	if (routineLists == nil) {
		return acc
	} else if (acc == nil) {
		return xaAirRtMergeRoutineGroupsIndexed(routineLists)
	} else {
		return xaAirRtMergeRoutineGroups(alTail(routineLists), xaAirRtMergeRoutines(acc, alHead(routineLists)))
	}
}

// Flattens nested lists of static (data ...) forms from all runtime waves into a single list.
func xaAirRtFlattenData(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		if (x == nil) {
			return xaAirRtFlattenData(alTail(xs), acc)
		} else if (pairp(x) && alEqual(xaAirRtKwStr(alHead(x)), "data")) {
			return xaAirRtFlattenData(alTail(xs), alCons(x, acc))
		} else if pairp(x) {
			return xaAirRtFlattenData(alTail(xs), xaRevPrepend(x, acc))
		} else {
			panic("xa-air-rt: invalid data-list item")
		}
	}
}

// Flattens wave data, merges layered routine groups by name, and lowers them as one privileged AIR-L module.
func xaAirRtLowerModGroups(modName any, target any, dataList any, routineLists any) any {
	dlist := xaAirRtFlattenData(dataList, nil)
	routines := xaAirRtMergeRoutineGroups(routineLists, nil)
	forms := xaAppendFast(dlist, routines)
	return xaAirRtLowerMod(modName, forms, target)
}

// Returns M4a core portable runtime static (data ...) forms: formatting tokens, type names, and error messages.
func xaAirRtCoreData() any {
	return []any{
		[]any{alSym("data"), "rt_d_err_pfx", "string", "LispError: "},
		[]any{alSym("data"), "rt_d_bt_hdr", "string", "Backtrace:\n"},
		[]any{alSym("data"), "rt_d_bt_at", "string", "  at "},
		[]any{alSym("data"), "rt_d_nl", "string", "\n"},
		[]any{alSym("data"), "rt_d_sp", "string", " "},
		[]any{alSym("data"), "rt_d_dot", "string", " . "},
		[]any{alSym("data"), "rt_d_lparen", "string", "("},
		[]any{alSym("data"), "rt_d_rparen", "string", ")"},
		[]any{alSym("data"), "rt_d_vec_open", "string", "#("},
		[]any{alSym("data"), "rt_d_nil", "string", "nil"},
		[]any{alSym("data"), "rt_d_t", "string", "t"},
		[]any{alSym("data"), "rt_d_empty", "string", ""},
		[]any{alSym("data"), "rt_d_quote", "string", "\""},
		[]any{alSym("data"), "rt_d_esc_q", "string", "\\\""},
		[]any{alSym("data"), "rt_d_esc_bs", "string", "\\\\"},
		[]any{alSym("data"), "rt_d_clo_str", "string", "#<fn>"},
		[]any{alSym("data"), "rt_d_f64_str", "string", "#<f64>"},
		[]any{alSym("data"), "rt_d_big_str", "string", "#<bigint>"},
		[]any{alSym("data"), "rt_d_obj_str", "string", "#<obj>"},
		[]any{alSym("data"), "rt_d_msg_pair", "string", "Expected pair\n"},
		[]any{alSym("data"), "rt_d_msg_not_num", "string", "Expected integer\n"},
		[]any{alSym("data"), "rt_d_msg_not_str", "string", "Expected string\n"},
		[]any{alSym("data"), "rt_d_msg_not_vec", "string", "Expected vector\n"},
		[]any{alSym("data"), "rt_d_msg_div_zero", "string", "Division by zero\n"},
		[]any{alSym("data"), "rt_d_msg_oob", "string", "Index out of bounds\n"},
		[]any{
			alSym("data"),
			"rt_d_msg_str_big",
			"string",
			"String length limit exceeded (limit 67108864 bytes)\n",
		},
		[]any{alSym("data"), "rt_d_msg_arity", "string", "Arity mismatch\n"},
		[]any{alSym("data"), "rt_d_msg_notfn", "string", "Not callable\n"},
		[]any{
			alSym("data"),
			"rt_d_msg_gc_oom",
			"string",
			"Out of memory: heap size limit exceeded or cannot map more heap\n",
		},
		[]any{alSym("data"), "rt_d_msg_stk_ovf", "string", "Stack overflow\n"},
		[]any{alSym("data"), "rt_d_msg_append_arg", "string", "append expects lists, got "},
		[]any{alSym("data"), "rt_d_type_nil", "string", "nil"},
		[]any{alSym("data"), "rt_d_type_int", "string", "integer"},
		[]any{alSym("data"), "rt_d_type_pair", "string", "pair"},
		[]any{alSym("data"), "rt_d_type_str", "string", "string"},
		[]any{alSym("data"), "rt_d_type_sym", "string", "symbol"},
		[]any{alSym("data"), "rt_d_type_fn", "string", "function"},
		[]any{alSym("data"), "rt_d_type_obj", "string", "object"},
		[]any{alSym("data"), "rt_d_type_vec", "string", "vec"},
		[]any{alSym("data"), "rt_d_type_f32v", "string", "f32-vec"},
		[]any{alSym("data"), "rt_d_type_i64v", "string", "i64-vec"},
		[]any{alSym("data"), "rt_d_type_map", "string", "map"},
		[]any{alSym("data"), "rt_d_type_i32v", "string", "i32-vec"},
		[]any{alSym("data"), "rt_d_type_slice", "string", "slice"},
		[]any{alSym("data"), "rt_d_type_strbuf", "string", "strbuf"},
		[]any{alSym("data"), "rt_d_type_f64", "string", "f64"},
		[]any{alSym("data"), "rt_d_type_u8v", "string", "u8-vec"},
		[]any{alSym("data"), "rt_d_type_f64v", "string", "f64-vec"},
		[]any{alSym("data"), "rt_d_type_pid", "string", "pid"},
		[]any{alSym("data"), "rt_d_type_struct", "string", "struct"},
		[]any{alSym("data"), "rt_d_msg_user", "string", "Runtime error"},
		[]any{alSym("data"), "rt_d_msg_error", "string", "error"},
		[]any{alSym("data"), "rt_d_msg_type", "string", "Runtime type error\n"},
		[]any{
			alSym("data"),
			"rt_d_msg_i64raw_ovf",
			"string",
			"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\n",
		},
		[]any{
			alSym("data"),
			"rt_d_msg_i64ovf",
			"string",
			"i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\n",
		},
		[]any{alSym("data"), "rt_d_msg_i64ty_pair", "string", "Type error: expected i64, got pair\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_str", "string", "Type error: expected i64, got string\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_sym", "string", "Type error: expected i64, got symbol\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_fn", "string", "Type error: expected i64, got function\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_vec", "string", "Type error: expected i64, got vec\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_f32v", "string", "Type error: expected i64, got f32-vec\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_i64v", "string", "Type error: expected i64, got i64-vec\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_map", "string", "Type error: expected i64, got map\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_i32v", "string", "Type error: expected i64, got i32-vec\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_slice", "string", "Type error: expected i64, got slice\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_f64", "string", "Type error: expected i64, got f64\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_u8v", "string", "Type error: expected i64, got u8-vec\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_f64v", "string", "Type error: expected i64, got f64-vec\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_pid", "string", "Type error: expected i64, got pid\n"},
		[]any{
			alSym("data"),
			"rt_d_msg_i64ty_struct",
			"string",
			"Type error: expected i64, got struct\n",
		},
		[]any{alSym("data"), "rt_d_msg_i64ty_obj", "string", "Type error: expected i64, got object\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_nil", "string", "Type error: expected i64, got nil\n"},
		[]any{alSym("data"), "rt_d_msg_i64ty_int", "string", "Type error: expected i64, got integer\n"},
		[]any{alSym("data"), "rt_d_ar_pfx", "string", "Arity mismatch: "},
		[]any{alSym("data"), "rt_d_ar_expects", "string", " expects "},
		[]any{alSym("data"), "rt_d_ar_arg", "string", " argument"},
		[]any{alSym("data"), "rt_d_ar_s", "string", "s"},
		[]any{alSym("data"), "rt_d_ar_got", "string", ", got "},
		[]any{alSym("data"), "rt_d_msg_sb_cap", "string", "Capability violation"},
		[]any{alSym("data"), "rt_d_msg_fuel", "string", "Sandbox fuel exhausted"},
		[]any{alSym("data"), "rt_d_msg_catch_depth", "string", "Catch-return nesting depth exceeded"},
		[]any{alSym("data"), "rt_d_efs_sapp", "string", "string-append expects strings, got "},
		[]any{alSym("data"), "rt_d_ef_len", "string", "len expects str, vec, map, slice, or list, got "},
		[]any{
			alSym("data"),
			"rt_d_ef_at",
			"string",
			"at expects str, list, vec, typed vec, or slice, got ",
		},
		[]any{
			alSym("data"),
			"rt_d_ef_put",
			"string",
			"put expects vec, typed vec, f64-vec, or map, got ",
		},
		[]any{alSym("data"), "rt_d_ef_int", "string", "int expects integer, str, or f64, got "},
		[]any{alSym("data"), "rt_d_ef_sym", "string", "sym expects str, sym, or slice, got "},
		[]any{alSym("data"), "rt_d_ef_vref", "string", "vec-ref expects vec, got "},
		[]any{alSym("data"), "rt_d_ef_vset", "string", "vec-set expects vec, got "},
		[]any{alSym("data"), "rt_d_ef_f64", "string", "expected an f64 value, got "},
		[]any{alSym("data"), "rt_d_ef_f64v", "string", "f64-vec operation expects an f64-vec, got "},
		[]any{alSym("data"), "rt_d_ef_f32v", "string", "f32-vec operation expects an f32-vec, got "},
		[]any{alSym("data"), "rt_d_ef_i32v", "string", "i32-vec operation expects an i32-vec, got "},
		[]any{alSym("data"), "rt_d_ef_u8v", "string", "u8-vec operation expects a u8-vec, got "},
		[]any{alSym("data"), "rt_d_ef_i64v", "string", "i64-vec operation expects an i64-vec, got "},
		[]any{
			alSym("data"),
			"rt_d_ef_aplist",
			"string",
			"apply expects a proper list as its last argument, got ",
		},
		[]any{
			alSym("data"),
			"rt_d_ef_vsz1",
			"string",
			"Vector size out of range (valid sizes are 0 to ",
		},
		[]any{alSym("data"), "rt_d_ef_vsz2", "string", " elements)\n"},
		[]any{alSym("data"), "rt_d_prof_hdr", "string", "PROFILE_TOP:\n"},
		[]any{alSym("data"), "rt_d_prof_at", "string", "  at "},
		[]any{alSym("data"), "rt_d_prof_calls", "string", " calls="},
		[]any{alSym("data"), "rt_d_prof_cyc", "string", " cycles="},
		[]any{alSym("data"), "rt_d_profj_hdr", "string", "{\"profile\":["},
		[]any{alSym("data"), "rt_d_profj_fn", "string", "{\"fn\":\""},
		[]any{alSym("data"), "rt_d_profj_calls", "string", "\",\"calls\":"},
		[]any{alSym("data"), "rt_d_profj_cyc", "string", ",\"cycles\":"},
		[]any{alSym("data"), "rt_d_profj_rbrace", "string", "}"},
		[]any{alSym("data"), "rt_d_profj_comma", "string", ","},
		[]any{alSym("data"), "rt_d_profj_end", "string", "]}\n"},
		[]any{alSym("data"), "rt_d_profj_esc_q", "string", "\\\""},
		[]any{alSym("data"), "rt_d_profj_esc_bs", "string", "\\\\"},
		[]any{alSym("data"), "rt_d_profj_ufffd", "string", "\\ufffd"},
		[]any{alSym("data"), "rt_d_env_profjson", "string", "ALIEN_PROFILE_JSON="},
		[]any{alSym("data"), "rt_d_env_gcstats", "string", "ALIEN_GC_STATS="},
	}
}

// Returns M4a core low-level write helpers, fatal/type/arity/OOB error traps, and stub GC/arena/i64 helpers.
func xaAirRtCoreIoErrRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_write_all",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("off"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sys"),
									alSym("write"),
									alSym("fd"),
									[]any{alSym("+"), alSym("buf"), alSym("off")},
									[]any{alSym("-"), alSym("n"), alSym("off")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rc"), -4},
							[]any{alSym("continue")},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("rc"), 0},
								[]any{alSym("break")},
								[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_write_cstr",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					},
					[]any{alSym("buf"), alSym("i64"), []any{alSym("+"), alSym("obj"), 16}},
				},
				[]any{alSym("call-void"), "rt_write_all", alSym("fd"), alSym("buf"), alSym("slen")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_write_raw_cstr",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("p"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{
						alSym("!="),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, alSym("n")},
						},
						0,
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
				},
				[]any{alSym("call-void"), "rt_write_all", alSym("fd"), alSym("p"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_bt_scan_tbl",
			[]any{
				[]any{alSym("ret_addr"), alSym("i64")},
				[]any{alSym("tbl"), alSym("i64")},
				[]any{alSym("end_addr"), alSym("i64")},
				[]any{alSym("best"), alSym("ptr")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("tbl"), 0},
					[]any{alSym("u>="), alSym("ret_addr"), alSym("end_addr")},
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("best_start"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("best"), 0}},
					[]any{alSym("best_name"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("best"), 8}},
					[]any{alSym("cur"), alSym("i64"), alSym("tbl")},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("!="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
						0,
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("name"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
							[]any{
								alSym("clo"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("clo"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("fn_start"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("clo")}, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("u<"), alSym("fn_start"), alSym("ret_addr")},
										[]any{alSym("u>"), alSym("fn_start"), alSym("best_start")},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("best_start"), alSym("fn_start")},
										[]any{alSym("set!"), alSym("best_name"), alSym("name")},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("bar_va"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("bar_va"), 0},
										[]any{alSym("u<"), alSym("bar_va"), alSym("ret_addr")},
										[]any{alSym("u>"), alSym("bar_va"), alSym("best_start")},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("best_start"), alSym("bar_va")},
										[]any{alSym("set!"), alSym("best_name"), 0},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 24}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("best"), 0, alSym("best_start")},
				[]any{alSym("store"), alSym("i64"), alSym("best"), 8, alSym("best_name")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_bt_scan_any",
			[]any{
				[]any{alSym("ret_addr"), alSym("i64")},
				[]any{alSym("tbl"), alSym("i64")},
				[]any{alSym("end_addr"), alSym("i64")},
				[]any{alSym("best"), alSym("ptr")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("tbl"), 0},
					[]any{alSym("u>="), alSym("ret_addr"), alSym("end_addr")},
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("i64"), alSym("tbl")}},
				[]any{
					alSym("while"),
					[]any{
						alSym("!="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
						0,
					},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 24}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
						1112817986,
					},
					[]any{
						alSym("tailcall"),
						"rt_bt_scan_tbl",
						alSym("ret_addr"),
						[]any{alSym("+"), alSym("cur"), 24},
						alSym("end_addr"),
						alSym("best"),
					},
					[]any{
						alSym("tailcall"),
						"rt_bt_scan_tbl",
						alSym("ret_addr"),
						alSym("tbl"),
						alSym("end_addr"),
						alSym("best"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_print_backtrace",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fp"), alSym("i64"), []any{alSym("fp-get")}},
					[]any{alSym("depth"), alSym("i64"), 0},
					[]any{alSym("printed"), alSym("i64"), 0},
					[]any{alSym("steps"), alSym("i64"), 0},
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("aot_exp"), alSym("i64"), []any{alSym("sym-addr"), "xa_exports_table"}},
					[]any{alSym("aot_end"), alSym("i64"), []any{alSym("sym-addr"), "xa_init_program"}},
					[]any{alSym("best"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("u>="), alSym("fp"), 4096},
						[]any{alSym("=="), []any{alSym("and"), alSym("fp"), 7}, 0},
						[]any{alSym("<"), alSym("depth"), 24},
						[]any{alSym("<"), alSym("steps"), 4096},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ret_addr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 8},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("best"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("best"), 8, 0},
						[]any{
							alSym("call-void"),
							"rt_bt_scan_any",
							alSym("ret_addr"),
							alSym("aot_exp"),
							alSym("aot_end"),
							alSym("best"),
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("tc"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("jit_exp"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
											0,
										},
									},
									[]any{
										alSym("jit_end"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("jit_exp"), 0},
									[]any{
										alSym("call-void"),
										"rt_bt_scan_any",
										alSym("ret_addr"),
										alSym("jit_exp"),
										alSym("jit_end"),
										alSym("best"),
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("name"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("best"), 8}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("name"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("printed"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("printed"), 1},
											[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_bt_hdr"}},
										},
									},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_bt_at"}},
									[]any{alSym("call-void"), "rt_write_raw_cstr", 2, alSym("name")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
									[]any{alSym("set!"), alSym("depth"), []any{alSym("+"), alSym("depth"), 1}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("prev_fp"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u<="), alSym("prev_fp"), alSym("fp")},
									[]any{alSym("u>"), []any{alSym("-"), alSym("prev_fp"), alSym("fp")}, 16777216},
									[]any{alSym("!="), []any{alSym("and"), alSym("prev_fp"), 7}, 0},
								},
								[]any{alSym("break")},
							},
							[]any{alSym("set!"), alSym("fp"), alSym("prev_fp")},
							[]any{alSym("set!"), alSym("steps"), []any{alSym("+"), alSym("steps"), 1}},
						},
					},
				},
				[]any{alSym("ret"), alSym("printed")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fatal_nl",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2}},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("obj")},
									[]any{alSym("+"), 15, alSym("n")},
								},
							},
							10,
						},
						[]any{alSym("ret")},
					},
				},
				[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fatal_str",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_err_pfx"}},
			[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("msg")},
			[]any{alSym("call-void"), "rt_fatal_nl", alSym("msg")},
			[]any{alSym("call-void"), "rt_print_backtrace"},
			[]any{alSym("sys-void"), alSym("exit_group"), 1},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_type_name",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("word"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("tag"), alSym("i64"), []any{alSym("and"), alSym("word"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tag"), 0}, []any{alSym("=="), alSym("tag"), 6}},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_int"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tag"), 1},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_pair"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tag"), 2},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_str"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tag"), 3},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_sym"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tag"), 4},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_fn"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tag"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("kind"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("word"), 5}},
										0,
									},
									248,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 104},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_vec"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 88},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_f32v"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 136},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_i64v"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 168},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_map"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 184},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_i32v"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 200},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_slice"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 208},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_strbuf"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 216},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_f64"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 248},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_u8v"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 56},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_f64v"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 72},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_pid"}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("kind"), 120},
								[]any{alSym("=="), alSym("kind"), 152},
							},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_struct"}},
						},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_obj"}},
					},
				},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_type_nil"}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_err_pair",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_pair"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_pair_val",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_err_pair"},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_num",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_not_num"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_str",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_not_str"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_vec",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_not_vec"}},
		},
		[]any{
			alSym("routine"),
			"rt_div_zero",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_div_zero"}},
		},
		[]any{
			alSym("routine"),
			"rt_prim_oob",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_oob"}},
		},
		[]any{
			alSym("routine"),
			"rt_prim_oob_val",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_prim_oob"},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_err_str_big",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_str_big"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_str_big_val",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_err_str_big"},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_err_arity",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_arity"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_notfn",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_notfn"}},
		},
		[]any{
			alSym("routine"),
			"rt_gc_oom",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_gc_oom"}},
		},
		[]any{
			alSym("routine"),
			"rt_sb_stack_err",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_stk_ovf"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_user",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_user"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_type",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_type"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_type_val",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_err_type"},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_str_val",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_err_not_str"},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_num_val",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_err_not_num"},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_err_i64raw_ovf",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_i64raw_ovf"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_i64_msg",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ovf"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_int"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 1},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_pair"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_str"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 3},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_sym"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 4},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_fn"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 104},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_vec"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 88},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_f32v"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 136},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_i64v"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 168},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_map"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 184},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_i32v"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 200},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_slice"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 216},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_f64"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 248},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_u8v"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 56},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_f64v"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 72},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_pid"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_struct"}},
						},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_obj"}},
					},
				},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_nil"}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_err_i64_val",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("call"), "rt_err_i64_msg", alSym("w")}},
		},
		[]any{
			alSym("routine"),
			"rt_sb_cap_err",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_sb_cap"}},
		},
		[]any{
			alSym("routine"),
			"rt_sandbox_fuel_err",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_fuel"}},
		},
		[]any{
			alSym("routine"),
			"rt_sb_charge",
			[]any{[]any{alSym("cost"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
							0,
						},
						2,
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("cur"), alSym("cost")},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
									0,
									-1,
								},
								[]any{alSym("call-void"), "rt_sandbox_fuel_err"},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
							0,
							[]any{alSym("-"), alSym("cur"), alSym("cost")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_err_catch_depth",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_catch_depth"}},
		},
		[]any{
			alSym("routine"),
			"rt_rem_slot",
			[]any{[]any{alSym("slot_addr"), alSym("i64")}, []any{alSym("vw"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_arena_unwind_to",
			[]any{[]any{alSym("fp"), alSym("i64")}, []any{alSym("cb"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_val_to_i64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{alSym("ret"), []any{alSym("sar"), alSym("w"), 3}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_val_to_raw_i64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_val_to_i64", alSym("x")},
		},
		[]any{
			alSym("routine"),
			"rt_i64_to_val",
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("s"), alSym("i64"), []any{alSym("shl"), alSym("x"), 3}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("sar"), alSym("s"), 3}, alSym("x")},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_i64raw_ovf"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), alSym("s")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_err_expects",
			[]any{[]any{alSym("pfx"), alSym("val")}, []any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noreturn")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ty"),
						alSym("val"),
						[]any{alSym("call"), "rt_type_name", []any{alSym("i64->val"), alSym("w")}},
					},
					[]any{
						alSym("m1"),
						alSym("val"),
						[]any{alSym("call"), "rt_str_append2", alSym("pfx"), alSym("ty")},
					},
					[]any{
						alSym("m2"),
						alSym("val"),
						[]any{alSym("call"), "rt_str_append2", alSym("m1"), []any{alSym("data"), "rt_d_nl"}},
					},
				},
				[]any{alSym("tailcall"), "rt_fatal_str", alSym("m2")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_clo_name_in_table",
			[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("tbl"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("i64"), alSym("tbl")}},
				[]any{alSym("if"), []any{alSym("=="), alSym("cur"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("while"),
					[]any{
						alSym("!="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
						0,
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("+"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
								4,
							},
							alSym("w"),
						},
						[]any{
							alSym("ret"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
						},
					},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 24}},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_clo_name",
			[]any{[]any{alSym("clo"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("clo")}},
					[]any{
						alSym("name"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_clo_name_in_table",
							alSym("w"),
							[]any{alSym("sym-addr"), "xa_exports_table"},
						},
					},
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("=="), alSym("name"), 0}, []any{alSym("!="), alSym("tc"), 0}},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("name"),
							[]any{
								alSym("call"),
								"rt_clo_name_in_table",
								alSym("w"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
									0,
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("node"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
										0,
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("and"), []any{alSym("=="), alSym("name"), 0}, []any{alSym("!="), alSym("node"), 0}},
								[]any{
									alSym("set!"),
									alSym("name"),
									[]any{
										alSym("call"),
										"rt_clo_name_in_table",
										alSym("w"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554376}},
											0,
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("node"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554424}},
										0,
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("nm"), alSym("val"), []any{alSym("data"), "rt_d_type_fn"}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("name"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("n"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{
									alSym("!="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("name")}, alSym("n")},
									},
									0,
								},
								[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("n"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("nm"), []any{alSym("call"), "rt_str_alloc", alSym("n")}},
									[]any{
										alSym("memcpy"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nm")}, 2}, 16},
										},
										[]any{alSym("i64->ptr"), alSym("name")},
										alSym("n"),
									},
								},
							},
						},
					},
					[]any{alSym("ret"), alSym("nm")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_err_arity_clo",
			[]any{[]any{alSym("clo"), alSym("val")}, []any{alSym("got"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noreturn")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("clo")}},
					[]any{
						alSym("ar"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), 12}},
							0,
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_clo_name", alSym("clo")}}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("m1"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_append2", []any{alSym("data"), "rt_d_ar_pfx"}, alSym("nm")},
							},
							[]any{
								alSym("m2"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_append2", alSym("m1"), []any{alSym("data"), "rt_d_ar_expects"}},
							},
							[]any{
								alSym("m3"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_str_append2",
									alSym("m2"),
									[]any{
										alSym("call"),
										"rt_b_number_to_string",
										[]any{alSym("fix-word"), []any{alSym("shl"), alSym("ar"), 3}},
									},
								},
							},
							[]any{
								alSym("m4"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_append2", alSym("m3"), []any{alSym("data"), "rt_d_ar_arg"}},
							},
							[]any{
								alSym("m5"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("ar"), 1},
									alSym("m4"),
									[]any{alSym("call"), "rt_str_append2", alSym("m4"), []any{alSym("data"), "rt_d_ar_s"}},
								},
							},
							[]any{
								alSym("m6"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_append2", alSym("m5"), []any{alSym("data"), "rt_d_ar_got"}},
							},
							[]any{
								alSym("m7"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_str_append2",
									alSym("m6"),
									[]any{
										alSym("call"),
										"rt_b_number_to_string",
										[]any{alSym("fix-word"), []any{alSym("shl"), alSym("got"), 3}},
									},
								},
							},
							[]any{
								alSym("m8"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_append2", alSym("m7"), []any{alSym("data"), "rt_d_nl"}},
							},
						},
						[]any{alSym("tailcall"), "rt_fatal_str", alSym("m8")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_err_len_type",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noreturn")},
			[]any{
				alSym("tailcall"),
				"rt_err_expects",
				[]any{alSym("data"), "rt_d_ef_len"},
				[]any{alSym("val->i64"), alSym("x")},
			},
		},
	}
}

// Returns M4a core noguard copying-GC routines (rt_alloc, rt_alloc_slow, copy, scan, sweep, run, grow_for).
func xaAirRtCoreGcRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_alloc",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("-"), alSym("nbytes"), 1}, 536870911},
				[]any{alSym("tailcall"), "rt_alloc_slow", alSym("nbytes")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sz"), alSym("i64"), []any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 7}, -8}},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("sz")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
					[]any{alSym("progn"), []any{alSym("hp-set"), alSym("nxt")}, []any{alSym("ret"), alSym("cur")}},
					[]any{alSym("tailcall"), "rt_alloc_slow", alSym("sz")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_alloc_slow",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("nbytes"), 536870912},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("nbytes"), 0},
							8,
							[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 7}, -8},
						},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("np"), alSym("i64"), []any{alSym("+"), alSym("p"), alSym("sz")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("not"),
						[]any{
							alSym("and"),
							[]any{alSym("u>="), alSym("np"), alSym("p")},
							[]any{alSym("u<="), alSym("np"), []any{alSym("hl-get")}},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_gc_entry"},
						[]any{alSym("set!"), alSym("p"), []any{alSym("hp-get")}},
						[]any{alSym("set!"), alSym("np"), []any{alSym("+"), alSym("p"), alSym("sz")}},
						[]any{
							alSym("if"),
							[]any{
								alSym("not"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("np"), alSym("p")},
									[]any{alSym("u<="), alSym("np"), []any{alSym("hl-get")}},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_gc_grow_for", alSym("sz")},
								[]any{alSym("set!"), alSym("p"), []any{alSym("hp-get")}},
								[]any{alSym("set!"), alSym("np"), []any{alSym("+"), alSym("p"), alSym("sz")}},
								[]any{
									alSym("if"),
									[]any{
										alSym("not"),
										[]any{
											alSym("and"),
											[]any{alSym("u>="), alSym("np"), alSym("p")},
											[]any{alSym("u<="), alSym("np"), []any{alSym("hl-get")}},
										},
									},
									[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
								},
							},
						},
					},
				},
				[]any{alSym("hp-set"), alSym("np")},
				[]any{alSym("ret"), alSym("p")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_gc_copy",
			[]any{
				[]any{alSym("v"), alSym("i64")},
				[]any{alSym("from_s"), alSym("i64")},
				[]any{alSym("from_e"), alSym("i64")},
				[]any{alSym("to_ptr_slot"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("v"), 7}}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("v"), 7}},
					[]any{alSym("ret"), alSym("v")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("and"), alSym("v"), -8}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u<"), alSym("obj"), alSym("from_s")},
							[]any{alSym("u>="), alSym("obj"), alSym("from_e")},
						},
						[]any{alSym("ret"), alSym("v")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("obj")}},
							[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
							[]any{alSym("ret"), []any{alSym("or"), []any{alSym("-"), alSym("hdr"), 1}, alSym("tg")}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
								[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("to_ptr_slot")}},
								[]any{alSym("dst"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("tp"), 0}},
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("tp"),
								0,
								[]any{alSym("+"), alSym("dst"), alSym("totb")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("totb"), 24},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("hdr")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										8,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										16,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
									},
								},
								[]any{alSym("memcpy"), alSym("dp"), alSym("op"), alSym("totb")},
							},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 0, []any{alSym("or"), alSym("dst"), 1}},
							[]any{alSym("ret"), []any{alSym("or"), alSym("dst"), alSym("tg")}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_gc_scan_range",
			[]any{
				[]any{alSym("start_i"), alSym("i64")},
				[]any{alSym("end_i"), alSym("i64")},
				[]any{alSym("from_s"), alSym("i64")},
				[]any{alSym("from_e"), alSym("i64")},
				[]any{alSym("to_ptr_slot"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("i64"), alSym("start_i")}},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("cur"), alSym("end_i")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("old_v"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("and"), alSym("old_v"), 7}, 0},
								[]any{alSym("!="), alSym("old_v"), 7},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("new_v"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_gc_copy",
											alSym("old_v"),
											alSym("from_s"),
											alSym("from_e"),
											alSym("to_ptr_slot"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("new_v"), alSym("old_v")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, alSym("new_v")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 8}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_gc_scan_obj",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("from_s"), alSym("i64")},
				[]any{alSym("from_e"), alSym("i64")},
				[]any{alSym("to_ptr_slot"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 0}},
					[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
					[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 8},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("a"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}},
							[]any{alSym("b"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 16}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("and"), alSym("a"), 7}, 0},
								[]any{alSym("!="), alSym("a"), 7},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("na"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_gc_copy",
											alSym("a"),
											alSym("from_s"),
											alSym("from_e"),
											alSym("to_ptr_slot"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("na"), alSym("a")},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("and"), alSym("b"), 7}, 0},
								[]any{alSym("!="), alSym("b"), 7},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nb"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_gc_copy",
											alSym("b"),
											alSym("from_s"),
											alSym("from_e"),
											alSym("to_ptr_slot"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("nb"), alSym("b")},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("nb")},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("+"), alSym("p"), 24}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("next"), alSym("i64"), []any{alSym("+"), alSym("p"), alSym("totb")}}},
					[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 16}, []any{alSym("ret"), alSym("next")}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 104},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}}},
							[]any{
								alSym("call-void"),
								"rt_gc_scan_range",
								[]any{alSym("+"), alSym("p"), 16},
								[]any{alSym("+"), alSym("p"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
								alSym("from_s"),
								alSym("from_e"),
								alSym("to_ptr_slot"),
							},
							[]any{alSym("ret"), alSym("next")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 32},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_gc_scan_range",
								[]any{alSym("+"), alSym("p"), 32},
								alSym("next"),
								alSym("from_s"),
								alSym("from_e"),
								alSym("to_ptr_slot"),
							},
							[]any{alSym("ret"), alSym("next")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("shr"), 38305832, []any{alSym("shr"), alSym("sub"), 3}}, 1},
							0,
						},
						[]any{
							alSym("call-void"),
							"rt_gc_scan_range",
							[]any{alSym("+"), alSym("p"), 8},
							[]any{alSym("+"), alSym("p"), 16},
							alSym("from_s"),
							alSym("from_e"),
							alSym("to_ptr_slot"),
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 168},
							[]any{
								alSym("call-void"),
								"rt_gc_scan_range",
								[]any{alSym("+"), alSym("p"), 16},
								[]any{alSym("+"), alSym("p"), 24},
								alSym("from_s"),
								alSym("from_e"),
								alSym("to_ptr_slot"),
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 232},
								[]any{
									alSym("call-void"),
									"rt_gc_scan_range",
									[]any{alSym("+"), alSym("p"), 16},
									alSym("next"),
									alSym("from_s"),
									alSym("from_e"),
									alSym("to_ptr_slot"),
								},
							},
						},
					},
					[]any{alSym("ret"), alSym("next")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_gc_sweep_syms",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("from_s"), alSym("i64")},
				[]any{alSym("from_e"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("prev_addr"), alSym("i64"), []any{alSym("+"), alSym("tc"), 104}},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-head")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("nxt"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 24}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>="), alSym("cur"), alSym("from_s")},
								[]any{alSym("u<"), alSym("cur"), alSym("from_e")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hdr"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("moved"), alSym("i64"), []any{alSym("-"), alSym("hdr"), 1}}},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("prev_addr")},
											0,
											alSym("moved"),
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("moved"), 24}},
											0,
											alSym("nxt"),
										},
										[]any{alSym("set!"), alSym("prev_addr"), []any{alSym("+"), alSym("moved"), 24}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("prev_addr")},
										0,
										alSym("nxt"),
									},
								},
							},
							[]any{alSym("set!"), alSym("prev_addr"), []any{alSym("+"), alSym("cur"), 24}},
						},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_gc_run",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("from_s"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("from_e"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("sz0"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}},
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sz0"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("from_e"), alSym("from_s")},
								[]any{alSym("-"), alSym("from_e"), alSym("from_s")},
								65536,
							},
							alSym("sz0"),
						},
					},
					[]any{alSym("to_s"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
					[]any{alSym("to_e"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("to_s"), 0},
						[]any{alSym("u<"), []any{alSym("-"), alSym("to_e"), alSym("to_s")}, alSym("sz")},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("to_s"), 0},
								[]any{alSym("u>"), alSym("to_e"), alSym("to_s")},
							},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								alSym("to_s"),
								[]any{alSym("-"), alSym("to_e"), alSym("to_s")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("m"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("mmap"), 0, alSym("sz"), 3, 34, -1, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret")}},
							},
							[]any{alSym("set!"), alSym("to_s"), alSym("m")},
							[]any{alSym("set!"), alSym("to_e"), []any{alSym("+"), alSym("m"), alSym("sz")}},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("to_slot"), alSym("i64"), []any{alSym("+"), alSym("tc"), 56}}},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("to_slot")},
						0,
						alSym("to_s"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("from_s"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("let"),
								[]any{[]any{alSym("cur_fp"), alSym("i64"), []any{alSym("fp-get")}}},
								[]any{
									alSym("while"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("cur_fp"), 0},
										[]any{alSym("=="), []any{alSym("and"), alSym("cur_fp"), 7}, 0},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("nslots"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur_fp"), 8}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym(">"), alSym("nslots"), 0},
												[]any{alSym("<"), alSym("nslots"), 65536},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("s_beg"),
														alSym("i64"),
														[]any{alSym("-"), alSym("cur_fp"), []any{alSym("*"), []any{alSym("+"), alSym("nslots"), 1}, 8}},
													},
													[]any{alSym("s_end"), alSym("i64"), []any{alSym("-"), alSym("cur_fp"), 8}},
												},
												[]any{
													alSym("call-void"),
													"rt_gc_scan_range",
													alSym("s_beg"),
													alSym("s_end"),
													alSym("from_s"),
													alSym("from_e"),
													alSym("to_slot"),
												},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("cur_fp"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_fp")}, 0},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("seg"), alSym("i64"), []any{alSym("tc-load"), alSym("ffi-saved-fp")}}},
								[]any{
									alSym("while"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("seg"), 0},
										[]any{alSym("=="), []any{alSym("and"), alSym("seg"), 7}, 0},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("sfp"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("seg")}, 8},
											},
										},
										[]any{
											alSym("while"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("sfp"), 0},
												[]any{alSym("=="), []any{alSym("and"), alSym("sfp"), 7}, 0},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("nslots"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("sfp"), 8}},
															0,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym(">"), alSym("nslots"), 0},
														[]any{alSym("<"), alSym("nslots"), 65536},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("s_beg"),
																alSym("i64"),
																[]any{alSym("-"), alSym("sfp"), []any{alSym("*"), []any{alSym("+"), alSym("nslots"), 1}, 8}},
															},
															[]any{alSym("s_end"), alSym("i64"), []any{alSym("-"), alSym("sfp"), 8}},
														},
														[]any{
															alSym("call-void"),
															"rt_gc_scan_range",
															alSym("s_beg"),
															alSym("s_end"),
															alSym("from_s"),
															alSym("from_e"),
															alSym("to_slot"),
														},
													},
												},
											},
											[]any{
												alSym("set!"),
												alSym("sfp"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sfp")}, 0},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("seg"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("seg")}, 0},
									},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_gc_scan_range",
								[]any{alSym("+"), alSym("tc"), 232},
								[]any{alSym("+"), alSym("tc"), 264},
								alSym("from_s"),
								alSym("from_e"),
								alSym("to_slot"),
							},
							[]any{
								alSym("call-void"),
								"rt_gc_scan_range",
								[]any{alSym("+"), alSym("tc"), 65480},
								[]any{alSym("+"), alSym("tc"), 65488},
								alSym("from_s"),
								alSym("from_e"),
								alSym("to_slot"),
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("jrs"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
											0,
										},
									},
									[]any{
										alSym("jre"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("jrs"), 0},
										[]any{alSym("u<"), alSym("jrs"), alSym("jre")},
									},
									[]any{
										alSym("call-void"),
										"rt_gc_scan_range",
										alSym("jrs"),
										alSym("jre"),
										alSym("from_s"),
										alSym("from_e"),
										alSym("to_slot"),
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("eargc"), alSym("i64"), []any{alSym("tc-load"), alSym("extra-argc")}}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("eargc"), 0},
									[]any{
										alSym("call-void"),
										"rt_gc_scan_range",
										[]any{alSym("+"), alSym("tc"), 512},
										[]any{alSym("+"), alSym("tc"), []any{alSym("+"), 512, []any{alSym("*"), alSym("eargc"), 8}}},
										alSym("from_s"),
										alSym("from_e"),
										alSym("to_slot"),
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("scan"), alSym("i64"), alSym("to_s")}},
								[]any{
									alSym("while"),
									[]any{
										alSym("u<"),
										alSym("scan"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("to_slot")}, 0},
									},
									[]any{
										alSym("set!"),
										alSym("scan"),
										[]any{
											alSym("call"),
											"rt_gc_scan_obj",
											alSym("scan"),
											alSym("from_s"),
											alSym("from_e"),
											alSym("to_slot"),
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_gc_sweep_syms", alSym("tc"), alSym("from_s"), alSym("from_e")},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("new_hp"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("to_slot")}, 0},
							},
						},
						[]any{alSym("tc-store"), alSym("nursery-start"), alSym("to_s")},
						[]any{alSym("tc-store"), alSym("nursery-end"), alSym("to_e")},
						[]any{alSym("tc-store"), alSym("nursery-size"), []any{alSym("-"), alSym("to_e"), alSym("to_s")}},
						[]any{alSym("tc-store"), alSym("old-alt-start"), alSym("from_s")},
						[]any{alSym("tc-store"), alSym("old-alt-end"), alSym("from_e")},
						[]any{
							alSym("tc-store"),
							alSym("gc-minor-cnt"),
							[]any{alSym("+"), []any{alSym("tc-load"), alSym("gc-minor-cnt")}, 1},
						},
						[]any{
							alSym("tc-store"),
							alSym("gc-bytes-live"),
							[]any{alSym("-"), alSym("new_hp"), alSym("to_s")},
						},
						[]any{alSym("hp-set"), alSym("new_hp")},
						[]any{alSym("hl-set"), alSym("to_e")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_gc_grow_for",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cur_s"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("cur_e"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{
						alSym("live"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("cur_s"), 0},
								[]any{alSym("u>="), alSym("cur_hp"), alSym("cur_s")},
							},
							[]any{alSym("-"), alSym("cur_hp"), alSym("cur_s")},
							0,
						},
					},
					[]any{alSym("need"), alSym("i64"), []any{alSym("+"), alSym("live"), alSym("nbytes")}},
					[]any{
						alSym("cur_sz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("cur_s"), 0},
								[]any{alSym("u>"), alSym("cur_e"), alSym("cur_s")},
							},
							[]any{alSym("-"), alSym("cur_e"), alSym("cur_s")},
							65536,
						},
					},
					[]any{
						alSym("new_sz"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("u<"), alSym("cur_sz"), 65536}, 65536, alSym("cur_sz")},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("new_sz"), alSym("need")},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("new_sz"), 2147483648},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret")}},
					},
					[]any{alSym("set!"), alSym("new_sz"), []any{alSym("shl"), alSym("new_sz"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("alt_s"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
						[]any{alSym("alt_e"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("alt_s"), 0},
							[]any{alSym("u>"), alSym("alt_e"), alSym("alt_s")},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								alSym("alt_s"),
								[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
							},
							[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
							[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("m"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("new_sz"), 3, 34, -1, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("cur_s"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("tc-store"), alSym("nursery-start"), alSym("m")},
							[]any{alSym("tc-store"), alSym("nursery-end"), []any{alSym("+"), alSym("m"), alSym("new_sz")}},
							[]any{alSym("tc-store"), alSym("nursery-size"), alSym("new_sz")},
							[]any{alSym("hp-set"), alSym("m")},
							[]any{alSym("hl-set"), []any{alSym("+"), alSym("m"), alSym("new_sz")}},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("tc-store"), alSym("old-alt-start"), alSym("m")},
							[]any{alSym("tc-store"), alSym("old-alt-end"), []any{alSym("+"), alSym("m"), alSym("new_sz")}},
							[]any{alSym("call-void"), "rt_gc_entry"},
						},
					},
				},
			},
		},
	}
}

// Returns M4a core fixnum/variadic arithmetic, bitwise fx* ops, comparisons, eq, and type predicate routines.
func xaAirRtCoreNumRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_add2",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("wa"), alSym("wb")}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_sub2",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("-"), alSym("wa"), alSym("wb")}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_mul2",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("i64->val"), []any{alSym("*"), []any{alSym("sar"), alSym("wa"), 3}, alSym("wb")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_div2",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("wb"), 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_div_zero"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ax"), alSym("i64"), []any{alSym("sar"), alSym("wa"), 3}},
						[]any{alSym("bx"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
						[]any{alSym("q"), alSym("i64"), []any{alSym("sdiv"), alSym("ax"), alSym("bx")}},
						[]any{alSym("r"), alSym("i64"), []any{alSym("srem"), alSym("ax"), alSym("bx")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("r"), 0},
							[]any{alSym("<"), []any{alSym("xor"), alSym("r"), alSym("bx")}, 0},
						},
						[]any{alSym("set!"), alSym("q"), []any{alSym("-"), alSym("q"), 1}},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("q"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_mod2",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("wb"), 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_div_zero"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ax"), alSym("i64"), []any{alSym("sar"), alSym("wa"), 3}},
						[]any{alSym("bx"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
						[]any{alSym("r"), alSym("i64"), []any{alSym("srem"), alSym("ax"), alSym("bx")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("r"), 0},
							[]any{alSym("<"), []any{alSym("xor"), alSym("r"), alSym("bx")}, 0},
						},
						[]any{alSym("set!"), alSym("r"), []any{alSym("+"), alSym("r"), alSym("bx")}},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("r"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_lt",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("wa"), alSym("wb")},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_gt",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("wa"), alSym("wb")},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_le",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("wa"), alSym("wb")},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_ge",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("wa"), alSym("wb")},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_num_eq",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("wa"), alSym("wb")},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fx_add",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_add2", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_b_fx_sub",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_sub2", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_b_fx_mul",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_mul2", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_b_fx_div",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_div2", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_b_fx_mod",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_mod2", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_b_fx_lt",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_b_lt", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_b_fx_gt",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_b_gt", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_b_fx_le",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_b_le", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_b_fx_ge",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_b_ge", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_b_fx_eq",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_b_num_eq", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_b_fxand",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{alSym("tailcall"), "rt_err_not_num_val"},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("and"), alSym("wa"), alSym("wb")}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fxor",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{alSym("tailcall"), "rt_err_not_num_val"},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("wa"), alSym("wb")}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fxxor",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{alSym("tailcall"), "rt_err_not_num_val"},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("xor"), alSym("wa"), alSym("wb")}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fxshl",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{alSym("tailcall"), "rt_err_not_num_val"},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("i64->val"), []any{alSym("shl"), alSym("wa"), []any{alSym("sar"), alSym("wb"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_fxshr",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("or"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{alSym("tailcall"), "rt_err_not_num_val"},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("i64->val"),
						[]any{
							alSym("shl"),
							[]any{alSym("sar"), []any{alSym("sar"), alSym("wa"), 3}, []any{alSym("sar"), alSym("wb"), 3}},
							3,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_numberp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("tg"), 6}},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_null",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), []any{alSym("entry"), "rt_b_not"}},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("val->i64"), alSym("x")}, 7},
					[]any{alSym("true")},
					[]any{nil},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_pairp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}, 1},
					[]any{alSym("true")},
					[]any{nil},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_symbolp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}, 3},
					[]any{alSym("true")},
					[]any{nil},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_stringp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}, 2},
					[]any{alSym("true")},
					[]any{nil},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_functionp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}, 4},
					[]any{alSym("true")},
					[]any{nil},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sub"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{alSym("=="), alSym("sub"), 120},
								[]any{alSym("=="), alSym("sub"), 152},
							},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_eq",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("val->i64"), alSym("a")}, []any{alSym("val->i64"), alSym("b")}},
					[]any{alSym("true")},
					[]any{nil},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_variadic_arg",
			[]any{
				[]any{alSym("args"), alSym("val")},
				[]any{alSym("argv"), alSym("i64")},
				[]any{alSym("i"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("val->i64"), alSym("args")}, 7},
				[]any{
					alSym("ret"),
					[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
				},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("loadx"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("args")}, 5}},
					alSym("i"),
					8,
					16,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_variadic_f64p",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							216,
						},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_add",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("acc"), alSym("i64"), 0}, []any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("w"),
								alSym("i64"),
								[]any{alSym("val->i64"), []any{alSym("loadx"), alSym("val"), alSym("argv"), alSym("i"), 8, 0}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
							[]any{
								alSym("tailcall"),
								"rt_variadic_add",
								[]any{nil},
								alSym("argc"),
								[]any{alSym("ptr->i64"), alSym("argv")},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("s"), alSym("i64"), []any{alSym("+"), alSym("acc"), alSym("w")}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("<"),
									[]any{
										alSym("and"),
										[]any{alSym("xor"), alSym("s"), alSym("acc")},
										[]any{alSym("xor"), alSym("s"), alSym("w")},
									},
									0,
								},
								[]any{
									alSym("tailcall"),
									"rt_variadic_add",
									[]any{nil},
									alSym("argc"),
									[]any{alSym("ptr->i64"), alSym("argv")},
								},
							},
							[]any{alSym("set!"), alSym("acc"), alSym("s")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), alSym("acc")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_variadic_add",
			[]any{
				[]any{alSym("args"), alSym("val")},
				[]any{alSym("argc"), alSym("i64")},
				[]any{alSym("argv"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av"), alSym("i64"), alSym("argv")},
					[]any{alSym("acc"), alSym("val"), []any{alSym("i64->val"), 0}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("argc"), 2},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("a0"),
								alSym("val"),
								[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), 0},
							},
							[]any{
								alSym("a1"),
								alSym("val"),
								[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("call"), "rt_variadic_f64p", alSym("a0")}, 0},
								[]any{alSym("!="), []any{alSym("call"), "rt_variadic_f64p", alSym("a1")}, 0},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("facc"), alSym("val"), []any{alSym("call"), "rt_add2", alSym("a0"), alSym("a1")}},
									[]any{alSym("j"), alSym("i64"), 2},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("j"), alSym("argc")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("fe"),
												alSym("val"),
												[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("j")},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("call"), "rt_variadic_f64p", alSym("fe")}, 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call-void"),
													"rt_err_expects",
													[]any{alSym("data"), "rt_d_ef_f64"},
													[]any{alSym("val->i64"), alSym("fe")},
												},
												[]any{alSym("ret"), []any{nil}},
											},
										},
										[]any{alSym("set!"), alSym("facc"), []any{alSym("call"), "rt_add2", alSym("facc"), alSym("fe")}},
										[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
									},
								},
								[]any{alSym("ret"), alSym("facc")},
							},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("elem"),
								alSym("val"),
								[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("i")},
							},
						},
						[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_add2", alSym("acc"), alSym("elem")}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_mul",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_variadic_mul",
				[]any{nil},
				alSym("argc"),
				[]any{alSym("ptr->i64"), alSym("argv")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_variadic_mul",
			[]any{
				[]any{alSym("args"), alSym("val")},
				[]any{alSym("argc"), alSym("i64")},
				[]any{alSym("argv"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av"), alSym("i64"), alSym("argv")},
					[]any{alSym("acc"), alSym("val"), []any{alSym("i64->val"), 8}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("argc"), 2},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("a0"),
								alSym("val"),
								[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), 0},
							},
							[]any{
								alSym("a1"),
								alSym("val"),
								[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("call"), "rt_variadic_f64p", alSym("a0")}, 0},
								[]any{alSym("!="), []any{alSym("call"), "rt_variadic_f64p", alSym("a1")}, 0},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("facc"), alSym("val"), []any{alSym("call"), "rt_mul2", alSym("a0"), alSym("a1")}},
									[]any{alSym("j"), alSym("i64"), 2},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("j"), alSym("argc")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("fe"),
												alSym("val"),
												[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("j")},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("call"), "rt_variadic_f64p", alSym("fe")}, 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call-void"),
													"rt_err_expects",
													[]any{alSym("data"), "rt_d_ef_f64"},
													[]any{alSym("val->i64"), alSym("fe")},
												},
												[]any{alSym("ret"), []any{nil}},
											},
										},
										[]any{alSym("set!"), alSym("facc"), []any{alSym("call"), "rt_mul2", alSym("facc"), alSym("fe")}},
										[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
									},
								},
								[]any{alSym("ret"), alSym("facc")},
							},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("elem"),
								alSym("val"),
								[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("i")},
							},
						},
						[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_mul2", alSym("acc"), alSym("elem")}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sub",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("argc"), 1},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_arity"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}},
					[]any{
						alSym("first"),
						alSym("val"),
						[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 0, 8, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("argc"), 1},
					[]any{alSym("tailcall"), "rt_sub2", []any{alSym("i64->val"), 0}, alSym("first")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("acc"), alSym("val"), alSym("first")},
						[]any{alSym("f64_fold"), alSym("i64"), 0},
						[]any{alSym("i"), alSym("i64"), 1},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">="), alSym("argc"), 3},
							[]any{alSym("!="), []any{alSym("call"), "rt_variadic_f64p", alSym("first")}, 0},
						},
						[]any{
							alSym("set!"),
							alSym("f64_fold"),
							[]any{
								alSym("call"),
								"rt_variadic_f64p",
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 1, 8, 0},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("argc")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("elem"),
									alSym("val"),
									[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i"), 8, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("f64_fold"), 0},
									[]any{alSym("=="), []any{alSym("call"), "rt_variadic_f64p", alSym("elem")}, 0},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("call-void"),
										"rt_err_expects",
										[]any{alSym("data"), "rt_d_ef_f64"},
										[]any{alSym("val->i64"), alSym("elem")},
									},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_sub2", alSym("acc"), alSym("elem")}},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_add2_fold",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), []any{alSym("call"), "rt_variadic_f64p", alSym("a")}, 0},
					[]any{alSym("=="), []any{alSym("call"), "rt_variadic_f64p", alSym("b")}, 0},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("call-void"),
						"rt_err_expects",
						[]any{alSym("data"), "rt_d_ef_f64"},
						[]any{alSym("val->i64"), alSym("b")},
					},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("tailcall"), "rt_add2", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_sub2_fold",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), []any{alSym("call"), "rt_variadic_f64p", alSym("a")}, 0},
					[]any{alSym("=="), []any{alSym("call"), "rt_variadic_f64p", alSym("b")}, 0},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("call-void"),
						"rt_err_expects",
						[]any{alSym("data"), "rt_d_ef_f64"},
						[]any{alSym("val->i64"), alSym("b")},
					},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("tailcall"), "rt_sub2", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("routine"),
			"rt_mul2_fold",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), []any{alSym("call"), "rt_variadic_f64p", alSym("a")}, 0},
					[]any{alSym("=="), []any{alSym("call"), "rt_variadic_f64p", alSym("b")}, 0},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("call-void"),
						"rt_err_expects",
						[]any{alSym("data"), "rt_d_ef_f64"},
						[]any{alSym("val->i64"), alSym("b")},
					},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("tailcall"), "rt_mul2", alSym("a"), alSym("b")},
		},
	}
}

// Returns M4a core pair/list routines (cons, car, cdr, length, nth, elt, reverse, list, append, equal).
func xaAirRtCoreListRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_cons_slow",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 6152},
				[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("a")},
				[]any{alSym("store"), alSym("val"), alSym("pp"), 16, alSym("b")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 1}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_cons",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), 24}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
					[]any{
						alSym("progn"),
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 6152},
							[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("a")},
							[]any{alSym("store"), alSym("val"), alSym("pp"), 16, alSym("b")},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 1}}},
						},
					},
					[]any{alSym("tailcall"), "rt_cons_slow", alSym("a"), alSym("b")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_car",
			[]any{[]any{alSym("p"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("p")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 1},
					[]any{alSym("tailcall"), "rt_err_pair_val"},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 1}},
						8,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_cdr",
			[]any{[]any{alSym("p"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("p")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 1},
					[]any{alSym("tailcall"), "rt_err_pair_val"},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 1}},
						16,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_length",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
									8,
								},
								3,
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
							},
							[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 104},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{
										alSym("shl"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
										3,
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("tailcall"), "rt_length_slow", alSym("v")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("cur"), alSym("i64"), alSym("w")}, []any{alSym("cnt"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
						[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("val->i64"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
									16,
								},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("cnt"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_length_slow",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("cnt"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
					[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("cnt"), 63}, 0},
						[]any{alSym("call-void"), "rt_sb_charge", 1},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("val->i64"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
								16,
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("cnt"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_nth",
			[]any{[]any{alSym("idx"), alSym("val")}, []any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("tailcall"), "rt_nth_slow", alSym("idx"), alSym("lst")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("lst")}},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("i"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("i"), 0},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("cur"), 7}, 1},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("val->i64"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
									16,
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
								8,
							},
						},
					},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_nth_slow",
			[]any{[]any{alSym("idx"), alSym("val")}, []any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("lst")}},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("i"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("i"), 0},
								[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("i"), 63}, 0},
								[]any{alSym("call-void"), "rt_sb_charge", 1},
							},
							[]any{
								alSym("set!"),
								alSym("cur"),
								[]any{
									alSym("val->i64"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
										16,
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("i"), 0},
								[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
							},
							[]any{
								alSym("set!"),
								alSym("cur"),
								[]any{
									alSym("val->i64"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
										16,
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
								8,
							},
						},
						[]any{alSym("ret"), []any{nil}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_elt",
			[]any{[]any{alSym("col"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("idx")}, 7}, 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("col")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_string_ref", alSym("col"), alSym("idx")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 104},
							[]any{alSym("tailcall"), "rt_b_vec_ref", alSym("col"), alSym("idx")},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_b_nth", alSym("idx"), alSym("col")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_reverse_slow",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_reverse_onto", alSym("lst"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_reverse_onto",
			[]any{[]any{alSym("lst"), alSym("val")}, []any{alSym("acc"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("val"), alSym("lst")},
					[]any{alSym("out"), alSym("val"), alSym("acc")},
					[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{alSym("call-void"), "rt_sandbox_tick"},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sb"), 2},
						[]any{alSym("call-void"), "rt_sandbox_tick"},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									8,
								},
							},
							[]any{
								alSym("tl"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									16,
								},
							},
						},
						[]any{alSym("set!"), alSym("out"), []any{alSym("call"), "rt_b_cons", alSym("hd"), alSym("out")}},
						[]any{alSym("set!"), alSym("cur"), alSym("tl")},
					},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_reverse",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_reverse_onto", alSym("lst"), []any{nil}},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("c"), alSym("i64"), []any{alSym("val->i64"), alSym("lst")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("-"), alSym("c"), 1}, 7}, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("cur0"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{alSym("nxt0"), alSym("i64"), []any{alSym("+"), alSym("cur0"), 24}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("nxt0"), []any{alSym("hl-get")}},
						[]any{alSym("tailcall"), "rt_reverse_onto", alSym("lst"), []any{nil}},
					},
					[]any{alSym("hp-set"), alSym("nxt0")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur0")}, 0, 6152},
					[]any{
						alSym("store"),
						alSym("val"),
						[]any{alSym("i64->ptr"), alSym("cur0")},
						8,
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 7},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur0")}, 16, 7},
				},
				[]any{
					alSym("set!"),
					alSym("c"),
					[]any{
						alSym("val->i64"),
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 15},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("-"), alSym("c"), 1}, 7}, 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
							[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), 24}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							[]any{
								alSym("tailcall"),
								"rt_reverse_onto",
								[]any{alSym("i64->val"), alSym("c")},
								[]any{alSym("i64->val"), []any{alSym("-"), alSym("cur"), 23}},
							},
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, 6152},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), alSym("cur")},
							8,
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 7},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("cur")},
							16,
							[]any{alSym("-"), alSym("cur"), 23},
						},
						[]any{
							alSym("set!"),
							alSym("c"),
							[]any{
								alSym("val->i64"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 15},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("-"), []any{alSym("hp-get")}, 23}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_list",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<="), alSym("argc"), 0}, []any{alSym("ret"), []any{nil}}},
			[]any{
				alSym("if"),
				[]any{alSym("<="), alSym("argc"), 33554432},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("*"), alSym("argc"), 24}},
						[]any{alSym("hp0"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("hp0"), alSym("totb")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
						[]any{
							alSym("progn"),
							[]any{alSym("hp-set"), alSym("nxt")},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("wp"), alSym("i64"), alSym("hp0")},
									[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}},
									[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("argc"), 1}},
									[]any{alSym("i"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("last")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("nwp"), alSym("i64"), []any{alSym("+"), alSym("wp"), 24}}},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 0, 6152},
										[]any{
											alSym("store"),
											alSym("val"),
											[]any{alSym("i64->ptr"), alSym("wp")},
											8,
											[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i"), 8, 0},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("wp")},
											16,
											[]any{alSym("or"), alSym("nwp"), 1},
										},
										[]any{alSym("set!"), alSym("wp"), alSym("nwp")},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 0, 6152},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), alSym("wp")},
									8,
									[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("last"), 8, 0},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 16, 7},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp0"), 1}}},
							},
						},
					},
				},
			},
			[]any{
				alSym("tailcall"),
				"rt_variadic_list",
				[]any{nil},
				alSym("argc"),
				[]any{alSym("ptr->i64"), alSym("argv")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_variadic_list",
			[]any{
				[]any{alSym("args"), alSym("val")},
				[]any{alSym("argc"), alSym("i64")},
				[]any{alSym("argv"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av"), alSym("i64"), alSym("argv")},
					[]any{alSym("acc"), alSym("val"), []any{nil}},
					[]any{alSym("i"), alSym("i64"), []any{alSym("-"), alSym("argc"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">="), alSym("i"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("elem"),
								alSym("val"),
								[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("i")},
							},
						},
						[]any{
							alSym("set!"),
							alSym("acc"),
							[]any{alSym("call"), "rt_b_cons", alSym("elem"), alSym("acc")},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_append",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("tailcall"),
				"rt_variadic_append",
				[]any{nil},
				alSym("argc"),
				[]any{alSym("ptr->i64"), alSym("argv")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_variadic_append",
			[]any{
				[]any{alSym("args"), alSym("val")},
				[]any{alSym("argc"), alSym("i64")},
				[]any{alSym("argv"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("if"), []any{alSym("<="), alSym("argc"), 0}, []any{alSym("ret"), []any{nil}}},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("argc"), 1},
				[]any{alSym("ret"), []any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("argv"), 0}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av"), alSym("i64"), alSym("argv")},
					[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("argc"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("args")}, 7},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("n"), alSym("i64"), 0}, []any{alSym("i0"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("i0"), alSym("lim")},
								[]any{alSym("<="), alSym("n"), 33554432},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c0"),
										alSym("i64"),
										[]any{
											alSym("val->i64"),
											[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i0"), 8, 0},
										},
									},
								},
								[]any{
									alSym("while"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), []any{alSym("and"), alSym("c0"), 7}, 1},
										[]any{alSym("<="), alSym("n"), 33554432},
									},
									[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
									[]any{
										alSym("set!"),
										alSym("c0"),
										[]any{
											alSym("val->i64"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("c0"), 1}},
												16,
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i0"), []any{alSym("+"), alSym("i0"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 0},
							[]any{
								alSym("ret"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("lim"), 8, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("n"), 33554432},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("totb"), alSym("i64"), []any{alSym("*"), alSym("n"), 24}},
									[]any{alSym("hp0"), alSym("i64"), []any{alSym("hp-get")}},
									[]any{alSym("hlim"), alSym("i64"), []any{alSym("hl-get")}},
									[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("hp0"), alSym("totb")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("u>="), alSym("nxt"), alSym("hp0")},
										[]any{alSym("u<="), alSym("nxt"), alSym("hlim")},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("hp-set"), alSym("nxt")},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("wp"), alSym("i64"), alSym("hp0")}, []any{alSym("i1"), alSym("i64"), 0}},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("i1"), alSym("lim")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("c1"),
															alSym("i64"),
															[]any{
																alSym("val->i64"),
																[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i1"), 8, 0},
															},
														},
													},
													[]any{
														alSym("while"),
														[]any{alSym("=="), []any{alSym("and"), alSym("c1"), 7}, 1},
														[]any{
															alSym("let*"),
															[]any{
																[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("c1"), 1}}},
																[]any{alSym("hd"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
																[]any{
																	alSym("tl"),
																	alSym("i64"),
																	[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
																},
																[]any{alSym("wpp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("wp")}},
																[]any{alSym("nwp"), alSym("i64"), []any{alSym("+"), alSym("wp"), 24}},
															},
															[]any{alSym("store"), alSym("i64"), alSym("wpp"), 0, 6152},
															[]any{alSym("store"), alSym("val"), alSym("wpp"), 8, alSym("hd")},
															[]any{
																alSym("store"),
																alSym("val"),
																alSym("wpp"),
																16,
																[]any{alSym("i64->val"), []any{alSym("or"), alSym("nwp"), 1}},
															},
															[]any{alSym("set!"), alSym("wp"), alSym("nwp")},
															[]any{alSym("set!"), alSym("c1"), alSym("tl")},
														},
													},
												},
												[]any{alSym("set!"), alSym("i1"), []any{alSym("+"), alSym("i1"), 1}},
											},
											[]any{
												alSym("store"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wp"), 24}},
												16,
												[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("lim"), 8, 0},
											},
											[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("hp0"), 1}}},
										},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("head"), alSym("val"), []any{nil}},
						[]any{alSym("tail"), alSym("val"), []any{nil}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("args")}, 7},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("j"), alSym("i64"), []any{alSym("-"), alSym("lim"), 1}}},
							[]any{
								alSym("while"),
								[]any{alSym(">="), alSym("j"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("arg"),
											alSym("val"),
											[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("j")},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), []any{alSym("val->i64"), alSym("arg")}, 7},
											[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("arg")}, 7}, 1},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("call-void"),
												"rt_fatal_str",
												[]any{
													alSym("call"),
													"rt_str_append2",
													[]any{
														alSym("call"),
														"rt_str_append2",
														[]any{alSym("data"), "rt_d_msg_append_arg"},
														[]any{alSym("call"), "rt_type_name", alSym("arg")},
													},
													[]any{alSym("data"), "rt_d_nl"},
												},
											},
											[]any{alSym("ret"), []any{nil}},
										},
									},
								},
								[]any{alSym("set!"), alSym("j"), []any{alSym("-"), alSym("j"), 1}},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("lim")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cur"),
									alSym("val"),
									[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("i")},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("cp"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
										[]any{
											alSym("hd"),
											alSym("val"),
											[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cp")}, 8},
										},
										[]any{
											alSym("nxt"),
											alSym("val"),
											[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cp")}, 16},
										},
										[]any{alSym("node"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("hd"), []any{nil}}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("val->i64"), alSym("tail")}, 7},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("head"), alSym("node")},
											[]any{alSym("set!"), alSym("tail"), alSym("node")},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("slot"),
													alSym("i64"),
													[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("tail")}, 1}, 16},
												},
											},
											[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("slot")}, 0, alSym("node")},
											[]any{alSym("call-void"), "rt_rem_slot", alSym("slot"), []any{alSym("val->i64"), alSym("node")}},
											[]any{alSym("set!"), alSym("tail"), alSym("node")},
										},
									},
									[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("last"),
								alSym("val"),
								[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("lim")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("tail")}, 7},
							[]any{alSym("ret"), alSym("last")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("slot"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("tail")}, 1}, 16},
									},
								},
								[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("slot")}, 0, alSym("last")},
								[]any{alSym("call-void"), "rt_rem_slot", alSym("slot"), []any{alSym("val->i64"), alSym("last")}},
								[]any{alSym("ret"), alSym("head")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_core_eq_self_kind",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("ret"), 2}},
				[]any{alSym("if"), []any{alSym("!="), alSym("tg"), 5}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sub"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("sub"), 216},
							[]any{alSym("=="), alSym("sub"), 56},
							[]any{alSym("=="), alSym("sub"), 88},
							[]any{alSym("=="), alSym("sub"), 120},
						},
						[]any{alSym("ret"), 1},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 104}, []any{alSym("ret"), 2}},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_core_nan_cand",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("ret"), 1}},
				[]any{alSym("if"), []any{alSym("!="), alSym("tg"), 5}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}},
						[]any{
							alSym("sub"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}, 248},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 216},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fv"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("op"), 8}}},
							[]any{alSym("ret"), []any{alSym("if"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}, 0, 2}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("sub"), 56},
							[]any{alSym("=="), alSym("sub"), 88},
							[]any{alSym("=="), alSym("sub"), 104},
							[]any{alSym("=="), alSym("sub"), 120},
						},
						[]any{alSym("ret"), 1},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_core_has_nan",
			[]any{[]any{alSym("root_w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("v_ptr"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}},
					[]any{alSym("s_ptr"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}},
					[]any{alSym("v_cap"), alSym("i64"), 64},
					[]any{alSym("v_len"), alSym("i64"), 0},
					[]any{alSym("s_cap"), alSym("i64"), 64},
					[]any{alSym("s_len"), alSym("i64"), 0},
					[]any{alSym("cur"), alSym("i64"), alSym("root_w")},
					[]any{alSym("res"), alSym("i64"), 0},
					[]any{alSym("zi"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("zi"), 64},
					[]any{
						alSym("storex"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("v_ptr")},
						alSym("zi"),
						8,
						0,
						0,
					},
					[]any{alSym("set!"), alSym("zi"), []any{alSym("+"), alSym("zi"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("cur"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("if"), []any{alSym("=="), alSym("s_len"), 0}, []any{alSym("break")}},
							[]any{alSym("set!"), alSym("s_len"), []any{alSym("-"), alSym("s_len"), 1}},
							[]any{
								alSym("set!"),
								alSym("cur"),
								[]any{
									alSym("loadx"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("s_ptr")},
									alSym("s_len"),
									8,
									0,
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), alSym("v_cap"), 1}},
							[]any{alSym("hk"), alSym("i64"), []any{alSym("shr"), alSym("cur"), 3}},
							[]any{
								alSym("idx"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("*"),
										[]any{alSym("xor"), alSym("hk"), []any{alSym("shr"), alSym("hk"), 30}},
										-7046029254386353131,
									},
									alSym("mask"),
								},
							},
							[]any{alSym("seen"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ek"),
										alSym("i64"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("v_ptr")},
											alSym("idx"),
											8,
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("ek"), alSym("cur")},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("seen"), 1}, []any{alSym("break")}},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("ek"), 0}, []any{alSym("break")}},
								[]any{
									alSym("set!"),
									alSym("idx"),
									[]any{alSym("and"), []any{alSym("+"), alSym("idx"), 1}, alSym("mask")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("seen"), 0},
							[]any{alSym("progn"), []any{alSym("set!"), alSym("cur"), 0}, []any{alSym("continue")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), []any{alSym("shl"), alSym("v_len"), 1}, alSym("v_cap")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("ncap"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("v_cap"), 64},
											512,
											[]any{alSym("shl"), alSym("v_cap"), 1},
										},
									},
									[]any{alSym("nbytes"), alSym("i64"), []any{alSym("shl"), alSym("ncap"), 3}},
									[]any{
										alSym("nv"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("mmap"), 0, alSym("nbytes"), 3, 34, -1, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<="), alSym("nv"), 0}, []any{alSym("u>"), alSym("nv"), -4096}},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("nmask"), alSym("i64"), []any{alSym("-"), alSym("ncap"), 1}},
										[]any{alSym("ri"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("ri"), alSym("v_cap")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("ek"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("v_ptr")}, alSym("ri"), 8, 0},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("ek"), 0},
												[]any{
													alSym("let*"),
													[]any{
														[]any{alSym("rk"), alSym("i64"), []any{alSym("shr"), alSym("ek"), 3}},
														[]any{
															alSym("rj"),
															alSym("i64"),
															[]any{
																alSym("and"),
																[]any{
																	alSym("*"),
																	[]any{alSym("xor"), alSym("rk"), []any{alSym("shr"), alSym("rk"), 30}},
																	-7046029254386353131,
																},
																alSym("nmask"),
															},
														},
													},
													[]any{
														alSym("while"),
														[]any{
															alSym("!="),
															[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nv")}, alSym("rj"), 8, 0},
															0,
														},
														[]any{
															alSym("set!"),
															alSym("rj"),
															[]any{alSym("and"), []any{alSym("+"), alSym("rj"), 1}, alSym("nmask")},
														},
													},
													[]any{
														alSym("storex"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("nv")},
														alSym("rj"),
														8,
														0,
														alSym("ek"),
													},
												},
											},
										},
										[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("v_cap"), 64},
										[]any{
											alSym("sys-void"),
											alSym("munmap"),
											alSym("v_ptr"),
											[]any{alSym("shl"), alSym("v_cap"), 3},
										},
									},
									[]any{alSym("set!"), alSym("v_ptr"), alSym("nv")},
									[]any{alSym("set!"), alSym("v_cap"), alSym("ncap")},
									[]any{
										alSym("set!"),
										alSym("idx"),
										[]any{
											alSym("and"),
											[]any{
												alSym("*"),
												[]any{alSym("xor"), alSym("hk"), []any{alSym("shr"), alSym("hk"), 30}},
												-7046029254386353131,
											},
											alSym("nmask"),
										},
									},
									[]any{
										alSym("while"),
										[]any{
											alSym("!="),
											[]any{
												alSym("loadx"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("v_ptr")},
												alSym("idx"),
												8,
												0,
											},
											0,
										},
										[]any{
											alSym("set!"),
											alSym("idx"),
											[]any{alSym("and"), []any{alSym("+"), alSym("idx"), 1}, alSym("nmask")},
										},
									},
								},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("v_ptr")},
							alSym("idx"),
							8,
							0,
							alSym("cur"),
						},
						[]any{alSym("set!"), alSym("v_len"), []any{alSym("+"), alSym("v_len"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("cur"), 7}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tg"), 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}}},
									[]any{alSym("hd"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
									[]any{alSym("tl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 16}},
									[]any{alSym("hc"), alSym("i64"), []any{alSym("call"), "rt_core_nan_cand", alSym("hd")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("hc"), 2},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("hc"), 1},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("s_len"), alSym("s_cap")},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("ncap"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("s_cap"), 64},
															512,
															[]any{alSym("shl"), alSym("s_cap"), 1},
														},
													},
													[]any{
														alSym("ns"),
														alSym("i64"),
														[]any{alSym("sys"), alSym("mmap"), 0, []any{alSym("shl"), alSym("ncap"), 3}, 3, 34, -1, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
												},
												[]any{
													alSym("memcpy"),
													[]any{alSym("i64->ptr"), alSym("ns")},
													[]any{alSym("i64->ptr"), alSym("s_ptr")},
													[]any{alSym("shl"), alSym("s_len"), 3},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("s_cap"), 64},
													[]any{
														alSym("sys-void"),
														alSym("munmap"),
														alSym("s_ptr"),
														[]any{alSym("shl"), alSym("s_cap"), 3},
													},
												},
												[]any{alSym("set!"), alSym("s_ptr"), alSym("ns")},
												[]any{alSym("set!"), alSym("s_cap"), alSym("ncap")},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("s_ptr")},
											alSym("s_len"),
											8,
											0,
											alSym("hd"),
										},
										[]any{alSym("set!"), alSym("s_len"), []any{alSym("+"), alSym("s_len"), 1}},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tc_c"), alSym("i64"), []any{alSym("call"), "rt_core_nan_cand", alSym("tl")}}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tc_c"), 2},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tc_c"), 1},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("cur"), alSym("tl")}, []any{alSym("continue")}},
									},
								},
								[]any{alSym("set!"), alSym("cur"), 0},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tg"), 5},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 5}}},
									[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
									[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 216},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("fv"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("op"), 8}}},
										[]any{
											alSym("if"),
											[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
										},
										[]any{alSym("set!"), alSym("cur"), 0},
										[]any{alSym("continue")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 56},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
											[]any{alSym("k"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("n")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("fv"),
														alSym("f64"),
														[]any{alSym("loadx"), alSym("f64"), alSym("op"), alSym("k"), 8, 16},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
												},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
										[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
										[]any{alSym("set!"), alSym("cur"), 0},
										[]any{alSym("continue")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 88},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
											[]any{alSym("k"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("n")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("fv"),
														alSym("f64"),
														[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("op"), alSym("k"), 4, 16}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
												},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
										[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
										[]any{alSym("set!"), alSym("cur"), 0},
										[]any{alSym("continue")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 120},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("n"),
												alSym("i64"),
												[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
											},
											[]any{alSym("k"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("n")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("fv"),
														alSym("f64"),
														[]any{alSym("loadx"), alSym("f64"), alSym("op"), alSym("k"), 8, 16},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
												},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
										[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
										[]any{alSym("set!"), alSym("cur"), 0},
										[]any{alSym("continue")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 104},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
											[]any{alSym("k"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("n")},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("el"),
														alSym("i64"),
														[]any{alSym("loadx"), alSym("i64"), alSym("op"), alSym("k"), 8, 16},
													},
													[]any{alSym("ec"), alSym("i64"), []any{alSym("call"), "rt_core_nan_cand", alSym("el")}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("ec"), 2},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("ec"), 1},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{alSym(">="), alSym("s_len"), alSym("s_cap")},
															[]any{
																alSym("let*"),
																[]any{
																	[]any{
																		alSym("ncap"),
																		alSym("i64"),
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("s_cap"), 64},
																			512,
																			[]any{alSym("shl"), alSym("s_cap"), 1},
																		},
																	},
																	[]any{
																		alSym("ns"),
																		alSym("i64"),
																		[]any{alSym("sys"), alSym("mmap"), 0, []any{alSym("shl"), alSym("ncap"), 3}, 3, 34, -1, 0},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
																},
																[]any{
																	alSym("memcpy"),
																	[]any{alSym("i64->ptr"), alSym("ns")},
																	[]any{alSym("i64->ptr"), alSym("s_ptr")},
																	[]any{alSym("shl"), alSym("s_len"), 3},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), alSym("s_cap"), 64},
																	[]any{
																		alSym("sys-void"),
																		alSym("munmap"),
																		alSym("s_ptr"),
																		[]any{alSym("shl"), alSym("s_cap"), 3},
																	},
																},
																[]any{alSym("set!"), alSym("s_ptr"), alSym("ns")},
																[]any{alSym("set!"), alSym("s_cap"), alSym("ncap")},
															},
														},
														[]any{
															alSym("storex"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("s_ptr")},
															alSym("s_len"),
															8,
															0,
															alSym("el"),
														},
														[]any{alSym("set!"), alSym("s_len"), []any{alSym("+"), alSym("s_len"), 1}},
													},
												},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
										[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
										[]any{alSym("set!"), alSym("cur"), 0},
										[]any{alSym("continue")},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("cur"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("v_cap"), 64},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("v_ptr"),
						[]any{alSym("shl"), alSym("v_cap"), 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("s_cap"), 64},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("s_ptr"),
						[]any{alSym("shl"), alSym("s_cap"), 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("res"), 4},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
				},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_equal_bool",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ca"), alSym("val"), alSym("a")},
					[]any{alSym("cb"), alSym("val"), alSym("b")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("ca")}},
							[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("cb")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("wa"), alSym("wb")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("t0"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}}},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("!="), alSym("t0"), 1}, []any{alSym("!="), alSym("t0"), 5}},
									[]any{alSym("ret"), 1},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("sk"), alSym("i64"), []any{alSym("call"), "rt_core_eq_self_kind", alSym("wa")}}},
									[]any{alSym("if"), []any{alSym("=="), alSym("sk"), 0}, []any{alSym("ret"), 1}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sk"), 2},
										[]any{
											alSym("ret"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("call"), "rt_core_has_nan", alSym("wa")}, 0},
												1,
												0,
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}},
								[]any{alSym("tb"), alSym("i64"), []any{alSym("and"), alSym("wb"), 7}},
							},
							[]any{alSym("if"), []any{alSym("!="), alSym("ta"), alSym("tb")}, []any{alSym("ret"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ta"), 2},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("oa"), alSym("i64"), []any{alSym("-"), alSym("wa"), 2}},
										[]any{alSym("ob"), alSym("i64"), []any{alSym("-"), alSym("wb"), 2}},
										[]any{
											alSym("la"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa")}, 8},
										},
										[]any{
											alSym("lb"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob")}, 8},
										},
									},
									[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("pa"), alSym("i64"), []any{alSym("+"), alSym("oa"), 16}},
											[]any{alSym("pb"), alSym("i64"), []any{alSym("+"), alSym("ob"), 16}},
											[]any{alSym("k"), alSym("i64"), 0},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("la"), 8},
											[]any{
												alSym("progn"),
												[]any{
													alSym("while"),
													[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("la")},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{
																alSym("load"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pa"), alSym("k")}},
																0,
															},
															[]any{
																alSym("load"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pb"), alSym("k")}},
																0,
															},
														},
														[]any{alSym("ret"), 0},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pa"), []any{alSym("-"), alSym("la"), 8}}},
															0,
														},
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pb"), []any{alSym("-"), alSym("la"), 8}}},
															0,
														},
													},
													[]any{alSym("ret"), 0},
												},
												[]any{alSym("ret"), 1},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("la"), 4},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("pa")}, 0},
														},
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("pb")}, 0},
														},
													},
													[]any{alSym("ret"), 0},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i32"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pa"), []any{alSym("-"), alSym("la"), 4}}},
																0,
															},
														},
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i32"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pb"), []any{alSym("-"), alSym("la"), 4}}},
																0,
															},
														},
													},
													[]any{alSym("ret"), 0},
												},
												[]any{alSym("ret"), 1},
											},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("la")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("ba"),
														alSym("i8"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("pa")}, alSym("k")},
													},
													[]any{
														alSym("bb"),
														alSym("i8"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("pb")}, alSym("k")},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("zext"), alSym("i64"), alSym("ba")},
														[]any{alSym("zext"), alSym("i64"), alSym("bb")},
													},
													[]any{alSym("ret"), 0},
												},
												[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
											},
										},
									},
									[]any{alSym("ret"), 1},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ta"), 3},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("sa"), alSym("val"), []any{alSym("call"), "rt_b_symbol_to_string", alSym("ca")}},
										[]any{alSym("sb"), alSym("val"), []any{alSym("call"), "rt_b_symbol_to_string", alSym("cb")}},
									},
									[]any{alSym("tailcall"), "rt_equal_bool", alSym("sa"), alSym("sb")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ta"), 1},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("ha"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 1}},
												8,
											},
										},
										[]any{
											alSym("hb"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 1}},
												8,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("call"), "rt_equal_bool", alSym("ha"), alSym("hb")}, 0},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("set!"),
										alSym("ca"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ca")}, 1}},
											16,
										},
									},
									[]any{
										alSym("set!"),
										alSym("cb"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cb")}, 1}},
											16,
										},
									},
									[]any{alSym("continue")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ta"), 5},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("pa_i"), alSym("i64"), []any{alSym("-"), alSym("wa"), 5}},
										[]any{alSym("pb_i"), alSym("i64"), []any{alSym("-"), alSym("wb"), 5}},
										[]any{
											alSym("ha"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 0},
										},
										[]any{
											alSym("hb"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 0},
										},
										[]any{alSym("suba"), alSym("i64"), []any{alSym("and"), alSym("ha"), 248}},
										[]any{alSym("subb"), alSym("i64"), []any{alSym("and"), alSym("hb"), 248}},
									},
									[]any{alSym("if"), []any{alSym("!="), alSym("suba"), alSym("subb")}, []any{alSym("ret"), 0}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 216},
										[]any{
											alSym("ret"),
											[]any{
												alSym("if"),
												[]any{
													alSym("f=="),
													[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
													[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
												1,
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 56},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("la"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
												},
												[]any{
													alSym("lb"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("la")},
													[]any{
														alSym("if"),
														[]any{
															alSym("not"),
															[]any{
																alSym("f=="),
																[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pa_i")}, alSym("k"), 8, 16},
																[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pb_i")}, alSym("k"), 8, 16},
															},
														},
														[]any{alSym("ret"), 0},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
												[]any{alSym("ret"), 1},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 88},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("la"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
												},
												[]any{
													alSym("lb"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("la")},
													[]any{
														alSym("if"),
														[]any{
															alSym("not"),
															[]any{
																alSym("f=="),
																[]any{
																	alSym("f32->f64"),
																	[]any{alSym("loadx"), alSym("f32"), []any{alSym("i64->ptr"), alSym("pa_i")}, alSym("k"), 4, 16},
																},
																[]any{
																	alSym("f32->f64"),
																	[]any{alSym("loadx"), alSym("f32"), []any{alSym("i64->ptr"), alSym("pb_i")}, alSym("k"), 4, 16},
																},
															},
														},
														[]any{alSym("ret"), 0},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
												[]any{alSym("ret"), 1},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 120},
										[]any{
											alSym("progn"),
											[]any{alSym("if"), []any{alSym("!="), alSym("ha"), alSym("hb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("s0a"),
														alSym("val"),
														[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
													},
													[]any{
														alSym("s0b"),
														alSym("val"),
														[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("val->i64"), alSym("s0a")},
														[]any{alSym("val->i64"), alSym("s0b")},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("call"), "rt_equal_bool", alSym("s0a"), alSym("s0b")}, 0},
														[]any{alSym("ret"), 0},
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("n"),
														alSym("i64"),
														[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("ha"), 8}, 16}, 3},
													},
													[]any{alSym("k"), alSym("i64"), 0},
												},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("n")},
													[]any{
														alSym("let"),
														[]any{
															[]any{alSym("pa_c"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ca")}, 5}},
															[]any{alSym("pb_c"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cb")}, 5}},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("not"),
																[]any{
																	alSym("f=="),
																	[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pa_c")}, alSym("k"), 8, 16},
																	[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pb_c")}, alSym("k"), 8, 16},
																},
															},
															[]any{alSym("ret"), 0},
														},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
												[]any{alSym("ret"), 1},
											},
										},
									},
									[]any{alSym("if"), []any{alSym("!="), alSym("suba"), 104}, []any{alSym("ret"), 0}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("la"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
											},
											[]any{
												alSym("lb"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
											},
										},
										[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("k"), alSym("i64"), 0}},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("k"), alSym("la")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("ea"),
															alSym("val"),
															[]any{
																alSym("loadx"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ca")}, 5}},
																alSym("k"),
																8,
																16,
															},
														},
														[]any{
															alSym("eb"),
															alSym("val"),
															[]any{
																alSym("loadx"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cb")}, 5}},
																alSym("k"),
																8,
																16,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("call"), "rt_equal_bool", alSym("ea"), alSym("eb")}, 0},
														[]any{alSym("ret"), 0},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
											},
										},
										[]any{alSym("ret"), 1},
									},
								},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_equal_slow",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("call"), "rt_equal_bool", alSym("a"), alSym("b")}, 0},
					[]any{alSym("true")},
					[]any{nil},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_equal",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("wa"), alSym("wb")},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 3}, 1},
							[]any{alSym("ret"), []any{alSym("true")}},
						},
						[]any{alSym("tailcall"), "rt_equal_slow", alSym("a"), alSym("b")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("xor"), alSym("wa"), alSym("wb")}, 7}, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ta"), 2},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("tailcall"), "rt_equal_slow", alSym("a"), alSym("b")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("la"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 6},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										alSym("la"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 6},
									},
									[]any{alSym("ret"), []any{nil}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("la"), 0},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("la"), 8},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("diff"),
												alSym("i64"),
												[]any{
													alSym("xor"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 14},
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 14},
												},
											},
											[]any{
												alSym("mask"),
												alSym("i64"),
												[]any{alSym("shr"), -1, []any{alSym("shl"), []any{alSym("-"), 8, alSym("la")}, 3}},
											},
										},
										[]any{
											alSym("ret"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("and"), alSym("diff"), alSym("mask")}, 0},
												[]any{alSym("true")},
												[]any{nil},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("la"), 16},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("d0"),
												alSym("i64"),
												[]any{
													alSym("xor"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 14},
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 14},
												},
											},
											[]any{
												alSym("d1"),
												alSym("i64"),
												[]any{
													alSym("xor"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), alSym("la")}},
														6,
													},
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wb"), alSym("la")}},
														6,
													},
												},
											},
										},
										[]any{
											alSym("ret"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("or"), alSym("d0"), alSym("d1")}, 0},
												[]any{alSym("true")},
												[]any{nil},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("la"), 32},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 14},
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 14},
												},
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 22},
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wb")}, 22},
												},
												[]any{
													alSym("=="),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), alSym("la")}},
														-2,
													},
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wb"), alSym("la")}},
														-2,
													},
												},
												[]any{
													alSym("=="),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), alSym("la")}},
														6,
													},
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wb"), alSym("la")}},
														6,
													},
												},
											},
											[]any{alSym("true")},
											[]any{nil},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("k"), alSym("i64"), 0},
										[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("la"), 8}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("u<"), alSym("k"), alSym("lim")},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), alSym("k")}},
													14,
												},
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wb"), alSym("k")}},
													14,
												},
											},
											[]any{alSym("ret"), []any{nil}},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
									},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), alSym("lim")}},
													14,
												},
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wb"), alSym("lim")}},
													14,
												},
											},
											[]any{alSym("true")},
											[]any{nil},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("shr"), 98, alSym("ta")}, 1}, 0},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{alSym("tailcall"), "rt_equal_slow", alSym("a"), alSym("b")},
				},
			},
		},
	}
}

// Returns M4a core string allocation, indexing, concatenation, downcasing, symbol interning, and number/string conversions.
func xaAirRtCoreStrRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_str_alloc_slow",
			[]any{[]any{alSym("nbytes"), alSym("i64")}, []any{alSym("totb"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("nbytes")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_alloc",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), []any{alSym("-"), alSym("nbytes"), 1}, 67108863},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("nbytes"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("nbytes"), 0},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
						[]any{alSym("tailcall"), "rt_err_str_big_val"},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("totb"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 24}, -8},
					},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
					[]any{alSym("tailcall"), "rt_str_alloc_slow", alSym("nbytes"), alSym("totb")},
				},
				[]any{alSym("hp-set"), alSym("nxt")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("nbytes")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_alloc_any",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u<="), alSym("nbytes"), 67108864},
				[]any{alSym("tailcall"), "rt_str_alloc", alSym("nbytes")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("nbytes"), 536870888},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("tailcall"),
				"rt_str_alloc_slow",
				alSym("nbytes"),
				[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 24}, -8},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_length",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{alSym("tailcall"), "rt_err_not_str_val"},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("fix-word"),
						[]any{
							alSym("shl"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 6},
							3,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_char_code_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("slen")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("i"), 0},
							[]any{alSym(">="), alSym("i"), alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b"),
								alSym("i8"),
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
									[]any{alSym("+"), 16, alSym("i")},
								},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("zext"), alSym("i64"), alSym("b")}, 3}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_append2",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{alSym("xor"), []any{alSym("val->i64"), alSym("a")}, 2},
								[]any{alSym("xor"), []any{alSym("val->i64"), alSym("b")}, 2},
							},
							7,
						},
						0,
					},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				},
				[]any{alSym("tailcall"), "rt_str_append2_slow", alSym("a"), alSym("b")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("la"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("a")}},
							6,
						},
					},
					[]any{
						alSym("lb"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
							6,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("la"), 0}, []any{alSym("ret"), alSym("b")}},
				[]any{alSym("if"), []any{alSym("=="), alSym("lb"), 0}, []any{alSym("ret"), alSym("a")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("n"), alSym("i64"), []any{alSym("+"), alSym("la"), alSym("lb")}},
						[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{
							alSym("nxt"),
							alSym("i64"),
							[]any{alSym("+"), alSym("cur"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 24}, -8}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("n"), 67108864},
							[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
						},
						[]any{alSym("tailcall"), "rt_str_append2_slow", alSym("a"), alSym("b")},
					},
					[]any{alSym("hp-set"), alSym("nxt")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("cur")},
						0,
						[]any{alSym("or"), []any{alSym("shl"), []any{alSym("-"), alSym("nxt"), alSym("cur")}, 8}, 16},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym("u<="), alSym("la"), 16},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("la"), 8},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("la"), 4},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("la"), 2},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("cur")},
											16,
											[]any{
												alSym("load"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("a")}},
												14,
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), alSym("cur")},
												16,
												[]any{
													alSym("load"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("a")}},
													14,
												},
											},
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("la")}},
												14,
												[]any{
													alSym("load"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, alSym("la")}},
													12,
												},
											},
										},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("cur")},
											16,
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("a")}},
												14,
											},
										},
										[]any{
											alSym("store"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("la")}},
											12,
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, alSym("la")}},
												10,
											},
										},
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("cur")},
										16,
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("a")}},
											14,
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("la")}},
										8,
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, alSym("la")}},
											6,
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("db"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("la")}}},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("lb"), 16},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("lb"), 8},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("lb"), 4},
												[]any{
													alSym("if"),
													[]any{alSym("u<"), alSym("lb"), 2},
													[]any{
														alSym("store"),
														alSym("i8"),
														[]any{alSym("i64->ptr"), alSym("db")},
														16,
														[]any{
															alSym("load"),
															alSym("i8"),
															[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
															14,
														},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("store"),
															alSym("i16"),
															[]any{alSym("i64->ptr"), alSym("db")},
															16,
															[]any{
																alSym("load"),
																alSym("i16"),
																[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
																14,
															},
														},
														[]any{
															alSym("store"),
															alSym("i16"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
															14,
															[]any{
																alSym("load"),
																alSym("i16"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}},
																12,
															},
														},
													},
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i32"),
														[]any{alSym("i64->ptr"), alSym("db")},
														16,
														[]any{
															alSym("load"),
															alSym("i32"),
															[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
															14,
														},
													},
													[]any{
														alSym("store"),
														alSym("i32"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
														12,
														[]any{
															alSym("load"),
															alSym("i32"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}},
															10,
														},
													},
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("db")},
													16,
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
														14,
													},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
													8,
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}},
														6,
													},
												},
											},
										},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
									},
								},
								[]any{
									alSym("tailcall"),
									"rt_str_fill_at",
									alSym("cur"),
									alSym("db"),
									[]any{alSym("val->i64"), alSym("b")},
									alSym("lb"),
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<="), alSym("lb"), 16},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("db"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("la")}}},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("lb"), 8},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("lb"), 4},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("lb"), 2},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("db")},
											16,
											[]any{
												alSym("load"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
												14,
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), alSym("db")},
												16,
												[]any{
													alSym("load"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
													14,
												},
											},
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
												14,
												[]any{
													alSym("load"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}},
													12,
												},
											},
										},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("db")},
											16,
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
												14,
											},
										},
										[]any{
											alSym("store"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
											12,
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}},
												10,
											},
										},
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("db")},
										16,
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("b")}},
											14,
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("db"), alSym("lb")}},
										8,
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, alSym("lb")}},
											6,
										},
									},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_str_fill_at",
								alSym("cur"),
								alSym("cur"),
								[]any{alSym("val->i64"), alSym("a")},
								alSym("la"),
							},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_str_fill2",
						alSym("cur"),
						[]any{alSym("val->i64"), alSym("a")},
						alSym("la"),
						[]any{alSym("val->i64"), alSym("b")},
						alSym("lb"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_fill2",
			[]any{
				[]any{alSym("dst"), alSym("i64")},
				[]any{alSym("wa"), alSym("i64")},
				[]any{alSym("la"), alSym("i64")},
				[]any{alSym("wb"), alSym("i64")},
				[]any{alSym("lb"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>="), alSym("la"), 64},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), 16}},
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), 14}},
					alSym("la"),
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("off"), alSym("i64"), 8},
						[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("la"), 8}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("dst")},
						16,
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wa")}, 14},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("la")}},
						8,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), alSym("la")}},
							6,
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("off"), alSym("lim")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("off")}},
							16,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wa"), alSym("off")}},
								14,
							},
						},
						[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
					},
				},
			},
			[]any{
				alSym("tailcall"),
				"rt_str_fill_at",
				alSym("dst"),
				[]any{alSym("+"), alSym("dst"), alSym("la")},
				alSym("wb"),
				alSym("lb"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_append2_slow",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("la"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
								8,
							},
						},
						[]any{
							alSym("lb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("la"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_sb_charge", 1},
							[]any{alSym("ret"), alSym("b")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("lb"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_sb_charge", 1},
							[]any{alSym("ret"), alSym("a")},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("+"), alSym("la"), alSym("lb")}, 6}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_alloc", []any{alSym("+"), alSym("la"), alSym("lb")}},
							},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
							[]any{alSym("oa"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 2}},
							[]any{alSym("ob"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 2}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("la"), 64},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("da"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}}},
									[]any{alSym("sa"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("oa"), 16}}},
									[]any{alSym("k"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("la")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("da"),
										alSym("k"),
										[]any{alSym("load"), alSym("i64"), alSym("sa"), alSym("k")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("la")},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("da"),
										alSym("k"),
										[]any{alSym("load"), alSym("i8"), alSym("sa"), alSym("k")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oa"), 16}},
								alSym("la"),
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("lb"), 64},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("db"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("la")}},
									},
									[]any{alSym("sb"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ob"), 16}}},
									[]any{alSym("k"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("lb")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("db"),
										alSym("k"),
										[]any{alSym("load"), alSym("i64"), alSym("sb"), alSym("k")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("lb")},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("db"),
										alSym("k"),
										[]any{alSym("load"), alSym("i8"), alSym("sb"), alSym("k")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("la")}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ob"), 16}},
								alSym("lb"),
							},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_append",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("tailcall"),
					"rt_variadic_string_append",
					[]any{nil},
					alSym("argc"),
					[]any{alSym("ptr->i64"), alSym("argv")},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tot"), alSym("i64"), 0}, []any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ws"),
								alSym("i64"),
								[]any{alSym("val->i64"), []any{alSym("loadx"), alSym("val"), alSym("argv"), alSym("i"), 8, 0}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
							[]any{
								alSym("tailcall"),
								"rt_variadic_string_append",
								[]any{nil},
								alSym("argc"),
								[]any{alSym("ptr->i64"), alSym("argv")},
							},
						},
						[]any{
							alSym("set!"),
							alSym("tot"),
							[]any{
								alSym("+"),
								alSym("tot"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tot"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{
							alSym("nxt"),
							alSym("i64"),
							[]any{alSym("+"), alSym("cur"), []any{alSym("and"), []any{alSym("+"), alSym("tot"), 24}, -8}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("tot"), 67108864},
							[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
						},
						[]any{
							alSym("tailcall"),
							"rt_variadic_string_append",
							[]any{nil},
							alSym("argc"),
							[]any{alSym("ptr->i64"), alSym("argv")},
						},
					},
					[]any{alSym("hp-set"), alSym("nxt")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("cur")},
						0,
						[]any{alSym("or"), []any{alSym("shl"), []any{alSym("-"), alSym("nxt"), alSym("cur")}, 8}, 16},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8, alSym("tot")},
					[]any{
						alSym("tailcall"),
						"rt_str_append_fill",
						alSym("cur"),
						alSym("argc"),
						[]any{alSym("ptr->i64"), alSym("argv")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_append_fill",
			[]any{
				[]any{alSym("dst"), alSym("i64")},
				[]any{alSym("argc"), alSym("i64")},
				[]any{alSym("argv"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("dw"), alSym("i64"), alSym("dst")}, []any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ws"),
								alSym("i64"),
								[]any{
									alSym("val->i64"),
									[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
								},
							},
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("n"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("n"), 16},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("n"), 8},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("n"), 4},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("n"), 2},
												[]any{
													alSym("store"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), alSym("dw")},
													16,
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ws")}, 14},
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), alSym("dw")},
														16,
														[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("ws")}, 14},
													},
													[]any{
														alSym("store"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
														14,
														[]any{
															alSym("load"),
															alSym("i16"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("n")}},
															12,
														},
													},
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("dw")},
													16,
													[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ws")}, 14},
												},
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
													12,
													[]any{
														alSym("load"),
														alSym("i32"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("n")}},
														10,
													},
												},
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("dw")},
												16,
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 14},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
												8,
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("n")}},
													6,
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("dw"), []any{alSym("+"), alSym("dw"), alSym("n")}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("off"), alSym("i64"), 8},
										[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("n"), 8}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("dw")},
										16,
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 14},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
										8,
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("n")}},
											6,
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("u<"), alSym("off"), alSym("lim")},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("off")}},
											16,
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), alSym("off")}},
												14,
											},
										},
										[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
									},
									[]any{
										alSym("set!"),
										alSym("dw"),
										[]any{alSym("+"), alSym("dw"), []any{alSym("+"), alSym("lim"), 8}},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_variadic_string_append",
			[]any{
				[]any{alSym("args"), alSym("val")},
				[]any{alSym("argc"), alSym("i64")},
				[]any{alSym("argv"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_sb_charge", []any{alSym("+"), 1, alSym("argc")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av"), alSym("i64"), alSym("argv")},
					[]any{alSym("tot"), alSym("i64"), 0},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("s"),
								alSym("val"),
								[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("i")},
							},
							[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("argc"), 1030},
									[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_efs_sapp"}, alSym("ws")},
									[]any{alSym("call-void"), "rt_err_not_str"},
								},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("tot"),
							[]any{
								alSym("+"),
								alSym("tot"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
									8,
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tot"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("call-void"),
					"rt_sb_charge",
					[]any{
						alSym("shr"),
						[]any{alSym("if"), []any{alSym("u>"), alSym("tot"), 67108864}, 67108864, alSym("tot")},
						6,
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot")}},
						[]any{alSym("dst_off"), alSym("i64"), 0},
						[]any{alSym("j"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("argc")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("s"),
									alSym("val"),
									[]any{alSym("call"), "rt_variadic_arg", alSym("args"), alSym("av"), alSym("j")},
								},
								[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
								[]any{
									alSym("slen"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
								},
								[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("slen"), 0},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("slen"), 64},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("da"),
												alSym("ptr"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("dst_off")},
												},
											},
											[]any{alSym("sa"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}}},
											[]any{alSym("k"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("slen")},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("da"),
												alSym("k"),
												[]any{alSym("load"), alSym("i64"), alSym("sa"), alSym("k")},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("slen")},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("da"),
												alSym("k"),
												[]any{alSym("load"), alSym("i8"), alSym("sa"), alSym("k")},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
									},
									[]any{
										alSym("memcpy"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("dst_off")},
										},
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
										alSym("slen"),
									},
								},
							},
							[]any{alSym("set!"), alSym("dst_off"), []any{alSym("+"), alSym("dst_off"), alSym("slen")}},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_join",
			[]any{[]any{alSym("lst"), alSym("val")}, []any{alSym("sep"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("sep")}, 7}, 2},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				},
				[]any{alSym("tailcall"), "rt_string_join_slow", alSym("lst"), alSym("sep")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("c"), alSym("i64"), []any{alSym("val->i64"), alSym("lst")}},
					[]any{alSym("cnt"), alSym("i64"), 0},
					[]any{alSym("sum"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), alSym("c"), 7}, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("we"),
								alSym("i64"),
								[]any{
									alSym("val->i64"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 7},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("we"), 7}, 2},
							[]any{alSym("tailcall"), "rt_string_join_slow", alSym("lst"), alSym("sep")},
						},
						[]any{
							alSym("set!"),
							alSym("sum"),
							[]any{
								alSym("+"),
								alSym("sum"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("we")}, 6},
							},
						},
						[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
						[]any{
							alSym("set!"),
							alSym("c"),
							[]any{
								alSym("val->i64"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 15},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("c"), 7},
					[]any{alSym("tailcall"), "rt_string_join_slow", alSym("lst"), alSym("sep")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cnt"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cnt"), 1},
					[]any{
						alSym("ret"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("lst")}},
							7,
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("tot"),
							alSym("i64"),
							[]any{
								alSym("+"),
								alSym("sum"),
								[]any{
									alSym("*"),
									[]any{alSym("-"), alSym("cnt"), 1},
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("sep")}},
										6,
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tot"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
							[]any{
								alSym("nxt"),
								alSym("i64"),
								[]any{alSym("+"), alSym("cur"), []any{alSym("and"), []any{alSym("+"), alSym("tot"), 24}, -8}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("tot"), 67108864},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							},
							[]any{alSym("tailcall"), "rt_string_join_slow", alSym("lst"), alSym("sep")},
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("cur")},
							0,
							[]any{alSym("or"), []any{alSym("shl"), []any{alSym("-"), alSym("nxt"), alSym("cur")}, 8}, 16},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8, alSym("tot")},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("sep")}},
									6,
								},
								0,
							},
							[]any{
								alSym("tailcall"),
								"rt_str_join_fill0",
								alSym("cur"),
								[]any{alSym("val->i64"), alSym("lst")},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_str_join_fill",
							alSym("cur"),
							[]any{alSym("val->i64"), alSym("lst")},
							[]any{alSym("val->i64"), alSym("sep")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_join_fill0",
			[]any{[]any{alSym("dst"), alSym("i64")}, []any{alSym("c"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
					[]any{alSym("cv"), alSym("val"), []any{alSym("i64->val"), alSym("c")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cv")}, 7},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wv"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cv"), 7}}},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), []any{alSym("load"), alSym("i64"), alSym("wv"), 6}, 16},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("wv"), 6}}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("n"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("n"), 8},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("n"), 4},
												[]any{
													alSym("if"),
													[]any{alSym("u<"), alSym("n"), 2},
													[]any{
														alSym("store"),
														alSym("i8"),
														alSym("dp"),
														16,
														[]any{alSym("load"), alSym("i8"), alSym("wv"), 14},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("store"),
															alSym("i16"),
															alSym("dp"),
															16,
															[]any{alSym("load"), alSym("i16"), alSym("wv"), 14},
														},
														[]any{
															alSym("store"),
															alSym("i16"),
															[]any{alSym("ptr+"), alSym("dp"), alSym("n")},
															14,
															[]any{
																alSym("load"),
																alSym("i16"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("wv")}, alSym("n")}},
																12,
															},
														},
													},
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i32"),
														alSym("dp"),
														16,
														[]any{alSym("load"), alSym("i32"), alSym("wv"), 14},
													},
													[]any{
														alSym("store"),
														alSym("i32"),
														[]any{alSym("ptr+"), alSym("dp"), alSym("n")},
														12,
														[]any{
															alSym("load"),
															alSym("i32"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("wv")}, alSym("n")}},
															10,
														},
													},
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													16,
													[]any{alSym("load"), alSym("i64"), alSym("wv"), 14},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("ptr+"), alSym("dp"), alSym("n")},
													8,
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("wv")}, alSym("n")}},
														6,
													},
												},
											},
										},
										[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), alSym("n")}},
									},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("wv"), 6}},
									[]any{alSym("off"), alSym("i64"), 8},
									[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("n"), 8}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("dp"),
									16,
									[]any{alSym("load"), alSym("i64"), alSym("wv"), 14},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("ptr+"), alSym("dp"), alSym("n")},
									8,
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("wv")}, alSym("n")}},
										6,
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("off"), alSym("lim")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("ptr+"), alSym("dp"), alSym("off")},
										16,
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("val->i64"), alSym("wv")}, alSym("off")}},
											14,
										},
									},
									[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
								},
								[]any{
									alSym("set!"),
									alSym("dp"),
									[]any{alSym("ptr+"), alSym("dp"), []any{alSym("+"), alSym("lim"), 8}},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("cv"), []any{alSym("load"), alSym("val"), alSym("cv"), 15}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_join_fill",
			[]any{
				[]any{alSym("dst"), alSym("i64")},
				[]any{alSym("c"), alSym("i64")},
				[]any{alSym("wsep"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("dw"), alSym("i64"), alSym("dst")}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("we"),
								alSym("i64"),
								[]any{
									alSym("val->i64"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 7},
								},
							},
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("we")}, 6},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("n"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("n"), 16},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("n"), 8},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("n"), 4},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("n"), 2},
												[]any{
													alSym("store"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), alSym("dw")},
													16,
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("we")}, 14},
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), alSym("dw")},
														16,
														[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("we")}, 14},
													},
													[]any{
														alSym("store"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
														14,
														[]any{
															alSym("load"),
															alSym("i16"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("we"), alSym("n")}},
															12,
														},
													},
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("dw")},
													16,
													[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("we")}, 14},
												},
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
													12,
													[]any{
														alSym("load"),
														alSym("i32"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("we"), alSym("n")}},
														10,
													},
												},
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("dw")},
												16,
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("we")}, 14},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
												8,
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("we"), alSym("n")}},
													6,
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("dw"), []any{alSym("+"), alSym("dw"), alSym("n")}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("off"), alSym("i64"), 8},
										[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("n"), 8}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("dw")},
										16,
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("we")}, 14},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("n")}},
										8,
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("we"), alSym("n")}},
											6,
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("u<"), alSym("off"), alSym("lim")},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("off")}},
											16,
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("we"), alSym("off")}},
												14,
											},
										},
										[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
									},
									[]any{
										alSym("set!"),
										alSym("dw"),
										[]any{alSym("+"), alSym("dw"), []any{alSym("+"), alSym("lim"), 8}},
									},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("c"),
						[]any{
							alSym("val->i64"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c")}, 15},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("c"), 7}, []any{alSym("break")}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sl"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wsep")}, 6},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("sl"), 16},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("sl"), 8},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("sl"), 4},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("sl"), 2},
											[]any{
												alSym("store"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), alSym("dw")},
												16,
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("wsep")}, 14},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), alSym("dw")},
													16,
													[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("wsep")}, 14},
												},
												[]any{
													alSym("store"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("sl")}},
													14,
													[]any{
														alSym("load"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wsep"), alSym("sl")}},
														12,
													},
												},
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("dw")},
												16,
												[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("wsep")}, 14},
											},
											[]any{
												alSym("store"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("sl")}},
												12,
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wsep"), alSym("sl")}},
													10,
												},
											},
										},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("dw")},
											16,
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wsep")}, 14},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("sl")}},
											8,
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wsep"), alSym("sl")}},
												6,
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("dw"), []any{alSym("+"), alSym("dw"), alSym("sl")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("off"), alSym("i64"), 8},
									[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("sl"), 8}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("dw")},
									16,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wsep")}, 14},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("sl")}},
									8,
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wsep"), alSym("sl")}},
										6,
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("off"), alSym("lim")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dw"), alSym("off")}},
										16,
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wsep"), alSym("off")}},
											14,
										},
									},
									[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
								},
								[]any{
									alSym("set!"),
									alSym("dw"),
									[]any{alSym("+"), alSym("dw"), []any{alSym("+"), alSym("lim"), 8}},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_string_join_slow",
			[]any{[]any{alSym("lst"), alSym("val")}, []any{alSym("sep"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wsep"), alSym("i64"), []any{alSym("val->i64"), alSym("sep")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wsep"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("call-void"), "rt_sb_charge", 1},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("cur"), alSym("val"), alSym("lst")},
						[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
						[]any{alSym("cnt"), alSym("i64"), 0},
						[]any{alSym("sum"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{alSym("call-void"), "rt_sb_charge", 1},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("we"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("we"), 7}, 2},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_err_not_str"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("elen"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("we"), 2}},
											8,
										},
									},
								},
								[]any{alSym("set!"), alSym("sum"), []any{alSym("+"), alSym("sum"), alSym("elen")}},
								[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("cnt"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("cnt"), 1},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("lst")}, 1}},
								8,
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("seplen"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sep")}, 2}},
									8,
								},
							},
							[]any{
								alSym("tot"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("sum"),
									[]any{alSym("*"), []any{alSym("-"), alSym("cnt"), 1}, alSym("seplen")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tot"), 0},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{
								alSym("call-void"),
								"rt_sb_charge",
								[]any{
									alSym("shr"),
									[]any{alSym("if"), []any{alSym("u>"), alSym("tot"), 67108864}, 67108864, alSym("tot")},
									6,
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot")}},
								[]any{alSym("dst_off"), alSym("i64"), 0},
								[]any{alSym("c2"), alSym("val"), alSym("lst")},
								[]any{alSym("fst"), alSym("i64"), 1},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("c2")}, 7}, 1},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("fst"), 0},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sep")}, 2}},
											[]any{
												alSym("sl"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
											},
											[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("sl"), 0},
											[]any{
												alSym("memcpy"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("dst_off")},
												},
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
												alSym("sl"),
											},
										},
										[]any{alSym("set!"), alSym("dst_off"), []any{alSym("+"), alSym("dst_off"), alSym("sl")}},
									},
								},
								[]any{alSym("set!"), alSym("fst"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("cp"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
										},
										[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
										[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
										[]any{alSym("oe"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("el")}, 2}},
										[]any{
											alSym("el_len"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oe")}, 8},
										},
										[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("el_len"), 0},
										[]any{
											alSym("memcpy"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("dst_off")},
											},
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oe"), 16}},
											alSym("el_len"),
										},
									},
									[]any{alSym("set!"), alSym("dst_off"), []any{alSym("+"), alSym("dst_off"), alSym("el_len")}},
									[]any{alSym("set!"), alSym("c2"), alSym("tl")},
								},
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_substring",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("or"),
								[]any{alSym("xor"), []any{alSym("val->i64"), alSym("s")}, 2},
								[]any{
									alSym("or"),
									[]any{alSym("val->i64"), alSym("start")},
									[]any{alSym("val->i64"), alSym("end")},
								},
							},
							7,
						},
						0,
					},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				},
				[]any{alSym("tailcall"), "rt_substring_slow", alSym("s"), alSym("start"), alSym("end")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("s")}},
							6,
						},
					},
					[]any{
						alSym("si"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("start")}, 3},
					},
					[]any{alSym("ei"), alSym("i64"), []any{alSym("sar"), []any{alSym("val->i64"), alSym("end")}, 3}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("si"), alSym("slen")},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("si"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), alSym("slen")}},
							[]any{alSym("if"), []any{alSym("<"), alSym("si"), 0}, []any{alSym("set!"), alSym("si"), 0}},
						},
						[]any{alSym("set!"), alSym("si"), alSym("slen")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("ei"), alSym("slen")},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("ei"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("ei"), []any{alSym("+"), alSym("ei"), alSym("slen")}},
							[]any{alSym("if"), []any{alSym("<"), alSym("ei"), 0}, []any{alSym("set!"), alSym("ei"), 0}},
						},
						[]any{alSym("set!"), alSym("ei"), alSym("slen")},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("-"), alSym("ei"), alSym("si")}}},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("n"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("n"), alSym("slen")},
						[]any{alSym("ret"), alSym("s")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
							[]any{
								alSym("nxt"),
								alSym("i64"),
								[]any{alSym("+"), alSym("cur"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 24}, -8}},
							},
							[]any{
								alSym("w"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, alSym("si")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("n"), 67108864},
								[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
							},
							[]any{alSym("tailcall"), "rt_substring_slow", alSym("s"), alSym("start"), alSym("end")},
						},
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, -8, 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("cur")},
							0,
							[]any{alSym("or"), []any{alSym("shl"), []any{alSym("-"), alSym("nxt"), alSym("cur")}, 8}, 16},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8, alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("n"), 16},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("n"), 8},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("n"), 4},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("n"), 2},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), alSym("cur")},
												16,
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("w")}, 14},
											},
											[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), alSym("cur")},
												16,
												[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("w")}, 14},
											},
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("n")}},
												14,
												[]any{
													alSym("load"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
													12,
												},
											},
											[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
										},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("cur")},
											16,
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("w")}, 14},
										},
										[]any{
											alSym("store"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("n")}},
											12,
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
												10,
											},
										},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("cur")},
										16,
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 14},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("n")}},
										8,
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
											6,
										},
									},
									[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 2}}},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_str_fill_long", alSym("cur"), alSym("w"), alSym("n")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_fill_long",
			[]any{
				[]any{alSym("dst"), alSym("i64")},
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>="), alSym("n"), 64},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), 16}},
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), 14}},
					alSym("n"),
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("off"), alSym("i64"), 8},
						[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("n"), 8}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("dst")},
						16,
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 14},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("n")}},
						8,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
							6,
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("off"), alSym("lim")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("off")}},
							16,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("off")}},
								14,
							},
						},
						[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 2}}},
		},
		[]any{
			alSym("routine"),
			"rt_str_fill_at",
			[]any{
				[]any{alSym("dst"), alSym("i64")},
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u<="), alSym("n"), 16},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("n"), 8},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("n"), 4},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("n"), 2},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("d")},
								16,
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("w")}, 14},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), alSym("d")},
									16,
									[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("w")}, 14},
								},
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("n")}},
									14,
									[]any{
										alSym("load"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
										12,
									},
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("d")},
								16,
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("w")}, 14},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("n")}},
								12,
								[]any{
									alSym("load"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
									10,
								},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("d")},
							16,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 14},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("n")}},
							8,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
								6,
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("n"), 64},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), 16}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), 14}},
						alSym("n"),
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("off"), alSym("i64"), 8},
							[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("n"), 8}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("d")},
							16,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 14},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("n")}},
							8,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("n")}},
								6,
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("off"), alSym("lim")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("d"), alSym("off")}},
								16,
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("off")}},
									14,
								},
							},
							[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
						},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 2}}},
		},
		[]any{
			alSym("routine"),
			"rt_substring_slow",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("w1"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("w2"), alSym("i64"), []any{alSym("val->i64"), alSym("end")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w1"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("w1"), 3}},
						[]any{alSym("ei"), alSym("i64"), []any{alSym("sar"), alSym("w2"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("si"), 0},
						[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), alSym("slen")}},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("si"), 0}, []any{alSym("set!"), alSym("si"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("si"), alSym("slen")},
						[]any{alSym("set!"), alSym("si"), alSym("slen")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("ei"), 0},
						[]any{alSym("set!"), alSym("ei"), []any{alSym("+"), alSym("ei"), alSym("slen")}},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("ei"), 0}, []any{alSym("set!"), alSym("ei"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("ei"), alSym("slen")},
						[]any{alSym("set!"), alSym("ei"), alSym("slen")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sub_len"), alSym("i64"), []any{alSym("-"), alSym("ei"), alSym("si")}}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("sub_len"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_sb_charge", 1},
								[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("sub_len"), 6}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub_len"), alSym("slen")},
							[]any{alSym("ret"), alSym("s")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("sub_len")}},
								[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
								[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("os"), 16}, alSym("si")}},
								alSym("sub_len"),
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_string_downcase_slow",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
							8,
						},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_sb_charge",
					[]any{alSym("+"), 1, []any{alSym("shr"), alSym("slen"), 6}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("slen"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}},
						},
						[]any{alSym("m80"), alSym("i64"), -9187201950435737472},
						[]any{alSym("c3f"), alSym("i64"), 4557430888798830399},
						[]any{alSym("c25"), alSym("i64"), 2676586395008836901},
						[]any{alSym("has_up"), alSym("i64"), 0},
						[]any{alSym("si"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("si"), 8}, alSym("slen")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("si")}}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("w"), alSym("m80")}, 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("and"),
											[]any{
												alSym("xor"),
												[]any{alSym("+"), alSym("w"), alSym("c3f")},
												[]any{alSym("+"), alSym("w"), alSym("c25")},
											},
											alSym("m80"),
										},
										0,
									},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("has_up"), 1}, []any{alSym("break")}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("e8"), alSym("i64"), []any{alSym("+"), alSym("si"), 8}},
										[]any{alSym("j"), alSym("i64"), alSym("si")},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("j"), alSym("e8")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("c"),
													alSym("i64"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("j")}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), []any{alSym("-"), alSym("c"), 65}, 26},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("has_up"), 1}, []any{alSym("break")}},
											},
										},
										[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
									},
									[]any{alSym("if"), []any{alSym("!="), alSym("has_up"), 0}, []any{alSym("break")}},
								},
							},
						},
						[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 8}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("has_up"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("si"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("si")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), []any{alSym("-"), alSym("c"), 65}, 26},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("has_up"), 1}, []any{alSym("break")}},
								},
							},
							[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("has_up"), 0}, []any{alSym("ret"), alSym("s")}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("slen")}},
						[]any{
							alSym("oo"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
						},
						[]any{
							alSym("os"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
						},
						[]any{alSym("m80"), alSym("i64"), -9187201950435737472},
						[]any{alSym("c3f"), alSym("i64"), 4557430888798830399},
						[]any{alSym("c25"), alSym("i64"), 2676586395008836901},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("w"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), alSym("i")}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("w"), alSym("m80")}, 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("up"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{
													alSym("xor"),
													[]any{alSym("+"), alSym("w"), alSym("c3f")},
													[]any{alSym("+"), alSym("w"), alSym("c25")},
												},
												alSym("m80"),
											},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), alSym("i")}},
										0,
										[]any{alSym("or"), alSym("w"), []any{alSym("shr"), alSym("up"), 2}},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("e8"), alSym("i64"), []any{alSym("+"), alSym("i"), 8}},
										[]any{alSym("j"), alSym("i64"), alSym("i")},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("j"), alSym("e8")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("c"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("os")}, alSym("j")},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), []any{alSym("-"), alSym("c"), 65}, 26},
												[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 32}},
											},
											[]any{
												alSym("store"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), alSym("oo")},
												alSym("j"),
												[]any{alSym("trunc"), alSym("i8"), alSym("c")},
											},
											[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("os")}, alSym("i")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("c"), 65}, 26},
								[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 32}},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("oo")},
								alSym("i"),
								[]any{alSym("trunc"), alSym("i8"), alSym("c")},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_downcase",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{alSym("tailcall"), "rt_err_not_str_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("tailcall"), "rt_string_downcase_slow", alSym("s")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("slen"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}}},
							[]any{alSym("w"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("slen"), 8},
							[]any{
								alSym("set!"),
								alSym("w"),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), alSym("sp"), 0},
									[]any{alSym("shr"), -1, []any{alSym("shl"), []any{alSym("-"), 8, alSym("slen")}, 3}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("si"), alSym("i64"), 0},
									[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("slen"), 8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("si"), alSym("lim")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("cw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("si")}},
											[]any{alSym("lo"), alSym("i64"), []any{alSym("and"), alSym("cw"), 9187201950435737471}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{
													alSym("and"),
													[]any{
														alSym("and"),
														[]any{
															alSym("xor"),
															[]any{alSym("+"), alSym("lo"), 4557430888798830399},
															[]any{alSym("+"), alSym("lo"), 2676586395008836901},
														},
														[]any{alSym("xor"), alSym("cw"), -1},
													},
													-9187201950435737472,
												},
												0,
											},
											[]any{alSym("tailcall"), "rt_string_downcase_slow", alSym("s")},
										},
									},
									[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 8}},
								},
								[]any{alSym("set!"), alSym("w"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("lim")}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("lo"), alSym("i64"), []any{alSym("and"), alSym("w"), 9187201950435737471}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{
											alSym("and"),
											[]any{
												alSym("xor"),
												[]any{alSym("+"), alSym("lo"), 4557430888798830399},
												[]any{alSym("+"), alSym("lo"), 2676586395008836901},
											},
											[]any{alSym("xor"), alSym("w"), -1},
										},
										-9187201950435737472,
									},
									0,
								},
								[]any{alSym("tailcall"), "rt_string_downcase_slow", alSym("s")},
							},
						},
						[]any{alSym("ret"), alSym("s")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_ref",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("slen")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("i"), 0},
							[]any{alSym(">="), alSym("i"), alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 1}},
							[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
							[]any{
								alSym("b"),
								alSym("i8"),
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
									alSym("i"),
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
							0,
							alSym("b"),
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_char_code",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{alSym("tailcall"), "rt_err_not_str_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("slen"), 0},
						[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b"),
								alSym("i8"),
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("w")}, 14},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("zext"), alSym("i64"), alSym("b")}, 3}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_symbol_to_string",
			[]any{[]any{alSym("sym"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sym")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("-"), alSym("w"), 3}, 7}, 0},
					[]any{alSym("ret"), []any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("w")}, 5}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), 7},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_nil"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), []any{alSym("val->i64"), []any{alSym("true")}}},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_t"}},
				},
				[]any{alSym("tailcall"), "rt_err_type_val"},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_to_symbol",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("os"), alSym("i64"), []any{alSym("-"), alSym("ws"), 2}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("slen"), 1},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c0"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
											0,
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("c0"), 116}, []any{alSym("=="), alSym("c0"), 84}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tv"), alSym("i64"), []any{alSym("val->i64"), []any{alSym("true")}}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("tv"), 7},
										[]any{alSym("ret"), []any{alSym("i64->val"), alSym("tv")}},
									},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("h"), alSym("i64"), -3750763034362895579}, []any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
												alSym("i"),
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("c"), 65}, []any{alSym("<="), alSym("c"), 90}},
									[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 32}},
								},
								[]any{
									alSym("set!"),
									alSym("h"),
									[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("c")}, 1099511628211},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-head")}}},
							[]any{
								alSym("while"),
								[]any{alSym("!="), alSym("cur"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
										alSym("h"),
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("nv"),
												alSym("val"),
												[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
											},
											[]any{alSym("no"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nv")}, 2}},
											[]any{
												alSym("nl"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("no")}, 8},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("nl"), alSym("slen")},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("eq_p"), alSym("i64"), 1}, []any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("slen")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("c1"),
																alSym("i64"),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{
																		alSym("load"),
																		alSym("i8"),
																		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
																		alSym("k"),
																	},
																},
															},
															[]any{
																alSym("c2"),
																alSym("i64"),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{
																		alSym("load"),
																		alSym("i8"),
																		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("no"), 16}},
																		alSym("k"),
																	},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("and"), []any{alSym(">="), alSym("c1"), 65}, []any{alSym("<="), alSym("c1"), 90}},
															[]any{alSym("set!"), alSym("c1"), []any{alSym("+"), alSym("c1"), 32}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("c1"), alSym("c2")},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("eq_p"), 0}, []any{alSym("break")}},
														},
														[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("eq_p"), 0},
													[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 3}}},
												},
											},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("cur"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_b_string_downcase", alSym("s")}},
								[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
								[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
								[]any{alSym("head"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-head")}},
							},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8216},
							[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("nm")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("h")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, alSym("head")},
							[]any{alSym("tc-store"), alSym("weak-sym-head"), alSym("p")},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 3}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_intern_buf",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("n")}}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}}},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
							[]any{alSym("i64->ptr"), alSym("buf")},
							alSym("n"),
						},
					},
				},
				[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("s")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sym",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 3}, []any{alSym("ret"), alSym("x")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("x")},
				},
				[]any{alSym("call-void"), "rt_err_user"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_str",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("ret"), alSym("x")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 3}, []any{alSym("=="), alSym("w"), 7}},
					[]any{alSym("tailcall"), "rt_b_symbol_to_string", alSym("x")},
				},
				[]any{alSym("tailcall"), "rt_b_format_sexp", alSym("x")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_number_to_string",
			[]any{[]any{alSym("n"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("n")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("x"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}},
						[]any{alSym("neg"), alSym("i64"), []any{alSym("if"), []any{alSym("<"), alSym("x"), 0}, 1, 0}},
						[]any{
							alSym("u"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("x"), 0},
								[]any{alSym("-"), 0, alSym("x")},
								alSym("x"),
							},
						},
						[]any{alSym("tmp"), alSym("i64"), alSym("u")},
						[]any{alSym("nd"), alSym("i64"), 1},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u>="), alSym("tmp"), 10},
						[]any{alSym("set!"), alSym("nd"), []any{alSym("+"), alSym("nd"), 1}},
						[]any{alSym("set!"), alSym("tmp"), []any{alSym("udiv"), alSym("tmp"), 10}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("tot"), alSym("i64"), []any{alSym("+"), alSym("nd"), alSym("neg")}},
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot")}},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
							[]any{alSym("idx"), alSym("i64"), []any{alSym("-"), alSym("tot"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u>="), alSym("u"), 10},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("d"), alSym("i64"), []any{alSym("+"), []any{alSym("urem"), alSym("u"), 10}, 48}}},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
									alSym("idx"),
									[]any{alSym("trunc"), alSym("i8"), alSym("d")},
								},
								[]any{alSym("set!"), alSym("u"), []any{alSym("udiv"), alSym("u"), 10}},
								[]any{alSym("set!"), alSym("idx"), []any{alSym("-"), alSym("idx"), 1}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
							alSym("idx"),
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("u"), 48}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("neg"), 0},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								0,
								[]any{alSym("trunc"), alSym("i8"), 45},
							},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_to_number",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("os"), alSym("i64"), []any{alSym("-"), alSym("ws"), 2}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
						},
						[]any{alSym("i"), alSym("i64"), 0},
						[]any{alSym("sign"), alSym("i64"), 1},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
											alSym("i"),
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("c"), 32},
									[]any{alSym("=="), alSym("c"), 10},
									[]any{alSym("=="), alSym("c"), 9},
									[]any{alSym("=="), alSym("c"), 13},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{alSym("break")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
											alSym("i"),
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("c"), 45},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("sign"), -1},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("c"), 43},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("acc"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("d"),
										alSym("i64"),
										[]any{
											alSym("-"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
													alSym("i"),
												},
											},
											48,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
									[]any{alSym("break")},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("+"), []any{alSym("*"), alSym("acc"), 10}, alSym("d")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("*"), alSym("acc"), alSym("sign")}, 3}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_int",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("ret"), alSym("x")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_string_to_number", alSym("x")},
				},
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
	}
}

// Returns M4a core vector ops, f64 boxing, polymorphic len/at/put stubs, S-exp formatter, print, and error routines.
func xaAirRtCoreVecIoRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_vec_slow",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("argc"), 33554432},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}},
					[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("argc"), 3}}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("argc")},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("argc"), 0},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
						[]any{alSym("i64->ptr"), alSym("av")},
						[]any{alSym("shl"), alSym("argc"), 3},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vec",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("argc"), 33554432},
				[]any{alSym("tailcall"), "rt_vec_slow", alSym("argc"), alSym("argv")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("bytes"), alSym("i64"), []any{alSym("shl"), alSym("argc"), 3}},
					[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, alSym("bytes")}},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
					[]any{alSym("tailcall"), "rt_vec_slow", alSym("argc"), alSym("argv")},
				},
				[]any{alSym("hp-set"), alSym("nxt")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("argc")},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("bytes"), 32},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("ptr+"), alSym("pp"), 16}},
								[]any{alSym("sp"), alSym("ptr"), alSym("argv")},
								[]any{alSym("end32"), alSym("i64"), []any{alSym("-"), alSym("nxt"), 32}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), []any{alSym("ptr->i64"), alSym("dp")}, alSym("end32")},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("dp"),
									0,
									[]any{alSym("load"), alSym("val"), alSym("sp"), 0},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("dp"),
									8,
									[]any{alSym("load"), alSym("val"), alSym("sp"), 8},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("dp"),
									16,
									[]any{alSym("load"), alSym("val"), alSym("sp"), 16},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("dp"),
									24,
									[]any{alSym("load"), alSym("val"), alSym("sp"), 24},
								},
								[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 32}},
								[]any{alSym("set!"), alSym("sp"), []any{alSym("ptr+"), alSym("sp"), 32}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ts"),
										alSym("ptr"),
										[]any{alSym("ptr+"), alSym("argv"), []any{alSym("-"), alSym("bytes"), 32}},
									},
									[]any{alSym("td"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("end32")}},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("td"),
									0,
									[]any{alSym("load"), alSym("val"), alSym("ts"), 0},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("td"),
									8,
									[]any{alSym("load"), alSym("val"), alSym("ts"), 8},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("td"),
									16,
									[]any{alSym("load"), alSym("val"), alSym("ts"), 16},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("td"),
									24,
									[]any{alSym("load"), alSym("val"), alSym("ts"), 24},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("bytes"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("val"),
									alSym("pp"),
									16,
									[]any{alSym("load"), alSym("val"), alSym("argv"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>="), alSym("bytes"), 16},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("val"),
											alSym("pp"),
											24,
											[]any{alSym("load"), alSym("val"), alSym("argv"), 8},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("bytes"), 24},
											[]any{
												alSym("store"),
												alSym("val"),
												alSym("pp"),
												32,
												[]any{alSym("load"), alSym("val"), alSym("argv"), 16},
											},
										},
									},
								},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("hdr"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
						},
						[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
						[]any{
							alSym("ret"),
							[]any{alSym("fix-word"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("sub"), 104},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									8,
								},
								3,
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f64_box",
			[]any{[]any{alSym("x"), alSym("f64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), 16}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
					[]any{
						alSym("progn"),
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 4312},
							[]any{alSym("store"), alSym("f64"), alSym("pp"), 8, alSym("x")},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}}},
						},
					},
					[]any{alSym("tailcall"), "rt_f64_box_slow", alSym("x")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_f64_box_slow",
			[]any{[]any{alSym("x"), alSym("f64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("bits"), alSym("i64"), []any{alSym("f64->bits"), alSym("x")}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 4312},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("bits")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_vref"}, alSym("wv")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sub"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
									0,
								},
								248,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 120},
						[]any{alSym("tailcall"), "rt_vec_ref_raw", alSym("v"), alSym("idx"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 152},
						[]any{alSym("tailcall"), "rt_vec_ref_raw", alSym("v"), alSym("idx"), 1},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("sub"), 104},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_vref"}, alSym("wv")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
									8,
								},
							},
							[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("i"), 0},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("loadx"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
								alSym("i"),
								8,
								16,
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_vec_ref_raw",
			[]any{
				[]any{alSym("col"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("is_i64"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("oc"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("col")}, 5}},
					[]any{
						alSym("hdr"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oc")}, 0},
					},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
					},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
					[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("i"), 0},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("i"), 0},
					[]any{
						alSym("ret"),
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("oc")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("is_i64"), 0},
					[]any{
						alSym("tailcall"),
						"rt_i64_to_val",
						[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
					},
					[]any{
						alSym("tailcall"),
						"rt_f64_box",
						[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_try_unbox_i64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("tag"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tag"), 0},
					[]any{alSym("ret"), []any{alSym("sar"), alSym("w"), 3}, 1},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("tag"), 6}, []any{alSym("ret"), 0, 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 6}}},
						[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 16}},
					},
					[]any{alSym("if"), []any{alSym("u>"), alSym("n"), 2}, []any{alSym("ret"), 0, 0}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("mag"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("n"), 0},
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 24}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 2},
							[]any{
								alSym("set!"),
								alSym("mag"),
								[]any{
									alSym("or"),
									alSym("mag"),
									[]any{
										alSym("shl"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 28}},
										32,
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("load"), alSym("i64"), alSym("p"), 8}, 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("mag"), -9223372036854775808},
									[]any{alSym("ret"), 0, 0},
								},
								[]any{alSym("ret"), []any{alSym("-"), 0, alSym("mag")}, 1},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("mag"), 0}, []any{alSym("ret"), 0, 0}},
						[]any{alSym("ret"), alSym("mag"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_vec_set_raw",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("replacement"), alSym("val")},
				[]any{alSym("sub"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("totb"),
						alSym("i64"),
						[]any{
							alSym("shr"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
								0,
							},
							8,
						},
					},
					[]any{alSym("n"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("totb"), 8}, 3}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
					[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
					[]any{alSym("raw_bits"), alSym("i64"), 0},
					[]any{alSym("raw_ok"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("i"), 0},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("i"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 152},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("bits"), alSym("i64")}, []any{alSym("ok"), alSym("i64")}},
							[]any{alSym("call"), "rt_try_unbox_i64", alSym("replacement")},
							[]any{alSym("set!"), alSym("raw_bits"), alSym("bits")},
							[]any{alSym("set!"), alSym("raw_ok"), alSym("ok")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("replacement")}}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 5},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}, 248},
											216,
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("raw_bits"), []any{alSym("load"), alSym("i64"), alSym("p"), 8}},
											[]any{alSym("set!"), alSym("raw_ok"), 1},
										},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("raw_ok"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{
								alSym("src"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							},
						},
						[]any{alSym("memcpy"), []any{alSym("i64->ptr"), alSym("p")}, alSym("src"), alSym("totb")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("p")},
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("sub")},
						},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("i"),
							8,
							8,
							alSym("raw_bits"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rev"), alSym("val"), []any{nil}}, []any{alSym("j"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("j"), alSym("i")},
										alSym("replacement"),
										[]any{
											alSym("call"),
											"rt_vec_ref_raw",
											alSym("v"),
											[]any{alSym("fix-word"), []any{alSym("shl"), alSym("j"), 3}},
											[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 152}, 1, 0},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("rev"), []any{alSym("call"), "rt_b_cons", alSym("el"), alSym("rev")}},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("size"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("size")}},
							[]any{alSym("cur"), alSym("val"), alSym("rev")},
							[]any{alSym("j2"), alSym("i64"), []any{alSym("-"), alSym("n"), 1}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("p")},
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("size"), 8}, 104},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8, alSym("n")},
						[]any{
							alSym("while"),
							[]any{alSym(">="), alSym("j2"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									},
								},
								[]any{
									alSym("storex"),
									alSym("val"),
									[]any{alSym("i64->ptr"), alSym("p")},
									alSym("j2"),
									8,
									16,
									[]any{alSym("load"), alSym("val"), alSym("cp"), 8},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
							},
							[]any{alSym("set!"), alSym("j2"), []any{alSym("-"), alSym("j2"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_vset"}, alSym("wv")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sub"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
									0,
								},
								248,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
						[]any{
							alSym("tailcall"),
							"rt_vec_set_raw",
							alSym("v"),
							alSym("idx"),
							alSym("val_v"),
							alSym("sub"),
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("sub"), 104},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_vset"}, alSym("wv")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
								8,
							},
						},
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("i64->ptr"), alSym("ov")},
							alSym("totb"),
						},
						[]any{
							alSym("storex"),
							alSym("val"),
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("i"),
							8,
							16,
							alSym("val_v"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), 7},
					[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_string_length", alSym("v")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 1},
					[]any{alSym("tailcall"), "rt_b_length", alSym("v")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{alSym("=="), alSym("sub"), 120},
								[]any{alSym("=="), alSym("sub"), 152},
							},
							[]any{alSym("tailcall"), "rt_b_vec_len", alSym("v")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_len_type", alSym("v")},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_at",
			[]any{[]any{alSym("col"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("col")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_char_code_at", alSym("col"), alSym("idx")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("=="), alSym("w"), 7}},
					[]any{alSym("tailcall"), "rt_b_nth", alSym("idx"), alSym("col")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{alSym("=="), alSym("sub"), 120},
								[]any{alSym("=="), alSym("sub"), 152},
							},
							[]any{alSym("tailcall"), "rt_b_vec_ref", alSym("col"), alSym("idx")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_user"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_put",
			[]any{
				[]any{alSym("col"), alSym("val")},
				[]any{alSym("k"), alSym("val")},
				[]any{alSym("v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("col")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{alSym("=="), alSym("sub"), 120},
								[]any{alSym("=="), alSym("sub"), 152},
							},
							[]any{alSym("tailcall"), "rt_b_vec_set", alSym("col"), alSym("k"), alSym("v")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_not_vec"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_quote_str",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("os0"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os0")}, 8},
					},
					[]any{alSym("extra"), alSym("i64"), 2},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("slen")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os0"), 16}},
										alSym("i"),
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("c"), 34}, []any{alSym("=="), alSym("c"), 92}},
							[]any{alSym("set!"), alSym("extra"), []any{alSym("+"), alSym("extra"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{alSym("call"), "rt_str_alloc", []any{alSym("+"), alSym("slen"), alSym("extra")}},
						},
						[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
						[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
						[]any{alSym("wp"), alSym("i64"), 1},
						[]any{alSym("j"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i8"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
						0,
						[]any{alSym("trunc"), alSym("i8"), 34},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
											alSym("j"),
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("c"), 34}, []any{alSym("=="), alSym("c"), 92}},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
										alSym("wp"),
										[]any{alSym("trunc"), alSym("i8"), 92},
									},
									[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
								},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								alSym("wp"),
								[]any{alSym("trunc"), alSym("i8"), alSym("c")},
							},
							[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
					},
					[]any{
						alSym("store"),
						alSym("i8"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
						alSym("wp"),
						[]any{alSym("trunc"), alSym("i8"), 34},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_format_sexp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), 7},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_nil"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), []any{alSym("val->i64"), []any{alSym("true")}}},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_t"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_quote_str", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 3},
					[]any{alSym("tailcall"), "rt_b_symbol_to_string", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 4},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_clo_str"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_big_str"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 1},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("hd"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("x")}},
							[]any{alSym("hs"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("hd")}},
							[]any{
								alSym("acc"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_append2", []any{alSym("data"), "rt_d_lparen"}, alSym("hs")},
							},
							[]any{alSym("cur"), alSym("val"), []any{alSym("call"), "rt_b_cdr", alSym("x")}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("eh"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("cur")}},
									[]any{alSym("es"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("eh")}},
									[]any{
										alSym("sp"),
										alSym("val"),
										[]any{alSym("call"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_sp"}},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("call"), "rt_str_append2", alSym("sp"), alSym("es")},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("call"), "rt_b_cdr", alSym("cur")}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("ds"),
										alSym("val"),
										[]any{alSym("call"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_dot"}},
									},
									[]any{alSym("ts"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("cur")}},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("call"), "rt_str_append2", alSym("ds"), alSym("ts")},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_rparen"}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 216},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_f64_str"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 104},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
									},
									[]any{alSym("acc"), alSym("val"), []any{alSym("data"), "rt_d_vec_open"}},
									[]any{alSym("i"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("n")},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("i"), 0},
										[]any{
											alSym("set!"),
											alSym("acc"),
											[]any{alSym("call"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_sp"}},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{
													alSym("loadx"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
													alSym("i"),
													8,
													16,
												},
											},
											[]any{alSym("es"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("el")}},
										},
										[]any{
											alSym("set!"),
											alSym("acc"),
											[]any{alSym("call"), "rt_str_append2", alSym("acc"), alSym("es")},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
								[]any{alSym("tailcall"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_rparen"}},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_obj_str"}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_print_fd",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("argc"), alSym("i64")},
				[]any{alSym("argv"), alSym("ptr")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}},
					[]any{alSym("last"), alSym("val"), []any{nil}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 1}, 0},
					},
					[]any{alSym("call-void"), "rt_sb_cap_err"},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("i"), 0},
						[]any{alSym("call-void"), "rt_write_cstr", alSym("fd"), []any{alSym("data"), "rt_d_sp"}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("arg"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i"), 8, 0},
							},
						},
						[]any{alSym("set!"), alSym("last"), alSym("arg")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("arg")}, 7}, 2},
							[]any{alSym("call-void"), "rt_write_cstr", alSym("fd"), alSym("arg")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("arg")}}},
								[]any{alSym("call-void"), "rt_write_cstr", alSym("fd"), alSym("s")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("call-void"), "rt_write_cstr", alSym("fd"), []any{alSym("data"), "rt_d_nl"}},
				[]any{alSym("ret"), alSym("last")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_print",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_print_fd", 1, alSym("argc"), alSym("argv")},
		},
		[]any{
			alSym("routine"),
			"rt_b_print_err",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_print_fd", 2, alSym("argc"), alSym("argv")},
		},
		[]any{
			alSym("routine"),
			"rt_b_error",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_err_pfx"}},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("argc"), 0},
					[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_msg_error"}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("i"), 0},
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_sp"}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("arg"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i"), 8, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("arg")}, 7}, 2},
							[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("arg")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("arg")}}},
								[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("s")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
				[]any{alSym("call-void"), "rt_print_backtrace"},
				[]any{alSym("sys-void"), alSym("exit_group"), 1},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_time_ns",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}}},
				[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
				[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 0},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("_rc"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("clock_gettime"), 1, []any{alSym("ptr->i64"), alSym("ts")}},
						},
						[]any{alSym("sec"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ts"), 0}},
						[]any{alSym("nsec"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ts"), 8}},
						[]any{
							alSym("tot"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("*"), alSym("sec"), 1000000000}, alSym("nsec")},
						},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("tot"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_prof_write_u64",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("v"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 24}},
					[]any{alSym("pos"), alSym("i64"), 24},
					[]any{alSym("u"), alSym("i64"), alSym("v")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("u"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("pos"), 23},
						[]any{alSym("store"), alSym("i8"), alSym("buf"), 23, []any{alSym("trunc"), alSym("i8"), 48}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("u"), 0},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("-"), alSym("pos"), 1}},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("buf"),
							alSym("pos"),
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), []any{alSym("urem"), alSym("u"), 10}, 48}},
						},
						[]any{alSym("set!"), alSym("u"), []any{alSym("udiv"), alSym("u"), 10}},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_write_all",
					alSym("fd"),
					[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("buf")}, alSym("pos")},
					[]any{alSym("-"), 24, alSym("pos")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_prof_write_cstr_raw",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("cstr"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("cstr"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cstr")}},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("!="),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("n")}},
						0,
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{alSym("call-void"), "rt_write_all", alSym("fd"), alSym("cstr"), alSym("n")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_prof_utf8_len",
			[]any{
				[]any{alSym("p"), alSym("ptr")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("b"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym(">="), alSym("b"), 194}, []any{alSym("<="), alSym("b"), 223}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("b1"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), alSym("p"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 128}, []any{alSym("<="), alSym("b1"), 191}},
						[]any{alSym("ret"), 2},
						[]any{alSym("ret"), 0},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym(">="), alSym("b"), 224}, []any{alSym("<="), alSym("b"), 239}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("b1"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), alSym("p"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("b1"), 0}, []any{alSym("ret"), 0}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b2"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), alSym("p"), []any{alSym("+"), alSym("i"), 2}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("b2"), 128}, []any{alSym(">"), alSym("b2"), 191}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("b"), 224},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 160}, []any{alSym("<="), alSym("b1"), 191}},
								[]any{alSym("ret"), 3},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("b"), 237},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 128}, []any{alSym("<="), alSym("b1"), 159}},
									[]any{alSym("ret"), 3},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 128}, []any{alSym("<="), alSym("b1"), 191}},
									[]any{alSym("ret"), 3},
									[]any{alSym("ret"), 0},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym(">="), alSym("b"), 240}, []any{alSym("<="), alSym("b"), 244}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("b1"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), alSym("p"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("b1"), 0}, []any{alSym("ret"), 0}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b2"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), alSym("p"), []any{alSym("+"), alSym("i"), 2}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("b2"), 128}, []any{alSym(">"), alSym("b2"), 191}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("b3"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), alSym("p"), []any{alSym("+"), alSym("i"), 3}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("b3"), 128}, []any{alSym(">"), alSym("b3"), 191}},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("b"), 240},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 144}, []any{alSym("<="), alSym("b1"), 191}},
									[]any{alSym("ret"), 4},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("b"), 244},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 128}, []any{alSym("<="), alSym("b1"), 143}},
										[]any{alSym("ret"), 4},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">="), alSym("b1"), 128}, []any{alSym("<="), alSym("b1"), 191}},
										[]any{alSym("ret"), 4},
										[]any{alSym("ret"), 0},
									},
								},
							},
						},
					},
				},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_prof_write_u00xx",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("b"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{alSym("hi"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("b"), 4}, 15}},
					[]any{alSym("lo"), alSym("i64"), []any{alSym("and"), alSym("b"), 15}},
					[]any{
						alSym("hc"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("hi"), 10},
							[]any{alSym("+"), alSym("hi"), 48},
							[]any{alSym("+"), alSym("hi"), 87},
						},
					},
					[]any{
						alSym("lc"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("lo"), 10},
							[]any{alSym("+"), alSym("lo"), 48},
							[]any{alSym("+"), alSym("lo"), 87},
						},
					},
				},
				[]any{alSym("store"), alSym("i8"), alSym("buf"), 0, []any{alSym("trunc"), alSym("i8"), 92}},
				[]any{alSym("store"), alSym("i8"), alSym("buf"), 1, []any{alSym("trunc"), alSym("i8"), 117}},
				[]any{alSym("store"), alSym("i8"), alSym("buf"), 2, []any{alSym("trunc"), alSym("i8"), 48}},
				[]any{alSym("store"), alSym("i8"), alSym("buf"), 3, []any{alSym("trunc"), alSym("i8"), 48}},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("buf"),
					4,
					[]any{alSym("trunc"), alSym("i8"), alSym("hc")},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("buf"),
					5,
					[]any{alSym("trunc"), alSym("i8"), alSym("lc")},
				},
				[]any{
					alSym("call-void"),
					"rt_write_all",
					alSym("fd"),
					[]any{alSym("ptr->i64"), alSym("buf")},
					6,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_prof_write_json_cstr",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("cstr"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("cstr"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cstr")}},
					[]any{alSym("start"), alSym("i64"), 0},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("b"), 0}, []any{alSym("break")}},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("b"), 128},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("k"),
										alSym("i64"),
										[]any{alSym("call"), "rt_prof_utf8_len", alSym("p"), alSym("i"), alSym("b")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("k"), 0},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("k")}},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("i"), alSym("start")},
											[]any{
												alSym("call-void"),
												"rt_write_all",
												alSym("fd"),
												[]any{alSym("+"), alSym("cstr"), alSym("start")},
												[]any{alSym("-"), alSym("i"), alSym("start")},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_write_cstr",
											alSym("fd"),
											[]any{alSym("data"), "rt_d_profj_ufffd"},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										[]any{alSym("set!"), alSym("start"), alSym("i")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("b"), 34},
									[]any{alSym("=="), alSym("b"), 92},
									[]any{alSym("<"), alSym("b"), 32},
									[]any{alSym("=="), alSym("b"), 127},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("i"), alSym("start")},
										[]any{
											alSym("call-void"),
											"rt_write_all",
											alSym("fd"),
											[]any{alSym("+"), alSym("cstr"), alSym("start")},
											[]any{alSym("-"), alSym("i"), alSym("start")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("b"), 34},
										[]any{
											alSym("call-void"),
											"rt_write_cstr",
											alSym("fd"),
											[]any{alSym("data"), "rt_d_profj_esc_q"},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("b"), 92},
											[]any{
												alSym("call-void"),
												"rt_write_cstr",
												alSym("fd"),
												[]any{alSym("data"), "rt_d_profj_esc_bs"},
											},
											[]any{alSym("call-void"), "rt_prof_write_u00xx", alSym("fd"), alSym("b")},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									[]any{alSym("set!"), alSym("start"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("i"), alSym("start")},
					[]any{
						alSym("call-void"),
						"rt_write_all",
						alSym("fd"),
						[]any{alSym("+"), alSym("cstr"), alSym("start")},
						[]any{alSym("-"), alSym("i"), alSym("start")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_print_profile",
			[]any{[]any{alSym("json_flag"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("tab"), alSym("i64"), []any{alSym("sym-addr"), "xa_prof_table"}},
					[]any{alSym("emitted"), alSym("i64"), 0},
					[]any{alSym("top"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("json_flag"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0},
								0,
							},
							[]any{alSym("ret")},
						},
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_prof_hdr"}},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_hdr"}},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0},
								0,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_end"}},
								[]any{alSym("ret")},
							},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("top"), 25},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("cur"), alSym("i64"), alSym("tab")},
							[]any{alSym("best_p"), alSym("i64"), 0},
							[]any{alSym("best_cyc"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								0,
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("calls"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									},
									[]any{
										alSym("cyc"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("u>"), alSym("calls"), 0},
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("best_p"), 0},
											[]any{alSym("u>"), alSym("cyc"), alSym("best_cyc")},
										},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("best_p"), alSym("cur")},
										[]any{alSym("set!"), alSym("best_cyc"), alSym("cyc")},
									},
								},
							},
							[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 24}},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("best_p"), 0}, []any{alSym("break")}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nm"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("best_p")}, 0},
								},
								[]any{
									alSym("calls"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("best_p")}, 8},
								},
								[]any{
									alSym("cyc"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("best_p")}, 16},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("json_flag"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_prof_at"}},
									[]any{alSym("call-void"), "rt_prof_write_cstr_raw", 2, alSym("nm")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_prof_calls"}},
									[]any{alSym("call-void"), "rt_prof_write_u64", 2, alSym("calls")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_prof_cyc"}},
									[]any{alSym("call-void"), "rt_prof_write_u64", 2, alSym("cyc")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("emitted"), 0},
										[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_comma"}},
									},
									[]any{alSym("set!"), alSym("emitted"), []any{alSym("+"), alSym("emitted"), 1}},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_fn"}},
									[]any{alSym("call-void"), "rt_prof_write_json_cstr", 2, alSym("nm")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_calls"}},
									[]any{alSym("call-void"), "rt_prof_write_u64", 2, alSym("calls")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_cyc"}},
									[]any{alSym("call-void"), "rt_prof_write_u64", 2, alSym("cyc")},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_rbrace"}},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("best_p")}, 8, 0},
							[]any{alSym("set!"), alSym("top"), []any{alSym("+"), alSym("top"), 1}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("json_flag"), 0},
					[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_profj_end"}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_env_prefix_eq1",
			[]any{
				[]any{alSym("ent"), alSym("i64")},
				[]any{alSym("pfx_s"), alSym("val")},
				[]any{alSym("plen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ent")}},
					[]any{
						alSym("pp"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pfx_s")}, 2}, 16},
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("plen")},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("ep"), alSym("i")}},
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pp"), alSym("i")}},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), alSym("ep"), alSym("plen")},
							},
							49,
						},
						[]any{
							alSym("=="),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), alSym("ep"), []any{alSym("+"), alSym("plen"), 1}},
							},
							0,
						},
					},
					[]any{alSym("ret"), 1},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_env_telemetry",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("envp"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
							0,
						},
					},
					[]any{alSym("flags"), alSym("i64"), 0},
					[]any{alSym("idx"), alSym("i64"), 0},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("envp"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ent"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("envp")}, alSym("idx"), 8, 0},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("ent"), 0}, []any{alSym("break")}},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ent")}, 0},
								},
								65,
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("call"),
											"rt_cli_env_prefix_eq1",
											alSym("ent"),
											[]any{alSym("data"), "rt_d_env_gcstats"},
											15,
										},
										0,
									},
									[]any{alSym("set!"), alSym("flags"), []any{alSym("or"), alSym("flags"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("call"),
											"rt_cli_env_prefix_eq1",
											alSym("ent"),
											[]any{alSym("data"), "rt_d_env_profjson"},
											19,
										},
										0,
									},
									[]any{alSym("set!"), alSym("flags"), []any{alSym("or"), alSym("flags"), 2}},
								},
							},
						},
						[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("flags")},
			},
		},
	}
}

// Concatenates all six M4a core portable runtime routine groups in canonical order.
func xaAirRtCoreRoutines() any {
	__th_1 := xaAirRtCoreVecIoRoutines()
	__th_2 := xaAppendFast(xaAirRtCoreStrRoutines(), __th_1)
	__th_3 := xaAppendFast(xaAirRtCoreListRoutines(), __th_2)
	__th_4 := xaAppendFast(xaAirRtCoreNumRoutines(), __th_3)
	__th_5 := xaAppendFast(xaAirRtCoreGcRoutines(), __th_4)
	return xaAppendFast(xaAirRtCoreIoErrRoutines(), __th_5)
}

// Lowers the standalone M4a core runtime module (xa_rt_core) for a given target architecture.
func xaAirRtCoreMod(target any) any {
	forms := xaAppendFast(xaAirRtCoreData(), xaAirRtCoreRoutines())
	return xaAirRtLowerMod("xa_rt_core", forms, target)
}

// Identifies runtime builtins using the variadic ABI (arity = -1) in the function-label table.
func xaAirRtVariadicRtP(nm any) any {
	return (alEqual(nm, "rt_b_vec") ||
		alEqual(nm, "rt_b_list") ||
		alEqual(nm, "rt_b_append") ||
		alEqual(nm, "rt_b_string_append") ||
		alEqual(nm, "rt_b_print") ||
		alEqual(nm, "rt_b_print_err") ||
		alEqual(nm, "rt_b_error") ||
		alEqual(nm, "rt_b_add") ||
		alEqual(nm, "rt_b_sub") ||
		alEqual(nm, "rt_b_mul") ||
		alEqual(nm, "rt_b_funcall") ||
		alEqual(nm, "rt_b_apply") ||
		alEqual(nm, "rt_b_fx_sub_v") ||
		alEqual(nm, "rt_b_map_new") ||
		alEqual(nm, "rt_b_xa_jit_sandbox") ||
		alEqual(nm, "rt_b_xa_jit_sandbox_stats") ||
		alEqual(nm, "rt_b_xa_jit_sandbox_isolated"))
}

// Registers any extra (entry alias ...) labels from a routine's attributes into the label map.
func xaAirRtRegEntryAliases(aliases any, arity any, acc any) any {
	if (aliases == nil) {
		return acc
	} else {
		it := alHead(aliases)
		if (pairp(it) && alEqual(alStr(alHead(it)), "entry")) {
			return xaAirRtRegEntryAliases(alTail(aliases), arity, xaAirRtRegEntryNames(alTail(it), arity, acc))
		} else {
			return xaAirRtRegEntryAliases(alTail(aliases), arity, acc)
		}
	}
}

// Inserts each entry-alias symbol into the (label nil arity) dispatch map.
func xaAirRtRegEntryNames(names any, arity any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		s := alStr(alHead(names))
		return xaAirRtRegEntryNames(alTail(names), arity, xaSbPut(s, []any{s, nil, arity}, acc))
	}
}

// Builds the runtime function-label map (name -> (label nil arity)) from lowered AIR-L functions.
func xaAirRtBuildFnLblLoop(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		fn := alHead(fns)
		nm := xaAirFnName(fn)
		arity := func() any { if alTruthy(xaAirRtVariadicRtP(nm)) { return -1 }; return xaListLen(xaAirFnParams(fn)) }()
		__th_1 := acc
		__th_2 := xaSbPut(nm, []any{nm, nil, arity}, __th_1)
		__th_3 := xaAirRtRegEntryAliases(xaAirFnAttrs(fn), arity, __th_2)
		return xaAirRtBuildFnLblLoop(alTail(fns), __th_3)
	}
}

// Returns the function-label map for the M4a core runtime plus the hand-assembled rt_gc_entry trampoline.
func xaAirRtCoreFnLblMap() any {
	m0 := xaAirRtBuildFnLblLoop(xaAirModFuncs(xaAirRtCoreMod("x86-64")), map[any]any{})
	return xaSbPut("rt_gc_entry", []any{"rt_gc_entry", nil, 0}, m0)
}

// Flattens the static (data ...) forms of core, W1 (num/data/sys), W2 (sb/par), and PAL in merge order: the data
// prefix of `xa-air-rt-full-merged-forms`, built without touching any routine form.
func xaAirRtFullDataForms() any {
	return xaAirRtFullDataFormsPal(xaAirRtPalData())
}

// `xa-air-rt-full-data-forms` over an already computed PAL data list (callers that also index the PAL labels).
func xaAirRtFullDataFormsPal(pal any) any {
	return xaAirRtFlattenData(
		[]any{
			xaAirRtCoreData(),
			xaAirRtW1nData(),
			xaAirRtW1dData(),
			xaAirRtW1sData(),
			xaAirRtW2sData(),
			xaAirRtW2pData(),
			pal,
		},
		nil,
	)
}

// Assembles and merges all static data and layered routines across core, W1 (num/data/sys), W2 (sb/par), and PAL.
func xaAirRtFullMergedForms() any {
	dlist := xaAirRtFullDataForms()
	routineLists := []any{
		xaAirRtCoreRoutines(),
		xaAirRtW1nRoutines(),
		xaAirRtW1dRoutines(),
		xaAirRtW1sRoutines(),
		xaAirRtW2sRoutines(),
		xaAirRtW2pRoutines(),
		xaAirRtPalRoutines(),
	}
	routines := xaAirRtMergeRoutineGroups(routineLists, nil)
	return xaAppendFast(dlist, routines)
}

// Adds the arch-specific hand-assembled trampolines (GC, closure call, try/unwind, clone, JIT, longjmp) to a label map.
func xaAirRtAddTrampLbls(m any) any {
	__th_1 := m
	__th_2 := xaSbPut("rt_gc_entry", []any{"rt_gc_entry", nil, 0}, __th_1)
	__th_3 := xaSbPut("rt_call_clo", []any{"rt_call_clo", nil, 3}, __th_2)
	__th_4 := xaSbPut("rt_call_clo_vec", []any{"rt_call_clo_vec", nil, 2}, __th_3)
	__th_5 := xaSbPut("rt_b_xa_try", []any{"rt_b_xa_try", nil, 1}, __th_4)
	__th_6 := xaSbPut("rt_unwind_return", []any{"rt_unwind_return", nil, 1}, __th_5)
	__th_7 := xaSbPut("rt_clone_thread", []any{"rt_clone_thread", nil, 4}, __th_6)
	__th_8 := xaSbPut("rt_jit_invoke_tramp", []any{"rt_jit_invoke_tramp", nil, 7}, __th_7)
	__th_9 := xaSbPut("rt_sb_longjmp", []any{"rt_sb_longjmp", nil, 1}, __th_8)
	__th_10 := xaSbPut("rt_lib_run_init_on_tc", []any{"rt_lib_run_init_on_tc", nil, 1}, __th_9)
	__th_11 := xaSbPut("xa_init_program", []any{"xa_init_program", nil, 0}, __th_10)
	return xaSbPut("rt_sha256_blocks_shani", []any{"rt_sha256_blocks_shani", nil, 3}, __th_11)
}

// Assembles merged runtime forms for a specific target, layering Win32 PAL overrides only on Windows targets.
func xaAirRtFullMergedFormsFor(target any) any {
	if alTruthy(xaAirRtTargetWindowsP(target)) {
		dataList := []any{
			xaAirRtCoreData(),
			xaAirRtW1nData(),
			xaAirRtW1dData(),
			xaAirRtW1sData(),
			xaAirRtW2sData(),
			xaAirRtW2pData(),
			xaAirRtPalData(),
			xaAirRtPalWinData(),
		}
		routineLists := []any{
			xaAirRtCoreRoutines(),
			xaAirRtW1nRoutines(),
			xaAirRtW1dRoutines(),
			xaAirRtW1sRoutines(),
			xaAirRtW2sRoutines(),
			xaAirRtW2pRoutines(),
			xaAirRtPalRoutines(),
			xaAirRtPalWinRoutines(),
		}
		dlist := xaAirRtFlattenData(dataList, nil)
		routines := xaAirRtMergeRoutineGroups(routineLists, nil)
		return xaAppendFast(dlist, routines)
	} else {
		return xaAirRtFullMergedForms()
	}
}

// Lowers the complete merged portable runtime (xa_rt_full) with effect inference for the requested target.
func xaAirRtFullMod(target any) any {
	return xaAirRtLowerMod("xa_rt_full", xaAirRtFullMergedFormsFor(target), target)
}

// Lowers the full runtime without effect fixup and pairs it with its complete function-label map.
func xaAirRtFullModAndLblMap(target any) any {
	rtMod := xaAirRtLowerModOpts("xa_rt_full", xaAirRtFullMergedFormsFor(target), target, nil)
	lblMap := xaAirRtAddTrampLbls(xaAirRtBuildFnLblLoop(xaAirModFuncs(rtMod), map[any]any{}))
	return alCons(rtMod, lblMap)
}

// Builds the function-label map directly from raw routine headers without paying full lowering cost.
func xaAirRtHdrLblLoop(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			hdr := xaAirRtParseRoutineHdr(f)
			nm := nth(0, hdr)
			params := nth(1, hdr)
			attrs := nth(3, hdr)
			arity := func() any { if alTruthy(xaAirRtVariadicRtP(nm)) { return -1 }; return xaListLen(params) }()
			__th_1 := acc
			__th_2 := xaSbPut(nm, []any{nm, nil, arity}, __th_1)
			__th_3 := xaAirRtRegEntryAliases(attrs, arity, __th_2)
			return xaAirRtHdrLblLoop(alTail(forms), __th_3)
		} else {
			return xaAirRtHdrLblLoop(alTail(forms), acc)
		}
	}
}

// Returns the complete runtime + trampoline function-label map parsed directly from merged routine headers.
func xaAirRtFullFnLblMap() any {
	return xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(xaAirRtFullMergedForms(), map[any]any{}))
}

// Populates the builtin-closure table mapping rt_clo_* labels to (target-fn-label arity) descriptors.
func xaAirRtBcloAddSpecs(specs any, m any) any {
	if (specs == nil) {
		return m
	} else {
		sp := alHead(specs)
		sfx := nth(0, sp)
		arity := nth(1, sp)
		flbl := func() any { if (alTail(alTail(sp)) == nil) { return alCat("rt_b_", sfx) }; return nth(2, sp) }()
		clbl := alCat("rt_clo_", sfx)
		return xaAirRtBcloAddSpecs(alTail(specs), xaSbPut(clbl, []any{flbl, arity}, m))
	}
}

// Returns the complete map of first-class builtin closure descriptors (rt_clo_*) emitted on demand.
func xaAirRtBcloTable() any {
	m0 := xaAirRtBcloAddSpecs(
		[]any{
			[]any{"cons", 2},
			[]any{"car", 1},
			[]any{"cdr", 1},
			[]any{"cadr", 1},
			[]any{"cddr", 1},
			[]any{"caar", 1},
			[]any{"cdar", 1},
			[]any{"list", -1},
			[]any{"null", 1},
			[]any{"not", 1},
			[]any{"pairp", 1},
			[]any{"symbolp", 1},
			[]any{"stringp", 1},
			[]any{"numberp", 1},
			[]any{"functionp", 1},
			[]any{"eq", 2},
			[]any{"equal", 2},
			[]any{"append", -1},
			[]any{"reverse", 1},
			[]any{"length", 1},
			[]any{"nth", 2},
			[]any{"elt", 2},
			[]any{"assoc", 2},
			[]any{"member", 2},
			[]any{"add", -1},
			[]any{"sub", -1},
			[]any{"mul", -1},
			[]any{"div", 2, "rt_div2"},
			[]any{"mod", 2, "rt_mod2"},
			[]any{"lt", 2},
			[]any{"gt", 2},
			[]any{"le", 2},
			[]any{"ge", 2},
			[]any{"num_eq", 2},
			[]any{"string_length", 1},
			[]any{"string_ref", 2},
			[]any{"substring", 3},
			[]any{"string_append", -1},
			[]any{"string_downcase", 1},
			[]any{"char_code", 1},
			[]any{"string_to_symbol", 1},
			[]any{"symbol_to_string", 1},
			[]any{"string_to_number", 1},
			[]any{"number_to_string", 1},
			[]any{"funcall", -1},
			[]any{"apply", -1},
			[]any{"read_file", 1},
			[]any{"write_file", 2},
			[]any{"write_stdout", 1},
			[]any{"read_line", 0},
			[]any{"cli_args", 0},
			[]any{"format_sexp", 1},
			[]any{"format_program", 1},
			[]any{"parse_lisp", 1},
			[]any{"print", -1},
			[]any{"print_err", -1},
			[]any{"xa_try", 1},
			[]any{"error", -1},
			[]any{"vec", -1},
			[]any{"vec_ref", 2},
			[]any{"vec_set", 3},
			[]any{"vec_len", 1},
			[]any{"vecp", 1},
			[]any{"make_map", 0},
			[]any{"map", -1, "rt_b_map_new"},
			[]any{"map_get", 2},
			[]any{"map_put", 3},
			[]any{"map_has", 2},
			[]any{"map_del", 2},
			[]any{"map_len", 1},
			[]any{"map_keys", 1},
			[]any{"mapp", 1},
			[]any{"bytes_byte", 1},
			[]any{"bytes_u32", 1},
			[]any{"bytes_u64", 1},
			[]any{"bytes_concat", 1},
			[]any{"bytes_patch_u32", 3},
			[]any{"bytes_write_file", 3},
			[]any{"spawn", 2},
			[]any{"self", 0},
			[]any{"pidp", 1},
			[]any{"send", 2},
			[]any{"recv", 0},
			[]any{"recv_timeout", 1},
			[]any{"recv_mbox_raw", 1},
			[]any{"recv_deadline", 1},
			[]any{"recv_stash_put", 1},
			[]any{"recv_stash_take", 0},
			[]any{"monitor", 1},
			[]any{"node_listen", 2},
			[]any{"node_connect", 3},
			[]any{"make_pid", 2},
			[]any{"char_code_at", 2},
			[]any{"string_eq_at", 3},
			[]any{"string_find", 3},
			[]any{"string_join", 2},
			[]any{"xa_jit_call", 3},
			[]any{"xa_jit_sandbox", -1},
			[]any{"fx_add", 2},
			[]any{"fx_sub", -1, "rt_b_fx_sub_v"},
			[]any{"fx_mul", 2},
			[]any{"fx_div", 2},
			[]any{"fx_mod", 2},
			[]any{"fx_lt", 2},
			[]any{"fx_gt", 2},
			[]any{"fx_le", 2},
			[]any{"fx_ge", 2},
			[]any{"fx_eq", 2},
			[]any{"fxand", 2},
			[]any{"fxor", 2},
			[]any{"fxxor", 2},
			[]any{"fxshl", 2},
			[]any{"fxshr", 2},
			[]any{"sys_argv", 0},
			[]any{"sys_stat", 1},
			[]any{"sys_lstat", 1},
			[]any{"sys_readlink", 1},
			[]any{"sys_getcwd", 0},
			[]any{"append_file", 2},
			[]any{"sys_mkdir", 1},
			[]any{"sys_rename", 2},
			[]any{"sys_unlink", 1},
			[]any{"sys_time_ns", 0},
			[]any{"sys_readdir", 1},
			[]any{"sys_exec", 2},
			[]any{"proc_spawn", 1},
			[]any{"proc_write", 2},
			[]any{"proc_read_line", 1},
			[]any{"proc_wait", 1},
			[]any{"bytes_u32_at", 2},
			[]any{"bytes_u64_at", 2},
			[]any{"mmap_file", 1},
			[]any{"f64_vec_axpy", 3},
			[]any{"xa_jit_sandbox_stats", -1},
			[]any{"unix_listen", 1},
			[]any{"unix_accept", 1},
			[]any{"unix_connect", 1},
			[]any{"unix_read_line_bounded", 3},
			[]any{"unix_read_line", 1},
			[]any{"unix_write_bounded", 3},
			[]any{"unix_write", 2},
			[]any{"unix_close", 1},
			[]any{"write_elf_raw", 2},
			[]any{"shm_ring_attach", 1},
			[]any{"shm_ring_call", 3},
			[]any{"shm_ring_close", 1},
		},
		map[any]any{},
	)
	m1 := xaAirRtBcloAddSpecs(
		[]any{
			[]any{"bytes_skip_ws", 2},
			[]any{"bytes_scan_atom", 2},
			[]any{"bytes_find_byte", 3},
			[]any{"bytes_find_non_ascii", 2},
			[]any{"bytes_find_byte_in", 4},
			[]any{"bytes_find_json_special", 3},
			[]any{"bytes_skip_json_ws", 3},
			[]any{"strbuf_new", 1},
			[]any{"strbufp", 1},
			[]any{"strbuf_len", 1},
			[]any{"strbuf_to_str", 1},
			[]any{"strbuf_clear", 1},
			[]any{"strbuf_push_byte", 2},
			[]any{"strbuf_push_str", 2},
			[]any{"strbuf_push_i64", 2},
			[]any{"strbuf_push_slice", 4},
			[]any{"bytes_i64_at", 2},
			[]any{"slice", 3},
			[]any{"slicep", 1},
			[]any{"slice_len", 1},
			[]any{"slice_ref", 2},
			[]any{"slice_to_string", 1},
			[]any{"slice_to_symbol", 1},
			[]any{"slice_eq", 2},
			[]any{"map_from_pairs", 1},
			[]any{"map_merge", 2},
			[]any{"f64_vec_from_list", 1},
			[]any{"f64_vec_len", 1},
			[]any{"f64_vec_ref", 2},
			[]any{"f64_vec_dot", 2},
			[]any{"f64", 1},
			[]any{"f64_to_int", 1},
			[]any{"f64_to_str", 1},
			[]any{"f64p", 1},
			[]any{"f64_add", 2},
			[]any{"f64_sub", 2},
			[]any{"f64_mul", 2},
			[]any{"f64_div", 2},
			[]any{"f64_sqrt", 1},
			[]any{"f64_lt", 2},
			[]any{"f64_gt", 2},
			[]any{"f64_eq", 2},
			[]any{"pmap", 2},
			[]any{"len", 1},
			[]any{"at", 2},
			[]any{"put", 3},
			[]any{"str", 1},
			[]any{"sym", 1},
			[]any{"int", 1},
			[]any{"i64_vecp", 1},
			[]any{"i64_vec_len", 1},
			[]any{"i64_vec_make", 2},
			[]any{"i64_vec_from_list", 1},
			[]any{"i64_vec_ref", 2},
			[]any{"i64_vec_set", 3},
			[]any{"i64_vec_sum", 1},
			[]any{"f64_vec_add", 2},
			[]any{"f64_vec_mul", 2},
			[]any{"f64_vec_scale", 2},
			[]any{"f64_vec_sum", 1},
			[]any{"f64_vec_set", 3},
			[]any{"f32_vec_make", 2},
			[]any{"f32_vec_from_list", 1},
			[]any{"f32_vecp", 1},
			[]any{"f64_vecp", 1},
			[]any{"f32_vec_len", 1},
			[]any{"f32_vec_ref", 2},
			[]any{"f32_vec_set", 3},
			[]any{"f32_vec_dot", 2},
			[]any{"f32_vec_add", 2},
			[]any{"f32_vec_scale", 2},
			[]any{"f32_vec_sum", 1},
			[]any{"i32_vec_make", 2},
			[]any{"i32_vec_from_list", 1},
			[]any{"i32_vecp", 1},
			[]any{"i32_vec_len", 1},
			[]any{"i32_vec_ref", 2},
			[]any{"i32_vec_set", 3},
			[]any{"i32_vec_add", 2},
			[]any{"i32_vec_dot", 2},
			[]any{"i32_vec_sum", 1},
			[]any{"u8_vec_make", 2},
			[]any{"u8_vec_from_list", 1},
			[]any{"u8_vecp", 1},
			[]any{"u8_vec_len", 1},
			[]any{"u8_vec_ref", 2},
			[]any{"u8_vec_set", 3},
			[]any{"u8_vec_find", 3},
			[]any{"u8_vec_copy_str", 3},
			[]any{"u8_vec_sum", 1},
			[]any{"pmap_vec", 2},
			[]any{"pfold", 4},
			[]any{"par_run", 1},
			[]any{"future", 1},
			[]any{"force", 1},
			[]any{"futurep", 1},
			[]any{"sha256", 1},
			[]any{"hmac_sha256", 2},
			[]any{"xa_jit_sandbox_isolated", -1},
		},
		m0,
	)
	m2 := xaAirRtBcloAddSpecs(
		[]any{
			[]any{"ffi_ptr_add", 2, "rt_ffi_ptr_add"},
			[]any{"ffi_read_bytes", 2, "rt_ffi_read_bytes"},
			[]any{"ffi_write_bytes", 3, "rt_ffi_write_bytes"},
			[]any{"ffi_read_str", 2, "rt_ffi_read_str"},
			[]any{"ffi_read_cstr", 2, "rt_ffi_read_cstr"},
			[]any{"ffi_read_i64", 2, "rt_ffi_read_i64"},
			[]any{"ffi_write_i64", 3, "rt_ffi_write_i64"},
			[]any{"ffi_read_f64", 2, "rt_ffi_read_f64"},
			[]any{"ffi_write_f64", 3, "rt_ffi_write_f64"},
			[]any{"ffi_read_u8", 2, "rt_ffi_read_u8"},
			[]any{"ffi_write_u8", 3, "rt_ffi_write_u8"},
			[]any{"ffi_memcpy", 3, "rt_ffi_memcpy"},
			[]any{"ffi_memset", 3, "rt_ffi_memset"},
			[]any{"ffi_read_f64_vec", 2, "rt_ffi_read_f64_vec"},
			[]any{"ffi_read_f64_vec_into", 3, "rt_ffi_read_f64_vec_into"},
			[]any{"ffi_write_f64_vec", 3, "rt_ffi_write_f64_vec"},
			[]any{"ffi_read_i64_vec", 2, "rt_ffi_read_i64_vec"},
			[]any{"ffi_write_i64_vec", 3, "rt_ffi_write_i64_vec"},
			[]any{"ffi_f64_dot_ptr", 3, "rt_ffi_f64_dot_ptr"},
			[]any{"ffi_f64_dot_norm_ptr", 3, "rt_ffi_f64_dot_norm_ptr"},
			[]any{"ffi_alloc_buf", 1, "rt_ffi_alloc_buf"},
			[]any{"ffi_free_buf", 2, "rt_ffi_free_buf"},
			[]any{"sys_fd_read_ptr", 3},
			[]any{"sys_fd_read_exact_ptr", 3},
			[]any{"sys_fd_write_ptr", 3},
			[]any{"sys_fd_read_bytes", 2},
			[]any{"sys_fd_write_bytes", 4},
		},
		m1,
	)
	return m2
}

// Checks whether a string label is a fresh rt_clo_* entry in tbl (rejecting non-'r' prefixes before hashing).
func xaAirRtNewBcloP(lbl any, tbl any, seen any) any {
	return alAnd(
		(alLen(lbl) >= 7),
		func() any {
			return alAnd(
				(alAt(lbl, 0) == 114),
				func() any {
					return alAnd(
						stringEqAt(lbl, 0, "rt_clo_"),
						func() any {
							return alAnd(xaSbHasP(lbl, tbl), func() any { return (!(alTruthy(xaSbHasP(lbl, seen)))) })
						},
					)
				},
			)
		},
	)
}

// Records a referenced builtin closure label once if present in the builtin-closure table. Every table key
// starts with "rt_clo_", so a non-allocating prefix test rejects all other strings before any hashing.
func xaAirRtAddBclo(lbl any, tbl any, seen any, acc any) any {
	if (stringp(lbl) && alTruthy(xaAirRtNewBcloP(lbl, tbl, seen))) {
		return alCons(xaSbPut(lbl, true, seen), alCons(lbl, acc))
	} else {
		return alCons(seen, acc)
	}
}

// Resolves a __xa_b_* or builtin name from h.clo.new to its canonical rt_clo_* label.
func xaAirRtResolveCloLbl(cname any) any {
	subnm := func() any { if ((alLen(cname) >= 7) && alEqual(alSub(cname, 0, 7), "__xa_b_")) { return alSub(cname, 7, alLen(cname)) }; return cname }()
	bi := xaBuiltinInfo(subnm)
	if (!(bi == nil)) {
		return nth(2, bi)
	} else {
		return cname
	}
}

// Pushes vector elements onto an iterative scan stack for S-expression builtin-closure discovery.
func xaAirRtPushVecElems(v any, i any, n any, stk any) any {
	if (i >= n) {
		return stk
	} else {
		return xaAirRtPushVecElems(v, alWrap((i + 1)), n, alCons(alAt(v, i), stk))
	}
}

// Fast-rejects the common AIR operand tag symbols so symbol-to-string is never called on them during scanning.
func xaAirRtAirTagSymP(x any) any {
	return (alEq(x, alSym("var")) ||
		alEq(x, alSym("imm-i")) ||
		alEq(x, alSym("imm-sym")) ||
		alEq(x, alSym("imm-f")) ||
		alEq(x, alSym("imm-b")) ||
		alEq(x, alSym("type")) ||
		alEq(x, alSym("blk")))
}

// Walks a list spine and deferred work stack without allocating cons cells for list traversal or 2-element AIR
// operands, preserving exact left-to-right pair order and right-to-left vector element order with compact code.
func xaAirRtScanListBclos(xs any, stk any, tbl any, seen any, acc any) any {
	if (xs == nil) {
		if (stk == nil) {
			return alCons(seen, acc)
		} else {
			return xaAirRtScanListBclos(alHead(stk), alTail(stk), tbl, seen, acc)
		}
	} else if pairp(xs) {
		hd := alHead(xs)
		tl := alTail(xs)
		if pairp(hd) {
			h1 := alHead(hd)
			h2 := alTail(hd)
			if (pairp(h2) && (alTail(h2) == nil) && symbolp(h1) && alTruthy(xaAirRtAirTagSymP(h1))) {
				v := alHead(h2)
				if stringp(v) {
					if alTruthy(xaAirRtNewBcloP(v, tbl, seen)) {
						return xaAirRtScanListBclos(tl, stk, tbl, xaSbPut(v, true, seen), alCons(v, acc))
					} else {
						return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
					}
				} else if (numberp(v) || (v == nil) || f64p(v)) {
					return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
				} else {
					return xaAirRtScanListBclos(
						h2,
						func() any { if (tl == nil) { return stk }; return alCons(tl, stk) }(),
						tbl,
						seen,
						acc,
					)
				}
			} else {
				return xaAirRtScanListBclos(
					hd,
					func() any { if (tl == nil) { return stk }; return alCons(tl, stk) }(),
					tbl,
					seen,
					acc,
				)
			}
		} else if stringp(hd) {
			if alTruthy(xaAirRtNewBcloP(hd, tbl, seen)) {
				return xaAirRtScanListBclos(tl, stk, tbl, xaSbPut(hd, true, seen), alCons(hd, acc))
			} else {
				return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
			}
		} else if symbolp(hd) {
			if alTruthy(xaAirRtAirTagSymP(hd)) {
				return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
			} else {
				s := symbolToString(hd)
				if alTruthy(xaAirRtNewBcloP(s, tbl, seen)) {
					return xaAirRtScanListBclos(tl, stk, tbl, xaSbPut(s, true, seen), alCons(s, acc))
				} else {
					return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
				}
			}
		} else if vecp(hd) {
			return xaAirRtScanListBclos(
				xaAirRtPushVecElems(hd, 0, alLen(hd), nil),
				func() any { if (tl == nil) { return stk }; return alCons(tl, stk) }(),
				tbl,
				seen,
				acc,
			)
		} else {
			return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
		}
	} else if (stringp(xs) || symbolp(xs) || vecp(xs)) {
		return xaAirRtScanListBclos([]any{xs}, stk, tbl, seen, acc)
	} else {
		return xaAirRtScanListBclos(nil, stk, tbl, seen, acc)
	}
}

// Iteratively walks AIR/compiler data structures to find all referenced rt_clo_* builtin closure labels.
func xaAirRtScanSexpBclos(stk any, tbl any, seen any, acc any) any {
	return xaAirRtScanListBclos(stk, nil, tbl, seen, acc)
}

// Scans one block's instructions (including h.clo.new callees) for referenced builtin closure labels.
func xaAirRtCollectInstsBclos(insts any, i any, n any, tbl any, seen any, acc any) any {
	if (i >= n) {
		return alCons(seen, acc)
	} else {
		ins := xaAirVInstAt(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		args := xaAirInstArgs(ins)
		if ((alLen(op) == 9) && alEqual(op, "h.clo.new")) {
			lbl := xaAirRtResolveCloLbl(xaAirVCalleeName(args))
			res1 := func() any { if (stringp(lbl) && alTruthy(xaAirRtNewBcloP(lbl, tbl, seen))) { return xaAirRtScanListBclos(args, nil, tbl, xaSbPut(lbl, true, seen), alCons(lbl, acc)) }; return xaAirRtScanListBclos(args, nil, tbl, seen, acc) }()
			return xaAirRtCollectInstsBclos(insts, alWrap((i + 1)), n, tbl, alHead(res1), alTail(res1))
		} else {
			res1 := xaAirRtScanListBclos(args, nil, tbl, seen, acc)
			return xaAirRtCollectInstsBclos(insts, alWrap((i + 1)), n, tbl, alHead(res1), alTail(res1))
		}
	}
}

// Scans all basic blocks and terminators of a function for referenced builtin closure labels.
func xaAirRtCollectBlksBclos(blks any, b any, nb any, tbl any, seen any, acc any) any {
	if (b >= nb) {
		return alCons(seen, acc)
	} else {
		blk := xaAirVBlkAt(blks, b)
		insts := xaAirBlkInsts(blk)
		r0 := xaAirRtCollectInstsBclos(insts, 0, xaAirVNinsts(insts), tbl, seen, acc)
		tm := xaAirBlkTerm(blk)
		r1 := func() any { if (tm == nil) { return r0 }; return xaAirRtScanSexpBclos(xaAirTermArgs(tm), tbl, alHead(r0), alTail(r0)) }()
		return xaAirRtCollectBlksBclos(blks, alWrap((b + 1)), nb, tbl, alHead(r1), alTail(r1))
	}
}

// Scans all functions in a lowered module for referenced builtin closure labels.
func xaAirRtCollectFnsBclos(fns any, tbl any, seen any, acc any) any {
	if (fns == nil) {
		return alCons(seen, acc)
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		r := xaAirRtCollectBlksBclos(blks, 0, xaAirVNblks(blks), tbl, seen, acc)
		return xaAirRtCollectFnsBclos(alTail(fns), tbl, alHead(r), alTail(r))
	}
}

// Collects the deduplicated list of rt_clo_* builtin closures needed across lowered AIR and compiler data/quotes.
func xaAirRtCollectBcloRefs(lmod any, cmod any) any {
	tbl := xaAirRtBcloTable()
	r0 := func() any { if (lmod == nil) { return alCons(map[any]any{}, nil) }; return xaAirRtCollectFnsBclos(xaAirModFuncs(lmod), tbl, map[any]any{}, nil) }()
	r1 := func() any { if (lmod == nil) { return r0 }; return xaAirRtScanSexpBclos(xaAirModData(lmod), tbl, alHead(r0), alTail(r0)) }()
	r2 := func() any { if (cmod == nil) { return r1 }; return xaAirRtScanSexpBclos(xaCmodXcmdata(cmod), tbl, alHead(r1), alTail(r1)) }()
	r3 := func() any { if (cmod == nil) { return r2 }; return xaAirRtScanSexpBclos(xaCmodXcmquos(cmod), tbl, alHead(r2), alTail(r2)) }()
	return reverse(alTail(r3))
}

// Maps an AIR trap kind string (type, bounds, div0, fuel, stack, etc.) to its runtime trap routine label.
func xaAirRtTrapLabel(kind any) any {
	if alEqual(kind, "type") {
		return "rt_err_type"
	} else if alEqual(kind, "pair") {
		return "rt_err_pair"
	} else if alEqual(kind, "int") {
		return "rt_err_not_num"
	} else if alEqual(kind, "i64") {
		return "rt_err_i64_val"
	} else if alEqual(kind, "bounds") {
		return "rt_prim_oob"
	} else if alEqual(kind, "div0") {
		return "rt_div_zero"
	} else if alEqual(kind, "arity") {
		return "rt_err_arity"
	} else if alEqual(kind, "overflow") {
		return "rt_err_i64raw_ovf"
	} else if alEqual(kind, "cap") {
		return "rt_sb_cap_err"
	} else if alEqual(kind, "stack") {
		return "rt_sb_stack_err"
	} else if alEqual(kind, "fuel") {
		return "rt_sandbox_fuel_err"
	} else if alEqual(kind, "oom") {
		return "rt_gc_oom"
	} else {
		return "rt_err_type"
	}
}

// Adds both the underlying builtin function and rt_clo_* label referenced by an h.clo.new callee.
func xaAirRtShakeAddCloRef(cname any, acc any) any {
	subnm := func() any { if ((alLen(cname) >= 7) && alEqual(alSub(cname, 0, 7), "__xa_b_")) { return alSub(cname, 7, alLen(cname)) }; return cname }()
	bi := xaBuiltinInfo(subnm)
	if (bi == nil) {
		return alCons(cname, acc)
	} else {
		return alCons(nth(1, bi), alCons(nth(2, bi), acc))
	}
}

// Extracts all direct and implicit runtime routine dependencies from one lowered AIR instruction for tree shaking.
func xaAirRtShakeFnRefsInst(ins any, acc any) any {
	op0 := xaAirInstOp(ins)
	op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	args := xaAirInstArgs(ins)
	if (alEqual(op, "call") || alEqual(op, "call.u") || alEqual(op, "call.rt")) {
		return alCons(xaAirVCalleeName(args), acc)
	} else if alEqual(op, "l.sym.addr") {
		return alCons(func() any {
			a0 := xaAirVOpArg1(nth(0, args))
			if stringp(a0) {
				return a0
			} else {
				return alStr(a0)
			}
		}(), acc)
	} else if alEqual(op, "h.clo.new") {
		acc1 := func() any { if (xaListLen(args) > 1) { return alCons("rt_alloc_clo", acc) }; return acc }()
		return xaAirRtShakeAddCloRef(xaAirVCalleeName(args), acc1)
	} else if alEqual(op, "h.const") {
		if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
			return alCons(func() any {
				a0 := xaAirVOpArg1(alHead(args))
				if stringp(a0) {
					return a0
				} else {
					return alStr(a0)
				}
			}(), acc)
		} else {
			return acc
		}
	} else if alEqual(op, "h.arena.enter") {
		return alCons("rt_arena_enter", acc)
	} else if alEqual(op, "h.arena.exit") {
		return alCons("rt_arena_exit", alCons("rt_arena_exit_mv", acc))
	} else if alEqual(op, "h.catch.enter") {
		return alCons("rt_err_catch_depth", acc)
	} else if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
		return alCons("rt_call_clo", acc)
	} else if (alEqual(op, "l.alloc") || alEqual(op, "l.alloc.fill")) {
		return alCons("rt_alloc", alCons("rt_alloc_slow", alCons("rt_rem_slot", acc)))
	} else if alEqual(op, "l.store.wb") {
		return alCons("rt_rem_slot", acc)
	} else if (alEqual(op, "l.sdiv") ||
		alEqual(op, "l.udiv") ||
		alEqual(op, "l.srem") ||
		alEqual(op, "l.urem")) {
		return alCons("rt_div_zero", acc)
	} else {
		return acc
	}
}

// Extracts direct and implicit runtime routine dependencies from a block terminator (tailcalls, catch-ret, traps).
func xaAirRtShakeFnRefsTerm(tm any, acc any) any {
	if (tm == nil) {
		return acc
	} else {
		op0 := xaAirTermOp(tm)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		args := xaAirTermArgs(tm)
		if (alEqual(op, "tailcall") || alEqual(op, "tailcall.u") || alEqual(op, "tailcall.rt")) {
			return alCons(xaAirVCalleeName(args), acc)
		} else if alEqual(op, "tailcall.clo") {
			return alCons("rt_call_clo", acc)
		} else if alEqual(op, "h.catch-ret") {
			return alCons("rt_arena_unwind_to", alCons("rt_unwind_return", acc))
		} else if alEqual(op, "trap") {
			if pairp(args) {
				k0 := xaAirVOpArg1(alHead(args))
				kind := func() any { if stringp(k0) { return k0 }; return alStr(k0) }()
				return alCons(func() any { if alEqual(kind, "user") { return "rt_b_error" }; return xaAirRtTrapLabel(kind) }(), acc)
			} else {
				return acc
			}
		} else if alEqual(op, "unreachable") {
			return alCons("rt_err_type", acc)
		} else {
			return acc
		}
	}
}

// Collects runtime routine references across all instructions in a basic block.
func xaAirRtShakeScanInsts(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirRtShakeScanInsts(
			insts,
			alWrap((i + 1)),
			n,
			xaAirRtShakeFnRefsInst(xaAirVInstAt(insts, i), acc),
		)
	}
}

// Collects runtime routine references across all blocks and terminators of an AIR function.
func xaAirRtShakeScanBlks(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		__th_1 := acc
		__th_2 := xaAirRtShakeScanInsts(insts, 0, xaAirVNinsts(insts), __th_1)
		__th_3 := xaAirRtShakeFnRefsTerm(xaAirBlkTerm(blk), __th_2)
		return xaAirRtShakeScanBlks(blks, alWrap((i + 1)), n, __th_3)
	}
}

// Scans every function in a user AIR module to seed the runtime tree-shaker root set.
func xaAirRtShakeScanModFns(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		return xaAirRtShakeScanModFns(alTail(fns), xaAirRtShakeScanBlks(blks, 0, xaAirVNblks(blks), acc))
	}
}

// Maps each (entry ...) alias label back to its canonical defining routine name.
func xaAirRtShakeCollectEntryNames(names any, canon any, aliasM any) any {
	if (names == nil) {
		return aliasM
	} else {
		return xaAirRtShakeCollectEntryNames(
			alTail(names),
			canon,
			xaSbPut(alStr(alHead(names)), canon, aliasM),
		)
	}
}

// Extracts (entry ...) aliases from a routine's attribute list into the canonical-name alias map.
func xaAirRtShakeRegAttrAliases(attrs any, canon any, aliasM any) any {
	if (attrs == nil) {
		return aliasM
	} else {
		it := alHead(attrs)
		if (pairp(it) && alEqual(alStr(alHead(it)), "entry")) {
			return xaAirRtShakeRegAttrAliases(
				alTail(attrs),
				canon,
				xaAirRtShakeCollectEntryNames(alTail(it), canon, aliasM),
			)
		} else {
			return xaAirRtShakeRegAttrAliases(alTail(attrs), canon, aliasM)
		}
	}
}

// Builds function-lookup, alias-to-canonical, and always-kept rt_err_* maps for lowered runtime tree shaking.
func xaAirRtShakeBuildRtMaps(fns any, fnM any, aliasM any, alwaysAcc any) any {
	if (fns == nil) {
		return []any{fnM, aliasM, alwaysAcc}
	} else {
		fn := alHead(fns)
		nm := xaAirFnName(fn)
		fnM1 := xaSbPut(nm, fn, fnM)
		aliasM1 := xaAirRtShakeRegAttrAliases(xaAirFnAttrs(fn), nm, xaSbPut(nm, nm, aliasM))
		alw1 := func() any { if ((alLen(nm) >= 7) && alEqual(alSub(nm, 0, 7), "rt_err_")) { return alCons(nm, alwaysAcc) }; return alwaysAcc }()
		return xaAirRtShakeBuildRtMaps(alTail(fns), fnM1, aliasM1, alw1)
	}
}

// Computes transitive reachability over lowered AIR runtime functions from the root worklist.
func xaAirRtShakeWorklist(wl any, visited any, aliasM any, fnM any) any {
	if (wl == nil) {
		return visited
	} else {
		sym := alHead(wl)
		rest := alTail(wl)
		ch := func() any { if stringp(sym) { return xaSbGet(sym, aliasM) }; return nil }()
		if (ch == nil) {
			return xaAirRtShakeWorklist(rest, visited, aliasM, fnM)
		} else {
			cname := alTail(ch)
			if (!(xaSbGet(cname, visited) == nil)) {
				return xaAirRtShakeWorklist(rest, visited, aliasM, fnM)
			} else {
				visited1 := xaSbPut(cname, true, visited)
				fh := xaSbGet(cname, fnM)
				blks := func() any { if (fh == nil) { return nil }; return xaAirFnBlocks(alTail(fh)) }()
				refs := func() any { if (blks == nil) { return nil }; return xaAirRtShakeScanBlks(blks, 0, xaAirVNblks(blks), nil) }()
				return xaAirRtShakeWorklist(xaRevPrepend(refs, rest), visited1, aliasM, fnM)
			}
		}
	}
}

// Filters a runtime function list down to routines reached by the tree-shaker.
func xaAirRtShakeFilterFns(fns any, visited any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		return xaAirRtShakeFilterFns(
			alTail(fns),
			visited,
			func() any { if (xaSbGet(xaAirFnName(fn), visited) == nil) { return acc }; return alCons(fn, acc) }(),
		)
	}
}

// Tree-shakes an already-lowered AIR runtime module against user-module references, core GC/error roots, and extra roots.
func xaAirRtShakeMod(userMod any, rtMod any, extraRoots any) any {
	rtFns := xaAirModFuncs(rtMod)
	maps := xaAirRtShakeBuildRtMaps(rtFns, map[any]any{}, map[any]any{}, nil)
	fnM := nth(0, maps)
	aliasM := nth(1, maps)
	errRoots := nth(2, maps)
	coreRoots := []any{
		"rt_alloc",
		"rt_alloc_slow",
		"rt_rem_slot",
		"rt_gc_run",
		"rt_gc_copy",
		"rt_gc_scan_obj",
		"rt_gc_scan_range",
		"rt_gc_sweep_syms",
		"rt_gc_grow_for",
		"rt_intern_buf",
		"rt_b_string_to_symbol",
		"rt_str_alloc",
		"rt_sb_stack_err",
		"rt_div_zero",
		"rt_prim_oob",
		"rt_b_error",
		"rt_fatal_str",
		"rt_err_notfn",
		"rt_err_arity",
		"rt_err_arity_clo",
		"rt_err_type",
		"rt_err_i64_val",
		"rt_err_catch_depth",
		"rt_arena_enter",
		"rt_arena_exit",
		"rt_arena_exit_mv",
		"rt_arena_unwind_to",
		"rt_alloc_clo",
	}
	uRefs := func() any { if (userMod == nil) { return nil }; return xaAirRtShakeScanModFns(xaAirModFuncs(userMod), nil) }()
	wl0 := xaRevPrepend(errRoots, xaRevPrepend(coreRoots, xaRevPrepend(extraRoots, uRefs)))
	visited := xaAirRtShakeWorklist(wl0, map[any]any{}, aliasM, fnM)
	keptFns := xaAirRtShakeFilterFns(rtFns, visited, nil)
	return xaAirMkMod(xaAirModName(rtMod), xaAirModData(rtMod), keptFns, xaAirModAttrs(rtMod))
}

// Pushes a list of raw Alien-S v2 AST subforms onto the pre-lowering reachability scan stack.
func xaAirRtRawPushList(xs any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaAirRtRawPushList(alTail(xs), alCons(alHead(xs), stk))
	}
}

// Enqueues only initializer expressions from let/let* bindings during raw AST dependency scanning.
func xaAirRtRawPushLetInits(bs any, stk any) any {
	if (bs == nil) {
		return stk
	} else {
		b := alHead(bs)
		if (pairp(b) && (xaListLen(b) >= 3)) {
			return xaAirRtRawPushLetInits(alTail(bs), alCons(nth(2, b), stk))
		} else {
			return xaAirRtRawPushLetInits(alTail(bs), stk)
		}
	}
}

// Scans an unlowered Alien-S v2 routine body for callee, data, closure, div-zero, and trap dependencies.
func xaAirRtRawScanBody(stk any, target any, bcloTbl any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		form := alHead(stk)
		rem := alTail(stk)
		if stringp(form) {
			if ((alLen(form) >= 7) && alEqual(alSub(form, 0, 7), "rt_clo_")) {
				h := xaSbGet(form, bcloTbl)
				return xaAirRtRawScanBody(
					rem,
					target,
					bcloTbl,
					func() any { if (h == nil) { return alCons(form, acc) }; return alCons(alHead(alTail(h)), alCons(form, acc)) }(),
				)
			} else {
				return xaAirRtRawScanBody(rem, target, bcloTbl, acc)
			}
		} else if (!pairp(form)) {
			return xaAirRtRawScanBody(rem, target, bcloTbl, acc)
		} else if (!alTruthy(xaAirProperListP(form))) {
			return xaAirRtRawScanBody(alCons(alHead(form), alCons(alTail(form), rem)), target, bcloTbl, acc)
		} else {
			hd := xaAirRtKwStr(alHead(form))
			if alEqual(hd, "impl") {
				branch := xaAirRtPickImpl(alTail(form), target)
				return xaAirRtRawScanBody(
					func() any { if (branch == nil) { return rem }; return xaAirRtRawPushList(branch, rem) }(),
					target,
					bcloTbl,
					acc,
				)
			} else if (alEqual(hd, "let") || alEqual(hd, "let*")) {
				stk1 := xaAirRtRawPushList(alTail(alTail(form)), rem)
				stk2 := xaAirRtRawPushLetInits(nth(1, form), stk1)
				return xaAirRtRawScanBody(stk2, target, bcloTbl, acc)
			} else if alEqual(hd, "let-mv") {
				stk1 := xaAirRtRawPushList(alTail(alTail(alTail(form))), rem)
				stk2 := alCons(nth(2, form), stk1)
				return xaAirRtRawScanBody(stk2, target, bcloTbl, acc)
			} else if (alEqual(hd, "call") ||
				alEqual(hd, "call-void") ||
				alEqual(hd, "call-rt") ||
				alEqual(hd, "tailcall")) {
				nm := xaAirRtLblStr(nth(1, form))
				stk1 := xaAirRtRawPushList(alTail(alTail(form)), rem)
				return xaAirRtRawScanBody(
					stk1,
					target,
					bcloTbl,
					func() any { if stringp(nm) { return alCons(nm, acc) }; return acc }(),
				)
			} else if (alEqual(hd, "call-ext") ||
				alEqual(hd, "call-ext-raw") ||
				alEqual(hd, "call-ext-void") ||
				alEqual(hd, "call-ext-raw-void")) {
				return xaAirRtRawScanBody(xaAirRtRawPushList(alTail(alTail(alTail(form))), rem), target, bcloTbl, acc)
			} else if (alEqual(hd, "call-ext-ty") || alEqual(hd, "call-ext-raw-ty")) {
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(alTail(alTail(alTail(alTail(form)))), rem),
					target,
					bcloTbl,
					acc,
				)
			} else if (alEqual(hd, "sys") || alEqual(hd, "sys-void")) {
				stk1 := xaAirRtRawPushList(alTail(alTail(form)), rem)
				if alTruthy(xaAirRtTargetPalSysP(target)) {
					return xaAirRtRawScanBody(
						stk1,
						target,
						bcloTbl,
						alCons(xaAirRtSysPalName(xaAirRtLblStr(nth(1, form))), acc),
					)
				} else {
					return xaAirRtRawScanBody(stk1, target, bcloTbl, acc)
				}
			} else if (alEqual(hd, "sym-addr") || alEqual(hd, "data") || alEqual(hd, "sym")) {
				nm := xaAirRtLblStr(nth(1, form))
				return xaAirRtRawScanBody(
					rem,
					target,
					bcloTbl,
					func() any { if stringp(nm) { return alCons(nm, acc) }; return acc }(),
				)
			} else if (alEqual(hd, "call-clo") || alEqual(hd, "tailcall-clo")) {
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(alTail(form), rem),
					target,
					bcloTbl,
					alCons("rt_call_clo", acc),
				)
			} else if (alEqual(hd, "sdiv") || alEqual(hd, "udiv") || alEqual(hd, "srem") || alEqual(hd, "urem")) {
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(alTail(form), rem),
					target,
					bcloTbl,
					alCons("rt_div_zero", acc),
				)
			} else if (alEqual(hd, "xa-s-byte-at") || alEqual(hd, "xa-s-load-u64") || alEqual(hd, "xa-s-byte-put")) {
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(alTail(alTail(form)), rem),
					target,
					bcloTbl,
					alCons("rt_prim_oob", acc),
				)
			} else if alEqual(hd, "trap") {
				kind := xaAirRtKwStr(nth(1, form))
				return xaAirRtRawScanBody(
					rem,
					target,
					bcloTbl,
					alCons(func() any { if alEqual(kind, "user") { return "rt_b_error" }; return xaAirRtTrapLabel(kind) }(), acc),
				)
			} else {
				return xaAirRtRawScanBody(xaAirRtRawPushList(alTail(form), rem), target, bcloTbl, acc)
			}
		}
	}
}

// Indexes raw merged runtime routines into body, alias, signature, error-root, and label maps in one pass.
func xaAirRtRawBuildMapsAndLbls(forms any, bodyM any, aliasM any, sigs any, errAcc any, lblM any) any {
	if (forms == nil) {
		return []any{bodyM, aliasM, sigs, errAcc, lblM}
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			hdr := xaAirRtParseRoutineHdr(f)
			nm := nth(0, hdr)
			params := nth(1, hdr)
			rets := nth(2, hdr)
			attrs := nth(3, hdr)
			body := nth(4, hdr)
			arity := func() any { if alTruthy(xaAirRtVariadicRtP(nm)) { return -1 }; return xaListLen(params) }()
			bodyM1 := xaSbPut(nm, body, bodyM)
			aliasM1 := xaAirRtShakeRegAttrAliases(attrs, nm, xaSbPut(nm, nm, aliasM))
			sigs1 := xaSbPut(nm, rets, sigs)
			err1 := func() any { if ((alLen(nm) >= 7) && alEqual(alSub(nm, 0, 7), "rt_err_")) { return alCons(nm, errAcc) }; return errAcc }()
			lblM1 := xaAirRtRegEntryAliases(attrs, arity, xaSbPut(nm, []any{nm, nil, arity}, lblM))
			return xaAirRtRawBuildMapsAndLbls(alTail(forms), bodyM1, aliasM1, sigs1, err1, lblM1)
		} else {
			return xaAirRtRawBuildMapsAndLbls(alTail(forms), bodyM, aliasM, sigs, errAcc, lblM)
		}
	}
}

// Convenience wrapper returning the body, alias, signature, and error-root maps for raw pre-lowering shaking.
func xaAirRtRawBuildMaps(forms any, bodyM any, aliasM any, sigs any, errAcc any) any {
	r := xaAirRtRawBuildMapsAndLbls(forms, bodyM, aliasM, sigs, errAcc, map[any]any{})
	return []any{nth(0, r), nth(1, r), nth(2, r), nth(3, r)}
}

// Computes transitive reachability directly on raw Alien-S v2 routine bodies before lowering.
func xaAirRtRawWorklist(wl any, visited any, aliasM any, bodyM any, target any, bcloTbl any) any {
	if (wl == nil) {
		return visited
	} else {
		sym := alHead(wl)
		rest := alTail(wl)
		ch := func() any { if stringp(sym) { return xaSbGet(sym, aliasM) }; return nil }()
		if (ch == nil) {
			return xaAirRtRawWorklist(rest, visited, aliasM, bodyM, target, bcloTbl)
		} else {
			cname := alTail(ch)
			if (!(xaSbGet(cname, visited) == nil)) {
				return xaAirRtRawWorklist(rest, visited, aliasM, bodyM, target, bcloTbl)
			} else {
				visited1 := xaSbPut(cname, true, visited)
				bh := xaSbGet(cname, bodyM)
				refs := func() any { if (bh == nil) { return nil }; return xaAirRtRawScanBody(alTail(bh), target, bcloTbl, nil) }()
				return xaAirRtRawWorklist(xaRevPrepend(refs, rest), visited1, aliasM, bodyM, target, bcloTbl)
			}
		}
	}
}

// Keeps all static data forms and only the reachable raw routine forms selected by pre-lowering tree shaking.
func xaAirRtRawFilterForms(forms any, visited any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			nm := xaAirRtRoutineName(f)
			return xaAirRtRawFilterForms(
				alTail(forms),
				visited,
				func() any { if (xaSbGet(nm, visited) == nil) { return acc }; return alCons(f, acc) }(),
			)
		} else {
			return xaAirRtRawFilterForms(alTail(forms), visited, alCons(f, acc))
		}
	}
}

// Reports whether target lowers runtime impl arms through the static zero-libc chain (legacy static ELF builds).
func xaAirRtStaticTargetP(target any) any {
	return (!(xaAirRtInListP("static", xaAirRtTargetChain(target)) == nil))
}

// Maps every label declared by a PAL data form list to t.
func xaAirRtPalDataLabelSet(ds any, m any) any {
	if (ds == nil) {
		return m
	} else {
		return xaAirRtPalDataLabelSet(alTail(ds), xaSbPut(nth(1, alHead(ds)), true, m))
	}
}

// Returns true when a PAL data label is an FFI diagnostic string (`rt_d_ffi_*`) needed by zero-libc raw-buffer builtins.
func xaAirRtPalFfiStrP(nm any) any {
	return ((alLen(nm) >= 9) && alEqual(alSub(nm, 0, 9), "rt_d_ffi_"))
}

// Maps PAL data labels that static x86-64 ELFs drop unconditionally (excluding `rt_d_ffi_*`, gated by `rt_ffi_trap_msg`).
func xaAirRtPalNonffiLabelSet(ds any, m any) any {
	if (ds == nil) {
		return m
	} else {
		nm := nth(1, alHead(ds))
		return xaAirRtPalNonffiLabelSet(
			alTail(ds),
			func() any { if alTruthy(xaAirRtPalFfiStrP(nm)) { return m }; return xaSbPut(nm, true, m) }(),
		)
	}
}

// Drops PAL-only data forms (--lib lifecycle, thread state, Darwin futex table, and unused FFI strings) on static
// targets; retains `rt_d_ffi_*` error strings when `keep-ffi` is non-nil (static binary uses `ffi-*`/`sys-fd-*-ptr`).
func xaAirRtDropPalData(forms any, palM any, keepFfi any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		return xaAirRtDropPalData(
			alTail(forms),
			palM,
			keepFfi,
			func() any {
				if (pairp(f) &&
					alEqual(xaAirRtKwStr(alHead(f)), "data") &&
					pairp(alTail(f)) &&
					stringp(nth(1, f)) &&
					alTruthy(xaSbHasP(nth(1, f), palM)) &&
					(!(alTruthy(keepFfi) && alTruthy(xaAirRtPalFfiStrP(nth(1, f)))))) {
					return acc
				} else {
					return alCons(f, acc)
				}
			}(),
		)
	}
}

// Returns the GC, allocation, symbol, arena and error routines every shaken raw runtime keeps, whatever the program.
func xaAirRtShakeCoreRoots() any {
	return []any{
		"rt_alloc",
		"rt_alloc_slow",
		"rt_rem_slot",
		"rt_gc_run",
		"rt_gc_copy",
		"rt_gc_scan_obj",
		"rt_gc_scan_range",
		"rt_gc_sweep_syms",
		"rt_gc_grow_for",
		"rt_intern_buf",
		"rt_b_string_to_symbol",
		"rt_str_alloc",
		"rt_sb_stack_err",
		"rt_div_zero",
		"rt_prim_oob",
		"rt_b_error",
		"rt_fatal_str",
		"rt_err_notfn",
		"rt_err_arity",
		"rt_err_arity_clo",
		"rt_err_type",
		"rt_err_i64_val",
		"rt_err_catch_depth",
		"rt_arena_enter",
		"rt_arena_exit",
		"rt_arena_exit_mv",
		"rt_arena_unwind_to",
		"rt_alloc_clo",
	}
}

// Select reachable raw routines and, for static x86 ELFs only, their portable data pre-interns (also dropping PAL-only
// data on static targets), keeping complete signatures and function label map for lowering and lookup.
func xaAirRtShakenRawFromRefsOpts(target any, uRefs any, extraRoots any, trimData any, index any) any {
	forms := xaAirRtFullMergedFormsFor(target)
	maps := xaAirRtRawBuildMapsAndLbls(
		forms,
		map[any]any{},
		map[any]any{},
		xaAirRtDefaultSigs(),
		nil,
		map[any]any{},
	)
	bodyM := nth(0, maps)
	aliasM := nth(1, maps)
	sigs := nth(2, maps)
	errRoots := nth(3, maps)
	lblMap := xaAirRtAddTrampLbls(nth(4, maps))
	wl0 := xaRevPrepend(errRoots, xaRevPrepend(xaAirRtShakeCoreRoots(), xaRevPrepend(extraRoots, uRefs)))
	bcloTbl := xaAirRtBcloTable()
	visited := func() any { if alTruthy(trimData) { return xaAirRtRawWorklistIndexed(wl0, map[any]any{}, aliasM, bodyM, target, bcloTbl, index) }; return xaAirRtRawWorklist(wl0, map[any]any{}, aliasM, bodyM, target, bcloTbl) }()
	keptForms0 := xaAirRtRawFilterForms(forms, visited, nil)
	keptForms := func() any {
		if alTruthy(xaAirRtStaticTargetP(target)) {
			return xaAirRtDropPalData(
				keptForms0,
				xaAirRtPalDataLabelSet(xaAirRtPalData(), map[any]any{}),
				(!(xaSbGet("rt_ffi_trap_msg", visited) == nil)),
				nil,
			)
		} else {
			return keptForms0
		}
	}()
	dr := xaAirRtSplitModItems(keptForms, nil, nil)
	return []any{
		func() any { if alTruthy(trimData) { return xaAirRtRawLiveData(alHead(dr), visited, nil) }; return alHead(dr) }(),
		alTail(dr),
		sigs,
		lblMap,
	}
}

// Pre-shakes raw merged runtime routines before lowering to skip dead routines, returning (rt-mod . full-lbl-map).
func xaAirRtShakenModFromRefsOpts(target any, uRefs any, extraRoots any, fixEffP any) any {
	raw := xaAirRtShakenRawFromRefs(target, uRefs, extraRoots)
	fns0 := xaAirRtLowerRoutines(nth(1, raw), target, nth(2, raw))
	fns := func() any { if alTruthy(fixEffP) { return xaAirLFixEffectsOpts(fns0, true) }; return fns0 }()
	return alCons(xaAirMkMod("xa_rt_full", nth(0, raw), fns, []any{"privileged"}), nth(3, raw))
}

// Splits the complete merged runtime WITHOUT lowering its routines, returning (data rforms sigs full-lbl-map);
// lowering each rform with `xa-air-rt-lower-routine-sigs` reproduces `xa-air-rt-full-mod-and-lbl-map` exactly.
func xaAirRtFullRawAndLblMap() any {
	forms := xaAirRtFullMergedForms()
	sigs := xaAirRtScanModSigs(forms, xaAirRtDefaultSigs())
	dr := xaAirRtSplitModItems(forms, nil, nil)
	return []any{
		alHead(dr),
		alTail(dr),
		sigs,
		xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(forms, map[any]any{})),
	}
}

// Builds a name -> t membership map over raw (routine ...) forms (stands in for lowered-function lookups).
func xaAirRtRformNamesMap(rforms any, m any) any {
	if (rforms == nil) {
		return m
	} else {
		nm := xaAirRtRoutineName(alHead(rforms))
		return xaAirRtRformNamesMap(
			alTail(rforms),
			func() any { if stringp(nm) { return xaSbPut(nm, true, m) }; return m }(),
		)
	}
}

// Returns one lowered function's distinct builtin-closure labels in first-occurrence order (per-function slice
// of `xa-air-rt-collect-fns-bclos`, so parallel workers can scan their own functions).
func xaAirRtFnBcloList(fn any, tbl any) any {
	blks := xaAirFnBlocks(fn)
	return reverse(alTail(xaAirRtCollectBlksBclos(blks, 0, xaAirVNblks(blks), tbl, map[any]any{}, nil)))
}

// Per-function builtin-closure label lists for a lowered function list (module order).
func xaAirRtFnsBcloLists(fns any, tbl any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirRtFnsBcloLists(alTail(fns), tbl, alCons(xaAirRtFnBcloList(alHead(fns), tbl), acc))
	}
}

// Appends the not-yet-seen labels of one ordered label list onto a (seen . acc-rev) accumulator pair.
func xaAirRtMergeBcloList(xs any, seen any, acc any) any {
	if (xs == nil) {
		return alCons(seen, acc)
	} else if alTruthy(xaSbHasP(alHead(xs), seen)) {
		return xaAirRtMergeBcloList(alTail(xs), seen, acc)
	} else {
		return xaAirRtMergeBcloList(alTail(xs), xaSbPut(alHead(xs), true, seen), alCons(alHead(xs), acc))
	}
}

// Folds per-function builtin-closure lists (in module function order) into a global (seen . acc-rev) pair,
// matching a sequential `xa-air-rt-collect-fns-bclos` scan of the same functions.
func xaAirRtMergeFnBcloLists(lists any, seen any, acc any) any {
	if (lists == nil) {
		return alCons(seen, acc)
	} else {
		m := xaAirRtMergeBcloList(alHead(lists), seen, acc)
		return xaAirRtMergeFnBcloLists(alTail(lists), alHead(m), alTail(m))
	}
}

// Same result as `xa-air-rt-collect-bclo-refs` for a runtime module whose functions were scanned per function
// (`fn-lists`, module order) instead of materialized: then data, `cmod` data and `cmod` quotes are scanned.
func xaAirRtBcloRefsFromFnLists(fnLists any, data any, cmod any, tbl any) any {
	r0 := xaAirRtMergeFnBcloLists(fnLists, map[any]any{}, nil)
	r1 := xaAirRtScanSexpBclos(data, tbl, alHead(r0), alTail(r0))
	r2 := func() any { if (cmod == nil) { return r1 }; return xaAirRtScanSexpBclos(xaCmodXcmdata(cmod), tbl, alHead(r1), alTail(r1)) }()
	r3 := func() any { if (cmod == nil) { return r2 }; return xaAirRtScanSexpBclos(xaCmodXcmquos(cmod), tbl, alHead(r2), alTail(r2)) }()
	return reverse(alTail(r3))
}

// Pre-shakes and lowers the portable runtime from a user AIR module's references with optional effect fixup.
func xaAirRtShakenModAndLblMapOpts(target any, userLmod any, extraRoots any, fixEffP any) any {
	uRefs := func() any { if (userLmod == nil) { return nil }; return xaAirRtShakeScanModFns(xaAirModFuncs(userLmod), nil) }()
	return xaAirRtShakenModFromRefsOpts(target, uRefs, extraRoots, fixEffP)
}

// Pre-shakes and lowers the portable runtime (without effect fixup) together with its full label map.
func xaAirRtShakenModAndLblMap(target any, userLmod any, extraRoots any) any {
	return xaAirRtShakenModAndLblMapOpts(target, userLmod, extraRoots, nil)
}

// Returns only the pre-shaken lowered AIR runtime module for a user program and extra roots.
func xaAirRtShakenMod(target any, userLmod any, extraRoots any) any {
	return alHead(xaAirRtShakenModAndLblMapOpts(target, userLmod, extraRoots, nil))
}

// Deduplicates runtime symbol names while preserving stable export order for the JIT symbol table.
func xaAirRtJitSymsDedup(xs any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		s := alHead(xs)
		if (stringp(s) && (xaSbGet(s, seen) == nil)) {
			return xaAirRtJitSymsDedup(alTail(xs), xaSbPut(s, true, seen), alCons(s, acc))
		} else {
			return xaAirRtJitSymsDedup(alTail(xs), seen, acc)
		}
	}
}

// Emits the x86-64 O(1)-stack return-guard and MV-truncation trampoline (`rt_tail_guard`, `rt_tail_guard_ret`,
// `rt_tail_guard_chk`) onto an xa-asm accumulator.
// Entry (via jmp after caller epilogue): rdi..r9 = args 0..5, r10 = clo, r11 = target code addr,
// rax = guard code (0 = MV truncation only, 1..21 = primitive type guard + MV truncation).
// Pushes at most one 0-GC-slot frame ([rbp-8] = 0, [rbp-16] = 45-bit exact-order guard state):
//   bits  2..21: mask_B  (non-fix guards inner to the most recent fix guard)
//   bit   22   : has_fix (whether code 1 / i64 guard is active)
//   bits 23..44: mask_A  (non-fix guards outer to the most recent fix guard, shifted by 23)
func xaAirRtEmitTailGuardX64Onto(acc any) any {
	return xaAsm(
		acc,
		label("rt_tail_guard"),
		push(0),
		push(1),
		push(7),
		leaRip(7, "rt_tail_guard_ret"),
		movRm(1, 4, 24),
		cmpRr(1, 7),
		jcc("ne", ".Lrt_tg_push_new"),
		cmpRi(0, 0),
		jcc("e", ".Lrt_tg_go"),
		cmpRi(0, 1),
		jcc("ne", ".Lrt_tg_upd_b"),
		movRm(1, 4, 32),
		movRr(7, 1),
		andRi(7, 4194300),
		shlRi(7, 23),
		andRi(1, -4194304),
		orRr(1, 7),
		orRi(1, 4194304),
		movMr(4, 32, 1),
		jmp(".Lrt_tg_go"),
		label(".Lrt_tg_upd_b"),
		movRr(1, 0),
		movRi(7, 1),
		shlRcl(7),
		movRm(1, 4, 32),
		orRr(1, 7),
		movMr(4, 32, 1),
		label(".Lrt_tg_go"),
		pop(7),
		pop(1),
		pop(0),
		jmpR(11),
		label(".Lrt_tg_push_new"),
		cmpRi(0, 0),
		jcc("e", ".Lrt_tg_push"),
		cmpRi(0, 1),
		jcc("ne", ".Lrt_tg_init_b"),
		movRi(0, 4194304),
		jmp(".Lrt_tg_push"),
		label(".Lrt_tg_init_b"),
		movRr(1, 0),
		movRi(0, 1),
		shlRcl(0),
		label(".Lrt_tg_push"),
		pop(7),
		pop(1),
		addRi(4, 8),
		push(5),
		movRr(5, 4),
		pushI(0),
		push(0),
		callR(11),
		label("rt_tail_guard_ret"),
		movRm(11, 5, -16),
		andRi(11, 4194300),
		call(".Lrt_tg_chk_mask"),
		movRm(11, 5, -16),
		testRi(11, 4194304),
		jcc("e", ".Lrt_tg_p3"),
		movRi(11, 1),
		call("rt_tail_guard_chk"),
		label(".Lrt_tg_p3"),
		movRm(11, 5, -16),
		shrRi(11, 23),
		call(".Lrt_tg_chk_mask"),
		movGsi64(224, 0),
		movRr(4, 5),
		pop(5),
		ret(),
		label(".Lrt_tg_chk_mask"),
		cmpRi(11, 0),
		jcc("e", ".Lrt_tg_cm_done"),
		push(11),
		bsfRr(11, 11),
		call("rt_tail_guard_chk"),
		pop(11),
		leaRm(10, 11, -1),
		andRr(11, 10),
		jmp(".Lrt_tg_chk_mask"),
		label(".Lrt_tg_cm_done"),
		ret(),
		label("rt_tail_guard_chk"),
		movGsi64(224, 0),
		cmpRi(11, 0),
		jcc("e", ".Lrt_tg_ok"),
		cmpRi(11, 1),
		jcc("ne", ".Lrt_tg_c6"),
		testRi(0, 7),
		jcc("e", ".Lrt_tg_ok"),
		movRr(7, 0),
		movRr(6, 0),
		jmp("rt_err_i64_val"),
		label(".Lrt_tg_c6"),
		cmpRi(11, 6),
		jcc("ne", ".Lrt_tg_c17"),
		cmpRi(0, 7),
		jcc("e", ".Lrt_tg_ok"),
		movRr(10, 0),
		andRi(10, 7),
		cmpRi(10, 1),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_c17"),
		cmpRi(11, 17),
		jcc("ne", ".Lrt_tg_c7"),
		movRr(10, 0),
		andRi(10, 7),
		cmpRi(10, 0),
		jcc("e", ".Lrt_tg_ok"),
		cmpRi(10, 6),
		jcc("e", ".Lrt_tg_ok"),
		cmpRi(10, 5),
		jcc("ne", "rt_err_type"),
		movRm(10, 0, -5),
		andRi(10, 248),
		cmpRi(10, 216),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_c7"),
		cmpRi(11, 7),
		jcc("ne", ".Lrt_tg_tags"),
		movRr(10, 0),
		andRi(10, 7),
		cmpRi(10, 5),
		jcc("ne", "rt_err_type"),
		movRm(10, 0, -5),
		andRi(10, 248),
		cmpRi(10, 104),
		jcc("e", ".Lrt_tg_ok"),
		cmpRi(10, 120),
		jcc("e", ".Lrt_tg_ok"),
		cmpRi(10, 152),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_tags"),
		movRr(10, 0),
		andRi(10, 7),
		cmpRi(11, 3),
		jcc("ne", ".Lrt_tg_t4"),
		cmpRi(10, 2),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_t4"),
		cmpRi(11, 4),
		jcc("ne", ".Lrt_tg_t5"),
		cmpRi(10, 3),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_t5"),
		cmpRi(11, 5),
		jcc("ne", ".Lrt_tg_t9"),
		cmpRi(10, 1),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_t9"),
		cmpRi(11, 9),
		jcc("ne", ".Lrt_tg_t18"),
		cmpRi(10, 4),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_t18"),
		cmpRi(11, 18),
		jcc("ne", ".Lrt_tg_sub"),
		cmpRi(10, 6),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_sub"),
		cmpRi(10, 5),
		jcc("ne", "rt_err_type"),
		movRm(10, 0, -5),
		andRi(10, 248),
		cmpRi(11, 2),
		jcc("ne", ".Lrt_tg_s8"),
		cmpRi(10, 216),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s8"),
		cmpRi(11, 8),
		jcc("ne", ".Lrt_tg_s10"),
		cmpRi(10, 168),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s10"),
		cmpRi(11, 10),
		jcc("ne", ".Lrt_tg_s11"),
		cmpRi(10, 200),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s11"),
		cmpRi(11, 11),
		jcc("ne", ".Lrt_tg_s12"),
		cmpRi(10, 72),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s12"),
		cmpRi(11, 12),
		jcc("ne", ".Lrt_tg_s13"),
		cmpRi(10, 136),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s13"),
		cmpRi(11, 13),
		jcc("ne", ".Lrt_tg_s14"),
		cmpRi(10, 56),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s14"),
		cmpRi(11, 14),
		jcc("ne", ".Lrt_tg_s15"),
		cmpRi(10, 88),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s15"),
		cmpRi(11, 15),
		jcc("ne", ".Lrt_tg_s16"),
		cmpRi(10, 184),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s16"),
		cmpRi(11, 16),
		jcc("ne", ".Lrt_tg_s19"),
		cmpRi(10, 248),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s19"),
		cmpRi(11, 19),
		jcc("ne", ".Lrt_tg_s20"),
		cmpRi(10, 176),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s20"),
		cmpRi(11, 20),
		jcc("ne", ".Lrt_tg_s21"),
		cmpRi(10, 120),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s21"),
		cmpRi(11, 21),
		jcc("ne", "rt_err_type"),
		cmpRi(10, 152),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_ok"),
		ret(),
	)
}

// Raw-pointer FD builtins (`sys-fd-read-ptr`, `sys-fd-read-exact-ptr`, `sys-fd-write-ptr`, which need `io` + `ffi`):
// their entry routines and builtin closures.
func xaAirRtRawFdPtrSymP(s any) any {
	return (alEqual(s, "rt_b_sys_fd_read_ptr") ||
		alEqual(s, "rt_b_sys_fd_read_exact_ptr") ||
		alEqual(s, "rt_b_sys_fd_write_ptr") ||
		alEqual(s, "rt_clo_sys_fd_read_ptr") ||
		alEqual(s, "rt_clo_sys_fd_read_exact_ptr") ||
		alEqual(s, "rt_clo_sys_fd_write_ptr"))
}

// Predicate excluding --lib/PAL/FFI routines from the static zero-libc ELF64 JIT symbol table. JIT units, Tier-1
// sandboxes included, are never granted `ffi`, so nothing that touches raw memory is linkable from one: `rt_ffi_*`,
// the in-place `rt_fbip_ffi_*`, the `rt_clo_ffi_*` builtin closures and the raw-pointer `sys-fd-*-ptr` symbols.
func xaAirRtJitSkipKeyP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alOr(
				((alLen(s) >= 7) && alEqual(alSub(s, 0, 7), "rt_lib_")),
				func() any {
					return alOr(
						((alLen(s) >= 7) && alEqual(alSub(s, 0, 7), "rt_pal_")),
						func() any {
							return alOr(
								((alLen(s) >= 7) && alEqual(alSub(s, 0, 7), "rt_ffi_")),
								func() any {
									return alOr(
										((alLen(s) >= 12) && alEqual(alSub(s, 0, 12), "rt_fbip_ffi_")),
										func() any {
											return alOr(
												((alLen(s) >= 11) && alEqual(alSub(s, 0, 11), "rt_clo_ffi_")),
												func() any {
													return alOr(xaAirRtRawFdPtrSymP(s), func() any { return alEqual(s, "rt_init_main_tc") })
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

// Tail-recursively filters out --lib/PAL/FFI symbols from the static JIT symbol list.
func xaAirRtJitFilterKeys(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		return xaAirRtJitFilterKeys(
			alTail(xs),
			func() any { if alTruthy(xaAirRtJitSkipKeyP(x)) { return acc }; return alCons(x, acc) }(),
		)
	}
}

// Builds the complete exported JIT symbol list (runtime functions, trampolines, BSS globals, and rt_clo_* closures).
func xaAirRtJitSymsFrom(lmap any) any {
	bclo := xaAirRtBcloTable()
	tramps := []any{
		"_start",
		"rt_gc_entry",
		"rt_call_clo",
		"rt_call_clo_vec",
		"rt_tail_guard",
		"rt_tail_guard_chk",
		"rt_b_xa_try",
		"rt_unwind_return",
		"rt_bad_ret",
		"rt_try_catch",
		"rt_clone_thread",
		"rt_jit_invoke_tramp",
		"rt_sb_longjmp",
		"rt_sha256_blocks_shani",
		"rt_cons_slow",
		"rt_f64_xmm0_to_int",
		"rt_bytes_notstr",
		"rt_err_i64_r0",
		"rt_err_i64_r1",
		"rt_err_i64_r2",
		"rt_err_i64_r3",
		"rt_err_i64_r4",
		"rt_err_i64_r5",
		"rt_err_i64_r6",
		"rt_err_i64_r7",
		"rt_err_i64_r8",
		"rt_err_i64_r9",
		"rt_err_i64_r10",
		"rt_err_i64_r11",
		"rt_err_i64_r12",
		"rt_err_i64_r13",
		"rt_err_i64_r14",
		"rt_err_i64_r15",
	}
	globals := []any{
		"xa_bss_base",
		"rt_static_roots_start",
		"rt_val_t",
		"rt_val_empty_str",
		"rt_user_cli_list",
		"rt_cli_call_args",
		"rt_static_roots_end",
		"rt_str_empty",
		"rt_jit_symtab",
		"rt_opt_sbworker",
		"rt_dyn_roots_head",
		"rt_mut_roots_head",
		"rt_const_roots_head",
		"rt_arena_stack",
		"rt_rem_head",
		"rt_cli_argc",
		"rt_cli_argv",
		"rt_cli_envp",
		"rt_main_stk_limit",
		"rt_const_frozen",
		"rt_perm_lock",
		"rt_perm_ptr",
		"rt_perm_end",
		"rt_sym_lock",
		"rt_sym_buckets",
		"rt_hash_seed",
		"rt_semi_size",
		"rt_multicore_active",
		"rt_weak_swept",
		"rt_node_id",
		"rt_next_local_id",
		"rt_actor_lock",
		"rt_actor_buckets",
		"rt_mon_fl_lock",
		"rt_mon_freelist",
		"rt_msg_slab_lock",
		"rt_msg_slab_head",
		"rt_msg_slab_cnt",
		"rt_xf_blk_lock",
		"rt_xf_blk_head",
		"rt_xf_blk_cnt",
		"rt_dead_thr_lock",
		"rt_dead_thr_head",
		"rt_pool_lock",
		"rt_pool_inited",
		"rt_pool_nworkers",
		"rt_pool_wake_seq",
		"rt_pool_l0_lock",
		"rt_pool_l0_job",
		"rt_pool_l0_gen",
		"rt_pool_l0_done",
		"rt_pool_l0_scratch",
		"rt_pool_l0_inline_job",
		"rt_pool_l1_lock",
		"rt_pool_l1_job",
		"rt_pool_l1_done",
		"rt_pool_l1_helpers",
		"rt_pool_l1_inline_job",
		"rt_pool_fut_lock",
		"rt_pool_fut_ring",
		"rt_pool_fut_head",
		"rt_pool_fut_tail",
		"rt_peer_lock",
		"rt_peer_buckets",
		"rt_listen_fd",
		"rt_listen_port",
		"rt_tcp_conn_cnt",
		"rt_remote_pend",
		"rt_cpend_next",
		"rt_conn_pend",
		"rt_hs_next",
		"rt_hs_slots",
		"rt_ux_fd_lock",
		"rt_ux_fd_generation",
		"rt_unix_fd_tab",
		"rt_shm_generation",
		"rt_shm_tab",
		"rt_proc_lock",
		"rt_proc_generation",
		"rt_rl_stdin_poison",
		"rt_proc_tab",
		"rt_has_avx2_fma",
		"rt_has_sha_ni",
	}
	all := xaAppendFast(
		xaAirRtJitFilterKeys(mapKeys(lmap), nil),
		xaAppendFast(tramps, xaAppendFast(globals, xaAirRtJitFilterKeys(mapKeys(bclo), nil))),
	)
	return xaAirRtJitSymsDedup(all, map[any]any{}, nil)
}

// Returns the full deduplicated JIT runtime symbol table derived from the full merged label map.
func xaAirRtJitSyms() any {
	return xaAirRtJitSymsFrom(xaAirRtFullFnLblMap())
}

// Tests whether a symbol references any JIT or sandbox runtime entry point or closure.
func xaAirRtJitRefP(sym any) any {
	return (alEqual(sym, "rt_b_xa_jit_call") ||
		alEqual(sym, "rt_b_xa_jit_sandbox") ||
		alEqual(sym, "rt_b_xa_jit_sandbox_stats") ||
		alEqual(sym, "rt_b_xa_jit_sandbox_isolated") ||
		alEqual(sym, "rt_build_jit_symalist") ||
		alEqual(sym, "rt_clo_xa_jit_call") ||
		alEqual(sym, "rt_clo_xa_jit_sandbox") ||
		alEqual(sym, "rt_clo_xa_jit_sandbox_stats") ||
		alEqual(sym, "rt_clo_xa_jit_sandbox_isolated"))
}

// Reports whether any symbol in a reference list invokes JIT or sandbox runtime support.
func xaAirRtAnyJitRefP(refs any) any {
	if (refs == nil) {
		return nil
	} else if alTruthy(xaAirRtJitRefP(alHead(refs))) {
		return true
	} else {
		return xaAirRtAnyJitRefP(alTail(refs))
	}
}

// Tests whether a compiled module defines a JIT compiler entry function (xa-jit-compile*).
func xaAirRtJitFnNameP(nm any) any {
	return (alEqual(nm, "xa-jit-compile") ||
		alEqual(nm, "xa-jit-compile-sandbox") ||
		alEqual(nm, "xa_jit_compile") ||
		alEqual(nm, "xa_jit_compile_sandbox"))
}

// Reports whether any function in a module is a JIT compiler entry point.
func xaAirRtAnyJitFnP(fns any) any {
	if (fns == nil) {
		return nil
	} else if alTruthy(xaAirRtJitFnNameP(xaAirFnName(alHead(fns)))) {
		return true
	} else {
		return xaAirRtAnyJitFnP(alTail(fns))
	}
}

// Determines whether a lowered module requires the full JIT symbol table and unshaken runtime exports.
func xaAirRtModUsesJitP(lmod any) any {
	if (lmod == nil) {
		return nil
	} else {
		return alOr(
			xaAirRtAnyJitFnP(xaAirModFuncs(lmod)),
			func() any {
				return alOr(
					xaAirRtAnyJitRefP(xaAirRtShakeScanModFns(xaAirModFuncs(lmod), nil)),
					func() any {
						return xaAirRtAnyJitRefP(xaAirRtCollectBcloRefs(lmod, nil))
					},
				)
			},
		)
	}
}

// Filters candidate JIT symbol names to those actually defined in the linked symbol map.
func xaAirRtFilterDefinedSyms(syms any, defMap any, acc any) any {
	if (syms == nil) {
		return reverse(acc)
	} else {
		s := alHead(syms)
		return xaAirRtFilterDefinedSyms(
			alTail(syms),
			defMap,
			func() any { if (xaSbGet(s, defMap) == nil) { return acc }; return alCons(s, acc) }(),
		)
	}
}

// Builds a name-presence map from a list of AIR functions for subset parity assertions.
func xaAirRtFnNamesMap(fns any, m any) any {
	if (fns == nil) {
		return m
	} else {
		return xaAirRtFnNamesMap(alTail(fns), xaSbPut(xaAirFnName(alHead(fns)), true, m))
	}
}

// Checks that every function in a list is present in a target name map.
func xaAirRtFnSubsetP(fns any, targetM any) any {
	if (fns == nil) {
		return true
	} else if (xaSbGet(xaAirFnName(alHead(fns)), targetM) == nil) {
		return nil
	} else {
		return xaAirRtFnSubsetP(alTail(fns), targetM)
	}
}

// True when IR instructions a, b are `(15 r lbl)` (lea-rip) then `(71 360 r)`: lbl becomes the gs:[360] landing pad
// that rt_sb_longjmp jumps to.
func xaAirRtM4bPadPairP(a any, b any) any {
	return (pairp(a) &&
		pairp(b) &&
		alEqual(alHead(a), 15) &&
		alEqual(alHead(b), 71) &&
		alEqual(nth(1, b), 360) &&
		alEqual(nth(2, b), nth(1, a)))
}

// Collects, in order, every rt_sb_longjmp landing-pad label the M4b x86-64 trampoline IR xs publishes in gs:[360].
func xaAirRtM4bUnwindPads(xs any, acc any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return reverse(acc)
	} else if alTruthy(xaAirRtM4bPadPairP(alHead(xs), alHead(alTail(xs)))) {
		return xaAirRtM4bUnwindPads(alTail(alTail(xs)), alCons(nth(2, alHead(xs)), acc))
	} else {
		return xaAirRtM4bUnwindPads(alTail(xs), acc)
	}
}

// Returns the IR instructions after the label `(0 lbl)` in xs, or nil when xs never defines lbl.
func xaAirRtM4bAfterLabel(xs any, lbl any) any {
	if (xs == nil) {
		return nil
	} else if (pairp(alHead(xs)) && alEqual(alHead(alHead(xs)), 0) && alEqual(nth(1, alHead(xs)), lbl)) {
		return alTail(xs)
	} else {
		return xaAirRtM4bAfterLabel(alTail(xs), lbl)
	}
}

// True when the straight-line prefix xs of a landing pad (up to its first label, branch, call, ret or jmp-r) reloads
// each GC-root callee-saved register rbx/r14/r15 from an rbp frame slot (`(2 reg 5 off)`) and keeps it; flags r3/r14/r15
// record the reloads seen so far, and a later mov-rr / mov-ri / gs load into that register clears its flag.
func xaAirRtM4bPadReloadsP(xs any, r3 any, r14 any, r15 any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return -1 }()
		stop := (alEqual(op, 0) ||
			alEqual(op, 5) ||
			alEqual(op, 7) ||
			alEqual(op, 9) ||
			alEqual(op, 21) ||
			alEqual(op, 60))
		ld := (alEqual(op, 2) && alEqual(nth(2, ins), 5))
		wr := (alEqual(op, 1) || alEqual(op, 4) || alEqual(op, 70))
		dst := func() any { if (alTruthy(ld) || alTruthy(wr)) { return nth(1, ins) }; return -1 }()
		if alTruthy(stop) {
			return alAnd(r3, func() any { return alAnd(r14, func() any { return r15 }) })
		} else {
			return xaAirRtM4bPadReloadsP(
				alTail(xs),
				func() any { if alEqual(dst, 3) { return ld }; return r3 }(),
				func() any { if alEqual(dst, 14) { return ld }; return r14 }(),
				func() any { if alEqual(dst, 15) { return ld }; return r15 }(),
			)
		}
	}
}

// Returns the landing pads in lbls whose straight-line prefix in the trampoline IR ir reaches a call (or any branch)
// before reloading rbx/r14/r15 from the counted frame. rt_sb_longjmp restores the entry-time TC+376..392 copies,
// which no GC updates, and rt_gc_entry pushes those registers as roots.
func xaAirRtM4bStalePads(ir any, lbls any, acc any) any {
	if (lbls == nil) {
		return reverse(acc)
	} else {
		return xaAirRtM4bStalePads(
			ir,
			alTail(lbls),
			func() any { if alTruthy(xaAirRtM4bPadReloadsP(xaAirRtM4bAfterLabel(ir, alHead(lbls)), nil, nil, nil)) { return acc }; return alCons(alHead(lbls), acc) }(),
		)
	}
}

// True when the string s is an element of the list xs.
func xaAirRtM4bStrInP(s any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), s) {
		return true
	} else {
		return xaAirRtM4bStrInP(s, alTail(xs))
	}
}

// Verifies the full M4b merged runtime on x86-64 and aarch64, label-map parity, pre-shaken vs post-shaken soundness,
// and that every x86-64 rt_sb_longjmp landing pad reloads its GC-updated rbx/r14/r15 before any call.
func xaAirRtM4bSelftest() any {
	mX64 := xaAirRtFullMod("x86-64")
	mA64 := xaAirRtFullMod("aarch64")
	vx64 := xaAirVerifyModOpts(mX64, true)
	va64 := xaAirVerifyModOpts(mA64, true)
	e0 := func() any { if alTruthy(alHead(vx64)) { return nil }; return alCons(alCat("x64 full verify failed: ", alStr(nth(1, vx64))), nil) }()
	e1 := func() any { if alTruthy(alHead(va64)) { return e0 }; return alCons(alCat("a64 full verify failed: ", alStr(nth(1, va64))), e0) }()
	lmap := xaAirRtFullFnLblMap()
	loweredLmap := func() any {
		__th_1 := xaAirRtBuildFnLblLoop(xaAirModFuncs(mX64), map[any]any{})
		__th_2 := xaSbPut("rt_gc_entry", []any{"rt_gc_entry", nil, 0}, __th_1)
		__th_3 := xaSbPut("rt_call_clo", []any{"rt_call_clo", nil, 3}, __th_2)
		__th_4 := xaSbPut("rt_call_clo_vec", []any{"rt_call_clo_vec", nil, 2}, __th_3)
		__th_5 := xaSbPut("rt_b_xa_try", []any{"rt_b_xa_try", nil, 1}, __th_4)
		__th_6 := xaSbPut("rt_unwind_return", []any{"rt_unwind_return", nil, 1}, __th_5)
		__th_7 := xaSbPut("rt_clone_thread", []any{"rt_clone_thread", nil, 4}, __th_6)
		__th_8 := xaSbPut("rt_jit_invoke_tramp", []any{"rt_jit_invoke_tramp", nil, 7}, __th_7)
		__th_9 := xaSbPut("rt_sb_longjmp", []any{"rt_sb_longjmp", nil, 1}, __th_8)
		__th_10 := xaSbPut("rt_lib_run_init_on_tc", []any{"rt_lib_run_init_on_tc", nil, 1}, __th_9)
		__th_11 := xaSbPut("xa_init_program", []any{"xa_init_program", nil, 0}, __th_10)
		return xaSbPut("rt_sha256_blocks_shani", []any{"rt_sha256_blocks_shani", nil, 3}, __th_11)
	}()
	e2 := func() any {
		if (alEqual(lmap, loweredLmap) &&
			alEqual(alTail(xaSbGet("rt_b_sha256", lmap)), []any{"rt_b_sha256", nil, 1}) &&
			alEqual(alTail(xaSbGet("rt_b_hmac_sha256", lmap)), []any{"rt_b_hmac_sha256", nil, 2}) &&
			alEqual(alTail(xaSbGet("rt_b_funcall", lmap)), []any{"rt_b_funcall", nil, -1}) &&
			alEqual(alTail(xaSbGet("rt_b_apply", lmap)), []any{"rt_b_apply", nil, -1}) &&
			alEqual(alTail(xaSbGet("rt_b_xa_jit_sandbox", lmap)), []any{"rt_b_xa_jit_sandbox", nil, -1}) &&
			alEqual(alTail(xaSbGet("rt_clone_thread", lmap)), []any{"rt_clone_thread", nil, 4}) &&
			alEqual(alTail(xaSbGet("rt_jit_invoke_tramp", lmap)), []any{"rt_jit_invoke_tramp", nil, 7}) &&
			alEqual(alTail(xaSbGet("rt_call_clo_vec", lmap)), []any{"rt_call_clo_vec", nil, 2}) &&
			alEqual(alTail(xaSbGet("rt_lib_run_init_on_tc", lmap)), []any{"rt_lib_run_init_on_tc", nil, 1}) &&
			alEqual(alTail(xaSbGet("xa_init_program", lmap)), []any{"xa_init_program", nil, 0})) {
			return e1
		} else {
			return alCons("full fn-lbl-map check failed", e1)
		}
	}()
	shkX64 := xaAirRtShakeMod(nil, mX64, nil)
	shkPrX64 := xaAirRtShakenModAndLblMapOpts("x86-64", nil, nil, true)
	shknX64 := alHead(shkPrX64)
	shkA64 := xaAirRtShakeMod(nil, mA64, nil)
	shknA64 := alHead(xaAirRtShakenModAndLblMapOpts("aarch64", nil, nil, true))
	vshkX64 := xaAirVerifyModOpts(shknX64, true)
	vshkA64 := xaAirVerifyModOpts(shknA64, true)
	e3 := func() any {
		if (alTruthy(alHead(vshkX64)) &&
			alTruthy(alHead(vshkA64)) &&
			alEqual(alTail(shkPrX64), lmap) &&
			alTruthy(xaAirRtFnSubsetP(
				xaAirModFuncs(shkX64),
				xaAirRtFnNamesMap(xaAirModFuncs(shknX64), map[any]any{}),
			)) &&
			alTruthy(xaAirRtFnSubsetP(
				xaAirModFuncs(shkA64),
				xaAirRtFnNamesMap(xaAirModFuncs(shknA64), map[any]any{}),
			))) {
			return e2
		} else {
			return alCons("shaken-mod parity/verify failed", e2)
		}
	}()
	trampIr := xaAirM4bTrampolineIr()
	pads := xaAirRtM4bUnwindPads(trampIr, nil)
	stale := xaAirRtM4bStalePads(trampIr, pads, nil)
	e4 := func() any {
		if (!(alTruthy(xaAirRtM4bStrInP("rt_sb_catch", pads)) &&
			alTruthy(xaAirRtM4bStrInP("rt_try_catch", pads)))) {
			return alCons(alCat("m4b unwind landing pads not found: ", alStr(pads)), e3)
		} else if (stale == nil) {
			return e3
		} else {
			return alCons(alCat("m4b unwind landing pads use stale TC+376..392 rbx/r14/r15: ", alStr(stale)), e3)
		}
	}()
	if (e4 == nil) {
		return []any{true, "xa-air-rt-m4b-selftest", xaListLen(xaAirModFuncs(mX64))}
	} else {
		return []any{nil, "xa-air-rt-m4b-selftest", reverse(e4)}
	}
}

// Asserts that every GC/allocator routine carries noguard and never declares a GC-traced val SSA slot.
func xaAirRtCheckGcNogcSlots(fns any, names any, errs any) any {
	if (names == nil) {
		return errs
	} else {
		nm := alHead(names)
		fn := xaAirRtFindFn(fns, nm)
		if (fn == nil) {
			return xaAirRtCheckGcNogcSlots(fns, alTail(names), alCons(alCat("missing GC fn: ", nm), errs))
		} else {
			hasVal := xaAirRtValtblHasValP(xaAirFnValord(fn), xaAirFnValtbl(fn))
			hasNg := xaAirVHasAttrP(xaAirFnAttrs(fn), "noguard")
			e1 := func() any { if alTruthy(hasVal) { return alCons(alCat("GC fn uses val type (N>0): ", nm), errs) }; return errs }()
			e2 := func() any { if alTruthy(hasNg) { return e1 }; return alCons(alCat("GC fn missing noguard: ", nm), e1) }()
			return xaAirRtCheckGcNogcSlots(fns, alTail(names), e2)
		}
	}
}

// Finds a lowered AIR function by exact string name in a module's function list.
func xaAirRtFindFn(fns any, nm any) any {
	if (fns == nil) {
		return nil
	} else if alEqual(xaAirFnName(alHead(fns)), nm) {
		return alHead(fns)
	} else {
		return xaAirRtFindFn(alTail(fns), nm)
	}
}

// Checks whether a lowered function's SSA value table contains any GC-traced "val"-typed slot.
func xaAirRtValtblHasValP(vord any, valtbl any) any {
	if (vord == nil) {
		return nil
	} else {
		e := xaSbGet(alHead(vord), valtbl)
		ty := func() any { if (e == nil) { return nil }; return nth(1, alTail(e)) }()
		if (stringp(ty) && alEqual(ty, "val")) {
			return true
		} else {
			return xaAirRtValtblHasValP(alTail(vord), valtbl)
		}
	}
}

// Checks whether any instruction in a block issues a direct call to a named target routine.
func xaAirRtInstsCallP(insts any, i any, n any, target any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaAirInstOp(ins)
		args := xaAirInstArgs(ins)
		if (alEqual(op, "call") && pairp(args) && alEqual(alHead(args), []any{alSym("imm-sym"), target})) {
			return true
		} else {
			return xaAirRtInstsCallP(insts, alWrap((i + 1)), n, target)
		}
	}
}

// Checks whether any block in a function calls or tailcalls a named target routine.
func xaAirRtBlksCallP(blocks any, b any, nb any, target any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		if (alTruthy(xaAirRtInstsCallP(insts, 0, xaAirVNinsts(insts), target)) ||
			((!(tm == nil)) &&
				alEqual(xaAirTermOp(tm), "tailcall") &&
				pairp(targs) &&
				alEqual(alHead(targs), []any{alSym("imm-sym"), target}))) {
			return true
		} else {
			return xaAirRtBlksCallP(blocks, alWrap((b + 1)), nb, target)
		}
	}
}

// Reports whether a lowered AIR function directly calls or tailcalls a given target symbol.
func xaAirRtFnCallsP(fn any, target any) any {
	blocks := xaAirFnBlocks(fn)
	return xaAirRtBlksCallP(blocks, 0, xaAirVNblks(blocks), target)
}

// Returns the first non-void return operand found across a function's basic blocks.
func xaAirRtBlksRetOp(blocks any, b any, nb any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := xaAirVBlkAt(blocks, b)
		tm := xaAirBlkTerm(blk)
		targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		if ((!(tm == nil)) && alEqual(xaAirTermOp(tm), "ret") && pairp(targs)) {
			return alHead(targs)
		} else {
			return xaAirRtBlksRetOp(blocks, alWrap((b + 1)), nb)
		}
	}
}

// Extracts the return operand of a single-return test function for selftest assertions.
func xaAirRtFnRetOp(fn any) any {
	blocks := xaAirFnBlocks(fn)
	return xaAirRtBlksRetOp(blocks, 0, xaAirVNblks(blocks))
}

// Selftest probe: lowers a one-routine module returning (arch-id) for the named target descriptor and reports
// whether it folded to the constant want (1 for AArch64 targets, 0 for x86-64).
func xaAirRtSelftestArchTdP(tname any, want any) any {
	m := xaAirRtLowerModGroups(
		"m4b_arch_td",
		xaTgtLookup(tname),
		nil,
		[]any{
			[]any{
				[]any{
					alSym("routine"),
					"f_arch_td",
					nil,
					alSym("->"),
					[]any{alSym("i64")},
					[]any{alSym("ret"), []any{alSym("arch-id")}},
				},
			},
		},
	)
	f := xaAirRtFindFn(xaAirModFuncs(m), "f_arch_td")
	return ((!(f == nil)) && alEqual(xaAirRtFnRetOp(f), []any{alSym("imm-i"), want}))
}

// Self-test suite verifying M4a core and M4b Alien-S v2 lowering, print/parse roundtrip, noguard GC invariants, and regressions.
func xaAirRtSelftest() any {
	mX64 := xaAirRtCoreMod("x86-64")
	mA64 := xaAirRtCoreMod("aarch64")
	vx64 := xaAirVerifyModOpts(mX64, true)
	va64 := xaAirVerifyModOpts(mA64, true)
	e0 := func() any { if alTruthy(alHead(vx64)) { return nil }; return alCons(alCat("x64 verify failed: ", alStr(nth(1, vx64))), nil) }()
	e1 := func() any { if alTruthy(alHead(va64)) { return e0 }; return alCons(alCat("a64 verify failed: ", alStr(nth(1, va64))), e0) }()
	px64 := xaAirParseStr(xaAirPrintMod(mX64))
	e2 := func() any { if alTruthy(alHead(px64)) { return e1 }; return alCons(alCat("x64 print/parse failed: ", alStr(alTail(px64))), e1) }()
	e3 := xaAirRtCheckGcNogcSlots(
		xaAirModFuncs(mX64),
		[]any{
			"rt_alloc",
			"rt_alloc_slow",
			"rt_gc_copy",
			"rt_gc_scan_range",
			"rt_gc_scan_obj",
			"rt_gc_sweep_syms",
			"rt_gc_run",
			"rt_gc_grow_for",
		},
		e2,
	)
	lmap := xaAirRtCoreFnLblMap()
	e4 := func() any {
		if (alEqual(alTail(xaSbGet("rt_b_cons", lmap)), []any{"rt_b_cons", nil, 2}) &&
			alEqual(alTail(xaSbGet("rt_b_vec", lmap)), []any{"rt_b_vec", nil, -1}) &&
			alEqual(alTail(xaSbGet("rt_b_not", lmap)), []any{"rt_b_not", nil, 1}) &&
			alEqual(alTail(xaSbGet("rt_intern_buf", lmap)), []any{"rt_intern_buf", nil, 2}) &&
			alEqual(alTail(xaSbGet("rt_err_type", lmap)), []any{"rt_err_type", nil, 0})) {
			return e3
		} else {
			return alCons("fn-lbl-map check failed", e3)
		}
	}()
	tmod := xaAirRtLowerMod(
		"t_impl",
		[]any{
			[]any{
				alSym("routine"),
				"f_impl",
				[]any{[]any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sum"), alSym("i64"), 0}, []any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 99}},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("i"), 2}, []any{alSym("continue")}},
						[]any{alSym("if"), []any{alSym(">"), alSym("i"), 5}, []any{alSym("break")}},
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{alSym("set!"), alSym("sum"), []any{alSym("+"), alSym("sum"), alSym("i")}},
							},
							[]any{
								alSym("aarch64"),
								[]any{
									alSym("set!"),
									alSym("sum"),
									[]any{alSym("+"), alSym("sum"), []any{alSym("*"), alSym("i"), 2}},
								},
							},
							[]any{
								alSym("portable"),
								[]any{alSym("set!"), alSym("sum"), []any{alSym("+"), alSym("sum"), alSym("i")}},
							},
						},
					},
					[]any{alSym("ret"), alSym("sum")},
				},
			},
		},
		"aarch64",
	)
	vt := xaAirVerifyModOpts(tmod, true)
	e5 := func() any { if alTruthy(alHead(vt)) { return e4 }; return alCons(alCat("t_impl verify failed: ", alStr(nth(1, vt))), e4) }()
	growX64 := xaAirRtFindFn(xaAirModFuncs(mX64), "rt_gc_grow_for")
	growA64 := xaAirRtFindFn(xaAirModFuncs(mA64), "rt_gc_grow_for")
	e6 := func() any {
		if ((!(growX64 == nil)) &&
			(!(growA64 == nil)) &&
			alTruthy(xaAirRtFnCallsP(growX64, "rt_gc_entry")) &&
			(!(alTruthy(xaAirRtFnCallsP(growX64, "rt_gc_run")))) &&
			alTruthy(xaAirRtFnCallsP(growA64, "rt_gc_entry")) &&
			(!(alTruthy(xaAirRtFnCallsP(growA64, "rt_gc_run"))))) {
			return e5
		} else {
			return alCons("rt_gc_grow_for gc_entry check failed", e5)
		}
	}()
	eqsetMod := xaAirRtLowerMod(
		"t_eq_set",
		[]any{
			[]any{
				alSym("routine"),
				"f_eq_set",
				[]any{[]any{alSym("c"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("x"), alSym("i64"), 10}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("c"), 0},
						[]any{alSym("set!"), alSym("x"), alSym("y")},
						[]any{alSym("set!"), alSym("x"), alSym("y")},
					},
					[]any{alSym("ret"), alSym("x")},
				},
			},
		},
		"x86-64",
	)
	veq := xaAirVerifyModOpts(eqsetMod, true)
	eqsetFn := xaAirRtFindFn(xaAirModFuncs(eqsetMod), "f_eq_set")
	e7 := func() any {
		if (alTruthy(alHead(veq)) &&
			(!(eqsetFn == nil)) &&
			alEqual(xaAirRtFnRetOp(eqsetFn), []any{alSym("var"), "y"})) {
			return e6
		} else {
			return alCons("t_eq_set check failed", e6)
		}
	}()
	m4bFormsA := []any{
		[]any{alSym("data"), "d_m4b", "string", "m4b"},
		[]any{
			alSym("routine"),
			"f_arch",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("ret"), 999},
		},
		[]any{
			alSym("routine"),
			"f_mem_jit",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("alloca"), 64}}},
				[]any{alSym("icache-flush"), []any{alSym("ptr->i64"), alSym("p")}, 64},
				[]any{alSym("ret"), []any{alSym("ptr->i64"), alSym("p")}},
			},
		},
		[]any{
			alSym("routine"),
			"f_float",
			[]any{
				[]any{alSym("x"), alSym("i64")},
				[]any{alSym("a"), alSym("f64")},
				[]any{alSym("b"), alSym("f64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("c"),
						alSym("f64"),
						[]any{
							alSym("fadd"),
							[]any{
								alSym("fsub"),
								[]any{alSym("fmul"), alSym("a"), alSym("b")},
								[]any{alSym("fdiv"), alSym("a"), []any{alSym("f"), 2.0}},
							},
							[]any{alSym("fsqrt"), []any{alSym("f"), 9.0}},
						},
					},
					[]any{alSym("cf"), alSym("f64"), []any{alSym("fma"), alSym("a"), alSym("b"), alSym("c")}},
					[]any{
						alSym("d"),
						alSym("f64"),
						[]any{alSym("fadd"), alSym("cf"), []any{alSym("i64->f64"), alSym("x")}},
					},
					[]any{alSym("f32a"), alSym("f32"), []any{alSym("f64->f32"), alSym("a")}},
					[]any{alSym("f32b"), alSym("f32"), []any{alSym("f64->f32"), alSym("b")}},
					[]any{
						alSym("f32c"),
						alSym("f32"),
						[]any{
							alSym("f32-fma"),
							alSym("f32a"),
							alSym("f32b"),
							[]any{
								alSym("f32-add"),
								[]any{alSym("f32-sub"), alSym("f32a"), alSym("f32b")},
								[]any{
									alSym("f32-mul"),
									alSym("f32a"),
									[]any{alSym("f32-div"), alSym("f32b"), []any{alSym("f64->f32"), []any{alSym("f"), 2.0}}},
								},
							},
						},
					},
					[]any{
						alSym("d2"),
						alSym("f64"),
						[]any{alSym("fadd"), alSym("d"), []any{alSym("f32->f64"), alSym("f32c")}},
					},
					[]any{
						alSym("ok"),
						alSym("b1"),
						[]any{
							alSym("and"),
							[]any{alSym("f=="), alSym("d2"), alSym("d2")},
							[]any{alSym("f!="), alSym("d2"), []any{alSym("f"), 0.0}},
							[]any{alSym("f<"), []any{alSym("f"), 1.0}, []any{alSym("f"), 2.0}},
							[]any{alSym("f<="), []any{alSym("f"), 1.0}, []any{alSym("f"), 1.0}},
							[]any{alSym("f>"), []any{alSym("f"), 2.0}, []any{alSym("f"), 1.0}},
							[]any{alSym("f>="), []any{alSym("f"), 2.0}, []any{alSym("f"), 2.0}},
							[]any{alSym("f-ord"), alSym("d2"), alSym("d2")},
						},
					},
					[]any{
						alSym("b64"),
						alSym("i64"),
						[]any{alSym("f64->bits"), []any{alSym("bits->f64"), []any{alSym("f64->bits"), alSym("d2")}}},
					},
					[]any{
						alSym("b32"),
						alSym("i32"),
						[]any{alSym("f32->bits"), []any{alSym("bits->f32"), []any{alSym("f32->bits"), alSym("f32c")}}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("+"),
						[]any{alSym("f64->i64"), alSym("d2")},
						alSym("b64"),
						[]any{alSym("zext"), alSym("i64"), alSym("b32")},
						[]any{alSym("if"), alSym("ok"), 1, 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"f_bits",
			[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("popcnt"), alSym("x")}},
					[]any{alSym("l"), alSym("i64"), []any{alSym("clz"), alSym("x")}},
					[]any{alSym("tz"), alSym("i64"), []any{alSym("ctz"), alSym("x")}},
					[]any{
						alSym("sw"),
						alSym("i32"),
						[]any{alSym("bswap32"), []any{alSym("trunc"), alSym("i32"), alSym("x")}},
					},
					[]any{alSym("r1"), alSym("i64"), []any{alSym("rotr32"), alSym("x"), 7}},
					[]any{alSym("r2"), alSym("i32"), []any{alSym("rotr32"), alSym("sw"), 5}},
					[]any{alSym("mh"), alSym("i64"), []any{alSym("mulh"), alSym("x"), alSym("y")}},
					[]any{alSym("umh"), alSym("i64"), []any{alSym("umulh"), alSym("x"), alSym("y")}},
					[]any{alSym("cy"), alSym("i64"), []any{alSym("cycles")}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("+"),
						alSym("p"),
						alSym("l"),
						alSym("tz"),
						[]any{alSym("zext"), alSym("i64"), alSym("sw")},
						alSym("r1"),
						[]any{alSym("zext"), alSym("i64"), alSym("r2")},
						alSym("mh"),
						alSym("umh"),
						alSym("cy"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"f_atomics",
			[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("acc"), alSym("i64"), 0},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{alSym("store-rel"), alSym("i64"), alSym("p"), 0, 10},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("la"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("p"), 0}},
						[]any{alSym("lv"), alSym("i64"), []any{alSym("load-vol"), alSym("i64"), alSym("p"), 0}},
						[]any{alSym("xa"), alSym("i64"), []any{alSym("xadd"), alSym("i64"), alSym("p"), 0, 5}},
						[]any{alSym("xx"), alSym("i64"), []any{alSym("xchg"), alSym("i64"), alSym("p"), 0, 20}},
					},
					[]any{alSym("fence")},
					[]any{alSym("spin-hint")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 2},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("s"), alSym("i64")}, []any{alSym("ov1"), alSym("b1")}},
							[]any{alSym("add-ovf"), alSym("x"), alSym("y")},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("d"), alSym("i64")}, []any{alSym("ov2"), alSym("b1")}},
								[]any{alSym("sub-ovf"), alSym("s"), alSym("y")},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("m"), alSym("i64")}, []any{alSym("ov3"), alSym("b1")}},
									[]any{alSym("mul-ovf"), alSym("d"), alSym("y")},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{alSym("cas"), alSym("i64"), alSym("p"), 0, 20, 30},
										[]any{
											alSym("set!"),
											alSym("acc"),
											[]any{
												alSym("+"),
												alSym("acc"),
												alSym("m"),
												alSym("old"),
												[]any{
													alSym("if"),
													[]any{alSym("and"), alSym("ov1"), alSym("ov2"), alSym("ov3"), alSym("ok")},
													1,
													0,
												},
											},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("+"), alSym("acc"), alSym("la"), alSym("lv"), alSym("xa"), alSym("xx")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"f_clo",
			[]any{[]any{alSym("c"), alSym("val")}, []any{alSym("a"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{alSym("r"), alSym("val"), []any{alSym("call-clo"), alSym("c"), alSym("self"), alSym("a")}},
				},
				[]any{alSym("tailcall-clo"), alSym("c"), alSym("r")},
			},
		},
	}
	m4bData := []any{alHead(m4bFormsA)}
	m4bR1 := alTail(m4bFormsA)
	m4bR2 := []any{
		[]any{
			alSym("routine"),
			"f_arch",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("ret"), []any{alSym("arch-id")}},
		},
		[]any{
			alSym("routine"),
			"f_merged_new",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("ret"), 77},
		},
	}
	m4bX64 := xaAirRtLowerModGroups("m4b_test", "x86-64", m4bData, []any{m4bR1, m4bR2})
	m4bA64 := xaAirRtLowerModGroups("m4b_test", "aarch64", m4bData, []any{m4bR1, m4bR2})
	vm4bX64 := xaAirVerifyModOpts(m4bX64, true)
	vm4bA64 := xaAirVerifyModOpts(m4bA64, true)
	e8 := func() any { if alTruthy(alHead(vm4bX64)) { return e7 }; return alCons(alCat("m4b x64 verify failed: ", alStr(nth(1, vm4bX64))), e7) }()
	e9 := func() any { if alTruthy(alHead(vm4bA64)) { return e8 }; return alCons(alCat("m4b a64 verify failed: ", alStr(nth(1, vm4bA64))), e8) }()
	archX64 := xaAirRtFindFn(xaAirModFuncs(m4bX64), "f_arch")
	archA64 := xaAirRtFindFn(xaAirModFuncs(m4bA64), "f_arch")
	newX64 := xaAirRtFindFn(xaAirModFuncs(m4bX64), "f_merged_new")
	e10 := func() any {
		if (alEqual(xaListLen(xaAirModFuncs(m4bX64)), 7) &&
			(!(archX64 == nil)) &&
			(!(archA64 == nil)) &&
			(!(newX64 == nil)) &&
			alEqual(xaAirRtFnRetOp(archX64), []any{alSym("imm-i"), 0}) &&
			alEqual(xaAirRtFnRetOp(archA64), []any{alSym("imm-i"), 1}) &&
			alEqual(xaAirRtFnRetOp(newX64), []any{alSym("imm-i"), 77})) {
			return e9
		} else {
			return alCons("m4b merge/arch-id check failed", e9)
		}
	}()
	badSelMod := xaAirRtLowerMod(
		"t_bad_sel",
		[]any{
			[]any{
				alSym("routine"),
				"f_bad_sel",
				[]any{[]any{alSym("x"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("ret"), []any{alSym("select"), alSym("x"), 1, 0}},
			},
		},
		"x86-64",
	)
	vbadSel := xaAirVerifyModOpts(badSelMod, true)
	e11 := func() any { if (alHead(vbadSel) == nil) { return e10 }; return alCons("non-b1 (select x 1 0) unexpectedly passed verification", e10) }()
	merged := xaAirRtMergeRoutineGroups(
		[]any{
			nil,
			[]any{
				[]any{alSym("routine"), "b", 1},
				[]any{alSym("routine"), alSym("a"), 2},
				"b",
				nil,
				[]any{alSym("routine"), "b", 3},
			},
			[]any{
				[]any{alSym("routine"), "c", 4},
				[]any{alSym("routine"), alSym("b"), 5},
				[]any{alSym("extra"), alSym("form")},
				[]any{alSym("routine"), "c", 6},
			},
		},
		nil,
	)
	e12 := func() any {
		if alEqual(merged, []any{
			[]any{alSym("routine"), alSym("b"), 5},
			[]any{alSym("routine"), alSym("a"), 2},
			"b",
			nil,
			[]any{alSym("routine"), "c", 6},
			[]any{alSym("extra"), alSym("form")},
		}) {
			return e11
		} else {
			return alCons("indexed runtime merge changed declaration order or override semantics", e11)
		}
	}()
	e13 := func() any {
		if (alTruthy(xaAirRtSelftestArchTdP("aarch64-apple-darwin", 1)) &&
			alTruthy(xaAirRtSelftestArchTdP("aarch64-apple-ios", 1)) &&
			alTruthy(xaAirRtSelftestArchTdP("aarch64-linux-android", 1)) &&
			alTruthy(xaAirRtSelftestArchTdP("aarch64-linux", 1)) &&
			alTruthy(xaAirRtSelftestArchTdP("x86-64-linux-android", 0)) &&
			alTruthy(xaAirRtSelftestArchTdP("x86-64-linux", 0))) {
			return e12
		} else {
			return alCons("(arch-id) ignored the ISA of a target descriptor", e12)
		}
	}()
	if (e13 == nil) {
		return []any{true, "xa-air-rt-selftest", xaListLen(xaAirModFuncs(mX64))}
	} else {
		return []any{nil, "xa-air-rt-selftest", reverse(e13)}
	}
}

// Index each named routine once: keep its first position and last definition, and retain unnamed forms in place.
func xaAirRtIndexRoutineGroups(groups any, forms any, byName any, order any) any {
	if (!(forms == nil)) {
		f := alHead(forms)
		nm := xaAirRtRoutineName(f)
		if stringp(nm) {
			order1 := func() any { if alHas(byName, nm) { return order }; return alCons(nm, order) }()
			return xaAirRtIndexRoutineGroups(groups, alTail(forms), alPut(byName, nm, f), order1)
		} else {
			return xaAirRtIndexRoutineGroups(groups, alTail(forms), byName, alCons(alCons(nil, f), order))
		}
	} else if (groups == nil) {
		return alCons(byName, order)
	} else {
		return xaAirRtIndexRoutineGroups(alTail(groups), alHead(groups), byName, order)
	}
}

// Resolve names in declaration order without rescanning earlier waves; boxed unnamed forms bypass lookup.
func xaAirRtEmitRoutineGroups(order any, byName any, acc any) any {
	if (order == nil) {
		return acc
	} else {
		item := alHead(order)
		form := func() any { if stringp(item) { return alGet(byName, item) }; return alTail(item) }()
		return xaAirRtEmitRoutineGroups(alTail(order), byName, alCons(form, acc))
	}
}

// Merge raw runtime waves from an empty base in one index pass and one emission pass.
func xaAirRtMergeRoutineGroupsIndexed(groups any) any {
	indexed := xaAirRtIndexRoutineGroups(groups, nil, map[any]any{}, nil)
	return xaAirRtEmitRoutineGroups(alTail(indexed), alHead(indexed), nil)
}

// Pre-shake raw merged runtime routines for backends that need all portable data records.
func xaAirRtShakenRawFromRefs(target any, uRefs any, extraRoots any) any {
	return xaAirRtShakenRawFromRefsOpts(target, uRefs, extraRoots, nil, nil)
}

// Compute raw runtime reachability, also recording references to non-routine labels for static-data liveness.
func xaAirRtRawWorklistIndexed(wl any, visited any, aliasM any, bodyM any, target any, bcloTbl any, index any) any {
	if (wl == nil) {
		return visited
	} else {
		sym := alHead(wl)
		rest := alTail(wl)
		canon := func() any { if stringp(sym) { return xaSbGetVal(sym, aliasM) }; return nil }()
		key := func() any { if (canon == nil) { return sym }; return canon }()
		if ((!stringp(key)) || alTruthy(xaSbHasP(key, visited))) {
			return xaAirRtRawWorklistIndexed(rest, visited, aliasM, bodyM, target, bcloTbl, index)
		} else {
			visited1 := xaSbPut(key, true, visited)
			deps := func() any { if (canon == nil) { return nil }; return xaAirM4bTmplDeps(index, canon, rest) }()
			next := func() any {
				if (canon == nil) {
					clo := func() any { if ((alLen(key) >= 7) && alEqual(alSub(key, 0, 7), "rt_clo_")) { return xaSbGetVal(key, bcloTbl) }; return nil }()
					if (clo == nil) {
						return rest
					} else {
						return alCons(alHead(clo), rest)
					}
				} else if alTruthy(deps) {
					return alTail(deps)
				} else {
					return xaAirRtRawScanBody(xaSbGetVal(canon, bodyM), target, bcloTbl, rest)
				}
			}()
			return xaAirRtRawWorklistIndexed(next, visited1, aliasM, bodyM, target, bcloTbl, index)
		}
	}
}

// Filter portable data by label; only data referenced by a kept routine needs eager interning in a static ELF.
func xaAirRtRawLiveData(data any, visited any, acc any) any {
	if (data == nil) {
		return reverse(acc)
	} else {
		item := alHead(data)
		return xaAirRtRawLiveData(
			alTail(data),
			visited,
			func() any { if alTruthy(xaSbHasP(alHead(item), visited)) { return alCons(item, acc) }; return acc }(),
		)
	}
}

// Parse only the portable data a static ELF interns eagerly, straight from the flattened data forms: PAL-only labels
// (pal-m) and labels the reachability walk never recorded are dropped before parsing, keeping the merged order.
// Keep live data forms in `visited` while skipping unconditionally dropped PAL labels (`pal-m`) and
// gating `rt_d_ffi_*` diagnostic strings on `rt_ffi_trap_msg` reachability (matching `xa-air-rt-drop-pal-data`).
func xaAirRtLiveDataForms(forms any, palM any, visited any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		lbl := func() any { if (pairp(f) && pairp(alTail(f))) { return alHead(alTail(f)) }; return nil }()
		if (stringp(lbl) &&
			(alTruthy(xaSbHasP(lbl, palM)) ||
				(!(alTruthy(xaSbHasP(lbl, visited)))) ||
				(alTruthy(xaAirRtPalFfiStrP(lbl)) && (!(alTruthy(xaSbHasP("rt_ffi_trap_msg", visited))))))) {
			return xaAirRtLiveDataForms(alTail(forms), palM, visited, acc)
		} else {
			dr := xaAirParseData(f)
			if alTruthy(xaAirErrP(dr)) {
				panic(alTail(dr))
			} else if (alTruthy(xaSbHasP(alHead(alTail(dr)), visited)) &&
				((!alTruthy(xaAirRtPalFfiStrP(alHead(alTail(dr))))) ||
					alTruthy(xaSbHasP("rt_ffi_trap_msg", visited)))) {
				return xaAirRtLiveDataForms(alTail(forms), palM, visited, alCons(alTail(dr), acc))
			} else {
				return xaAirRtLiveDataForms(alTail(forms), palM, visited, acc)
			}
		}
	}
}

// The program-independent half of `xa-air-rt-live-data-forms` (a fused wave computes it on a worker): every portable
// data form but the PAL-only ones (pal-m), parsed, each paired with the builtin-closure labels a scan of the record
// finds, in scan order. Returns ((label kind payload) . closures) pairs in merged order.
func xaAirRtStaticDataItems(forms any, palM any, tbl any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		lbl := func() any { if (pairp(f) && pairp(alTail(f))) { return alHead(alTail(f)) }; return nil }()
		if (stringp(lbl) && alTruthy(xaSbHasP(lbl, palM))) {
			return xaAirRtStaticDataItems(alTail(forms), palM, tbl, acc)
		} else {
			dr := xaAirParseData(f)
			if alTruthy(xaAirErrP(dr)) {
				panic(alTail(dr))
			} else {
				return xaAirRtStaticDataItems(
					alTail(forms),
					palM,
					tbl,
					alCons(alCons(alTail(dr), reverse(alTail(xaAirRtScanSexpBclos([]any{alTail(dr)}, tbl, map[any]any{}, nil)))), acc),
				)
			}
		}
	}
}

// Keep the `xa-air-rt-static-data-items` records whose label the reachability walk recorded (gating `rt_d_ffi_*`
// strings on `rt_ffi_trap_msg` reachability), in order. Returns (records . per-record-closure-lists).
func xaAirRtLiveDataItems(items any, visited any, acc any, bacc any) any {
	if (items == nil) {
		return alCons(reverse(acc), reverse(bacc))
	} else {
		it := alHead(items)
		lbl := alHead(alHead(it))
		if (alTruthy(xaSbHasP(lbl, visited)) &&
			((!alTruthy(xaAirRtPalFfiStrP(lbl))) || alTruthy(xaSbHasP("rt_ffi_trap_msg", visited)))) {
			return xaAirRtLiveDataItems(alTail(items), visited, alCons(alHead(it), acc), alCons(alTail(it), bacc))
		} else {
			return xaAirRtLiveDataItems(alTail(items), visited, acc, bacc)
		}
	}
}

// `xa-air-rt-bclo-refs-from-fn-lists` without a module, for data records whose closures were scanned per record
// (`data-lists`, in record order): the same first-occurrence merge without walking the payloads again.
func xaAirRtBcloRefsFromLists(fnLists any, dataLists any) any {
	r0 := xaAirRtMergeFnBcloLists(fnLists, map[any]any{}, nil)
	r1 := xaAirRtMergeFnBcloLists(dataLists, alHead(r0), alTail(r0))
	return reverse(alTail(r1))
}

// Map routine names (a template-selected runtime carries names) back to their merged raw forms; forms pass through.
func xaAirRtNamedForms(rforms any) any {
	if ((rforms == nil) || (!stringp(alHead(rforms)))) {
		return rforms
	} else {
		return xaAirRtNamesToForms(
			rforms,
			xaAirRtIndexFormsByName(xaAirRtFullMergedForms(), map[any]any{}),
			nil,
		)
	}
}

// Index the merged raw routine forms by routine name.
func xaAirRtIndexFormsByName(forms any, m any) any {
	if (forms == nil) {
		return m
	} else {
		nm := xaAirRtRoutineName(alHead(forms))
		return xaAirRtIndexFormsByName(
			alTail(forms),
			func() any { if stringp(nm) { return xaSbPut(nm, alHead(forms), m) }; return m }(),
		)
	}
}

// Look every name up in the form index, raising on a name that is not a runtime routine.
func xaAirRtNamesToForms(names any, m any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		f := xaSbGetVal(alHead(names), m)
		if (f == nil) {
			panic(alCat("xa-air-rt: unknown runtime routine ", alHead(names)))
		} else {
			return xaAirRtNamesToForms(alTail(names), m, alCons(f, acc))
		}
	}
}

