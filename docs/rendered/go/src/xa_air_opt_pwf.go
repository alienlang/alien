// [Alien pure view (go) | 72 fns, 0 structs | 0 effectful]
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
// ever added on edges, so the walk can stop there).
func xaAirPwfXfer(insts any, i any, n any, st any) any {
	if (i >= n) {
		return st
	} else if alTruthy(xaAirPwfSafeInstP(xaAirVInstAt(insts, i))) {
		return xaAirPwfXfer(insts, alWrap((i + 1)), n, st)
	} else {
		return map[any]any{}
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

// Fresh name `pfx<n>` unused by the function's value table and block index; `fl` is `(n flags valtbl blkidx)`.
// Returns `(name . fl)`.
func xaAirPwfFresh(pfx any, fl any) any {
	nm := alCat(pfx, alStr(nth(0, fl)))
	fl1 := []any{alWrap((nth(0, fl) + 1)), nth(1, fl), nth(2, fl), nth(3, fl)}
	if ((!(alGet(nth(2, fl), nm) == nil)) || (!(alGet(nth(3, fl), nm) == nil))) {
		return xaAirPwfFresh(pfx, fl1)
	} else {
		return alCons(nm, fl1)
	}
}

// Proofs of the parameters `params` (from index `j`) of join `b` added to `st`, creating flags as needed: `(st . fl)`.
func xaAirPwfJoinParams(b any, params any, j any, es any, sts any, st any, fl any) any {
	if (params == nil) {
		return alCons(st, fl)
	} else {
		q := alHead(params)
		mode := func() any { if alEqual(alStr(xaAirVParamType(q)), "val") { return xaAirPwfParamMode(es, sts, j, nil, true, nil) }; return nil }()
		if (mode == nil) {
			return xaAirPwfJoinParams(b, alTail(params), alWrap((j + 1)), es, sts, st, fl)
		} else if alEq(alHead(mode), alSym("yes")) {
			return xaAirPwfJoinParams(
				b,
				alTail(params),
				alWrap((j + 1)),
				es,
				sts,
				alPut(st, xaAirVParamName(q), alCons(nth(1, mode), true)),
				fl,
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
			)
		}
	}
}

// New flag for join value `j` (parameter index or SSA name) of block `b` in mode `mode`: `(name . fl)`.
func xaAirPwfNewFlag(b any, j any, mode any, es any, sts any, fl any) any {
	nr := xaAirPwfFresh("pwf_", fl)
	fl1 := alTail(nr)
	rec := []any{alHead(nr), b, nth(1, mode), xaAirPwfFlagArgs(es, sts, j, nth(1, mode), nil)}
	return alCons(alHead(nr), []any{nth(0, fl1), alCons(rec, nth(1, fl1)), nth(2, fl1), nth(3, fl1)})
}

// Proofs of the values `ks` that reach join `b` unchanged but with differing proofs on its edges, added to `st`: a
// value proven or flagged with one kind on some edges gets a fresh flag. Returns `(st . fl)`.
func xaAirPwfJoinVals(b any, ks any, es any, sts any, st any, fl any) any {
	if (ks == nil) {
		return alCons(st, fl)
	} else {
		mode := xaAirPwfParamMode(es, sts, alHead(ks), nil, true, nil)
		if (pairp(mode) && alEq(alHead(mode), alSym("flag"))) {
			nf := xaAirPwfNewFlag(b, alHead(ks), mode, es, sts, fl)
			return xaAirPwfJoinVals(
				b,
				alTail(ks),
				es,
				sts,
				alPut(st, alHead(ks), alCons(nth(1, mode), alHead(nf))),
				alTail(nf),
			)
		} else {
			return xaAirPwfJoinVals(b, alTail(ks), es, sts, st, fl)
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
// parameter with a proof on some edge, gets a flag instead.
func xaAirPwfJoin(b any, params any, es any, exits any, wsite any, fl any) any {
	sts := xaAirPwfEdgeSts(es, exits, wsite, nil)
	st0 := alHead(sts)
	base := xaAirPwfMeetKeys(mapKeys(st0), st0, alTail(sts), map[any]any{})
	vr := xaAirPwfJoinVals(b, mapKeys(xaAirPwfCandKeys(sts, base, map[any]any{})), es, sts, base, fl)
	return xaAirPwfJoinParams(b, params, 0, es, sts, alHead(vr), alTail(vr))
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

// Barrier blocks start with no proofs: the entry, exception handlers, targets of unmodelled transfers and cycle
// headers (where the ACR preemption pass later inserts its GC-safepoint poll).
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
									return xaAirPwfRetreatP(es, xaAirOptRnGet(rn, b), rn)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Forward proof walk over the blocks of `rpo` (reverse post-order): `(exits . fl)`, `exits` mapping each walked
// block to the proofs at the end of its instructions.
func xaAirPwfWalk(rpo any, blocks any, preds any, irr any, rn any, wsite any, exits any, fl any) any {
	if (rpo == nil) {
		return alCons(exits, fl)
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		es := alGet(preds, b)
		jr := func() any { if alTruthy(xaAirPwfBarrierP(b, blk, es, irr, rn)) { return alCons(map[any]any{}, fl) }; return xaAirPwfJoin(b, xaAirBlkParams(blk), es, exits, wsite, fl) }()
		insts := xaAirBlkInsts(blk)
		st := xaAirPwfXfer(insts, 0, xaAirVNinsts(insts), alHead(jr))
		return xaAirPwfWalk(alTail(rpo), blocks, preds, irr, rn, wsite, alPut(exits, b, st), alTail(jr))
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

// Block `p` with flag arguments on its `jump`/`br` edges and flag parameters for its own needed flags.
func xaAirPwfRwBlock(blk any, p any, blkidx any, bflags any) any {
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
			xaAirBlkAttrs(blk),
		)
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
func xaAirPwfRwBlocks(blocks any, b any, nb any, blkidx any, bflags any, acc any) any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		return xaAirPwfRwBlocks(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			bflags,
			alCons(xaAirPwfRwBlock(alVecRef(blocks, b), b, blkidx, bflags), acc),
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

// Run the pass on a function that has at least one ownership probe: sites, proof walk, decisions, needed flags and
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
			return xaAirPwfWalk(
				alHead(rr),
				blocks,
				preds,
				alTail(cfg),
				alTail(rr),
				xaAirPwfWsite(sites, map[any]any{}),
				map[any]any{},
				[]any{0, nil, xaAirFnValtbl(fn), blkidx},
			)
		}
	}()
	decs := func() any { if (wr == nil) { return nil }; return xaAirPwfDecide(sites, alHead(wr), nil) }()
	if (decs == nil) {
		return fn
	} else {
		fl := alTail(wr)
		need := xaAirPwfNeed(
			xaAirPwfDecFlags(decs, nil),
			xaAirPwfFlagMap(nth(1, fl), map[any]any{}),
			map[any]any{},
		)
		bv := xaAirListToVec(xaAirPwfRwBlocks(blocks, 0, nb, blkidx, xaAirPwfBflags(nth(1, fl), need, map[any]any{}), nil))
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
// header). A function without an ownership probe is returned unchanged after one cheap scan.
func xaAirOptPwfFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	if ((nb < 4) || (!(alTruthy(xaAirPwfAnyProbeP(blocks, 0, nb))))) {
		return fn
	} else {
		return xaAirPwfRun(fn, blocks, nb)
	}
}

