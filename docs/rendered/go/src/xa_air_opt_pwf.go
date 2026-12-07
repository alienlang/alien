// [Alien pure view (go) | 133 fns, 0 structs | 0 effectful]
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}

// Container kind of an inline FBIP slow-path routine (the cold callee of a fused update site), else nil.
func xaAirPwfRtKind(rtn any) any {
	if (!stringp(rtn)) {
		return nil
	} else if alEqual(rtn, "rt_fbip_i64_vec_set") {
		return alSym("i64")
	} else if alEqual(rtn, "rt_fbip_f64_vec_set") {
		return alSym("f64")
	} else if alEqual(rtn, "rt_fbip_i32_vec_set") {
		return alSym("i32")
	} else if alEqual(rtn, "rt_fbip_f32_vec_set") {
		return alSym("f32")
	} else if alEqual(rtn, "rt_fbip_u8_vec_set") {
		return alSym("u8")
	} else if alTruthy(stringEqAt(rtn, 0, "rt_fbip_strbuf_push_")) {
		return alSym("strbuf")
	} else {
		return nil
	}
}

// Header subtag (`header & 248`) of a container kind.
func xaAirPwfSubtag(k any) any {
	if alEq(k, alSym("f64")) {
		return 56
	} else if alEq(k, alSym("f32")) {
		return 88
	} else if alEq(k, alSym("i64")) {
		return 136
	} else if alEq(k, alSym("i32")) {
		return 184
	} else if alEq(k, alSym("u8")) {
		return 248
	} else if alEq(k, alSym("strbuf")) {
		return 208
	} else {
		return -1
	}
}

// Opcode string of an instruction (ops may be strings or symbols).
func xaAirPwfOp(ins any) any {
	o := xaAirInstOp(ins)
	if stringp(o) {
		return o
	} else {
		return alStr(o)
	}
}

// Single destination name of an instruction, else nil.
func xaAirPwfDst(ins any) any {
	ds := xaAirInstDsts(ins)
	if (pairp(ds) && (alTail(ds) == nil)) {
		return xaAirVDstName(alHead(ds))
	} else {
		return nil
	}
}

// SSA name of a `var` operand, else nil.
func xaAirPwfVar(op any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaAirVOpArg1(op)
	} else {
		return nil
	}
}

// True when operand `op` is the immediate integer `k`.
func xaAirPwfImmP(op any, k any) any {
	return (alEq(xaAirVOpTag(op), alSym("imm-i")) && alEqual(xaAirVOpArg1(op), k))
}

// Instructions that leave every proof intact: pure value computation, loads (including thread-context reads),
// plain stores and the inline ownership probes. Nothing here calls, allocates, reaches a GC safepoint, changes the
// thread context or an arena, or returns abnormally except by a noreturn trap.
func xaAirPwfSafeOpP(op any) any {
	return (alEqual(op, "h.const") ||
		alEqual(op, "h.refine") ||
		alEqual(op, "l.add") ||
		alEqual(op, "l.sub") ||
		alEqual(op, "l.mul") ||
		alEqual(op, "l.and") ||
		alEqual(op, "l.or") ||
		alEqual(op, "l.xor") ||
		alEqual(op, "l.shl") ||
		alEqual(op, "l.shr") ||
		alEqual(op, "l.sar") ||
		alEqual(op, "l.neg") ||
		alEqual(op, "l.not") ||
		alEqual(op, "l.add.ovf") ||
		alEqual(op, "l.sub.ovf") ||
		alEqual(op, "l.mul.ovf") ||
		alEqual(op, "l.add.c") ||
		alEqual(op, "l.sub.c") ||
		alEqual(op, "l.mulh") ||
		alEqual(op, "l.umulh") ||
		alEqual(op, "l.sdiv") ||
		alEqual(op, "l.srem") ||
		alEqual(op, "l.udiv") ||
		alEqual(op, "l.urem") ||
		alEqual(op, "l.eq") ||
		alEqual(op, "l.ne") ||
		alEqual(op, "l.lt") ||
		alEqual(op, "l.le") ||
		alEqual(op, "l.gt") ||
		alEqual(op, "l.ge") ||
		alEqual(op, "l.ult") ||
		alEqual(op, "l.ule") ||
		alEqual(op, "l.ugt") ||
		alEqual(op, "l.uge") ||
		alEqual(op, "l.select") ||
		alEqual(op, "l.copy") ||
		alEqual(op, "l.load") ||
		alEqual(op, "l.loadx") ||
		alEqual(op, "l.load.imm") ||
		alEqual(op, "l.tc.load") ||
		alEqual(op, "l.store") ||
		alEqual(op, "l.storex") ||
		alEqual(op, "l.fix.word") ||
		alEqual(op, "l.val.bits") ||
		alEqual(op, "l.tag") ||
		alEqual(op, "l.untag") ||
		alEqual(op, "l.i64.to.ptr") ||
		alEqual(op, "l.ptr.to.i64") ||
		alEqual(op, "l.ptr.add") ||
		alEqual(op, "l.trunc") ||
		alEqual(op, "l.zext") ||
		alEqual(op, "l.sext") ||
		alEqual(op, "l.fadd") ||
		alEqual(op, "l.fsub") ||
		alEqual(op, "l.fmul") ||
		alEqual(op, "l.fdiv") ||
		alEqual(op, "l.fsqrt") ||
		alEqual(op, "l.fma") ||
		alEqual(op, "l.fmsub") ||
		alEqual(op, "l.fmin") ||
		alEqual(op, "l.fmax") ||
		alEqual(op, "l.fcmp") ||
		alEqual(op, "l.cvt.i64.f64") ||
		alEqual(op, "l.cvt.f64.i64") ||
		alEqual(op, "l.cvt.f32.f64") ||
		alEqual(op, "l.cvt.f64.f32") ||
		alEqual(op, "l.bitcast") ||
		alEqual(op, "l.bits.f64") ||
		alEqual(op, "l.f64.bits") ||
		alEqual(op, "l.clz") ||
		alEqual(op, "l.ctz") ||
		alEqual(op, "l.popcnt") ||
		alEqual(op, "l.bswap") ||
		alEqual(op, "l.rotr32") ||
		alEqual(op, "l.nop"))
}

// True when instruction `ins` keeps every proof: an allowlisted op, or one of the inline TC-window probes.
func xaAirPwfSafeInstP(ins any) any {
	op := xaAirPwfOp(ins)
	if alEqual(op, "call.rt") {
		rtn := xaAirVCalleeName(xaAirInstArgs(ins))
		return ((xaListLen(xaAirInstArgs(ins)) == 2) &&
			(alEqual(rtn, "rt_w1d_vec_writable") || alEqual(rtn, "rt_w1d_in_nursery")))
	} else {
		return xaAirPwfSafeOpP(op)
	}
}

// Increment the use count of SSA name `n` in map `m`.
func xaAirPwfBump(m any, n any) any {
	c := alGet(m, n)
	return alPut(m, n, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }())
}

// Count every `var` use in an operand worklist `stk` into map `m` (nested block-reference arguments, switch arms
// and any other list form included, so a count is never low).
func xaAirPwfUseStk(stk any, m any) any {
	if (stk == nil) {
		return m
	} else {
		o := alHead(stk)
		if (!pairp(o)) {
			return xaAirPwfUseStk(alTail(stk), m)
		} else if (alEq(alHead(o), alSym("var")) && pairp(alTail(o))) {
			return xaAirPwfUseStk(alTail(stk), xaAirPwfBump(m, nth(1, o)))
		} else {
			return xaAirPwfUseStk(xaAppendFast(o, alTail(stk)), m)
		}
	}
}

// Use counts of the instructions `i..n-1` of one block into map `m`.
func xaAirPwfUseInsts(insts any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirPwfUseInsts(
			insts,
			alWrap((i + 1)),
			n,
			xaAirPwfUseStk(xaAirInstArgs(xaAirVInstAt(insts, i)), m),
		)
	}
}

// Use counts (instruction and terminator operands) of the blocks `b..nb-1` into map `m`.
func xaAirPwfUses(blocks any, b any, nb any, m any) any {
	if (b >= nb) {
		return m
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		m1 := xaAirPwfUseInsts(insts, 0, xaAirVNinsts(insts), m)
		term := xaAirBlkTerm(blk)
		return xaAirPwfUses(
			blocks,
			alWrap((b + 1)),
			nb,
			func() any { if (term == nil) { return m1 }; return xaAirPwfUseStk(xaAirTermArgs(term), m1) }(),
		)
	}
}

// Map every instruction destination of the blocks `b..nb-1` to `(block-index . instruction)`.
func xaAirPwfDefs(blocks any, b any, nb any, insts any, i any, m any) any {
	if (i < xaAirVNinsts(insts)) {
		ins := xaAirVInstAt(insts, i)
		d := xaAirPwfDst(ins)
		return xaAirPwfDefs(
			blocks,
			b,
			nb,
			insts,
			alWrap((i + 1)),
			func() any { if (d == nil) { return m }; return alPut(m, d, alCons(alWrap((b - 1)), ins)) }(),
		)
	} else if (b >= nb) {
		return m
	} else {
		return xaAirPwfDefs(blocks, alWrap((b + 1)), nb, xaAirBlkInsts(alVecRef(blocks, b)), 0, m)
	}
}

// Defining instruction of the SSA name in operand `op` when its opcode is `want`, else nil.
func xaAirPwfDefOf(op any, want any, defs any) any {
	n := xaAirPwfVar(op)
	d := func() any { if (n == nil) { return nil }; return alGet(defs, n) }()
	if (pairp(d) && alEqual(xaAirPwfOp(alTail(d)), want)) {
		return alTail(d)
	} else {
		return nil
	}
}

// Record every `blk-ref` target named anywhere in operand worklist `stk` as irregular (reached by a transfer this
// pass does not model, so it never carries a proof).
func xaAirPwfIrrStk(stk any, blkidx any, m any) any {
	if (stk == nil) {
		return m
	} else {
		o := alHead(stk)
		if (!pairp(o)) {
			return xaAirPwfIrrStk(alTail(stk), blkidx, m)
		} else if alEq(alHead(o), alSym("blk-ref")) {
			t0 := alGet(blkidx, xaAirVOpArg1(o))
			return xaAirPwfIrrStk(
				alCons(nth(2, o), alTail(stk)),
				blkidx,
				func() any { if (t0 == nil) { return m }; return alPut(m, t0, true) }(),
			)
		} else {
			return xaAirPwfIrrStk(xaAppendFast(o, alTail(stk)), blkidx, m)
		}
	}
}

// Regular `jump`/`br` edges of block `b` as `(target-index arm args)` (arm 0 = jump, 1/2 = br true/false), or nil.
func xaAirPwfEdges(term any, b any, blkidx any) any {
	top := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
	targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	if (alEqual(top, "jump") &&
		pairp(targs) &&
		(alTail(targs) == nil) &&
		alEq(xaAirVOpTag(alHead(targs)), alSym("blk-ref"))) {
		return []any{[]any{alGet(blkidx, xaAirVOpArg1(alHead(targs))), 0, xaAirVOpArg2(alHead(targs))}}
	} else if (alEqual(top, "br") &&
		(xaListLen(targs) == 3) &&
		alEq(xaAirVOpTag(nth(1, targs)), alSym("blk-ref")) &&
		alEq(xaAirVOpTag(nth(2, targs)), alSym("blk-ref"))) {
		return []any{
			[]any{alGet(blkidx, xaAirVOpArg1(nth(1, targs))), 1, xaAirVOpArg2(nth(1, targs))},
			[]any{alGet(blkidx, xaAirVOpArg1(nth(2, targs))), 2, xaAirVOpArg2(nth(2, targs))},
		}
	} else {
		return nil
	}
}

// Add the regular in-edges of block `b` (`edges`) to predecessor map `pm` (target -> list of `(pred arm args)`).
func xaAirPwfAddPreds(edges any, b any, pm any) any {
	if (edges == nil) {
		return pm
	} else {
		e := alHead(edges)
		tg := nth(0, e)
		old := alGet(pm, tg)
		return xaAirPwfAddPreds(
			alTail(edges),
			b,
			func() any { if (tg == nil) { return pm }; return alPut(pm, tg, alCons([]any{b, nth(1, e), nth(2, e)}, func() any { if (old == nil) { return nil }; return old }())) }(),
		)
	}
}

