// [Alien pure view (go) | 220 fns, 0 structs | 0 effectful]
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
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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

// Block record of the replay state: `(name params insts term attrs)` with insts a list.
func xaBeLeafRbMk(name any, params any, insts any, term any, attrs any) any {
	return []any{name, params, insts, term, attrs}
}

func xaBeLeafRbName(b any) any {
	return nth(0, b)
}

func xaBeLeafRbParams(b any) any {
	return nth(1, b)
}

func xaBeLeafRbInsts(b any) any {
	return nth(2, b)
}

func xaBeLeafRbTerm(b any) any {
	return nth(3, b)
}

func xaBeLeafRbAttrs(b any) any {
	return nth(3, alTail(b))
}

// Convert an instruction vector or list to a list.
func xaBeLeafRwInstsList(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaBeLeafRwInstsList(insts, alWrap((i + 1)), n, alCons(xaAirVInstAt(insts, i), acc))
	}
}

// Collect the blocks of AIR function blocks into `(order . blkmap)`.
func xaBeLeafRwBlksOf(blks any, b any, nb any, order any, m any) any {
	if (b >= nb) {
		return alCons(reverse(order), m)
	} else {
		blk := xaAirVBlkAt(blks, b)
		nm := xaAirBlkName(blk)
		is := xaAirBlkInsts(blk)
		return xaBeLeafRwBlksOf(
			blks,
			alWrap((b + 1)),
			nb,
			alCons(nm, order),
			alPut(m, nm, xaBeLeafRbMk(
				nm,
				xaAirBlkParams(blk),
				xaBeLeafRwInstsList(is, 0, xaAirVNinsts(is), nil),
				xaAirBlkTerm(blk),
				xaAirBlkAttrs(blk),
			)),
		)
	}
}

// Filter module read-only LUT map `ro` to only labels referenced by `h.const (imm-data ...)` in `blks`.
func xaBeLeafRwFnRoFilter(blks any, i any, k any, ro any, acc any) any {
	if (i >= xaAirVNblks(blks)) {
		return acc
	} else {
		is := xaAirBlkInsts(xaAirVBlkAt(blks, i))
		if (k >= xaAirVNinsts(is)) {
			return xaBeLeafRwFnRoFilter(blks, alWrap((i + 1)), 0, ro, acc)
		} else {
			ins := xaAirVInstAt(is, k)
			a0 := func() any { if alEqual(xaBeLeafRwOp(ins), "h.const") { return xaBeLeafRwArg(ins, 0) }; return nil }()
			nm := func() any { if (pairp(a0) && alEq(alHead(a0), alSym("imm-data"))) { return alStr(nth(1, a0)) }; return nil }()
			return xaBeLeafRwFnRoFilter(
				blks,
				i,
				alWrap((k + 1)),
				ro,
				func() any { if (alTruthy(nm) && alHas(ro, nm)) { return alPut(acc, nm, alGet(ro, nm)) }; return acc }(),
			)
		}
	}
}

// Initial replay state `ref := fn-pre` for C parameters cps (FFI descriptors), C return type cret, and optional
// immutable module BigInt map `bigs` (`sym -> exact-int` outside 61-bit fixnum range). Maintains exact incremental
// indexes (`defm`, `uc`, `useb`, `pc`, `preds`) across all block mutations so def/use/pred lookups stay O(1).
func xaBeLeafRwOfFnEx(fn any, cps any, cret any, bigs0 any) any {
	brp := (pairp(bigs0) && alEq(alHead(bigs0), alSym("bigs-ro")))
	bigs := func() any { if alTruthy(brp) { return nth(1, bigs0) }; return bigs0 }()
	ro0 := func() any { if alTruthy(brp) { return nth(2, bigs0) }; return nil }()
	crcOk := func() any { if (alTruthy(brp) && pairp(alTail(alTail(alTail(bigs0))))) { return nth(3, bigs0) }; return nil }()
	f64s0 := func() any {
		if (alTruthy(brp) &&
			pairp(alTail(alTail(alTail(bigs0)))) &&
			pairp(alTail(alTail(alTail(alTail(bigs0)))))) {
			return nth(4, bigs0)
		} else {
			return nil
		}
	}()
	blks := xaAirFnBlocks(fn)
	ro := func() any { if (mapp(ro0) && (alLen(ro0) > 0)) { return xaBeLeafRwFnRoFilter(blks, 0, 0, ro0, map[any]any{}) }; return nil }()
	ro1 := func() any { if (mapp(ro) && (alLen(ro) > 0)) { return ro }; return nil }()
	f64s := func() any { if (mapp(f64s0) && (alLen(f64s0) > 0)) { return xaBeLeafRwFnRoFilter(blks, 0, 0, f64s0, map[any]any{}) }; return nil }()
	f64s1 := func() any { if (mapp(f64s) && (alLen(f64s) > 0)) { return f64s }; return nil }()
	ob := xaBeLeafRwBlksOf(blks, 0, xaAirVNblks(blks), nil, map[any]any{})
	r0 := xaBeLeafIvPuts(
		map[any]any{},
		[]any{
			"name",
			xaAirFnName(fn),
			"params",
			xaAirFnParams(fn),
			"rets",
			xaAirFnRets(fn),
			"eff",
			xaAirFnEffects(fn),
			"caps",
			xaAirFnCaps(fn),
			"attrs",
			xaAirFnAttrs(fn),
			"order",
			alHead(ob),
			"blk",
			alTail(ob),
			"tags",
			xaBeLeafRwInitTags(xaAirFnParams(fn), cps, map[any]any{}),
			"rp",
			map[any]any{},
			"nz",
			map[any]any{},
			"bigs",
			func() any { if mapp(bigs) { return bigs }; return map[any]any{} }(),
			"ro",
			ro1,
			"f64s",
			f64s1,
			"crc-ok",
			crcOk,
			"has-alloca",
			nil,
			"ro-err-blks",
			map[any]any{},
			"defm",
			map[any]any{},
			"uc",
			map[any]any{},
			"useb",
			map[any]any{},
			"pc",
			map[any]any{},
			"preds",
			map[any]any{},
			"tch",
			nil,
			"tch-stale",
			nil,
			"log",
			nil,
			"an",
			nil,
			"r6-an",
			nil,
			"r6-tch",
			nil,
			"dirty",
			true,
			"cps",
			cps,
			"cret",
			cret,
			"round",
			0,
			"fresh",
			0,
		},
	)
	return xaBeLeafRwIdxInit(r0, alHead(ob))
}

// Populate incremental def/use/pred indexes across initial block list ns in O(N).
func xaBeLeafRwIdxInit(ref any, ns any) any {
	if (ns == nil) {
		return ref
	} else {
		return xaBeLeafRwIdxInit(xaBeLeafRwIdxBlkDelta(ref, xaBeLeafRwBlk(ref, alHead(ns)), 1), alTail(ns))
	}
}

// Incremental index helpers: update `uc`/`useb` for one var use, operand lists, instructions, `defm`, and `pc`/`preds`.
func xaBeLeafRwIdxUop(st any, bn any, nm any, d any) any {
	uc := alHead(st)
	ub := alTail(st)
	c := alWrap((func() any { if alHas(uc, nm) { return alGet(uc, nm) }; return 0 }() + d))
	uc1 := func() any { if (c > 0) { return alPut(uc, nm, c) }; return alDel(uc, nm) }()
	bm := func() any { if alHas(ub, nm) { return alGet(ub, nm) }; return map[any]any{} }()
	bc := alWrap((func() any { if alHas(bm, bn) { return alGet(bm, bn) }; return 0 }() + d))
	bm1 := func() any { if (bc > 0) { return alPut(bm, bn, bc) }; return alDel(bm, bn) }()
	ub1 := func() any { if (alLen(bm1) > 0) { return alPut(ub, nm, bm1) }; return alDel(ub, nm) }()
	return alCons(uc1, ub1)
}

func xaBeLeafRwIdxOps(st any, bn any, os any, d any) any {
	if (os == nil) {
		return st
	} else if (!pairp(alHead(os))) {
		return xaBeLeafRwIdxOps(st, bn, alTail(os), d)
	} else if (alEq(alHead(alHead(os)), alSym("var")) && stringp(nth(1, alHead(os)))) {
		return xaBeLeafRwIdxOps(xaBeLeafRwIdxUop(st, bn, nth(1, alHead(os)), d), bn, alTail(os), d)
	} else if alEq(alHead(alHead(os)), alSym("blk-ref")) {
		return xaBeLeafRwIdxOps(st, bn, xaAppendFast(nth(2, alHead(os)), alTail(os)), d)
	} else if alEq(alHead(alHead(os)), alSym("sw-arm")) {
		return xaBeLeafRwIdxOps(st, bn, xaAppendFast(alTail(alTail(alHead(os))), alTail(os)), d)
	} else {
		return xaBeLeafRwIdxOps(st, bn, alTail(os), d)
	}
}

func xaBeLeafRwIdxInstsU(st any, bn any, is any, d any) any {
	if (is == nil) {
		return st
	} else {
		return xaBeLeafRwIdxInstsU(xaBeLeafRwIdxOps(st, bn, xaAirInstArgs(alHead(is)), d), bn, alTail(is), d)
	}
}

func xaBeLeafRwIdxDefsPs(dm any, bn any, ps any, addP any) any {
	if (ps == nil) {
		return dm
	} else {
		nm := alHead(alHead(ps))
		return xaBeLeafRwIdxDefsPs(
			func() any { if alTruthy(addP) { return alPut(dm, nm, alCons(bn, alSym("param"))) }; return alDel(dm, nm) }(),
			bn,
			alTail(ps),
			addP,
		)
	}
}

func xaBeLeafRwIdxDefsDs(dm any, bn any, ins any, ds any, addP any) any {
	if (ds == nil) {
		return dm
	} else {
		nm := xaAirVDstName(alHead(ds))
		return xaBeLeafRwIdxDefsDs(
			func() any { if alTruthy(addP) { return alPut(dm, nm, alCons(bn, ins)) }; return alDel(dm, nm) }(),
			bn,
			ins,
			alTail(ds),
			addP,
		)
	}
}

func xaBeLeafRwIdxDefsIs(dm any, bn any, is any, addP any) any {
	if (is == nil) {
		return dm
	} else {
		return xaBeLeafRwIdxDefsIs(
			xaBeLeafRwIdxDefsDs(dm, bn, alHead(is), xaAirInstDsts(alHead(is)), addP),
			bn,
			alTail(is),
			addP,
		)
	}
}

func xaBeLeafRwIdxEdges(st any, bn any, rs any, d any) any {
	if (rs == nil) {
		return st
	} else {
		pc := alHead(st)
		pr := alTail(st)
		tgt := nth(1, alHead(rs))
		c := alWrap((func() any { if alHas(pc, tgt) { return alGet(pc, tgt) }; return 0 }() + d))
		pc1 := func() any { if (c > 0) { return alPut(pc, tgt, c) }; return alDel(pc, tgt) }()
		pm := func() any { if alHas(pr, tgt) { return alGet(pr, tgt) }; return map[any]any{} }()
		ec := alWrap((func() any { if alHas(pm, bn) { return alGet(pm, bn) }; return 0 }() + d))
		pm1 := func() any { if (ec > 0) { return alPut(pm, bn, ec) }; return alDel(pm, bn) }()
		pr1 := func() any { if (alLen(pm1) > 0) { return alPut(pr, tgt, pm1) }; return alDel(pr, tgt) }()
		return xaBeLeafRwIdxEdges(alCons(pc1, pr1), bn, alTail(rs), d)
	}
}

func xaBeLeafRwIdxBlkDelta(ref any, b any, d any) any {
	bn := xaBeLeafRbName(b)
	addP := (d > 0)
	dm1 := xaBeLeafRwIdxDefsIs(
		xaBeLeafRwIdxDefsPs(alGet(ref, "defm"), bn, xaBeLeafRbParams(b), addP),
		bn,
		xaBeLeafRbInsts(b),
		addP,
	)
	u0 := alCons(alGet(ref, "uc"), alGet(ref, "useb"))
	u1 := xaBeLeafRwIdxOps(
		xaBeLeafRwIdxInstsU(u0, bn, xaBeLeafRbInsts(b), d),
		bn,
		xaAirTermArgs(xaBeLeafRbTerm(b)),
		d,
	)
	e1 := xaBeLeafRwIdxEdges(
		alCons(alGet(ref, "pc"), alGet(ref, "preds")),
		bn,
		xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)),
		d,
	)
	return xaBeLeafIvPuts(
		ref,
		[]any{"defm", dm1, "uc", alHead(u1), "useb", alTail(u1), "pc", alHead(e1), "preds", alTail(e1)},
	)
}

// Initial representation tag of every parameter from its C type (Section 3.4); `raw-u64-mod`, `raw-bool`, and
// `raw-f64` are only reached through an R11 transaction, so `u64`/`i64`/`int` start tagged and bool/f64 untagged.
func xaBeLeafRwInitTags(fps any, cps any, m any) any {
	if ((fps == nil) || (cps == nil)) {
		return m
	} else {
		fty := xaBeX64ParamFty(alHead(cps))
		return xaBeLeafRwInitTags(
			alTail(fps),
			alTail(cps),
			alPut(m, xaAirVParamName(alHead(fps)), func() any {
				if (alEqual(fty, "i64") || alEqual(fty, "int")) {
					return "tagged-61-signed"
				} else if alEqual(fty, "u64") {
					return "tagged-60-unsigned"
				} else if alEqual(fty, "c-ptr") {
					return "tagged-56-ptr"
				} else if alEqual(fty, "i32") {
					return "raw-i32"
				} else if alEqual(fty, "u32") {
					return "raw-u32"
				} else if alEqual(fty, "bool") {
					return "val-bool-pending"
				} else if alEqual(fty, "f64") {
					return "f64-pending"
				} else {
					return "unsupported"
				}
			}()),
		)
	}
}

// Rebuild an AIR-L function from replay state ref (blocks numbered by position).
func xaBeLeafRwToFn(ref any) any {
	bl := xaBeLeafRwMkBlks(ref, alGet(ref, "order"), 0, nil)
	bv := xaAirListToVec(bl)
	f0 := xaAirMkFn(
		alGet(ref, "name"),
		alGet(ref, "params"),
		alGet(ref, "rets"),
		alGet(ref, "eff"),
		alGet(ref, "caps"),
		bv,
		nil,
		nil,
		nil,
		alGet(ref, "attrs"),
	)
	return xaAirOptRebuildFn(f0, bv)
}

func xaBeLeafRwMkBlks(ref any, names any, i any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		b := xaBeLeafRwBlk(ref, alHead(names))
		return xaBeLeafRwMkBlks(
			ref,
			alTail(names),
			alWrap((i + 1)),
			alCons(xaAirMkBlk(
				i,
				xaBeLeafRbName(b),
				xaBeLeafRbParams(b),
				xaAirListToVec(xaBeLeafRbInsts(b)),
				xaBeLeafRbTerm(b),
				xaBeLeafRbAttrs(b),
			), acc),
		)
	}
}

// Block record of name nm, or nil.
func xaBeLeafRwBlk(ref any, nm any) any {
	m := alGet(ref, "blk")
	if alHas(m, nm) {
		return alGet(m, nm)
	} else {
		return nil
	}
}

// Replace (or add) block record b, incrementally updating `defm`/`uc`/`useb`/`pc`/`preds` on changed parts only.
func xaBeLeafRwPutBlk(ref any, b any) any {
	bn := xaBeLeafRbName(b)
	old := xaBeLeafRwBlk(ref, bn)
	if (old == nil) {
		return alPut(xaBeLeafRwIdxBlkDelta(ref, b, 1), "blk", alPut(alGet(ref, "blk"), bn, b))
	} else {
		pChg := (!(alEq(xaBeLeafRbParams(old), xaBeLeafRbParams(b))))
		iChg := (!(alEq(xaBeLeafRbInsts(old), xaBeLeafRbInsts(b))))
		tChg := (!(alEq(xaBeLeafRbTerm(old), xaBeLeafRbTerm(b))))
		dm0 := alGet(ref, "defm")
		dm1 := func() any { if alTruthy(pChg) { return xaBeLeafRwIdxDefsPs(dm0, bn, xaBeLeafRbParams(old), nil) }; return dm0 }()
		dm2 := func() any { if alTruthy(iChg) { return xaBeLeafRwIdxDefsIs(dm1, bn, xaBeLeafRbInsts(old), nil) }; return dm1 }()
		dm3 := func() any { if alTruthy(pChg) { return xaBeLeafRwIdxDefsPs(dm2, bn, xaBeLeafRbParams(b), true) }; return dm2 }()
		dm4 := func() any { if alTruthy(iChg) { return xaBeLeafRwIdxDefsIs(dm3, bn, xaBeLeafRbInsts(b), true) }; return dm3 }()
		u0 := alCons(alGet(ref, "uc"), alGet(ref, "useb"))
		u1 := func() any {
			if alTruthy(iChg) {
				return xaBeLeafRwIdxInstsU(
					xaBeLeafRwIdxInstsU(u0, bn, xaBeLeafRbInsts(old), -1),
					bn,
					xaBeLeafRbInsts(b),
					1,
				)
			} else {
				return u0
			}
		}()
		u2 := func() any {
			if alTruthy(tChg) {
				return xaBeLeafRwIdxOps(
					xaBeLeafRwIdxOps(u1, bn, xaAirTermArgs(xaBeLeafRbTerm(old)), -1),
					bn,
					xaAirTermArgs(xaBeLeafRbTerm(b)),
					1,
				)
			} else {
				return u1
			}
		}()
		e0 := alCons(alGet(ref, "pc"), alGet(ref, "preds"))
		e1 := func() any {
			if alTruthy(tChg) {
				return xaBeLeafRwIdxEdges(
					xaBeLeafRwIdxEdges(e0, bn, xaBeLeafIvTermRefs(xaBeLeafRbTerm(old)), -1),
					bn,
					xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)),
					1,
				)
			} else {
				return e0
			}
		}()
		return xaBeLeafIvPuts(
			ref,
			[]any{
				"blk",
				alPut(alGet(ref, "blk"), bn, b),
				"defm",
				dm4,
				"uc",
				alHead(u2),
				"useb",
				alTail(u2),
				"pc",
				alHead(e1),
				"preds",
				alTail(e1),
			},
		)
	}
}

// Remove block record named bn and subtract its defs/uses/edges from incremental indexes (also pruning `ro-err-blks`).
func xaBeLeafRwDelBlk(ref any, bn any) any {
	old := xaBeLeafRwBlk(ref, bn)
	if (old == nil) {
		return ref
	} else {
		r1 := alPut(xaBeLeafRwIdxBlkDelta(ref, old, -1), "blk", alDel(alGet(ref, "blk"), bn))
		rb := alGet(r1, "ro-err-blks")
		if (mapp(rb) && alHas(rb, bn)) {
			return alPut(r1, "ro-err-blks", alDel(rb, bn))
		} else {
			return r1
		}
	}
}

// Mark ref dirty (its cached analysis and `touched` map must be recomputed before the next interval/PRE proof).
func xaBeLeafRwDirty(ref any) any {
	return xaBeLeafIvPuts(
		ref,
		[]any{"dirty", true, "an", nil, "r6-an", nil, "r6-tch", nil, "tch", nil, "tch-stale", nil},
	)
}

// Append a deletion/rewrite record to the accounting log.
func xaBeLeafRwLog(ref any, e any) any {
	return alPut(ref, "log", alCons(e, alGet(ref, "log")))
}

// The analysis of the current ref (recomputed when dirty), or 'fail. Seeds come from the current tags.
func xaBeLeafRwAn(ref any) any {
	if ((!(alTruthy(alGet(ref, "dirty")))) && (!(alGet(ref, "an") == nil))) {
		return alCons(ref, alGet(ref, "an"))
	} else {
		s0 := xaBeLeafRwSeeds(ref, alGet(ref, "params"), map[any]any{})
		ro := alGet(ref, "ro")
		s1 := func() any { if (mapp(ro) && (alLen(ro) > 0)) { return alPut(s0, alSym("xa-leaf-ro"), ro) }; return s0 }()
		an := xaBeLeafIvAnalyze(xaBeLeafRwToFn(ref), s1)
		return alCons(alPut(alPut(ref, "an", an), "dirty", nil), an)
	}
}

// Analysis seeds of the function parameters from their current representation tags.
func xaBeLeafRwSeeds(ref any, ps any, m any) any {
	if (ps == nil) {
		return m
	} else {
		pn := xaAirVParamName(alHead(ps))
		tg := alGet(alGet(ref, "tags"), pn)
		return xaBeLeafRwSeeds(ref, alTail(ps), alPut(m, pn, xaBeLeafIvSeed(tg)))
	}
}

// True when operand o is `(var nm)`.
func xaBeLeafRwVarP(o any, nm any) any {
	return (pairp(o) && alEq(alHead(o), alSym("var")) && alEqual(nth(1, o), nm))
}

// SSA name of `(var x)` operand o, else nil.
func xaBeLeafRwVname(o any) any {
	if (pairp(o) && alEq(alHead(o), alSym("var")) && stringp(nth(1, o))) {
		return nth(1, o)
	} else {
		return nil
	}
}

// Count reads of nm inside operand list os (block-ref and switch-arm arguments included).
func xaBeLeafRwCountOps(os any, nm any, n any) any {
	if (os == nil) {
		return n
	} else if (!pairp(alHead(os))) {
		return xaBeLeafRwCountOps(alTail(os), nm, n)
	} else if alTruthy(xaBeLeafRwVarP(alHead(os), nm)) {
		return xaBeLeafRwCountOps(alTail(os), nm, alWrap((n + 1)))
	} else if alEq(alHead(alHead(os)), alSym("blk-ref")) {
		return xaBeLeafRwCountOps(xaAppendFast(nth(2, alHead(os)), alTail(os)), nm, n)
	} else if alEq(alHead(alHead(os)), alSym("sw-arm")) {
		return xaBeLeafRwCountOps(xaAppendFast(alTail(alTail(alHead(os))), alTail(os)), nm, n)
	} else {
		return xaBeLeafRwCountOps(alTail(os), nm, n)
	}
}

// Number of reads of SSA name nm anywhere in ref (O(1) via incremental `uc` index).
func xaBeLeafRwNuses(ref any, nm any) any {
	uc := alGet(ref, "uc")
	if alHas(uc, nm) {
		return alGet(uc, nm)
	} else {
		return 0
	}
}

// Use sites of nm: list of `(blkname kind inst)` with kind 'inst or 'term, scanning only blocks in `useb[nm]`.
func xaBeLeafRwSites(ref any, nm any) any {
	ub := alGet(ref, "useb")
	bm := func() any { if alHas(ub, nm) { return alGet(ub, nm) }; return nil }()
	if (bm == nil) {
		return nil
	} else {
		return xaBeLeafRwSitesBlks(ref, mapKeys(bm), nm, nil)
	}
}

func xaBeLeafRwSitesBlks(ref any, names any, nm any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		b := xaBeLeafRwBlk(ref, alHead(names))
		a1 := xaBeLeafRwSitesInsts(alHead(names), xaBeLeafRbInsts(b), nm, acc)
		a2 := func() any { if (xaBeLeafRwCountOps(xaAirTermArgs(xaBeLeafRbTerm(b)), nm, 0) > 0) { return alCons([]any{alHead(names), alSym("term"), xaBeLeafRbTerm(b)}, a1) }; return a1 }()
		return xaBeLeafRwSitesBlks(ref, alTail(names), nm, a2)
	}
}

func xaBeLeafRwSitesInsts(bn any, is any, nm any, acc any) any {
	if (is == nil) {
		return acc
	} else if (xaBeLeafRwCountOps(xaAirInstArgs(alHead(is)), nm, 0) > 0) {
		return xaBeLeafRwSitesInsts(bn, alTail(is), nm, alCons([]any{bn, alSym("inst"), alHead(is)}, acc))
	} else {
		return xaBeLeafRwSitesInsts(bn, alTail(is), nm, acc)
	}
}

// Defining `(blkname . inst)` of SSA name nm, `(blkname . 'param)` for a block parameter, or nil (O(1) via `defm`).
func xaBeLeafRwDef(ref any, nm any) any {
	dm := alGet(ref, "defm")
	if (alTruthy(nm) && alHas(dm, nm)) {
		return alGet(dm, nm)
	} else {
		return nil
	}
}

// Defining instruction of nm or nil.
func xaBeLeafRwDinst(ref any, nm any) any {
	d := xaBeLeafRwDef(ref, nm)
	if (pairp(d) && (!(alEq(alTail(d), alSym("param"))))) {
		return alTail(d)
	} else {
		return nil
	}
}

// Opcode string of instruction ins.
func xaBeLeafRwOp(ins any) any {
	return alStr(xaAirInstOp(ins))
}

// First destination name of ins, or nil.
func xaBeLeafRwD0(ins any) any {
	ds := xaAirInstDsts(ins)
	if pairp(ds) {
		return xaAirVDstName(alHead(ds))
	} else {
		return nil
	}
}

// First destination type string of ins, or "".
func xaBeLeafRwDty(ins any) any {
	ds := xaAirInstDsts(ins)
	if pairp(ds) {
		return alStr(xaAirVParamType(alHead(ds)))
	} else {
		return ""
	}
}

// Substitute operand o for every read of nm inside operand list os.
func xaBeLeafRwSubstOps(os any, nm any, o any) any {
	return xaBeLeafRwSubstOpsAcc(os, nm, o, nil)
}

