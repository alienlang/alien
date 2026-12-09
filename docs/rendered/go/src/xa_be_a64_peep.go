// [Alien pure view (go) | 56 fns, 0 structs | 0 effectful]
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
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Encode an f64 bit pattern as the 8-bit VFP immediate of `fmov Dd, #imm`, or return -1 when it is not representable
// (the low 48 bits must be zero and the exponent must be `!b:bbbbbbbb:cd`).
func xaBeA64FmovImm8(bits any) any {
	cs := xaBeA64U64Chunks(bits)
	w3 := nth(3, cs)
	if (!((nth(0, cs) == 0) && (nth(1, cs) == 0) && (nth(2, cs) == 0))) {
		return -1
	} else {
		b := (alShr(w3, 13) & 1)
		mid := (alShr(w3, 6) & 255)
		nb := (alShr(w3, 14) & 1)
		if ((mid == func() any { if (b == 1) { return 255 }; return 0 }()) && (nb == alWrap((1 - b)))) {
			return (alWrap(alShl(alShr(w3, 15), 7)) | (alWrap(alShl(b, 6)) | (alWrap(alShl((alShr(w3, 4) & 3), 4)) | (w3 & 15))))
		} else {
			return -1
		}
	}
}

// Decode the raw IEEE-754 bit pattern of an `imm-f` AIR operand payload (special names, `#x` hex, or decimal).
func xaBeA64ImmFBits(a1 any) any {
	spbits := xaBeA64FloatSpecialBits(a1)
	if (!(spbits == nil)) {
		return spbits
	} else if alTruthy(xaAirHexImmP(a1)) {
		return xaBeA64ParseHexI64(a1)
	} else {
		return xaBeA64F64ToBits(f64(a1))
	}
}

// Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 8B `xba_dfk_` pool entry matching `bits`.
// local
func xaBeA64FindF64PoolLbl(xs any, bits any, lim any) any {
	if ((xs == nil) || (lim <= 0)) {
		return nil
	} else {
		d0 := alHead(xs)
		r1 := alTail(xs)
		if (pairp(d0) &&
			alEq(alHead(d0), 46) &&
			alEqual(alHead(alTail(d0)), bits) &&
			pairp(r1) &&
			pairp(alHead(r1)) &&
			alEq(alHead(alHead(r1)), 0) &&
			stringp(alHead(alTail(alHead(r1)))) &&
			alTruthy(func() any {
				p := stringFind(alHead(alTail(alHead(r1))), "xba_dfk_", 0)
				return (numberp(p) && (p >= 0))
			}()) &&
			pairp(alTail(r1)) &&
			alEqual(alHead(alTail(r1)), []any{50})) {
			return alHead(alTail(alHead(r1)))
		} else {
			return xaBeA64FindF64PoolLbl(r1, bits, alWrap((lim - 1)))
		}
	}
}

// Materialize f64 bits into FPR `freg` with the shortest sequence: `movi` for +0.0, one `fmov #imm8`, a deduplicated
// data-pool `adrp`+`add`+`ldr d` through GPR `tmp` when move-wide needs >= 3 insns, else move-wide + `fmov`.
func xaBeA64EmitF64BitsFpr(bits any, freg any, tmp any, st any) any {
	imm8 := xaBeA64FmovImm8(bits)
	if alEqual(bits, 0) {
		return xaBeA64Emit([]any{alSym("v-movi0"), freg}, st)
	} else if (imm8 >= 0) {
		return xaBeA64Emit([]any{alSym("fmov-di"), freg, imm8}, st)
	} else if (xaListLen(xaBeA64EmitImm64Onto(tmp, bits, nil)) >= 3) {
		hit := xaBeA64FindF64PoolLbl(xaCmodXcmdata(nth(2, st)), bits, 512)
		if (!(hit == nil)) {
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), tmp, hit}, __th_1)
			return xaBeA64EmitLoadOff(alSym("d"), freg, tmp, 0, 17, __th_2)
		} else {
			lp := xaBeA64NewDataLbl("xba_dfk_", st)
			lbl := alHead(lp)
			st1 := alTail(lp)
			cm1 := func() any {
				__th_1 := nth(2, st1)
				__th_2 := xaCmodEmitData([]any{50}, __th_1)
				__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
				return xaCmodEmitData([]any{46, bits}, __th_3)
			}()
			__th_1 := []any{nth(0, st1), nth(1, st1), cm1}
			__th_2 := xaBeA64Emit([]any{alSym("adr-lbl"), tmp, lbl}, __th_1)
			return xaBeA64EmitLoadOff(alSym("d"), freg, tmp, 0, 17, __th_2)
		}
	} else {
		__th_1 := st
		__th_2 := xaBeA64EmitImm64(tmp, bits, __th_1)
		return xaBeA64Emit([]any{alSym("fmov-dx"), freg, tmp}, __th_2)
	}
}

// Load a constant AIR operand into FPR `freg`: `imm-f` payloads use `xa-be-a64-emit-f64-bits-fpr`, every other constant
// keeps the GPR staging through `tmp` + `fmov`.
func xaBeA64LoadConstFpr(op any, freg any, tmp any, dataMap any, st any) any {
	if alEq(xaAirVOpTag(op), alSym("imm-f")) {
		return xaBeA64EmitF64BitsFpr(xaBeA64ImmFBits(xaAirVOpArg1(op)), freg, tmp, st)
	} else {
		__th_1 := st
		__th_2 := xaBeA64LoadConstReg(op, tmp, nil, dataMap, __th_1)
		return xaBeA64Emit([]any{alSym("fmov-dx"), freg, tmp}, __th_2)
	}
}

// True when `l.bitcast` of constant `op` into f64 location `xloc` can use the FPR constant forms: the destination is an
// FPR and the operand is raw integer bits (`imm-i`) or an `imm-f` literal.
func xaBeA64F64ImmToFprP(xloc any, op any) any {
	tag := xaAirVOpTag(op)
	a1 := xaAirVOpArg1(op)
	return ((xaBeA64OpFprId(xloc) >= 0) &&
		((alEq(tag, alSym("imm-i")) && numberp(a1) && (!f64p(a1))) || alEq(tag, alSym("imm-f"))))
}

// Materialize the constant f64 operand `op` straight into the FPR named by `xloc` (staging through `x16` if needed).
func xaBeA64EmitF64ImmToFpr(xloc any, op any, st any) any {
	a1 := xaAirVOpArg1(op)
	bits := func() any { if alEq(xaAirVOpTag(op), alSym("imm-f")) { return xaBeA64ImmFBits(a1) }; return a1 }()
	return xaBeA64EmitF64BitsFpr(bits, xaBeA64OpFprId(xloc), 16, st)
}

// Audited runtime leaves allowed inside NHR code: GC-free per `xa-be-a64-rt-nogc-p`, never arena entry/exit, never the
// variadic argv-staging ABI, and none of the helpers that read `hp`/`hl` or touch GC metadata.
func xaBeA64RtNhrP(callee any) any {
	return alAnd(
		stringp(callee),
		func() any {
			return alAnd(
				xaBeA64RtNogcP(callee),
				func() any {
					return ((!(alTruthy(stringEqAt(callee, 0, "rt_arena_")))) &&
						(!alTruthy(xaBeA64RtVariadicP(callee))) &&
						(!(alEqual(callee, "rt_rem_slot"))) &&
						(!(alEqual(callee, "rt_b_recv_stash_put"))) &&
						(!(alEqual(callee, "rt_ffi_memset"))) &&
						(!(alEqual(callee, "rt_fatal_str"))) &&
						(!(alEqual(callee, "rt_w1d_in_nursery"))) &&
						(!(alEqual(callee, "rt_w1d_vec_writable"))) &&
						(!(alEqual(callee, "rt_w1d_strbuf_writable"))) &&
						(!(alEqual(callee, "rt_b_fx_add"))) &&
						(!(alEqual(callee, "rt_b_fx_sub"))) &&
						(!(alEqual(callee, "rt_b_fx_mul"))) &&
						(!(alEqual(callee, "rt_b_fx_div"))) &&
						(!(alEqual(callee, "rt_b_fx_mod"))))
				},
			)
		},
	)
}