// Predecessor map and irregular-target set of the blocks `b..nb-1`: `(preds . irregular)`. Instruction operands that
// name blocks (case dispatch, catch entry) and terminators other than `jump`/`br` make their targets irregular.
func xaAirPwfCfg(blocks any, b any, nb any, blkidx any, pm any, irr any) any {
	if (b >= nb) {
		return alCons(pm, irr)
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		edges := xaAirPwfEdges(term, b, blkidx)
		irr1 := xaAirPwfIrrInsts(insts, 0, xaAirVNinsts(insts), blkidx, irr)
		irr2 := func() any { if ((term == nil) || pairp(edges)) { return irr1 }; return xaAirPwfIrrStk(xaAirTermArgs(term), blkidx, irr1) }()
		return xaAirPwfCfg(blocks, alWrap((b + 1)), nb, blkidx, xaAirPwfAddPreds(edges, b, pm), irr2)
	}
}

// Irregular targets named by the instruction operands `i..n-1` of one block.
func xaAirPwfIrrInsts(insts any, i any, n any, blkidx any, irr any) any {
	if (i >= n) {
		return irr
	} else {
		return xaAirPwfIrrInsts(
			insts,
			alWrap((i + 1)),
			n,
			blkidx,
			xaAirPwfIrrStk(xaAirInstArgs(xaAirVInstAt(insts, i)), blkidx, irr),
		)
	}
}

// The only `(pred arm args)` in-edge of block `b`, else nil.
func xaAirPwfSolePred(preds any, b any) any {
	ps := alGet(preds, b)
	if (pairp(ps) && (alTail(ps) == nil)) {
		return alHead(ps)
	} else {
		return nil
	}
}

// Condition SSA name of block `blk`'s `br` when its true arm and its false arm (to block `fname`) carry no
// arguments, else nil.
func xaAirPwfBrCond(blk any, fname any) any {
	term := xaAirBlkTerm(blk)
	targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	if ((!(term == nil)) &&
		alEqual(alStr(xaAirTermOp(term)), "br") &&
		(xaListLen(targs) == 3) &&
		alEq(xaAirVOpTag(nth(1, targs)), alSym("blk-ref")) &&
		alEq(xaAirVOpTag(nth(2, targs)), alSym("blk-ref")) &&
		(xaAirVOpArg2(nth(1, targs)) == nil) &&
		(xaAirVOpArg2(nth(2, targs)) == nil) &&
		alEqual(xaAirVOpArg1(nth(2, targs)), fname)) {
		return xaAirPwfVar(nth(0, targs))
	} else {
		return nil
	}
}

// True when block `blk` ends in the update's `sandbox != 2` check: `br (l.ne (l.tc.load sandbox) 2) _ FAIL`.
func xaAirPwfSbCheckP(blk any, fname any, defs any) any {
	c := xaAirPwfBrCond(blk, fname)
	ne := func() any { if (c == nil) { return nil }; return xaAirPwfDefOf([]any{alSym("var"), c}, "l.ne", defs) }()
	nargs := func() any { if (ne == nil) { return nil }; return xaAirInstArgs(ne) }()
	ld := func() any { if ((xaListLen(nargs) == 2) && alTruthy(xaAirPwfImmP(nth(1, nargs), 2))) { return xaAirPwfDefOf(nth(0, nargs), "l.tc.load", defs) }; return nil }()
	largs := func() any { if (ld == nil) { return nil }; return xaAirInstArgs(ld) }()
	return ((xaListLen(largs) == 2) &&
		alEq(xaAirVOpTag(nth(0, largs)), alSym("imm-type")) &&
		alEqual(alStr(xaAirVOpArg1(nth(0, largs))), "i64") &&
		alEq(xaAirVOpTag(nth(1, largs)), alSym("imm-sym")) &&
		alEqual(alStr(xaAirVOpArg1(nth(1, largs))), "sandbox"))
}

// True when block `blk` is one of the two subtag guards on `v` of `xa-air-h2l-emit-subtag-guard`, branching to FAIL
// otherwise: `which` 'tag is `((l.val.bits v) & 7) == 5`, 'sub is `((l.load i64 v -5) & 248) == want`.
func xaAirPwfGuardP(blk any, fname any, v any, which any, want any, defs any) any {
	c := xaAirPwfBrCond(blk, fname)
	eqIns := func() any { if (c == nil) { return nil }; return xaAirPwfDefOf([]any{alSym("var"), c}, "l.eq", defs) }()
	eargs := func() any { if (eqIns == nil) { return nil }; return xaAirInstArgs(eqIns) }()
	andIns := func() any { if ((xaListLen(eargs) == 2) && alTruthy(xaAirPwfImmP(nth(1, eargs), want))) { return xaAirPwfDefOf(nth(0, eargs), "l.and", defs) }; return nil }()
	aargs := func() any { if (andIns == nil) { return nil }; return xaAirInstArgs(andIns) }()
	src := func() any {
		if ((xaListLen(aargs) == 2) &&
			alTruthy(xaAirPwfImmP(
				nth(1, aargs),
				func() any { if alEq(which, alSym("tag")) { return 7 }; return 248 }(),
			))) {
			return xaAirPwfDefOf(
				nth(0, aargs),
				func() any { if alEq(which, alSym("tag")) { return "l.val.bits" }; return "l.load" }(),
				defs,
			)
		} else {
			return nil
		}
	}()
	sargs := func() any { if (src == nil) { return nil }; return xaAirInstArgs(src) }()
	if (src == nil) {
		return nil
	} else if alEq(which, alSym("tag")) {
		return alEqual(xaAirPwfVar(nth(0, sargs)), v)
	} else {
		return alAnd(
			(xaListLen(sargs) == 3),
			func() any {
				return alAnd(
					alEqual(xaAirPwfVar(nth(1, sargs)), v),
					func() any {
						return xaAirPwfImmP(nth(2, sargs), -5)
					},
				)
			},
		)
	}
}

// Container kind of the update whose cold block `blk` calls an inline FBIP routine on `v`, else nil.
func xaAirPwfFailKind(insts any, i any, n any, v any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		args := xaAirInstArgs(ins)
		k := func() any { if alEqual(xaAirPwfOp(ins), "call.rt") { return xaAirPwfRtKind(xaAirVCalleeName(args)) }; return nil }()
		if ((!(k == nil)) && pairp(alTail(args)) && alEqual(xaAirPwfVar(nth(1, args)), v)) {
			return k
		} else {
			return xaAirPwfFailKind(insts, alWrap((i + 1)), n, v)
		}
	}
}

// Pure guard computations the rewrite may skip (it never skips a store, call or trapping op).
func xaAirPwfSkipOpP(ins any) any {
	op := xaAirPwfOp(ins)
	return (alEqual(op, "l.val.bits") ||
		alEqual(op, "l.and") ||
		alEqual(op, "l.eq") ||
		alEqual(op, "l.ne") ||
		alEqual(op, "l.load") ||
		alEqual(op, "l.sub") ||
		alEqual(op, "h.const") ||
		(alEqual(op, "call.rt") && alEqual(xaAirVCalleeName(xaAirInstArgs(ins)), "rt_w1d_vec_writable")))
}

// True when every instruction `i..n-1` of a skipped block is a pure guard computation whose value is used only
// inside the skipped blocks (`uses` counts the whole function, `lu` the skipped blocks).
func xaAirPwfSkipInstsOkP(insts any, i any, n any, uses any, lu any) any {
	if (i >= n) {
		return true
	} else {
		ins := xaAirVInstAt(insts, i)
		d := xaAirPwfDst(ins)
		return alAnd(
			xaAirPwfSkipOpP(ins),
			func() any {
				return alAnd(
					(!(d == nil)),
					func() any {
						return alAnd(
							alEqual(alGet(uses, d), alGet(lu, d)),
							func() any {
								return xaAirPwfSkipInstsOkP(insts, alWrap((i + 1)), n, uses, lu)
							},
						)
					},
				)
			},
		)
	}
}

// Use counts restricted to the blocks `bs` (instructions and terminators).
func xaAirPwfLocalUses(blocks any, bs any, m any) any {
	if (bs == nil) {
		return m
	} else {
		blk := alVecRef(blocks, alHead(bs))
		insts := xaAirBlkInsts(blk)
		m1 := xaAirPwfUseInsts(insts, 0, xaAirVNinsts(insts), m)
		return xaAirPwfLocalUses(blocks, alTail(bs), xaAirPwfUseStk(xaAirTermArgs(xaAirBlkTerm(blk)), m1))
	}
}

// True when every block of `bs` passes `xa-air-pwf-skip-insts-ok-p`.
func xaAirPwfSkipOkP(blocks any, bs any, uses any, lu any) any {
	if (bs == nil) {
		return true
	} else if alTruthy(func() any {
		insts := xaAirBlkInsts(alVecRef(blocks, alHead(bs)))
		return xaAirPwfSkipInstsOkP(insts, 0, xaAirVNinsts(insts), uses, lu)
	}()) {
		return xaAirPwfSkipOkP(blocks, alTail(bs), uses, lu)
	} else {
		return nil
	}
}

// Walk back from the probe block W through its subtag guards on `v` (when present) to the block H whose `br` checks
// `sandbox != 2`: every hop is a sole in-edge on a guard's true arm and every false arm reaches FAIL. Returns the
// site `(h w p f v kind guards)` when the skipped blocks are clean, else nil.
func xaAirPwfSiteH(blocks any, w any, p any, f any, v any, kind any, preds any, defs any, uses any) any {
	fname := xaAirBlkName(alVecRef(blocks, f))
	e1 := xaAirPwfSolePred(preds, w)
	x := func() any { if (pairp(e1) && (nth(1, e1) == 1)) { return nth(0, e1) }; return nil }()
	subP := alAnd(
		(!(x == nil)),
		func() any {
			return xaAirPwfGuardP(alVecRef(blocks, x), fname, v, alSym("sub"), xaAirPwfSubtag(kind), defs)
		},
	)
	e2 := func() any { if alTruthy(subP) { return xaAirPwfSolePred(preds, x) }; return nil }()
	g1 := func() any {
		if (pairp(e2) &&
			(nth(1, e2) == 1) &&
			alTruthy(xaAirPwfGuardP(alVecRef(blocks, nth(0, e2)), fname, v, alSym("tag"), 5, defs))) {
			return nth(0, e2)
		} else {
			return nil
		}
	}()
	e3 := func() any { if (g1 == nil) { return nil }; return xaAirPwfSolePred(preds, g1) }()
	h := func() any {
		if (x == nil) {
			return nil
		} else if (!alTruthy(subP)) {
			if alTruthy(xaAirPwfSbCheckP(alVecRef(blocks, x), fname, defs)) {
				return x
			} else {
				return nil
			}
		} else if (pairp(e3) &&
			(nth(1, e3) == 1) &&
			alTruthy(xaAirPwfSbCheckP(alVecRef(blocks, nth(0, e3)), fname, defs))) {
			return nth(0, e3)
		} else {
			return nil
		}
	}()
	guards := func() any { if alTruthy(subP) { return []any{g1, x} }; return nil }()
	skip := alCons(w, guards)
	if ((!(h == nil)) &&
		(!(h == w)) &&
		(!(h == p)) &&
		alTruthy(xaAirPwfSkipOkP(blocks, skip, uses, xaAirPwfLocalUses(blocks, skip, map[any]any{})))) {
		return []any{h, w, p, f, v, kind, guards}
	} else {
		return nil
	}
}