func xaBeLeafRwSubstOpsAcc(os any, nm any, o any, acc any) any {
	if (os == nil) {
		return reverse(acc)
	} else if (!pairp(alHead(os))) {
		return xaBeLeafRwSubstOpsAcc(alTail(os), nm, o, alCons(alHead(os), acc))
	} else if alTruthy(xaBeLeafRwVarP(alHead(os), nm)) {
		return xaBeLeafRwSubstOpsAcc(alTail(os), nm, o, alCons(o, acc))
	} else if alEq(alHead(alHead(os)), alSym("blk-ref")) {
		return xaBeLeafRwSubstOpsAcc(
			alTail(os),
			nm,
			o,
			alCons([]any{alSym("blk-ref"), nth(1, alHead(os)), xaBeLeafRwSubstFlat(nth(2, alHead(os)), nm, o, nil)}, acc),
		)
	} else if alEq(alHead(alHead(os)), alSym("sw-arm")) {
		return xaBeLeafRwSubstOpsAcc(
			alTail(os),
			nm,
			o,
			alCons(alCons(alSym("sw-arm"), alCons(nth(1, alHead(os)), xaBeLeafRwSubstOps(alTail(alTail(alHead(os))), nm, o))), acc),
		)
	} else {
		return xaBeLeafRwSubstOpsAcc(alTail(os), nm, o, alCons(alHead(os), acc))
	}
}

// Substitute o for `(var nm)` in a flat operand list (block-reference arguments).
func xaBeLeafRwSubstFlat(os any, nm any, o any, acc any) any {
	if (os == nil) {
		return reverse(acc)
	} else if alTruthy(xaBeLeafRwVarP(alHead(os), nm)) {
		return xaBeLeafRwSubstFlat(alTail(os), nm, o, alCons(o, acc))
	} else {
		return xaBeLeafRwSubstFlat(alTail(os), nm, o, alCons(alHead(os), acc))
	}
}

// Instruction ins with its operands rewritten by `(xa-be-leaf-rw-subst-ops args nm o)` (the identical record when
// it does not read nm, so instruction identity survives unrelated substitutions).
func xaBeLeafRwSubstInst(ins any, nm any, o any) any {
	if (xaBeLeafRwCountOps(xaAirInstArgs(ins), nm, 0) == 0) {
		return ins
	} else {
		return xaBeLeafRwSubstInst1(ins, nm, o)
	}
}

func xaBeLeafRwSubstInst1(ins any, nm any, o any) any {
	return xaAirMkInst(
		xaAirInstDsts(ins),
		xaAirInstOp(ins),
		xaBeLeafRwSubstOps(xaAirInstArgs(ins), nm, o),
		xaAirInstFacts(ins),
		xaAirInstSrc(ins),
		xaAirInstAttrs(ins),
	)
}

// Terminator tm with operands rewritten (identical when it does not read nm).
func xaBeLeafRwSubstTerm(tm any, nm any, o any) any {
	if (xaBeLeafRwCountOps(xaAirTermArgs(tm), nm, 0) == 0) {
		return tm
	} else {
		return xaBeLeafRwSubstTerm1(tm, nm, o)
	}
}

func xaBeLeafRwSubstTerm1(tm any, nm any, o any) any {
	return xaAirMkTerm(
		xaAirTermOp(tm),
		xaBeLeafRwSubstOps(xaAirTermArgs(tm), nm, o),
		xaAirTermSrc(tm),
		xaAirTermAttrs(tm),
	)
}

// Replace every read of nm in ref by operand o, visiting only blocks in `useb[nm]`.
func xaBeLeafRwSubst(ref any, nm any, o any) any {
	ub := alGet(ref, "useb")
	bm := func() any { if alHas(ub, nm) { return alGet(ub, nm) }; return nil }()
	if (bm == nil) {
		return ref
	} else {
		return xaBeLeafRwSubstBlks(ref, mapKeys(bm), nm, o)
	}
}

func xaBeLeafRwSubstBlks(ref any, names any, nm any, o any) any {
	if (names == nil) {
		return ref
	} else {
		b := xaBeLeafRwBlk(ref, alHead(names))
		return xaBeLeafRwSubstBlks(
			xaBeLeafRwPutBlk(
				ref,
				xaBeLeafRbMk(
					xaBeLeafRbName(b),
					xaBeLeafRbParams(b),
					xaBeLeafRwSubstIs(xaBeLeafRbInsts(b), nm, o, nil),
					xaBeLeafRwSubstTerm(xaBeLeafRbTerm(b), nm, o),
					xaBeLeafRbAttrs(b),
				),
			),
			alTail(names),
			nm,
			o,
		)
	}
}

func xaBeLeafRwSubstIs(is any, nm any, o any, acc any) any {
	if (is == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafRwSubstIs(alTail(is), nm, o, alCons(xaBeLeafRwSubstInst(alHead(is), nm, o), acc))
	}
}

// Delete the instruction defining nm (logged as `(rule blk dst op)`): O(1) index lookup/delta on `defm`/`uc`/`useb`,
// plus O(I) instruction-list prefix scan and rebuild via `xa-be-leaf-rw-rm-inst` (up to O(I^2) for I dead defs in one block).
func xaBeLeafRwDelDef(ref any, nm any, rule any) any {
	d := xaBeLeafRwDef(ref, nm)
	if ((d == nil) || alEq(alTail(d), alSym("param"))) {
		return ref
	} else {
		bn := alHead(d)
		ins := alTail(d)
		b := xaBeLeafRwBlk(ref, bn)
		nb := xaBeLeafRbMk(
			bn,
			xaBeLeafRbParams(b),
			xaBeLeafRwRmInst(xaBeLeafRbInsts(b), ins, nil),
			xaBeLeafRbTerm(b),
			xaBeLeafRbAttrs(b),
		)
		dm1 := xaBeLeafRwIdxDefsDs(alGet(ref, "defm"), bn, ins, xaAirInstDsts(ins), nil)
		u1 := xaBeLeafRwIdxOps(alCons(alGet(ref, "uc"), alGet(ref, "useb")), bn, xaAirInstArgs(ins), -1)
		return xaBeLeafRwLog(
			xaBeLeafIvPuts(
				ref,
				[]any{
					"blk",
					alPut(alGet(ref, "blk"), bn, nb),
					"defm",
					dm1,
					"uc",
					alHead(u1),
					"useb",
					alTail(u1),
				},
			),
			[]any{rule, bn, nm, xaBeLeafRwOp(ins)},
		)
	}
}

func xaBeLeafRwRmInst(is any, ins any, acc any) any {
	if (is == nil) {
		return reverse(acc)
	} else if alEq(alHead(is), ins) {
		return xaAppendFast(reverse(acc), alTail(is))
	} else {
		return xaBeLeafRwRmInst(alTail(is), ins, alCons(alHead(is), acc))
	}
}

// Replace instruction old (by identity) with new in ref, applying the index delta only when old was found in block bn.
func xaBeLeafRwReplInst(ref any, bn any, old any, new_2 any) any {
	b := xaBeLeafRwBlk(ref, bn)
	nis := func() any { if alTruthy(b) { return xaBeLeafRwReplIs(xaBeLeafRbInsts(b), old, new_2, nil) }; return nil }()
	if (nis == nil) {
		return ref
	} else {
		nb := xaBeLeafRbMk(bn, xaBeLeafRbParams(b), nis, xaBeLeafRbTerm(b), xaBeLeafRbAttrs(b))
		dm1 := xaBeLeafRwIdxDefsDs(
			xaBeLeafRwIdxDefsDs(alGet(ref, "defm"), bn, old, xaAirInstDsts(old), nil),
			bn,
			new_2,
			xaAirInstDsts(new_2),
			true,
		)
		u1 := xaBeLeafRwIdxOps(
			xaBeLeafRwIdxOps(alCons(alGet(ref, "uc"), alGet(ref, "useb")), bn, xaAirInstArgs(old), -1),
			bn,
			xaAirInstArgs(new_2),
			1,
		)
		return xaBeLeafIvPuts(
			ref,
			[]any{
				"blk",
				alPut(alGet(ref, "blk"), bn, nb),
				"defm",
				dm1,
				"uc",
				alHead(u1),
				"useb",
				alTail(u1),
			},
		)
	}
}

func xaBeLeafRwReplIs(is any, old any, new_2 any, acc any) any {
	if (is == nil) {
		return nil
	} else if alEq(alHead(is), old) {
		return xaAppendFast(reverse(alCons(new_2, acc)), alTail(is))
	} else {
		return xaBeLeafRwReplIs(alTail(is), old, new_2, alCons(alHead(is), acc))
	}
}

// Replace instruction old (by identity) with a list of instructions news in block bn of ref.
func xaBeLeafRwReplInstMany(ref any, bn any, old any, news any) any {
	b := xaBeLeafRwBlk(ref, bn)
	nb := xaBeLeafRbMk(
		bn,
		xaBeLeafRbParams(b),
		xaBeLeafRwReplIsMany(xaBeLeafRbInsts(b), old, news, nil),
		xaBeLeafRbTerm(b),
		xaBeLeafRbAttrs(b),
	)
	dm1 := xaBeLeafRwIdxDefsIs(
		xaBeLeafRwIdxDefsDs(alGet(ref, "defm"), bn, old, xaAirInstDsts(old), nil),
		bn,
		news,
		true,
	)
	u1 := xaBeLeafRwIdxInstsU(
		xaBeLeafRwIdxOps(alCons(alGet(ref, "uc"), alGet(ref, "useb")), bn, xaAirInstArgs(old), -1),
		bn,
		news,
		1,
	)
	return xaBeLeafIvPuts(
		ref,
		[]any{
			"blk",
			alPut(alGet(ref, "blk"), bn, nb),
			"defm",
			dm1,
			"uc",
			alHead(u1),
			"useb",
			alTail(u1),
		},
	)
}

func xaBeLeafRwReplIsMany(is any, old any, news any, acc any) any {
	if (is == nil) {
		return reverse(acc)
	} else if alEq(alHead(is), old) {
		return xaRevPrepend(acc, xaAppendFast(news, alTail(is)))
	} else {
		return xaBeLeafRwReplIsMany(alTail(is), old, news, alCons(alHead(is), acc))
	}
}

// Replace the terminator of block bn.
func xaBeLeafRwSetTerm(ref any, bn any, tm any) any {
	b := xaBeLeafRwBlk(ref, bn)
	return xaBeLeafRwPutBlk(
		ref,
		xaBeLeafRbMk(bn, xaBeLeafRbParams(b), xaBeLeafRbInsts(b), tm, xaBeLeafRbAttrs(b)),
	)
}

// Every reference `(pblk slot args)` to block nm from terminators of ref, in block order: avoids an `order` scan when
// nm has 0 or 1 distinct predecessor via `preds[nm]` (scanned predecessor terminators and returned edges still cost
// work), and scans `order` (O(V)) when nm has >= 2 distinct predecessor blocks to preserve block order.
func xaBeLeafRwRefsTo(ref any, nm any) any {
	pr := alGet(ref, "preds")
	pm := func() any { if alHas(pr, nm) { return alGet(pr, nm) }; return nil }()
	if (pm == nil) {
		return nil
	} else if (alLen(pm) == 1) {
		return xaBeLeafRwRefsToBlks(ref, mapKeys(pm), nm, nil)
	} else {
		return xaBeLeafRwRefsToIn(ref, alGet(ref, "order"), pm, nm, nil)
	}
}

func xaBeLeafRwRefsToBlks(ref any, names any, nm any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafRwRefsToBlks(
			ref,
			alTail(names),
			nm,
			xaBeLeafRwRefsMatch(
				alHead(names),
				xaBeLeafIvTermRefs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, alHead(names)))),
				nm,
				acc,
			),
		)
	}
}

func xaBeLeafRwRefsToIn(ref any, names any, pm any, nm any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else if alHas(pm, alHead(names)) {
		return xaBeLeafRwRefsToIn(
			ref,
			alTail(names),
			pm,
			nm,
			xaBeLeafRwRefsMatch(
				alHead(names),
				xaBeLeafIvTermRefs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, alHead(names)))),
				nm,
				acc,
			),
		)
	} else {
		return xaBeLeafRwRefsToIn(ref, alTail(names), pm, nm, acc)
	}
}

func xaBeLeafRwRefsMatch(pb any, rs any, nm any, acc any) any {
	if (rs == nil) {
		return acc
	} else if alEqual(nth(1, alHead(rs)), nm) {
		return xaBeLeafRwRefsMatch(
			pb,
			alTail(rs),
			nm,
			alCons([]any{pb, nth(0, alHead(rs)), nth(2, alHead(rs))}, acc),
		)
	} else {
		return xaBeLeafRwRefsMatch(pb, alTail(rs), nm, acc)
	}
}

// True when block attrs carry `cold`.
func xaBeLeafRwColdP(b any) any {
	return xaAirVHasAttrP(xaBeLeafRbAttrs(b), "cold")
}

// Terminator opcode string of block b.
func xaBeLeafRwTop(b any) any {
	return alStr(xaAirTermOp(xaBeLeafRbTerm(b)))
}

// True when the cached interval analysis of ref (possibly older than ref) holds a type for name nm: such a name may
// carry a stale interval there, so `xa-be-leaf-rw-fresh` never reuses it.
func xaBeLeafRwAnKnowsP(ref any, nm any) any {
	an := alGet(ref, "an")
	return (mapp(an) &&
		mapp(alGet(an, "cfg")) &&
		mapp(alGet(alGet(an, "cfg"), "ty")) &&
		alHas(alGet(alGet(an, "cfg"), "ty"), nm))
}

// Fresh SSA/block name derived from base that is unused in ref; returns `(name . ref)`.
func xaBeLeafRwFresh(ref any, base any) any {
	k := alGet(ref, "fresh")
	nm := alCat(base, "__lf", alStr(k))
	if (alTruthy(xaBeLeafRwBlk(ref, nm)) ||
		alTruthy(xaBeLeafRwDef(ref, nm)) ||
		(xaBeLeafRwNuses(ref, nm) > 0) ||
		alTruthy(xaBeLeafRwAnKnowsP(ref, nm))) {
		return xaBeLeafRwFresh(alPut(ref, "fresh", alWrap((k + 1))), base)
	} else {
		return alCons(nm, alPut(ref, "fresh", alWrap((k + 1))))
	}
}

// Retarget slot `slot` of the terminator of block pb to block name tgt (keeping its arguments).
func xaBeLeafRwRetarget(ref any, pb any, slot any, tgt any) any {
	tm := xaBeLeafRbTerm(xaBeLeafRwBlk(ref, pb))
	op := alStr(xaAirTermOp(tm))
	ta := xaAirTermArgs(tm)
	return xaBeLeafRwSetTerm(
		ref,
		pb,
		xaAirMkTerm(
			xaAirTermOp(tm),
			func() any {
				if alEqual(op, "jump") {
					return []any{xaBeLeafRwRenameBref(alHead(ta), tgt)}
				} else if alEqual(op, "br") {
					return []any{
						alHead(ta),
						func() any { if (slot == 1) { return xaBeLeafRwRenameBref(nth(1, ta), tgt) }; return nth(1, ta) }(),
						func() any { if (slot == 2) { return xaBeLeafRwRenameBref(nth(2, ta), tgt) }; return nth(2, ta) }(),
					}
				} else {
					return alCons(alHead(ta), xaBeLeafRwRetargetSw(alTail(ta), 3, slot, tgt))
				}
			}(),
			xaAirTermSrc(tm),
			xaAirTermAttrs(tm),
		),
	)
}

func xaBeLeafRwRenameBref(r any, tgt any) any {
	return []any{alSym("blk-ref"), tgt, nth(2, r)}
}

func xaBeLeafRwRetargetSw(os any, k any, slot any, tgt any) any {
	return xaBeLeafRwRetargetSwAcc(os, k, slot, tgt, nil)
}

func xaBeLeafRwRetargetSwAcc(os any, k any, slot any, tgt any, acc any) any {
	if (os == nil) {
		return reverse(acc)
	} else if (pairp(alHead(os)) && alEq(alHead(alHead(os)), alSym("blk-ref"))) {
		return xaBeLeafRwRetargetSwAcc(
			alTail(os),
			alWrap((k + 1)),
			slot,
			tgt,
			alCons(func() any { if (k == slot) { return xaBeLeafRwRenameBref(alHead(os), tgt) }; return alHead(os) }(), acc),
		)
	} else if (pairp(alHead(os)) && alEq(alHead(alHead(os)), alSym("sw-arm"))) {
		return xaBeLeafRwRetargetSwAcc(
			alTail(os),
			alWrap((k + 1)),
			slot,
			tgt,
			alCons(func() any { if (k == slot) { return []any{alSym("sw-arm"), nth(1, alHead(os)), xaBeLeafRwRenameBref(nth(2, alHead(os)), tgt)} }; return alHead(os) }(), acc),
		)
	} else {
		return xaBeLeafRwRetargetSwAcc(alTail(os), k, slot, tgt, alCons(alHead(os), acc))
	}
}

// Remove every block not reachable from entry in the current ref structurally (logged as `('prune blk)`).
func xaBeLeafRwPrune(ref any) any {
	seen := xaBeLeafRwReach(ref, []any{alHead(alGet(ref, "order"))}, map[any]any{})
	dead := xaBeLeafRwUnseen(alGet(ref, "order"), seen, nil)
	return xaBeLeafRwRmBlks(ref, dead)
}

func xaBeLeafRwReach(ref any, wl any, seen any) any {
	if (wl == nil) {
		return seen
	} else if alHas(seen, alHead(wl)) {
		return xaBeLeafRwReach(ref, alTail(wl), seen)
	} else {
		return xaBeLeafRwReach(
			ref,
			xaBeLeafRwRefNames(
				xaBeLeafIvTermRefs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, alHead(wl)))),
				alTail(wl),
			),
			alPut(seen, alHead(wl), true),
		)
	}
}

func xaBeLeafRwRefNames(rs any, acc any) any {
	if (rs == nil) {
		return acc
	} else {
		return xaBeLeafRwRefNames(alTail(rs), alCons(nth(1, alHead(rs)), acc))
	}
}

func xaBeLeafRwUnseen(names any, seen any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else if alHas(seen, alHead(names)) {
		return xaBeLeafRwUnseen(alTail(names), seen, acc)
	} else {
		return xaBeLeafRwUnseen(alTail(names), seen, alCons(alHead(names), acc))
	}
}

func xaBeLeafRwRmBlks(ref any, dead any) any {
	if (dead == nil) {
		return ref
	} else {
		dm := xaBeLeafRwSetAdd(map[any]any{}, dead)
		return xaBeLeafRwRmBlksLog(
			alPut(xaBeLeafRwDelBlks(ref, dead), "order", xaBeLeafRwUnseen(alGet(ref, "order"), dm, nil)),
			dead,
		)
	}
}

func xaBeLeafRwDelBlks(ref any, dead any) any {
	if (dead == nil) {
		return ref
	} else {
		return xaBeLeafRwDelBlks(xaBeLeafRwDelBlk(ref, alHead(dead)), alTail(dead))
	}
}

func xaBeLeafRwRmBlksLog(ref any, dead any) any {
	if (dead == nil) {
		return ref
	} else {
		return xaBeLeafRwRmBlksLog(xaBeLeafRwLog(ref, []any{alSym("prune"), alHead(dead)}), alTail(dead))
	}
}

func xaBeLeafRwListRm(xs any, x any) any {
	return xaBeLeafRwListRmAcc(xs, x, nil)
}

func xaBeLeafRwListRmAcc(xs any, x any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if alEqual(alHead(xs), x) {
		return xaRevPrepend(acc, alTail(xs))
	} else {
		return xaBeLeafRwListRmAcc(alTail(xs), x, alCons(alHead(xs), acc))
	}
}

// Positive whitelist PRE_OPS (Section 3.5); every other opcode is NON_PRE.
func xaBeLeafRwPreOpP(op any) any {
	return xaSetHas(
		op,
		" h.refine l.val.bits l.fix.word l.add l.sub l.mul l.and l.or l.xor l.not l.neg l.shl l.shr l.sar l.rotr32 l.bswap l.clz l.ctz l.umulh l.mulh l.add.c l.sub.c l.add.ovf l.sub.ovf l.mul.ovf l.eq l.ne l.lt l.le l.gt l.ge l.ult l.ule l.ugt l.uge l.sext l.zext l.trunc l.select l.i64.to.ptr ",
	)
}

// True when instruction ins is in PRE_OPS: `h.const` only for an in-range `imm-i` (signed 61-bit) or `imm-nil`
// (NEVER `imm-data`, an out-of-range BigInt, or an uncanonicalized `imm-t`).
func xaBeLeafRwPreInstP(ins any) any {
	op := xaBeLeafRwOp(ins)
	a := xaAirInstArgs(ins)
	if alEqual(op, "h.const") {
		return alAnd(
			pairp(a),
			func() any {
				return alAnd(
					pairp(alHead(a)),
					func() any {
						return alOr(
							alAnd(
								alEq(alHead(alHead(a)), alSym("imm-i")),
								func() any {
									return xaBeLeafIvFixP(nth(1, alHead(a)))
								},
							),
							func() any {
								return alEq(alHead(alHead(a)), alSym("imm-nil"))
							},
						)
					},
				)
			},
		)
	} else {
		return xaBeLeafRwPreOpP(op)
	}
}

// True when ins is a pure immutable module BigInt constant `(h.const (data sym))` with `sym` in `bigs`.
func xaBeLeafRwPreBigP(ref any, ins any) any {
	bigs := alGet(ref, "bigs")
	a := xaAirInstArgs(ins)
	return (mapp(bigs) &&
		(alLen(bigs) > 0) &&
		alEqual(xaBeLeafRwOp(ins), "h.const") &&
		pairp(a) &&
		pairp(alHead(a)) &&
		alEq(alHead(alHead(a)), alSym("imm-data")) &&
		alHas(bigs, alStr(nth(1, alHead(a)))))
}

// True when ins is a pure immutable `.rodata` LUT constant `(h.const (data sym))` with `sym` in `ro`.
func xaBeLeafRwPreRoP(ref any, ins any) any {
	ro := alGet(ref, "ro")
	return alAnd(
		(!(ro == nil)),
		func() any {
			return alAnd(
				alEqual(xaBeLeafRwOp(ins), "h.const"),
				func() any {
					return func() any {
						a := xaAirInstArgs(ins)
						return (pairp(a) &&
							pairp(alHead(a)) &&
							alEq(alHead(alHead(a)), alSym("imm-data")) &&
							alHas(ro, alStr(nth(1, alHead(a)))))
					}()
				},
			)
		},
	)
}