// True for AIR-L `l.*` opcodes that may appear in NHR code (rejects allocation, GC polls, write barriers, syscalls,
// frame/heap/limit register access, thread-context slots and any `l.arena*` op).
func xaBeA64NhrLOpOkP(op any) any {
	return (!(alEqual(op, "l.alloc") ||
		alEqual(op, "l.alloc.fill") ||
		alEqual(op, "l.gc.poll") ||
		alEqual(op, "l.sys") ||
		alEqual(op, "l.store.wb") ||
		alEqual(op, "l.fp.get") ||
		alEqual(op, "l.hp.get") ||
		alEqual(op, "l.hp.set") ||
		alEqual(op, "l.hl.get") ||
		alEqual(op, "l.hl.set") ||
		alEqual(op, "l.tc.load") ||
		alEqual(op, "l.tc.store") ||
		alTruthy(stringEqAt(op, 0, "l.arena"))))
}

// Classify one call for NHR analysis: `deps` (t = none yet, list = module callees) or nil when the call is not provable.
func xaBeA64NhrCallDeps(op any, args any, attrs any, deps any) any {
	callee := xaAirVCalleeName(args)
	if ((callee == nil) || (pairp(attrs) && alTruthy(xaAirVHasAttrP(attrs, "safepoint")))) {
		return nil
	} else if alTruthy(xaAirVCallOpP(op)) {
		return alCons(callee, func() any { if alEq(deps, true) { return nil }; return deps }())
	} else if alTruthy(xaBeA64RtNhrP(callee)) {
		return deps
	} else {
		return nil
	}
}

// Scan one block's instructions for NHR eligibility, threading the dependency state (nil stops the scan).
func xaBeA64NhrInstDeps(insts any, i any, n any, deps any) any {
	if ((deps == nil) || (i >= n)) {
		return deps
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		d1 := func() any {
			if (alTruthy(xaAirVCallOpP(op)) || alEqual(op, "call.rt")) {
				return xaBeA64NhrCallDeps(op, xaAirInstArgs(ins), xaAirInstAttrs(ins), deps)
			} else if (alEqual(op, "h.const") || alEqual(op, "h.refine")) {
				return deps
			} else if alTruthy(stringEqAt(op, 0, "v.")) {
				return deps
			} else if (alTruthy(stringEqAt(op, 0, "l.")) && alTruthy(xaBeA64NhrLOpOkP(op))) {
				return deps
			} else {
				return nil
			}
		}()
		return xaBeA64NhrInstDeps(insts, alWrap((i + 1)), n, d1)
	}
}

// Scan every block (handler blocks and user traps disqualify; tail calls count as call-graph edges).
func xaBeA64NhrBlkDeps(blocks any, i any, n any, deps any) any {
	if ((deps == nil) || (i >= n)) {
		return deps
	} else {
		blk := xaAirVBlkAt(blocks, i)
		tm := xaAirBlkTerm(blk)
		op := alStr(xaAirTermOp(tm))
		args := xaAirTermArgs(tm)
		d1 := func() any {
			if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) {
				return nil
			} else if (alTruthy(xaAirVCallOpP(op)) || alEqual(op, "tailcall.rt")) {
				return xaBeA64NhrCallDeps(op, args, xaAirTermAttrs(tm), deps)
			} else if (alEqual(op, "ret") ||
				alEqual(op, "jump") ||
				alEqual(op, "br") ||
				alEqual(op, "switch") ||
				alEqual(op, "unreachable")) {
				return deps
			} else if (alEqual(op, "trap") && pairp(args) && (!(alEqual(alStr(xaAirVOpArg1(alHead(args))), "user")))) {
				return deps
			} else {
				return nil
			}
		}()
		return xaBeA64NhrBlkDeps(
			blocks,
			alWrap((i + 1)),
			n,
			xaBeA64NhrInstDeps(xaAirBlkInsts(blk), 0, xaAirVNinsts(xaAirBlkInsts(blk)), d1),
		)
	}
}

// Dependency state of one AIR-L function: t (leaf-like), a callee name list, or nil (not NHR).
func xaBeA64NhrFnDeps(fn any) any {
	blocks := xaAirFnBlocks(fn)
	return xaBeA64NhrBlkDeps(blocks, 0, xaAirVNblks(blocks), true)
}

// Collect optimistic NHR candidates and their call-graph edges for greatest-fixpoint pruning.
func xaBeA64NhrInit(funcs any, candidates any, edges any) any {
	if (funcs == nil) {
		return alCons(candidates, edges)
	} else {
		fn := alHead(funcs)
		nm := xaAirFnName(fn)
		deps := xaBeA64NhrFnDeps(fn)
		return xaBeA64NhrInit(
			alTail(funcs),
			func() any { if alTruthy(deps) { return alPut(candidates, nm, true) }; return candidates }(),
			func() any { if pairp(deps) { return alCons(alCons(nm, deps), edges) }; return edges }(),
		)
	}
}

// Prove transitive NHR over `funcs` (closed recursive cycles survive, calls leaving the set are pruned); returns the
// name map or nil when no function qualifies.
func xaBeA64ComputeNhrFns(funcs any) any {
	init := xaBeA64NhrInit(funcs, map[any]any{}, nil)
	m := xaBeA64SvFixpoint(alTail(init), alHead(init))
	if (alLen(m) == 0) {
		return nil
	} else {
		return m
	}
}

// True when every callee in `deps` is `self-nm` (self-recursion is the only call-graph edge a local check can close).
func xaBeA64NhrAllSelfP(deps any, selfNm any) any {
	if (deps == nil) {
		return true
	} else if alEqual(alHead(deps), selfNm) {
		return xaBeA64NhrAllSelfP(alTail(deps), selfNm)
	} else {
		return nil
	}
}

// Single-function NHR check used without module facts: leaf, NHR-runtime-only, or purely self-recursive functions.
func xaBeA64FnLocalNhrP(airFn any) any {
	deps := xaBeA64NhrFnDeps(airFn)
	if (deps == nil) {
		return nil
	} else if alEq(deps, true) {
		return true
	} else {
		return xaBeA64NhrAllSelfP(deps, xaAirFnName(airFn))
	}
}

// Resolve the NHR callee map for compiling `air-fn`: nil when disabled (fast RA, sandbox), a module map as given, or for
// `'local` the singleton self map when the function passes the local check.
func xaBeA64NhrResolve(nhr any, airFn any, cmod any, fastRaP any) any {
	if ((nhr == nil) || alTruthy(fastRaP) || alTruthy(xaCmodSandboxP(cmod))) {
		return nil
	} else if alEq(nhr, alSym("local")) {
		if alTruthy(xaBeA64FnLocalNhrP(airFn)) {
			return alPut(map[any]any{}, xaAirFnName(airFn), true)
		} else {
			return nil
		}
	} else {
		return nhr
	}
}

// Module NHR map for user code compiled into `cmod` (nil for sandboxed modules, which keep every call a safepoint).
func xaBeA64UserNhrFns(funcs any, cmod any) any {
	if alTruthy(xaCmodSandboxP(cmod)) {
		return nil
	} else {
		return xaBeA64ComputeNhrFns(funcs)
	}
}

// Append no-heap-regs facts `nhr` as element 8 of each packed worker task list in vector `tasks` (unchanged when nil).
func xaBeA64ParTasksAddNhr(tasks any, i any, n any, nhr any) any {
	if ((nhr == nil) || (i >= n)) {
		return tasks
	} else {
		return xaBeA64ParTasksAddNhr(
			alPut(tasks, i, xaAppendFast(alVecRef(tasks, i), []any{nhr})),
			alWrap((i + 1)),
			n,
			nhr,
		)
	}
}

// Clear the safepoint bit of a direct `call`/`call.u` MIR instruction whose callee is in `nhr-m` (no GC can run in the
// callee, so live roots need no GC-visible home across it); every other instruction is returned unchanged.
func xaBeA64NhrDemoteCall(mi any, ins any, op any, c0 any, nhrM any) any {
	if ((nhrM == nil) ||
		(!(c0 == 99)) ||
		((xaAirRaMinstFlags(mi) & 1) == 0) ||
		(!(alEqual(op, "call") || alEqual(op, "call.u")))) {
		return mi
	} else {
		attrs := xaAirInstAttrs(ins)
		callee := xaAirVCalleeName(xaAirInstArgs(ins))
		if ((!(callee == nil)) &&
			alHas(nhrM, callee) &&
			(!(pairp(attrs) && alTruthy(xaAirVHasAttrP(attrs, "safepoint"))))) {
			return alPut(mi, 4, alWrap((xaAirRaMinstFlags(mi) - 1)))
		} else {
			return mi
		}
	}
}

// True when `ins` neither reads nor writes NZCV nor touches GPR `r`, so a `cset r` may move across it.
func xaBeA64PeepCsetNeutralP(ins any, r any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("movz"), alSym("movn"), alSym("movk"), alSym("adr-ldr-x"), alSym("adr-lbl"), alSym("adr-lbl-add"):
		return (!(alEqual(nth(1, ins), r)))
	case alSym("mov-rr"), alSym("add-i"), alSym("sub-i"), alSym("neg-r"), alSym("mvn-r"):
		return ((!(alEqual(nth(1, ins), r))) && (!(alEqual(nth(2, ins), r))))
	default:
		return nil
	}
}