// Update site whose ownership probe ends block `w`: its last two instructions are `own = rt_w1d_vec_writable(obj)`,
// `c = own != 0` and its `br c P FAIL` reaches the in-place block P (W its sole predecessor) and the cold FAIL block
// that calls the update's FBIP routine on the same container. Returns the site record, else nil.
func xaAirPwfSite(blocks any, w any, preds any, defs any, uses any, blkidx any) any {
	blk := alVecRef(blocks, w)
	insts := xaAirBlkInsts(blk)
	ni := xaAirVNinsts(insts)
	term := xaAirBlkTerm(blk)
	targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	brP := ((ni >= 2) &&
		alEqual(alStr(xaAirTermOp(term)), "br") &&
		(xaListLen(targs) == 3) &&
		alEq(xaAirVOpTag(nth(1, targs)), alSym("blk-ref")) &&
		alEq(xaAirVOpTag(nth(2, targs)), alSym("blk-ref")))
	ownIns := func() any { if alTruthy(brP) { return xaAirVInstAt(insts, alWrap((ni - 2))) }; return nil }()
	tstIns := func() any { if alTruthy(brP) { return xaAirVInstAt(insts, alWrap((ni - 1))) }; return nil }()
	oargs := func() any { if alTruthy(brP) { return xaAirInstArgs(ownIns) }; return nil }()
	targs2 := func() any { if alTruthy(brP) { return xaAirInstArgs(tstIns) }; return nil }()
	probeP := alAnd(
		brP,
		func() any {
			return alAnd(
				alEqual(xaAirPwfOp(ownIns), "call.rt"),
				func() any {
					return alAnd(
						(xaListLen(oargs) == 2),
						func() any {
							return alAnd(
								alEqual(xaAirVCalleeName(oargs), "rt_w1d_vec_writable"),
								func() any {
									return alAnd(
										alEqual(xaAirPwfOp(tstIns), "l.ne"),
										func() any {
											return alAnd(
												(xaListLen(targs2) == 2),
												func() any {
													return alAnd(
														alEqual(xaAirPwfVar(nth(0, targs2)), xaAirPwfDst(ownIns)),
														func() any {
															return alAnd(
																xaAirPwfImmP(nth(1, targs2), 0),
																func() any {
																	return alEqual(xaAirPwfVar(nth(0, targs)), xaAirPwfDst(tstIns))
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
	subIns := func() any { if alTruthy(probeP) { return xaAirPwfDefOf(nth(1, oargs), "l.sub", defs) }; return nil }()
	sargs := func() any { if (subIns == nil) { return nil }; return xaAirInstArgs(subIns) }()
	vbIns := func() any { if ((xaListLen(sargs) == 2) && alTruthy(xaAirPwfImmP(nth(1, sargs), 5))) { return xaAirPwfDefOf(nth(0, sargs), "l.val.bits", defs) }; return nil }()
	v := func() any { if (vbIns == nil) { return nil }; return xaAirPwfVar(alHead(xaAirInstArgs(vbIns))) }()
	p := func() any { if (v == nil) { return nil }; return alGet(blkidx, xaAirVOpArg1(nth(1, targs))) }()
	f := func() any { if (v == nil) { return nil }; return alGet(blkidx, xaAirVOpArg1(nth(2, targs))) }()
	fins := func() any { if (f == nil) { return nil }; return xaAirBlkInsts(alVecRef(blocks, f)) }()
	kind := func() any { if (f == nil) { return nil }; return xaAirPwfFailKind(fins, 0, xaAirVNinsts(fins), v) }()
	pe := func() any { if (kind == nil) { return nil }; return xaAirPwfSolePred(preds, p) }()
	if (pairp(pe) &&
		(nth(0, pe) == w) &&
		(!(p == f)) &&
		(xaAirVOpArg2(nth(1, targs)) == nil) &&
		(xaAirVOpArg2(nth(2, targs)) == nil) &&
		(xaAirBlkParams(alVecRef(blocks, p)) == nil)) {
		return xaAirPwfSiteH(blocks, w, p, f, v, kind, preds, defs, uses)
	} else {
		return nil
	}
}

// Update sites of the blocks `b..nb-1` (see `xa-air-pwf-site`).
func xaAirPwfSites(blocks any, b any, nb any, preds any, defs any, uses any, blkidx any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		s := xaAirPwfSite(blocks, b, preds, defs, uses, blkidx)
		return xaAirPwfSites(
			blocks,
			alWrap((b + 1)),
			nb,
			preds,
			defs,
			uses,
			blkidx,
			func() any { if (s == nil) { return acc }; return alCons(s, acc) }(),
		)
	}
}

// True when some block of `b..nb-1` ends with an ownership probe and its test (the cheap pre-screen).
func xaAirPwfAnyProbeP(blocks any, b any, nb any) any {
	if (b >= nb) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		n := xaAirVNinsts(insts)
		ins := func() any { if (n >= 2) { return xaAirVInstAt(insts, alWrap((n - 2))) }; return nil }()
		if ((!(ins == nil)) &&
			alEqual(xaAirPwfOp(ins), "call.rt") &&
			alEqual(xaAirVCalleeName(xaAirInstArgs(ins)), "rt_w1d_vec_writable")) {
			return true
		} else {
			return xaAirPwfAnyProbeP(blocks, alWrap((b + 1)), nb)
		}
	}
}

// Exit proofs of a block from its entry proofs: any instruction outside the allowlist drops them all (proofs are only
// ever added on edges, so the walk can stop there), and an allowlisted one drops any proof of the name it defines.
func xaAirPwfXfer(insts any, i any, n any, st any) any {
	if (i >= n) {
		return st
	} else if alTruthy(xaAirPwfSafeInstP(xaAirVInstAt(insts, i))) {
		return xaAirPwfXfer(insts, alWrap((i + 1)), n, xaAirPwfKill(st, xaAirPwfDst(xaAirVInstAt(insts, i))))
	} else {
		return map[any]any{}
	}
}

// Proofs `st` without any proof of the SSA name `k` (a name being bound anew).
func xaAirPwfKill(st any, k any) any {
	if ((!(k == nil)) && alHas(st, k)) {
		return alDel(st, k)
	} else {
		return st
	}
}

// Proofs on the in-edge `(pred arm args)`: the predecessor's exit proofs, plus the site container proven of its kind
// on the in-place (true) arm of a site's probe block.
func xaAirPwfEdgeSt(e any, exits any, wsite any) any {
	p := nth(0, e)
	st := alGet(exits, p)
	site := alGet(wsite, p)
	if (st == nil) {
		return map[any]any{}
	} else if (pairp(site) && (nth(1, e) == 1)) {
		return alPut(st, nth(4, site), alCons(nth(5, site), true))
	} else {
		return st
	}
}

// Edge states of the in-edges `es`, in order.
func xaAirPwfEdgeSts(es any, exits any, wsite any, acc any) any {
	if (es == nil) {
		return reverse(acc)
	} else {
		return xaAirPwfEdgeSts(alTail(es), exits, wsite, alCons(xaAirPwfEdgeSt(alHead(es), exits, wsite), acc))
	}
}

// True when every edge state of `sts` maps key `k` to proof `pv`.
func xaAirPwfAllSameP(sts any, k any, pv any) any {
	if (sts == nil) {
		return true
	} else if alEqual(alGet(alHead(sts), k), pv) {
		return xaAirPwfAllSameP(alTail(sts), k, pv)
	} else {
		return nil
	}
}

// Keys of `ks` whose proof in `st0` is identical in every other edge state `sts`, added to `acc`.
func xaAirPwfMeetKeys(ks any, st0 any, sts any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xaAirPwfMeetKeys(
			alTail(ks),
			st0,
			sts,
			func() any { if alTruthy(xaAirPwfAllSameP(sts, k, alGet(st0, k))) { return alPut(acc, k, alGet(st0, k)) }; return acc }(),
		)
	}
}

// Proof on in-edge `e` (edge state `st`) of the join value `j`: argument `j` of the edge for a parameter index (only
// `var` arguments carry one), the value itself for an SSA name that flows into the join unchanged.
func xaAirPwfArgProof(e any, j any, st any) any {
	if stringp(j) {
		return alGet(st, j)
	} else {
		a := nth(j, nth(2, e))
		if alEq(xaAirVOpTag(a), alSym("var")) {
			return alGet(st, xaAirVOpArg1(a))
		} else {
			return nil
		}
	}
}

// Mode of a join value (`xa-air-pwf-arg-proof`) from its per-edge proofs: `(yes kind)` when proven of one kind on every edge,
// `(flag kind)` when proven or flagged of one kind on some edges, else nil.
func xaAirPwfParamMode(es any, sts any, j any, kind any, allYes any, any_2 any) any {
	if (es == nil) {
		if (alTruthy(any_2) && alTruthy(allYes)) {
			return []any{alSym("yes"), kind}
		} else if alTruthy(any_2) {
			return []any{alSym("flag"), kind}
		} else {
			return nil
		}
	} else {
		pf := xaAirPwfArgProof(alHead(es), j, alHead(sts))
		if (pf == nil) {
			return xaAirPwfParamMode(alTail(es), alTail(sts), j, kind, nil, any_2)
		} else if (alTruthy(any_2) && (!(alEq(alHead(pf), kind)))) {
			return nil
		} else {
			return xaAirPwfParamMode(
				alTail(es),
				alTail(sts),
				j,
				alHead(pf),
				alAnd(allYes, func() any { return alEq(alTail(pf), true) }),
				true,
			)
		}
	}
}

// Edge arguments `((edge-key . operand) ...)` of a new flag for join value `j` of kind `kind`: 1 when the edge proves
// the container, the incoming flag when it flags it, else 0.
func xaAirPwfFlagArgs(es any, sts any, j any, kind any, acc any) any {
	if (es == nil) {
		return acc
	} else {
		e := alHead(es)
		pf := xaAirPwfArgProof(e, j, alHead(sts))
		op := func() any {
			if ((pf == nil) || (!(alEq(alHead(pf), kind)))) {
				return []any{alSym("imm-i"), 0}
			} else if alEq(alTail(pf), true) {
				return []any{alSym("imm-i"), 1}
			} else {
				return []any{alSym("var"), alTail(pf)}
			}
		}()
		return xaAirPwfFlagArgs(
			alTail(es),
			alTail(sts),
			j,
			kind,
			alCons(alCons(xaAirPwfEkey(nth(0, e), nth(1, e)), op), acc),
		)
	}
}

// Edge key of arm `arm` (0 jump, 1/2 br true/false) of block `p`.
func xaAirPwfEkey(p any, arm any) any {
	return alCat(alStr(p), alCat(":", alStr(arm)))
}

// Fresh name `pfx<n>` unused by the function's value table and block index; `fl` is `(n flags valtbl blkidx memo)`.
// Returns `(name . fl)`.
func xaAirPwfFresh(pfx any, fl any) any {
	nm := alCat(pfx, alStr(nth(0, fl)))
	fl1 := alCons(alWrap((nth(0, fl) + 1)), alTail(fl))
	if ((!(alGet(nth(2, fl), nm) == nil)) || (!(alGet(nth(3, fl), nm) == nil))) {
		return xaAirPwfFresh(pfx, fl1)
	} else {
		return alCons(nm, fl1)
	}
}

// Mode `mode` of a join value at a cycle header (`hdr`), where every proof becomes a flag: `(yes kind)` turns into
// `(flag kind)`, so xa-air-pwf-uncarry-fn can always revoke it.
func xaAirPwfHdrMode(mode any, hdr any) any {
	if (alTruthy(hdr) && pairp(mode) && alEq(alHead(mode), alSym("yes"))) {
		return []any{alSym("flag"), nth(1, mode)}
	} else {
		return mode
	}
}

// Proofs of the parameters `params` (from index `j`) of join `b` added to `st`, creating flags as needed: `(st . fl)`.
// A parameter without a proof on every edge loses any proof of its name (it is bound anew here).
func xaAirPwfJoinParams(b any, params any, j any, es any, sts any, st any, fl any, hdr any) any {
	if (params == nil) {
		return alCons(st, fl)
	} else {
		q := alHead(params)
		mode := func() any { if alEqual(alStr(xaAirVParamType(q)), "val") { return xaAirPwfHdrMode(xaAirPwfParamMode(es, sts, j, nil, true, nil), hdr) }; return nil }()
		if (mode == nil) {
			return xaAirPwfJoinParams(
				b,
				alTail(params),
				alWrap((j + 1)),
				es,
				sts,
				xaAirPwfKill(st, xaAirVParamName(q)),
				fl,
				hdr,
			)
		} else if alEq(alHead(mode), alSym("yes")) {
			return xaAirPwfJoinParams(
				b,
				alTail(params),
				alWrap((j + 1)),
				es,
				sts,
				alPut(st, xaAirVParamName(q), alCons(nth(1, mode), true)),
				fl,
				hdr,
			)
		} else {
			nf := xaAirPwfNewFlag(b, j, mode, es, sts, fl)
			return xaAirPwfJoinParams(
				b,
				alTail(params),
				alWrap((j + 1)),
				es,
				sts,
				alPut(st, xaAirVParamName(q), alCons(nth(1, mode), alHead(nf))),
				alTail(nf),
				hdr,
			)
		}
	}
}

// New flag for join value `j` (parameter index or SSA name) of block `b` in mode `mode`: `(name . fl)`. The name is
// memoized by block and join value, so both walks name the flag of one join alike.
func xaAirPwfNewFlag(b any, j any, mode any, es any, sts any, fl any) any {
	key := alCat(alStr(b), func() any { if stringp(j) { return alCat(" v", j) }; return alCat(" p", alStr(j)) }())
	old := alGet(nth(4, fl), key)
	nr := func() any { if (old == nil) { return xaAirPwfFresh("pwf_", fl) }; return alCons(old, fl) }()
	fl1 := alTail(nr)
	rec := []any{alHead(nr), b, nth(1, mode), xaAirPwfFlagArgs(es, sts, j, nth(1, mode), nil)}
	return alCons(alHead(nr), []any{
		nth(0, fl1),
		alCons(rec, nth(1, fl1)),
		nth(2, fl1),
		nth(3, fl1),
		alPut(nth(4, fl1), key, alHead(nr)),
	})
}

// Proofs of the values `ks` that reach join `b` unchanged but with differing proofs on its edges (any proof at a
// cycle header `hdr`), added to `st`: a value proven or flagged with one kind on some edges gets a fresh flag.
// Returns `(st . fl)`.
func xaAirPwfJoinVals(b any, ks any, es any, sts any, st any, fl any, hdr any) any {
	if (ks == nil) {
		return alCons(st, fl)
	} else {
		mode := xaAirPwfHdrMode(xaAirPwfParamMode(es, sts, alHead(ks), nil, true, nil), hdr)
		if (pairp(mode) && alEq(alHead(mode), alSym("flag"))) {
			nf := xaAirPwfNewFlag(b, alHead(ks), mode, es, sts, fl)
			return xaAirPwfJoinVals(
				b,
				alTail(ks),
				es,
				sts,
				alPut(st, alHead(ks), alCons(nth(1, mode), alHead(nf))),
				alTail(nf),
				hdr,
			)
		} else {
			return xaAirPwfJoinVals(b, alTail(ks), es, sts, st, fl, hdr)
		}
	}
}

// Keys of the edge states `sts` missing from `base` (the values whose proofs differ between the edges).
func xaAirPwfCandKeys(sts any, base any, acc any) any {
	if (sts == nil) {
		return acc
	} else {
		return xaAirPwfCandKeys(alTail(sts), base, xaAirPwfCandAdd(mapKeys(alHead(sts)), base, acc))
	}
}

// Add the keys of `ks` missing from `base` to the set `acc`.
func xaAirPwfCandAdd(ks any, base any, acc any) any {
	if (ks == nil) {
		return acc
	} else if alHas(base, alHead(ks)) {
		return xaAirPwfCandAdd(alTail(ks), base, acc)
	} else {
		return xaAirPwfCandAdd(alTail(ks), base, alPut(acc, alHead(ks), true))
	}
}

// Entry proofs of the non-barrier join `b` (in-edges `es`) and the flags it creates: `(st . fl)`. A value proven
// identically on every edge keeps its proof; one proven or flagged on only some edges, and every container
// parameter with a proof on some edge, gets a flag instead. At a cycle header (`hdr`, the second walk's dominance
// data) every proof is a flag, since a back edge's state is the first walk's exit state of its source block, and only
// a value defined in a block that strictly dominates `b` keeps one: a parameter of `b` is bound anew by each edge and
// a value defined inside the cycle is defined anew on each trip, so their back-edge proofs describe stale values.
func xaAirPwfJoin(b any, params any, es any, exits any, wsite any, fl any, hdr any) any {
	sts := xaAirPwfEdgeSts(es, exits, wsite, nil)
	st0 := alHead(sts)
	base := func() any { if alTruthy(hdr) { return map[any]any{} }; return xaAirPwfMeetKeys(mapKeys(st0), st0, alTail(sts), map[any]any{}) }()
	ks := mapKeys(xaAirPwfCandKeys(sts, base, map[any]any{}))
	vr := xaAirPwfJoinVals(
		b,
		func() any { if alTruthy(hdr) { return xaAirPwfOuterKeys(ks, b, hdr, nil) }; return ks }(),
		es,
		sts,
		base,
		fl,
		hdr,
	)
	return xaAirPwfJoinParams(b, params, 0, es, sts, alHead(vr), alTail(vr), hdr)
}

// The names of `ks` defined in a block that strictly dominates block `b` (`dom` = `(def-blocks . idom)`), consed onto
// `acc`.
func xaAirPwfOuterKeys(ks any, b any, dom any, acc any) any {
	if (ks == nil) {
		return acc
	} else if alTruthy(func() any {
		db := alGet(alHead(dom), alHead(ks))
		return alAnd(
			(!(db == nil)),
			func() any {
				return alAnd((!(db == b)), func() any { return xaAirVDomP(db, b, alTail(dom)) })
			},
		)
	}()) {
		return xaAirPwfOuterKeys(alTail(ks), b, dom, alCons(alHead(ks), acc))
	} else {
		return xaAirPwfOuterKeys(alTail(ks), b, dom, acc)
	}
}

// Map from every SSA name of the blocks `b..nb-1` (block parameters and instruction destinations) to its block.
func xaAirPwfDefBlks(blocks any, b any, nb any, m any) any {
	if (b >= nb) {
		return m
	} else {
		blk := alVecRef(blocks, b)
		return xaAirPwfDefBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			xaAirPwfDefInsts(xaAirBlkInsts(blk), 0, b, xaAirPwfDefParams(xaAirBlkParams(blk), b, m)),
		)
	}
}

// Map `m` with each parameter name of `ps` mapped to block `b`.
func xaAirPwfDefParams(ps any, b any, m any) any {
	if (ps == nil) {
		return m
	} else {
		return xaAirPwfDefParams(alTail(ps), b, alPut(m, xaAirVParamName(alHead(ps)), b))
	}
}

// Map `m` with the destination of each instruction of `insts` (from index `i`) mapped to block `b`.
func xaAirPwfDefInsts(insts any, i any, b any, m any) any {
	if (i >= xaAirVNinsts(insts)) {
		return m
	} else {
		d := xaAirPwfDst(xaAirVInstAt(insts, i))
		return xaAirPwfDefInsts(
			insts,
			alWrap((i + 1)),
			b,
			func() any { if (d == nil) { return m }; return alPut(m, d, b) }(),
		)
	}
}

// Map from block index to the list of its predecessor blocks, from the in-edge map `preds` over the blocks `ks`.
func xaAirPwfPredBlks(ks any, preds any, m any) any {
	if (ks == nil) {
		return m
	} else {
		return xaAirPwfPredBlks(
			alTail(ks),
			preds,
			alPut(m, alHead(ks), xaAirPwfEdgeSrcs(alGet(preds, alHead(ks)), nil)),
		)
	}
}

// Source blocks of the in-edges `es`, consed onto `acc`.
func xaAirPwfEdgeSrcs(es any, acc any) any {
	if (es == nil) {
		return acc
	} else {
		return xaAirPwfEdgeSrcs(alTail(es), alCons(nth(0, alHead(es)), acc))
	}
}

// Dominance data of the second walk: `(def-blocks . idom)` over the reverse post-order `rr` (`(rpo . ranks)`).
func xaAirPwfDomInfo(rr any, blocks any, nb any, preds any) any {
	return alCons(xaAirPwfDefBlks(blocks, 0, nb, map[any]any{}), xaAirVComputeIdomLoop(
		alHead(rr),
		xaAirPwfPredBlks(mapKeys(preds), preds, map[any]any{}),
		alPut(map[any]any{}, 0, 0),
		xaAirOptRnMap(alHead(rr), alTail(rr)),
	))
}

// True when some in-edge of `es` comes from a block that is unreachable or not strictly earlier in reverse
// post-order than the block of rank `rb` (a retreating edge into a cycle header).
func xaAirPwfRetreatP(es any, rb any, rn any) any {
	if (es == nil) {
		return nil
	} else if alTruthy(func() any {
		rp := xaAirOptRnGet(rn, nth(0, alHead(es)))
		return ((rp == nil) || (rb == nil) || (rp >= rb))
	}()) {
		return true
	} else {
		return xaAirPwfRetreatP(alTail(es), rb, rn)
	}
}

// True when some in-edge of `es` comes from a block with no reverse post-order rank (unreachable from the entry).
func xaAirPwfUnreachP(es any, rn any) any {
	if (es == nil) {
		return nil
	} else if (xaAirOptRnGet(rn, nth(0, alHead(es))) == nil) {
		return true
	} else {
		return xaAirPwfUnreachP(alTail(es), rn)
	}
}

// Barrier blocks start with no proofs: the entry, exception handlers, targets of unmodelled transfers and blocks
// with an unreachable predecessor (cycle headers only in the first walk, see xa-air-pwf-walk).
func xaAirPwfBarrierP(b any, blk any, es any, irr any, rn any) any {
	return alOr(
		(b == 0),
		func() any {
			return alOr(
				(es == nil),
				func() any {
					return alOr(
						alHas(irr, b),
						func() any {
							return alOr(
								xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler"),
								func() any {
									return xaAirPwfUnreachP(es, rn)
								},
							)
						},
					)
				},
			)
		},
	)
}

// True when the second walk may carry proofs into cycle header `blk`: at most 6 parameters. A flag is one more value
// live around the whole loop, and in a loop that already carries more (bench/tsdb's 13-parameter Gorilla encoder,
// whose appends run only every few iterations) the extra spill cost more than the skipped checks saved.
func xaAirPwfCarryOkP(blk any) any {
	return (xaListLen(xaAirBlkParams(blk)) <= 6)
}

// Forward proof walk over the blocks of `rpo` (reverse post-order): `(exits fl hdrs)`, `exits` mapping each walked
// block to the proofs at the end of its instructions and `hdrs` the cycle headers that may carry proofs. The first
// walk (`pass2` nil) starts every cycle header empty; the second (`pass2` its dominance data, see
// xa-air-pwf-dom-info) joins those of `hdrs` (xa-air-pwf-carry-ok-p), with the first walk's exits seeded into `exits`
// (every block's own entry is rewritten before a later block reads it, so only back edges see a seeded state).
func xaAirPwfWalk(rpo any, blocks any, preds any, irr any, rn any, wsite any, exits any, fl any, pass2 any, hdrs any) any {
	if (rpo == nil) {
		return []any{exits, fl, hdrs}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		es := alGet(preds, b)
		hard := xaAirPwfBarrierP(b, blk, es, irr, rn)
		cyc := alAnd((!alTruthy(hard)), func() any { return xaAirPwfRetreatP(es, xaAirOptRnGet(rn, b), rn) })
		carry := alAnd(cyc, func() any { return xaAirPwfCarryOkP(blk) })
		jr := func() any {
			if (alTruthy(hard) || (alTruthy(cyc) && (!(alTruthy(pass2) && alTruthy(carry))))) {
				return alCons(map[any]any{}, fl)
			} else {
				return xaAirPwfJoin(
					b,
					xaAirBlkParams(blk),
					es,
					exits,
					wsite,
					fl,
					func() any { if alTruthy(cyc) { return pass2 }; return nil }(),
				)
			}
		}()
		insts := xaAirBlkInsts(blk)
		st := xaAirPwfXfer(insts, 0, xaAirVNinsts(insts), alHead(jr))
		return xaAirPwfWalk(
			alTail(rpo),
			blocks,
			preds,
			irr,
			rn,
			wsite,
			alPut(exits, b, st),
			alTail(jr),
			pass2,
			func() any { if alTruthy(carry) { return alPut(hdrs, b, true) }; return hdrs }(),
		)
	}
}

// Rewrite decisions `(site . proof)` of the sites whose container is proven of the site's kind at the end of their
// check block H: proof t (H's checks are redundant) or the flag that proves it.
func xaAirPwfDecide(sites any, exits any, acc any) any {
	if (sites == nil) {
		return acc
	} else {
		s := alHead(sites)
		st := alGet(exits, nth(0, s))
		pf := func() any { if (st == nil) { return nil }; return alGet(st, nth(4, s)) }()
		return xaAirPwfDecide(
			alTail(sites),
			exits,
			func() any { if (pairp(pf) && alEq(alHead(pf), nth(5, s))) { return alCons(alCons(s, alTail(pf)), acc) }; return acc }(),
		)
	}
}

// Map from probe block index to its site.
func xaAirPwfWsite(sites any, m any) any {
	if (sites == nil) {
		return m
	} else {
		return xaAirPwfWsite(alTail(sites), alPut(m, nth(1, alHead(sites)), alHead(sites)))
	}
}

// Map from flag name to its record `(name block kind edge-args)`.
func xaAirPwfFlagMap(recs any, m any) any {
	if (recs == nil) {
		return m
	} else {
		return xaAirPwfFlagMap(alTail(recs), alPut(m, nth(0, alHead(recs)), alHead(recs)))
	}
}

// Flag names the decisions test, consed onto `acc`.
func xaAirPwfDecFlags(decs any, acc any) any {
	if (decs == nil) {
		return acc
	} else if stringp(alTail(alHead(decs))) {
		return xaAirPwfDecFlags(alTail(decs), alCons(alTail(alHead(decs)), acc))
	} else {
		return xaAirPwfDecFlags(alTail(decs), acc)
	}
}

// Incoming flags forwarded by the edge arguments `args`, consed onto `acc`.
func xaAirPwfArgFlags(args any, acc any) any {
	if (args == nil) {
		return acc
	} else {
		o := alTail(alHead(args))
		return xaAirPwfArgFlags(
			alTail(args),
			func() any { if alEq(xaAirVOpTag(o), alSym("var")) { return alCons(xaAirVOpArg1(o), acc) }; return acc }(),
		)
	}
}

// Close the flags of `work` over the incoming flags their edge arguments forward: map name -> t.
func xaAirPwfNeed(work any, fm any, need any) any {
	if (work == nil) {
		return need
	} else if alHas(need, alHead(work)) {
		return xaAirPwfNeed(alTail(work), fm, need)
	} else {
		return xaAirPwfNeed(
			xaAirPwfArgFlags(nth(3, alGet(fm, alHead(work))), alTail(work)),
			fm,
			alPut(need, alHead(work), true),
		)
	}
}

// Needed flag records grouped by their join block: map block -> records (one fixed order for params and arguments).
func xaAirPwfBflags(recs any, need any, m any) any {
	if (recs == nil) {
		return m
	} else if alHas(need, nth(0, alHead(recs))) {
		r := alHead(recs)
		old := alGet(m, nth(1, r))
		return xaAirPwfBflags(
			alTail(recs),
			need,
			alPut(m, nth(1, r), alCons(r, func() any { if (old == nil) { return nil }; return old }())),
		)
	} else {
		return xaAirPwfBflags(alTail(recs), need, m)
	}
}

// Value of key `k` in association list `al` as its `(k . v)` cell, else nil.
func xaAirPwfAssoc(k any, al any) any {
	if (al == nil) {
		return nil
	} else if alEqual(alHead(alHead(al)), k) {
		return alHead(al)
	} else {
		return xaAirPwfAssoc(k, alTail(al))
	}
}

// Flag arguments of the records `recs` on the edge `key` (0 when the edge was not recorded).
func xaAirPwfRecArgs(recs any, key any, acc any) any {
	if (recs == nil) {
		return reverse(acc)
	} else {
		a := xaAirPwfAssoc(key, nth(3, alHead(recs)))
		return xaAirPwfRecArgs(
			alTail(recs),
			key,
			alCons(func() any { if (a == nil) { return []any{alSym("imm-i"), 0} }; return alTail(a) }(), acc),
		)
	}
}

// Block reference `ref` (arm `arm` of block `p`) with the flag arguments of its target appended.
func xaAirPwfRefArgs(ref any, p any, arm any, blkidx any, bflags any) any {
	tg := alGet(blkidx, xaAirVOpArg1(ref))
	recs := func() any { if (tg == nil) { return nil }; return alGet(bflags, tg) }()
	if (recs == nil) {
		return ref
	} else {
		return []any{
			alSym("blk-ref"),
			xaAirVOpArg1(ref),
			xaAppendFast(xaAirVOpArg2(ref), xaAirPwfRecArgs(recs, xaAirPwfEkey(p, arm), nil)),
		}
	}
}

// Block `p` with flag arguments on its `jump`/`br` edges and flag parameters for its own needed flags. A cycle
// header of the second walk (`hdrs`) also names each of its flags in a `pwfc-<flag>` attribute for
// xa-air-pwf-uncarry-fn.
func xaAirPwfRwBlock(blk any, p any, blkidx any, bflags any, hdrs any) any {
	term := xaAirBlkTerm(blk)
	targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	top := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
	regP := pairp(xaAirPwfEdges(term, p, blkidx))
	nargs := func() any {
		if (!alTruthy(regP)) {
			return targs
		} else if alEqual(top, "jump") {
			return []any{xaAirPwfRefArgs(alHead(targs), p, 0, blkidx, bflags)}
		} else {
			return []any{
				alHead(targs),
				xaAirPwfRefArgs(nth(1, targs), p, 1, blkidx, bflags),
				xaAirPwfRefArgs(nth(2, targs), p, 2, blkidx, bflags),
			}
		}
	}()
	recs := alGet(bflags, p)
	params := func() any { if (recs == nil) { return xaAirBlkParams(blk) }; return xaAppendFast(xaAirBlkParams(blk), xaAirPwfFlagParams(recs, nil)) }()
	if ((recs == nil) && alEqual(nargs, targs)) {
		return blk
	} else {
		return xaAirMkBlk(
			xaAirBlkId(blk),
			xaAirBlkName(blk),
			params,
			xaAirBlkInsts(blk),
			func() any { if alTruthy(regP) { return xaAirMkTerm(xaAirTermOp(term), nargs, xaAirTermSrc(term), xaAirTermAttrs(term)) }; return term }(),
			func() any { if alHas(hdrs, p) { return xaAirPwfCarryAttrs(recs, xaAirBlkAttrs(blk)) }; return xaAirBlkAttrs(blk) }(),
		)
	}
}

// Block attributes `attrs` with a `pwfc-<flag>` entry for each flag record of `recs`.
func xaAirPwfCarryAttrs(recs any, attrs any) any {
	if (recs == nil) {
		return attrs
	} else {
		return xaAirPwfCarryAttrs(alTail(recs), alCons(alCat("pwfc-", nth(0, alHead(recs))), attrs))
	}
}

// i64 flag parameters of the records `recs`.
func xaAirPwfFlagParams(recs any, acc any) any {
	if (recs == nil) {
		return reverse(acc)
	} else {
		return xaAirPwfFlagParams(alTail(recs), alCons([]any{nth(0, alHead(recs)), "i64", nil}, acc))
	}
}

// Rewrite the blocks `b..nb-1` (`xa-air-pwf-rw-block`) into a list.
func xaAirPwfRwBlocks(blocks any, b any, nb any, blkidx any, bflags any, hdrs any, acc any) any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		return xaAirPwfRwBlocks(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			bflags,
			hdrs,
			alCons(xaAirPwfRwBlock(alVecRef(blocks, b), b, blkidx, bflags, hdrs), acc),
		)
	}
}

// Instructions `i..n-1` of `insts` followed by the list `tail`, as a vector.
func xaAirPwfTake(insts any, i any, n any, tail any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(xaRevPrepend(acc, tail))
	} else {
		return xaAirPwfTake(insts, alWrap((i + 1)), n, tail, alCons(xaAirVInstAt(insts, i), acc))
	}
}

// Number of trailing instructions of H that form its single-use sandbox check (`s = tc.load sandbox; c = s != 2`,
// or just `c`): those move into the check block H2 (or die with H's checks).
func xaAirPwfSbTail(insts any, c any, uses any) any {
	n := xaAirVNinsts(insts)
	last := func() any { if (n > 0) { return xaAirVInstAt(insts, alWrap((n - 1))) }; return nil }()
	cP := ((!(last == nil)) && alEqual(xaAirPwfDst(last), c) && alEqual(alGet(uses, c), 1))
	prev := func() any { if (alTruthy(cP) && (n > 1)) { return xaAirVInstAt(insts, alWrap((n - 2))) }; return nil }()
	s := func() any { if (prev == nil) { return nil }; return xaAirPwfDst(prev) }()
	if (!alTruthy(cP)) {
		return 0
	} else if ((!(s == nil)) &&
		alEqual(xaAirPwfOp(prev), "l.tc.load") &&
		alEqual(alGet(uses, s), 1) &&
		alEqual(xaAirPwfVar(alHead(xaAirInstArgs(last))), s)) {
		return 2
	} else {
		return 1
	}
}

// Apply one decision to its check block H (read from the rewritten blocks `bv`): H's checks become
// `br (flag == 0) H2 P` (P on the false arm, so the proven path is the fall-through) with the new block H2 (block
// index `nid`) holding H's sandbox check and original terminator, or a plain `jump P` for a proof t. Returns
// `(fl new-h h2-or-nil)`.
func xaAirPwfRwSite(dec any, bv any, uses any, fl any, nid any) any {
	s := alHead(dec)
	h := nth(0, s)
	hb := alVecRef(bv, h)
	insts := xaAirBlkInsts(hb)
	n := xaAirVNinsts(insts)
	term := xaAirBlkTerm(hb)
	k := xaAirPwfSbTail(insts, xaAirPwfVar(alHead(xaAirTermArgs(term))), uses)
	pref := []any{alSym("blk-ref"), xaAirBlkName(alVecRef(bv, nth(2, s))), nil}
	if alEq(alTail(dec), true) {
		return []any{
			fl,
			xaAirMkBlk(
				h,
				xaAirBlkName(hb),
				xaAirBlkParams(hb),
				xaAirPwfTake(insts, 0, alWrap((n - k)), nil, nil),
				xaAirMkTerm("jump", []any{pref}, xaAirTermSrc(term), nil),
				xaAirBlkAttrs(hb),
			),
			nil,
		}
	} else {
		tr := xaAirPwfFresh("pwt_", fl)
		br := xaAirPwfFresh("pwfb_", alTail(tr))
		tst := xaAirMkInst(
			[]any{[]any{alHead(tr), "b1"}},
			"l.eq",
			[]any{[]any{alSym("var"), alTail(dec)}, []any{alSym("imm-i"), 0}},
			nil,
			nil,
			nil,
		)
		return []any{
			alTail(br),
			xaAirMkBlk(
				h,
				xaAirBlkName(hb),
				xaAirBlkParams(hb),
				xaAirPwfTake(insts, 0, alWrap((n - k)), []any{tst}, nil),
				xaAirMkTerm(
					"br",
					[]any{[]any{alSym("var"), alHead(tr)}, []any{alSym("blk-ref"), alHead(br), nil}, pref},
					xaAirTermSrc(term),
					nil,
				),
				xaAirBlkAttrs(hb),
			),
			xaAirMkBlk(nid, alHead(br), nil, xaAirPwfTake(insts, alWrap((n - k)), n, nil, nil), term, nil),
		}
	}
}

// Apply every decision: `(fl hmap extra)` with `hmap` mapping each check block index to its new block and `extra`
// the new H2 blocks (reverse order, indices from `nid`).
func xaAirPwfRwSites(decs any, bv any, uses any, fl any, hmap any, extra any, nid any) any {
	if (decs == nil) {
		return []any{fl, hmap, extra}
	} else {
		r := xaAirPwfRwSite(alHead(decs), bv, uses, fl, nid)
		return xaAirPwfRwSites(
			alTail(decs),
			bv,
			uses,
			nth(0, r),
			alPut(hmap, nth(0, alHead(alHead(decs))), nth(1, r)),
			func() any { if (nth(2, r) == nil) { return extra }; return alCons(nth(2, r), extra) }(),
			func() any { if (nth(2, r) == nil) { return nid }; return alWrap((nid + 1)) }(),
		)
	}
}

// Final block list: each block of `bv` (or its rewritten check block from `hmap`) followed by the new H2 blocks.
func xaAirPwfAssemble(bv any, i any, nb any, hmap any, extra any, acc any) any {
	if (i >= nb) {
		return xaAirListToVec(xaRevPrepend(acc, reverse(extra)))
	} else {
		nbk := alGet(hmap, i)
		return xaAirPwfAssemble(
			bv,
			alWrap((i + 1)),
			nb,
			hmap,
			extra,
			alCons(func() any { if (nbk == nil) { return alVecRef(bv, i) }; return nbk }(), acc),
		)
	}
}

// Both proof walks: the first with cycle headers as barriers, then, when it met a cycle header that may carry proofs,
// the second seeded with the first walk's exits and flag-name memo (its own flag records start empty) and given the
// dominance data its header joins need. Returns `(exits fl hdrs)`.
func xaAirPwfWalks(rr any, blocks any, preds any, irr any, wsite any, fl0 any) any {
	w1 := xaAirPwfWalk(
		alHead(rr),
		blocks,
		preds,
		irr,
		alTail(rr),
		wsite,
		map[any]any{},
		fl0,
		nil,
		map[any]any{},
	)
	if (alLen(nth(2, w1)) == 0) {
		return w1
	} else {
		fl1 := nth(1, w1)
		return xaAirPwfWalk(
			alHead(rr),
			blocks,
			preds,
			irr,
			alTail(rr),
			wsite,
			nth(0, w1),
			[]any{nth(0, fl1), nil, nth(2, fl1), nth(3, fl1), nth(4, fl1)},
			xaAirPwfDomInfo(rr, blocks, alLen(blocks), preds),
			map[any]any{},
		)
	}
}

// Flag records `recs` with every forwarded incoming flag that no record of `names` defines replaced by 0 (a
// first-walk flag that the second walk did not recreate; a 0 always runs the checks).
func xaAirPwfSanitize(recs any, names any, acc any) any {
	if (recs == nil) {
		return reverse(acc)
	} else {
		r := alHead(recs)
		return xaAirPwfSanitize(
			alTail(recs),
			names,
			alCons([]any{nth(0, r), nth(1, r), nth(2, r), xaAirPwfSanitizeArgs(nth(3, r), names, nil)}, acc),
		)
	}
}

// Edge arguments `args` of one flag record with undefined incoming flags replaced by 0.
func xaAirPwfSanitizeArgs(args any, names any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		o := alTail(alHead(args))
		return xaAirPwfSanitizeArgs(
			alTail(args),
			names,
			alCons(func() any { if (alEq(xaAirVOpTag(o), alSym("var")) && (!(alHas(names, xaAirVOpArg1(o))))) { return alCons(alHead(alHead(args)), []any{alSym("imm-i"), 0}) }; return alHead(args) }(), acc),
		)
	}
}

// Run the pass on a function that has at least one ownership probe: sites, proof walks, decisions, needed flags and
// the rewrite (followed by the CFG cleanup when a proof made a site's checks unreachable).
func xaAirPwfRun(fn any, blocks any, nb any) any {
	blkidx := xaAirFnBlkidx(fn)
	cfg := xaAirPwfCfg(blocks, 0, nb, blkidx, map[any]any{}, map[any]any{})
	preds := alHead(cfg)
	defs := xaAirPwfDefs(blocks, 0, nb, nil, 0, map[any]any{})
	uses := xaAirPwfUses(blocks, 0, nb, map[any]any{})
	sites := xaAirPwfSites(blocks, 0, nb, preds, defs, uses, blkidx, nil)
	rr := func() any { if (sites == nil) { return nil }; return xaAirOptBlksRpo(blocks, blkidx) }()
	wr := func() any {
		if (sites == nil) {
			return nil
		} else {
			return xaAirPwfWalks(
				rr,
				blocks,
				preds,
				alTail(cfg),
				xaAirPwfWsite(sites, map[any]any{}),
				[]any{0, nil, xaAirFnValtbl(fn), blkidx, map[any]any{}},
			)
		}
	}()
	decs := func() any { if (wr == nil) { return nil }; return xaAirPwfDecide(sites, nth(0, wr), nil) }()
	if (decs == nil) {
		return fn
	} else {
		fl := nth(1, wr)
		fm := xaAirPwfFlagMap(nth(1, fl), map[any]any{})
		recs := xaAirPwfSanitize(nth(1, fl), fm, nil)
		need := xaAirPwfNeed(xaAirPwfDecFlags(decs, nil), xaAirPwfFlagMap(recs, map[any]any{}), map[any]any{})
		bv := xaAirListToVec(
			xaAirPwfRwBlocks(
				blocks,
				0,
				nb,
				blkidx,
				xaAirPwfBflags(recs, need, map[any]any{}),
				nth(2, wr),
				nil,
			),
		)
		sr := xaAirPwfRwSites(decs, bv, uses, fl, map[any]any{}, nil, nb)
		fn1 := xaAirOptRebuildFn(fn, xaAirPwfAssemble(bv, 0, nb, nth(1, sr), nth(2, sr), nil))
		if alTruthy(xaAirPwfAnyElimP(decs)) {
			return xaAirOptLCfgDce(fn1)
		} else {
			return fn1
		}
	}
}

// True when some decision is a proof t (a site whose checks the rewrite bypasses entirely).
func xaAirPwfAnyElimP(decs any) any {
	if (decs == nil) {
		return nil
	} else if alEq(alTail(alHead(decs)), true) {
		return true
	} else {
		return xaAirPwfAnyElimP(alTail(decs))
	}
}

// Thread writable-container proofs between the chained inline FBIP updates of AIR-L function `fn` (see the module
// header). A function without an ownership probe is returned unchanged after one cheap scan. When the entry block
// heads a loop (a self tail call whose parameter guards all folded away), the walks run on a copy with a fresh
// parameter-passing entry block in front (xa-air-opt-licm-entry-pre), so the old entry can take flag parameters;
// the copy is kept only when the pass rewrote something.
func xaAirOptPwfFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	if ((nb < 4) || (!(alTruthy(xaAirPwfAnyProbeP(blocks, 0, nb))))) {
		return fn
	} else if (!(alTruthy(xaAirPwfEntryLoopP(blocks, 0, nb, xaAirBlkName(alVecRef(blocks, 0)))))) {
		return xaAirPwfRun(fn, blocks, nb)
	} else {
		fn1 := xaAirOptRebuildFn(
			fn,
			xaAirListToVec(
				xaAirOptLicmEntryPre(
					xaAirOptLicmVecToList(blocks, alWrap((nb - 1)), nil),
					nil,
					xaAirFnBlkidx(fn),
					xaAirFnValtbl(fn),
				),
			),
		)
		b1 := xaAirFnBlocks(fn1)
		fn2 := xaAirPwfRun(fn1, b1, alLen(b1))
		if alEq(fn2, fn1) {
			return fn
		} else {
			return fn2
		}
	}
}

// True when the terminator of some block of `b..nb-1` names the entry block `ename` (a loop through the entry).
func xaAirPwfEntryLoopP(blocks any, b any, nb any, ename any) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(func() any {
		term := xaAirBlkTerm(alVecRef(blocks, b))
		return alAnd((!(term == nil)), func() any { return xaAirPwfNamesBlkP(xaAirTermArgs(term), ename) })
	}()) {
		return true
	} else {
		return xaAirPwfEntryLoopP(blocks, alWrap((b + 1)), nb, ename)
	}
}

// True when some `blk-ref` operand of `ops` names the block `bname`.
func xaAirPwfNamesBlkP(ops any, bname any) any {
	if (ops == nil) {
		return nil
	} else if (pairp(alHead(ops)) &&
		alEq(xaAirVOpTag(alHead(ops)), alSym("blk-ref")) &&
		alEqual(xaAirVOpArg1(alHead(ops)), bname)) {
		return true
	} else {
		return xaAirPwfNamesBlkP(alTail(ops), bname)
	}
}

// `(cm . dead)` over the blocks `b..nb-1`: `cm` maps each block name with `pwfc-` flags to the set of their parameter
// indices, `dead` is the set of those flag names.
func xaAirPwfCarryMap(blocks any, b any, nb any, cm any, dead any) any {
	if (b >= nb) {
		return alCons(cm, dead)
	} else {
		blk := alVecRef(blocks, b)
		names := xaAirPwfCarryNames(xaAirBlkAttrs(blk), map[any]any{})
		if (alLen(names) == 0) {
			return xaAirPwfCarryMap(blocks, alWrap((b + 1)), nb, cm, dead)
		} else {
			return xaAirPwfCarryMap(
				blocks,
				alWrap((b + 1)),
				nb,
				alPut(cm, xaAirBlkName(blk), xaAirPwfCarryIdx(xaAirBlkParams(blk), 0, names, map[any]any{})),
				xaAirPwfCarryAdd(mapKeys(names), dead),
			)
		}
	}
}

// Set `dead` with the names of `ns` added.
func xaAirPwfCarryAdd(ns any, dead any) any {
	if (ns == nil) {
		return dead
	} else {
		return xaAirPwfCarryAdd(alTail(ns), alPut(dead, alHead(ns), true))
	}
}

// Set of the flag names that the `pwfc-` attributes of `attrs` name.
func xaAirPwfCarryNames(attrs any, acc any) any {
	if (attrs == nil) {
		return acc
	} else if (stringp(alHead(attrs)) && alTruthy(stringEqAt(alHead(attrs), 0, "pwfc-"))) {
		return xaAirPwfCarryNames(
			alTail(attrs),
			alPut(acc, alSub(alHead(attrs), 5, alLen(alHead(attrs))), true),
		)
	} else {
		return xaAirPwfCarryNames(alTail(attrs), acc)
	}
}

// Set of the indices (from `j`) of the parameters of `params` named in `names`.
func xaAirPwfCarryIdx(params any, j any, names any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		return xaAirPwfCarryIdx(
			alTail(params),
			alWrap((j + 1)),
			names,
			func() any { if alHas(names, xaAirVParamName(alHead(params))) { return alPut(acc, j, true) }; return acc }(),
		)
	}
}

// The elements of `xs` (from index `j`) whose indices are not in the set `ix`.
func xaAirPwfDropIdx(xs any, j any, ix any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaAirPwfDropIdx(
			alTail(xs),
			alWrap((j + 1)),
			ix,
			func() any { if alHas(ix, j) { return acc }; return alCons(alHead(xs), acc) }(),
		)
	}
}

// Terminator operands `targs` with the flag arguments of every edge into a flagged header (`cm`) dropped.
func xaAirPwfUncarryTargs(targs any, cm any, acc any) any {
	if (targs == nil) {
		return reverse(acc)
	} else {
		o := alHead(targs)
		ix := func() any { if (pairp(o) && alEq(xaAirVOpTag(o), alSym("blk-ref"))) { return alGet(cm, xaAirVOpArg1(o)) }; return nil }()
		return xaAirPwfUncarryTargs(
			alTail(targs),
			cm,
			alCons(func() any { if (ix == nil) { return o }; return []any{alSym("blk-ref"), xaAirVOpArg1(o), xaAirPwfDropIdx(xaAirVOpArg2(o), 0, ix, nil)} }(), acc),
		)
	}
}

// Instructions of a block whose terminator `br c T F` tests `c = (l.eq 0 0)`, a revoked flag's site test: the
// test's definition dropped when it is `c`'s only use, else unchanged (`(insts . jump-p)`).
func xaAirPwfUncarryTest(insts any, term any, uses any) any {
	n := xaAirVNinsts(insts)
	last := func() any { if (n > 0) { return xaAirVInstAt(insts, alWrap((n - 1))) }; return nil }()
	targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	c := func() any { if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "br") && (xaListLen(targs) == 3)) { return xaAirPwfVar(alHead(targs)) }; return nil }()
	largs := func() any { if (last == nil) { return nil }; return xaAirInstArgs(last) }()
	if ((!(c == nil)) &&
		alEqual(xaAirPwfDst(last), c) &&
		alEqual(xaAirPwfOp(last), "l.eq") &&
		alEqual(alGet(uses, c), 1) &&
		(xaListLen(largs) == 2) &&
		alTruthy(xaAirPwfImmP(nth(0, largs), 0)) &&
		alTruthy(xaAirPwfImmP(nth(1, largs), 0))) {
		return alCons(xaAirPwfTake(insts, 0, alWrap((n - 1)), nil, nil), true)
	} else {
		return alCons(insts, nil)
	}
}

// The blocks `b..nb-1` of `bv` (flag substitution already applied) without the flag parameters of the headers in
// `cm`, without their in-edge flag arguments, and with each site test on a revoked flag folded to a jump to its
// check block, as a list.
func xaAirPwfUncarryBlocks(bv any, b any, nb any, cm any, uses any, acc any) any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		blk := alVecRef(bv, b)
		term := xaAirBlkTerm(blk)
		ix := alGet(cm, xaAirBlkName(blk))
		tr := xaAirPwfUncarryTest(xaAirBlkInsts(blk), term, uses)
		nterm := func() any {
			if (term == nil) {
				return term
			} else if alTruthy(alTail(tr)) {
				return xaAirMkTerm("jump", []any{nth(1, xaAirTermArgs(term))}, xaAirTermSrc(term), nil)
			} else {
				return xaAirMkTerm(
					xaAirTermOp(term),
					xaAirPwfUncarryTargs(xaAirTermArgs(term), cm, nil),
					xaAirTermSrc(term),
					xaAirTermAttrs(term),
				)
			}
		}()
		return xaAirPwfUncarryBlocks(
			bv,
			alWrap((b + 1)),
			nb,
			cm,
			uses,
			alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				func() any { if (ix == nil) { return xaAirBlkParams(blk) }; return xaAirPwfDropIdx(xaAirBlkParams(blk), 0, ix, nil) }(),
				alHead(tr),
				nterm,
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Substitution map that replaces each flag name of `ns` by the immediate 0.
func xaAirPwfZeroSubst(ns any, m any) any {
	if (ns == nil) {
		return m
	} else {
		return xaAirPwfZeroSubst(alTail(ns), alPut(m, alHead(ns), []any{alSym("imm-i"), 0}))
	}
}

// Revoke every loop-carried writable flag of AIR-L function `fn`: the `pwfc-` flag parameters of each cycle header
// are removed with their edge arguments, every use becomes 0 and each site test on one jumps to its full checks,
// which then run on every iteration. The ACR pass calls this before it puts a preemption poll, a GC safepoint that
// may move or retire a container, at every cycle header.
func xaAirPwfUncarryFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	cd := xaAirPwfCarryMap(blocks, 0, nb, map[any]any{}, map[any]any{})
	if (alLen(alHead(cd)) == 0) {
		return fn
	} else {
		bv := xaAirOptApplySubstBlks(
			blocks,
			0,
			nb,
			xaAirPwfZeroSubst(mapKeys(alTail(cd)), map[any]any{}),
			nil,
		)
		uses := xaAirPwfUses(bv, 0, nb, map[any]any{})
		return xaAirOptRebuildFn(fn, xaAirListToVec(xaAirPwfUncarryBlocks(bv, 0, nb, alHead(cd), uses, nil)))
	}
}

// True when AIR-H instruction `ins` is a freeze site (a call of `rt_fbip_strbuf_to_str` on one variable).
func xaAirSbfSiteP(ins any) any {
	args := xaAirInstArgs(ins)
	return (alEqual(xaAirPwfOp(ins), "call.rt") &&
		(xaListLen(args) == 2) &&
		alEqual(xaAirVCalleeName(args), "rt_fbip_strbuf_to_str") &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("var")))
}

// True when some instruction of the blocks `b..nb-1` (from instruction `i` of block `b`) is a freeze site.
func xaAirSbfAnyP(blocks any, b any, nb any, i any) any {
	if (b >= nb) {
		return nil
	} else if (i >= xaAirVNinsts(xaAirBlkInsts(alVecRef(blocks, b)))) {
		return xaAirSbfAnyP(blocks, alWrap((b + 1)), nb, 0)
	} else if alTruthy(xaAirSbfSiteP(xaAirVInstAt(xaAirBlkInsts(alVecRef(blocks, b)), i))) {
		return true
	} else {
		return xaAirSbfAnyP(blocks, b, nb, alWrap((i + 1)))
	}
}

// Operands whose value instruction `ins` may return: the operand of a check, a refinement or a copy, both arms of a
// select, and the builder of a builder routine (an append or clear returns its builder when it reuses it in place;
// `strbuf-new` takes a capacity, not a builder, and always returns a fresh one).
func xaAirSbfAliasOps(ins any) any {
	op := xaAirPwfOp(ins)
	args := xaAirInstArgs(ins)
	rtn := func() any { if (alEqual(op, "call.rt") && pairp(alTail(args))) { return xaAirVCalleeName(args) }; return nil }()
	if (alEqual(op, "h.check") || alEqual(op, "h.refine") || alEqual(op, "l.copy")) {
		return args
	} else if (alEqual(op, "h.select") || alEqual(op, "l.select")) {
		return alTail(args)
	} else if ((!(rtn == nil)) && (!(alEqual(rtn, "rt_b_strbuf_new"))) && alTruthy(xaWordStrbufRtP(rtn))) {
		return []any{nth(1, args)}
	} else {
		return nil
	}
}

// True when the SSA name `m` is a variable operand of `ops` (at any depth).
func xaAirSbfNamesP(m any, ops any) any {
	return xaAirSbfInP(m, xaAirSbfVars(ops, nil))
}

// True when `m` is an element of the list `xs`.
func xaAirSbfInP(m any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), m) {
		return true
	} else {
		return xaAirSbfInP(m, alTail(xs))
	}
}