// True when ins is a strict-PRE replayable private-stack (`l.alloca`) integer memory op with statically constant
// offset (`l.alloca`, base+disp `l.load`/`l.store`, or constant-index `l.loadx`/`l.storex`), matching MIR's
// independent `xa-be-leaf-pre-prov-mem-p` (zero caller memory, zero FP ops/flags, zero dynamic index).
func xaBeLeafRwPreMemP(ref any, an any, bn any, ins any) any {
	if alEq(an, alSym("fail")) {
		return nil
	} else {
		op := xaBeLeafRwOp(ins)
		a0 := xaBeLeafRwArg(ins, 0)
		ity := alAnd(
			pairp(a0),
			func() any {
				return alAnd(
					alEq(alHead(a0), alSym("imm-type")),
					func() any {
						return func() any {
							ty := alStr(nth(1, a0))
							return (alEqual(ty, "i8") || alEqual(ty, "i16") || alEqual(ty, "i32") || alEqual(ty, "i64"))
						}()
					},
				)
			},
		)
		if alEqual(op, "l.alloca") {
			return alAnd(
				alGet(ref, "has-alloca"),
				func() any {
					return (alEqual(xaBeLeafRwDty(ins), "ptr") &&
						pairp(a0) &&
						alEq(alHead(a0), alSym("imm-i")) &&
						numberp(nth(1, a0)) &&
						(!(f64p(nth(1, a0)))) &&
						(nth(1, a0) >= 1) &&
						(nth(1, a0) <= 2048))
				},
			)
		} else if (alEqual(op, "l.load") || alEqual(op, "l.store")) {
			return alAnd(
				alGet(ref, "has-alloca"),
				func() any {
					return alAnd(ity, func() any { return xaBeLeafUbAllocaMemOkP(ref, an, bn, ins) })
				},
			)
		} else if (alEqual(op, "l.loadx") || alEqual(op, "l.storex")) {
			return alAnd(
				alGet(ref, "has-alloca"),
				func() any {
					return alAnd(
						ity,
						func() any {
							return alAnd(
								func() any {
									idx := xaBeLeafRwArg(ins, 2)
									return (pairp(idx) && alEq(alHead(idx), alSym("imm-i")))
								}(),
								func() any {
									return xaBeLeafUbAllocaMemOkP(ref, an, bn, ins)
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

// True when ins is a read-only integer load (`i8`/`i16`/`i32`/`i64`, never FP, never stores) from `ptr-raw`,
// bounds-proven `.rodata`, or bounds-proven `l.alloca`: replayable strictly ahead of per-site `R8e` cold-error
// bailouts (never ahead of strict `R6`/`R8`/`R9g` bailouts).
func xaBeLeafRwRoLoadP(ref any, an any, bn any, ins any) any {
	op := xaBeLeafRwOp(ins)
	a0 := xaBeLeafRwArg(ins, 0)
	return alAnd(
		(alEqual(op, "l.load") || alEqual(op, "l.loadx")),
		func() any {
			return alAnd(
				pairp(a0),
				func() any {
					return alAnd(
						alEq(alHead(a0), alSym("imm-type")),
						func() any {
							return alAnd(
								func() any {
									ty := alStr(nth(1, a0))
									return (alEqual(ty, "i8") || alEqual(ty, "i16") || alEqual(ty, "i32") || alEqual(ty, "i64"))
								}(),
								func() any {
									return alOr(
										xaBeLeafUbPtrP(ref, xaBeLeafRwArg(ins, 1)),
										func() any {
											return alOr(
												alAnd(
													(!(alEq(an, alSym("fail")))),
													func() any {
														return alAnd(
															(!(alGet(ref, "ro") == nil)),
															func() any {
																return xaBeLeafUbRoValP(ref, an, xaBeLeafRwVname(xaBeLeafRwArg(ins, 1)))
															},
														)
													},
												),
												func() any {
													return alAnd(
														(!(alEq(an, alSym("fail")))),
														func() any {
															return alAnd(alGet(ref, "has-alloca"), func() any { return xaBeLeafUbAllocaMemOkP(ref, an, bn, ins) })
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

// True when block b contains a NON_PRE instruction under `ref` (divisions are NON_PRE here; read-only module
// BigInt and `.rodata` LUT constants are side-effect-free in PRE).
func xaBeLeafRwNonpreBlkRefP(ref any, b any) any {
	return xaBeLeafRwAnyNonpreRefP(ref, xaBeLeafRbInsts(b))
}

func xaBeLeafRwAnyNonpreRefP(ref any, is any) any {
	if (is == nil) {
		return nil
	} else if (alTruthy(xaBeLeafRwPreInstP(alHead(is))) ||
		alTruthy(xaBeLeafRwPreBigP(ref, alHead(is))) ||
		alTruthy(xaBeLeafRwPreRoP(ref, alHead(is)))) {
		return xaBeLeafRwAnyNonpreRefP(ref, alTail(is))
	} else {
		return true
	}
}

// True when block bn contains a NON_PRE instruction under analysis an: a 64-bit integer division (`l.sdiv`/`l.srem`/
// `l.udiv`/`l.urem`) is replayable in PRE ONLY when it already has a re-derived W1/W2 nonzero divisor witness
// (every idiv is either guarded or has a proven non-INT64_MIN dividend, and the MIR re-verifies every division `#DE`-free);
// proven private `l.alloca` and immutable `.rodata` LUT accesses are also replayable in PRE.
func xaBeLeafRwNonpreBlkAtP(ref any, an any, bn any, b any) any {
	return xaBeLeafRwAnyNonpreAtP(ref, an, bn, xaBeLeafRbInsts(b))
}

func xaBeLeafRwAnyNonpreAtP(ref any, an any, bn any, is any) any {
	if (is == nil) {
		return nil
	} else if (alTruthy(xaBeLeafRwPreInstP(alHead(is))) ||
		alTruthy(xaBeLeafRwPreBigP(ref, alHead(is))) ||
		alTruthy(xaBeLeafRwPreRoP(ref, alHead(is))) ||
		alTruthy(xaBeLeafRwPreMemP(ref, an, bn, alHead(is)))) {
		return xaBeLeafRwAnyNonpreAtP(ref, an, bn, alTail(is))
	} else if ((!(alEq(an, alSym("fail")))) && (!(xaBeLeafRwDivWit(ref, an, bn, alHead(is)) == nil))) {
		return xaBeLeafRwAnyNonpreAtP(ref, an, bn, alTail(is))
	} else {
		return true
	}
}

// Indexed variant of `nonpre-blk-at-p` (`wr-p = t` also permits read-only integer foreign loads for `R8e`).
func xaBeLeafRwAnyNonpreWmP(ref any, an any, wm any, wrP any, bn any, is any) any {
	if (is == nil) {
		return nil
	} else if (alTruthy(xaBeLeafRwPreInstP(alHead(is))) ||
		alTruthy(xaBeLeafRwPreBigP(ref, alHead(is))) ||
		alTruthy(xaBeLeafRwPreRoP(ref, alHead(is))) ||
		alTruthy(xaBeLeafRwPreMemP(ref, an, bn, alHead(is))) ||
		(alTruthy(wrP) && alTruthy(xaBeLeafRwRoLoadP(ref, an, bn, alHead(is))))) {
		return xaBeLeafRwAnyNonpreWmP(ref, an, wm, wrP, bn, alTail(is))
	} else if ((!(alEq(an, alSym("fail")))) && (!(xaBeLeafRwDivWitWm(ref, an, wm, bn, alHead(is)) == nil))) {
		return xaBeLeafRwAnyNonpreWmP(ref, an, wm, wrP, bn, alTail(is))
	} else {
		return true
	}
}

// True when any instruction of ref is a 64-bit integer division (`l.sdiv`/`l.srem`/`l.udiv`/`l.urem`).
func xaBeLeafRwHasDivP(ref any) any {
	return xaBeLeafRwHasDivNs(ref, alGet(ref, "order"))
}

func xaBeLeafRwHasDivNs(ref any, ns any) any {
	if (ns == nil) {
		return nil
	} else if alTruthy(xaBeLeafRwHasDivIs(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))))) {
		return true
	} else {
		return xaBeLeafRwHasDivNs(ref, alTail(ns))
	}
}

func xaBeLeafRwHasDivIs(is any) any {
	if (is == nil) {
		return nil
	} else if alTruthy(func() any {
		o := xaBeLeafRwOp(alHead(is))
		return (alEqual(o, "l.sdiv") || alEqual(o, "l.srem") || alEqual(o, "l.udiv") || alEqual(o, "l.urem"))
	}()) {
		return true
	} else {
		return xaBeLeafRwHasDivIs(alTail(is))
	}
}

// Incremental use-count map `ssa-name -> count` across all instructions and terminators of ref (O(1) lookup).
func xaBeLeafRwUseCounts(ref any) any {
	return alGet(ref, "uc")
}

// Incremental incoming CFG reference count map `blk-name -> count` across all terminators of ref (O(1) lookup).
func xaBeLeafRwPredCounts(ref any) any {
	return alGet(ref, "pc")
}

// Conservative cached `touched-effect` map `(ref1 . tm)` (`wr-p = nil`: strict Theorem-2 PRE; `wr-p = t`: read-only
// `wr-touched` for `R8e` terminal cold-error outlining, permitting read-only integer foreign loads).
func xaBeLeafRwTouchedCore(ref any, wrP any) any {
	if ((!alTruthy(wrP)) && (!(alGet(ref, "tch") == nil))) {
		return alCons(ref, alGet(ref, "tch"))
	} else {
		divP := xaBeLeafRwHasDivP(ref)
		needAn := alOr(
			divP,
			func() any {
				return alOr(alGet(ref, "has-alloca"), func() any { return (!(alGet(ref, "ro") == nil)) })
			},
		)
		ra := func() any { if alTruthy(needAn) { return xaBeLeafRwAn(ref) }; return alCons(ref, nil) }()
		ref1 := alHead(ra)
		an := alTail(ra)
		wm := func() any { if (alTruthy(divP) && (!(alEq(an, alSym("fail"))))) { return xaBeLeafRwW2Index(ref1, an) }; return nil }()
		seed := xaBeLeafRwTouchedSeed(ref1, an, wm, wrP, alGet(ref1, "order"), map[any]any{}, nil)
		tm := xaBeLeafRwTouchedBfs(ref1, alTail(seed), alHead(seed))
		return alCons(func() any { if alTruthy(wrP) { return ref1 }; return alPut(alPut(ref1, "tch", tm), "tch-stale", nil) }(), tm)
	}
}

func xaBeLeafRwTouchedRes(ref any) any {
	return xaBeLeafRwTouchedCore(ref, nil)
}

func xaBeLeafRwTouched(ref any) any {
	return alTail(xaBeLeafRwTouchedCore(ref, nil))
}

func xaBeLeafRwTouchedSeed(ref any, an any, wm any, wrP any, ns any, tm any, wl any) any {
	if (ns == nil) {
		return alCons(tm, wl)
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		np := func() any {
			if alTruthy(wrP) {
				return xaBeLeafRwAnyNonpreWmP(ref, an, wm, true, bn, xaBeLeafRbInsts(b))
			} else if (an == nil) {
				return xaBeLeafRwNonpreBlkRefP(ref, b)
			} else {
				return xaBeLeafRwAnyNonpreWmP(ref, an, wm, nil, bn, xaBeLeafRbInsts(b))
			}
		}()
		if alTruthy(np) {
			st := xaBeLeafRwPushSuccs(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)), tm, wl)
			return xaBeLeafRwTouchedSeed(ref, an, wm, wrP, alTail(ns), alHead(st), alTail(st))
		} else {
			return xaBeLeafRwTouchedSeed(ref, an, wm, wrP, alTail(ns), tm, wl)
		}
	}
}

func xaBeLeafRwTouchedBfs(ref any, wl any, tm any) any {
	if (wl == nil) {
		return tm
	} else {
		b := xaBeLeafRwBlk(ref, alHead(wl))
		st := func() any { if alTruthy(b) { return xaBeLeafRwPushSuccs(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)), tm, alTail(wl)) }; return alCons(tm, alTail(wl)) }()
		return xaBeLeafRwTouchedBfs(ref, alTail(st), alHead(st))
	}
}

func xaBeLeafRwPushSuccs(rs any, tm any, wl any) any {
	if (rs == nil) {
		return alCons(tm, wl)
	} else {
		t0 := nth(1, alHead(rs))
		if alHas(tm, t0) {
			return xaBeLeafRwPushSuccs(alTail(rs), tm, wl)
		} else {
			return xaBeLeafRwPushSuccs(alTail(rs), alPut(tm, t0, true), alCons(t0, wl))
		}
	}
}

// True when a `(trap "leaf_bail")` terminator tm is in its canonical form (kind operand only, no extra operands).
func xaBeLeafRwBailTermP(tm any) any {
	return (alEqual(alStr(xaAirTermOp(tm)), "trap") &&
		alEqual(xaAirVTrapKindNorm(alHead(xaAirTermArgs(tm))), "leaf_bail") &&
		(alTail(xaAirTermArgs(tm)) == nil))
}

// The canonical bailout terminator.
func xaBeLeafRwBailTerm() any {
	return xaAirMkTerm("trap", []any{[]any{alSym("imm-str"), "leaf_bail"}}, nil, nil)
}

// Rename every destination and block parameter of block b with suffix sfx, returning the renamed block.
func xaBeLeafRwRenameBlk(b any, sfx any) any {
	names := xaAppendFast(
		xaBeX64LeafNames(xaBeLeafRbParams(b), nil),
		xaBeLeafRwBlkDsts(xaBeLeafRbInsts(b), nil),
	)
	b1 := xaBeLeafRbMk(
		alCat(xaBeLeafRbName(b), sfx),
		xaBeLeafRwRenamePs(xaBeLeafRbParams(b), sfx),
		xaBeLeafRwRenameIs(xaBeLeafRbInsts(b), sfx),
		xaBeLeafRbTerm(b),
		xaBeLeafRbAttrs(b),
	)
	return xaBeLeafRwRenameUses(b1, names, sfx)
}

func xaBeLeafRwBlkDsts(is any, acc any) any {
	if (is == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafRwBlkDsts(
			alTail(is),
			xaRevPrepend(xaBeX64LeafNames(xaAirInstDsts(alHead(is)), nil), acc),
		)
	}
}

func xaBeLeafRwRenamePs(ps any, sfx any) any {
	return xaBeLeafRwRenamePsAcc(ps, sfx, nil)
}

func xaBeLeafRwRenamePsAcc(ps any, sfx any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafRwRenamePsAcc(
			alTail(ps),
			sfx,
			alCons(alCons(alCat(alHead(alHead(ps)), sfx), alTail(alHead(ps))), acc),
		)
	}
}

func xaBeLeafRwRenameIs(is any, sfx any) any {
	return xaBeLeafRwRenameIsAcc(is, sfx, nil)
}

func xaBeLeafRwRenameIsAcc(is any, sfx any, acc any) any {
	if (is == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafRwRenameIsAcc(
			alTail(is),
			sfx,
			alCons(xaAirMkInst(
				xaBeLeafRwRenamePs(xaAirInstDsts(alHead(is)), sfx),
				xaAirInstOp(alHead(is)),
				xaAirInstArgs(alHead(is)),
				xaAirInstFacts(alHead(is)),
				xaAirInstSrc(alHead(is)),
				xaAirInstAttrs(alHead(is)),
			), acc),
		)
	}
}

func xaBeLeafRwRenameUses(b any, names any, sfx any) any {
	if (names == nil) {
		return b
	} else {
		o := []any{alSym("var"), alCat(alHead(names), sfx)}
		return xaBeLeafRwRenameUses(
			xaBeLeafRbMk(
				xaBeLeafRbName(b),
				xaBeLeafRbParams(b),
				xaBeLeafRwSubstIs(xaBeLeafRbInsts(b), alHead(names), o, nil),
				xaBeLeafRwSubstTerm(xaBeLeafRbTerm(b), alHead(names), o),
				xaBeLeafRbAttrs(b),
			),
			alTail(names),
			sfx,
		)
	}
}

// True when SSA name nm is never read outside block bn (O(1) via incremental `useb` index: dead when absent from
// `useb`, or strictly local when `useb[nm]` has exactly one entry, `bn`).
func xaBeLeafRwLocalNameP(ub any, bn any, nm any) any {
	bm := func() any { if alHas(ub, nm) { return alGet(ub, nm) }; return nil }()
	return ((bm == nil) || ((alLen(bm) == 1) && alHas(bm, bn)))
}

func xaBeLeafRwLocalNamesP(ref any, bn any, names any) any {
	return xaBeLeafRwLocalNamesUb(alGet(ref, "useb"), bn, names)
}

func xaBeLeafRwLocalNamesUb(ub any, bn any, names any) any {
	if (names == nil) {
		return true
	} else if alTruthy(xaBeLeafRwLocalNameP(ub, bn, alHead(names))) {
		return xaBeLeafRwLocalNamesUb(ub, bn, alTail(names))
	} else {
		return nil
	}
}

// True when no value defined in block b (parameter or destination) is read outside b (O(D) via O(1) `useb` lookups,
// zero intermediate list allocation, and early exit on the first escaping def).
func xaBeLeafRwLocalDefsP(ref any, b any) any {
	ub := alGet(ref, "useb")
	bn := xaBeLeafRbName(b)
	return alAnd(
		xaBeLeafRwLocalPsP(ub, bn, xaBeLeafRbParams(b)),
		func() any {
			return xaBeLeafRwLocalIsP(ub, bn, xaBeLeafRbInsts(b))
		},
	)
}

func xaBeLeafRwLocalPsP(ub any, bn any, ps any) any {
	if (ps == nil) {
		return true
	} else if alTruthy(xaBeLeafRwLocalNameP(ub, bn, xaAirVParamName(alHead(ps)))) {
		return xaBeLeafRwLocalPsP(ub, bn, alTail(ps))
	} else {
		return nil
	}
}

func xaBeLeafRwLocalDsP(ub any, bn any, ds any) any {
	if (ds == nil) {
		return true
	} else if alTruthy(xaBeLeafRwLocalNameP(ub, bn, xaAirVDstName(alHead(ds)))) {
		return xaBeLeafRwLocalDsP(ub, bn, alTail(ds))
	} else {
		return nil
	}
}

func xaBeLeafRwLocalIsP(ub any, bn any, is any) any {
	if (is == nil) {
		return true
	} else if alTruthy(xaBeLeafRwLocalDsP(ub, bn, xaAirInstDsts(alHead(is)))) {
		return xaBeLeafRwLocalIsP(ub, bn, alTail(is))
	} else {
		return nil
	}
}

// (R0) Split a shared `("cold")` block bn with multiple incoming references into one private copy per reference,
// each repeating the original body exactly (SSA names suffixed `__e<k>`), placed at bn's position.
func xaBeLeafRwR0(ref any, bn any) any {
	b := xaBeLeafRwBlk(ref, bn)
	rs := func() any { if alTruthy(b) { return xaBeLeafRwRefsTo(ref, bn) }; return nil }()
	if ((b == nil) ||
		(!alTruthy(xaBeLeafRwColdP(b))) ||
		(xaListLen(rs) < 2) ||
		alEqual(bn, alHead(alGet(ref, "order"))) ||
		(!(alTruthy(xaBeLeafRwLocalDefsP(ref, b))))) {
		return alSym("fail")
	} else {
		return xaBeLeafRwR0Copies(ref, b, rs, 0, nil)
	}
}

func xaBeLeafRwR0Copies(ref any, b any, rs any, k any, names any) any {
	if (rs == nil) {
		ord := xaBeLeafRwSplice(alGet(ref, "order"), xaBeLeafRbName(b), reverse(names))
		return xaBeLeafRwDirty(
			xaBeLeafRwLog(
				alPut(xaBeLeafRwDelBlk(ref, xaBeLeafRbName(b)), "order", ord),
				[]any{alSym("r0"), xaBeLeafRbName(b), reverse(names)},
			),
		)
	} else {
		sfx := alCat("__e", alStr(k))
		c := xaBeLeafRwRenameBlk(b, sfx)
		if alTruthy(xaBeLeafRwBlk(ref, xaBeLeafRbName(c))) {
			return alSym("fail")
		} else {
			return xaBeLeafRwR0Copies(
				xaBeLeafRwRetarget(
					xaBeLeafRwPutBlk(ref, c),
					nth(0, alHead(rs)),
					nth(1, alHead(rs)),
					xaBeLeafRbName(c),
				),
				b,
				alTail(rs),
				alWrap((k + 1)),
				alCons(xaBeLeafRbName(c), names),
			)
		}
	}
}

func xaBeLeafRwSplice(order any, bn any, names any) any {
	return xaBeLeafRwSpliceAcc(order, bn, names, nil)
}

func xaBeLeafRwSpliceAcc(order any, bn any, names any, acc any) any {
	if (order == nil) {
		return reverse(acc)
	} else if alEqual(alHead(order), bn) {
		return xaRevPrepend(acc, xaAppendFast(names, alTail(order)))
	} else {
		return xaBeLeafRwSpliceAcc(alTail(order), bn, names, alCons(alHead(order), acc))
	}
}

// (R1) Fold the `br` of block bn to a `jump` on a b1 proved constant in the post-fixpoint of the CURRENT ref (or by a
// dominating loop-versioning non-overflow sum bound for `p + i > 0`), then prune unreachable blocks via a CFG walk.
// Keeps cached `an` valid within the current round (dead edges pruned) and clears cached `tch` so subsequent R8 sees
// newly-untouched blocks immediately.
func xaBeLeafRwR1(ref any, bn any) any {
	ra := xaBeLeafRwAn(ref)
	ref1 := alHead(ra)
	an := alTail(ra)
	b := xaBeLeafRwBlk(ref1, bn)
	bi := func() any { if (alEq(an, alSym("fail")) || (b == nil)) { return nil }; return xaBeLeafIvBidx(an, bn) }()
	d0 := func() any { if (alTruthy(bi) && alEqual(xaBeLeafRwTop(b), "br")) { return xaBeLeafIvDecision(an, bi) }; return nil }()
	d := func() any {
		if ((d0 == nil) &&
			alTruthy(bi) &&
			alEqual(xaBeLeafRwTop(b), "br") &&
			alTruthy(xaBeLeafRwR1DomSumP(ref1, an, bi, bn, b))) {
			return alSym("true")
		} else {
			return d0
		}
	}()
	if (d == nil) {
		return alSym("fail")
	} else {
		ta := xaAirTermArgs(xaBeLeafRbTerm(b))
		keep := func() any { if alEq(d, alSym("true")) { return nth(1, ta) }; return nth(2, ta) }()
		tm := xaAirMkTerm(
			"jump",
			[]any{keep},
			xaAirTermSrc(xaBeLeafRbTerm(b)),
			xaAirTermAttrs(xaBeLeafRbTerm(b)),
		)
		return xaBeLeafIvPuts(
			xaBeLeafRwPrune(xaBeLeafRwLog(xaBeLeafRwSetTerm(ref1, bn, tm), []any{alSym("r1"), bn, d})),
			[]any{"tch", nil, "tch-stale", nil},
		)
	}
}

// (R1b) Constant-BigInt comparison collapse at block hn: checks structural `H -> (F, C)` + `bigs` match FIRST
// before computing/reading the post-fixpoint `an` to prove `Z(x) == true`.
func xaBeLeafRwR1b(ref any, hn any) any {
	bigs := alGet(ref, "bigs")
	m := func() any { if (mapp(bigs) && (alLen(bigs) > 0)) { return xaBeLeafRwR1bMatch(ref, bigs, hn) }; return nil }()
	if (m == nil) {
		return alSym("fail")
	} else {
		ra := xaBeLeafRwAn(ref)
		ref1 := alHead(ra)
		an := alTail(ra)
		xn := nth(3, m)
		if (alEq(an, alSym("fail")) ||
			(!(alTruthy(xaBeLeafIvZ(xaBeLeafRwAv(an, hn, []any{alSym("var"), xn})))))) {
			return alSym("fail")
		} else {
			keep := nth(0, m)
			sw := nth(1, m)
			sym := nth(2, m)
			r1 := xaBeLeafRwSetTerm(ref1, hn, xaAirMkTerm("jump", []any{keep}, nil, nil))
			r2 := xaBeLeafRwPrune(r1)
			r3 := xaBeLeafRwSweep(r2, sw)
			return xaBeLeafRwDirty(xaBeLeafRwLog(r3, []any{alSym("r1b"), hn, sym}))
		}
	}
}

// True when every instruction in list is is pure.
func xaBeLeafRwAllPureP(is any) any {
	if (is == nil) {
		return true
	} else if alTruthy(xaBeLeafRwPureP(alHead(is))) {
		return xaBeLeafRwAllPureP(alTail(is))
	} else {
		return nil
	}
}

// Exact boolean result of comparing any 61-bit fixnum `x in [-2^60, 2^60 - 1]` against exact BigInt B outside that range.
func xaBeLeafRwBigCmpEval(rtsym any, bval any, swapped any) any {
	bpos := (bval > 1152921504606846975)
	if alEqual(rtsym, "rt_b_num_eq") {
		return nil
	} else if (alEqual(rtsym, "rt_b_lt") || alEqual(rtsym, "rt_b_le")) {
		if alTruthy(swapped) {
			return (!alTruthy(bpos))
		} else {
			return bpos
		}
	} else if (alEqual(rtsym, "rt_b_gt") || alEqual(rtsym, "rt_b_ge")) {
		if alTruthy(swapped) {
			return bpos
		} else {
			return (!alTruthy(bpos))
		}
	} else {
		return nil
	}
}

// Structural match of the R1b constant-BigInt comparison diamond headed by hn: `(keep-bref sweep-names sym xname)` or nil.
func xaBeLeafRwR1bMatch(ref any, bigs any, hn any) any {
	hb := xaBeLeafRwBlk(ref, hn)
	ta := func() any { if (alTruthy(hb) && alEqual(xaBeLeafRwTop(hb), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(hb)) }; return nil }()
	c := func() any { if alTruthy(ta) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
	fn := func() any { if alTruthy(ta) { return nth(1, nth(1, ta)) }; return nil }()
	cn := func() any { if alTruthy(ta) { return nth(1, nth(2, ta)) }; return nil }()
	fb := func() any { if alTruthy(fn) { return xaBeLeafRwBlk(ref, fn) }; return nil }()
	cb := func() any { if alTruthy(cn) { return xaBeLeafRwBlk(ref, cn) }; return nil }()
	if (!(alTruthy(c) &&
		alTruthy(fb) &&
		alTruthy(cb) &&
		(!(alEqual(fn, cn))) &&
		(nth(2, nth(1, ta)) == nil) &&
		(nth(2, nth(2, ta)) == nil) &&
		alTruthy(xaBeLeafRwColdP(cb)) &&
		(xaListLen(xaBeLeafRbInsts(cb)) == 3) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, fn, hn, 1)) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, cn, hn, 2)) &&
		alTruthy(xaBeLeafRwAllPureP(xaBeLeafRbInsts(fb))) &&
		alTruthy(xaBeLeafRwLocalDefsP(ref, fb)) &&
		alTruthy(xaBeLeafRwLocalDefsP(ref, cb)))) {
		return nil
	} else {
		cis := xaBeLeafRbInsts(cb)
		ctm := xaBeLeafRbTerm(cb)
		cta := func() any { if alEqual(xaBeLeafRwTop(cb), "br") { return xaAirTermArgs(ctm) }; return nil }()
		i0 := func() any { if alTruthy(cta) { return nth(0, cis) }; return nil }()
		i1 := func() any { if alTruthy(i0) { return nth(1, cis) }; return nil }()
		i2 := func() any { if alTruthy(i0) { return nth(2, cis) }; return nil }()
		rts := func() any { if alTruthy(i0) { return xaBeLeafRwRtSym(i0) }; return "" }()
		cOk := alAnd(
			i0,
			func() any {
				return alAnd(
					(alEqual(rts, "rt_b_lt") ||
						alEqual(rts, "rt_b_le") ||
						alEqual(rts, "rt_b_gt") ||
						alEqual(rts, "rt_b_ge") ||
						alEqual(rts, "rt_b_num_eq")),
					func() any {
						return alAnd(
							(xaListLen(xaAirInstArgs(i0)) == 3),
							func() any {
								return alAnd(
									alEqual(xaBeLeafRwOp(i1), "l.val.bits"),
									func() any {
										return alAnd(
											xaBeLeafRwVarP(xaBeLeafRwArg(i1, 0), xaBeLeafRwD0(i0)),
											func() any {
												return alAnd(
													alEqual(xaBeLeafRwOp(i2), "l.ne"),
													func() any {
														return alAnd(
															alOr(
																alAnd(
																	xaBeLeafRwVarP(xaBeLeafRwArg(i2, 0), xaBeLeafRwD0(i1)),
																	func() any {
																		return xaBeLeafRwImmP(xaBeLeafRwArg(i2, 1), 7)
																	},
																),
																func() any {
																	return alAnd(
																		xaBeLeafRwVarP(xaBeLeafRwArg(i2, 1), xaBeLeafRwD0(i1)),
																		func() any {
																			return xaBeLeafRwImmP(xaBeLeafRwArg(i2, 0), 7)
																		},
																	)
																},
															),
															func() any {
																return xaBeLeafRwVarP(alHead(cta), xaBeLeafRwD0(i2))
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
		a1 := func() any { if alTruthy(cOk) { return xaBeLeafRwVname(xaBeLeafRwArg(i0, 1)) }; return nil }()
		a2 := func() any { if alTruthy(cOk) { return xaBeLeafRwVname(xaBeLeafRwArg(i0, 2)) }; return nil }()
		k1 := func() any { if alTruthy(a1) { return xaBeLeafRwR1bBigSym(ref, bigs, a1) }; return nil }()
		k2 := func() any { if alTruthy(a2) { return xaBeLeafRwR1bBigSym(ref, bigs, a2) }; return nil }()
		sw := alAnd(k1, func() any { return (k2 == nil) })
		kn := func() any {
			if (alTruthy(k2) && (k1 == nil)) {
				return a2
			} else if alTruthy(sw) {
				return a1
			} else {
				return nil
			}
		}()
		sym := func() any {
			if (alTruthy(k2) && (k1 == nil)) {
				return k2
			} else if alTruthy(sw) {
				return k1
			} else {
				return nil
			}
		}()
		xn := func() any {
			if (alTruthy(k2) && (k1 == nil)) {
				return a1
			} else if alTruthy(sw) {
				return a2
			} else {
				return nil
			}
		}()
		swp := func() any { if (alTruthy(kn) && alTruthy(xn) && alEqual(xaBeLeafRwTy(ref, xn), "val")) { return xaBeLeafRwR1bTagChain(ref, c, kn) }; return nil }()
		if (swp == nil) {
			return nil
		} else {
			return []any{
				func() any { if alTruthy(xaBeLeafRwBigCmpEval(rts, alGet(bigs, sym), sw)) { return nth(1, cta) }; return nth(2, cta) }(),
				xaAppendFast(swp, []any{kn}),
				sym,
				xn,
			}
		}
	}
}

// Immutable module BigInt symbol of `(h.const (data sym))` value vn when `bigs[sym]` is outside 61-bit fixnum range.
func xaBeLeafRwR1bBigSym(ref any, bigs any, vn any) any {
	hi := xaBeLeafRwDop(ref, vn, "h.const")
	a0 := func() any { if (alTruthy(hi) && alEqual(xaBeLeafRwDty(hi), "val")) { return xaBeLeafRwArg(hi, 0) }; return nil }()
	sym := func() any { if (pairp(a0) && alEq(alHead(a0), alSym("imm-data"))) { return alStr(nth(1, a0)) }; return nil }()
	bv := func() any { if (alTruthy(sym) && alHas(bigs, sym)) { return alGet(bigs, sym) }; return nil }()
	if (numberp(bv) && (!f64p(bv)) && (!alTruthy(xaBeLeafIvFixP(bv)))) {
		return sym
	} else {
		return nil
	}
}

// Verify `c = (l.eq (l.and (l.or _ wk | wk) 7) 0)` where `wk = (l.val.bits kn)`: returns dead chain names or nil.
func xaBeLeafRwR1bTagChain(ref any, c any, kn any) any {
	ci := xaBeLeafRwDop(ref, c, "l.eq")
	tv := func() any {
		if (ci == nil) {
			return nil
		} else if alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1), 0)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0))
		} else if alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 0), 0)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ci, 1))
		} else {
			return nil
		}
	}()
	ti := xaBeLeafRwDop(ref, tv, "l.and")
	mv := func() any {
		if (ti == nil) {
			return nil
		} else if alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 1), 7)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ti, 0))
		} else if alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 0), 7)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ti, 1))
		} else {
			return nil
		}
	}()
	oi := xaBeLeafRwDop(ref, mv, "l.or")
	wk := func() any {
		if (alTruthy(mv) && alTruthy(xaBeLeafRwWordOfP(ref, mv, kn))) {
			return mv
		} else if (alTruthy(oi) && alTruthy(xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(oi, 0)), kn))) {
			return xaBeLeafRwVname(xaBeLeafRwArg(oi, 0))
		} else if (alTruthy(oi) && alTruthy(xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(oi, 1)), kn))) {
			return xaBeLeafRwVname(xaBeLeafRwArg(oi, 1))
		} else {
			return nil
		}
	}()
	if alTruthy(wk) {
		return []any{c, tv, mv, wk}
	} else {
		return nil
	}
}

// (R1bt) Constant-BigInt tag-6 non-fixnum branch fold at block hn: any `(br c T F)` where `c` is
// `(l.eq (l.and (l.or _ wk | wk) 7) 0)` and `wk = (l.val.bits kn)` for an immutable out-of-fixnum module BigInt
// constant `kn` (`bigs[sym]`) is unconditionally false (tag 6 sets bits 1..2), so `hn` folds to `(jump F)`.
func xaBeLeafRwR1bt(ref any, hn any) any {
	bigs := alGet(ref, "bigs")
	hb := func() any { if (mapp(bigs) && (alLen(bigs) > 0)) { return xaBeLeafRwBlk(ref, hn) }; return nil }()
	ta := func() any { if (alTruthy(hb) && alEqual(xaBeLeafRwTop(hb), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(hb)) }; return nil }()
	c := func() any { if alTruthy(ta) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
	m := func() any { if alTruthy(c) { return xaBeLeafRwR1btMatch(ref, bigs, c) }; return nil }()
	if (m == nil) {
		return alSym("fail")
	} else {
		r1 := xaBeLeafRwSetTerm(ref, hn, xaAirMkTerm("jump", []any{nth(2, ta)}, nil, nil))
		r2 := xaBeLeafRwPrune(r1)
		r3 := xaBeLeafRwSweep(r2, alTail(m))
		return xaBeLeafRwDirty(xaBeLeafRwLog(r3, []any{alSym("r1bt"), hn, alHead(m)}))
	}
}

func xaBeLeafRwR1btMatch(ref any, bigs any, c any) any {
	ci := xaBeLeafRwDop(ref, c, "l.eq")
	tv := func() any {
		if (ci == nil) {
			return nil
		} else if alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1), 0)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0))
		} else if alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 0), 0)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ci, 1))
		} else {
			return nil
		}
	}()
	ti := xaBeLeafRwDop(ref, tv, "l.and")
	mv := func() any {
		if (ti == nil) {
			return nil
		} else if alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 1), 7)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ti, 0))
		} else if alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 0), 7)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ti, 1))
		} else {
			return nil
		}
	}()
	oi := xaBeLeafRwDop(ref, mv, "l.or")
	hit := func() any {
		if (mv == nil) {
			return nil
		} else if alTruthy(xaBeLeafRwR1btWord(ref, bigs, mv)) {
			return alCons(mv, xaBeLeafRwR1btWord(ref, bigs, mv))
		} else if (alTruthy(oi) && alTruthy(xaBeLeafRwR1btWord(ref, bigs, xaBeLeafRwVname(xaBeLeafRwArg(oi, 0))))) {
			return alCons(xaBeLeafRwVname(xaBeLeafRwArg(oi, 0)), xaBeLeafRwR1btWord(ref, bigs, xaBeLeafRwVname(xaBeLeafRwArg(oi, 0))))
		} else if (alTruthy(oi) && alTruthy(xaBeLeafRwR1btWord(ref, bigs, xaBeLeafRwVname(xaBeLeafRwArg(oi, 1))))) {
			return alCons(xaBeLeafRwVname(xaBeLeafRwArg(oi, 1)), xaBeLeafRwR1btWord(ref, bigs, xaBeLeafRwVname(xaBeLeafRwArg(oi, 1))))
		} else {
			return nil
		}
	}()
	if alTruthy(hit) {
		return alCons(alTail(alTail(hit)), []any{c, tv, mv, alHead(hit), alHead(alTail(hit))})
	} else {
		return nil
	}
}