// Scan up to `fuel` neutral insns after `cset r`; returns `(mids-rev . rest)` when `rest` starts with `cmp-i r 0`.
func xaBeA64PeepCsetSinkScan(xs any, r any, fuel any, midsRev any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(func() any {
		ins := alHead(xs)
		return (alEq(alHead(ins), alSym("cmp-i")) && alEqual(nth(1, ins), r) && alEqual(nth(2, ins), 0))
	}()) {
		if (midsRev == nil) {
			return nil
		} else {
			return alCons(midsRev, xs)
		}
	} else if (fuel <= 0) {
		return nil
	} else if alTruthy(xaBeA64PeepCsetNeutralP(alHead(xs), r)) {
		return xaBeA64PeepCsetSinkScan(alTail(xs), r, alWrap((fuel - 1)), alCons(alHead(xs), midsRev))
	} else {
		return nil
	}
}

// Forward loop sinking each `cset r cc` past flag/`r`-neutral moves so it lands next to its `cmp-i r 0` test.
func xaBeA64PeepPreLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		if (alEq(alHead(ins), alSym("cset")) && pairp(alTail(xs))) {
			m := xaBeA64PeepCsetSinkScan(alTail(xs), nth(1, ins), 4, nil)
			if (m == nil) {
				return xaBeA64PeepPreLoop(alTail(xs), alCons(ins, acc))
			} else {
				return xaBeA64PeepPreLoop(alTail(m), alCons(ins, xaAppendFast(alHead(m), acc)))
			}
		} else {
			return xaBeA64PeepPreLoop(alTail(xs), alCons(ins, acc))
		}
	}
}

// True when `xs` contains an instruction with opcode `op` (zero-alloc prescan).
func xaBeA64PeepHasOpP(xs any, op any) any {
	if (xs == nil) {
		return nil
	} else if alEq(alHead(alHead(xs)), op) {
		return true
	} else {
		return xaBeA64PeepHasOpP(alTail(xs), op)
	}
}

// Pre-peephole pass: sinks `cset` next to its `cmp-i #0` so the backward fusion folds `cset; cmp; csel/b.cc` (bool
// boxing of `fcmp` results). Returns `ir` itself when it contains no `cset`.
func xaBeA64PeepPre(ir any) any {
	if alTruthy(xaBeA64PeepHasOpP(ir, alSym("cset"))) {
		return xaBeA64PeepPreLoop(ir, nil)
	} else {
		return ir
	}
}

// True for the frame base registers whose slots are thread-private and never device memory (`x29`, `sp`).
func xaBeA64PeepFrameBaseP(b any) any {
	return (alEqual(b, 29) || alEqual(b, 31))
}

// Rewrite for `str/stur xR, [fb, off]; ldr/ldur xR2, [fb, off]`: `'drop` (R2 = R), a `mov-rr R2 R`, or nil (no match).
func xaBeA64PeepStLdRep(ins any, ins1 any) any {
	op := alHead(ins)
	op1 := alHead(ins1)
	if ((alEq(op, alSym("str-x")) || alEq(op, alSym("stur-x"))) &&
		(alEq(op1, alSym("ldr-x")) || alEq(op1, alSym("ldur-x"))) &&
		alTruthy(xaBeA64PeepFrameBaseP(nth(2, ins))) &&
		alEqual(nth(2, ins), nth(2, ins1)) &&
		alEqual(nth(3, ins), nth(3, ins1)) &&
		numberp(nth(1, ins)) &&
		numberp(nth(1, ins1)) &&
		(nth(1, ins) < 29) &&
		(nth(1, ins1) < 29)) {
		if (nth(1, ins) == nth(1, ins1)) {
			return alSym("drop")
		} else {
			return []any{alSym("mov-rr"), nth(1, ins1), nth(1, ins)}
		}
	} else {
		return nil
	}
}

// True when `mov-rr d s` is dead because the very next instruction overwrites all of `d` without reading it.
func xaBeA64PeepDeadMovP(ins any, ins1 any) any {
	d := nth(1, ins)
	s := nth(2, ins)
	return alAnd(
		numberp(d),
		func() any {
			return alAnd(
				numberp(s),
				func() any {
					return alAnd(
						(d < 29),
						func() any {
							return alAnd((s < 31), func() any { return xaBeA64PeepKillsGprP(ins1, d) })
						},
					)
				},
			)
		},
	)
}

// Rewrite `cmp-i r 0; b.eq/b.ne L` to `cbz/cbnz r L` (flags must be dead on fallthrough and at `L`), or return nil.
func xaBeA64PeepCmp0Br(ins any, ins1 any, rest any, flagM any) any {
	if (alEq(alHead(ins), alSym("cmp-i")) &&
		alEqual(nth(2, ins), 0) &&
		numberp(nth(1, ins)) &&
		(nth(1, ins) < 31) &&
		alEq(alHead(ins1), alSym("bcond")) &&
		(alEqual(nth(1, ins1), "eq") || alEqual(nth(1, ins1), "ne")) &&
		alTruthy(xaBeA64PeepFlagsDeadBothP(rest, nth(2, ins1), flagM))) {
		return []any{
			func() any { if alEqual(nth(1, ins1), "eq") { return alSym("cbz") }; return alSym("cbnz") }(),
			nth(1, ins),
			nth(2, ins1),
		}
	} else {
		return nil
	}
}

// Forward post-RA rewrite loop over the final IR (self/dead moves, frame reload forwarding, cbz/cbnz fusion).
func xaBeA64PeepPostLoop(xs any, flagM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		rest := alTail(xs)
		ins1 := func() any { if pairp(rest) { return alHead(rest) }; return nil }()
		if (alEq(op, alSym("mov-rr")) && alEqual(nth(1, ins), nth(2, ins))) {
			return xaBeA64PeepPostLoop(rest, flagM, acc)
		} else if (alEq(op, alSym("mov-rr")) && pairp(ins1) && alTruthy(xaBeA64PeepDeadMovP(ins, ins1))) {
			return xaBeA64PeepPostLoop(rest, flagM, acc)
		} else if (ins1 == nil) {
			return xaBeA64PeepPostLoop(rest, flagM, alCons(ins, acc))
		} else if (alEq(op, alSym("str-x")) || alEq(op, alSym("stur-x"))) {
			rep := xaBeA64PeepStLdRep(ins, ins1)
			if (rep == nil) {
				return xaBeA64PeepPostLoop(rest, flagM, alCons(ins, acc))
			} else if alEq(rep, alSym("drop")) {
				return xaBeA64PeepPostLoop(alTail(rest), flagM, alCons(ins, acc))
			} else {
				return xaBeA64PeepPostLoop(alTail(rest), flagM, alCons(rep, alCons(ins, acc)))
			}
		} else if (alEq(op, alSym("cmp-i")) && (!(flagM == nil))) {
			fz := xaBeA64PeepCmp0Br(ins, ins1, alTail(rest), flagM)
			if (fz == nil) {
				return xaBeA64PeepPostLoop(rest, flagM, alCons(ins, acc))
			} else {
				return xaBeA64PeepPostLoop(alTail(rest), flagM, alCons(fz, acc))
			}
		} else {
			return xaBeA64PeepPostLoop(rest, flagM, alCons(ins, acc))
		}
	}
}

// True when `xs` holds any `cmp-i r 0` immediately followed by `b.eq`/`b.ne` (gates the label-info pass).
func xaBeA64PeepHasCmp0BrP(xs any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return nil
	} else if alTruthy(func() any {
		ins := alHead(xs)
		ins1 := alHead(alTail(xs))
		return (alEq(alHead(ins), alSym("cmp-i")) &&
			alEqual(nth(2, ins), 0) &&
			alEq(alHead(ins1), alSym("bcond")) &&
			(alEqual(nth(1, ins1), "eq") || alEqual(nth(1, ins1), "ne")))
	}()) {
		return true
	} else {
		return xaBeA64PeepHasCmp0BrP(alTail(xs))
	}
}