// Key of parameter `j` of block `b` in the incoming-argument map.
func xaAirSbfPkey(b any, j any) any {
	return alCat(alStr(b), alCat(" ", alStr(j)))
}

// Map `m` with use record `u` added to the list of SSA name `n`.
func xaAirSbfAdd(m any, n any, u any) any {
	old := alGet(m, n)
	return alPut(m, n, alCons(u, func() any { if (old == nil) { return nil }; return old }()))
}

// True when operand worklist `stk` contains a block reference at any depth.
func xaAirSbfBlkrefP(stk any) any {
	if (stk == nil) {
		return nil
	} else if (!pairp(alHead(stk))) {
		return xaAirSbfBlkrefP(alTail(stk))
	} else if alEq(alHead(alHead(stk)), alSym("blk-ref")) {
		return true
	} else {
		return xaAirSbfBlkrefP(xaAppendFast(alHead(stk), alTail(stk)))
	}
}

// Use records `(b pos kind x)` of every `var` (at any depth) of operand worklist `stk` into map `m`.
func xaAirSbfUseStk(stk any, b any, pos any, kind any, x any, m any) any {
	if (stk == nil) {
		return m
	} else {
		o := alHead(stk)
		if (!pairp(o)) {
			return xaAirSbfUseStk(alTail(stk), b, pos, kind, x, m)
		} else if (alEq(alHead(o), alSym("var")) && pairp(alTail(o))) {
			return xaAirSbfUseStk(alTail(stk), b, pos, kind, x, xaAirSbfAdd(m, nth(1, o), []any{b, pos, kind, x}))
		} else {
			return xaAirSbfUseStk(xaAppendFast(o, alTail(stk)), b, pos, kind, x, m)
		}
	}
}