func xaBeLeafRwR1btWord(ref any, bigs any, w any) any {
	wi := xaBeLeafRwDop(ref, w, "l.val.bits")
	kn := func() any { if alTruthy(wi) { return xaBeLeafRwVname(xaBeLeafRwArg(wi, 0)) }; return nil }()
	sym := func() any { if alTruthy(kn) { return xaBeLeafRwR1bBigSym(ref, bigs, kn) }; return nil }()
	if alTruthy(sym) {
		return alCons(kn, sym)
	} else {
		return nil
	}
}

// (R2) Invariant I1 sandbox fold at the `br` of block bn: ONLY `(l.tc.load i64 sandbox) == 2 -> false` and
// `!= 2 -> true` (never `== 0`, `== 3`, or a bare value use), deleting the compare and, when its only use was that
// compare, the then-dead `l.tc.load`.
func xaBeLeafRwR2(ref any, bn any) any {
	b := xaBeLeafRwBlk(ref, bn)
	ta := func() any { if (alTruthy(b) && alEqual(xaBeLeafRwTop(b), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
	cn := func() any { if alTruthy(ta) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
	ci := func() any { if alTruthy(cn) { return xaBeLeafRwDinst(ref, cn) }; return nil }()
	cop := func() any { if alTruthy(ci) { return xaBeLeafRwOp(ci) }; return "" }()
	tn := func() any { if alTruthy(ci) { return xaBeLeafRwSbOperand(ref, ci) }; return nil }()
	if ((tn == nil) ||
		(!(alEqual(cop, "l.eq") || alEqual(cop, "l.ne"))) ||
		(!(xaBeLeafRwNuses(ref, cn) == 1))) {
		return alSym("fail")
	} else {
		keep := func() any { if alEqual(cop, "l.eq") { return nth(2, ta) }; return nth(1, ta) }()
		r1 := xaBeLeafRwSetTerm(
			ref,
			bn,
			xaAirMkTerm("jump", []any{keep}, xaAirTermSrc(xaBeLeafRbTerm(b)), nil),
		)
		r2 := xaBeLeafRwDelDef(r1, cn, alSym("r2"))
		r3 := func() any { if (xaBeLeafRwNuses(r2, tn) == 0) { return xaBeLeafRwDelDef(r2, tn, alSym("r2")) }; return r2 }()
		return xaBeLeafRwDirty(xaBeLeafRwPrune(xaBeLeafRwLog(r3, []any{alSym("r2"), bn})))
	}
}

// (R2z) Invariant I1 sandbox fold on a zext'd compare `z = (l.zext i64 (l.eq|l.ne (l.tc.load i64 sandbox) 2))`
// (emitted by `-O2` loop versioning): `== 2 -> 0`, `!= 2 -> 1`, deleting z, the compare, and the then-dead `l.tc.load`.
func xaBeLeafRwR2z(ref any, zn any) any {
	zi := xaBeLeafRwDop(ref, zn, "l.zext")
	zas := func() any { if alTruthy(zi) { return xaAirInstArgs(zi) }; return nil }()
	cn := func() any {
		if (alTruthy(zi) &&
			alEqual(xaBeLeafRwDty(zi), "i64") &&
			(xaListLen(zas) == 2) &&
			pairp(alHead(zas)) &&
			alEq(alHead(alHead(zas)), alSym("imm-type")) &&
			alEqual(alStr(nth(1, alHead(zas))), "i64")) {
			return xaBeLeafRwVname(nth(1, zas))
		} else {
			return nil
		}
	}()
	ci := func() any { if alTruthy(cn) { return xaBeLeafRwDinst(ref, cn) }; return nil }()
	cop := func() any { if alTruthy(ci) { return xaBeLeafRwOp(ci) }; return "" }()
	tn := func() any { if alTruthy(ci) { return xaBeLeafRwSbOperand(ref, ci) }; return nil }()
	if ((tn == nil) ||
		(!(alEqual(cop, "l.eq") || alEqual(cop, "l.ne"))) ||
		(!(xaBeLeafRwNuses(ref, cn) == 1))) {
		return alSym("fail")
	} else {
		imm := []any{alSym("imm-i"), func() any { if alEqual(cop, "l.eq") { return 0 }; return 1 }()}
		r1 := xaBeLeafRwDelDef(xaBeLeafRwSubst(ref, zn, imm), zn, alSym("r2"))
		r2 := xaBeLeafRwDelDef(r1, cn, alSym("r2"))
		r3 := func() any { if (xaBeLeafRwNuses(r2, tn) == 0) { return xaBeLeafRwDelDef(r2, tn, alSym("r2")) }; return r2 }()
		return xaBeLeafRwDirty(xaBeLeafRwLog(r3, []any{alSym("r2z"), zn}))
	}
}

// Name of the `(l.tc.load (type i64) (sym sandbox))` operand of compare ci against the immediate 2, else nil.
func xaBeLeafRwSbOperand(ref any, ci any) any {
	as := xaAirInstArgs(ci)
	a := func() any { if pairp(as) { return alHead(as) }; return nil }()
	b := func() any { if (pairp(as) && pairp(alTail(as))) { return nth(1, as) }; return nil }()
	vn := func() any {
		if (alTruthy(xaBeLeafRwVname(a)) && alEqual(b, []any{alSym("imm-i"), 2})) {
			return xaBeLeafRwVname(a)
		} else if (alTruthy(xaBeLeafRwVname(b)) && alEqual(a, []any{alSym("imm-i"), 2})) {
			return xaBeLeafRwVname(b)
		} else {
			return nil
		}
	}()
	ti := func() any { if alTruthy(vn) { return xaBeLeafRwDinst(ref, vn) }; return nil }()
	if (alTruthy(ti) && alEqual(xaBeLeafRwOp(ti), "l.tc.load") && alTruthy(xaBeLeafRwSbLoadP(ti))) {
		return vn
	} else {
		return nil
	}
}

func xaBeLeafRwSbLoadP(ti any) any {
	as := xaAirInstArgs(ti)
	return (alEqual(xaBeLeafRwDty(ti), "i64") &&
		(xaListLen(as) == 2) &&
		pairp(alHead(as)) &&
		alEq(alHead(alHead(as)), alSym("imm-type")) &&
		alEqual(alStr(nth(1, alHead(as))), "i64") &&
		pairp(nth(1, as)) &&
		alEq(alHead(nth(1, as)), alSym("imm-sym")) &&
		alEqual(alStr(nth(1, nth(1, as))), "sandbox"))
}

// Positive purity whitelist (Sol R1 A2): the ONLY opcodes R10 and the transaction sweeps may delete once dead, and the
// only ones the Section 3.4 (b) effect trace omits. An opcode is pure only when it is listed here AND the AIR operation
// table (`xa-air-op-info`) gives it a zero effect mask, so an opcode whose AIR semantics allocate, read, write, trap,
// divide or synchronize (`l.xadd`, `l.cas`, `l.alloc.fill`, `l.sys`, `l.fence`, ...) and every unknown or future opcode
// is effectful. FP ops (status flags), `l.cvt.*` and `l.bitcast` stay effectful by design although their mask is 0.
func xaBeLeafRwPureOpP(op any) any {
	return alAnd(
		alOr(
			alEqual(op, "h.const"),
			func() any {
				return alOr(
					alEqual(op, "l.tag"),
					func() any {
						return alOr(alEqual(op, "l.popcnt"), func() any { return xaBeLeafRwPreOpP(op) })
					},
				)
			},
		),
		func() any {
			return func() any {
				oi := xaAirOpInfo(op)
				return (pairp(oi) && alEqual(nth(4, oi), 0))
			}()
		},
	)
}

// Conservative effect classifier of the independent replay effect accounting (Section 3.4 (b)): every opcode outside
// the purity whitelist is traced (allocation, memory, TC, calls, divisions, FP, atomics, syscalls, unknown ops).
func xaBeLeafRwEffectOpP(op any) any {
	return (!alTruthy(xaBeLeafRwPureOpP(op)))
}

// True when ins is a pure instruction R10 may delete once dead (never an effect-traced op or a trap).
func xaBeLeafRwPureP(ins any) any {
	return xaBeLeafRwPureOpP(xaBeLeafRwOp(ins))
}

// (R10) Delete the pure instruction defining nm when none of its destinations has a remaining use (O(1) `defm`/`uc`
// lookup plus O(I) instruction-list prefix rebuild via `del-def`). Preserves live values, CFG edges, and dominance
// (`an` stays valid); cached `tch` stays a conservative over-approximation (deleting a dead pure non-PRE `h.const` can
// leave a stale positive bit that only declines a subsequent R8 until round reset/invalidation, never falsely allows one).
func xaBeLeafRwR10(ref any, nm any) any {
	ins := xaBeLeafRwDinst(ref, nm)
	if ((ins == nil) ||
		(!alTruthy(xaBeLeafRwPureP(ins))) ||
		(!(alTruthy(xaBeLeafRwAllDeadP(ref, xaBeX64LeafNames(xaAirInstDsts(ins), nil)))))) {
		return alSym("fail")
	} else {
		return xaBeLeafRwDelDef(ref, nm, alSym("r10"))
	}
}

func xaBeLeafRwAllDeadP(ref any, ns any) any {
	if (ns == nil) {
		return true
	} else if (xaBeLeafRwNuses(ref, alHead(ns)) == 0) {
		return xaBeLeafRwAllDeadP(ref, alTail(ns))
	} else {
		return nil
	}
}

// (R10p) Prune unused parameter j of non-entry block bn together with the matching argument of EVERY incoming CFG
// reference, touching only predecessor blocks in `preds[bn]` (work scales with target parameter width plus the total
// inspected predecessor terminator and operand size, including multi-arm switches, not the whole CFG). Preserves
// live values, CFG edges, dominance, and conservative `an`/`tch`.
// (R10s) Substitute and remove all block parameters of non-entry block `bn` when it has exactly one incoming edge
// `(pbn slot args)` with `pbn != bn` (so `pbn` strictly dominates `bn` and every `args[j]` dominates all uses of `ps[j]`).
func xaBeLeafRwR10s(ref any, bn any) any {
	b := xaBeLeafRwBlk(ref, bn)
	ps := func() any { if alTruthy(b) { return xaBeLeafRbParams(b) }; return nil }()
	rs := func() any { if (alTruthy(ps) && (!(alEqual(bn, alHead(alGet(ref, "order")))))) { return xaBeLeafRwRefsTo(ref, bn) }; return nil }()
	if (!(pairp(rs) &&
		(alTail(rs) == nil) &&
		(!(alEqual(nth(0, alHead(rs)), bn))) &&
		(xaListLen(nth(2, alHead(rs))) == xaListLen(ps)))) {
		return alSym("fail")
	} else {
		pbn := nth(0, alHead(rs))
		as := nth(2, alHead(rs))
		r1 := xaBeLeafRwR10sSubst(ref, ps, as)
		r2 := func() any { if alEq(r1, alSym("fail")) { return alSym("fail") }; return xaBeLeafRwR10sDrop(r1, pbn, bn, alWrap((xaListLen(ps) - 1))) }()
		if alEq(r2, alSym("fail")) {
			return alSym("fail")
		} else {
			return xaBeLeafRwDirty(xaBeLeafRwLog(r2, []any{alSym("r10s"), bn}))
		}
	}
}

// Substitute each parameter of ps by its argument in as, checking and threading return provenance (`rp`) step by step
// as `xa-be-leaf-rw-r10m-subst` does: 'fail when a parameter's `rp` differs from its `var` argument's current one (so
// a kept unsigned `u64` join of R3 is never merged into its signed word, and one argument feeding two parameters of
// different `rp` fails at the second) or when a parameter with `rp` receives an immediate; otherwise the parameter's
// `rp` and `vb` marks carry over to the argument and the parameter's own `rp` entry is dropped.
func xaBeLeafRwR10sSubst(ref any, ps any, as any) any {
	if ((ps == nil) || (as == nil)) {
		return ref
	} else {
		pn := xaAirVParamName(alHead(ps))
		an := xaBeLeafRwVname(alHead(as))
		rp := func() any { if mapp(alGet(ref, "rp")) { return alGet(ref, "rp") }; return map[any]any{} }()
		vb := func() any { if (alGet(ref, "vb") == nil) { return map[any]any{} }; return alGet(ref, "vb") }()
		prp := func() any { if alHas(rp, pn) { return alGet(rp, pn) }; return nil }()
		arp := func() any { if (alTruthy(an) && alHas(rp, an)) { return alGet(rp, an) }; return nil }()
		if ((alTruthy(prp) && (an == nil)) || (alTruthy(prp) && alTruthy(arp) && (!(alEq(prp, arp))))) {
			return alSym("fail")
		} else {
			r1 := xaBeLeafRwSubst(ref, pn, alHead(as))
			m1 := func() any { if alTruthy(prp) { return alDel(func() any { if (arp == nil) { return alPut(rp, an, prp) }; return rp }(), pn) }; return rp }()
			r2 := alPut(r1, "rp", m1)
			r3 := func() any { if (alTruthy(an) && alHas(vb, pn)) { return alPut(r2, "vb", alPut(vb, an, true)) }; return r2 }()
			return xaBeLeafRwR10sSubst(r3, alTail(ps), alTail(as))
		}
	}
}

func xaBeLeafRwR10sDrop(ref any, pbn any, bn any, j any) any {
	if (j < 0) {
		return ref
	} else {
		b := xaBeLeafRwBlk(ref, bn)
		return xaBeLeafRwR10sDrop(
			xaBeLeafRwDropArgRefs(
				xaBeLeafRwPutBlk(
					ref,
					xaBeLeafRbMk(
						bn,
						xaBeLeafRwDropNth(xaBeLeafRbParams(b), j),
						xaBeLeafRbInsts(b),
						xaBeLeafRbTerm(b),
						xaBeLeafRbAttrs(b),
					),
				),
				[]any{pbn},
				bn,
				j,
			),
			pbn,
			bn,
			alWrap((j - 1)),
		)
	}
}

func xaBeLeafRwR10p(ref any, bn any, j any) any {
	b := xaBeLeafRwBlk(ref, bn)
	ps := func() any { if alTruthy(b) { return xaBeLeafRbParams(b) }; return nil }()
	pn := func() any { if (alTruthy(ps) && (j < xaListLen(ps))) { return xaAirVParamName(nth(j, ps)) }; return nil }()
	if ((pn == nil) || alEqual(bn, alHead(alGet(ref, "order"))) || (!(xaBeLeafRwNuses(ref, pn) == 0))) {
		return alSym("fail")
	} else {
		pr := alGet(ref, "preds")
		pns := func() any { if alHas(pr, bn) { return mapKeys(alGet(pr, bn)) }; return nil }()
		return xaBeLeafRwLog(
			xaBeLeafRwDropArgRefs(
				xaBeLeafRwPutBlk(
					ref,
					xaBeLeafRbMk(
						bn,
						xaBeLeafRwDropNth(ps, j),
						xaBeLeafRbInsts(b),
						xaBeLeafRbTerm(b),
						xaBeLeafRbAttrs(b),
					),
				),
				pns,
				bn,
				j,
			),
			[]any{alSym("r10p"), bn, pn},
		)
	}
}

func xaBeLeafRwDropNth(xs any, j any) any {
	return xaBeLeafRwDropNthAcc(xs, j, nil)
}

func xaBeLeafRwDropNthAcc(xs any, j any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (j == 0) {
		return xaRevPrepend(acc, alTail(xs))
	} else {
		return xaBeLeafRwDropNthAcc(alTail(xs), alWrap((j - 1)), alCons(alHead(xs), acc))
	}
}

func xaBeLeafRwDropArgRefs(ref any, names any, bn any, j any) any {
	if (names == nil) {
		return ref
	} else {
		tm := xaBeLeafRbTerm(xaBeLeafRwBlk(ref, alHead(names)))
		return xaBeLeafRwDropArgRefs(
			xaBeLeafRwSetTerm(
				ref,
				alHead(names),
				xaAirMkTerm(
					xaAirTermOp(tm),
					xaBeLeafRwDropArgOps(xaAirTermArgs(tm), bn, j),
					xaAirTermSrc(tm),
					xaAirTermAttrs(tm),
				),
			),
			alTail(names),
			bn,
			j,
		)
	}
}

func xaBeLeafRwDropArgOps(os any, bn any, j any) any {
	return xaBeLeafRwDropArgAcc(os, bn, j, nil)
}

func xaBeLeafRwDropArgAcc(os any, bn any, j any, acc any) any {
	if (os == nil) {
		return reverse(acc)
	} else if (pairp(alHead(os)) &&
		alEq(alHead(alHead(os)), alSym("blk-ref")) &&
		alEqual(nth(1, alHead(os)), bn)) {
		return xaBeLeafRwDropArgAcc(
			alTail(os),
			bn,
			j,
			alCons([]any{alSym("blk-ref"), bn, xaBeLeafRwDropNth(nth(2, alHead(os)), j)}, acc),
		)
	} else if (pairp(alHead(os)) &&
		alEq(alHead(alHead(os)), alSym("sw-arm")) &&
		pairp(nth(2, alHead(os))) &&
		alEqual(nth(1, nth(2, alHead(os))), bn)) {
		return xaBeLeafRwDropArgAcc(
			alTail(os),
			bn,
			j,
			alCons([]any{
				alSym("sw-arm"),
				nth(1, alHead(os)),
				[]any{alSym("blk-ref"), bn, xaBeLeafRwDropNth(nth(2, nth(2, alHead(os))), j)},
			}, acc),
		)
	} else {
		return xaBeLeafRwDropArgAcc(alTail(os), bn, j, alCons(alHead(os), acc))
	}
}

// (R10m) Merge non-cold single-predecessor jump successor `tgt` into non-cold block `pn` when `pn` ends in
// `(jump tgt args)` (all block-arg values are `var`s so R6/R9 operand forms stay intact, `tgt != pn`, `tgt != entry`,
// `tgt` is non-cold and not a `trap` block, and `tgt`'s sole incoming CFG reference is `pn` slot 0). Eliminates
// trivial straight-line jump chains left behind by folded fixnum/FFI/sandbox guards before the post-unbox block cap.
func xaBeLeafRwR10m(ref any, pn any) any {
	pb := xaBeLeafRwBlk(ref, pn)
	ta := func() any { if (alTruthy(pb) && (!alTruthy(xaBeLeafRwColdP(pb))) && alEqual(xaBeLeafRwTop(pb), "jump")) { return xaAirTermArgs(xaBeLeafRbTerm(pb)) }; return nil }()
	bref := func() any { if (pairp(ta) && pairp(alHead(ta)) && alEq(alHead(alHead(ta)), alSym("blk-ref"))) { return alHead(ta) }; return nil }()
	tgt := func() any { if alTruthy(bref) { return nth(1, bref) }; return nil }()
	jargs := func() any { if alTruthy(bref) { return nth(2, bref) }; return nil }()
	tb := func() any { if (alTruthy(tgt) && (!(alEqual(tgt, pn))) && (!(alEqual(tgt, alHead(alGet(ref, "order")))))) { return xaBeLeafRwBlk(ref, tgt) }; return nil }()
	rs := func() any { if alTruthy(tb) { return xaBeLeafRwRefsTo(ref, tgt) }; return nil }()
	tps := func() any { if alTruthy(tb) { return xaBeLeafRbParams(tb) }; return nil }()
	cv := alGet(ref, "conv")
	if (!(alTruthy(tb) &&
		(!alTruthy(xaBeLeafRwColdP(tb))) &&
		(!(alEqual(xaBeLeafRwTop(tb), "trap"))) &&
		(!(mapp(cv) && (alHas(cv, pn) || alHas(cv, tgt)))) &&
		pairp(rs) &&
		(alTail(rs) == nil) &&
		alEqual(nth(0, alHead(rs)), pn) &&
		(nth(1, alHead(rs)) == 0) &&
		(xaListLen(tps) == xaListLen(jargs)) &&
		alTruthy(xaBeLeafRwAllVarsP(jargs)) &&
		(!(alTruthy(xaBeLeafRwNamesAnyP(jargs, xaBeX64LeafNames(tps, nil))))))) {
		return alSym("fail")
	} else {
		r1 := xaBeLeafRwR10mSubst(ref, tps, jargs)
		if alEq(r1, alSym("fail")) {
			return alSym("fail")
		} else {
			pb1 := xaBeLeafRwBlk(r1, pn)
			tb1 := xaBeLeafRwBlk(r1, tgt)
			mb := xaBeLeafRbMk(
				pn,
				xaBeLeafRbParams(pb1),
				xaAppendFast(xaBeLeafRbInsts(pb1), xaBeLeafRbInsts(tb1)),
				xaBeLeafRbTerm(tb1),
				xaBeLeafRbAttrs(pb1),
			)
			r2 := alPut(xaBeLeafRwPutBlk(xaBeLeafRwDelBlk(r1, tgt), mb), "order", xaBeLeafRwListRm(alGet(r1, "order"), tgt))
			ex := alGet(r1, "r8ncro-excl")
			r3 := func() any { if (mapp(ex) && alTruthy(alGet(ex, tgt))) { return alPut(r2, "r8ncro-excl", alPut(alPut(ex, tgt, nil), pn, true)) }; return r2 }()
			return xaBeLeafRwDirty(xaBeLeafRwLog(r3, []any{alSym("r10m"), pn, tgt}))
		}
	}
}

// True when every operand in os is a `(var nm)`.
func xaBeLeafRwAllVarsP(os any) any {
	if (os == nil) {
		return true
	} else if alTruthy(xaBeLeafRwVname(alHead(os))) {
		return xaBeLeafRwAllVarsP(alTail(os))
	} else {
		return nil
	}
}

// Substitute merged block parameters `tps` with their single-edge `var` arguments `jargs`, propagating `vb`/`rp`.
func xaBeLeafRwR10mSubst(ref any, tps any, jargs any) any {
	if (tps == nil) {
		return ref
	} else {
		pnm := alHead(alHead(tps))
		anm := xaBeLeafRwVname(alHead(jargs))
		rp := alGet(ref, "rp")
		vb := func() any { if (alGet(ref, "vb") == nil) { return map[any]any{} }; return alGet(ref, "vb") }()
		prp := func() any { if (alTruthy(rp) && alHas(rp, pnm)) { return alGet(rp, pnm) }; return nil }()
		arp := func() any { if (alTruthy(rp) && alHas(rp, anm)) { return alGet(rp, anm) }; return nil }()
		if (alTruthy(prp) && alTruthy(arp) && (!(alEq(prp, arp)))) {
			return alSym("fail")
		} else {
			r1 := xaBeLeafRwSubst(ref, pnm, alHead(jargs))
			r2 := func() any { if alTruthy(prp) { return alPut(r1, "rp", alDel(alPut(alGet(r1, "rp"), anm, prp), pnm)) }; return r1 }()
			r3 := func() any { if alHas(vb, pnm) { return alPut(r2, "vb", alPut(vb, anm, true)) }; return r2 }()
			return xaBeLeafRwR10mSubst(r3, alTail(tps), alTail(jargs))
		}
	}
}

// R8 footprint (Theorem 2 dead cold-boxing, Sol R1 A3, Sol R2-M1; Sections 3.4-3.5), checked over the WHOLE block:
// only PRE_OPS instructions and dead boxing (a fresh `l.alloc`, an `l.store` whose DESTINATION operand is such a box and
// whose type, offset and value operands name no box, an `l.tag` of a box) precede the single slow `call.rt`, which MUST
// be the block's LAST instruction, immediately before its `ret` / `jump` / `br` / `trap` terminator: no instruction,
// not even a pure one, follows the call. A block without a call must end in `trap`. Every box and tagged box stays
// private: read only by instructions of the block (its stores as their destination, its tag, the terminal call), never
// by a terminator or another block. Returns t or nil.
func xaBeLeafRwR8BodyOkP(ref any, b any) any {
	r := xaBeLeafRwR8Scan(xaBeLeafRbInsts(b), nil, nil, nil, nil)
	return alAnd(
		(!(alEq(r, alSym("fail")))),
		func() any {
			return alAnd(
				func() any { if alTruthy(nth(0, r)) { return xaBeX64LeafInP(xaBeLeafRwTop(b), []any{"ret", "jump", "br", "trap"}) }; return alEqual(xaBeLeafRwTop(b), "trap") }(),
				func() any {
					return alAnd(
						xaBeLeafRwR8PrivateP(ref, xaBeLeafRbName(b), xaAppendFast(nth(1, r), nth(2, r))),
						func() any {
							return xaBeLeafRwLocalNamesP(ref, xaBeLeafRbName(b), nth(3, r))
						},
					)
				},
			)
		},
	)
}

// Scan state `(call-p boxes tags consts)` after instructions is, or 'fail (a second call, or any instruction after the call).
func xaBeLeafRwR8Scan(is any, callP any, boxes any, tags any, consts any) any {
	if (is == nil) {
		return []any{callP, boxes, tags, consts}
	} else {
		i := alHead(is)
		op := xaBeLeafRwOp(i)
		as := xaAirInstArgs(i)
		bt := xaAppendFast(boxes, tags)
		if alTruthy(callP) {
			return alSym("fail")
		} else if alEqual(op, "call.rt") {
			return xaBeLeafRwR8Scan(alTail(is), true, boxes, tags, consts)
		} else if alTruthy(xaBeLeafRwPreInstP(i)) {
			if alTruthy(xaBeLeafRwNamesAnyP(as, bt)) {
				return alSym("fail")
			} else {
				return xaBeLeafRwR8Scan(alTail(is), nil, boxes, tags, consts)
			}
		} else if (alEqual(op, "h.const") && alTruthy(xaBeLeafRwD0(i))) {
			return xaBeLeafRwR8Scan(alTail(is), nil, boxes, tags, alCons(xaBeLeafRwD0(i), consts))
		} else if (alEqual(op, "l.alloc") &&
			(!(alTruthy(xaBeLeafRwNamesAnyP(as, bt)))) &&
			alTruthy(xaBeLeafRwD0(i))) {
			return xaBeLeafRwR8Scan(alTail(is), nil, alCons(xaBeLeafRwD0(i), boxes), tags, consts)
		} else if (alEqual(op, "l.store") &&
			(xaListLen(as) == 4) &&
			alTruthy(xaBeLeafRwVname(nth(1, as))) &&
			alTruthy(member(xaBeLeafRwVname(nth(1, as)), boxes)) &&
			(!(alTruthy(xaBeLeafRwNamesAnyP([]any{nth(0, as), nth(2, as), nth(3, as)}, bt))))) {
			return xaBeLeafRwR8Scan(alTail(is), nil, boxes, tags, consts)
		} else if (alEqual(op, "l.tag") &&
			(xaListLen(as) == 2) &&
			alTruthy(xaBeLeafRwVname(alHead(as))) &&
			alTruthy(member(xaBeLeafRwVname(alHead(as)), boxes)) &&
			(!(alTruthy(xaBeLeafRwNamesAnyP(alTail(as), bt)))) &&
			alTruthy(xaBeLeafRwD0(i))) {
			return xaBeLeafRwR8Scan(alTail(is), nil, boxes, alCons(xaBeLeafRwD0(i), tags), consts)
		} else {
			return alSym("fail")
		}
	}
}

// True when some operand of os reads a name of ns.
func xaBeLeafRwNamesAnyP(os any, ns any) any {
	if (ns == nil) {
		return nil
	} else if (xaBeLeafRwCountOps(os, alHead(ns), 0) > 0) {
		return true
	} else {
		return xaBeLeafRwNamesAnyP(os, alTail(ns))
	}
}

// True when every read of every name of ns is an instruction of block bn (no terminator, no other block).
func xaBeLeafRwR8PrivateP(ref any, bn any, ns any) any {
	if (ns == nil) {
		return true
	} else if alTruthy(xaBeLeafRwR8SitesInP(xaBeLeafRwSites(ref, alHead(ns)), bn)) {
		return xaBeLeafRwR8PrivateP(ref, bn, alTail(ns))
	} else {
		return nil
	}
}

func xaBeLeafRwR8SitesInP(ss any, bn any) any {
	if (ss == nil) {
		return true
	} else if (alEqual(nth(0, alHead(ss)), bn) && alEq(nth(1, alHead(ss)), alSym("inst"))) {
		return xaBeLeafRwR8SitesInP(alTail(ss), bn)
	} else {
		return nil
	}
}

// (R8) Rewrite the reachable `("cold")` or trap block bn with `touched-effect[bn] == false` (strictly inside PRE)
// from its entry to the single terminator `(trap "leaf_bail")`, dropping dead boxing (pruning unreachable blocks via
// a CFG walk on success). Checks body shape FIRST before computing/reading conservative cached `tch`. Within a round,
// keeps `an` and over-approximating `tch`, marking `"tch-stale"` when `bn` had outgoing edges so any later `R8` in the
// same round hitting a positive `tch` entry refreshes `tch` once (reusing cached `an`, zero extra `iv-analyze`).
func xaBeLeafRwR8(ref any, bn any) any {
	b := xaBeLeafRwBlk(ref, bn)
	if ((b == nil) ||
		alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b))) ||
		(!(alTruthy(xaBeLeafRwColdP(b)) || alEqual(xaBeLeafRwTop(b), "trap"))) ||
		(!(alTruthy(xaBeLeafRwR8BodyOkP(ref, b))))) {
		return alSym("fail")
	} else {
		rt0 := xaBeLeafRwTouchedRes(ref)
		rt := func() any { if (alHas(alTail(rt0), bn) && alTruthy(alGet(alHead(rt0), "tch-stale"))) { return xaBeLeafRwTouchedRes(alPut(alPut(alHead(rt0), "tch", nil), "tch-stale", nil)) }; return rt0 }()
		ref1 := alHead(rt)
		tch := alTail(rt)
		if alHas(tch, bn) {
			return alSym("fail")
		} else {
			hadOut := pairp(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)))
			r2 := xaBeLeafRwPrune(
				xaBeLeafRwLog(
					xaBeLeafRwPutBlk(
						ref1,
						xaBeLeafRbMk(bn, xaBeLeafRbParams(b), nil, xaBeLeafRwBailTerm(), xaBeLeafRbAttrs(b)),
					),
					[]any{alSym("r8"), bn},
				),
			)
			if alTruthy(hadOut) {
				return alPut(r2, "tch-stale", true)
			} else {
				return r2
			}
		}
	}
}