// True when `xs` holds a self move, a dead move, or an adjacent frame store/reload pair (zero-alloc prescan).
func xaBeA64PeepHasMovStP(xs any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return nil
	} else if alTruthy(func() any {
		ins := alHead(xs)
		ins1 := alHead(alTail(xs))
		op := alHead(ins)
		if alEq(op, alSym("mov-rr")) {
			return alOr(alEqual(nth(1, ins), nth(2, ins)), func() any { return xaBeA64PeepDeadMovP(ins, ins1) })
		} else if (alEq(op, alSym("str-x")) || alEq(op, alSym("stur-x"))) {
			return (!(xaBeA64PeepStLdRep(ins, ins1) == nil))
		} else {
			return nil
		}
	}()) {
		return true
	} else {
		return xaBeA64PeepHasMovStP(alTail(xs))
	}
}

// Post-RA AArch64 peephole on a finished function IR list, run before LDP/STP pairing so new adjacencies pair:
// drops `mov xA, xA` and dead moves, forwards `str xR,[fp/sp,#o]; ldr xR2,[fp/sp,#o]` and fuses flag-dead
// `cmp xR, #0; b.eq/b.ne` into `cbz`/`cbnz`. Returns `ir` itself when nothing applies.
func xaBeA64PeepPost(ir any) any {
	brP := xaBeA64PeepHasCmp0BrP(ir)
	if ((!alTruthy(brP)) && (!alTruthy(xaBeA64PeepHasMovStP(ir)))) {
		return ir
	} else {
		flagM := func() any { if alTruthy(brP) { return nth(1, xaBeA64PeepLabelInfo(ir, map[any]any{}, map[any]any{}, map[any]any{})) }; return nil }()
		return xaBeA64PeepPostLoop(ir, flagM, nil)
	}
}

// True when any integer operand in `args` equals `29` (x29) or `30` (x30), conservatively guarding leaf frame elision.
// local
func xaBeA64PeepArgsHasFpLrP(args any) any {
	if (args == nil) {
		return nil
	} else if (alEqual(alHead(args), 29) || alEqual(alHead(args), 30)) {
		return true
	} else {
		return xaBeA64PeepArgsHasFpLrP(alTail(args))
	}
}

// True when `ins` reads or writes `x29`, `x30`, or `sp` (register `31` in SP-bearing operand positions), or is a call/indirect jump.
// local
func xaBeA64PeepLeafUnsafeP(ins any) any {
	op := alHead(ins)
	if alTruthy(func() any {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"), alSym("b"), alSym("bcond"), alSym("bcond-far"), alSym("ret"), alSym("brk"), alSym("nop"), alSym("dmb-ish"):
			return true
		default:
			return nil
		}
	}()) {
		return nil
	} else if alTruthy(func() any {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("bl"), alSym("blr"), alSym("svc"), alSym("br"):
			return true
		default:
			return nil
		}
	}()) {
		return true
	} else if alTruthy(xaBeA64ChkNegFpP(ins)) {
		return true
	} else if alTruthy(func() any {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("sub-i"), alSym("add-i"), alSym("sub-i12"), alSym("add-i12"):
			return (alEqual(nth(1, ins), 31) || alEqual(nth(2, ins), 31))
		case alSym("ldr-x"), alSym("ldur-x"), alSym("str-x"), alSym("stur-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("str-w"), alSym("stur-w"), alSym("ldr-h"), alSym("ldur-h"), alSym("str-h"), alSym("stur-h"), alSym("ldr-b"), alSym("ldur-b"), alSym("str-b"), alSym("stur-b"), alSym("ldr-d"), alSym("ldur-d"), alSym("str-d"), alSym("stur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("str-s"), alSym("stur-s"), alSym("ldr-q"), alSym("ldur-q"), alSym("str-q"), alSym("stur-q"):
			return alEqual(nth(2, ins), 31)
		case alSym("stp-off"), alSym("ldp-off"), alSym("stp-pre"), alSym("ldp-post"), alSym("stp-d-off"), alSym("ldp-d-off"), alSym("stp-q-off"), alSym("ldp-q-off"):
			return alEqual(nth(3, ins), 31)
		case alSym("mov-rr"):
			return (alEqual(nth(1, ins), 31) || alEqual(nth(2, ins), 31))
		default:
			return nil
		}
	}()) {
		return true
	} else {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("movz"), alSym("movn"), alSym("movk"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("adds-i12"), alSym("subs-i12"), alSym("cmp-i"), alSym("cmn-i"), alSym("cmp-i12"), alSym("cmn-i12"), alSym("ubfm"), alSym("sbfm"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("tst-bm"), alSym("tst-bm0"), alSym("ror-i32"), alSym("ror-i64"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("cmp-r-lsl"), alSym("cmp-r-lsr"), alSym("cmp-r-asr"), alSym("tst-r-lsl"), alSym("tst-r-lsr"), alSym("tst-r-asr"), alSym("tbz"), alSym("tbnz"), alSym("ldr-x"), alSym("ldur-x"), alSym("str-x"), alSym("stur-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("str-w"), alSym("stur-w"), alSym("ldr-h"), alSym("ldur-h"), alSym("str-h"), alSym("stur-h"), alSym("ldr-b"), alSym("ldur-b"), alSym("str-b"), alSym("stur-b"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"):
			r1 := nth(1, ins)
			r2 := func() any { if pairp(alTail(alTail(ins))) { return nth(2, ins) }; return nil }()
			r3 := func() any { if pairp(alTail(alTail(alTail(ins)))) { return nth(3, ins) }; return nil }()
			return alOr(
				((!(alTruthy(func() any {
						__xar_case_k_2 := op
						switch __xar_case_k_2 {
						case alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"):
							return true
						default:
							return nil
						}
					}()))) &&
					(alEqual(r1, 29) || alEqual(r1, 30))),
				func() any {
					return alOr(
						((!(alTruthy(func() any {
								__xar_case_k_2 := op
								switch __xar_case_k_2 {
								case alSym("movz"), alSym("movn"), alSym("movk"), alSym("tbz"), alSym("tbnz"), alSym("cmp-i"), alSym("cmn-i"), alSym("cmp-i12"), alSym("cmn-i12"):
									return true
								default:
									return nil
								}
							}()))) &&
							(alEqual(r2, 29) || alEqual(r2, 30))),
						func() any {
							return alAnd(
								func() any {
									__xar_case_k_2 := op
									switch __xar_case_k_2 {
									case alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"):
										return true
									default:
										return nil
									}
								}(),
								func() any {
									return (alEqual(r3, 29) || alEqual(r3, 30))
								},
							)
						},
					)
				},
			)
		case alSym("fmov-di"), alSym("v-movi0"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fsqrt-d"), alSym("fmadd-d"), alSym("fmsub-d"), alSym("fcmp-d"), alSym("fcsel-d"), alSym("fmov-dd"), alSym("fadd-s"), alSym("fsub-s"), alSym("fmul-s"), alSym("fdiv-s"), alSym("fsqrt-s"), alSym("fmadd-s"), alSym("fmsub-s"), alSym("fcmp-s"), alSym("fmov-ss"), alSym("fcvt-ds"), alSym("fcvt-sd"), alSym("fcvt-sh"), alSym("fcvt-hs"):
			return nil
		case alSym("ldr-d"), alSym("ldur-d"), alSym("str-d"), alSym("stur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("str-s"), alSym("stur-s"), alSym("ldr-q"), alSym("ldur-q"), alSym("str-q"), alSym("stur-q"):
			return (alEqual(nth(2, ins), 29) || alEqual(nth(2, ins), 30))
		case alSym("fmov-dx"), alSym("fmov-sx"), alSym("scvtf-dx"):
			return (alEqual(nth(2, ins), 29) || alEqual(nth(2, ins), 30))
		case alSym("fmov-xd"), alSym("fmov-xs"), alSym("fcvtzs-xd"):
			return (alEqual(nth(1, ins), 29) || alEqual(nth(1, ins), 30))
		default:
			return xaBeA64PeepArgsHasFpLrP(alTail(ins))
		}
	}
}

// Scan `xs` for pure zero-call leaf frame elision: exactly one `stp x29,x30; mov x29,sp` prologue (with optional
// empty 16B `sub sp,#16; stur xzr,[x29,#-8]`), matching `ldp x29,x30` epilogue(s), and zero calls or fp/lr/sp uses.
// local
func xaBeA64PureLeafScan(xs any, proCnt any) any {
	if (xs == nil) {
		return (proCnt == 1)
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		if (alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2}) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{alSym("mov-rr"), 29, 31})) {
			if (proCnt == 0) {
				r2 := alTail(r1)
				if (pairp(r2) &&
					alEqual(alHead(r2), []any{alSym("sub-i"), 31, 31, 16}) &&
					pairp(alTail(r2)) &&
					alEqual(alHead(alTail(r2)), []any{alSym("stur-x"), 31, 29, -8})) {
					return xaBeA64PureLeafScan(alTail(alTail(r2)), 1)
				} else {
					return xaBeA64PureLeafScan(r2, 1)
				}
			} else {
				return nil
			}
		} else if (alEqual(ins, []any{alSym("mov-rr"), 31, 29}) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{alSym("ldp-post"), 29, 30, 31, 2})) {
			if (proCnt == 1) {
				return xaBeA64PureLeafScan(alTail(r1), proCnt)
			} else {
				return nil
			}
		} else if alEqual(ins, []any{alSym("ldp-post"), 29, 30, 31, 2}) {
			if (proCnt == 1) {
				return xaBeA64PureLeafScan(r1, proCnt)
			} else {
				return nil
			}
		} else if alTruthy(xaBeA64PeepLeafUnsafeP(ins)) {
			return nil
		} else {
			return xaBeA64PureLeafScan(r1, proCnt)
		}
	}
}