// Variable names (at any depth) of operand worklist `stk`, consed onto `acc`.
func xaAirSbfVars(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		o := alHead(stk)
		if (!pairp(o)) {
			return xaAirSbfVars(alTail(stk), acc)
		} else if (alEq(alHead(o), alSym("var")) && pairp(alTail(o))) {
			return xaAirSbfVars(alTail(stk), alCons(nth(1, o), acc))
		} else {
			return xaAirSbfVars(xaAppendFast(o, alTail(stk)), acc)
		}
	}
}

// Scan state `(defs uses pin)` with the arguments `args` (from index `j`) of an edge into block index `tg`: each
// variable gets an 'arg use `(tg . j)` and joins the incoming list of that parameter.
func xaAirSbfArgUses(args any, j any, tg any, b any, pos any, sc any) any {
	if (args == nil) {
		return sc
	} else {
		a := alHead(args)
		return xaAirSbfArgUses(
			alTail(args),
			alWrap((j + 1)),
			tg,
			b,
			pos,
			func() any {
				if alEq(xaAirVOpTag(a), alSym("var")) {
					return []any{
						nth(0, sc),
						xaAirSbfAdd(nth(1, sc), xaAirVOpArg1(a), []any{b, pos, alSym("arg"), alCons(tg, j)}),
						xaAirSbfAdd(nth(2, sc), xaAirSbfPkey(tg, j), xaAirVOpArg1(a)),
					}
				} else {
					return sc
				}
			}(),
		)
	}
}