// True when ref has at least one reachable block ending in `ret`.
func xaBeLeafRwHasRetP(ref any) any {
	return xaBeLeafRwHasRetNs(ref, alGet(ref, "order"))
}

func xaBeLeafRwHasRetNs(ref any, ns any) any {
	if (ns == nil) {
		return nil
	} else if alEqual(xaBeLeafRwTop(xaBeLeafRwBlk(ref, alHead(ns))), "ret") {
		return true
	} else {
		return xaBeLeafRwHasRetNs(ref, alTail(ns))
	}
}

// True when block b contains at least one instruction not admitted by `xa-be-leaf-ub-inst-ok-an-p` or ends in a non-bail trap.
func xaBeLeafRwHasIrredP(ref any, b any) any {
	return alOr(
		(alEqual(xaBeLeafRwTop(b), "trap") && (!alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b))))),
		func() any {
			return func() any {
				if (alTruthy(alGet(ref, "has-alloca")) || (!(alGet(ref, "ro") == nil))) {
					ra := xaBeLeafRwAn(ref)
					return xaBeLeafRwAnyIrredIs(alHead(ra), alTail(ra), xaBeLeafRbName(b), xaBeLeafRbInsts(b))
				} else {
					return xaBeLeafRwAnyIrredIs(ref, alSym("fail"), xaBeLeafRbName(b), xaBeLeafRbInsts(b))
				}
			}()
		},
	)
}

func xaBeLeafRwAnyIrredIs(ref any, an any, bn any, is any) any {
	if (is == nil) {
		return nil
	} else if alTruthy(func() any {
		i := alHead(is)
		a0 := func() any { if alEqual(xaBeLeafRwOp(i), "h.const") { return xaBeLeafRwArg(i, 0) }; return nil }()
		return ((!(alTruthy(xaBeLeafUbInstOkAnP(ref, an, bn, i)))) &&
			(!(pairp(a0) && (alEq(alHead(a0), alSym("imm-nil")) || alEq(alHead(a0), alSym("imm-t"))))))
	}()) {
		return true
	} else {
		return xaBeLeafRwAnyIrredIs(ref, an, bn, alTail(is))
	}
}

// (R8nc) Late Theorem-2 bailout of a non-entry (possibly non-cold) block bn strictly inside PRE (`touched-effect[bn] == false`):
// replaces the whole block from its entry by `(trap "leaf_bail")` (zero instructions of bn execute before bailout), prunes
// unreachable blocks, and requires at least one `ret` block to remain reachable so no degenerate all-bailout leaf is ever emitted.
func xaBeLeafRwR8nc(ref any, bn any) any {
	ord := alGet(ref, "order")
	b := func() any { if (pairp(ord) && (!(alEqual(bn, alHead(ord))))) { return xaBeLeafRwBlk(ref, bn) }; return nil }()
	if ((b == nil) || alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b)))) {
		return alSym("fail")
	} else {
		rt0 := xaBeLeafRwTouchedRes(ref)
		rt := func() any { if (alHas(alTail(rt0), bn) && alTruthy(alGet(alHead(rt0), "tch-stale"))) { return xaBeLeafRwTouchedRes(alPut(alPut(alHead(rt0), "tch", nil), "tch-stale", nil)) }; return rt0 }()
		ref1 := alHead(rt)
		tch := alTail(rt)
		if alHas(tch, bn) {
			return alSym("fail")
		} else {
			hadOut := pairp(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)))
			r2 := xaBeLeafRwPrune(
				xaBeLeafRwLog(
					xaBeLeafRwPutBlk(
						ref1,
						xaBeLeafRbMk(bn, xaBeLeafRbParams(b), nil, xaBeLeafRwBailTerm(), xaBeLeafRbAttrs(b)),
					),
					[]any{alSym("r8"), bn},
				),
			)
			if (!alTruthy(xaBeLeafRwHasRetP(r2))) {
				return alSym("fail")
			} else if alTruthy(hadOut) {
				return alPut(r2, "tch-stale", true)
			} else {
				return r2
			}
		}
	}
}

// (R8edge) PRE-edge bailout on `br` terminator arm `slot` (1 or 2) of block `bn`: requires `touched[bn] == false` AND
// `nonpre-blk[bn] == false` (zero memory/call/FP/unwitnessed-div effects on any path through the end of `bn`), redirects
// arm `slot` to a fresh cold `(trap "leaf_bail")` block `<bn>_eb<slot>`, prunes dead blocks, and keeps >= 1 reachable `ret`.
func xaBeLeafRwR8edge(ref any, bn any, slot any) any {
	b := xaBeLeafRwBlk(ref, bn)
	tm := func() any { if alTruthy(b) { return xaBeLeafRbTerm(b) }; return nil }()
	ta := func() any { if (alTruthy(b) && alEqual(xaBeLeafRwTop(b), "br")) { return xaAirTermArgs(tm) }; return nil }()
	ok0 := alAnd(b, func() any { return (((slot == 1) || (slot == 2)) && (xaListLen(ta) == 3)) })
	tgt := func() any { if alTruthy(ok0) { return nth(1, nth(slot, ta)) }; return nil }()
	tb := func() any { if alTruthy(tgt) { return xaBeLeafRwBlk(ref, tgt) }; return nil }()
	bailBn := func() any { if alTruthy(ok0) { return alCat(bn, func() any { if (slot == 1) { return "_eb1" }; return "_eb2" }()) }; return nil }()
	if ((!alTruthy(ok0)) ||
		(tb == nil) ||
		alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(tb))) ||
		(!(xaBeLeafRwBlk(ref, bailBn) == nil))) {
		return alSym("fail")
	} else {
		rt0 := xaBeLeafRwTouchedRes(ref)
		rt := func() any { if (alHas(alTail(rt0), bn) && alTruthy(alGet(alHead(rt0), "tch-stale"))) { return xaBeLeafRwTouchedRes(alPut(alPut(alHead(rt0), "tch", nil), "tch-stale", nil)) }; return rt0 }()
		ref1 := alHead(rt)
		tch := alTail(rt)
		ra := func() any { if alHas(tch, bn) { return nil }; return xaBeLeafRwAn(ref1) }()
		ref2 := func() any { if alTruthy(ra) { return alHead(ra) }; return ref1 }()
		an := func() any { if alTruthy(ra) { return alTail(ra) }; return alSym("fail") }()
		if (alHas(tch, bn) || alEq(an, alSym("fail")) || alTruthy(xaBeLeafRwNonpreBlkAtP(ref2, an, bn, b))) {
			return alSym("fail")
		} else {
			bref := []any{alSym("blk-ref"), bailBn, nil}
			nta := func() any { if (slot == 1) { return []any{nth(0, ta), bref, nth(2, ta)} }; return []any{nth(0, ta), nth(1, ta), bref} }()
			ntm := xaAirMkTerm("br", nta, xaAirTermSrc(tm), xaAirTermAttrs(tm))
			bblk := xaBeLeafRbMk(bailBn, nil, nil, xaBeLeafRwBailTerm(), []any{"cold"})
			r1 := alPut(xaBeLeafRwPutBlk(xaBeLeafRwSetTerm(ref2, bn, ntm), bblk), "order", xaAppendFast(alGet(ref2, "order"), []any{bailBn}))
			r2 := xaBeLeafRwPrune(xaBeLeafRwLog(r1, []any{alSym("r8edge"), bailBn}))
			if (!alTruthy(xaBeLeafRwHasRetP(r2))) {
				return alSym("fail")
			} else {
				return alPut(r2, "tch-stale", true)
			}
		}
	}
}

// List of predecessor block names of `nm` from `ref`'s incremental `preds` index.
// local
func xaBeLeafRwPreds(ref any, nm any) any {
	pr := alGet(ref, "preds")
	if alHas(pr, nm) {
		return mapKeys(alGet(pr, nm))
	} else {
		return nil
	}
}

// Follow invariant/single-pred non-entry block-parameter copies on SSA var `v` up to `fuel` hops to canonicalize aliases.
// local
func xaBeLeafRwRootVal(ref any, v any, fuel any) any {
	if ((fuel <= 0) || (!stringp(v))) {
		return v
	} else {
		dm := alGet(ref, "defm")
		de := func() any { if alHas(dm, v) { return alGet(dm, v) }; return nil }()
		e0 := alHead(alGet(ref, "order"))
		bn := func() any { if (pairp(de) && alEq(alTail(de), alSym("param")) && (!(alEqual(alHead(de), e0)))) { return alHead(de) }; return nil }()
		b := func() any { if alTruthy(bn) { return xaBeLeafRwBlk(ref, bn) }; return nil }()
		ps := func() any { if alTruthy(b) { return xaBeLeafRbParams(b) }; return nil }()
		idx := func() any { if alTruthy(ps) { return xaBeLeafRwParamPos(ps, v, 0) }; return -1 }()
		prs := func() any { if (idx >= 0) { return xaBeLeafRwPreds(ref, bn) }; return nil }()
		nv := func() any { if pairp(prs) { return xaBeLeafRwInvParamSrc(ref, bn, idx, v, prs, nil) }; return nil }()
		if (alTruthy(nv) && (!(alEqual(nv, v)))) {
			return xaBeLeafRwRootVal(ref, nv, alWrap((fuel - 1)))
		} else {
			return v
		}
	}
}

// Sole non-self incoming SSA var at param `idx` of block `bn` across all predecessors `prs`, else nil.
// local
func xaBeLeafRwInvParamSrc(ref any, bn any, idx any, v any, prs any, cur any) any {
	if (prs == nil) {
		return cur
	} else {
		pb := xaBeLeafRwBlk(ref, alHead(prs))
		refs := func() any { if alTruthy(pb) { return xaBeLeafIvTermRefs(xaBeLeafRbTerm(pb)) }; return nil }()
		mref := func() any { if alTruthy(refs) { return xaBeLeafRwSoleBref(refs, bn, nil) }; return nil }()
		arg := func() any { if (alTruthy(mref) && pairp(nth(2, mref)) && (idx < xaListLen(nth(2, mref)))) { return nth(idx, nth(2, mref)) }; return nil }()
		av := func() any { if alTruthy(arg) { return xaBeLeafRwVname(arg) }; return nil }()
		if (av == nil) {
			return nil
		} else if alEqual(av, v) {
			return xaBeLeafRwInvParamSrc(ref, bn, idx, v, alTail(prs), cur)
		} else if ((cur == nil) || alEqual(cur, av)) {
			return xaBeLeafRwInvParamSrc(ref, bn, idx, v, alTail(prs), av)
		} else {
			return nil
		}
	}
}

// Index of parameter `v` in block parameter list `ps`, or -1.
// local
func xaBeLeafRwParamPos(ps any, v any, i int64) any {
	if (ps == nil) {
		return -1
	} else if alEqual(xaAirVParamName(alHead(ps)), v) {
		return i
	} else {
		return xaBeLeafRwParamPos(alTail(ps), v, alWrap((i + 1)))
	}
}

// Sole `blk-ref` in `refs` targeting `bn`, or nil when zero or multiple refs target `bn`.
// local
func xaBeLeafRwSoleBref(refs any, bn any, found any) any {
	if (refs == nil) {
		return found
	} else if alEqual(nth(1, alHead(refs)), bn) {
		if alTruthy(found) {
			return nil
		} else {
			return xaBeLeafRwSoleBref(alTail(refs), bn, alHead(refs))
		}
	} else {
		return xaBeLeafRwSoleBref(alTail(refs), bn, found)
	}
}

// Canonical identity of a tagged fixnum word: `(l.val.bits v)` or `(l.shl v 3)` canonicalizes through root copies.
// local
func xaBeLeafRwWordId(ref any, wn any) any {
	rw := xaBeLeafRwRootVal(ref, wn, 8)
	iv := xaBeLeafRwDop(ref, rw, "l.val.bits")
	is := func() any { if alTruthy(iv) { return nil }; return xaBeLeafRwDop(ref, rw, "l.shl") }()
	if (alTruthy(iv) && alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(iv, 0)))) {
		return alCons(alSym("vb"), xaBeLeafRwRootVal(ref, xaBeLeafRwVname(xaBeLeafRwArg(iv, 0)), 8))
	} else if (alTruthy(is) &&
		alEqual(xaBeLeafRwArg(is, 1), []any{alSym("imm-i"), 3}) &&
		alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(is, 0)))) {
		return alCons(alSym("shl3"), xaBeLeafRwRootVal(ref, xaBeLeafRwVname(xaBeLeafRwArg(is, 0)), 8))
	} else {
		return alCons(alSym("raw"), rw)
	}
}