// Strip the validated pure zero-call leaf frame (`stp-pre`/`mov-rr 29 31`/optional empty 16B slot and `ldp-post`).
// local
func xaBeA64PureLeafStrip(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		if (alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2}) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{alSym("mov-rr"), 29, 31})) {
			r2 := alTail(r1)
			if (pairp(r2) &&
				alEqual(alHead(r2), []any{alSym("sub-i"), 31, 31, 16}) &&
				pairp(alTail(r2)) &&
				alEqual(alHead(alTail(r2)), []any{alSym("stur-x"), 31, 29, -8})) {
				return xaBeA64PureLeafStrip(alTail(alTail(r2)), acc)
			} else {
				return xaBeA64PureLeafStrip(r2, acc)
			}
		} else if (alEqual(ins, []any{alSym("mov-rr"), 31, 29}) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{alSym("ldp-post"), 29, 30, 31, 2})) {
			return xaBeA64PureLeafStrip(alTail(r1), acc)
		} else if alEqual(ins, []any{alSym("ldp-post"), 29, 30, 31, 2}) {
			return xaBeA64PureLeafStrip(r1, acc)
		} else {
			return xaBeA64PureLeafStrip(r1, alCons(ins, acc))
		}
	}
}

// Fold `(add-i d s 1)` / `(neg-r d s)` / `(mvn-r d s)` + `(csel dst a b cc)` into one `csinc`/`csneg`/`csinv`
// (caller verifies `d == dst` or `d` is dead after `csel`). Returns the fused instruction or nil.
func xaBeA64PeepFoldCselOp(ins any, ins1 any) any {
	op := alHead(ins)
	if (!(alEq(alHead(ins1), alSym("csel")) && (xaBeA64CcCode(nth(4, ins1)) < 14))) {
		return nil
	} else {
		cop := func() any {
			if (alEq(op, alSym("add-i")) && alEqual(nth(3, ins), 1)) {
				return alSym("csinc")
			} else if alEq(op, alSym("neg-r")) {
				return alSym("csneg")
			} else if alEq(op, alSym("mvn-r")) {
				return alSym("csinv")
			} else {
				return nil
			}
		}()
		if ((cop == nil) || (!(nth(2, ins) < 31))) {
			return nil
		} else {
			d := nth(1, ins)
			s := nth(2, ins)
			dst := nth(1, ins1)
			a := nth(2, ins1)
			b := nth(3, ins1)
			cc := nth(4, ins1)
			if (alEqual(a, d) && (!(alEqual(b, d))) && (b < 31)) {
				return []any{cop, dst, b, s, xaBeA64InvertCc(cc)}
			} else if (alEqual(b, d) && (!(alEqual(a, d))) && (a < 31)) {
				return []any{cop, dst, a, s, cc}
			} else {
				return nil
			}
		}
	}
}

// Elide unused `x29`/`x30` prologue/epilogue in pure zero-call `no-tc`+`noguard`+non-counted+non-fp-get leaves;
// returns `ir` unchanged whenever any call, trap, or `x29`/`x30`/`sp` use exists (preserving all user backtraces).
func xaBeA64ElidePureLeafFrame(ir any, noTcP any, noguardP any, countedP any, hasFp any) any {
	if (alTruthy(noTcP) &&
		alTruthy(noguardP) &&
		(!alTruthy(countedP)) &&
		(!alTruthy(hasFp)) &&
		(!alTruthy(xaBeA64Tier2InP(ir))) &&
		alTruthy(xaBeA64PureLeafScan(ir, 0))) {
		return xaBeA64PureLeafStrip(ir, nil)
	} else {
		return ir
	}
}

// AIR-L fixture for the NHR analysis: a leaf, a self-recursive fn, a caller of the leaf, an `hp` reader and its caller.
func xaBeA64NhrStSrc() any {
	return "(air-module nhr_st (attrs privileged)\n    (func leaf ((a i64)) -> (i64) (attrs (effects) (caps))\n      (block entry ((a i64)) (= (r i64) (l.add a (i 1))) (ret r)))\n    (func rec ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym rec) a)) (ret r)))\n    (func mid ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym leaf) a)) (ret r)))\n    (func hpr ((a i64)) -> (i64) (attrs (effects hp) (caps) noguard)\n      (block entry ((a i64)) (= (h i64) (l.hp.get)) (ret h)))\n    (func up ((a i64)) -> (i64) (attrs (effects trap hp) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym hpr) a)) (ret r))))"
}