// Scan state with the terminator operands `targs` of block `b`: jump and br targets bind arguments, and any other
// operand is an opaque use.
func xaAirSbfTermUses(targs any, b any, pos any, blkidx any, sc any) any {
	if (targs == nil) {
		return sc
	} else {
		o := alHead(targs)
		tg := func() any { if (pairp(o) && alEq(xaAirVOpTag(o), alSym("blk-ref"))) { return alGet(blkidx, xaAirVOpArg1(o)) }; return nil }()
		return xaAirSbfTermUses(
			alTail(targs),
			b,
			pos,
			blkidx,
			func() any {
				if (tg == nil) {
					return []any{
						nth(0, sc),
						xaAirSbfUseStk([]any{o}, b, pos, alSym("opaque"), nil, nth(1, sc)),
						nth(2, sc),
					}
				} else {
					return xaAirSbfArgUses(xaAirVOpArg2(o), 0, tg, b, pos, sc)
				}
			}(),
		)
	}
}

// Definition records `(b -1 nil j)` of the parameters `ps` (from index `j`) of block `b` into map `m`.
func xaAirSbfParamDefs(ps any, j any, b any, m any) any {
	if (ps == nil) {
		return m
	} else {
		return xaAirSbfParamDefs(
			alTail(ps),
			alWrap((j + 1)),
			b,
			alPut(m, xaAirVParamName(alHead(ps)), []any{b, -1, nil, j}),
		)
	}
}