// True when `tgt` is a non-entry block whose every non-backedge predecessor is `dn` via `br` arm `slot` only.
// local
func xaBeLeafRwDomArmP(ref any, an any, idom any, tgt any, dn any, slot any) any {
	ti := xaBeLeafIvBidx(an, tgt)
	db := xaBeLeafRwBlk(ref, dn)
	ta := func() any { if (alTruthy(db) && alEqual(xaBeLeafRwTop(db), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(db)) }; return nil }()
	oSlot := func() any { if (slot == 1) { return 2 }; return 1 }()
	return alAnd(
		ti,
		func() any {
			return alAnd(
				(ti > 0),
				func() any {
					return alAnd(
						(!(alEqual(tgt, alHead(alGet(ref, "order"))))),
						func() any {
							return alAnd(
								ta,
								func() any {
									return alAnd(
										alEqual(nth(1, nth(slot, ta)), tgt),
										func() any {
											return alAnd(
												(!(alEqual(nth(1, nth(oSlot, ta)), tgt))),
												func() any {
													return xaBeLeafRwDomArmPredsP(an, idom, ti, dn, xaBeLeafRwPreds(ref, tgt))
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

// Verify every predecessor in `prs` is either `dn` or dominated by `ti` (a loop backedge).
// local
func xaBeLeafRwDomArmPredsP(an any, idom any, ti any, dn any, prs any) any {
	if (prs == nil) {
		return true
	} else if alEqual(alHead(prs), dn) {
		return xaBeLeafRwDomArmPredsP(an, idom, ti, dn, alTail(prs))
	} else {
		pi := xaBeLeafIvBidx(an, alHead(prs))
		return alAnd(
			pi,
			func() any {
				return alAnd(
					xaBeLeafIvDomP(idom, ti, pi),
					func() any {
						return xaBeLeafRwDomArmPredsP(an, idom, ti, dn, alTail(prs))
					},
				)
			},
		)
	}
}

// Return untagged var `u` when `wn = (l.shl u 3)` and `0 <= u <= 2^60 - 1` at `bn` (no shift wraparound), else nil.
// local
func xaBeLeafRwUntagOf(ref any, an any, bn any, wn any) any {
	i := xaBeLeafRwDop(ref, wn, "l.shl")
	u := func() any { if (alTruthy(i) && alEqual(xaBeLeafRwArg(i, 1), []any{alSym("imm-i"), 3})) { return xaBeLeafRwVname(xaBeLeafRwArg(i, 0)) }; return nil }()
	uav := func() any { if alTruthy(u) { return xaBeLeafRwAv(an, bn, []any{alSym("var"), u}) }; return nil }()
	if (alTruthy(u) &&
		vecp(uav) &&
		(xaBeLeafIvLo(uav) >= 0) &&
		(xaBeLeafIvHi(uav) <= 1152921504606846975)) {
		return u
	} else {
		return nil
	}
}

// Collect `(req-true . req-false)` `b1` sets implied by `b1` var `cn` being true (walking `l.ne ... 0`, `l.and`, `l.zext`, `l.eq ... 0`, `l.or`).
// local
func xaBeLeafRwReqB1(ref any, wl any, rt any, rf any, fuel any) any {
	if ((wl == nil) || (fuel <= 0)) {
		return alCons(rt, rf)
	} else {
		it := alHead(wl)
		mode := alHead(it)
		nm := alTail(it)
		ins := xaBeLeafRwDinst(ref, nm)
		op := func() any { if alTruthy(ins) { return xaBeLeafRwOp(ins) }; return "" }()
		if (alEq(mode, alSym("t1")) && alHas(rt, nm)) {
			return xaBeLeafRwReqB1(ref, alTail(wl), rt, rf, fuel)
		} else if (alEq(mode, alSym("f1")) && alHas(rf, nm)) {
			return xaBeLeafRwReqB1(ref, alTail(wl), rt, rf, fuel)
		} else if alEq(mode, alSym("t1")) {
			rt1 := alPut(rt, nm, true)
			if (alEqual(op, "l.ne") &&
				alEqual(xaBeLeafRwArg(ins, 1), []any{alSym("imm-i"), 0}) &&
				alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0)))) {
				return xaBeLeafRwReqB1(
					ref,
					alCons(alCons(alSym("nz"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0))), alTail(wl)),
					rt1,
					rf,
					alWrap((fuel - 1)),
				)
			} else if (alEqual(op, "l.eq") &&
				alEqual(xaBeLeafRwArg(ins, 1), []any{alSym("imm-i"), 0}) &&
				alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0)))) {
				return xaBeLeafRwReqB1(
					ref,
					alCons(alCons(alSym("zr"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0))), alTail(wl)),
					rt1,
					rf,
					alWrap((fuel - 1)),
				)
			} else {
				return xaBeLeafRwReqB1(ref, alTail(wl), rt1, rf, alWrap((fuel - 1)))
			}
		} else if alEq(mode, alSym("f1")) {
			return xaBeLeafRwReqB1(ref, alTail(wl), rt, alPut(rf, nm, true), alWrap((fuel - 1)))
		} else if alEq(mode, alSym("nz")) {
			if (alEqual(op, "l.and") &&
				alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0))) &&
				alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1)))) {
				return xaBeLeafRwReqB1(
					ref,
					alCons(alCons(alSym("nz"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0))), alCons(alCons(alSym("nz"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1))), alTail(wl))),
					rt,
					rf,
					alWrap((fuel - 1)),
				)
			} else if (alEqual(op, "l.and") &&
				alEqual(xaBeLeafRwArg(ins, 0), []any{alSym("imm-i"), 1}) &&
				alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1)))) {
				return xaBeLeafRwReqB1(
					ref,
					alCons(alCons(alSym("nz"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1))), alTail(wl)),
					rt,
					rf,
					alWrap((fuel - 1)),
				)
			} else if (alEqual(op, "l.and") &&
				alEqual(xaBeLeafRwArg(ins, 1), []any{alSym("imm-i"), 1}) &&
				alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0)))) {
				return xaBeLeafRwReqB1(
					ref,
					alCons(alCons(alSym("nz"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0))), alTail(wl)),
					rt,
					rf,
					alWrap((fuel - 1)),
				)
			} else if (alEqual(op, "l.zext") && alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1)))) {
				return xaBeLeafRwReqB1(
					ref,
					alCons(alCons(alSym("t1"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1))), alTail(wl)),
					rt,
					rf,
					alWrap((fuel - 1)),
				)
			} else {
				return xaBeLeafRwReqB1(ref, alTail(wl), rt, rf, alWrap((fuel - 1)))
			}
		} else if alEq(mode, alSym("zr")) {
			if (alEqual(op, "l.or") &&
				alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0))) &&
				alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1)))) {
				return xaBeLeafRwReqB1(
					ref,
					alCons(alCons(alSym("zr"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0))), alCons(alCons(alSym("zr"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1))), alTail(wl))),
					rt,
					rf,
					alWrap((fuel - 1)),
				)
			} else if (alEqual(op, "l.or") &&
				alEqual(xaBeLeafRwArg(ins, 0), []any{alSym("imm-i"), 0}) &&
				alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1)))) {
				return xaBeLeafRwReqB1(
					ref,
					alCons(alCons(alSym("zr"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1))), alTail(wl)),
					rt,
					rf,
					alWrap((fuel - 1)),
				)
			} else if (alEqual(op, "l.or") &&
				alEqual(xaBeLeafRwArg(ins, 1), []any{alSym("imm-i"), 0}) &&
				alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0)))) {
				return xaBeLeafRwReqB1(
					ref,
					alCons(alCons(alSym("zr"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0))), alTail(wl)),
					rt,
					rf,
					alWrap((fuel - 1)),
				)
			} else if (alEqual(op, "l.zext") && alTruthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1)))) {
				return xaBeLeafRwReqB1(
					ref,
					alCons(alCons(alSym("f1"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1))), alTail(wl)),
					rt,
					rf,
					alWrap((fuel - 1)),
				)
			} else {
				return xaBeLeafRwReqB1(ref, alTail(wl), rt, rf, alWrap((fuel - 1)))
			}
		} else {
			return xaBeLeafRwReqB1(ref, alTail(wl), rt, rf, alWrap((fuel - 1)))
		}
	}
}