// NHR analysis checks: transitive membership, pruning through an `hp` reader, and the local self-recursion check.
func xaBeA64NhrSelftest() any {
	pr := xaAirParseStr(xaBeA64NhrStSrc())
	funcs := func() any { if alTruthy(alHead(pr)) { return xaAirModFuncs(alTail(pr)) }; return nil }()
	m := xaBeA64ComputeNhrFns(funcs)
	byName := xaBeA64NhrStFind(funcs, "rec")
	midFn := xaBeA64NhrStFind(funcs, "mid")
	return alAnd(
		(!(m == nil)),
		func() any {
			return alAnd(
				alHas(m, "leaf"),
				func() any {
					return alAnd(
						alHas(m, "rec"),
						func() any {
							return alAnd(
								alHas(m, "mid"),
								func() any {
									return alAnd(
										(!(alHas(m, "hpr"))),
										func() any {
											return alAnd(
												(!(alHas(m, "up"))),
												func() any {
													return alAnd(
														xaBeA64FnLocalNhrP(byName),
														func() any {
															return alAnd(
																(!alTruthy(xaBeA64FnLocalNhrP(midFn))),
																func() any {
																	return alAnd(
																		xaBeA64RtNhrP("rt_b_len"),
																		func() any {
																			return ((!alTruthy(xaBeA64RtNhrP("rt_arena_enter"))) &&
																				(!alTruthy(xaBeA64RtNhrP("rt_w1d_in_nursery"))) &&
																				(!alTruthy(xaBeA64RtNhrP("rt_alloc"))))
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

// Find the AIR function named `nm` in `funcs` (nil when absent).
func xaBeA64NhrStFind(funcs any, nm any) any {
	if (funcs == nil) {
		return nil
	} else if alEqual(alStr(xaAirFnName(alHead(funcs))), nm) {
		return alHead(funcs)
	} else {
		return xaBeA64NhrStFind(alTail(funcs), nm)
	}
}

// f64 constant checks: VFP imm8 encodability (incl. the 2^-3..31 range edges) and the exact `fmov-di` encoding.
func xaBeA64FconstSelftest() any {
	return ((xaBeA64FmovImm8(xaBeA64F64ToBits(f64(1))) == 112) &&
		(xaBeA64FmovImm8(xaBeA64F64ToBits(f64(3))) == 8) &&
		(xaBeA64FmovImm8(xaBeA64F64ToBits(f64(-2.5))) == 132) &&
		(xaBeA64FmovImm8(xaBeA64F64ToBits(f64(0.125))) == 64) &&
		(xaBeA64FmovImm8(xaBeA64F64ToBits(f64(31))) == 63) &&
		(xaBeA64FmovImm8(xaBeA64F64ToBits(f64(32))) == -1) &&
		(xaBeA64FmovImm8(xaBeA64F64ToBits(f64(0.0625))) == -1) &&
		(xaBeA64FmovImm8(0) == -1) &&
		(xaBeA64FmovImm8(xaBeA64F64ToBits(f64(0.1))) == -1) &&
		(xaBeA64FmovImm8(xaBeA64F64ToBits(f64("inf"))) == -1) &&
		(xaBeA64FmovImm8(xaBeA64U64ToI64(alBigInt("9223372036854775808"))) == -1) &&
		alEqual(xaBeA64InstWord([]any{alSym("fmov-di"), 1, 112}, 0, nil), 510529537) &&
		alEqual(xaBeA64InstWord([]any{alSym("fmov-di"), 31, 132}, 0, nil), 510693407))
}

// Post-RA peephole checks: self/dead moves, frame reload forwarding (and non-frame refusal), cbz/cbnz fusion only with
// dead flags on both paths, and `cset` sinking that stops at labels and `r` writers.
func xaBeA64PostPeepSelftest() any {
	return (alEqual(xaBeA64PeepPost([]any{[]any{alSym("mov-rr"), 3, 3}, []any{alSym("ret")}}), []any{[]any{alSym("ret")}}) &&
		alEqual(xaBeA64PeepPost([]any{[]any{alSym("mov-rr"), 4, 5}, []any{alSym("movz"), 4, 1, 0}, []any{alSym("ret")}}), []any{[]any{alSym("movz"), 4, 1, 0}, []any{alSym("ret")}}) &&
		alEqual(xaBeA64PeepPost([]any{[]any{alSym("mov-rr"), 4, 5}, []any{alSym("add-i"), 4, 4, 1}, []any{alSym("ret")}}), []any{[]any{alSym("mov-rr"), 4, 5}, []any{alSym("add-i"), 4, 4, 1}, []any{alSym("ret")}}) &&
		alEqual(xaBeA64PeepPost(
			[]any{
				[]any{alSym("stur-x"), 5, 29, -24},
				[]any{alSym("ldur-x"), 5, 29, -24},
				[]any{alSym("ret")},
			},
		), []any{[]any{alSym("stur-x"), 5, 29, -24}, []any{alSym("ret")}}) &&
		alEqual(xaBeA64PeepPost([]any{[]any{alSym("str-x"), 5, 31, 16}, []any{alSym("ldr-x"), 6, 31, 16}, []any{alSym("ret")}}), []any{[]any{alSym("str-x"), 5, 31, 16}, []any{alSym("mov-rr"), 6, 5}, []any{alSym("ret")}}) &&
		alEqual(xaBeA64PeepPost([]any{[]any{alSym("stur-x"), 5, 0, 8}, []any{alSym("ldur-x"), 6, 0, 8}, []any{alSym("ret")}}), []any{[]any{alSym("stur-x"), 5, 0, 8}, []any{alSym("ldur-x"), 6, 0, 8}, []any{alSym("ret")}}) &&
		alEqual(xaBeA64PeepPost(
			[]any{
				[]any{alSym("stur-x"), 5, 29, -8},
				[]any{alSym("ldur-x"), 6, 29, -16},
				[]any{alSym("ret")},
			},
		), []any{
			[]any{alSym("stur-x"), 5, 29, -8},
			[]any{alSym("ldur-x"), 6, 29, -16},
			[]any{alSym("ret")},
		}) &&
		alEqual(xaBeA64PeepPost(
			[]any{
				[]any{alSym("cmp-i"), 3, 0},
				[]any{alSym("bcond"), "eq", 7},
				[]any{alSym("movz"), 0, 1, 0},
				[]any{alSym("ret")},
				[]any{alSym("lbl"), 7},
				[]any{alSym("movz"), 0, 2, 0},
				[]any{alSym("ret")},
			},
		), []any{
			[]any{alSym("cbz"), 3, 7},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 7},
			[]any{alSym("movz"), 0, 2, 0},
			[]any{alSym("ret")},
		}) &&
		alEqual(xaBeA64PeepPost(
			[]any{
				[]any{alSym("cmp-i"), 3, 0},
				[]any{alSym("bcond"), "ne", 7},
				[]any{alSym("ret")},
				[]any{alSym("lbl"), 7},
				[]any{alSym("movz"), 0, 2, 0},
				[]any{alSym("ret")},
			},
		), []any{
			[]any{alSym("cbnz"), 3, 7},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 7},
			[]any{alSym("movz"), 0, 2, 0},
			[]any{alSym("ret")},
		}) &&
		alEqual(xaBeA64PeepPost(
			[]any{
				[]any{alSym("cmp-i"), 3, 0},
				[]any{alSym("bcond"), "eq", 7},
				[]any{alSym("ret")},
				[]any{alSym("lbl"), 7},
				[]any{alSym("cset"), 0, "eq"},
				[]any{alSym("ret")},
			},
		), []any{
			[]any{alSym("cmp-i"), 3, 0},
			[]any{alSym("bcond"), "eq", 7},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 7},
			[]any{alSym("cset"), 0, "eq"},
			[]any{alSym("ret")},
		}) &&
		alEqual(xaBeA64PeepPost(
			[]any{
				[]any{alSym("cmp-i"), 3, 0},
				[]any{alSym("bcond"), "ne", 7},
				[]any{alSym("cset"), 0, "eq"},
				[]any{alSym("ret")},
				[]any{alSym("lbl"), 7},
				[]any{alSym("ret")},
			},
		), []any{
			[]any{alSym("cmp-i"), 3, 0},
			[]any{alSym("bcond"), "ne", 7},
			[]any{alSym("cset"), 0, "eq"},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 7},
			[]any{alSym("ret")},
		}) &&
		alEqual(xaBeA64PeepPost(
			[]any{
				[]any{alSym("cmp-i"), 3, 0},
				[]any{alSym("bcond"), "lt", 7},
				[]any{alSym("ret")},
				[]any{alSym("lbl"), 7},
				[]any{alSym("ret")},
			},
		), []any{
			[]any{alSym("cmp-i"), 3, 0},
			[]any{alSym("bcond"), "lt", 7},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 7},
			[]any{alSym("ret")},
		}) &&
		alEqual(xaBeA64PeepPre(
			[]any{
				[]any{alSym("fcmp-d"), 0, 1},
				[]any{alSym("cset"), 0, "mi"},
				[]any{alSym("adr-ldr-x"), 1, "rt_val_t"},
				[]any{alSym("movz"), 2, 7, 0},
				[]any{alSym("cmp-i"), 0, 0},
				[]any{alSym("csel"), 0, 1, 2, "ne"},
			},
		), []any{
			[]any{alSym("fcmp-d"), 0, 1},
			[]any{alSym("adr-ldr-x"), 1, "rt_val_t"},
			[]any{alSym("movz"), 2, 7, 0},
			[]any{alSym("cset"), 0, "mi"},
			[]any{alSym("cmp-i"), 0, 0},
			[]any{alSym("csel"), 0, 1, 2, "ne"},
		}) &&
		alEqual(xaBeA64PeepPre(
			[]any{
				[]any{alSym("cset"), 0, "mi"},
				[]any{alSym("lbl"), 9},
				[]any{alSym("movz"), 2, 7, 0},
				[]any{alSym("cmp-i"), 0, 0},
			},
		), []any{
			[]any{alSym("cset"), 0, "mi"},
			[]any{alSym("lbl"), 9},
			[]any{alSym("movz"), 2, 7, 0},
			[]any{alSym("cmp-i"), 0, 0},
		}) &&
		alEqual(xaBeA64PeepPre([]any{[]any{alSym("cset"), 0, "mi"}, []any{alSym("movz"), 0, 7, 0}, []any{alSym("cmp-i"), 0, 0}}), []any{[]any{alSym("cset"), 0, "mi"}, []any{alSym("movz"), 0, 7, 0}, []any{alSym("cmp-i"), 0, 0}}) &&
		alEqual(xaBeA64PeepPre(
			[]any{
				[]any{alSym("cset"), 0, "eq"},
				[]any{alSym("add-i"), 2, 1, 1},
				[]any{alSym("cmp-i"), 0, 0},
				[]any{alSym("csel"), 0, 2, 1, "ne"},
			},
		), []any{
			[]any{alSym("add-i"), 2, 1, 1},
			[]any{alSym("cset"), 0, "eq"},
			[]any{alSym("cmp-i"), 0, 0},
			[]any{alSym("csel"), 0, 2, 1, "ne"},
		}) &&
		alEqual(xaBeA64PeepPre(
			[]any{
				[]any{alSym("cset"), 0, "eq"},
				[]any{alSym("neg-r"), 2, 1},
				[]any{alSym("cmp-i"), 0, 0},
				[]any{alSym("csel"), 0, 2, 1, "ne"},
			},
		), []any{
			[]any{alSym("neg-r"), 2, 1},
			[]any{alSym("cset"), 0, "eq"},
			[]any{alSym("cmp-i"), 0, 0},
			[]any{alSym("csel"), 0, 2, 1, "ne"},
		}) &&
		alEqual(xaBeA64ElidePureLeafFrame(
			[]any{
				[]any{alSym("lbl"), "f"},
				[]any{alSym("stp-pre"), 29, 30, 31, -2},
				[]any{alSym("mov-rr"), 29, 31},
				[]any{alSym("sub-i"), 31, 31, 16},
				[]any{alSym("stur-x"), 31, 29, -8},
				[]any{alSym("add-i"), 0, 0, 1},
				[]any{alSym("mov-rr"), 31, 29},
				[]any{alSym("ldp-post"), 29, 30, 31, 2},
				[]any{alSym("ret")},
			},
			true,
			true,
			nil,
			nil,
		), []any{[]any{alSym("lbl"), "f"}, []any{alSym("add-i"), 0, 0, 1}, []any{alSym("ret")}}) &&
		alEqual(xaBeA64ElidePureLeafFrame(
			[]any{
				[]any{alSym("lbl"), "f"},
				[]any{alSym("stp-pre"), 29, 30, 31, -2},
				[]any{alSym("mov-rr"), 29, 31},
				[]any{alSym("bl"), "g"},
				[]any{alSym("ldp-post"), 29, 30, 31, 2},
				[]any{alSym("ret")},
			},
			true,
			true,
			nil,
			nil,
		), []any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("stp-pre"), 29, 30, 31, -2},
			[]any{alSym("mov-rr"), 29, 31},
			[]any{alSym("bl"), "g"},
			[]any{alSym("ldp-post"), 29, 30, 31, 2},
			[]any{alSym("ret")},
		}) &&
		alEqual(xaBeA64ElidePureLeafFrame(
			[]any{
				[]any{alSym("lbl"), "f"},
				[]any{alSym("stp-pre"), 29, 30, 31, -2},
				[]any{alSym("mov-rr"), 29, 31},
				[]any{alSym("add-i"), 0, 0, 1},
				[]any{alSym("ldp-post"), 29, 30, 31, 2},
				[]any{alSym("ret")},
			},
			nil,
			true,
			nil,
			nil,
		), []any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("stp-pre"), 29, 30, 31, -2},
			[]any{alSym("mov-rr"), 29, 31},
			[]any{alSym("add-i"), 0, 0, 1},
			[]any{alSym("ldp-post"), 29, 30, 31, 2},
			[]any{alSym("ret")},
		}) &&
		alEqual(xaBeA64PeepPairLdst(
			[]any{
				[]any{alSym("ldur-x"), 1, 29, -16},
				[]any{alSym("ldur-x"), 2, 29, -8},
				[]any{alSym("ret")},
			},
			nil,
		), []any{[]any{alSym("ldp-off"), 1, 2, 29, -2}, []any{alSym("ret")}}) &&
		alEqual(xaBeA64PeepPairLdst(
			[]any{[]any{alSym("str-d"), 0, 31, 16}, []any{alSym("str-d"), 1, 31, 24}, []any{alSym("ret")}},
			nil,
		), []any{[]any{alSym("stp-d-off"), 0, 1, 31, 2}, []any{alSym("ret")}}) &&
		alEqual(xaBeA64PeepPairLdst(
			[]any{[]any{alSym("ldr-x"), 0, 0, 0}, []any{alSym("ldr-x"), 1, 0, 8}, []any{alSym("ret")}},
			nil,
		), []any{[]any{alSym("ldr-x"), 0, 0, 0}, []any{alSym("ldr-x"), 1, 0, 8}, []any{alSym("ret")}}) &&
		alEqual(xaBeA64PeepPairLdst(
			[]any{[]any{alSym("ldr-x"), 1, 0, 0}, []any{alSym("ldr-x"), 1, 0, 8}, []any{alSym("ret")}},
			nil,
		), []any{[]any{alSym("ldr-x"), 1, 0, 0}, []any{alSym("ldr-x"), 1, 0, 8}, []any{alSym("ret")}}) &&
		alEqual(xaBeA64PeepPairLdst(
			[]any{[]any{alSym("ldr-x"), 1, 0, 512}, []any{alSym("ldr-x"), 2, 0, 520}, []any{alSym("ret")}},
			nil,
		), []any{[]any{alSym("ldr-x"), 1, 0, 512}, []any{alSym("ldr-x"), 2, 0, 520}, []any{alSym("ret")}}))
}

// Combined P9 AArch64 peephole/NHR/f64-constant selftest returning t, or raising with the failing group's name.
func xaBeA64P9PeepSelftest() any {
	if (!alTruthy(xaBeA64FconstSelftest())) {
		panic("a64 P9 f64 constant selftest failed")
	} else if (!alTruthy(xaBeA64PostPeepSelftest())) {
		panic("a64 P9 post-RA peephole selftest failed")
	} else if (!alTruthy(xaBeA64NhrSelftest())) {
		panic("a64 P9 NHR selftest failed")
	} else {
		return true
	}
}

// local
func xaBeA64HcImmWeight(op any, idx any, c any) int64 {
	if ((!numberp(c)) || f64p(c)) {
		return 0
	} else if ((alEqual(op, "l.mul") || alEqual(op, "l.umulh") || alEqual(op, "l.mulh")) && (idx == 1)) {
		if ((c < 0) || (c > 65535)) {
			return 8
		} else if (c > 1) {
			return 3
		} else {
			return 0
		}
	} else if ((alEqual(op, "l.udiv") || alEqual(op, "l.sdiv")) && (idx == 0)) {
		if ((c < 0) || (c > 65535)) {
			return 6
		} else {
			return 0
		}
	} else if (alEqual(op, "l.add") ||
		alEqual(op, "l.sub") ||
		alEqual(op, "l.lt") ||
		alEqual(op, "l.le") ||
		alEqual(op, "l.gt") ||
		alEqual(op, "l.ge") ||
		alEqual(op, "l.eq") ||
		alEqual(op, "l.ne")) {
		if ((c >= 0) && (c <= 4095)) {
			return 0
		} else if ((c < 0) || (c > 65535)) {
			return 6
		} else {
			return 2
		}
	} else {
		return 0
	}
}

// local
func xaBeA64HcAddCnt(c any, w int64, cntM any, ks any) any {
	if (w <= 0) {
		return alCons(cntM, ks)
	} else {
		prev := func() any { if alHas(cntM, c) { return alGet(cntM, c) }; return 0 }()
		nks := func() any { if (prev == 0) { return alCons(c, ks) }; return ks }()
		return alCons(alPut(cntM, c, alWrap((prev + w))), nks)
	}
}

// local
func xaBeA64HcCountInsts(insts []any, i int64, n int64, valtbl any, cntM any, ks any) any {
	if (i >= n) {
		return alCons(cntM, ks)
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		dsts := xaAirInstDsts(ins)
		i64Ok := (pairp(dsts) &&
			(alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") ||
				(alEqual(alStr(xaAirVDstType(alHead(dsts))), "b1") &&
					pairp(args) &&
					pairp(alTail(args)) &&
					alEqual(alStr(xaAirVOpType(nth(0, args), valtbl)), "i64") &&
					alEqual(alStr(xaAirVOpType(nth(1, args), valtbl)), "i64"))))
		if ((!alTruthy(i64Ok)) ||
			(!pairp(args)) ||
			(!pairp(alTail(args))) ||
			(alEqual(op, "l.add") && alEqual(nth(1, args), []any{alSym("imm-i"), 0}))) {
			return xaBeA64HcCountInsts(insts, alWrap((i + 1)), n, valtbl, cntM, ks)
		} else {
			a0 := nth(0, args)
			a1 := nth(1, args)
			r0 := func() any { if alEq(xaAirVOpTag(a0), alSym("imm-i")) { return xaBeA64HcAddCnt(xaAirVOpArg1(a0), xaBeA64HcImmWeight(op, 0, xaAirVOpArg1(a0)), cntM, ks) }; return alCons(cntM, ks) }()
			r1 := func() any {
				if alEq(xaAirVOpTag(a1), alSym("imm-i")) {
					return xaBeA64HcAddCnt(
						xaAirVOpArg1(a1),
						xaBeA64HcImmWeight(op, 1, xaAirVOpArg1(a1)),
						alHead(r0),
						alTail(r0),
					)
				} else {
					return r0
				}
			}()
			return xaBeA64HcCountInsts(insts, alWrap((i + 1)), n, valtbl, alHead(r1), alTail(r1))
		}
	}
}

// local
func xaBeA64HcCountBlks(bids any, bm any, valtbl any, cntM any, ks any) any {
	if (bids == nil) {
		return alCons(cntM, ks)
	} else {
		iv := alGet(bm, alHead(bids))
		r := xaBeA64HcCountInsts(iv, 0, alLen(iv), valtbl, cntM, ks)
		return xaBeA64HcCountBlks(alTail(bids), bm, valtbl, alHead(r), alTail(r))
	}
}

// local
func xaBeA64HcPickBest(ks any, cntM any, taken any, bestK any, bestW int64) any {
	if (ks == nil) {
		return bestK
	} else {
		k := alHead(ks)
		w := alGet(cntM, k)
		if ((!(alHas(taken, k))) && (w > bestW)) {
			return xaBeA64HcPickBest(alTail(ks), cntM, taken, k, w)
		} else {
			return xaBeA64HcPickBest(alTail(ks), cntM, taken, bestK, bestW)
		}
	}
}

// local
func xaBeA64HcPickN(ks any, cntM any, valtbl any, rem int64, id int64, km any, insAcc any) any {
	if (rem <= 0) {
		return []any{km, reverse(insAcc), id}
	} else {
		bk := xaBeA64HcPickBest(ks, cntM, km, nil, 3)
		if (bk == nil) {
			return []any{km, reverse(insAcc), id}
		} else {
			fr := xaAirOptFreshVar("_a64k_", id, valtbl)
			vn := alHead(fr)
			mi := xaAirMkInst(
				[]any{[]any{vn, "i64"}},
				"l.add",
				[]any{[]any{alSym("imm-i"), bk}, []any{alSym("imm-i"), 0}},
				nil,
				nil,
				nil,
			)
			return xaBeA64HcPickN(
				ks,
				cntM,
				valtbl,
				alWrap((rem - 1)),
				alTail(fr),
				alPut(km, bk, vn),
				alCons(mi, insAcc),
			)
		}
	}
}

// local
func xaBeA64HcRwInsts(insts []any, i int64, n int64, valtbl any, km any, acc any, chg any) any {
	if (i >= n) {
		if alTruthy(chg) {
			return xaAirListToVec(reverse(acc))
		} else {
			return nil
		}
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		dsts := xaAirInstDsts(ins)
		i64Ok := (pairp(dsts) &&
			(alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") ||
				(alEqual(alStr(xaAirVDstType(alHead(dsts))), "b1") &&
					pairp(args) &&
					pairp(alTail(args)) &&
					alEqual(alStr(xaAirVOpType(nth(0, args), valtbl)), "i64") &&
					alEqual(alStr(xaAirVOpType(nth(1, args), valtbl)), "i64"))))
		if ((!alTruthy(i64Ok)) ||
			(!pairp(args)) ||
			(!pairp(alTail(args))) ||
			(alEqual(op, "l.add") && alEqual(nth(1, args), []any{alSym("imm-i"), 0}))) {
			return xaBeA64HcRwInsts(insts, alWrap((i + 1)), n, valtbl, km, alCons(ins, acc), chg)
		} else {
			a0 := nth(0, args)
			a1 := nth(1, args)
			h0 := (alEq(xaAirVOpTag(a0), alSym("imm-i")) &&
				(xaBeA64HcImmWeight(op, 0, xaAirVOpArg1(a0)) > 0) &&
				alHas(km, xaAirVOpArg1(a0)))
			h1 := (alEq(xaAirVOpTag(a1), alSym("imm-i")) &&
				(xaBeA64HcImmWeight(op, 1, xaAirVOpArg1(a1)) > 0) &&
				alHas(km, xaAirVOpArg1(a1)))
			if (alTruthy(h0) || alTruthy(h1)) {
				na0 := func() any { if alTruthy(h0) { return []any{alSym("var"), alGet(km, xaAirVOpArg1(a0))} }; return a0 }()
				na1 := func() any { if alTruthy(h1) { return []any{alSym("var"), alGet(km, xaAirVOpArg1(a1))} }; return a1 }()
				nins := xaAirMkInst(
					dsts,
					xaAirInstOp(ins),
					alCons(na0, alCons(na1, alTail(alTail(args)))),
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				)
				return xaBeA64HcRwInsts(insts, alWrap((i + 1)), n, valtbl, km, alCons(nins, acc), true)
			} else {
				return xaBeA64HcRwInsts(insts, alWrap((i + 1)), n, valtbl, km, alCons(ins, acc), chg)
			}
		}
	}
}

// local
func xaBeA64HcRwBlks(bids any, bm any, valtbl any, km any) any {
	if (bids == nil) {
		return bm
	} else {
		b := alHead(bids)
		iv := alGet(bm, b)
		nv := xaBeA64HcRwInsts(iv, 0, alLen(iv), valtbl, km, nil, nil)
		return xaBeA64HcRwBlks(
			alTail(bids),
			func() any { if (nv == nil) { return bm }; return alPut(bm, b, nv) }(),
			valtbl,
			km,
		)
	}
}

// local
func xaBeA64HcLoops(hdrs any, hm any, predsM any, rn any, rpo any, blocks any, blkidx any, valtbl any, bm any, entryIns any, id int64, chg any) any {
	if (hdrs == nil) {
		return []any{bm, entryIns, id, chg}
	} else {
		h := alHead(hdrs)
		li := xaAirOptLicmLoopInfo(h, hm, predsM, rn, rpo, bm, blocks, blkidx, valtbl)
		bids := nth(1, li)
		pre := nth(2, li)
		if ((pre == nil) || (!(alTruthy(xaAirOptLhLoopSafeP(bids, bm))))) {
			return xaBeA64HcLoops(alTail(hdrs), hm, predsM, rn, rpo, blocks, blkidx, valtbl, bm, entryIns, id, chg)
		} else {
			cr := xaBeA64HcCountBlks(bids, bm, valtbl, map[any]any{}, nil)
			pr := xaBeA64HcPickN(alTail(cr), alHead(cr), valtbl, 6, id, map[any]any{}, nil)
			km := nth(0, pr)
			pins := nth(1, pr)
			if (pins == nil) {
				return xaBeA64HcLoops(
					alTail(hdrs),
					hm,
					predsM,
					rn,
					rpo,
					blocks,
					blkidx,
					valtbl,
					bm,
					entryIns,
					nth(2, pr),
					chg,
				)
			} else {
				bm1 := xaBeA64HcRwBlks(bids, bm, valtbl, km)
				if alEq(pre, alSym("entry")) {
					return xaBeA64HcLoops(
						alTail(hdrs),
						hm,
						predsM,
						rn,
						rpo,
						blocks,
						blkidx,
						valtbl,
						bm1,
						xaAppendFast(entryIns, pins),
						nth(2, pr),
						true,
					)
				} else {
					pv := alGet(bm1, pre)
					npv := xaAirOptLicmVecAppend(pv, 0, alLen(pv), pins, nil)
					return xaBeA64HcLoops(
						alTail(hdrs),
						hm,
						predsM,
						rn,
						rpo,
						blocks,
						blkidx,
						valtbl,
						alPut(bm1, pre, npv),
						entryIns,
						nth(2, pr),
						true,
					)
				}
			}
		}
	}
}

// Hoist up to 6 multi-instruction / >12-bit immediates out of call-free natural loops on AArch64.
func xaBeA64HoistLoopConsts(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	blkidx := xaAirFnBlkidx(fn)
	if ((nb <= 1) ||
		(blkidx == nil) ||
		alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "isr")) ||
		(!(alTruthy(xaAirOptLicmHasRetreatP(blocks, 0, nb, blkidx)))) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb)) ||
		alTruthy(xaAirOptRpoHasHcaseP(xaAirOptLicmIota(0, nb, nil), blocks))) {
		return fn
	} else {
		valtbl := xaAirFnValtbl(fn)
		pri := xaAirOptBlksPri(blocks, blkidx)
		predsM := nth(0, pri)
		rpo := nth(1, pri)
		idom := nth(2, pri)
		hm := xaAirOptLicmBackedges(rpo, blocks, blkidx, idom, map[any]any{})
		if (alLen(hm) == 0) {
			return fn
		} else {
			rn := xaAirOptBuildRpoNum(rpo, 0, map[any]any{})
			bm0 := xaAirOptLicmBmInit(blocks, 0, nb, map[any]any{})
			hdrs := xaAirOptLicmHeaders(rpo, hm, nil)
			res := xaBeA64HcLoops(hdrs, hm, predsM, rn, rpo, blocks, blkidx, valtbl, bm0, nil, 0, nil)
			if (!(alTruthy(nth(3, res)))) {
				return fn
			} else {
				blks := xaAirOptLicmBlksFromBm(blocks, 0, nb, nth(0, res), nil)
				blks2 := func() any { if (nth(1, res) == nil) { return blks }; return xaAirOptLicmEntryPre(blks, nth(1, res), blkidx, valtbl) }()
				return xaAirOptRebuildFn(fn, xaAirListToVec(blks2))
			}
		}
	}
}