// Scan state with the instructions `i..n-1` of block `b`: definitions `(b i ins)` and their operand uses ('inst,
// or 'opaque for an instruction that names a block).
func xaAirSbfScanInsts(insts any, i any, n any, b any, sc any) any {
	if (i >= n) {
		return sc
	} else {
		ins := xaAirVInstAt(insts, i)
		args := xaAirInstArgs(ins)
		d := xaAirPwfDst(ins)
		return xaAirSbfScanInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			[]any{
				func() any { if (d == nil) { return nth(0, sc) }; return alPut(nth(0, sc), d, []any{b, i, ins}) }(),
				xaAirSbfUseStk(
					args,
					b,
					i,
					func() any { if alTruthy(xaAirSbfBlkrefP(args)) { return alSym("opaque") }; return alSym("inst") }(),
					ins,
					nth(1, sc),
				),
				nth(2, sc),
			},
		)
	}
}

// Scan state `(defs uses pin)` of the blocks `b..nb-1`; terminator uses sit at position `ninsts`.
func xaAirSbfScan(blocks any, b any, nb any, blkidx any, sc any) any {
	if (b >= nb) {
		return sc
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		n := xaAirVNinsts(insts)
		sc1 := xaAirSbfScanInsts(
			insts,
			0,
			n,
			b,
			[]any{xaAirSbfParamDefs(xaAirBlkParams(blk), 0, b, nth(0, sc)), nth(1, sc), nth(2, sc)},
		)
		term := xaAirBlkTerm(blk)
		return xaAirSbfScan(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			func() any { if (term == nil) { return sc1 }; return xaAirSbfTermUses(xaAirTermArgs(term), b, n, blkidx, sc1) }(),
		)
	}
}

// Names the definition record `d` aliases: the alias operands of its instruction (xa-air-sbf-alias-ops), or every
// argument passed to a block parameter.
func xaAirSbfDefLinks(d any, pin any) any {
	if (d == nil) {
		return nil
	} else if (nth(1, d) == -1) {
		return alGet(pin, xaAirSbfPkey(nth(0, d), nth(3, d)))
	} else {
		return xaAirSbfVars(xaAirSbfAliasOps(nth(2, d)), nil)
	}
}

// Names the use records `us` of the SSA name `m` alias (the destination of an instruction that may return `m`, the
// parameter a block argument binds), consed onto `acc`.
func xaAirSbfUseLinks(m any, us any, blocks any, acc any) any {
	if (us == nil) {
		return acc
	} else {
		u := alHead(us)
		k := nth(2, u)
		p := func() any { if alEq(k, alSym("arg")) { return nth(alTail(nth(3, u)), xaAirBlkParams(alVecRef(blocks, alHead(nth(3, u))))) }; return nil }()
		nm := func() any {
			if alEq(k, alSym("arg")) {
				if (p == nil) {
					return nil
				} else {
					return xaAirVParamName(p)
				}
			} else if (alEq(k, alSym("inst")) && alTruthy(xaAirSbfNamesP(m, xaAirSbfAliasOps(nth(3, u))))) {
				return xaAirPwfDst(nth(3, u))
			} else {
				return nil
			}
		}()
		return xaAirSbfUseLinks(
			m,
			alTail(us),
			blocks,
			func() any { if (nm == nil) { return acc }; return alCons(nm, acc) }(),
		)
	}
}