// True when `rt`/`rf` (proven true/false `b1` vars) prove `ovf(pw' + (nw' - 8)) == 0 && (pw' + (nw' - 8)) > 0`.
// local
func xaBeLeafRwReqHasSumP(ref any, rtKs any, rf any, pid any, nid any) any {
	if (rtKs == nil) {
		return nil
	} else {
		ci := xaBeLeafRwDop(ref, alHead(rtKs), "l.gt")
		rv := func() any { if (alTruthy(ci) && alEqual(xaBeLeafRwArg(ci, 1), []any{alSym("imm-i"), 0})) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0)) }; return nil }()
		ai := func() any { if alTruthy(rv) { return xaBeLeafRwDop(ref, rv, "l.add.ovf") }; return nil }()
		ds := func() any { if alTruthy(ai) { return xaAirInstDsts(ai) }; return nil }()
		o1 := func() any { if (alTruthy(ds) && pairp(alTail(ds)) && alEqual(xaAirVDstName(alHead(ds)), rv)) { return xaAirVDstName(nth(1, ds)) }; return nil }()
		a0 := func() any { if alTruthy(o1) { return xaBeLeafRwVname(xaBeLeafRwArg(ai, 0)) }; return nil }()
		a1 := func() any { if alTruthy(o1) { return xaBeLeafRwVname(xaBeLeafRwArg(ai, 1)) }; return nil }()
		ok := alAnd(
			o1,
			func() any {
				return alAnd(
					alHas(rf, o1),
					func() any {
						return alAnd(
							a0,
							func() any {
								return alAnd(
									a1,
									func() any {
										return alOr(
											alAnd(
												alEqual(xaBeLeafRwWordId(ref, a0), pid),
												func() any {
													return xaBeLeafRwSub8OfP(ref, a1, nid)
												},
											),
											func() any {
												return alAnd(
													alEqual(xaBeLeafRwWordId(ref, a1), pid),
													func() any {
														return xaBeLeafRwSub8OfP(ref, a0, nid)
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
		if alTruthy(ok) {
			return true
		} else {
			return xaBeLeafRwReqHasSumP(ref, alTail(rtKs), rf, pid, nid)
		}
	}
}

// True when `xn` is `(l.sub nw' (imm-i 8))` whose `nw'` matches word-id `nid`.
// local
func xaBeLeafRwSub8OfP(ref any, xn any, nid any) any {
	si := xaBeLeafRwDop(ref, xn, "l.sub")
	return alAnd(
		si,
		func() any {
			return alAnd(
				alEqual(xaBeLeafRwArg(si, 1), []any{alSym("imm-i"), 8}),
				func() any {
					return func() any {
						n0 := xaBeLeafRwVname(xaBeLeafRwArg(si, 0))
						return alAnd(n0, func() any { return alEqual(xaBeLeafRwWordId(ref, n0), nid) })
					}()
				},
			)
		},
	)
}

// Walk dominator chain from `cur` to find a strictly dominating `single-entry` true-arm `br` proving `ovf(pid + nid - 8) == 0 && > 0`.
// local
func xaBeLeafRwDomOvfOkP(ref any, an any, idom any, blks any, bi any, cur any, pid any, nid any, fuel any) any {
	if ((fuel <= 0) || (!(alHas(idom, cur)))) {
		return nil
	} else {
		d := alGet(idom, cur)
		dn := xaAirBlkName(xaAirVBlkAt(blks, d))
		db := func() any { if alTruthy(dn) { return xaBeLeafRwBlk(ref, dn) }; return nil }()
		ta := func() any { if (alTruthy(db) && alEqual(xaBeLeafRwTop(db), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(db)) }; return nil }()
		cn := func() any { if alTruthy(ta) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
		t1 := func() any { if alTruthy(ta) { return nth(1, nth(1, ta)) }; return nil }()
		hit := alAnd(
			cn,
			func() any {
				return alAnd(
					t1,
					func() any {
						return alAnd(
							xaBeLeafRwDomArmP(ref, an, idom, t1, dn, 1),
							func() any {
								return alAnd(
									func() any {
										t1i := xaBeLeafIvBidx(an, t1)
										return alAnd(t1i, func() any { return xaBeLeafIvDomP(idom, t1i, bi) })
									}(),
									func() any {
										return func() any {
											rq := xaBeLeafRwReqB1(ref, []any{alCons(alSym("t1"), cn)}, map[any]any{}, map[any]any{}, 64)
											return xaBeLeafRwReqHasSumP(ref, mapKeys(alHead(rq)), alTail(rq), pid, nid)
										}()
									},
								)
							},
						)
					},
				)
			},
		)
		if alTruthy(hit) {
			return true
		} else if (d == cur) {
			return nil
		} else {
			return xaBeLeafRwDomOvfOkP(ref, an, idom, blks, bi, d, pid, nid, alWrap((fuel - 1)))
		}
	}
}

// Return `word-id` of upper bound `nw` if `nw` has `Z(nw) = true` (multiple of 8) at `dn`, else nil.
// local
func xaBeLeafRwTag0Nid(ref any, an any, dn any, nw any) any {
	nav := func() any { if alTruthy(nw) { return xaBeLeafRwAv(an, dn, []any{alSym("var"), nw}) }; return nil }()
	if (vecp(nav) && alTruthy(xaBeLeafIvZ(nav))) {
		return xaBeLeafRwWordId(ref, nw)
	} else {
		return nil
	}
}

// Walk `idom` from `cur` to find a dominating strict upper bound `iw < nw` (or `iu < nw >> 3`) with `Z(nw) = true`.
// local
func xaBeLeafRwDomLtNid(ref any, an any, idom any, blks any, bi any, cur any, iw any, iu any, fuel any) any {
	if ((fuel <= 0) || (!(alHas(idom, cur)))) {
		return nil
	} else {
		d := alGet(idom, cur)
		dn := xaAirBlkName(xaAirVBlkAt(blks, d))
		db := func() any { if alTruthy(dn) { return xaBeLeafRwBlk(ref, dn) }; return nil }()
		ta := func() any { if (alTruthy(db) && alEqual(xaBeLeafRwTop(db), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(db)) }; return nil }()
		cn := func() any { if alTruthy(ta) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
		ci := func() any { if alTruthy(cn) { return xaBeLeafRwDinst(ref, cn) }; return nil }()
		cop := func() any { if alTruthy(ci) { return xaBeLeafRwOp(ci) }; return "" }()
		t1 := func() any { if alTruthy(ta) { return nth(1, nth(1, ta)) }; return nil }()
		t2 := func() any { if alTruthy(ta) { return nth(1, nth(2, ta)) }; return nil }()
		t1i := func() any { if alTruthy(t1) { return xaBeLeafIvBidx(an, t1) }; return nil }()
		t2i := func() any { if alTruthy(t2) { return xaBeLeafIvBidx(an, t2) }; return nil }()
		inT := alAnd(
			t1i,
			func() any {
				return alAnd(
					xaBeLeafRwDomArmP(ref, an, idom, t1, dn, 1),
					func() any {
						return xaBeLeafIvDomP(idom, t1i, bi)
					},
				)
			},
		)
		inF := alAnd(
			t2i,
			func() any {
				return alAnd(
					xaBeLeafRwDomArmP(ref, an, idom, t2, dn, 2),
					func() any {
						return xaBeLeafIvDomP(idom, t2i, bi)
					},
				)
			},
		)
		a0 := func() any { if alTruthy(ci) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0)) }; return nil }()
		a1 := func() any { if alTruthy(ci) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 1)) }; return nil }()
		ub := func() any {
			if (alTruthy(a0) &&
				alTruthy(a1) &&
				((alTruthy(inT) && alEqual(cop, "l.lt")) || (alTruthy(inF) && alEqual(cop, "l.ge")))) {
				if alEqual(a0, iw) {
					return xaBeLeafRwTag0Nid(ref, an, dn, a1)
				} else if (alTruthy(iu) && alEqual(a0, iu)) {
					si := xaBeLeafRwDop(ref, xaBeLeafRwRootVal(ref, a1, 8), "l.sar")
					if (alTruthy(si) && alEqual(xaBeLeafRwArg(si, 1), []any{alSym("imm-i"), 3})) {
						return xaBeLeafRwTag0Nid(ref, an, dn, xaBeLeafRwVname(xaBeLeafRwArg(si, 0)))
					} else {
						return nil
					}
				} else {
					return nil
				}
			} else if (alTruthy(a0) &&
				alTruthy(a1) &&
				((alTruthy(inT) && alEqual(cop, "l.gt")) || (alTruthy(inF) && alEqual(cop, "l.le")))) {
				if alEqual(a1, iw) {
					return xaBeLeafRwTag0Nid(ref, an, dn, a0)
				} else if (alTruthy(iu) && alEqual(a1, iu)) {
					si := xaBeLeafRwDop(ref, xaBeLeafRwRootVal(ref, a0, 8), "l.sar")
					if (alTruthy(si) && alEqual(xaBeLeafRwArg(si, 1), []any{alSym("imm-i"), 3})) {
						return xaBeLeafRwTag0Nid(ref, an, dn, xaBeLeafRwVname(xaBeLeafRwArg(si, 0)))
					} else {
						return nil
					}
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		if (!(ub == nil)) {
			return ub
		} else if (d == cur) {
			return nil
		} else {
			return xaBeLeafRwDomLtNid(ref, an, idom, blks, bi, d, iw, iu, alWrap((fuel - 1)))
		}
	}
}

// Prove `br (l.gt (l.add pw iw) 0)` statically true when `0 < pw`, `0 <= iw < nw` (all tag0), and a dominating dispatch proved `pw + nw - 8` non-overflowing > 0.
// local
func xaBeLeafRwR1DomSumP(ref any, an any, bi any, bn any, b any) any {
	ta := xaAirTermArgs(xaBeLeafRbTerm(b))
	cn := xaBeLeafRwVname(alHead(ta))
	ci := func() any { if alTruthy(cn) { return xaBeLeafRwDop(ref, cn, "l.gt") }; return nil }()
	sv := func() any { if (alTruthy(ci) && alEqual(xaBeLeafRwArg(ci, 1), []any{alSym("imm-i"), 0})) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0)) }; return nil }()
	si := func() any { if alTruthy(sv) { return xaBeLeafRwDop(ref, sv, "l.add") }; return nil }()
	x0 := func() any { if alTruthy(si) { return xaBeLeafRwVname(xaBeLeafRwArg(si, 0)) }; return nil }()
	x1 := func() any { if alTruthy(si) { return xaBeLeafRwVname(xaBeLeafRwArg(si, 1)) }; return nil }()
	if (!(alTruthy(x0) && alTruthy(x1))) {
		return nil
	} else {
		av0 := xaBeLeafRwAv(an, bn, []any{alSym("var"), x0})
		av1 := xaBeLeafRwAv(an, bn, []any{alSym("var"), x1})
		ok0 := alAnd(
			vecp(av0),
			func() any {
				return alAnd(
					xaBeLeafIvZ(av0),
					func() any {
						return alAnd(vecp(av1), func() any { return xaBeLeafIvZ(av1) })
					},
				)
			},
		)
		idom := alGet(an, "idom")
		blks := alGet(alGet(an, "cfg"), "blks")
		return alAnd(
			ok0,
			func() any {
				return alOr(
					alAnd(
						(xaBeLeafIvLo(av0) > 0),
						func() any {
							return alAnd(
								(xaBeLeafIvLo(av1) >= 0),
								func() any {
									return func() any {
										nid := xaBeLeafRwDomLtNid(ref, an, idom, blks, bi, bi, x1, xaBeLeafRwUntagOf(ref, an, bn, x1), 64)
										return alAnd(
											nid,
											func() any {
												return xaBeLeafRwDomOvfOkP(ref, an, idom, blks, bi, bi, xaBeLeafRwWordId(ref, x0), nid, 64)
											},
										)
									}()
								},
							)
						},
					),
					func() any {
						return alAnd(
							(xaBeLeafIvLo(av1) > 0),
							func() any {
								return alAnd(
									(xaBeLeafIvLo(av0) >= 0),
									func() any {
										return func() any {
											nid := xaBeLeafRwDomLtNid(ref, an, idom, blks, bi, bi, x0, xaBeLeafRwUntagOf(ref, an, bn, x0), 64)
											return alAnd(
												nid,
												func() any {
													return xaBeLeafRwDomOvfOkP(ref, an, idom, blks, bi, bi, xaBeLeafRwWordId(ref, x1), nid, 64)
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
	}
}

// Normalized trap kind of terminator `tm` (string), or `nil` when `tm` is not a trap or has no valid kind.
func xaBeLeafRwTrapKind(tm any) any {
	if alEqual(alStr(xaAirTermOp(tm)), "trap") {
		as := xaAirTermArgs(tm)
		if pairp(as) {
			return xaAirVTrapKindNorm(alHead(as))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when `tm` is a non-bail, non-`div0` AIR `trap` terminator eligible for `R8e` read-only cold-error outlining
// (`"div0"` stays strictly under `R8` so division-after-read witnesses remain fail-closed).
func xaBeLeafRwR8eTrapP(tm any) any {
	k := xaBeLeafRwTrapKind(tm)
	return (stringp(k) && (!(alEqual(k, "leaf_bail"))) && (!(alEqual(k, "div0"))))
}

// True when block b is a terminal cold error/panic/trap block (zero outgoing CFG edges back to normal execution):
// rejects `"leaf_bail"` and `"div0"` up front; when `b`'s final instruction is `call.rt`, unconditionally requires
// the callee to be in the cold non-div0 error allowlist (regardless of whether `b` ends in `trap` or `ret`);
// otherwise requires a non-bail, non-`div0` `(trap ...)` terminator (e.g. `(error "msg")` or bare `(trap bounds)`).
func xaBeLeafRwR8eBlkOkP(ref any, b any) any {
	tm := xaBeLeafRbTerm(b)
	top := xaBeLeafRwTop(b)
	tk := xaBeLeafRwTrapKind(tm)
	is := xaBeLeafRbInsts(b)
	lastI := func() any { if pairp(is) { return xaBeLeafLast(is) }; return nil }()
	callP := alAnd(lastI, func() any { return alEqual(xaBeLeafRwOp(lastI), "call.rt") })
	rs := func() any { if alTruthy(callP) { return xaBeLeafRwRtSym(lastI) }; return "" }()
	return alAnd(
		(!alTruthy(xaBeLeafRwBailTermP(tm))),
		func() any {
			return alAnd(
				(!(alEqual(tk, "div0"))),
				func() any {
					return alAnd(
						xaBeLeafRwLocalDefsP(ref, b),
						func() any {
							return alAnd(
								xaBeLeafRwR8BodyOkP(ref, b),
								func() any {
									return func() any {
										if alTruthy(callP) {
											return alAnd(
												(alEqual(top, "trap") || alEqual(top, "ret")),
												func() any {
													return xaSetHas(
														rs,
														" rt_error rt_err_user rt_err_type rt_err_not_num rt_err_not_str rt_err_i64_msg rt_prim_oob rt_prim_oob_val rt_ffi_trap_msg rt_ffi_err_int_ovf rt_ffi_sb_cap_val rt_ffi_sb_cap_i64 rt_w1d_err_not_num_val rt_w1d_err_vsz_val rt_w1d_err_not_i32v_val rt_w1d_err_not_i64v_val rt_w1d_err_not_u8v_val rt_w1d_err_not_f64v_val rt_w1d_err_i32_rng_val ",
													)
												},
											)
										} else {
											return xaBeLeafRwR8eTrapP(tm)
										}
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// (R8e) Read-only terminal cold-error outlining: rewrites a non-entry terminal error/trap block `bn` with
// `wr-touched[bn] == false` (zero foreign stores, zero `l.memcpy`, zero FP ops, zero `l.popcnt`, zero unwitnessed
// divisions, and zero calls on any path from entry; only pure ALU, constant-offset private stack scratch, and
// read-only integer loads may precede it) to `(trap "leaf_bail")`, recording `bn` in `"ro-err-blks"` for per-exit
// AIR and dual-label MIR verification. Never touches `R6` return checks or value-returning fallbacks.
func xaBeLeafRwR8e(ref any, bn any) any {
	ord := alGet(ref, "order")
	b := func() any { if (pairp(ord) && (!(alEqual(bn, alHead(ord))))) { return xaBeLeafRwBlk(ref, bn) }; return nil }()
	if ((b == nil) || (!(alTruthy(xaBeLeafRwR8eBlkOkP(ref, b))))) {
		return alSym("fail")
	} else {
		rt := xaBeLeafRwTouchedCore(ref, true)
		ref1 := alHead(rt)
		wt := alTail(rt)
		if alHas(wt, bn) {
			return alSym("fail")
		} else {
			r2 := xaBeLeafRwPrune(
				xaBeLeafRwLog(
					xaBeLeafRwPutBlk(
						ref1,
						xaBeLeafRbMk(bn, xaBeLeafRbParams(b), nil, xaBeLeafRwBailTerm(), xaBeLeafRbAttrs(b)),
					),
					[]any{alSym("r8"), bn},
				),
			)
			if (!alTruthy(xaBeLeafRwHasRetP(r2))) {
				return alSym("fail")
			} else {
				return xaBeLeafRwDirty(alPut(r2, "ro-err-blks", alPut(alGet(r2, "ro-err-blks"), bn, true)))
			}
		}
	}
}

// True when runtime symbol `rs` is a scalar FFI read/write/ptr-add fallback (must be proved by R1/R3/R3w or
// remain strict `R8` under Theorem 2 Test #5, never outlined by `R8ncro`).
func xaBeLeafRwScalarFfiFbP(rs any) any {
	return alAnd(
		(alLen(rs) > 11),
		func() any {
			return alAnd(
				stringEqAt(rs, 0, "rt_ffi_"),
				func() any {
					return xaSetHas(
						rs,
						" rt_ffi_read_u8 rt_ffi_read_u16 rt_ffi_read_i32 rt_ffi_read_u32 rt_ffi_read_u32_be rt_ffi_read_i64 rt_ffi_read_i64_fx rt_ffi_read_u64 rt_ffi_read_u64_be rt_ffi_read_f32 rt_ffi_read_f64 rt_ffi_read_f32_u rt_ffi_read_f64_u rt_ffi_write_u8 rt_ffi_write_u16 rt_ffi_write_i32 rt_ffi_write_u32_be rt_ffi_write_i64 rt_ffi_write_u64_be rt_ffi_write_f32 rt_ffi_write_f64 rt_ffi_write_f32_u rt_ffi_write_f64_u rt_ffi_ptr_add ",
					)
				},
			)
		},
	)
}

// True when decoded runtime callee name `rs` is `rt_div_zero` or a scalar FFI fallback.
func xaBeLeafRwExclRtP(rs any) any {
	return alAnd(
		stringp(rs),
		func() any {
			return alOr(alEqual(rs, "rt_div_zero"), func() any { return xaBeLeafRwScalarFfiFbP(rs) })
		},
	)
}

// True when instruction list `is` contains a scalar FFI fallback call or `rt_div_zero` (any `xa-air-v-callee-name` encoding).
func xaBeLeafRwHasExclCallP(is any) any {
	if (is == nil) {
		return nil
	} else if (alEqual(xaBeLeafRwOp(alHead(is)), "call.rt") &&
		alTruthy(xaBeLeafRwExclRtP(xaAirVCalleeName(xaAirInstArgs(alHead(is)))))) {
		return true
	} else {
		return xaBeLeafRwHasExclCallP(alTail(is))
	}
}

// True when terminator `tm` is an `R8ncro`-excluded `"div0"` trap or `tailcall.rt` targeting `rt_div_zero`/scalar FFI.
func xaBeLeafRwExclTermP(tm any) any {
	return alOr(
		alEqual(xaBeLeafRwTrapKind(tm), "div0"),
		func() any {
			return alAnd(
				alEqual(alStr(xaAirTermOp(tm)), "tailcall.rt"),
				func() any {
					return xaBeLeafRwExclRtP(xaAirVCalleeName(xaAirTermArgs(tm)))
				},
			)
		},
	)
}

// True when block `b` carries an `R8ncro`-excluded `div0` trap, `rt_div_zero`, or scalar FFI fallback call/tailcall.
func xaBeLeafRwR8ncroExclBlkP(b any) any {
	return alAnd(
		b,
		func() any {
			return alOr(
				xaBeLeafRwExclTermP(xaBeLeafRbTerm(b)),
				func() any {
					return xaBeLeafRwHasExclCallP(xaBeLeafRbInsts(b))
				},
			)
		},
	)
}

// Collect into `acc` (`bn -> t`) every block in `order` carrying an `R8ncro`-excluded `div0`/scalar-FFI site.
func xaBeLeafRwExclBlks(ref any, order any, acc any) any {
	if (order == nil) {
		return acc
	} else {
		bn := alHead(order)
		b := xaBeLeafRwBlk(ref, bn)
		return xaBeLeafRwExclBlks(
			ref,
			alTail(order),
			func() any { if alTruthy(xaBeLeafRwR8ncroExclBlkP(b)) { return alPut(acc, bn, true) }; return acc }(),
		)
	}
}

// Propagate `"r8ncro-excl"` across a block split (`bn` -> prefix `bn` + continuation `cn` in `R9g`/`R5aloop`/`R17`).
func xaBeLeafRwExclSplit(ref any, bn any, cn any) any {
	ex := alGet(ref, "r8ncro-excl")
	if (!(mapp(ex) && alTruthy(alGet(ex, bn)))) {
		return ref
	} else {
		bk := xaBeLeafRwR8ncroExclBlkP(xaBeLeafRwBlk(ref, bn))
		ck := xaBeLeafRwR8ncroExclBlkP(xaBeLeafRwBlk(ref, cn))
		return alPut(ref, "r8ncro-excl", alPut(alPut(ex, bn, func() any { if alTruthy(bk) { return true }; return nil }()), cn, func() any { if (alTruthy(ck) || (!alTruthy(bk))) { return true }; return nil }()))
	}
}

// True when any active block name in `ex` (`bn -> t`) has been deleted from `ref`.
func xaBeLeafRwExclMissingP(ref any, ex any) any {
	if (!mapp(ex)) {
		return nil
	} else {
		return xaBeLeafRwExclMissingKs(ref, ex, mapKeys(ex))
	}
}

func xaBeLeafRwExclMissingKs(ref any, ex any, ks any) any {
	if (ks == nil) {
		return nil
	} else if (alTruthy(alGet(ex, alHead(ks))) && (xaBeLeafRwBlk(ref, alHead(ks)) == nil)) {
		return true
	} else {
		return xaBeLeafRwExclMissingKs(ref, ex, alTail(ks))
	}
}

// (R8ncro) Read-only general cold-arm bailout: rewrites a non-entry block `bn` with `wr-touched[bn] == false`
// (only pure ALU, constant-offset private stack scratch, and read-only GPR integer loads may precede `bn`; zero
// foreign stores, `l.memcpy`, FP ops, `l.popcnt`, unwitnessed divisions, or calls) to `(trap "leaf_bail")` and
// records `bn` in `"ro-err-blks"` for per-exit AIR and dual-label MIR 3-state lattice verification. Unconditionally
// refuses any block (or pruned dominated subgraph) containing `"div0"`, `rt_div_zero`, or a scalar FFI fallback,
// and unions all live excluded block names into `"r8ncro-excl"` so downstream replay/shared-prefix steps reject
// any transitive pruning of excluded blocks across resumed rounds.
func xaBeLeafRwR8ncRo(ref any, bn any) any {
	ord := alGet(ref, "order")
	b := func() any { if (pairp(ord) && (!(alEqual(bn, alHead(ord))))) { return xaBeLeafRwBlk(ref, bn) }; return nil }()
	tm := func() any { if alTruthy(b) { return xaBeLeafRbTerm(b) }; return nil }()
	if ((b == nil) || alTruthy(xaBeLeafRwBailTermP(tm)) || alTruthy(xaBeLeafRwR8ncroExclBlkP(b))) {
		return alSym("fail")
	} else {
		rt := xaBeLeafRwTouchedCore(ref, true)
		ref1 := alHead(rt)
		wt := alTail(rt)
		if alHas(wt, bn) {
			return alSym("fail")
		} else {
			ex0 := alGet(ref1, "r8ncro-excl")
			ex1 := xaBeLeafRwExclBlks(
				ref1,
				alGet(ref1, "order"),
				func() any { if mapp(ex0) { return ex0 }; return map[any]any{} }(),
			)
			r2 := xaBeLeafRwPrune(
				xaBeLeafRwLog(
					xaBeLeafRwPutBlk(
						ref1,
						xaBeLeafRbMk(bn, xaBeLeafRbParams(b), nil, xaBeLeafRwBailTerm(), xaBeLeafRbAttrs(b)),
					),
					[]any{alSym("r8"), bn},
				),
			)
			if ((!alTruthy(xaBeLeafRwHasRetP(r2))) || alTruthy(xaBeLeafRwExclMissingP(r2, ex1))) {
				return alSym("fail")
			} else {
				return xaBeLeafRwDirty(alPut(alPut(r2, "ro-err-blks", alPut(alGet(r2, "ro-err-blks"), bn, true)), "r8ncro-excl", ex1))
			}
		}
	}
}

// Exact Castagnoli (0x82F63B78 = 2197175160) 256-entry CRC32C table as an immutable `.rodata` `'i32v` entry.
func xaBeLeafCrc32cLoop(i any, c any, k any, acc any) any {
	if (k > 0) {
		return xaBeLeafCrc32cLoop(
			i,
			(alShr(c, 1) ^ func() any { if ((c & 1) == 1) { return 2197175160 }; return 0 }()),
			alWrap((k - 1)),
			acc,
		)
	} else if (i >= 256) {
		return []any{alSym("i32v"), 256, reverse(acc)}
	} else {
		return xaBeLeafCrc32cLoop(alWrap((i + 1)), alWrap((i + 1)), 8, alCons(c, acc))
	}
}

// Instruction-list effect trace for R17 replay logging.
func xaBeLeafRwR17IsEffs(is any, acc any) any {
	if (is == nil) {
		return reverse(acc)
	} else if alTruthy(xaBeLeafRwEffectOpP(xaBeLeafRwOp(alHead(is)))) {
		return xaBeLeafRwR17IsEffs(
			alTail(is),
			alCons(alCons(xaBeLeafRwOp(alHead(is)), xaBeLeafRwD0(alHead(is))), acc),
		)
	} else {
		return xaBeLeafRwR17IsEffs(alTail(is), acc)
	}
}

// AV of `o` at `bn`, meeting with the refined AV of `w` when `o = (l.fix.word w)` with `Z(w)` (same 64-bit word).
func xaBeLeafRwR17Av(ref any, an any, bn any, o any) any {
	a0 := xaBeLeafRwAv(an, bn, o)
	fi := xaBeLeafRwDop(ref, xaBeLeafRwVname(o), "l.fix.word")
	wo := func() any { if alTruthy(fi) { return xaBeLeafRwArg(fi, 0) }; return nil }()
	a1 := func() any { if alTruthy(wo) { return xaBeLeafRwAv(an, bn, wo) }; return nil }()
	if (vecp(a0) && vecp(a1) && alTruthy(xaBeLeafIvZ(a1))) {
		return xaBeLeafIvMeet(a0, a1)
	} else {
		return a0
	}
}

// Shared bounds & AIR-builder helpers for R17 expansions (each expansion uses one fresh prefix `p` from `fresh`).
func xaBeLeafRwR17Avs(ref any, an any, bn any, xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafRwR17Avs(ref, an, bn, alTail(xs), alCons(xaBeLeafRwR17Av(ref, an, bn, alHead(xs)), acc))
	}
}

func xaBeLeafRwR17FixInP(av any, lo any, hi any) any {
	return alAnd(
		vecp(av),
		func() any {
			return alAnd(
				xaBeLeafIvZ(av),
				func() any {
					return ((xaBeLeafIvLo(av) >= lo) && (xaBeLeafIvHi(av) <= hi))
				},
			)
		},
	)
}

func xaBeLeafRwR17SpanOkP(ap any, ao any, anv any) any {
	return alAnd(
		xaBeLeafRwR17FixInP(ap, 8, (xaBeLeafIvSmax() - 2147483656)),
		func() any {
			return alAnd(
				xaBeLeafRwR17FixInP(ao, 0, 2147483648),
				func() any {
					return alAnd(
						xaBeLeafRwR17FixInP(anv, 0, 2147483648),
						func() any {
							return (((xaBeLeafIvHi(ap) + xaBeLeafIvHi(ao)) + xaBeLeafIvHi(anv)) <= (xaBeLeafIvSmax() - 8))
						},
					)
				},
			)
		},
	)
}

// Compact R17 template interpreter: `(d op . args)` defaults dst type to `"i64"` (use `b1`/`val`/`ptr`/`i8`/`i32`
// shorthand opcodes `vb`/`fw`/`i2p`/`ld8`/`ld32`/`ld64`/`st8`/`st64`/`st64m`/`z64`/`t8`/`hc`/`crt`/`+`/`-`/`*`/`&`/`|`/`^`/`~`/`<<`/`>>`/`>>s`/`==`/`!=`/`<`/`<=`/`>`/`>=`/`u<`/`u<=`/`u>`/`u>=`/`ctz`/`neg`)
// so all 14 R17 templates fit in ~3.5 KiB total in `.data` with 0 B static cons `.bss`.
func xaBeLeafRwR17Eas(p any, env any, as any, acc any) any {
	if (as == nil) {
		return reverse(acc)
	} else {
		a := alHead(as)
		return xaBeLeafRwR17Eas(
			p,
			env,
			alTail(as),
			alCons(func() any {
				if numberp(a) {
					return []any{alSym("imm-i"), a}
				} else if stringp(a) {
					return []any{alSym("var"), alCat(p, a)}
				} else if alEq(a, true) {
					return []any{alSym("imm-t")}
				} else if alEq(a, nil) {
					return []any{alSym("imm-nil")}
				} else if symbolp(a) {
					__xar_case_k := a
					switch __xar_case_k {
					case alSym("kp1"):
						return []any{alSym("imm-i"), -7046029288634856825}
					case alSym("kp2"):
						return []any{alSym("imm-i"), -4417276706812531889}
					case alSym("kp3"):
						return []any{alSym("imm-i"), 1609587929392839161}
					case alSym("kp4"):
						return []any{alSym("imm-i"), -8796714831421723037}
					case alSym("kp5"):
						return []any{alSym("imm-i"), 2870177450012600261}
					case alSym("km01"):
						return []any{alSym("imm-i"), 72340172838076673}
					case alSym("km80"):
						return []any{alSym("imm-i"), -9187201950435737472}
					default:
						if alHas(env, a) {
							return alGet(env, a)
						} else {
							return []any{alSym("var"), alCat(p, alStr(a))}
						}
					}
				} else if alEq(alHead(a), alSym("ty")) {
					return []any{alSym("imm-type"), alStr(nth(1, a))}
				} else if alEq(alHead(a), alSym("sym")) {
					return []any{alSym("imm-sym"), alStr(nth(1, a))}
				} else {
					return []any{alSym("imm-data"), alStr(nth(1, a))}
				}
			}(), acc),
		)
	}
}

// Decode compact R17 op alias `s` to AIR-L opcode string (zero static cons pairs in `.data`).
func xaBeLeafRwR17Op(s any) any {
	__xar_case_k := s
	switch __xar_case_k {
	case alSym("vb"):
		return "l.val.bits"
	case alSym("fw"):
		return "l.fix.word"
	case alSym("i2p"):
		return "l.i64.to.ptr"
	case alSym("hc"):
		return "h.const"
	case alSym("crt"), alSym("crti"):
		return "call.rt"
	case alSym("+"):
		return "l.add"
	case alSym("-"):
		return "l.sub"
	case alSym("*"):
		return "l.mul"
	case alSym("&"):
		return "l.and"
	case alSym("bor"):
		return "l.or"
	case alSym("^"):
		return "l.xor"
	case alSym("~"):
		return "l.not"
	case alSym("neg"):
		return "l.neg"
	case alSym("<<"):
		return "l.shl"
	case alSym(">>"):
		return "l.shr"
	case alSym(">>s"):
		return "l.sar"
	case alSym("ctz"):
		return "l.ctz"
	case alSym("z64"):
		return "l.zext"
	case alSym("t8"):
		return "l.trunc"
	case alSym("=="):
		return "l.eq"
	case alSym("!="):
		return "l.ne"
	case alSym("<"):
		return "l.lt"
	case alSym("<="):
		return "l.le"
	case alSym(">"):
		return "l.gt"
	case alSym(">="):
		return "l.ge"
	case alSym("u<"):
		return "l.ult"
	case alSym("u<="):
		return "l.ule"
	case alSym("u>"):
		return "l.ugt"
	case alSym("u>="):
		return "l.uge"
	case alSym("ld8"), alSym("ld32"), alSym("ld64"):
		return "l.loadx"
	case alSym("st8"), alSym("st64"):
		return "l.storex"
	case alSym("st64m"):
		return "l.store"
	default:
		return nil
	}
}

func xaBeLeafRwR17Eis(p any, env any, ss any, acc any) any {
	if (ss == nil) {
		return reverse(acc)
	} else {
		s := alHead(ss)
		d := nth(0, s)
		so := nth(1, s)
		if alEq(so, alSym("rol")) {
			dn := alCat(p, alStr(d))
			xv := alHead(xaBeLeafRwR17Eas(p, env, []any{nth(2, s)}, nil))
			k := nth(3, s)
			i0 := xaBeLeafRwMk(alCat(dn, "a"), "i64", "l.shl", []any{xv, []any{alSym("imm-i"), k}})
			i1 := xaBeLeafRwMk(alCat(dn, "b"), "i64", "l.shr", []any{xv, []any{alSym("imm-i"), alWrap((64 - k))}})
			i2 := xaBeLeafRwMk(
				dn,
				"i64",
				"l.or",
				[]any{[]any{alSym("var"), alCat(dn, "a")}, []any{alSym("var"), alCat(dn, "b")}},
			)
			return xaBeLeafRwR17Eis(p, env, alTail(ss), alCons(i2, alCons(i1, alCons(i0, acc))))
		} else {
			mop := xaBeLeafRwR17Op(so)
			op := func() any { if alTruthy(mop) { return mop }; return alStr(nth(2, s)) }()
			ty := func() any {
				if (mop == nil) {
					return alStr(so)
				} else {
					__xar_case_k := so
					switch __xar_case_k {
					case alSym("fw"), alSym("hc"), alSym("crt"):
						return "val"
					case alSym("i2p"):
						return "ptr"
					case alSym("t8"), alSym("ld8"):
						return "i8"
					case alSym("ld32"):
						return "i32"
					case alSym("=="), alSym("!="), alSym("<"), alSym("<="), alSym(">"), alSym(">="), alSym("u<"), alSym("u<="), alSym("u>"), alSym("u>="):
						return "b1"
					default:
						return "i64"
					}
				}
			}()
			eas0 := xaBeLeafRwR17Eas(
				p,
				env,
				func() any { if alTruthy(mop) { return alTail(alTail(s)) }; return alTail(alTail(alTail(s))) }(),
				nil,
			)
			eas := func() any {
				if (alTruthy(func() any {
						__xar_case_k := so
						switch __xar_case_k {
						case alSym("ld8"), alSym("ld32"), alSym("ld64"):
							return true
						default:
							return nil
						}
					}()) &&
					(xaListLen(eas0) == 2)) {
					return xaAppendFast(eas0, []any{[]any{alSym("imm-i"), 1}, []any{alSym("imm-i"), 0}})
				} else if (alTruthy(func() any {
						__xar_case_k := so
						switch __xar_case_k {
						case alSym("st8"), alSym("st64"):
							return true
						default:
							return nil
						}
					}()) &&
					(xaListLen(eas0) == 3)) {
					return []any{
						nth(0, eas0),
						nth(1, eas0),
						[]any{alSym("imm-i"), 1},
						[]any{alSym("imm-i"), 0},
						nth(2, eas0),
					}
				} else {
					return eas0
				}
			}()
			as := func() any {
				__xar_case_k := so
				switch __xar_case_k {
				case alSym("z64"), alSym("ld64"), alSym("st64"), alSym("st64m"):
					return alCons([]any{alSym("imm-type"), "i64"}, eas)
				case alSym("ld32"):
					return alCons([]any{alSym("imm-type"), "i32"}, eas)
				case alSym("t8"), alSym("ld8"), alSym("st8"):
					return alCons([]any{alSym("imm-type"), "i8"}, eas)
				default:
					return eas
				}
			}()
			return xaBeLeafRwR17Eis(
				p,
				env,
				alTail(ss),
				alCons(func() any {
					if (d == nil) {
						return xaAirMkInst(nil, op, as, nil, nil, nil)
					} else if alEqual(op, "l.i64.to.ptr") {
						return xaAirMkInst(
							[]any{[]any{alCat(p, alStr(d)), "ptr"}},
							op,
							as,
							nil,
							nil,
							[]any{[]any{"cap", "ffi"}},
						)
					} else {
						return xaBeLeafRwMk(alCat(p, alStr(d)), ty, op, as)
					}
				}(), acc),
			)
		}
	}
}

func xaBeLeafRwR17Etm(p any, env any, tm any) any {
	if alEq(alHead(tm), alSym("j")) {
		return xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), alCat(p, alStr(nth(1, tm))), xaBeLeafRwR17Eas(p, env, nth(2, tm), nil)}},
			nil,
			nil,
		)
	} else {
		return xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), alCat(p, alStr(nth(1, tm)))},
				[]any{alSym("blk-ref"), alCat(p, alStr(nth(2, tm))), xaBeLeafRwR17Eas(p, env, nth(3, tm), nil)},
				[]any{alSym("blk-ref"), alCat(p, alStr(nth(4, tm))), xaBeLeafRwR17Eas(p, env, nth(5, tm), nil)},
			},
			nil,
			nil,
		)
	}
}

// Instantiate R17 template block parameter list `ps` under fresh prefix `p` (defaulting untyped params to `i64`).
func xaBeLeafRwR17Eps(p any, ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		e := alHead(ps)
		return xaBeLeafRwR17Eps(
			p,
			alTail(ps),
			alCons(func() any { if pairp(e) { return []any{alCat(p, alStr(alHead(e))), alStr(nth(1, e)), nil} }; return []any{alCat(p, alStr(e)), "i64", nil} }(), acc),
		)
	}
}

func xaBeLeafRwR17Ebs(p any, env any, bs any, acc any) any {
	if (bs == nil) {
		return reverse(acc)
	} else {
		b := alHead(bs)
		at := func() any { if pairp(alTail(alTail(alTail(alTail(b))))) { return nth(4, b) }; return nil }()
		return xaBeLeafRwR17Ebs(
			p,
			env,
			alTail(bs),
			alCons(xaBeLeafRbMk(
				alCat(p, alStr(nth(0, b))),
				xaBeLeafRwR17Eps(p, nth(1, b), nil),
				xaBeLeafRwR17Eis(p, env, nth(2, b), nil),
				xaBeLeafRwR17Etm(p, env, nth(3, b)),
				at,
			), acc),
		)
	}
}

// Splice expanded blocks `(pre-extra pre-term new-blks jn jty bail-or-nil)` into block `bn` at `(pre . post)` for `dn`.
func xaBeLeafRwR17Commit(ref any, bn any, b any, pre any, post any, dn any, preIs any, preTm any, newBlks any, jn any, jty any, bail any) any {
	r1 := xaBeLeafRwPutBlk(
		ref,
		xaBeLeafRbMk(bn, xaBeLeafRbParams(b), xaAppendFast(pre, preIs), preTm, xaBeLeafRbAttrs(b)),
	)
	pb := xaBeLeafRwR17PutBs(r1, newBlks, nil, nil)
	r3 := xaBeLeafRwPutBlk(
		nth(0, pb),
		xaBeLeafRbMk(jn, []any{[]any{dn, jty, nil}}, post, xaBeLeafRbTerm(b), nil),
	)
	r4 := xaBeLeafRwExclSplit(
		alPut(r3, "order", xaBeLeafRwSplice(alGet(r3, "order"), bn, xaAppendFast(alCons(bn, nth(1, pb)), []any{jn}))),
		bn,
		jn,
	)
	return xaBeLeafRwDirty(
		xaBeLeafRwLog(
			r4,
			[]any{alSym("r17"), bn, jn, dn, xaBeLeafRwR17IsEffs(preIs, nil), nth(2, pb), bail},
		),
	)
}

func xaBeLeafRwR17PutBs(ref any, bs any, nms any, effs any) any {
	if (bs == nil) {
		return []any{ref, reverse(nms), reverse(effs)}
	} else {
		b := alHead(bs)
		return xaBeLeafRwR17PutBs(
			xaBeLeafRwPutBlk(ref, b),
			alTail(bs),
			alCons(xaBeLeafRbName(b), nms),
			alCons(alCons(xaBeLeafRbName(b), xaBeLeafRwR17IsEffs(xaBeLeafRbInsts(b), nil)), effs),
		)
	}
}

// Parse a flat-string R17 template `(pre-tpl tm-tpl blks-tpl)` on demand (zero static cons/GC-root bloat in `.data`/`.bss`).
func xaBeLeafRwR17P(s any, bp any) any {
	xs := xaStdParseLisp(s)
	return []any{nth(0, xs), nth(1, xs), nth(2, xs), bp}
}

// Single-engine R17 template expansion: `(pre-tpl tm-tpl blks-tpl bail-p)` -> 1 shared `fresh`/`eis`/`ebs`/`commit`.
func xaBeLeafRwR17Spec(ref any, an any, bn any, rs any, args any, avs any, pre any) any {
	z0 := xaBeLeafIvConst(0)
	na := xaListLen(args)
	pse := "((pw vb a1)(pb >> pw 3)(pp i2p pb)(sw vb a2)(sv >>s sw 3)(ew vb a3)(ev >>s ew 3)"
	if (alEqual(rs, "rt_ffi_crc32c") &&
		(na == 3) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), z0, nth(1, avs)))) {
		bp := alAnd(
			(xaBeLeafIvHi(nth(1, avs)) > 2048),
			func() any {
				return alAnd(
					(!(alHas(xaBeLeafRwTouched(ref), bn))),
					func() any {
						return xaBeLeafRwR9gPreOkP(ref, an, bn, pre)
					},
				)
			},
		)
		return xaBeLeafRwR17P(
			alCat("((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(tb hc (dt __leaf_crc32c_t0))", func() any { if alTruthy(bp) { return "(g u<= nv 32))(b g h (0 4294967295) _bl nil)" }; return ")(j h (0 4294967295))" }(), "((h (i c)((lc < i nv))(b lc b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(xr ^ c bz)(ix & xr 255)(t3 ld32 tb ix 4 11)(tz z64 t3)(cs >> c 8)(c1 ^ cs tz)(i1 + i 1))(j h (i1 c1)))(d nil((fx ^ c 4294967295)(fa & fx 4294967295)(fs << fa 3)(f fw fs))(j _j (f))))"),
			bp,
		)
	} else if (alEqual(rs, "rt_ffi_find_byte") &&
		(na == 5) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), z0, nth(2, avs))) &&
		alTruthy(xaBeLeafRwR17FixInP(nth(1, avs), 0, xaBeLeafIvSmax())) &&
		alTruthy(xaBeLeafRwR17FixInP(nth(3, avs), 0, 2040)) &&
		alTruthy(xaBeLeafRwR17LeDomP(ref, an, bn, nth(2, args), nth(3, args)))) {
		return xaBeLeafRwR17P(
			alCat(pse, "(bw vb a4)(bv >>s bw 3)(rp * bv km01)(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(x ^ w rp)(x1 - x km01)(nx ~ x)(m0 & x1 nx)(m & m0 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(ce == bz bv))(b ce h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((m1 hc -1))(j _j (m1))))"),
			nil,
		)
	} else if (alEqual(rs, "rt_ffi_memeq") &&
		(na == 6) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), nth(1, avs), nth(4, avs))) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(2, avs), nth(3, avs), nth(4, avs)))) {
		return xaBeLeafRwR17P(
			"((w1 vb a1)(b1 >> w1 3)(o1 vb a2)(v1 >>s o1 3)(q1 + b1 v1)(p1 i2p q1)(w2 vb a3)(b2 >> w2 3)(o2 vb a4)(v2 >>s o2 3)(q2 + b2 v2)(p2 i2p q2)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((u1 ld64 p1 i)(u2 ld64 p2 i)(ce == u1 u2))(b ce sn nil nq nil))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil eq nil))(tb nil((x1 ld8 p1 ti)(z1 z64 x1)(x2 ld8 p2 ti)(z2 z64 x2)(cb == z1 z2))(b cb tn nil nq nil))(tn nil((t1 + ti 1))(j th (t1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))",
			nil,
		)
	} else if (alEqual(rs, "rt_ffi_memset") &&
		(na == 4) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), z0, nth(2, avs))) &&
		alTruthy(xaBeLeafRwR17FixInP(nth(1, avs), 0, 2040))) {
		return xaBeLeafRwR17P(
			"((dw vb a1)(db >> dw 3)(dp i2p db)(bw vb a2)(bv >>s bw 3)(b8 t8 bv)(rp * bv km01)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((nil st64 dp i rp)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (a3)))(tb nil((nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))",
			nil,
		)
	} else if ((alEqual(rs, "rt_ffi_memcpy") &&
			(na == 4) &&
			alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), z0, nth(2, avs))) &&
			alTruthy(xaBeLeafRwR17SpanOkP(nth(1, avs), z0, nth(2, avs)))) ||
		(alEqual(rs, "rt_ffi_copy_at") &&
			(na == 6) &&
			alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), nth(1, avs), nth(4, avs))) &&
			alTruthy(xaBeLeafRwR17SpanOkP(nth(2, avs), nth(3, avs), nth(4, avs))))) {
		catP := (na == 6)
		return xaBeLeafRwR17P(
			alCat(func() any { if alTruthy(catP) { return "((dw vb a1)(db >> dw 3)(do vb a2)(dv >>s do 3)(da + db dv)(dp i2p da)(sw vb a3)(sb >> sw 3)(so vb a4)(sv >>s so 3)(sa + sb sv)(sp i2p sa)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))" }; return "((dw vb a1)(db >> dw 3)(dp i2p db)(sw vb a2)(sb >> sw 3)(sp i2p sb)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))" }(), "(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 sp i)(nil st64 dp i w)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (", func() any { if alTruthy(catP) { return "a5" }; return "a3" }(), ")))(tb nil((b8 ld8 sp ti)(nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))"),
			nil,
		)
	} else {
		return xaBeLeafRwR17SpecB(ref, an, bn, rs, args, avs, pse)
	}
}

// Generate one XXH64 stripe round (`m-p = nil`) or lane-merge round (`m-p = t`) template string for lane `j`.
func xaBeLeafRwR17XxhS(mP any, j any, a any) any {
	k := alStr(j)
	if alTruthy(mP) {
		return alCat("(t", k, " * v", k, " kp2)(u", k, "c rol t", k, " 31)(u", k, " * u", k, "c kp1)(x", k, " ^ ", a, " u", k, ")(y", k, " * x", k, " kp1)(z", k, " + y", k, " kp4)")
	} else {
		return alCat("(w", k, " ld64 pp si 1 ", alStr(a), ")(m", k, " * w", k, " kp2)(q", k, " + v", k, " m", k, ")(r", k, " rol q", k, " 31)(n", k, " * r", k, " kp1)")
	}
}

// Exact upstream XXH64 R17 template (`rt_ffi_xxh64`, 4-lane stripe + 8/4/1 tail + avalanche).
func xaBeLeafRwR17Xxh64(rawSeedP any) any {
	return xaBeLeafRwR17P(
		alCat(func() any { if alTruthy(rawSeedP) { return "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3))(j kj (a3))(" }; return "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(kw vb a3)(kt & kw 7)(kf == kt 0))(b kf kfx nil kcl nil)((kfx nil((k0 >>s kw 3))(j kj (k0)))(kcl nil((k1 crti (sym rt_w1d_val_to_low_u64) a3))(j kj (k1))(\"cold\"))" }(), "(kj (kv)((g32 >= nv 32))(b g32 s0 nil sm nil))(s0 nil((v1a + kv kp1)(v10 + v1a kp2)(v20 + kv kp2)(v40 - kv kp1)(l32 - nv 32))(j sl (0 v10 v20 kv v40)))(sl (si v1 v2 v3 v4)((sc <= si l32))(b sc sb nil sd nil))(sb nil(", xaBeLeafRwR17XxhS(nil, 1, 0), xaBeLeafRwR17XxhS(nil, 2, 8), xaBeLeafRwR17XxhS(nil, 3, 16), xaBeLeafRwR17XxhS(nil, 4, 24), "(si2 + si 32))(j sl (si2 n1 n2 n3 n4)))(sd nil((c1 rol v1 1)(c2 rol v2 7)(c3 rol v3 12)(c4 rol v4 18)(h0a + c1 c2)(h0b + c3 c4)(h00 + h0a h0b)", xaBeLeafRwR17XxhS(true, 1, "h00"), xaBeLeafRwR17XxhS(true, 2, "z1"), xaBeLeafRwR17XxhS(true, 3, "z2"), xaBeLeafRwR17XxhS(true, 4, "z3"), ")(j ta (si z4)))(sm nil((hs + kv kp5))(j ta (0 hs)))(ta (ti h0)((h1 + h0 nv)(l8 - nv 8))(j t8h (ti h1)))(t8h (i8 h8)((c8 <= i8 l8))(b c8 t8b nil t4 nil))(t8b nil((w8 ld64 pp i8)(p8 * w8 kp2)(q8 rol p8 31)(k8 * q8 kp1)(x8 ^ h8 k8)(d8 rol x8 27)(e8 * d8 kp1)(h8n + e8 kp4)(i8n + i8 8))(j t8h (i8n h8n)))(t4 nil((l4 - nv 4)(c40 <= i8 l4))(b c40 t4b nil t1h (i8 h8)))(t4b nil((w40 ld32 pp i8)(w4z z64 w40)(k4 * w4z kp1)(x40 ^ h8 k4)(d4 rol x40 23)(e4 * d4 kp2)(h4n + e4 kp3)(i4n + i8 4))(j t1h (i4n h4n)))(t1h (i1 h1a)((c10 < i1 nv))(b c10 t1b nil av nil))(t1b nil((b10 ld8 pp i1)(b1z z64 b10)(k10 * b1z kp5)(x10 ^ h1a k10)(d1 rol x10 11)(h1n * d1 kp1)(i1n + i1 1))(j t1h (i1n h1n)))(av nil((av1 >> h1a 33)(av2 ^ h1a av1)(av3 * av2 kp2)(av4 >> av3 29)(av5 ^ av3 av4)(av6 * av5 kp3)(av7 >> av6 32)(hf ^ av6 av7)(rv crt (sym rt_w1d_u64_to_val) hf))(j _j (rv))))"),
		nil,
	)
}

// R17 template builder for LEB128/ZigZag read (`zz-p = nil/t`) and write (`zz-p = nil/t`).
func xaBeLeafRwR17ReadLeb(zzP any, pse any) any {
	return xaBeLeafRwR17P(
		alCat(pse, "(ow vb a4)(ob >> ow 3)(fw vb a5)(fv >>s fw 3)(oa + ob fv)(op i2p oa)(ce >= sv ev))(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((b0 ld8 pp sv)(z0 z64 b0)(c0 < z0 128)(p1 + sv 1))(b c0 st (z0 p1) lp0 nil))(lp0 nil((q0 & z0 127))(j lh (p1 q0 7)))(lh (p ac sh)((cs < sh 63))(b cs lb nil b9c nil))(lb nil((cp >= p ev))(b cp er nil lb2 nil))(lb2 nil((bi ld8 pp p)(bz z64 bi)(p2 + p 1)(bm & bz 127)(bs << bm sh)(q2 bor ac bs)(hi & bz 128)(cd == hi 0)(sh2 + sh 7))(b cd st (q2 p2) lh (p2 q2 sh2)))(b9c nil((cp9 >= p ev))(b cp9 er nil b9 nil))(b9 nil((b98 ld8 pp p)(b9z z64 b98)(ov9 u> b9z 1)(b9s << b9z 63)(q9 bor ac b9s)(p9 + p 1))(b ov9 er nil st (q9 p9)))", func() any { if alTruthy(zzP) { return "(st (rv0 rp)((zs >> rv0 1)(za & rv0 1)(zn neg za)(zv ^ zs zn)(nil st64m op 0 zv)(rs << rp 3)(rw fw rs))(j _j (rw))))" }; return "(st (rv0 rp)((nil st64m op 0 rv0)(rs << rp 3)(rw fw rs))(j _j (rw))))" }()),
		nil,
	)
}

// Build R17 LEB128/ZigZag write template string (`zz-p` = zigzag, `raw-u-p` = untagged `raw-u64-mod` input).
func xaBeLeafRwR17WriteLeb(zzP any, rawUP any, pse any) any {
	return xaBeLeafRwR17P(
		alCat(pse, func() any {
			if alTruthy(zzP) {
				return "(vw vb a4)(vs >>s vw 3)(vl << vs 1)(vr >>s vs 63)(u0 ^ vl vr)(ce >= sv ev))"
			} else if alTruthy(rawUP) {
				return "(u0 + a4 0)(ce >= sv ev))"
			} else {
				return "(vw vb a4)(u0 >> vw 3)(ce >= sv ev))"
			}
		}(), "(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((c1 u< u0 128))(b c1 f1 nil ch (u0 1)))(f1 nil((b0 t8 u0)(nil st8 pp sv b0)(p1 + sv 1)(s1 << p1 3)(w1 fw s1))(j _j (w1)))(ch (tt nd)((ct u>= tt 128))(b ct cb nil ck nil))(cb nil((t2 >> tt 7)(n2 + nd 1))(j ch (t2 n2)))(ck nil((pe + sv nd)(ov > pe ev))(b ov er nil wh (sv u0)))(wh (wp wv)((cw2 u>= wv 128))(b cw2 wb nil wd nil))(wb nil((wm & wv 127)(wo bor wm 128)(w8 t8 wo)(nil st8 pp wp w8)(wp2 + wp 1)(wv2 >> wv 7))(j wh (wp2 wv2)))(wd nil((wf8 t8 wv)(nil st8 pp wp wf8)(wpf + wp 1)(ws << wpf 3)(ww fw ws))(j _j (ww))))"),
		nil,
	)
}

// Second half of R17 specs (XXH64, JSON WS/special SWAR, `.rodata` span_eq, LEB128/ZigZag read/write).
func xaBeLeafRwR17SpecB(ref any, an any, bn any, rs any, args any, avs any, pse any) any {
	z0 := xaBeLeafIvConst(0)
	na := xaListLen(args)
	if (alEqual(rs, "rt_ffi_xxh64") &&
		(na == 4) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), z0, nth(1, avs)))) {
		sn := xaBeLeafRwVname(nth(3, args))
		stg := func() any { if alTruthy(sn) { return alGet(alGet(ref, "tags"), sn) }; return nil }()
		rawP := alAnd(
			sn,
			func() any {
				return (alEqual(xaBeLeafRwTy(ref, sn), "i64") && alEqual(stg, "raw-u64-mod"))
			},
		)
		ok := alOr(
			rawP,
			func() any {
				return alOr(
					alAnd(vecp(nth(2, avs)), func() any { return xaBeLeafIvZ(nth(2, avs)) }),
					func() any {
						return (alEqual(stg, "tagged-60-unsigned") || alEqual(stg, "tagged-61-signed"))
					},
				)
			},
		)
		if alTruthy(ok) {
			return xaBeLeafRwR17Xxh64(rawP)
		} else {
			return nil
		}
	} else if (alEqual(rs, "rt_ffi_skip_json_ws") &&
		(na == 4) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), z0, nth(2, avs))) &&
		alTruthy(xaBeLeafRwR17FixInP(nth(1, avs), 0, xaBeLeafIvSmax())) &&
		alTruthy(xaBeLeafRwR17LeDomP(ref, an, bn, nth(2, args), nth(3, args)))) {
		return xaBeLeafRwR17P(
			alCat(pse, ")(j h (sv))((h (i)((c < i ev))(b c b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(cg > bz 32))(b cg d nil b2 nil))(b2 nil((sh >> 4294977024 bz)(m & sh 1)(cw != m 0)(i1 + i 1))(b cw h (i1) d nil))(d nil((fs << i 3)(f fw fs))(j _j (f))))"),
			nil,
		)
	} else if (alEqual(rs, "rt_ffi_find_json_special") &&
		(na == 4) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), z0, nth(2, avs))) &&
		alTruthy(xaBeLeafRwR17FixInP(nth(1, avs), 0, xaBeLeafIvSmax())) &&
		alTruthy(xaBeLeafRwR17LeDomP(ref, an, bn, nth(2, args), nth(3, args)))) {
		return xaBeLeafRwR17P(
			alCat(pse, "(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(q ^ w 2459565876494606882)(b ^ w 6655295901103053916)(w0 - w 2314885530818453536)(lo bor w w0)(q1 - q km01)(nq ~ q)(mq & q1 nq)(b1 - b km01)(nb ~ b)(mb & b1 nb)(m0 bor mq mb)(m1 bor lo m0)(m & m1 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(bd - bz 32)(s1 u> bd 95))(b s1 h2 nil tb2 nil))(tb2 nil((s3 == bz 34))(b s3 h2 nil tb3 nil))(tb3 nil((s4 == bz 92))(b s4 h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((es << ev 3)(ew2 fw es))(j _j (ew2))))"),
			nil,
		)
	} else if (alEqual(rs, "rt_ffi_span_eq") && (na == 4)) {
		ro := alGet(ref, "ro")
		hi := func() any { if mapp(ro) { return xaBeLeafRwDop(ref, xaBeLeafRwVname(nth(3, args)), "h.const") }; return nil }()
		a0 := func() any { if (alTruthy(hi) && alEqual(xaBeLeafRwDty(hi), "val")) { return xaBeLeafRwArg(hi, 0) }; return nil }()
		re := func() any { if (pairp(a0) && alEq(alHead(a0), alSym("imm-data")) && alHas(ro, alStr(nth(1, a0)))) { return alGet(ro, alStr(nth(1, a0))) }; return nil }()
		sl := func() any { if (alTruthy(re) && alEq(alHead(re), alSym("str"))) { return nth(1, re) }; return nil }()
		if (alTruthy(sl) &&
			alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), nth(1, avs), xaBeLeafIvConst((sl * 8))))) {
			return xaBeLeafRwR17P(
				alCat("((pw vb a1)(pb >> pw 3)(ow vb a2)(ov >>s ow 3)(pa + pb ov)(pp i2p pa))(j h (0))((h (i)((c < i ", alStr(sl), "))(b c b nil eq nil))(b nil((x1 ld8 pp i)(z1 z64 x1)(x2 ld8 a3 i 1 14)(z2 z64 x2)(ce == z1 z2))(b ce n nil nq nil))(n nil((i1 + i 1))(j h (i1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))"),
				nil,
			)
		} else {
			return nil
		}
	} else if ((alEqual(rs, "rt_ffi_read_leb128_to") || alEqual(rs, "rt_ffi_read_zigzag_to")) &&
		(na == 6) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), z0, nth(2, avs))) &&
		alTruthy(xaBeLeafRwR17FixInP(nth(1, avs), 0, xaBeLeafIvSmax())) &&
		alTruthy(xaBeLeafRwR17LeDomP(ref, an, bn, nth(2, args), nth(3, args))) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(3, avs), nth(4, avs), xaBeLeafIvConst(64)))) {
		return xaBeLeafRwR17ReadLeb(alEqual(rs, "rt_ffi_read_zigzag_to"), pse)
	} else if ((alEqual(rs, "rt_ffi_write_leb128") || alEqual(rs, "rt_ffi_write_zigzag")) &&
		(na == 5) &&
		alTruthy(xaBeLeafRwR17SpanOkP(nth(0, avs), z0, nth(2, avs))) &&
		alTruthy(xaBeLeafRwR17FixInP(nth(1, avs), 0, xaBeLeafIvSmax())) &&
		alTruthy(xaBeLeafRwR17LeDomP(ref, an, bn, nth(2, args), nth(3, args)))) {
		zzP := alEqual(rs, "rt_ffi_write_zigzag")
		vn := xaBeLeafRwVname(nth(4, args))
		rawP := alAnd(
			(!alTruthy(zzP)),
			func() any {
				return alAnd(
					vn,
					func() any {
						return (alEqual(xaBeLeafRwTy(ref, vn), "i64") && alEqual(alGet(alGet(ref, "tags"), vn), "raw-u64-mod"))
					},
				)
			},
		)
		vok := func() any {
			if alTruthy(zzP) {
				return alAnd(vecp(nth(3, avs)), func() any { return xaBeLeafIvZ(nth(3, avs)) })
			} else if alTruthy(rawP) {
				return true
			} else {
				return xaBeLeafRwR17FixInP(nth(3, avs), 0, xaBeLeafIvSmax())
			}
		}()
		if alTruthy(vok) {
			return xaBeLeafRwR17WriteLeb(zzP, rawP, pse)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when `so <= eo` is proven at block `bn` by intervals or a strictly dominating single-entry compare edge.
func xaBeLeafRwR17LeDomP(ref any, an any, bn any, so any, eo any) any {
	return alOr(
		(xaBeLeafIvHi(xaBeLeafRwAv(an, bn, so)) <= xaBeLeafIvLo(xaBeLeafRwAv(an, bn, eo))),
		func() any {
			return func() any {
				bi := xaBeLeafIvBidx(an, bn)
				cfg := alGet(an, "cfg")
				sk := func() any { if (pairp(so) && alEq(alHead(so), alSym("var"))) { return xaBeLeafIvCkey(alGet(an, "cfg"), nth(1, so)) }; return nil }()
				ek := func() any { if (pairp(eo) && alEq(alHead(eo), alSym("var"))) { return xaBeLeafIvCkey(alGet(an, "cfg"), nth(1, eo)) }; return nil }()
				return alAnd(
					bi,
					func() any {
						return alAnd(
							sk,
							func() any {
								return alAnd(
									ek,
									func() any {
										return xaBeLeafRwR17LeWalk(ref, cfg, alGet(an, "idom"), bi, sk, ek, alGet(ref, "order"))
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

func xaBeLeafRwR17LeWalk(ref any, cfg any, idom any, bi any, sk any, ek any, ns any) any {
	if (ns == nil) {
		return nil
	} else {
		pn := alHead(ns)
		b := xaBeLeafRwBlk(ref, pn)
		ta := func() any { if (alTruthy(b) && alEqual(xaBeLeafRwTop(b), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
		ci := func() any { if alTruthy(ta) { return xaBeLeafRwDinst(ref, xaBeLeafRwVname(alHead(ta))) }; return nil }()
		op := func() any { if alTruthy(ci) { return xaBeLeafRwOp(ci) }; return "" }()
		a0 := func() any { if alTruthy(ci) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0)) }; return nil }()
		a1 := func() any { if alTruthy(ci) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 1)) }; return nil }()
		k0 := func() any { if alTruthy(a0) { return xaBeLeafIvCkey(cfg, a0) }; return nil }()
		k1 := func() any { if alTruthy(a1) { return xaBeLeafIvCkey(cfg, a1) }; return nil }()
		ltP := (alEqual(op, "l.lt") || alEqual(op, "l.le"))
		gtP := (alEqual(op, "l.gt") || alEqual(op, "l.ge"))
		slot := func() any {
			if (alEqual(k0, sk) && alEqual(k1, ek)) {
				if alTruthy(ltP) {
					return 1
				} else if alTruthy(gtP) {
					return 2
				} else {
					return 0
				}
			} else if (alEqual(k0, ek) && alEqual(k1, sk)) {
				if alTruthy(gtP) {
					return 1
				} else if alTruthy(ltP) {
					return 2
				} else {
					return 0
				}
			} else {
				return 0
			}
		}()
		tn := func() any { if (slot > 0) { return nth(1, nth(slot, ta)) }; return nil }()
		tbi := func() any { if alTruthy(tn) { return alGet(alGet(cfg, "bidx"), tn) }; return nil }()
		if (alTruthy(tbi) &&
			alTruthy(xaBeLeafRwSingleEntryP(ref, tn, pn, slot)) &&
			alTruthy(xaBeLeafIvDomP(idom, tbi, bi))) {
			return true
		} else {
			return xaBeLeafRwR17LeWalk(ref, cfg, idom, bi, sk, ek, alTail(ns))
		}
	}
}

// True when runtime symbol `rs` is one of the 14 pure borrowed-slice FFI routines expanded by R17.
func xaBeLeafRwR17SymP(rs any) any {
	return alAnd(
		stringp(rs),
		func() any {
			return alAnd(
				(alLen(rs) >= 12),
				func() any {
					return alAnd(
						stringEqAt(rs, 0, "rt_ffi_"),
						func() any {
							return xaSetHas(
								rs,
								" rt_ffi_crc32c rt_ffi_find_byte rt_ffi_memeq rt_ffi_memset rt_ffi_memcpy rt_ffi_copy_at rt_ffi_xxh64 rt_ffi_skip_json_ws rt_ffi_find_json_special rt_ffi_span_eq rt_ffi_read_leb128_to rt_ffi_read_zigzag_to rt_ffi_write_leb128 rt_ffi_write_zigzag ",
							)
						},
					)
				},
			)
		},
	)
}

// (R17) Checked borrowed-slice FFI call expansion for `dn = (call.rt (sym rt_ffi_*) ...)`.
func xaBeLeafRwR17(ref any, dn any) any {
	d := xaBeLeafRwDef(ref, dn)
	bn := func() any { if (alTruthy(d) && (!(alEq(alTail(d), alSym("param"))))) { return alHead(d) }; return nil }()
	ci := func() any { if alTruthy(bn) { return alTail(d) }; return nil }()
	rs := func() any { if alTruthy(ci) { return xaBeLeafRwRtSym(ci) }; return "" }()
	args := func() any { if alTruthy(ci) { return xaAirInstArgs(ci) }; return nil }()
	capOk := xaAirCapAllowedP(
		xaAirCapBit("ffi"),
		func() any {
			c := alGet(ref, "caps")
			if (c == nil) {
				return 0
			} else {
				return c
			}
		}(),
	)
	if (!(alTruthy(capOk) &&
		alTruthy(xaBeLeafRwR17SymP(rs)) &&
		((!(alEqual(rs, "rt_ffi_crc32c"))) || alTruthy(alGet(ref, "crc-ok"))))) {
		return alSym("fail")
	} else {
		ra := xaBeLeafRwAn(ref)
		ref1 := alHead(ra)
		an := alTail(ra)
		b := xaBeLeafRwBlk(ref1, bn)
		sp := func() any { if (alTruthy(b) && (!(alEq(an, alSym("fail"))))) { return xaBeLeafRwR9gSplit(xaBeLeafRbInsts(b), ci, nil) }; return nil }()
		spec := func() any {
			if alTruthy(sp) {
				return xaBeLeafRwR17Spec(
					ref1,
					an,
					bn,
					rs,
					args,
					xaBeLeafRwR17Avs(ref1, an, bn, alTail(args), nil),
					alHead(sp),
				)
			} else {
				return nil
			}
		}()
		if (spec == nil) {
			return alSym("fail")
		} else {
			fr := xaBeLeafRwFresh(ref1, alCat(dn, "_r"))
			p := alHead(fr)
			r0 := func() any {
				if alEqual(rs, "rt_ffi_crc32c") {
					ro0 := alGet(alTail(fr), "ro")
					return alPut(alTail(fr), "ro", alPut(func() any { if mapp(ro0) { return ro0 }; return map[any]any{} }(), "__leaf_crc32c_t0", []any{alSym("i32v"), 256, nil}))
				} else {
					return alTail(fr)
				}
			}()
			env := xaBeLeafRwR17Env(
				[]any{alSym("a1"), alSym("a2"), alSym("a3"), alSym("a4"), alSym("a5")},
				alTail(args),
				map[any]any{},
			)
			preIs := xaBeLeafRwR17Eis(p, env, nth(0, spec), nil)
			preTm := xaBeLeafRwR17Etm(p, env, nth(1, spec))
			bs0 := xaBeLeafRwR17Ebs(p, env, nth(2, spec), nil)
			bp := nth(3, spec)
			blks := func() any { if alTruthy(bp) { return alCons(xaBeLeafRbMk(alCat(p, "_bl"), nil, nil, xaBeLeafRwBailTerm(), []any{"cold"}), bs0) }; return bs0 }()
			return xaBeLeafRwR17Commit(
				r0,
				bn,
				b,
				alHead(sp),
				alTail(alTail(sp)),
				dn,
				preIs,
				preTm,
				blks,
				alCat(p, "_j"),
				"val",
				func() any { if alTruthy(bp) { return alCat(p, "_bl") }; return nil }(),
			)
		}
	}
}

func xaBeLeafRwR17Env(ks any, xs any, m any) any {
	if ((ks == nil) || (xs == nil)) {
		return m
	} else {
		return xaBeLeafRwR17Env(alTail(ks), alTail(xs), alPut(m, alHead(ks), alHead(xs)))
	}
}