// Class `cls` (name -> t) closed over the worklist `wl` (see xa-air-sbf-def-links and xa-air-sbf-use-links).
func xaAirSbfClass(wl any, cls any, defs any, uses any, pin any, blocks any) any {
	if (wl == nil) {
		return cls
	} else if alHas(cls, alHead(wl)) {
		return xaAirSbfClass(alTail(wl), cls, defs, uses, pin, blocks)
	} else {
		m := alHead(wl)
		return xaAirSbfClass(
			xaAppendFast(
				xaAirSbfDefLinks(alGet(defs, m), pin),
				xaAirSbfUseLinks(m, alGet(uses, m), blocks, alTail(wl)),
			),
			alPut(cls, m, true),
			defs,
			uses,
			pin,
			blocks,
		)
	}
}

// True when every occurrence of SSA name `m` among call arguments `xs` (starting at 0-based index `j`) sits in a
// direct `(var m)` operand whose bit is set in borrow mask `bm` (guaranteed non-escaping by `xa_comp_borrow.aln`).
func xaAirSbfBorrowArgsOkP(m any, xs any, j any, bm any) any {
	if (xs == nil) {
		return true
	} else {
		a := alHead(xs)
		if (pairp(a) && alEq(alHead(a), alSym("var")) && pairp(alTail(a)) && (alTail(alTail(a)) == nil)) {
			if alEqual(nth(1, a), m) {
				return alAnd(
					(j < 60),
					func() any {
						return alAnd(
							(!((bm & alWrap(alShl(1, j))) == 0)),
							func() any {
								return xaAirSbfBorrowArgsOkP(m, alTail(xs), alWrap((j + 1)), bm)
							},
						)
					},
				)
			} else {
				return xaAirSbfBorrowArgsOkP(m, alTail(xs), alWrap((j + 1)), bm)
			}
		} else if alTruthy(xaAirSbfNamesP(m, []any{a})) {
			return nil
		} else {
			return xaAirSbfBorrowArgsOkP(m, alTail(xs), alWrap((j + 1)), bm)
		}
	}
}

// True when `ins` is a direct `call` carrying a verified `(attr bmask B)` and every occurrence of `m` in its
// operands is lent to a proven `&` borrow slot (never a non-borrowing sibling argument or callee).
func xaAirSbfBorrowCallP(m any, ins any) any {
	if (!(alEqual(xaAirPwfOp(ins), "call"))) {
		return nil
	} else {
		bh := xaAirVGetAttr(xaAirInstAttrs(ins), "bmask")
		args := xaAirInstArgs(ins)
		return alAnd(
			pairp(bh),
			func() any {
				return alAnd(
					numberp(alTail(bh)),
					func() any {
						return alAnd(
							(alTail(bh) > 0),
							func() any {
								return alAnd(
									pairp(args),
									func() any {
										return alAnd(
											(!(alTruthy(xaAirSbfNamesP(m, []any{alHead(args)})))),
											func() any {
												return xaAirSbfBorrowArgsOkP(m, alTail(args), 0, alTail(bh))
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

// True when the use record `u` of the class member `m` neither extends the class (a block argument, an alias
// operand) nor only reads its value (the builder length, predicate, both to-str calls, identity/nil tests, or a
// verified `&` borrow slot of a direct `call`).
func xaAirSbfEscapeP(m any, u any) any {
	k := nth(2, u)
	if alEq(k, alSym("arg")) {
		return nil
	} else if (!(alEq(k, alSym("inst")))) {
		return true
	} else {
		ins := nth(3, u)
		op := xaAirPwfOp(ins)
		rtn := func() any { if alEqual(op, "call.rt") { return xaAirVCalleeName(xaAirInstArgs(ins)) }; return nil }()
		return (!(alTruthy(xaAirSbfNamesP(m, xaAirSbfAliasOps(ins))) ||
			alEqual(op, "h.is") ||
			alEqual(op, "h.eq") ||
			alEqual(op, "h.null") ||
			alEqual(rtn, "rt_b_strbuf_len") ||
			alEqual(rtn, "rt_b_strbufp") ||
			alEqual(rtn, "rt_b_strbuf_to_str") ||
			alEqual(rtn, "rt_fbip_strbuf_to_str") ||
			alTruthy(xaAirSbfBorrowCallP(m, ins))))
	}
}

// True when some use record of `us` (the uses of class member `m`) escapes.
func xaAirSbfAnyEscapeP(m any, us any) any {
	if (us == nil) {
		return nil
	} else if alTruthy(xaAirSbfEscapeP(m, alHead(us))) {
		return true
	} else {
		return xaAirSbfAnyEscapeP(m, alTail(us))
	}
}

// True when some use record of `us` lies in block `x` after position `pos` (-2: anywhere in the block).
func xaAirSbfUseInP(us any, x any, pos any) any {
	if (us == nil) {
		return nil
	} else if ((nth(0, alHead(us)) == x) && (nth(1, alHead(us)) > pos)) {
		return true
	} else {
		return xaAirSbfUseInP(alTail(us), x, pos)
	}
}

// Block indices of `xs` not in the set `seen`, consed onto `acc`.
func xaAirSbfUnseen(xs any, seen any, acc any) any {
	if (xs == nil) {
		return acc
	} else if alHas(seen, alHead(xs)) {
		return xaAirSbfUnseen(alTail(xs), seen, acc)
	} else {
		return xaAirSbfUnseen(alTail(xs), alPut(seen, alHead(xs), true), alCons(alHead(xs), acc))
	}
}

// Set `seen` with the block indices of `xs` added.
func xaAirSbfMark(xs any, seen any) any {
	if (xs == nil) {
		return seen
	} else {
		return xaAirSbfMark(alTail(xs), alPut(seen, alHead(xs), true))
	}
}

// True when a use of `us` is reachable along the blocks of worklist `wl` before the path enters block `db` (the
// value's definition block, nil when unknown); `seen` holds the blocks already queued.
func xaAirSbfReachP(wl any, db any, us any, succ any, seen any) any {
	if (wl == nil) {
		return nil
	} else {
		x := alHead(wl)
		if ((!(db == nil)) && (x == db)) {
			return xaAirSbfReachP(alTail(wl), db, us, succ, seen)
		} else if alTruthy(xaAirSbfUseInP(us, x, -2)) {
			return true
		} else {
			nx := xaAirSbfUnseen(alGet(succ, x), seen, nil)
			return xaAirSbfReachP(xaAppendFast(nx, alTail(wl)), db, us, succ, xaAirSbfMark(nx, seen))
		}
	}
}

// True when class member `m` may be used after the freeze site at instruction `si` of block `sb`: a later use in
// that block (unless `m` is only defined there after the site), or a use reachable from the block's successors.
func xaAirSbfLiveAfterP(m any, sb any, si any, defs any, uses any, succ any) any {
	d := alGet(defs, m)
	db := func() any { if (d == nil) { return nil }; return nth(0, d) }()
	us := alGet(uses, m)
	if ((!(db == nil)) && (db == sb) && (nth(1, d) > si)) {
		return nil
	} else if alTruthy(xaAirSbfUseInP(us, sb, si)) {
		return true
	} else {
		s0 := alGet(succ, sb)
		return xaAirSbfReachP(s0, db, us, succ, xaAirSbfMark(s0, map[any]any{}))
	}
}

// True when no member of `ms` escapes or is live after the freeze site at instruction `i` of block `b`.
func xaAirSbfMembersOkP(ms any, b any, i any, defs any, uses any, succ any) any {
	if (ms == nil) {
		return true
	} else if alTruthy(xaAirSbfAnyEscapeP(alHead(ms), alGet(uses, alHead(ms)))) {
		return nil
	} else if alTruthy(xaAirSbfLiveAfterP(alHead(ms), b, i, defs, uses, succ)) {
		return nil
	} else {
		return xaAirSbfMembersOkP(alTail(ms), b, i, defs, uses, succ)
	}
}

// Successor map (block index -> list) of the blocks `b..nb-1`: every block an instruction or the terminator names,
// plus each handler block of `hl` (an exception may reach a handler from anywhere).
func xaAirSbfSucc(blocks any, b any, nb any, blkidx any, hl any, m any) any {
	if (b >= nb) {
		return m
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		r0 := xaAirPwfIrrInsts(insts, 0, xaAirVNinsts(insts), blkidx, map[any]any{})
		r1 := func() any { if (term == nil) { return r0 }; return xaAirPwfIrrStk(xaAirTermArgs(term), blkidx, r0) }()
		return xaAirSbfSucc(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			hl,
			alPut(m, b, xaAppendFast(hl, mapKeys(r1))),
		)
	}
}

// Indices of the handler blocks of `b..nb-1`, consed onto `acc`.
func xaAirSbfHandlers(blocks any, b any, nb any, acc any) any {
	if (b >= nb) {
		return acc
	} else if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(alVecRef(blocks, b)), "handler")) {
		return xaAirSbfHandlers(blocks, alWrap((b + 1)), nb, alCons(b, acc))
	} else {
		return xaAirSbfHandlers(blocks, alWrap((b + 1)), nb, acc)
	}
}

// Demoted site set ("b i" -> t) of the freeze sites among the instructions of the blocks `b..nb-1` (from
// instruction `i`) that fail xa-air-sbf-members-ok-p.
func xaAirSbfDemote(blocks any, b any, nb any, i any, sc any, succ any, dem any) any {
	if (b >= nb) {
		return dem
	} else if (i >= xaAirVNinsts(xaAirBlkInsts(alVecRef(blocks, b)))) {
		return xaAirSbfDemote(blocks, alWrap((b + 1)), nb, 0, sc, succ, dem)
	} else {
		ins := xaAirVInstAt(xaAirBlkInsts(alVecRef(blocks, b)), i)
		return xaAirSbfDemote(
			blocks,
			b,
			nb,
			alWrap((i + 1)),
			sc,
			succ,
			func() any {
				if (alTruthy(xaAirSbfSiteP(ins)) &&
					(!(alTruthy(xaAirSbfMembersOkP(
						mapKeys(
							xaAirSbfClass(
								[]any{xaAirVOpArg1(nth(1, xaAirInstArgs(ins)))},
								map[any]any{},
								nth(0, sc),
								nth(1, sc),
								nth(2, sc),
								blocks,
							),
						),
						b,
						i,
						nth(0, sc),
						nth(1, sc),
						succ,
					))))) {
					return alPut(dem, xaAirSbfPkey(b, i), true)
				} else {
					return dem
				}
			}(),
		)
	}
}

// The instructions `i..n-1` of block `b` (list `acc` reversed in front) with every demoted site calling the copying
// `rt_b_strbuf_to_str`, as a vector.
func xaAirSbfRwInsts(insts any, i any, n any, b any, dem any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := xaAirVInstAt(insts, i)
		return xaAirSbfRwInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			dem,
			alCons(func() any {
				if alHas(dem, xaAirSbfPkey(b, i)) {
					return xaAirMkInst(
						xaAirInstDsts(ins),
						xaAirInstOp(ins),
						alCons([]any{alSym("imm-sym"), "rt_b_strbuf_to_str"}, alTail(xaAirInstArgs(ins))),
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						xaAirInstAttrs(ins),
					)
				} else {
					return ins
				}
			}(), acc),
		)
	}
}

// The blocks `b..nb-1` with their demoted sites rewritten (xa-air-sbf-rw-insts), as a list.
func xaAirSbfRwBlocks(blocks any, b any, nb any, dem any, acc any) any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		return xaAirSbfRwBlocks(
			blocks,
			alWrap((b + 1)),
			nb,
			dem,
			alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				xaAirSbfRwInsts(insts, 0, xaAirVNinsts(insts), b, dem, nil),
				xaAirBlkTerm(blk),
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Check every freeze site of AIR-H function `fn` (see the section header): a site that fails calls the copying
// `rt_b_strbuf_to_str` instead. A function without a site is returned unchanged after one scan.
func xaAirSbfFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	if (!(alTruthy(xaAirSbfAnyP(blocks, 0, nb, 0)))) {
		return fn
	} else {
		blkidx := xaAirFnBlkidx(fn)
		sc := xaAirSbfScan(blocks, 0, nb, blkidx, []any{map[any]any{}, map[any]any{}, map[any]any{}})
		succ := xaAirSbfSucc(blocks, 0, nb, blkidx, xaAirSbfHandlers(blocks, 0, nb, nil), map[any]any{})
		dem := xaAirSbfDemote(blocks, 0, nb, 0, sc, succ, map[any]any{})
		if (alLen(dem) == 0) {
			return fn
		} else {
			return xaAirOptRebuildFn(fn, xaAirListToVec(xaAirSbfRwBlocks(blocks, 0, nb, dem, nil)))
		}
	}
}

