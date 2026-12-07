// [Alien pure view (go) | 147 fns, 0 structs | 0 effectful]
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

// Function context #(blocks blkidx valtbl preds rpo idom nil rpo-num) in the layout of xa-air-opt-loop-fcx, so the
// loop pass's definition and immediate helpers apply to it.
func xaAirOptBwCx(fn any) any {
	blocks := xaAirFnBlocks(fn)
	blkidx := xaAirFnBlkidx(fn)
	pri := xaAirOptBlksPri(blocks, blkidx)
	return []any{
		blocks,
		blkidx,
		xaAirFnValtbl(fn),
		nth(0, pri),
		nth(1, pri),
		nth(2, pri),
		nil,
		xaAirOptBuildRpoNum(nth(1, pri), 0, map[any]any{}),
	}
}

// Block record of block id `b`.
func xaAirOptBwBlk(b int64, cx any) any {
	return alVecRef(alVecRef(cx, 0), b)
}

// Block id of the target of operand `r` when it is a `blk-ref`, else nil.
func xaAirOptBwRid(r any, cx any) any {
	if alTruthy(xaAirOptLoopRefP(r)) {
		return alGet(alVecRef(cx, 1), nth(1, r))
	} else {
		return nil
	}
}

// True when block id `b` carries the `cold` attribute.
func xaAirOptBwColdP(b any, cx any) any {
	return alAnd(
		numberp(b),
		func() any {
			return xaAirOptLicmTagP(xaAirBlkAttrs(xaAirOptBwBlk(b, cx)), "cold")
		},
	)
}

// `(root . k)` when |k| < 2^20, else nil.
func xaAirOptBwLk(root any, k any) any {
	if ((k < 1048576) && (k > -1048576)) {
		return alCons(root, k)
	} else {
		return nil
	}
}

// `(root . k)` of integer operand `a` read as `root + k` (wrapping) through `l.add`/`l.sub` of constants and the
// `l.val.bits` of a `tag0` `l.fix.word` (see the section notes), |k| < 2^20: root is an SSA name, `(bits x)` for the
// raw word of a non-pointer value x (one root however many `l.val.bits x` compute it), or nil for a constant.
func xaAirOptBwLin(a any, cx any, k any, d int64) any {
	c := xaAirOptLoopImm(a)
	if (!(c == nil)) {
		return xaAirOptBwLk(nil, (k + c))
	} else if (!alTruthy(xaAirOptLicmVarP(a))) {
		return nil
	} else if (d > 8) {
		return xaAirOptBwLk(nth(1, a), k)
	} else {
		op := xaAirOptLoopDefOp(a, cx)
		as := xaAirOptLoopDefArgs(a, cx)
		n := xaListLen(as)
		c1 := func() any { if (n == 2) { return xaAirOptLoopImm(nth(1, as)) }; return nil }()
		c0 := func() any { if (n == 2) { return xaAirOptLoopImm(nth(0, as)) }; return nil }()
		if (alEqual(op, "l.add") && numberp(c1) && alTruthy(xaAirOptLicmVarP(nth(0, as)))) {
			return xaAirOptBwLin(nth(0, as), cx, (k + c1), alWrap((d + 1)))
		} else if (alEqual(op, "l.add") && numberp(c0) && alTruthy(xaAirOptLicmVarP(nth(1, as)))) {
			return xaAirOptBwLin(nth(1, as), cx, (k + c0), alWrap((d + 1)))
		} else if (alEqual(op, "l.sub") && numberp(c1) && alTruthy(xaAirOptLicmVarP(nth(0, as)))) {
			return xaAirOptBwLin(nth(0, as), cx, (k - c1), alWrap((d + 1)))
		} else if (alEqual(op, "l.val.bits") && (n == 1) && alTruthy(xaAirOptBwTag0FwP(nth(0, as), cx))) {
			return xaAirOptBwLin(alHead(xaAirOptLoopDefArgs(nth(0, as), cx)), cx, k, alWrap((d + 1)))
		} else if (alEqual(op, "l.val.bits") &&
			(n == 1) &&
			alTruthy(xaAirOptLicmVarP(nth(0, as))) &&
			alTruthy(xaAirOptBwNonptrP(nth(1, nth(0, as)), cx))) {
			return xaAirOptBwLk([]any{alSym("bits"), nth(1, nth(0, as))}, k)
		} else {
			return xaAirOptBwLk(nth(1, a), k)
		}
	}
}

// True when operand `a` is defined by an `l.fix.word` with `(attr tag0 t)`, whose input has clear low three bits,
// so the word equals that input (without the attribute the backend emits `and -8`, which changes the low bits).
func xaAirOptBwTag0FwP(a any, cx any) any {
	ins := func() any { if alTruthy(xaAirOptLicmVarP(a)) { return xaAirOptLoopDef(nth(1, a), cx) }; return nil }()
	return alAnd(
		(!(ins == nil)),
		func() any {
			return alAnd(
				alEqual(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.fix.word"),
				func() any {
					return alAnd(
						(xaListLen(xaAirInstArgs(ins)) == 1),
						func() any {
							return xaAirOptTagsHasP(xaAirInstAttrs(ins), "tag0")
						},
					)
				},
			)
		},
	)
}

// True when `val` value `vn` is a proven non-pointer word (a fixnum or immediate fact, or an `l.fix.word` or integer
// or nil `h.const` definition): a moving GC changes a pointer's bits, so only such a value has one `(bits x)` root.
func xaAirOptBwNonptrP(vn any, cx any) any {
	ins := xaAirOptLoopDef(vn, cx)
	return alOr(
		xaAirOptLicmNonptrFactsP(xaAirOptLicmFactsOf(vn, alVecRef(cx, 2))),
		func() any {
			return alAnd(
				(!(ins == nil)),
				func() any {
					return xaAirOptLicmNonptrDefP(xaAirOptLicmOpstr(xaAirInstOp(ins)), xaAirInstArgs(ins))
				},
			)
		},
	)
}

// True when the facts of SSA value `vn` prove a packed vector, whose element count at +3 never changes, or a
// dominator of block `b` proves a packed or plain vector by a subtag test (xa-air-opt-bw-kind-dom-p). A `(kind vec)`
// fact alone does not do: it also holds for a raw struct (subtags 120 and 152), whose word at +3 is no length.
func xaAirOptBwVecP(vn any, b int64, cx any) any {
	return alOr(
		xaAirOptLicmPvecKindP(xaAirOptLicmFactsOf(vn, alVecRef(cx, 2))),
		func() any {
			return xaAirOptBwKindDomP(xaAirOptBwUnref(vn, cx, 0), b, cx, 64)
		},
	)
}

// Root of SSA name `vn` through `h.refine` copies.
func xaAirOptBwUnref(vn any, cx any, d int64) any {
	r := []any{alSym("var"), vn}
	if ((d < 8) &&
		alEqual(xaAirOptLoopDefOp(r, cx), "h.refine") &&
		alTruthy(xaAirOptLicmVarP(alHead(xaAirOptLoopDefArgs(r, cx))))) {
		return xaAirOptBwUnref(nth(1, alHead(xaAirOptLoopDefArgs(r, cx))), cx, alWrap((d + 1)))
	} else {
		return vn
	}
}

// True when operand `a` is the constant `k`.
func xaAirOptBwImmIsP(a any, k any) any {
	return alEqual(xaAirOptLoopImm(a), k)
}

// True when `b1` operand `c` tests that the value whose root is `vr` has a vector subtag:
// `(l.eq (l.and (l.load i64 V -5) 248) K)` (either operand order) with K one of 56 88 104 136 184 248.
func xaAirOptBwSubtagTestP(c any, vr any, cx any) any {
	as := func() any { if alEqual(xaAirOptLoopDefOp(c, cx), "l.eq") { return xaAirOptLoopDefArgs(c, cx) }; return nil }()
	k := func() any {
		if (!(xaListLen(as) == 2)) {
			return nil
		} else if numberp(xaAirOptLoopImm(nth(1, as))) {
			return xaAirOptLoopImm(nth(1, as))
		} else {
			return xaAirOptLoopImm(nth(0, as))
		}
	}()
	x := func() any { if numberp(xaAirOptLoopImm(nth(1, as))) { return nth(0, as) }; return nth(1, as) }()
	ms := func() any { if alEqual(xaAirOptLoopDefOp(x, cx), "l.and") { return xaAirOptLoopDefArgs(x, cx) }; return nil }()
	ld := func() any {
		if (!(xaListLen(ms) == 2)) {
			return nil
		} else if alTruthy(xaAirOptBwImmIsP(nth(1, ms), 248)) {
			return nth(0, ms)
		} else if alTruthy(xaAirOptBwImmIsP(nth(0, ms), 248)) {
			return nth(1, ms)
		} else {
			return nil
		}
	}()
	la := func() any { if alEqual(xaAirOptLoopDefOp(ld, cx), "l.load") { return xaAirOptLoopDefArgs(ld, cx) }; return nil }()
	return alAnd(
		xaAirOptLicmStrInP(alStr(k), []any{"56", "88", "104", "136", "184", "248"}),
		func() any {
			return alAnd(
				(xaListLen(la) == 3),
				func() any {
					return alAnd(
						pairp(nth(0, la)),
						func() any {
							return alAnd(
								alEqual(alStr(nth(1, nth(0, la))), "i64"),
								func() any {
									return alAnd(
										xaAirOptLicmVarP(nth(1, la)),
										func() any {
											return alAnd(
												xaAirOptBwImmIsP(nth(2, la), -5),
												func() any {
													return alEqual(xaAirOptBwUnref(nth(1, nth(1, la)), cx, 0), vr)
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

// True when a dominator of block `b` (up to `n` steps) ends in a `br` whose true arm is the next block down the
// dominator chain, entered from nowhere else, on a subtag test (xa-air-opt-bw-subtag-test-p) of the value rooted `vr`:
// a value's kind never changes, so it is then a vector at `b`.
func xaAirOptBwKindDomP(vr any, b int64, cx any, n int64) any {
	p := alGet(alVecRef(cx, 5), b)
	tm := func() any { if ((p == nil) || (p == b)) { return nil }; return xaAirBlkTerm(xaAirOptBwBlk(p, cx)) }()
	as := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
	if ((tm == nil) || (n <= 0)) {
		return nil
	} else if (alEqual(xaAirOptLicmOpstr(xaAirTermOp(tm)), "br") &&
		(xaListLen(as) == 3) &&
		alEqual(xaAirOptBwRid(nth(1, as), cx), b) &&
		(!(alEqual(xaAirOptBwRid(nth(2, as), cx), b))) &&
		alEqual(alGet(alVecRef(cx, 3), b), []any{p}) &&
		alTruthy(xaAirOptBwSubtagTestP(nth(0, as), vr, cx))) {
		return true
	} else {
		return xaAirOptBwKindDomP(vr, p, cx, alWrap((n - 1)))
	}
}

// True when operand `o` names the slow path of an inline packed-vector setter, `rt_fbip_<kind>_vec_set`, whose
// result is as long as its first argument (`<kind>-vec-set` keeps the length) or which does not return.
func xaAirOptBwLsetP(o any) any {
	return alAnd(
		pairp(o),
		func() any {
			return alAnd(
				alEq(alHead(o), alSym("imm-sym")),
				func() any {
					return xaAirOptLicmStrInP(
						alStr(nth(1, o)),
						[]any{
							"rt_fbip_f64_vec_set",
							"rt_fbip_i64_vec_set",
							"rt_fbip_i32_vec_set",
							"rt_fbip_f32_vec_set",
							"rt_fbip_u8_vec_set",
						},
					)
				},
			)
		},
	)
}

// Length root of SSA name `vn`: the value whose element count it shares, through `h.refine` copies, setter slow
// paths (xa-air-opt-bw-lset-p) and block parameters whose incoming values all share one root; `vn` itself
// otherwise. A parameter met again while it is being resolved (`stk`) keeps its own name, so a loop-carried vector
// is its own root. The root of every value a parameter receives dominates each edge into it, so between the root's
// definition and any use of the parameter the root is never redefined without the parameter being set again.
func xaAirOptBwLroot(vn any, cx any, d int64, stk any) any {
	p := xaAirOptBwPeel(vn, cx, 0)
	if ((d > 6) || alTruthy(xaAirOptLicmStrInP(p, stk))) {
		return p
	} else if (xaAirOptLoopDefOp([]any{alSym("var"), p}, cx) == nil) {
		return xaAirOptBwPlroot(p, cx, d, stk)
	} else {
		return p
	}
}

// Name `vn` past `h.refine` copies and setter slow paths (the steps of xa-air-opt-bw-lroot through instructions).
func xaAirOptBwPeel(vn any, cx any, d int64) any {
	r := []any{alSym("var"), vn}
	op := func() any { if (d > 16) { return nil }; return xaAirOptLoopDefOp(r, cx) }()
	as := func() any { if (op == nil) { return nil }; return xaAirOptLoopDefArgs(r, cx) }()
	if (alEqual(op, "h.refine") && alTruthy(xaAirOptLicmVarP(alHead(as)))) {
		return xaAirOptBwPeel(nth(1, alHead(as)), cx, alWrap((d + 1)))
	} else if (alEqual(op, "call.rt") &&
		alTruthy(xaAirOptBwLsetP(alHead(as))) &&
		pairp(alTail(as)) &&
		alTruthy(xaAirOptLicmVarP(nth(1, as)))) {
		return xaAirOptBwPeel(nth(1, nth(1, as)), cx, alWrap((d + 1)))
	} else {
		return vn
	}
}

// Length root of block parameter `vn` (xa-air-opt-bw-lroot): the root all its incoming values share, else `vn`. A
// parameter of the entry block is its own root: the function's arguments reach it too, along no edge, and a self
// tail call can make the entry block a loop header whose only edges are back edges (functions with handler blocks,
// also entered along no edge, never reach this pass).
func xaAirOptBwPlroot(vn any, cx any, d int64, stk any) any {
	b := xaAirOptLoopDblk(vn, cx)
	blk := func() any { if (numberp(b) && (!(b == 0))) { return xaAirOptBwBlk(b, cx) }; return nil }()
	j := func() any { if (blk == nil) { return nil }; return xaAirOptBwPidx(xaAirBlkParams(blk), vn, 0) }()
	args := func() any { if (j == nil) { return nil }; return xaAirOptBwInArgs(alGet(alVecRef(cx, 3), b), xaAirBlkName(blk), j, cx, nil) }()
	ns := func() any { if (args == nil) { return nil }; return xaAirOptBwPeelAll(args, cx, nil) }()
	r := func() any { if (ns == nil) { return nil }; return xaAirOptBwLrootAll(ns, cx, alWrap((d + 1)), alCons(vn, stk), nil) }()
	if stringp(r) {
		return r
	} else {
		return vn
	}
}

// Distinct names (xa-air-opt-bw-peel) of the operands `as`, onto `acc`; nil when one is not an SSA name.
func xaAirOptBwPeelAll(as any, cx any, acc any) any {
	if (as == nil) {
		return acc
	} else if (!alTruthy(xaAirOptLicmVarP(alHead(as)))) {
		return nil
	} else {
		p := xaAirOptBwPeel(nth(1, alHead(as)), cx, 0)
		return xaAirOptBwPeelAll(
			alTail(as),
			cx,
			func() any { if alTruthy(xaAirOptLicmStrInP(p, acc)) { return acc }; return alCons(p, acc) }(),
		)
	}
}

// Index of parameter `vn` in the `(name type ...)` entries `ps`, counting from `j`, or nil.
func xaAirOptBwPidx(ps any, vn any, j int64) any {
	if (ps == nil) {
		return nil
	} else if alEqual(alHead(alHead(ps)), vn) {
		return j
	} else {
		return xaAirOptBwPidx(alTail(ps), vn, alWrap((j + 1)))
	}
}

// Operands the edges from the predecessor blocks `ps` into block `bn` pass at parameter `j`, onto `acc`; nil when
// a predecessor's terminator is not a `jump` or `br` or an edge passes no such operand.
func xaAirOptBwInArgs(ps any, bn any, j int64, cx any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		tm := xaAirBlkTerm(xaAirOptBwBlk(alHead(ps), cx))
		op := func() any { if (tm == nil) { return "" }; return xaAirOptLicmOpstr(xaAirTermOp(tm)) }()
		xs := func() any { if (alEqual(op, "jump") || alEqual(op, "br")) { return xaAirOptBwEdgeArgs(xaAirTermArgs(tm), bn, j, nil) }; return nil }()
		if ((xs == nil) || alTruthy(xaAirOptBwAnyNilP(xs))) {
			return nil
		} else {
			return xaAirOptBwInArgs(alTail(ps), bn, j, cx, xaAppendFast(xs, acc))
		}
	}
}

// Operand `j` of every `blk-ref` operand of `os` targeting block `bn`, onto `acc` (nil for a missing operand).
func xaAirOptBwEdgeArgs(os any, bn any, j int64, acc any) any {
	if (!pairp(os)) {
		return acc
	} else if (alTruthy(xaAirOptLoopRefP(alHead(os))) && alEqual(nth(1, alHead(os)), bn)) {
		return xaAirOptBwEdgeArgs(
			alTail(os),
			bn,
			j,
			alCons(func() any { if (j < xaListLen(nth(2, alHead(os)))) { return nth(j, nth(2, alHead(os))) }; return nil }(), acc),
		)
	} else {
		return xaAirOptBwEdgeArgs(alTail(os), bn, j, acc)
	}
}

// True when some element of list `xs` is nil.
func xaAirOptBwAnyNilP(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(xs) == nil) {
		return true
	} else {
		return xaAirOptBwAnyNilP(alTail(xs))
	}
}

// Length root shared by every SSA name of `ns`, else nil.
func xaAirOptBwLrootAll(ns any, cx any, d int64, stk any, r any) any {
	if (ns == nil) {
		return r
	} else {
		x := xaAirOptBwLroot(alHead(ns), cx, d, stk)
		if ((r == nil) || alEqual(x, r)) {
			return xaAirOptBwLrootAll(alTail(ns), cx, d, stk, x)
		} else {
			return nil
		}
	}
}

// Length root (xa-air-opt-bw-lroot) of V when operand `n` is `(l.load (type i64) V (i 3))` and that root is a vector
// proven at block `b` (xa-air-opt-bw-vec-p), so `n` is its element count; else nil.
func xaAirOptBwCount(n any, b int64, cx any) any {
	as := xaAirOptLoopDefArgs(n, cx)
	vr := func() any {
		if (alEqual(xaAirOptLoopDefOp(n, cx), "l.load") &&
			(xaListLen(as) == 3) &&
			pairp(nth(0, as)) &&
			alEq(alHead(nth(0, as)), alSym("imm-type")) &&
			alEqual(alStr(nth(1, nth(0, as))), "i64") &&
			alTruthy(xaAirOptLicmVarP(nth(1, as))) &&
			alEqual(xaAirOptLoopImm(nth(2, as)), 3)) {
			return xaAirOptBwLroot(nth(1, nth(1, as)), cx, 0, nil)
		} else {
			return nil
		}
	}()
	if (stringp(vr) && alTruthy(xaAirOptBwVecP(vr, b, cx))) {
		return vr
	} else {
		return nil
	}
}

// `(V . lk)` of bound operand `n` of a check in block `b`: lk 'r for the element count of V, 't for that count
// shifted left by 3 (the bound of an 8-byte lane's tagged index). Nil for any other bound.
func xaAirOptBwBound(n any, b int64, cx any) any {
	as := xaAirOptLoopDefArgs(n, cx)
	if (alEqual(xaAirOptLoopDefOp(n, cx), "l.shl") &&
		(xaListLen(as) == 2) &&
		alEqual(xaAirOptLoopImm(nth(1, as)), 3)) {
		v := xaAirOptBwCount(nth(0, as), b, cx)
		if (v == nil) {
			return nil
		} else {
			return alCons(v, true)
		}
	} else {
		v := xaAirOptBwCount(n, b, cx)
		if (v == nil) {
			return nil
		} else {
			return alCons(v, alSym("r"))
		}
	}
}

// `(form root k)` of the index `a` of a check against a bound of shape `lk`: 't a tagged root + k (for 't bounds), 's
// an untagged `(l.sar root+k 3)`, 'p a raw root + k, 'c a constant k in [0, 2^31). Nil otherwise.
func xaAirOptBwForm(a any, lk any, cx any) any {
	l := xaAirOptBwLin(a, cx, 0, 0)
	if (l == nil) {
		return nil
	} else if alEq(lk, true) {
		if (alHead(l) == nil) {
			return nil
		} else {
			return []any{true, alHead(l), alTail(l)}
		}
	} else if (alHead(l) == nil) {
		if ((alTail(l) >= 0) && (alTail(l) < 2147483648)) {
			return []any{alSym("c"), nil, alTail(l)}
		} else {
			return nil
		}
	} else {
		r := []any{alSym("var"), alHead(l)}
		as := xaAirOptLoopDefArgs(r, cx)
		w := func() any {
			if (alEqual(alTail(l), 0) &&
				alEqual(xaAirOptLoopDefOp(r, cx), "l.sar") &&
				(xaListLen(as) == 2) &&
				alEqual(xaAirOptLoopImm(nth(1, as)), 3)) {
				return xaAirOptBwLin(nth(0, as), cx, 0, 0)
			} else {
				return nil
			}
		}()
		if ((!(w == nil)) && (!(alHead(w) == nil))) {
			return []any{alSym("s"), alHead(w), alTail(w)}
		} else {
			return []any{alSym("p"), alHead(l), alTail(l)}
		}
	}
}

// Bounds-check site of block `b`: its `br` tests `(l.ult A L)` defined in `b`, with a cold false arm and a non-cold
// true arm, L a bound of xa-air-opt-bw-bound and A an index of xa-air-opt-bw-form. Returns
// (b cname t-ref f-ref V lk form root k lname) or nil.
func xaAirOptBwSite(b int64, cx any) any {
	tm := xaAirBlkTerm(xaAirOptBwBlk(b, cx))
	as := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
	ok := alAnd(
		(!(tm == nil)),
		func() any {
			return alAnd(
				alEqual(xaAirOptLicmOpstr(xaAirTermOp(tm)), "br"),
				func() any {
					return alAnd(
						(xaListLen(as) == 3),
						func() any {
							return alAnd(
								xaAirOptLicmVarP(nth(0, as)),
								func() any {
									return alAnd(
										numberp(xaAirOptBwRid(nth(1, as), cx)),
										func() any {
											return alAnd(
												xaAirOptBwColdP(xaAirOptBwRid(nth(2, as), cx), cx),
												func() any {
													return ((!(alTruthy(xaAirOptBwColdP(xaAirOptBwRid(nth(1, as), cx), cx)))) &&
														alEqual(xaAirOptLoopDblk(nth(1, nth(0, as)), cx), b) &&
														alEqual(xaAirOptLoopDefOp(nth(0, as), cx), "l.ult"))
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
	ca := func() any { if alTruthy(ok) { return xaAirOptLoopDefArgs(nth(0, as), cx) }; return nil }()
	bd := func() any { if ((xaListLen(ca) == 2) && alTruthy(xaAirOptLicmVarP(nth(1, ca)))) { return xaAirOptBwBound(nth(1, ca), b, cx) }; return nil }()
	fm := func() any { if (bd == nil) { return nil }; return xaAirOptBwForm(nth(0, ca), alTail(bd), cx) }()
	if (fm == nil) {
		return nil
	} else {
		return []any{
			b,
			nth(1, nth(0, as)),
			nth(1, as),
			nth(2, as),
			alHead(bd),
			alTail(bd),
			nth(0, fm),
			nth(1, fm),
			nth(2, fm),
			nth(1, nth(1, ca)),
		}
	}
}

// Group key of site `s`: the members of one group share the vector, the bound shape, the index form and the root.
// Every part is length-prefixed (xa-air-opt-bw-kpart), so distinct parts never spell one key whatever the names hold.
func xaAirOptBwKey(s any) any {
	return alCat(xaAirOptBwKpart(nth(4, s)), xaAirOptBwKpart(alStr(nth(5, s))), xaAirOptBwKpart(alStr(nth(6, s))), xaAirOptBwKroot(nth(7, s)))
}

// Sign key of site `s`: one per root over the byte offsets of a tagged root ('t, 's) or the element offsets of a raw
// root ('p); nil for a constant index, which needs no lower bound.
func xaAirOptBwSkey(s any) any {
	if (alEq(nth(6, s), true) || alEq(nth(6, s), alSym("s"))) {
		return alCat("B", xaAirOptBwKroot(nth(7, s)))
	} else if alEq(nth(6, s), alSym("p")) {
		return alCat("E", xaAirOptBwKroot(nth(7, s)))
	} else {
		return nil
	}
}

// String `x` as a key part: its length, a colon, then `x`, so a concatenation of parts parses back uniquely.
func xaAirOptBwKpart(x any) any {
	return alCat(alStr(alLen(x)), ":", x)
}

// Index root `r` as a key part: `C` for none (a constant index), `V` and the part of an SSA name, `B` and the part of
// the value of a `(bits x)` root.
func xaAirOptBwKroot(r any) any {
	if (r == nil) {
		return "C"
	} else if stringp(r) {
		return alCat("V", xaAirOptBwKpart(r))
	} else {
		return alCat("B", xaAirOptBwKpart(alStr(nth(1, r))))
	}
}

// True when every block of `ps` is one of the block ids `ok` or is cold.
func xaAirOptBwColdPredsP(ps any, ok any, cx any) any {
	if (ps == nil) {
		return true
	} else if (alTruthy(xaAirOptIntInListP(alHead(ps), ok)) || alTruthy(xaAirOptBwColdP(alHead(ps), cx))) {
		return xaAirOptBwColdPredsP(alTail(ps), ok, cx)
	} else {
		return nil
	}
}

// Target block id of block `b`'s terminator when it is a plain `jump`, else nil.
func xaAirOptBwJumpTo(b int64, cx any) any {
	tm := xaAirBlkTerm(xaAirOptBwBlk(b, cx))
	as := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
	if ((!(tm == nil)) && alEqual(xaAirOptLicmOpstr(xaAirTermOp(tm)), "jump") && (xaListLen(as) == 1)) {
		return xaAirOptBwRid(nth(0, as), cx)
	} else {
		return nil
	}
}

// True when block `b` carries no attribute.
func xaAirOptBwBareP(b int64, cx any) any {
	return (xaAirBlkAttrs(xaAirOptBwBlk(b, cx)) == nil)
}

// Join of the two non-cold arms `x`, `y` of the branch ending block `b`: a diamond whose arms, each entered only from
// `b`, jump to one block J, or a triangle whose arm entered only from `b` jumps to the other arm J. J is neither `b`
// nor `h`, has no attribute and no non-cold predecessor but the diamond's. Nil otherwise.
func xaAirOptBwJoin(b int64, x int64, y int64, h int64, cx any) any {
	jx := xaAirOptBwJumpTo(x, cx)
	jy := xaAirOptBwJumpTo(y, cx)
	sx := alAnd(
		alEqual(alGet(alVecRef(cx, 3), x), []any{b}),
		func() any {
			return xaAirOptBwBareP(x, cx)
		},
	)
	sy := alAnd(
		alEqual(alGet(alVecRef(cx, 3), y), []any{b}),
		func() any {
			return xaAirOptBwBareP(y, cx)
		},
	)
	jp := func() any {
		if (alTruthy(sx) && alTruthy(sy) && numberp(jx) && alEqual(jx, jy)) {
			return alCons(jx, []any{x, y})
		} else if (alTruthy(sx) && alEqual(jx, y)) {
			return alCons(y, []any{b, x})
		} else if (alTruthy(sy) && alEqual(jy, x)) {
			return alCons(x, []any{b, y})
		} else {
			return nil
		}
	}()
	if ((!(jp == nil)) &&
		(!(alHead(jp) == b)) &&
		(!(alHead(jp) == h)) &&
		alTruthy(xaAirOptBwBareP(alHead(jp), cx)) &&
		alTruthy(xaAirOptBwColdPredsP(alGet(alVecRef(cx, 3), alHead(jp)), alTail(jp), cx))) {
		return alHead(jp)
	} else {
		return nil
	}
}

// Next hot-spine block after block `b` (never the head `h`): its sole non-cold successor (a jump target, or the
// non-cold arm of a branch whose other arm is cold) when that block has no attributes and every other predecessor is
// cold, or the join of a two-armed diamond or triangle (xa-air-opt-bw-join). Nil otherwise.
func xaAirOptBwNext(b int64, h int64, cx any) any {
	tm := xaAirBlkTerm(xaAirOptBwBlk(b, cx))
	op := func() any { if (tm == nil) { return "" }; return xaAirOptLicmOpstr(xaAirTermOp(tm)) }()
	as := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
	x := func() any { if (alEqual(op, "br") && (xaListLen(as) == 3)) { return xaAirOptBwRid(nth(1, as), cx) }; return nil }()
	y := func() any { if (alEqual(op, "br") && (xaListLen(as) == 3)) { return xaAirOptBwRid(nth(2, as), cx) }; return nil }()
	cx1 := xaAirOptBwColdP(x, cx)
	cy := xaAirOptBwColdP(y, cx)
	r := func() any {
		if (alEqual(op, "jump") && (xaListLen(as) == 1)) {
			return xaAirOptBwRid(nth(0, as), cx)
		} else if ((x == nil) || (y == nil) || (x == y)) {
			return nil
		} else if (alTruthy(cy) && (!alTruthy(cx1))) {
			return x
		} else if (alTruthy(cx1) && (!alTruthy(cy))) {
			return y
		} else {
			return nil
		}
	}()
	if (numberp(r) &&
		(!(r == b)) &&
		(!(r == h)) &&
		alTruthy(xaAirOptBwBareP(r, cx)) &&
		alTruthy(xaAirOptBwColdPredsP(alGet(alVecRef(cx, 3), r), []any{b}, cx))) {
		return r
	} else if ((r == nil) && numberp(x) && numberp(y) && (!(x == y)) && (!alTruthy(cx1)) && (!alTruthy(cy))) {
		return xaAirOptBwJoin(b, x, y, h, cx)
	} else {
		return nil
	}
}

// Blocks of the hot spine from block `b` below head `h`, in order, within `nlim` blocks and `ilim` instructions.
func xaAirOptBwSpine(b int64, h int64, cx any, nlim int64, ilim int64, acc any) any {
	nx := func() any { if ((nlim <= 1) || (ilim <= 0)) { return nil }; return xaAirOptBwNext(b, h, cx) }()
	if (nx == nil) {
		return reverse(alCons(b, acc))
	} else {
		return xaAirOptBwSpine(
			nx,
			h,
			cx,
			alWrap((nlim - 1)),
			alWrap((ilim - alLen(xaAirBlkInsts(xaAirOptBwBlk(nx, cx))))),
			alCons(b, acc),
		)
	}
}

// Sites of the spine blocks `bs`, in order.
func xaAirOptBwSites(bs any, cx any, acc any) any {
	if (bs == nil) {
		return reverse(acc)
	} else {
		s := xaAirOptBwSite(alHead(bs), cx)
		return xaAirOptBwSites(
			alTail(bs),
			cx,
			func() any { if (s == nil) { return acc }; return alCons(s, acc) }(),
		)
	}
}

// True when SSA value `vn` is available at the end of block `h`: defined in a block that dominates `h`.
func xaAirOptBwAvailP(vn any, h int64, cx any) any {
	d := func() any { if stringp(vn) { return xaAirOptLoopDblk(vn, cx) }; return nil }()
	return alAnd(numberp(d), func() any { return xaAirVDomP(d, h, alVecRef(cx, 5)) })
}

// True when index root `r` (an SSA name or `(bits x)`) is available at the end of block `h`.
func xaAirOptBwRootAvailP(r any, h int64, cx any) any {
	return xaAirOptBwAvailP(func() any { if pairp(r) { return nth(1, r) }; return r }(), h, cx)
}

// True when a guard at the end of head block `h` can evaluate member site `s`: its root is available there (or it
// has none), and so is its bound, or else its vector, proven a vector there too, whose count the guard then reads.
func xaAirOptBwEligP(s any, h int64, cx any) any {
	return alAnd(
		alOr((nth(7, s) == nil), func() any { return xaAirOptBwRootAvailP(nth(7, s), h, cx) }),
		func() any {
			return alOr(
				xaAirOptBwAvailP(nth(9, s), h, cx),
				func() any {
					return alAnd(
						xaAirOptBwAvailP(nth(4, s), h, cx),
						func() any {
							return xaAirOptBwVecP(nth(4, s), h, cx)
						},
					)
				},
			)
		},
	)
}

// Groups of the eligible sites `ss` as `(key . members)` in first-seen key order, members in spine order.
func xaAirOptBwGroups(ss any, h int64, cx any, gm any, keys any) any {
	if (ss == nil) {
		return xaAirOptBwGroupList(reverse(keys), gm, nil)
	} else if (!((alHead(alHead(ss)) == h) || alTruthy(xaAirOptBwEligP(alHead(ss), h, cx)))) {
		return xaAirOptBwGroups(alTail(ss), h, cx, gm, keys)
	} else {
		k := xaAirOptBwKey(alHead(ss))
		old := alGet(gm, k)
		return xaAirOptBwGroups(
			alTail(ss),
			h,
			cx,
			alPut(gm, k, alCons(alHead(ss), func() any { if (old == nil) { return nil }; return old }())),
			func() any { if (old == nil) { return alCons(k, keys) }; return keys }(),
		)
	}
}

// `(key . members)` pairs of the grouped sites, members back in spine order.
func xaAirOptBwGroupList(keys any, gm any, acc any) any {
	if (keys == nil) {
		return reverse(acc)
	} else {
		return xaAirOptBwGroupList(
			alTail(keys),
			gm,
			alCons(alCons(alHead(keys), reverse(alGet(gm, alHead(keys)))), acc),
		)
	}
}

// Member of `ss` with the greatest offset (the first such), or `best`.
func xaAirOptBwTop(ss any, best any) any {
	if (ss == nil) {
		return best
	} else if ((best == nil) || (nth(8, alHead(ss)) > nth(8, best))) {
		return xaAirOptBwTop(alTail(ss), alHead(ss))
	} else {
		return xaAirOptBwTop(alTail(ss), best)
	}
}

// `(hi top-site)` conditions of the groups `gs`, skipping a group whose top member is the head check itself.
func xaAirOptBwHconds(gs any, hs any, acc any) any {
	if (gs == nil) {
		return acc
	} else {
		top := xaAirOptBwTop(alTail(alHead(gs)), nil)
		return xaAirOptBwHconds(
			alTail(gs),
			hs,
			func() any { if ((top == nil) || ((alHead(top) == alHead(hs)) && alEqual(nth(8, top), nth(8, hs)))) { return acc }; return alCons([]any{alSym("hi"), top}, acc) }(),
		)
	}
}

// Map sign key -> `(least-offset site . greatest offset)` over the members of groups `gs`, keys listed in `ord`.
func xaAirOptBwSmap(ss any, sm any, ord any) any {
	if (ss == nil) {
		return alCons(sm, ord)
	} else {
		s := alHead(ss)
		sk := xaAirOptBwSkey(s)
		old := func() any { if (sk == nil) { return nil }; return alGet(sm, sk) }()
		if (sk == nil) {
			return xaAirOptBwSmap(alTail(ss), sm, ord)
		} else if (old == nil) {
			return xaAirOptBwSmap(alTail(ss), alPut(sm, sk, alCons(s, nth(8, s))), alCons(sk, ord))
		} else {
			return xaAirOptBwSmap(
				alTail(ss),
				alPut(sm, sk, alCons(func() any { if (nth(8, s) < nth(8, alHead(old))) { return s }; return alHead(old) }(), func() any { if (nth(8, s) > alTail(old)) { return nth(8, s) }; return alTail(old) }())),
				ord,
			)
		}
	}
}

// Members of groups `gs`, concatenated.
func xaAirOptBwMembers(gs any, acc any) any {
	if (gs == nil) {
		return acc
	} else {
		return xaAirOptBwMembers(alTail(gs), xaAppendFast(alTail(alHead(gs)), acc))
	}
}

// `(sign site)` conditions for the sign keys `ks` of map `sm`, skipping a key the head check covers (same key, offset
// no greater than the least) or the root's range facts prove non-negative over the key's offsets.
func xaAirOptBwSconds(ks any, sm any, hs any, cx any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		e := alGet(sm, alHead(ks))
		s := alHead(e)
		hk := xaAirOptBwSkey(hs)
		cov := alOr(
			(alEqual(hk, alHead(ks)) && (nth(8, hs) <= nth(8, s))),
			func() any {
				return xaAirOptBwNonnegP(nth(7, s), nth(8, s), alTail(e), cx)
			},
		)
		return xaAirOptBwSconds(
			alTail(ks),
			sm,
			hs,
			cx,
			func() any { if alTruthy(cov) { return acc }; return alCons([]any{alSym("sign"), s}, acc) }(),
		)
	}
}

// Guard conditions of the groups `gs` under head site `hs`: one compare each on the hot path.
func xaAirOptBwConds(gs any, hs any, cx any) any {
	sm := xaAirOptBwSmap(xaAirOptBwMembers(gs, nil), map[any]any{}, nil)
	return reverse(xaAirOptBwSconds(reverse(alTail(sm)), alHead(sm), hs, cx, xaAirOptBwHconds(gs, hs, nil)))
}

// Hot-path compares saved by guarding the groups `gs`: their members, less the head check that stays, less the guard.
func xaAirOptBwGain(gs any, hs any, cx any) any {
	return ((xaListLen(xaAirOptBwMembers(gs, nil)) - 1) - xaListLen(xaAirOptBwConds(gs, hs, cx)))
}

// Groups to guard: the head group, then each later group in spine order that raises the gain without a sign test of
// another root (xa-air-opt-bw-foreign-sign-p).
func xaAirOptBwPick(gs any, inc any, hs any, cx any) any {
	if (gs == nil) {
		return reverse(inc)
	} else {
		with := xaAppendFast(inc, []any{alHead(gs)})
		return xaAirOptBwPick(
			alTail(gs),
			func() any {
				if ((xaAirOptBwGain(with, hs, cx) > xaAirOptBwGain(inc, hs, cx)) &&
					(!(alTruthy(xaAirOptBwForeignSignP(xaAirOptBwConds(with, hs, cx), xaAirOptBwSkey(hs)))))) {
					return with
				} else {
					return inc
				}
			}(),
			hs,
			cx,
		)
	}
}

// True when the conditions `cs` test the sign of a root other than the head's (sign key `hk`). Negative indices are
// legitimate (a typed read wraps them, and code reads lane -1 of an unused slot), so such a test can fail on the hot
// path every time, running the guard and then the whole original region; the head's own root reaches the region
// only after its check has proven it non-negative, so only offsets below the head's can fail there.
func xaAirOptBwForeignSignP(cs any, hk any) any {
	if (cs == nil) {
		return nil
	} else if (alEq(alHead(alHead(cs)), alSym("sign")) &&
		(!(alEqual(xaAirOptBwSkey(nth(1, alHead(cs))), hk)))) {
		return true
	} else {
		return xaAirOptBwForeignSignP(alTail(cs), hk)
	}
}

// `(lo . hi)` of a `(range LO HI)` fact in `fs`, or nil.
func xaAirOptBwRangeFact(fs any) any {
	if (fs == nil) {
		return nil
	} else if (pairp(alHead(fs)) &&
		alEqual(alStr(alHead(alHead(fs))), "range") &&
		(xaListLen(alHead(fs)) == 3) &&
		numberp(nth(1, alHead(fs))) &&
		numberp(nth(2, alHead(fs)))) {
		return alCons(nth(1, alHead(fs)), nth(2, alHead(fs)))
	} else {
		return xaAirOptBwRangeFact(alTail(fs))
	}
}

// `(lo . hi)` when both lie within +-2^62, else nil.
func xaAirOptBwRok(lo any, hi any) any {
	if (numberp(lo) &&
		numberp(hi) &&
		(lo <= hi) &&
		(lo >= -4611686018427387904) &&
		(hi <= 4611686018427387904)) {
		return alCons(lo, hi)
	} else {
		return nil
	}
}

// Exact interval `(lo . hi)` of integer operand `a`: constants; the `l.val.bits` of a fixnum with a `(range LO HI)`
// fact (eight times its range) or an `i64` with one; `l.add`, and `l.shl`/`l.mul`/`l.sar` of a non-negative interval
// by a small constant. Nil when unbounded or beyond +-2^62.
func xaAirOptBwRng(a any, cx any, d int64) any {
	c := xaAirOptLoopImm(a)
	if (!(c == nil)) {
		return xaAirOptBwRok(c, c)
	} else if ((!alTruthy(xaAirOptLicmVarP(a))) || (d > 6)) {
		return nil
	} else {
		op := xaAirOptLoopDefOp(a, cx)
		as := xaAirOptLoopDefArgs(a, cx)
		fs := xaAirOptLicmFactsOf(nth(1, a), alVecRef(cx, 2))
		if (alEqual(op, "l.val.bits") && (xaListLen(as) == 1) && alTruthy(xaAirOptLicmVarP(nth(0, as)))) {
			return xaAirOptBwBitsRng(nth(1, nth(0, as)), cx)
		} else if (!(xaAirOptBwRangeFact(fs) == nil)) {
			if alEqual(xaAirOptLicmTypeOf(nth(1, a), alVecRef(cx, 2)), "i64") {
				r := xaAirOptBwRangeFact(fs)
				return xaAirOptBwRok(alHead(r), alTail(r))
			} else {
				return nil
			}
		} else if (xaListLen(as) == 2) {
			return xaAirOptBwRng2(op, nth(0, as), nth(1, as), cx, d)
		} else {
			return nil
		}
	}
}

// Interval of the raw word of fixnum value `x`: eight times its `(range LO HI)` fact, or nil.
func xaAirOptBwBitsRng(x any, cx any) any {
	vf := xaAirOptLicmFactsOf(x, alVecRef(cx, 2))
	r := func() any { if alTruthy(xaAirOptLicmTagP(vf, "fix")) { return xaAirOptBwRangeFact(vf) }; return nil }()
	if (r == nil) {
		return nil
	} else {
		return xaAirOptBwRok((8 * alHead(r)), (8 * alTail(r)))
	}
}

// Binary step of xa-air-opt-bw-rng.
func xaAirOptBwRng2(op any, x any, y any, cx any, d int64) any {
	rx := xaAirOptBwRng(x, cx, alWrap((d + 1)))
	c := xaAirOptLoopImm(y)
	ry := func() any { if (rx == nil) { return nil }; return xaAirOptBwRng(y, cx, alWrap((d + 1))) }()
	if ((rx == nil) || (ry == nil)) {
		return nil
	} else if alEqual(op, "l.add") {
		return xaAirOptBwRok((alHead(rx) + alHead(ry)), (alTail(rx) + alTail(ry)))
	} else if ((c == nil) || (alHead(rx) < 0) || (c < 0)) {
		return nil
	} else if (alEqual(op, "l.shl") && (c <= 16)) {
		return xaAirOptBwRok((alHead(rx) * xaAirOptKbPow2(c)), (alTail(rx) * xaAirOptKbPow2(c)))
	} else if (alEqual(op, "l.mul") && (c < 1048576)) {
		return xaAirOptBwRok((alHead(rx) * c), (alTail(rx) * c))
	} else if (alEqual(op, "l.sar") && (c < 63)) {
		return xaAirOptBwRok(xaAirOptKbSar(alHead(rx), c), xaAirOptKbSar(alTail(rx), c))
	} else {
		return nil
	}
}

// True when the range facts prove `root + kmin >= 0` with `root + kmax` below 2^62, so no offset of the key wraps.
func xaAirOptBwNonnegP(root any, kmin any, kmax any, cx any) any {
	r := func() any {
		if stringp(root) {
			return xaAirOptBwRng([]any{alSym("var"), root}, cx, 0)
		} else if pairp(root) {
			return xaAirOptBwBitsRng(nth(1, root), cx)
		} else {
			return nil
		}
	}()
	return ((!(r == nil)) && ((alHead(r) + kmin) >= 0) && ((alTail(r) + kmax) < 4611686018427387904))
}

// Successor block ids of block `b`.
func xaAirOptBwSuccs(b int64, cx any) any {
	return xaAirOptBlkSuccs(xaAirOptBwBlk(b, cx), alVecRef(cx, 1))
}

// Blocks reached from work list `wl` without passing merge block `m`: `(rset . xset)`, rset holding the blocks with
// successors and xset the successor-free ones. Nil when the walk meets head `h` or exceeds 320 blocks.
func xaAirOptBwWalk(wl any, h int64, m int64, cx any, rset any, xset any, n int64) any {
	if (wl == nil) {
		return alCons(rset, xset)
	} else if (n > 320) {
		return nil
	} else if ((alHead(wl) == m) || alHas(rset, alHead(wl)) || alHas(xset, alHead(wl))) {
		return xaAirOptBwWalk(alTail(wl), h, m, cx, rset, xset, n)
	} else if (alHead(wl) == h) {
		return nil
	} else {
		ss := xaAirOptBwSuccs(alHead(wl), cx)
		if (ss == nil) {
			return xaAirOptBwWalk(alTail(wl), h, m, cx, rset, alPut(xset, alHead(wl), true), alWrap((n + 1)))
		} else {
			return xaAirOptBwWalk(
				xaAppendFast(ss, alTail(wl)),
				h,
				m,
				cx,
				alPut(rset, alHead(wl), true),
				xset,
				alWrap((n + 1)),
			)
		}
	}
}

// True when every block of `ps` is in `rset`.
func xaAirOptBwPredsInP(ps any, rset any) any {
	if (ps == nil) {
		return true
	} else if alHas(rset, alHead(ps)) {
		return xaAirOptBwPredsInP(alTail(ps), rset)
	} else {
		return nil
	}
}

// Splits the successor-free blocks `xs`: one that reads a value the region defines (`dm`) joins the region when only
// region blocks precede it, one that reads none stays a shared exit. `(rset . shared)`, or nil when a block that
// reads a region value has another predecessor.
func xaAirOptBwAbsorb(xs any, cx any, rset any, dm any, shared any) any {
	if (xs == nil) {
		return alCons(rset, shared)
	} else if (xaAirOptBwBlkUses(xaAirOptBwBlk(alHead(xs), cx), dm) == nil) {
		return xaAirOptBwAbsorb(alTail(xs), cx, rset, dm, alCons(alHead(xs), shared))
	} else if alTruthy(xaAirOptBwPredsInP(alGet(alVecRef(cx, 3), alHead(xs)), rset)) {
		return xaAirOptBwAbsorb(alTail(xs), cx, alPut(rset, alHead(xs), true), dm, shared)
	} else {
		return nil
	}
}

// True when instruction vector `insts` from `i` holds no catch, case or arena instruction.
func xaAirOptBwPlainInstsP(insts []any, i int64) any {
	if (i >= alLen(insts)) {
		return true
	} else {
		op := xaAirOptLicmOpstr(xaAirInstOp(alVecRef(insts, i)))
		if (alEqual(op, "h.case") ||
			alTruthy(stringEqAt(op, 0, "h.catch")) ||
			alTruthy(stringEqAt(op, 0, "h.arena"))) {
			return nil
		} else {
			return xaAirOptBwPlainInstsP(insts, alWrap((i + 1)))
		}
	}
}

// True when attribute list `as` holds only `cold`.
func xaAirOptBwColdOnlyP(as any) any {
	if (as == nil) {
		return true
	} else if alEqual(alStr(alHead(as)), "cold") {
		return xaAirOptBwColdOnlyP(alTail(as))
	} else {
		return nil
	}
}

// True when each region block of `bs` has no attribute but `cold`, does not end in a `switch` and holds no catch,
// case or arena instruction.
func xaAirOptBwRegionOkP(bs any, cx any) any {
	if (bs == nil) {
		return true
	} else {
		blk := xaAirOptBwBlk(alHead(bs), cx)
		tm := xaAirBlkTerm(blk)
		return alAnd(
			xaAirOptBwColdOnlyP(xaAirBlkAttrs(blk)),
			func() any {
				return alAnd(
					(!((!(tm == nil)) && alEqual(xaAirOptLicmOpstr(xaAirTermOp(tm)), "switch"))),
					func() any {
						return alAnd(
							xaAirOptBwPlainInstsP(xaAirBlkInsts(blk), 0),
							func() any {
								return xaAirOptBwRegionOkP(alTail(bs), cx)
							},
						)
					},
				)
			},
		)
	}
}

// True when no block of `rset` dominates block `b` (walking its immediate dominators up to the entry).
func xaAirOptBwIdomsClearP(b int64, rset any, idom any, n int64) any {
	p := alGet(idom, b)
	if ((n <= 0) || (p == nil) || (p == b)) {
		return (n > 0)
	} else if alHas(rset, p) {
		return nil
	} else {
		return xaAirOptBwIdomsClearP(p, rset, idom, alWrap((n - 1)))
	}
}

// Blocks reachable from work list `wl` without entering head `h` or a block of `rset`, as `(seen . zset)` (maps to
// t), zset holding the region blocks the walk reached; nil when more than `n` would have to be visited.
func xaAirOptBwAfter(wl any, h int64, cx any, rset any, seen any, zset any, n int64) any {
	if (wl == nil) {
		return alCons(seen, zset)
	} else if (n <= 0) {
		return nil
	} else if ((alHead(wl) == h) || alHas(seen, alHead(wl)) || alHas(zset, alHead(wl))) {
		return xaAirOptBwAfter(alTail(wl), h, cx, rset, seen, zset, n)
	} else if alHas(rset, alHead(wl)) {
		return xaAirOptBwAfter(alTail(wl), h, cx, rset, seen, alPut(zset, alHead(wl), true), n)
	} else {
		return xaAirOptBwAfter(
			xaAppendFast(xaAirOptBwSuccs(alHead(wl), cx), alTail(wl)),
			h,
			cx,
			rset,
			alPut(seen, alHead(wl), true),
			zset,
			alWrap((n - 1)),
		)
	}
}

// Map of every SSA name the blocks `bs` define (parameters and instruction results) to t.
func xaAirOptBwDefs(bs any, cx any, acc any) any {
	if (bs == nil) {
		return acc
	} else {
		blk := xaAirOptBwBlk(alHead(bs), cx)
		return xaAirOptBwDefs(
			alTail(bs),
			cx,
			xaAirOptBwDefInsts(xaAirBlkInsts(blk), 0, xaAirOptBwPutNames(xaAirBlkParams(blk), acc)),
		)
	}
}

// `acc` with the names of the `(name type ...)` entries `ds` mapped to t.
func xaAirOptBwPutNames(ds any, acc any) any {
	if (ds == nil) {
		return acc
	} else {
		return xaAirOptBwPutNames(alTail(ds), alPut(acc, alHead(alHead(ds)), true))
	}
}

// `acc` with the destinations of instructions `insts` from `i` mapped to t.
func xaAirOptBwDefInsts(insts []any, i int64, acc any) any {
	if (i >= alLen(insts)) {
		return acc
	} else {
		return xaAirOptBwDefInsts(
			insts,
			alWrap((i + 1)),
			xaAirOptBwPutNames(xaAirInstDsts(alVecRef(insts, i)), acc),
		)
	}
}

// `acc` (a list) extended with the names of `dm` that operand `o` mentions, through block arguments, switch arms and
// `len-of` fact operands.
func xaAirOptBwOpUses(o any, dm any, acc any) any {
	if (!pairp(o)) {
		return acc
	} else if alEq(alHead(o), alSym("var")) {
		if alHas(dm, nth(1, o)) {
			return alCons(nth(1, o), acc)
		} else {
			return acc
		}
	} else if alEq(alHead(o), alSym("blk-ref")) {
		return xaAirOptBwOpsUses(nth(2, o), dm, acc)
	} else if alEq(alHead(o), alSym("sw-arm")) {
		return xaAirOptBwOpUses(nth(2, o), dm, acc)
	} else if alEq(alHead(o), alSym("imm-fact")) {
		return xaAirOptBwFactUses(alTail(o), dm, acc)
	} else {
		return acc
	}
}

// xa-air-opt-bw-op-uses over the operand list `os`.
func xaAirOptBwOpsUses(os any, dm any, acc any) any {
	if (!pairp(os)) {
		return acc
	} else {
		return xaAirOptBwOpsUses(alTail(os), dm, xaAirOptBwOpUses(alHead(os), dm, acc))
	}
}

// `acc` extended with the names of `dm` that `len-of` facts in `fs` mention.
func xaAirOptBwFactUses(fs any, dm any, acc any) any {
	if (!pairp(fs)) {
		return acc
	} else if (pairp(alHead(fs)) &&
		alEqual(alStr(alHead(alHead(fs))), "len-of") &&
		pairp(alTail(alHead(fs))) &&
		alHas(dm, nth(1, alHead(fs)))) {
		return xaAirOptBwFactUses(alTail(fs), dm, alCons(nth(1, alHead(fs)), acc))
	} else {
		return xaAirOptBwFactUses(alTail(fs), dm, acc)
	}
}

// `acc` extended with the names of `dm` that instructions `insts` from `i` read (operands and `len-of` facts).
func xaAirOptBwInstsUses(insts []any, i int64, dm any, acc any) any {
	if (i >= alLen(insts)) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		return xaAirOptBwInstsUses(
			insts,
			alWrap((i + 1)),
			dm,
			xaAirOptBwFactUses(xaAirInstFacts(ins), dm, xaAirOptBwOpsUses(xaAirInstArgs(ins), dm, acc)),
		)
	}
}

// Names of `dm` that block `blk` reads: instruction operands, `len-of` facts of its parameters and instructions, and
// its terminator's operands.
func xaAirOptBwBlkUses(blk any, dm any) any {
	tm := xaAirBlkTerm(blk)
	return xaAirOptBwInstsUses(
		xaAirBlkInsts(blk),
		0,
		dm,
		xaAirOptBwParamUses(
			xaAirBlkParams(blk),
			dm,
			func() any { if (tm == nil) { return nil }; return xaAirOptBwOpsUses(xaAirTermArgs(tm), dm, nil) }(),
		),
	)
}

// `acc` extended with the names of `dm` that `len-of` facts of parameters `ps` mention.
func xaAirOptBwParamUses(ps any, dm any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		return xaAirOptBwParamUses(alTail(ps), dm, xaAirOptBwFactUses(xaAirVParamFacts(alHead(ps)), dm, acc))
	}
}

// Live-out values of the region: the names of `dm` read by the blocks `bs` (outside `rset`), in first-seen order.
// Nil (failure) when a shared exit of `shared`, or a block merge block `m` does not dominate, reads one, or when a
// live-out is a raw `ptr`. Only blocks reachable from `m` without passing the head, and the shared exits, can read
// a region value (each read is dominated by its definition), so `bs` lists just those.
func xaAirOptBwLiveouts(bs any, cx any, rset any, shared any, m int64, dm any, seen any, acc any) any {
	if (bs == nil) {
		return alCons(true, reverse(acc))
	} else if alHas(rset, alHead(bs)) {
		return xaAirOptBwLiveouts(alTail(bs), cx, rset, shared, m, dm, seen, acc)
	} else {
		us := xaAirOptBwBlkUses(xaAirOptBwBlk(alHead(bs), cx), dm)
		if (us == nil) {
			return xaAirOptBwLiveouts(alTail(bs), cx, rset, shared, m, dm, seen, acc)
		} else if (alTruthy(xaAirOptIntInListP(alHead(bs), shared)) ||
			(!(alTruthy(xaAirVDomP(m, alHead(bs), alVecRef(cx, 5)))))) {
			return alCons(nil, nil)
		} else {
			r := xaAirOptBwAddNew(us, seen, acc, cx)
			if (r == nil) {
				return alCons(nil, nil)
			} else {
				return xaAirOptBwLiveouts(alTail(bs), cx, rset, shared, m, dm, alHead(r), alTail(r))
			}
		}
	}
}

// True when the live-outs `los` hold more than 6 `f64` values, or when they and the `f64` values live across the
// region (defined in head block `h` or a dominator of it and read in `af`, the merge block and what it reaches)
// number more than 10. Every such value stays live through both copies of the region, so where the vector registers
// are that crowded the register allocator spills on the hot path, costing more than the saved compares.
func xaAirOptBwF64CrowdedP(los any, af any, h int64, cx any) any {
	nf := xaAirOptBwNf64(los, cx, 0)
	return ((nf > 6) ||
		(alWrap((nf + alLen(xaAirOptBwF64In(mapKeys(af), xaAirOptBwDoms(h, cx, map[any]any{}), cx, map[any]any{})))) > 10))
}

// Map (to t) of block `b` and its dominators.
func xaAirOptBwDoms(b int64, cx any, acc any) any {
	p := alGet(alVecRef(cx, 5), b)
	if ((p == nil) || (p == b) || alHas(acc, p)) {
		return alPut(acc, b, true)
	} else {
		return xaAirOptBwDoms(p, cx, alPut(acc, b, true))
	}
}

// Map (to t) of the `f64` SSA names the blocks `bs` read that a block of `in` defines, added to `acc`.
func xaAirOptBwF64In(bs any, in any, cx any, acc any) any {
	if (bs == nil) {
		return acc
	} else {
		blk := xaAirOptBwBlk(alHead(bs), cx)
		tm := xaAirBlkTerm(blk)
		return xaAirOptBwF64In(
			alTail(bs),
			in,
			cx,
			xaAirOptBwF64Insts(
				xaAirBlkInsts(blk),
				0,
				in,
				cx,
				func() any { if (tm == nil) { return acc }; return xaAirOptBwF64Ops(xaAirTermArgs(tm), in, cx, acc) }(),
			),
		)
	}
}

// xa-air-opt-bw-f64-in over the operands of instructions `insts` from `i`.
func xaAirOptBwF64Insts(insts []any, i int64, in any, cx any, acc any) any {
	if (i >= alLen(insts)) {
		return acc
	} else {
		return xaAirOptBwF64Insts(
			insts,
			alWrap((i + 1)),
			in,
			cx,
			xaAirOptBwF64Ops(xaAirInstArgs(alVecRef(insts, i)), in, cx, acc),
		)
	}
}

// xa-air-opt-bw-f64-in over the operand list `os`, through block arguments and switch arms.
func xaAirOptBwF64Ops(os any, in any, cx any, acc any) any {
	if (!pairp(os)) {
		return acc
	} else {
		return xaAirOptBwF64Ops(alTail(os), in, cx, xaAirOptBwF64Op(alHead(os), in, cx, acc))
	}
}

// xa-air-opt-bw-f64-in of operand `o`.
func xaAirOptBwF64Op(o any, in any, cx any, acc any) any {
	if (!pairp(o)) {
		return acc
	} else if alEq(alHead(o), alSym("var")) {
		d := xaAirOptLoopDblk(nth(1, o), cx)
		if ((!(alHas(acc, nth(1, o)))) &&
			numberp(d) &&
			alHas(in, d) &&
			alEqual(alStr(xaAirOptLicmTypeOf(nth(1, o), alVecRef(cx, 2))), "f64")) {
			return alPut(acc, nth(1, o), true)
		} else {
			return acc
		}
	} else if alEq(alHead(o), alSym("blk-ref")) {
		return xaAirOptBwF64Ops(nth(2, o), in, cx, acc)
	} else if alEq(alHead(o), alSym("sw-arm")) {
		return xaAirOptBwF64Ops(alTail(alTail(o)), in, cx, acc)
	} else {
		return acc
	}
}

// Number of `f64` names in `los`.
func xaAirOptBwNf64(los any, cx any, acc int64) any {
	if (los == nil) {
		return acc
	} else if alEqual(alStr(xaAirOptLicmTypeOf(alHead(los), alVecRef(cx, 2))), "f64") {
		return xaAirOptBwNf64(alTail(los), cx, alWrap((acc + 1)))
	} else {
		return xaAirOptBwNf64(alTail(los), cx, acc)
	}
}

// `(seen . acc)` with the unseen names of `us` added to both, or nil when one is a raw `ptr`.
func xaAirOptBwAddNew(us any, seen any, acc any, cx any) any {
	if (us == nil) {
		return alCons(seen, acc)
	} else if alHas(seen, alHead(us)) {
		return xaAirOptBwAddNew(alTail(us), seen, acc, cx)
	} else if alEqual(alStr(xaAirOptLicmTypeOf(alHead(us), alVecRef(cx, 2))), "ptr") {
		return nil
	} else {
		return xaAirOptBwAddNew(alTail(us), alPut(seen, alHead(us), true), alCons(alHead(us), acc), cx)
	}
}

// Last site of `ss` whose group key is one of the guarded groups `gs`, or `best`.
func xaAirOptBwLast(ss any, gs any, best any) any {
	if (ss == nil) {
		return best
	} else if alTruthy(xaAirOptBwGkeyInP(xaAirOptBwKey(alHead(ss)), gs)) {
		return xaAirOptBwLast(alTail(ss), gs, alHead(ss))
	} else {
		return xaAirOptBwLast(alTail(ss), gs, best)
	}
}

// True when `k` keys one of the groups `gs`.
func xaAirOptBwGkeyInP(k any, gs any) any {
	if (gs == nil) {
		return nil
	} else if alEqual(alHead(alHead(gs)), k) {
		return true
	} else {
		return xaAirOptBwGkeyInP(k, alTail(gs))
	}
}

// Map of the member blocks of groups `gs` other than head `h` to t.
func xaAirOptBwMemSet(ss any, h int64, acc any) any {
	if (ss == nil) {
		return acc
	} else if (alHead(alHead(ss)) == h) {
		return xaAirOptBwMemSet(alTail(ss), h, acc)
	} else {
		return xaAirOptBwMemSet(alTail(ss), h, alPut(acc, alHead(alHead(ss)), true))
	}
}

// Versioning plan of head check block `h`: #(h head-site conds merge rset shared live-outs members recheck), or nil
// when no group selection saves a compare or no merge block among the first 4 spine blocks past the last member
// closes a valid region. `recheck` is nil, or `(region-block-names . region-defs)` for xa-air-opt-bw-zcheck-blks.
func xaAirOptBwPlan(h int64, cx any) any {
	bs := xaAirOptBwSpine(h, h, cx, 192, 1600, nil)
	ss := xaAirOptBwSites(bs, cx, nil)
	hs := alHead(ss)
	gs := func() any { if ((hs == nil) || (!(alHead(hs) == h)) || (alTail(ss) == nil)) { return nil }; return xaAirOptBwGroups(ss, h, cx, map[any]any{}, nil) }()
	h0 := func() any { if (gs == nil) { return nil }; return xaAirOptBwHeadGroup(gs, xaAirOptBwKey(hs)) }()
	inc := func() any { if (h0 == nil) { return nil }; return xaAirOptBwPick(xaAirOptBwOtherGroups(gs, alHead(h0), nil), []any{h0}, hs, cx) }()
	last := func() any { if ((inc == nil) || (xaAirOptBwGain(inc, hs, cx) < 1)) { return nil }; return xaAirOptBwLast(ss, inc, nil) }()
	after := func() any { if ((last == nil) || (alHead(last) == h)) { return nil }; return alTail(xaAirOptBwFrom(bs, alHead(last))) }()
	if ((last == nil) || (alHead(last) == h)) {
		return nil
	} else {
		return xaAirOptBwTryMs(
			func() any { if (after == nil) { return []any{xaAirOptBwRid(nth(2, last), cx)} }; return after }(),
			4,
			h,
			hs,
			inc,
			xaAirOptBwMembers(inc, nil),
			alWrap((24 + alWrap((24 * xaAirOptBwGain(inc, hs, cx))))),
			cx,
			nil,
		)
	}
}

// Suffix of list `bs` starting at element `b`.
func xaAirOptBwFrom(bs any, b int64) any {
	if (bs == nil) {
		return nil
	} else if (alHead(bs) == b) {
		return bs
	} else {
		return xaAirOptBwFrom(alTail(bs), b)
	}
}

// First valid region plan over the merge candidates `ms` (at most `n` of them) whose region holds at most `ilim`
// instructions (a budget the plan's gain scales, bounding the code each saved compare duplicates), preferring one
// that needs no recheck (xa-air-opt-bw-zcheck-blks) to `alt`, the first one that does.
func xaAirOptBwTryMs(ms any, n int64, h int64, hs any, inc any, mems any, ilim int64, cx any, alt any) any {
	if ((ms == nil) || (n <= 0) || (!numberp(alHead(ms)))) {
		return alt
	} else {
		pl := xaAirOptBwPlanRegion(h, hs, inc, alHead(ms), mems, ilim, cx)
		if (pl == nil) {
			return xaAirOptBwTryMs(alTail(ms), alWrap((n - 1)), h, hs, inc, mems, ilim, cx, alt)
		} else if (alVecRef(pl, 8) == nil) {
			return pl
		} else {
			return xaAirOptBwTryMs(
				alTail(ms),
				alWrap((n - 1)),
				h,
				hs,
				inc,
				mems,
				ilim,
				cx,
				func() any { if (alt == nil) { return pl }; return alt }(),
			)
		}
	}
}

// The group of `gs` keyed `k`, or nil.
func xaAirOptBwHeadGroup(gs any, k any) any {
	if (gs == nil) {
		return nil
	} else if alEqual(alHead(alHead(gs)), k) {
		return alHead(gs)
	} else {
		return xaAirOptBwHeadGroup(alTail(gs), k)
	}
}

// Groups of `gs` other than the one keyed `k`, in order.
func xaAirOptBwOtherGroups(gs any, k any, acc any) any {
	if (gs == nil) {
		return reverse(acc)
	} else if alEqual(alHead(alHead(gs)), k) {
		return xaAirOptBwOtherGroups(alTail(gs), k, acc)
	} else {
		return xaAirOptBwOtherGroups(alTail(gs), k, alCons(alHead(gs), acc))
	}
}

// Region half of xa-air-opt-bw-plan for head `h`, head site `hs`, groups `inc` with members `mems` and merge block
// `m`: the region is everything reached from the head's true arm before `m`, at most `ilim` instructions. Only
// region blocks may precede `m`, and no region block may dominate `h`, so values the original copy reads from earlier
// region blocks are never taken from around a loop. The original copy may have other entries (a shared slow path
// from above the head); when one is reachable from `m` without passing `h`, the plan asks the rounds to recheck the
// versioned function (xa-air-opt-bw-zcheck-blks) before keeping it. At most 16 live-outs, and few `f64` ones where the
// vector registers are crowded (xa-air-opt-bw-f64-crowded-p).
func xaAirOptBwPlanRegion(h int64, hs any, inc any, m int64, mems any, ilim int64, cx any) any {
	w := xaAirOptBwWalk([]any{xaAirOptBwRid(nth(2, hs), cx)}, h, m, cx, map[any]any{}, map[any]any{}, 0)
	dm := func() any { if (w == nil) { return nil }; return xaAirOptBwDefs(mapKeys(alHead(w)), cx, map[any]any{}) }()
	ab := func() any { if (w == nil) { return nil }; return xaAirOptBwAbsorb(mapKeys(alTail(w)), cx, alHead(w), dm, nil) }()
	rset := func() any { if (ab == nil) { return nil }; return alHead(ab) }()
	rl := func() any { if (ab == nil) { return nil }; return mapKeys(rset) }()
	ok := alAnd(
		(!(ab == nil)),
		func() any {
			return alAnd(
				xaAirOptBwPredsInP(alGet(alVecRef(cx, 3), m), rset),
				func() any {
					return alAnd(
						(xaAirOptBwNinsts(rl, cx, 0) <= ilim),
						func() any {
							return alAnd(
								xaAirOptBwMemsInP(mems, rset, h),
								func() any {
									return alAnd(
										xaAirOptBwRegionOkP(rl, cx),
										func() any {
											return xaAirOptBwIdomsClearP(h, rset, alVecRef(cx, 5), alLen(alVecRef(cx, 0)))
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
	af := func() any {
		if alTruthy(ok) {
			return xaAirOptBwAfter(
				xaAirOptBwSuccs(m, cx),
				h,
				cx,
				rset,
				alPut(map[any]any{}, m, true),
				map[any]any{},
				alLen(alVecRef(cx, 0)),
			)
		} else {
			return nil
		}
	}()
	dr := func() any { if (af == nil) { return nil }; return xaAirOptBwDefs(rl, cx, map[any]any{}) }()
	lo := func() any {
		if (af == nil) {
			return nil
		} else {
			return xaAirOptBwLiveouts(
				xaAppendFast(alTail(ab), mapKeys(alHead(af))),
				cx,
				rset,
				alTail(ab),
				m,
				dr,
				map[any]any{},
				nil,
			)
		}
	}()
	if ((lo == nil) ||
		(!alTruthy(alHead(lo))) ||
		(xaListLen(alTail(lo)) > 16) ||
		alTruthy(xaAirOptBwF64CrowdedP(alTail(lo), alHead(af), h, cx))) {
		return nil
	} else {
		return []any{
			h,
			hs,
			xaAirOptBwConds(inc, hs, cx),
			m,
			rset,
			alTail(ab),
			alTail(lo),
			xaAirOptBwMemSet(mems, h, map[any]any{}),
			func() any { if (alLen(alTail(af)) == 0) { return nil }; return alCons(xaAirOptBwBlkNamesOf(rl, cx, nil), dr) }(),
		}
	}
}

// Names of the block ids `bs`.
func xaAirOptBwBlkNamesOf(bs any, cx any, acc any) any {
	if (bs == nil) {
		return acc
	} else {
		return xaAirOptBwBlkNamesOf(alTail(bs), cx, alCons(xaAirBlkName(xaAirOptBwBlk(alHead(bs), cx)), acc))
	}
}

// True when, in the versioned function of context `cx`, every use in the original region blocks named `rns` of a
// value the region defines (map `dm`) is dominated by its definition. Plans whose merge block can reach region
// blocks again (a shared slow path entering the region from above the head, run on a later loop trip) need this:
// since no region block dominates the head, a definition that dominates a use here also ran after the last hot copy
// before it, so no original block reads a value that only the hot copy computed.
func xaAirOptBwZcheckBlks(rns any, dm any, cx any) any {
	if (rns == nil) {
		return true
	} else {
		b := alGet(alVecRef(cx, 1), alHead(rns))
		us := func() any { if numberp(b) { return xaAirOptBwBlkUses(xaAirOptBwBlk(b, cx), dm) }; return nil }()
		return alAnd(
			numberp(b),
			func() any {
				return alAnd(
					xaAirOptBwZusesOk(us, b, cx),
					func() any {
						return xaAirOptBwZcheckBlks(alTail(rns), dm, cx)
					},
				)
			},
		)
	}
}

// True when the definition of each SSA name of `us` dominates block `b`.
func xaAirOptBwZusesOk(us any, b int64, cx any) any {
	if (us == nil) {
		return true
	} else {
		d := xaAirOptLoopDblk(alHead(us), cx)
		return alAnd(
			numberp(d),
			func() any {
				return alAnd(
					xaAirVDomP(d, b, alVecRef(cx, 5)),
					func() any {
						return xaAirOptBwZusesOk(alTail(us), b, cx)
					},
				)
			},
		)
	}
}

// Total instruction count of the blocks `bs`.
func xaAirOptBwNinsts(bs any, cx any, acc int64) any {
	if (bs == nil) {
		return acc
	} else {
		return xaAirOptBwNinsts(
			alTail(bs),
			cx,
			alWrap((acc + alLen(xaAirBlkInsts(xaAirOptBwBlk(alHead(bs), cx))))),
		)
	}
}

// True when every member site of `ss` other than the head `h` lies in `rset`.
func xaAirOptBwMemsInP(ss any, rset any, h int64) any {
	if (ss == nil) {
		return true
	} else if ((alHead(alHead(ss)) == h) || alHas(rset, alHead(alHead(ss)))) {
		return xaAirOptBwMemsInP(alTail(ss), rset, h)
	} else {
		return nil
	}
}

// Next head check after the blocks of RPO list `rpo`: the first non-cold site block not listed in `failed` (block
// names) whose plan exists. Returns `(plan . failed)`, the failed set extended with every head tried in vain.
func xaAirOptBwFind(rpo any, cx any, failed any, budget int64) any {
	if ((rpo == nil) || (budget <= 0)) {
		return alCons(nil, failed)
	} else {
		b := alHead(rpo)
		nm := xaAirBlkName(xaAirOptBwBlk(b, cx))
		try := ((!(alHas(failed, nm))) &&
			(!(alTruthy(xaAirOptBwColdP(b, cx)))) &&
			(!(xaAirOptBwSite(b, cx) == nil)))
		pl := func() any { if alTruthy(try) { return xaAirOptBwPlan(b, cx) }; return nil }()
		if (!(pl == nil)) {
			return alCons(pl, failed)
		} else if alTruthy(try) {
			return xaAirOptBwFind(alTail(rpo), cx, alPut(failed, nm, true), alWrap((budget - 1)))
		} else {
			return xaAirOptBwFind(alTail(rpo), cx, failed, budget)
		}
	}
}

// True when no string in `ks` starts with `pfx`.
func xaAirOptBwPfxFreeP(ks any, pfx any) any {
	if (ks == nil) {
		return true
	} else if alTruthy(stringEqAt(alHead(ks), 0, pfx)) {
		return nil
	} else {
		return xaAirOptBwPfxFreeP(alTail(ks), pfx)
	}
}

// Prefix `bw<k>#` that starts no block name and no SSA name of the function, from `k` up. When `fresh` (the function
// held no name starting `bw` before round 0, so only the rounds' own `bw<j>#` names, j < k, can start so), `bw<k>#`
// itself without a scan.
func xaAirOptBwPickPfx(k int64, cx any, fresh any) any {
	pfx := alCat("bw", alStr(k), "#")
	if (alTruthy(fresh) ||
		(alTruthy(xaAirOptBwPfxFreeP(mapKeys(alVecRef(cx, 1)), pfx)) &&
			alTruthy(xaAirOptBwPfxFreeP(mapKeys(alVecRef(cx, 2)), pfx)))) {
		return pfx
	} else {
		return xaAirOptBwPickPfx(alWrap((k + 1)), cx, nil)
	}
}

// Operand `o` with SSA names renamed through `vren` (name -> operand) and block names through `bren` (name -> name),
// through block arguments, switch arms and `len-of` fact operands.
func xaAirOptBwRenOp(o any, vren any, bren any) any {
	if (!pairp(o)) {
		return o
	} else if alEq(alHead(o), alSym("var")) {
		h := alGet(vren, nth(1, o))
		if (h == nil) {
			return o
		} else {
			return h
		}
	} else if alEq(alHead(o), alSym("blk-ref")) {
		nb := alGet(bren, nth(1, o))
		return []any{
			alSym("blk-ref"),
			func() any { if (nb == nil) { return nth(1, o) }; return nb }(),
			xaAirOptBwRenOps(nth(2, o), vren, bren, nil),
		}
	} else if alEq(alHead(o), alSym("sw-arm")) {
		return alCons(alSym("sw-arm"), alCons(nth(1, o), xaAirOptBwRenOps(alTail(alTail(o)), vren, bren, nil)))
	} else if alEq(alHead(o), alSym("imm-fact")) {
		return alCons(alSym("imm-fact"), xaAirOptBwRenFacts(alTail(o), vren, nil))
	} else {
		return o
	}
}

// xa-air-opt-bw-ren-op over the operand list `os`.
func xaAirOptBwRenOps(os any, vren any, bren any, acc any) any {
	if (!pairp(os)) {
		return reverse(acc)
	} else {
		return xaAirOptBwRenOps(alTail(os), vren, bren, alCons(xaAirOptBwRenOp(alHead(os), vren, bren), acc))
	}
}

// Facts `fs` with the value named by each `len-of` fact renamed through `vren`.
func xaAirOptBwRenFacts(fs any, vren any, acc any) any {
	if (!pairp(fs)) {
		return reverse(acc)
	} else if (pairp(alHead(fs)) &&
		alEqual(alStr(alHead(alHead(fs))), "len-of") &&
		pairp(alTail(alHead(fs))) &&
		alHas(vren, nth(1, alHead(fs)))) {
		return xaAirOptBwRenFacts(
			alTail(fs),
			vren,
			alCons([]any{alHead(alHead(fs)), nth(1, alGet(vren, nth(1, alHead(fs))))}, acc),
		)
	} else {
		return xaAirOptBwRenFacts(alTail(fs), vren, alCons(alHead(fs), acc))
	}
}

// `(name type ...)` entries `ds` renamed through `vren` (their facts too).
func xaAirOptBwRenDefs(ds any, vren any, acc any) any {
	if (ds == nil) {
		return reverse(acc)
	} else {
		d := alHead(ds)
		h := alGet(vren, alHead(d))
		nm := func() any { if (h == nil) { return alHead(d) }; return nth(1, h) }()
		return xaAirOptBwRenDefs(
			alTail(ds),
			vren,
			alCons(func() any { if pairp(alTail(alTail(d))) { return []any{nm, nth(1, d), xaAirOptBwRenFacts(nth(2, d), vren, nil)} }; return []any{nm, nth(1, d)} }(), acc),
		)
	}
}

// Instructions `insts` from `i` with destinations, operands and `len-of` facts renamed through `vren`/`bren`.
func xaAirOptBwRenInsts(insts []any, i int64, vren any, bren any, acc any) any {
	if (i >= alLen(insts)) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(insts, i)
		return xaAirOptBwRenInsts(
			insts,
			alWrap((i + 1)),
			vren,
			bren,
			alCons(xaAirMkInst(
				xaAirOptBwRenDefs(xaAirInstDsts(ins), vren, nil),
				xaAirInstOp(ins),
				xaAirOptBwRenOps(xaAirInstArgs(ins), vren, bren, nil),
				xaAirOptBwRenFacts(xaAirInstFacts(ins), vren, nil),
				xaAirInstSrc(ins),
				xaAirInstAttrs(ins),
			), acc),
		)
	}
}

// Terminator operands `as` renamed through `vren`/`bren`, each edge to merge block `mname` given the extra arguments
// `extra` after its own.
func xaAirOptBwRenTargs(as any, vren any, bren any, mname any, extra any, acc any) any {
	if (!pairp(as)) {
		return reverse(acc)
	} else if (alTruthy(xaAirOptLoopRefP(alHead(as))) && alEqual(nth(1, alHead(as)), mname)) {
		return xaAirOptBwRenTargs(
			alTail(as),
			vren,
			bren,
			mname,
			extra,
			alCons([]any{
				alSym("blk-ref"),
				mname,
				xaAppendFast(xaAirOptBwRenOps(nth(2, alHead(as)), vren, bren, nil), extra),
			}, acc),
		)
	} else {
		return xaAirOptBwRenTargs(
			alTail(as),
			vren,
			bren,
			mname,
			extra,
			alCons(xaAirOptBwRenOp(alHead(as), vren, bren), acc),
		)
	}
}

// Terminator `tm` renamed through xa-air-opt-bw-ren-targs.
func xaAirOptBwRenTerm(tm any, vren any, bren any, mname any, extra any) any {
	if (tm == nil) {
		return nil
	} else {
		return xaAirMkTerm(
			xaAirTermOp(tm),
			xaAirOptBwRenTargs(xaAirTermArgs(tm), vren, bren, mname, extra, nil),
			xaAirTermSrc(tm),
			xaAirTermAttrs(tm),
		)
	}
}

// `(insts . operand)` of the word `root + k` (the root itself when k is 0) emitted as `gname` (a `(bits x)` root as
// `gname`b first), insts reversed onto `acc`.
func xaAirOptBwGAdd(root any, k any, gname any, acc any) any {
	acc1 := func() any {
		if pairp(root) {
			return alCons(xaAirMkInst(
				[]any{[]any{alCat(gname, "b"), "i64"}},
				"l.val.bits",
				[]any{[]any{alSym("var"), nth(1, root)}},
				nil,
				nil,
				nil,
			), acc)
		} else {
			return acc
		}
	}()
	r := func() any { if pairp(root) { return []any{alSym("var"), alCat(gname, "b")} }; return []any{alSym("var"), root} }()
	if alEqual(k, 0) {
		return alCons(acc1, r)
	} else {
		return alCons(alCons(xaAirMkInst(
			[]any{[]any{gname, "i64"}},
			"l.add",
			[]any{r, []any{alSym("imm-i"), k}},
			nil,
			nil,
			nil,
		), acc1), []any{alSym("var"), gname})
	}
}

// `(insts . operand)` of site `s`'s bound at head `h`: its own bound when available there, else the count word of its
// vector (shifted left by 3 for a 't bound) emitted as `gname` and `gname`s.
func xaAirOptBwGBound(s any, h int64, cx any, gname any, acc any) any {
	if alTruthy(xaAirOptBwAvailP(nth(9, s), h, cx)) {
		return alCons(acc, []any{alSym("var"), nth(9, s)})
	} else {
		ld := xaAirMkInst(
			[]any{[]any{gname, "i64"}},
			"l.load",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), nth(4, s)}, []any{alSym("imm-i"), 3}},
			nil,
			nil,
			nil,
		)
		if alEq(nth(5, s), true) {
			return alCons(alCons(xaAirMkInst(
				[]any{[]any{alCat(gname, "s"), "i64"}},
				"l.shl",
				[]any{[]any{alSym("var"), gname}, []any{alSym("imm-i"), 3}},
				nil,
				nil,
				nil,
			), alCons(ld, acc)), []any{alSym("var"), alCat(gname, "s")})
		} else {
			return alCons(alCons(ld, acc), []any{alSym("var"), gname})
		}
	}
}

// Instructions of guard condition `cd` at head `h` with fresh names `gp`<...>, ending in the `b1` named `gp`c:
// `(hi s)` is `A(kmax) <u L` of site s, `(sign s)` is `root + kmin >= 0`.
func xaAirOptBwGInsts(cd any, h int64, cx any, gp any) any {
	s := nth(1, cd)
	form := nth(6, s)
	cn := alCat(gp, "c")
	ix := func() any {
		if alEq(form, alSym("c")) {
			return alCons(nil, []any{alSym("imm-i"), nth(8, s)})
		} else if alEq(alHead(cd), alSym("sign")) {
			return xaAirOptBwGAdd(nth(7, s), nth(8, s), alCat(gp, "a"), nil)
		} else if alEq(form, alSym("s")) {
			a := xaAirOptBwGAdd(nth(7, s), nth(8, s), alCat(gp, "a"), nil)
			return alCons(alCons(xaAirMkInst(
				[]any{[]any{alCat(gp, "x"), "i64"}},
				"l.sar",
				[]any{alTail(a), []any{alSym("imm-i"), 3}},
				nil,
				nil,
				nil,
			), alHead(a)), []any{alSym("var"), alCat(gp, "x")})
		} else {
			return xaAirOptBwGAdd(nth(7, s), nth(8, s), alCat(gp, "a"), nil)
		}
	}()
	if alEq(alHead(cd), alSym("sign")) {
		return reverse(
			alCons(xaAirMkInst(
				[]any{[]any{cn, "b1"}},
				"l.ge",
				[]any{alTail(ix), []any{alSym("imm-i"), 0}},
				nil,
				nil,
				nil,
			), alHead(ix)),
		)
	} else {
		bd := xaAirOptBwGBound(s, h, cx, alCat(gp, "n"), alHead(ix))
		return reverse(alCons(xaAirMkInst([]any{[]any{cn, "b1"}}, "l.ult", []any{alTail(ix), alTail(bd)}, nil, nil, nil), alHead(bd)))
	}
}

// Guard blocks `gpfx`<i> for conditions `cds` (numbered from `i`): each tests one condition and falls back to the
// head's original true arm `tref`; the last enters the hot copy through `hot`. Returns the blocks in order.
func xaAirOptBwGBlocks(cds any, i int64, h int64, cx any, gpfx any, tref any, hot any, acc any) any {
	if (cds == nil) {
		return reverse(acc)
	} else {
		gp := alCat(gpfx, alStr(i))
		next := func() any { if (alTail(cds) == nil) { return hot }; return []any{alSym("blk-ref"), alCat(gpfx, alStr(alWrap((i + 1)))), nil} }()
		blk := xaAirMkBlk(
			-1,
			gp,
			nil,
			xaAirListToVec(xaAirOptBwGInsts(alHead(cds), h, cx, gp)),
			xaAirMkTerm("br", []any{[]any{alSym("var"), alCat(gp, "c")}, next, tref}, nil, nil),
			nil,
		)
		return xaAirOptBwGBlocks(alTail(cds), alWrap((i + 1)), h, cx, gpfx, tref, hot, alCons(blk, acc))
	}
}

// Hot copy of region block `blk`: names renamed through `vren`/`bren`, a member's check (`mem-p`) folded to a jump to
// its true arm, edges to merge block `mname` extended with `extra` (the copies of the live-out values).
func xaAirOptBwCloneBlk(blk any, memP any, vren any, bren any, mname any, extra any) any {
	tm := xaAirBlkTerm(blk)
	ntm := func() any {
		if alTruthy(memP) {
			return xaAirMkTerm(
				"jump",
				xaAirOptBwRenTargs([]any{nth(1, xaAirTermArgs(tm))}, vren, bren, mname, extra, nil),
				xaAirTermSrc(tm),
				nil,
			)
		} else {
			return xaAirOptBwRenTerm(tm, vren, bren, mname, extra)
		}
	}()
	return xaAirMkBlk(
		-1,
		alGet(bren, xaAirBlkName(blk)),
		xaAirOptBwRenDefs(xaAirBlkParams(blk), vren, nil),
		xaAirOptBwRenInsts(xaAirBlkInsts(blk), 0, vren, bren, nil),
		ntm,
		xaAirBlkAttrs(blk),
	)
}

// Original region block `blk`, now the cold fallback: edges to merge block `mname` pass the live-out values `extra`.
func xaAirOptBwColdBlk(blk any, mname any, extra any) any {
	as := xaAirBlkAttrs(blk)
	return xaAirMkBlk(
		-1,
		xaAirBlkName(blk),
		xaAirBlkParams(blk),
		xaAirBlkInsts(blk),
		xaAirOptBwRenTerm(xaAirBlkTerm(blk), map[any]any{}, map[any]any{}, mname, extra),
		func() any { if alTruthy(xaAirOptLicmTagP(as, "cold")) { return as }; return alCons("cold", as) }(),
	)
}

// Block `blk` outside the region with live-out reads renamed through `mren` (unchanged when `mren` is empty).
func xaAirOptBwOutBlk(blk any, mren any) any {
	if (alLen(mren) == 0) {
		return blk
	} else {
		return xaAirMkBlk(
			-1,
			xaAirBlkName(blk),
			xaAirOptBwRenDefs(xaAirBlkParams(blk), mren, nil),
			xaAirOptBwRenInsts(xaAirBlkInsts(blk), 0, mren, map[any]any{}, nil),
			xaAirOptBwRenTerm(xaAirBlkTerm(blk), mren, map[any]any{}, "", nil),
			xaAirBlkAttrs(blk),
		)
	}
}

// Rename maps `(vren . bren)` sending each name defined in, and each block of, the region blocks `bs` to its `cp`
// prefixed copy.
func xaAirOptBwRenMaps(bs any, cx any, cp any, vren any, bren any) any {
	if (bs == nil) {
		return alCons(vren, bren)
	} else {
		blk := xaAirOptBwBlk(alHead(bs), cx)
		dm := xaAirOptBwDefs([]any{alHead(bs)}, cx, map[any]any{})
		return xaAirOptBwRenMaps(
			alTail(bs),
			cx,
			cp,
			xaAirOptBwPfxVars(mapKeys(dm), cp, vren),
			alPut(bren, xaAirBlkName(blk), alCat(cp, xaAirBlkName(blk))),
		)
	}
}

// `vren` with each name of `ns` sent to `(var cp<name>)`.
func xaAirOptBwPfxVars(ns any, cp any, vren any) any {
	if (ns == nil) {
		return vren
	} else {
		return xaAirOptBwPfxVars(
			alTail(ns),
			cp,
			alPut(vren, alHead(ns), []any{alSym("var"), alCat(cp, alHead(ns))}),
		)
	}
}

// Facts `fs` of a live-out minus the allocation-site facts (`young`, `unique`, `noescape`) a merged parameter cannot
// keep and the `len-of` facts naming a value of `dm` (the region's definitions) that `mren` does not rename.
func xaAirOptBwMergeFacts(fs any, mren any, dm any, acc any) any {
	if (!pairp(fs)) {
		return reverse(acc)
	} else if alTruthy(func() any {
		k := alStr(func() any { if pairp(alHead(fs)) { return alHead(alHead(fs)) }; return alHead(fs) }())
		return (alEqual(k, "young") ||
			alEqual(k, "unique") ||
			alEqual(k, "noescape") ||
			(alEqual(k, "len-of") &&
				pairp(alHead(fs)) &&
				pairp(alTail(alHead(fs))) &&
				alHas(dm, nth(1, alHead(fs))) &&
				(!(alHas(mren, nth(1, alHead(fs)))))))
	}()) {
		return xaAirOptBwMergeFacts(alTail(fs), mren, dm, acc)
	} else {
		return xaAirOptBwMergeFacts(alTail(fs), mren, dm, alCons(alHead(fs), acc))
	}
}

// Merge parameters `(mp<v> type facts)` for the live-out values `los`. A `len-of` fact naming a value the region
// defines (`dm`) that is no live-out is dropped: that value does not dominate the merge block, and a live-out it names
// is renamed to its own merge parameter.
func xaAirOptBwMergeParams(los any, mp any, cx any, mren any, dm any, acc any) any {
	if (los == nil) {
		return reverse(acc)
	} else {
		vn := alHead(los)
		return xaAirOptBwMergeParams(
			alTail(los),
			mp,
			cx,
			mren,
			dm,
			alCons([]any{
				alCat(mp, vn),
				xaAirOptLicmTypeOf(vn, alVecRef(cx, 2)),
				xaAirOptBwRenFacts(
					xaAirOptBwMergeFacts(xaAirOptLicmFactsOf(vn, alVecRef(cx, 2)), mren, dm, nil),
					mren,
					nil,
				),
			}, acc),
		)
	}
}

// Operands `(var x)` for each name of `ns` renamed through `ren` (identity when absent).
func xaAirOptBwVarOps(ns any, ren any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		return xaAirOptBwVarOps(
			alTail(ns),
			ren,
			alCons(func() any {
				h := alGet(ren, alHead(ns))
				if (h == nil) {
					return []any{alSym("var"), alHead(ns)}
				} else {
					return h
				}
			}(), acc),
		)
	}
}

// Region blocks the hot copy reaches from work list `wl` (a map `acc` of block ids): every successor in `rset`, but only
// the true arm of a member check (`mems`), whose other arm the copy folds away.
func xaAirOptBwHotSet(wl any, rset any, mems any, cx any, acc any) any {
	if (wl == nil) {
		return acc
	} else if (alHas(acc, alHead(wl)) || (!(alHas(rset, alHead(wl))))) {
		return xaAirOptBwHotSet(alTail(wl), rset, mems, cx, acc)
	} else if alHas(mems, alHead(wl)) {
		tm := xaAirBlkTerm(xaAirOptBwBlk(alHead(wl), cx))
		return xaAirOptBwHotSet(
			alCons(xaAirOptBwRid(nth(1, xaAirTermArgs(tm)), cx), alTail(wl)),
			rset,
			mems,
			cx,
			alPut(acc, alHead(wl), true),
		)
	} else {
		return xaAirOptBwHotSet(
			xaAppendFast(xaAirOptBwSuccs(alHead(wl), cx), alTail(wl)),
			rset,
			mems,
			cx,
			alPut(acc, alHead(wl), true),
		)
	}
}

// Hot copies of the region blocks of `blocks` from block `b` on, in order, members (`mems`) folded.
func xaAirOptBwClones(blocks []any, b int64, rset any, mems any, vren any, bren any, mname any, extra any, acc any) any {
	if (b >= alLen(blocks)) {
		return reverse(acc)
	} else {
		return xaAirOptBwClones(
			blocks,
			alWrap((b + 1)),
			rset,
			mems,
			vren,
			bren,
			mname,
			extra,
			func() any { if alHas(rset, b) { return alCons(xaAirOptBwCloneBlk(alVecRef(blocks, b), alHas(mems, b), vren, bren, mname, extra), acc) }; return acc }(),
		)
	}
}

// `acc` with the elements of `xs` consed on in order, so that the final reverse keeps their order.
func xaAirOptBwRevOnto(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaAirOptBwRevOnto(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Blocks of the versioned function from block `b` on: head `h` with terminator `hterm` followed by the guard blocks
// and the hot copy (`after`), merge block `m` with the new parameters `mps`, every other block with its live-out reads
// renamed through `mren`, and last the region blocks as cold fallbacks (`colds`, reversed), out of the hot code's way.
func xaAirOptBwAssemble(blocks []any, b int64, h int64, hterm any, after any, rset any, m int64, mps any, mname any, extra any, mren any, acc any, colds any) any {
	if (b >= alLen(blocks)) {
		return xaAirOptBwRevOnto(acc, reverse(colds))
	} else {
		blk := alVecRef(blocks, b)
		if alHas(rset, b) {
			return xaAirOptBwAssemble(
				blocks,
				alWrap((b + 1)),
				h,
				hterm,
				after,
				rset,
				m,
				mps,
				mname,
				extra,
				mren,
				acc,
				alCons(xaAirOptBwColdBlk(blk, mname, extra), colds),
			)
		} else {
			return xaAirOptBwAssemble(
				blocks,
				alWrap((b + 1)),
				h,
				hterm,
				after,
				rset,
				m,
				mps,
				mname,
				extra,
				mren,
				func() any {
					if (b == h) {
						return xaAirOptBwRevOnto(
							after,
							alCons(xaAirMkBlk(
								-1,
								xaAirBlkName(blk),
								xaAirBlkParams(blk),
								xaAirBlkInsts(blk),
								hterm,
								xaAirBlkAttrs(blk),
							), acc),
						)
					} else if (b == m) {
						ob := xaAirOptBwOutBlk(blk, mren)
						return alCons(xaAirMkBlk(
							-1,
							xaAirBlkName(ob),
							xaAppendFast(xaAirBlkParams(ob), mps),
							xaAirBlkInsts(ob),
							xaAirBlkTerm(ob),
							xaAirBlkAttrs(ob),
						), acc)
					} else {
						return alCons(xaAirOptBwOutBlk(blk, mren), acc)
					}
				}(),
				colds,
			)
		}
	}
}

// Names of the blocks `bs`.
func xaAirOptBwBlkNames(bs any, acc any) any {
	if (bs == nil) {
		return acc
	} else {
		return xaAirOptBwBlkNames(alTail(bs), alCons(xaAirBlkName(alHead(bs)), acc))
	}
}

// Applies plan `pl` (xa-air-opt-bw-plan) of round `k` to `fn` with context `cx` (`fresh` as in
// xa-air-opt-bw-pick-pfx). Returns `(new-fn . names)`, names being the head and guard blocks, which later rounds must
// not take as heads again.
func xaAirOptBwApply(fn any, cx any, pl any, k int64, fresh any) any {
	h := alVecRef(pl, 0)
	hs := alVecRef(pl, 1)
	m := alVecRef(pl, 3)
	rset := alVecRef(pl, 4)
	los := alVecRef(pl, 6)
	blocks := alVecRef(cx, 0)
	pfx := xaAirOptBwPickPfx(k, cx, fresh)
	rm := xaAirOptBwRenMaps(mapKeys(rset), cx, alCat(pfx, "c"), map[any]any{}, map[any]any{})
	mren := xaAirOptBwPfxVars(los, alCat(pfx, "m"), map[any]any{})
	mname := xaAirBlkName(alVecRef(blocks, m))
	hotRef := alHead(xaAirOptBwRenTargs([]any{nth(2, hs)}, alHead(rm), alTail(rm), "", nil, nil))
	gbs := xaAirOptBwGBlocks(alVecRef(pl, 2), 1, h, cx, alCat(pfx, "g"), nth(2, hs), hotRef, nil)
	htm := xaAirBlkTerm(alVecRef(blocks, h))
	hterm := xaAirMkTerm(
		"br",
		[]any{
			[]any{alSym("var"), nth(1, hs)},
			func() any { if (gbs == nil) { return hotRef }; return []any{alSym("blk-ref"), alCat(pfx, "g1"), nil} }(),
			nth(3, hs),
		},
		xaAirTermSrc(htm),
		xaAirTermAttrs(htm),
	)
	hot := xaAirOptBwClones(
		blocks,
		0,
		xaAirOptBwHotSet([]any{xaAirOptBwRid(nth(2, hs), cx)}, rset, alVecRef(pl, 7), cx, map[any]any{}),
		alVecRef(pl, 7),
		alHead(rm),
		alTail(rm),
		mname,
		xaAirOptBwVarOps(los, alHead(rm), nil),
		nil,
	)
	all := xaAirOptBwAssemble(
		blocks,
		0,
		h,
		hterm,
		xaAppendFast(gbs, hot),
		rset,
		m,
		xaAirOptBwMergeParams(los, alCat(pfx, "m"), cx, mren, alHead(rm), nil),
		mname,
		xaAirOptBwVarOps(los, map[any]any{}, nil),
		mren,
		nil,
		nil,
	)
	return alCons(xaAirOptRebuildFn(fn, xaAirListToVec(all)), alCons(xaAirBlkName(alVecRef(blocks, h)), xaAirOptBwBlkNames(gbs, nil)))
}

// `m` with each string of `xs` mapped to t.
func xaAirOptBwPutStrs(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		return xaAirOptBwPutStrs(alTail(xs), alPut(m, alHead(xs), true))
	}
}

// Rounds of xa-air-opt-bw-fn from round `n` while the block count stays within `cap`: each versions the region of the
// first head in RPO (skipping the blocks named in `failed`) whose plan saves a compare. `fresh` is nil in round 0 and
// computed there (xa-air-opt-bw-pick-pfx); `cx0` is the context of `fn` when a recheck already computed it, else nil.
func xaAirOptBwRounds(fn any, n int64, cap_2 int64, failed any, fresh any, cx0 any) any {
	if ((n >= 24) || (alLen(xaAirFnBlocks(fn)) > cap_2)) {
		return fn
	} else {
		cx := func() any { if (cx0 == nil) { return xaAirOptBwCx(fn) }; return cx0 }()
		fr := xaAirOptBwFind(alVecRef(cx, 4), cx, failed, 256)
		fr0 := func() any {
			if ((alHead(fr) == nil) || (n > 0)) {
				return fresh
			} else {
				return alAnd(
					xaAirOptBwPfxFreeP(mapKeys(alVecRef(cx, 1)), "bw"),
					func() any {
						return xaAirOptBwPfxFreeP(mapKeys(alVecRef(cx, 2)), "bw")
					},
				)
			}
		}()
		if (alHead(fr) == nil) {
			return fn
		} else {
			pl := alHead(fr)
			ar := xaAirOptBwApply(fn, cx, pl, n, fr0)
			zc := alVecRef(pl, 8)
			cx2 := func() any { if (zc == nil) { return nil }; return xaAirOptBwCx(alHead(ar)) }()
			if ((zc == nil) || alTruthy(xaAirOptBwZcheckBlks(alHead(zc), alTail(zc), cx2))) {
				return xaAirOptBwRounds(
					alHead(ar),
					alWrap((n + 1)),
					cap_2,
					xaAirOptBwPutStrs(alTail(ar), alTail(fr)),
					fr0,
					cx2,
				)
			} else {
				return xaAirOptBwRounds(
					fn,
					alWrap((n + 1)),
					cap_2,
					alPut(alTail(fr), xaAirBlkName(xaAirOptBwBlk(alVecRef(pl, 0), cx)), true),
					fr0,
					cx,
				)
			}
		}
	}
}

// Cleanup of a versioned function: xa-air-opt-l-fn-core without its known-bits, dominator-propagation and guard
// positioning passes, which already ran on the code the copies came from. Strength reduction, jump threading,
// block-parameter elimination with jump merging, GVN, diamond fusion, pruning, DCE and allocation coalescing merge
// each hot copy's straight-line blocks and share the guard's index words with it.
func xaAirOptBwTidy(fn any) any {
	blocks0 := xaAirFnBlocks(fn)
	valtbl0 := xaAirFnValtbl(fn)
	blkidx0 := xaAirFnBlkidx(fn)
	sr := xaAirOptLSrWithRpoOpt(blocks0, valtbl0, blkidx0, nil)
	hc := nth(3, sr)
	tr := xaAirOptLJumpThreadCoreOpt(nth(0, sr), hc)
	sc := xaAirOptLSimpCfgCore(
		alHead(tr),
		blocks0,
		blkidx0,
		valtbl0,
		func() any { if (alTruthy(alTail(tr)) || alTruthy(hc)) { return nil }; return nth(2, sr) }(),
		hc,
		hc,
	)
	gv := xaAirOptGvnJt(nth(0, sc), nth(1, sc), nth(3, sc), nil, valtbl0, nil, hc)
	tr1 := func() any { if alTruthy(nth(2, gv)) { return xaAirOptLJumpThreadCoreOpt(alHead(gv), hc) }; return alCons(alHead(gv), nil) }()
	fd := xaAirOptLFuseDiamondsCore(alHead(tr1), nth(1, sc), nil, hc)
	pr := xaAirOptPruneUnreachableWithRpo(
		alHead(fd),
		nth(1, sc),
		func() any { if (alTruthy(alTail(tr1)) || alTruthy(alTail(fd))) { return nil }; return nth(3, gv) }(),
	)
	dr := xaAirOptDceAfterPrune(pr, hc)
	cr := xaAirOptLCoalesceBlks(alHead(dr), 0, alLen(alHead(dr)), nil, nil)
	return xaAirOptRebuildFnBi(fn, alHead(cr), nth(1, pr))
}

// True when instructions `insts` below index `i` define `cn` by an `l.ult`.
func xaAirOptBwUltDefP(insts []any, i int64, cn any) any {
	ds := func() any { if (i < 0) { return nil }; return xaAirInstDsts(alVecRef(insts, i)) }()
	if (i < 0) {
		return nil
	} else if (pairp(ds) && alEqual(alHead(alHead(ds)), cn)) {
		return alEqual(xaAirOptLicmOpstr(xaAirInstOp(alVecRef(insts, i))), "l.ult")
	} else {
		return xaAirOptBwUltDefP(insts, alWrap((i - 1)), cn)
	}
}

// True when at least `k` blocks of `blocks` from `b` on end in a `br` on an `l.ult` of their own, the shape of every
// bounds check: a cheap filter before the pass computes any CFG facts.
func xaAirOptBwHasChecksP(blocks []any, b int64, k int64) any {
	if (k <= 0) {
		return true
	} else if (b >= alLen(blocks)) {
		return nil
	} else {
		blk := alVecRef(blocks, b)
		tm := xaAirBlkTerm(blk)
		as := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		hit := alAnd(
			(!(tm == nil)),
			func() any {
				return alAnd(
					alEqual(xaAirOptLicmOpstr(xaAirTermOp(tm)), "br"),
					func() any {
						return alAnd(
							pairp(as),
							func() any {
								return alAnd(
									xaAirOptLicmVarP(alHead(as)),
									func() any {
										return xaAirOptBwUltDefP(
											xaAirBlkInsts(blk),
											alWrap((alLen(xaAirBlkInsts(blk)) - 1)),
											nth(1, alHead(as)),
										)
									},
								)
							},
						)
					},
				)
			},
		)
		return xaAirOptBwHasChecksP(
			blocks,
			alWrap((b + 1)),
			func() any { if alTruthy(hit) { return alWrap((k - 1)) }; return k }(),
		)
	}
}

// Straight-line bounds-check window coalescing of one `loop-opt` AIR-L function (see the section notes). A function
// with exception handlers, under 3 or over 3000 blocks, or fewer than two bounds-check shaped branches is returned
// unchanged, a versioned one after xa-air-opt-bw-tidy.
func xaAirOptBwFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if ((nb < 3) ||
		(nb > 3000) ||
		(!alTruthy(xaAirOptLoopEnabledP(fn))) ||
		(!(alTruthy(xaAirOptBwHasChecksP(blocks, 0, 2)))) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb))) {
		return fn
	} else {
		r := xaAirOptBwRounds(fn, 0, alWrap((alWrap((nb * 4)) + 256)), map[any]any{}, nil, nil)
		if alEq(r, fn) {
			return fn
		} else {
			return xaAirOptBwTidy(r)
		}
	}
}

// Rebase arm `name` of a tagged f64 read at index word `w` against count `n`, entering `ld` (or the shared trap).
func xaAirOptBwStRb(name any, w any, ld any) any {
	return alCat("    (block ", name, " () (attrs cold)\n", "      (= (", name, "r i64) (l.sar ", w, " (i 3)))\n      (= (", name, "s i64) (l.add ", name, "r n))\n", "      (= (", name, "k b1) (l.ult ", name, "s n))\n      (= (", name, "o i64) (l.shl ", name, "s (i 3)))\n", "      (br ", name, "k (", ld, " ", name, "o) oob))\n")
}

// Read of lane word `w` of `v` in block `blk`: its check `cname`, then the load block `ld` (parameter `p`) holding `x`.
func xaAirOptBwStRd(blk any, w any, cname any, ld any, p any, x any, body any) any {
	return alCat("      (= (", cname, " b1) (l.ult ", w, " l))\n      (br ", cname, " (", ld, " ", w, ") ", blk, "rb))\n", xaAirOptBwStRb(alCat(blk, "rb"), w, ld), "    (block ", ld, " ((", p, " i64))\n      (= (", x, " f64) (l.loadx (type f64) v ", p, " (i 1) (i 11)))\n", body)
}

// Header and entry block of window fixture `name`: f64 vector `v`, fixnum base `b`, its word `w`, the count `n` and
// the tagged bound `l`.
func xaAirOptBwStHd(name any) any {
	return alCat("  (func ", name, " ((v val ((kind f64-vec))) (b val (fix))) -> (f64)\n", "    (attrs (effects read trap noreturn) loop-opt)\n", "    (block entry ((v val ((kind f64-vec))) (b val (fix)))\n", "      (= (w i64) (l.val.bits b))\n      (= (n i64) (l.load (type i64) v (i 3)))\n", "      (= (l i64) (l.shl n (i 3)))\n")
}

// Window fixtures: `bw_xyz` reads lanes b, b+1, b+2 (versioned: two hot checks), `bw_two` lanes b, b+1 (kept: no
// compare to save), `bw_desc` lanes b+2, b+1, b (versioned with a sign test), and `bw_join` lanes b, b+1, b+2 whose
// middle read has a slow arm joining after the window, so the merge point must move past that join.
func xaAirOptBwStSrc() any {
	tl := "    (block oob () (attrs cold)\n      (trap (sym bounds))))\n"
	return alCat(xaAirOptBwStHd("bw_xyz"), xaAirOptBwStRd("entry", "w", "c0", "ld0", "p0", "x0", "      (= (w1 i64) (l.add w (i 8)))\n"), xaAirOptBwStRd("ld0", "w1", "c1", "ld1", "p1", "x1", "      (= (w2 i64) (l.add w (i 16)))\n"), xaAirOptBwStRd(
		"ld1",
		"w2",
		"c2",
		"ld2",
		"p2",
		"x2",
		"      (= (t0 f64) (l.fadd x1 x2))\n      (= (t1 f64) (l.fadd x0 t0))\n      (ret t1))\n",
	), tl, xaAirOptBwStHd("bw_two"), xaAirOptBwStRd("entry", "w", "c0", "ld0", "p0", "x0", "      (= (w1 i64) (l.add w (i 8)))\n"), xaAirOptBwStRd(
		"ld0",
		"w1",
		"c1",
		"ld1",
		"p1",
		"x1",
		"      (= (t1 f64) (l.fadd x0 x1))\n      (ret t1))\n",
	), tl, xaAirOptBwStHd("bw_desc"), "      (= (w2 i64) (l.add w (i 16)))\n", xaAirOptBwStRd("entry", "w2", "c2", "ld2", "p2", "x2", "      (= (w1 i64) (l.add w (i 8)))\n"), xaAirOptBwStRd("ld2", "w1", "c1", "ld1", "p1", "x1", ""), xaAirOptBwStRd(
		"ld1",
		"w",
		"c0",
		"ld0",
		"p0",
		"x0",
		"      (= (t0 f64) (l.fadd x1 x2))\n      (= (t1 f64) (l.fadd x0 t0))\n      (ret t1))\n",
	), tl, xaAirOptBwStHd("bw_join"), xaAirOptBwStRd("entry", "w", "c0", "ld0", "p0", "x0", "      (= (w1 i64) (l.add w (i 8)))\n"), "      (= (c1 b1) (l.ult w1 l))\n      (br c1 (ld1 w1) sl1))\n", "    (block sl1 () (attrs cold)\n      (= (z f64) (l.bitcast (type f64) (i 0)))\n      (jump jn z))\n", "    (block ld1 ((p1 i64))\n      (= (x1 f64) (l.loadx (type f64) v p1 (i 1) (i 11)))\n      (= (w2 i64) (l.add w (i 16)))\n", xaAirOptBwStRd(
		"ld1",
		"w2",
		"c2",
		"ld2",
		"p2",
		"x2",
		"      (= (t0 f64) (l.fadd x1 x2))\n      (jump jn t0))\n",
	), "    (block jn ((y f64))\n      (= (t1 f64) (l.fadd x0 y))\n      (ret t1))\n", tl)
}

// Soundness fixtures, three-lane windows: `bw_rv` over a value with only a `(kind vec)` fact (a raw struct has no
// length at +3), `bw_ft` whose first word is the `l.val.bits` of an `l.fix.word` without `tag0` (`and -8`, so not
// the raw word `r` the other lanes add to) and `bw_ft0` the same with `tag0`, and `bw_pb` taking the bits of a value
// that may be a pointer through two `l.val.bits` (a moving GC may change them in between, so no shared root).
func xaAirOptBwStSrc2() any {
	tl := "    (block oob () (attrs cold)\n      (trap (sym bounds))))\n"
	nl := "      (= (n i64) (l.load (type i64) v (i 3)))\n      (= (l i64) (l.shl n (i 3)))\n"
	return alCat(xaAirOptBwStFhd("bw_rv", "(v val ((kind vec))) (b val (fix))"), "      (= (w i64) (l.val.bits b))\n", nl, xaAirOptBwStLanes("w", "w"), tl, xaAirOptBwStFhd("bw_ft", "(v val ((kind f64-vec))) (r i64)"), "      (= (f val) (l.fix.word r))\n      (= (u i64) (l.val.bits f))\n", nl, xaAirOptBwStLanes("u", "r"), tl, xaAirOptBwStFhd("bw_ft0", "(v val ((kind f64-vec))) (r i64)"), "      (= (f val) (l.fix.word r) (attr tag0 t))\n      (= (u i64) (l.val.bits f))\n", nl, xaAirOptBwStLanes("u", "r"), tl, xaAirOptBwStFhd("bw_pb", "(v val ((kind f64-vec))) (q val)"), "      (= (u i64) (l.val.bits q))\n      (= (r i64) (l.val.bits q))\n", nl, xaAirOptBwStLanes("u", "r"), tl)
}

// Header and entry block line of fixture `name` with parameters `ps`.
func xaAirOptBwStFhd(name any, ps any) any {
	return alCat("  (func ", name, " (", ps, ") -> (f64)\n    (attrs (effects read trap noreturn) loop-opt)\n    (block entry (", ps, ")\n")
}

// Fixture `bw_ent` (Opus R113): the entry block is the header of a self-tail loop whose back edge passes `v` for `u`,
// so `u` holds the caller's vector on the first trip. Lanes b and b+1 of `v` and lane b+2 of `u` must not form one
// window, whose guard would test b+2 against `v`'s count and drop `u`'s own check.
func xaAirOptBwStSrc3() any {
	return alCat("  (func bw_ent ((v val ((kind f64-vec))) (u val ((kind f64-vec))) (b val (fix))) -> (f64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind f64-vec))) (u val ((kind f64-vec))) (b val (fix)))\n", "      (= (w i64) (l.val.bits b))\n      (= (n i64) (l.load (type i64) v (i 3)))\n      (= (l i64) (l.shl n (i 3)))\n", xaAirOptBwStRd("entry", "w", "c0", "ld0", "p0", "x0", "      (= (w1 i64) (l.add w (i 8)))\n"), xaAirOptBwStRd("ld0", "w1", "c1", "ld1", "p1", "x1", "      (= (w2 i64) (l.add w (i 16)))\n"), "      (= (m i64) (l.load (type i64) u (i 3)))\n      (= (k i64) (l.shl m (i 3)))\n", "      (= (c2 b1) (l.ult w2 k))\n      (br c2 (ld2 w2) urb))\n", "    (block urb () (attrs cold)\n      (= (urbr i64) (l.sar w2 (i 3)))\n      (= (urbs i64) (l.add urbr m))\n", "      (= (urbk b1) (l.ult urbs m))\n      (= (urbo i64) (l.shl urbs (i 3)))\n      (br urbk (ld2 urbo) oob))\n", "    (block ld2 ((p2 i64))\n      (= (x2 f64) (l.loadx (type f64) u p2 (i 1) (i 11)))\n", "      (= (t0 f64) (l.fadd x1 x2))\n      (= (t1 f64) (l.fadd x0 t0))\n      (= (c3 b1) (l.lt w (i 0)))\n", "      (br c3 back done))\n    (block back ()\n      (jump entry v v b))\n    (block done ()\n      (ret t1))\n", "    (block oob () (attrs cold)\n      (trap (sym bounds))))\n")
}

// Blocks reading lane words `w0`, `w`+8 and `w`+16 of `v` from the entry block on and returning their sum.
func xaAirOptBwStLanes(w0 any, w any) any {
	return alCat(xaAirOptBwStRd(
		"entry",
		w0,
		"c0",
		"ld0",
		"p0",
		"x0",
		alCat("      (= (w1 i64) (l.add ", w, " (i 8)))\n"),
	), xaAirOptBwStRd(
		"ld0",
		"w1",
		"c1",
		"ld1",
		"p1",
		"x1",
		alCat("      (= (w2 i64) (l.add ", w, " (i 16)))\n"),
	), xaAirOptBwStRd(
		"ld1",
		"w2",
		"c2",
		"ld2",
		"p2",
		"x2",
		"      (= (t0 f64) (l.fadd x1 x2))\n      (= (t1 f64) (l.fadd x0 t0))\n      (ret t1))\n",
	))
}

// Unit checks: names holding the old separator spell distinct keys, a `(bits x)` root differs from an SSA name
// spelled as its printed form, a merge parameter drops a `len-of` fact naming a region value that is no live-out, and
// a `len-of` fact operand (`imm-fact`) counts as a use and is renamed.
func xaAirOptBwStUnits() any {
	s1 := []any{0, "c", nil, nil, "a|wt", alSym("w"), true, "b", 0, "l"}
	s2 := []any{0, "c", nil, nil, "a", alSym("w"), true, "wt|b", 0, "l"}
	s3 := []any{0, "c", nil, nil, "a", alSym("w"), true, []any{alSym("bits"), "x"}, 0, "l"}
	s4 := []any{0, "c", nil, nil, "a", alSym("w"), true, alStr([]any{alSym("bits"), "x"}), 0, "l"}
	dm := alPut(alPut(map[any]any{}, "x", true), "y", true)
	mren := alPut(map[any]any{}, "y", []any{alSym("var"), "mpy"})
	return []any{
		xaAirOptLicmStCheck((!(alEqual(xaAirOptBwKey(s1), xaAirOptBwKey(s2)))), "bw-key-injective"),
		xaAirOptLicmStCheck((!(alEqual(xaAirOptBwKey(s3), xaAirOptBwKey(s4)))), "bw-key-bits-root"),
		xaAirOptLicmStCheck((!(alEqual(xaAirOptBwSkey(s3), xaAirOptBwSkey(s4)))), "bw-skey-bits-root"),
		xaAirOptLicmStCheck(
			alEqual(xaAirOptBwMergeFacts(
				[]any{[]any{"len-of", "x"}, []any{"len-of", "y"}, []any{"len-of", "z"}},
				mren,
				dm,
				nil,
			), []any{[]any{"len-of", "y"}, []any{"len-of", "z"}}),
			"bw-merge-drops-region-len-of",
		),
		xaAirOptLicmStCheck(
			alEqual(xaAirOptBwOpUses([]any{alSym("imm-fact"), []any{"len-of", "x"}}, dm, nil), []any{"x"}),
			"bw-imm-fact-use",
		),
		xaAirOptLicmStCheck(
			alEqual(xaAirOptBwRenOp([]any{alSym("imm-fact"), []any{"len-of", "y"}}, mren, map[any]any{}), []any{alSym("imm-fact"), []any{"len-of", "mpy"}}),
			"bw-imm-fact-ren",
		),
	}
}

// Count of `op` instructions in the non-cold blocks of function `fname` of module `m`, or -1 when it is missing.
func xaAirOptBwStHot(m any, fname any, op any) any {
	fn := xaAirOptLicmStFindFn(m, fname)
	if (fn == nil) {
		return -1
	} else {
		return xaAirOptBwStHotBlks(xaAirFnBlocks(fn), 0, op, 0)
	}
}

// Loop of xa-air-opt-bw-st-hot over the blocks from `b`.
func xaAirOptBwStHotBlks(blocks []any, b int64, op any, acc int64) any {
	if (b >= alLen(blocks)) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		return xaAirOptBwStHotBlks(
			blocks,
			alWrap((b + 1)),
			op,
			func() any { if alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold")) { return acc }; return xaAirOptLoopStNopInsts(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk)), op, acc) }(),
		)
	}
}

// Module `m` with xa-air-opt-bw-fn applied to every function.
func xaAirOptBwStMod(m any) any {
	return xaAirMkMod(
		xaAirModName(m),
		xaAirModData(m),
		xaAirOptBwStFns(xaAirModFuncs(m), nil),
		xaAirModAttrs(m),
	)
}

// xa-air-opt-bw-fn over the functions `fns`.
func xaAirOptBwStFns(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirOptBwStFns(alTail(fns), alCons(xaAirOptBwFn(alHead(fns)), acc))
	}
}

// Window self-test (part of xa-air-opt-lv-selftest): the fixtures verify before and after the pass, three reads keep
// two hot checks (the head's and one guard), two reads stay as they were, a descending window adds a sign test, a
// window whose slow arm joins later still verifies, the soundness fixtures (xa-air-opt-bw-st-src2) keep all three
// checks but `bw_ft0`, `bw_ent` keeps all three (xa-air-opt-bw-st-src3), and the unit checks hold
// (xa-air-opt-bw-st-units). Returns the failing check names.
func xaAirOptBwSelftest() any {
	pr := xaAirParseStr(alCat("(air-module bw_st (attrs privileged)\n", xaAirOptBwStSrc(), xaAirOptBwStSrc2(), xaAirOptBwStSrc3(), ")\n"))
	if alTruthy(xaAirErrP(pr)) {
		return []any{alCat("bw-parse: ", alStr(alTail(pr)))}
	} else {
		m := xaAirOptBwStMod(alTail(pr))
		return xaAirOptLicmStFails(
			[]any{
				xaAirOptLicmStCheck(
					(!(alHead(xaAirVerifyModOpts(alTail(pr), true)) == nil)),
					"bw-fixture-verify",
				),
				xaAirOptLicmStCheck((!(alHead(xaAirVerifyModOpts(m, true)) == nil)), "bw-out-verify"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(alTail(pr), "bw_xyz", "l.ult") == 3), "bw-xyz-before"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(m, "bw_xyz", "l.ult") == 2), "bw-xyz-two-hot-checks"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(m, "bw_two", "l.ult") == 2), "bw-two-kept"),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "bw_two", "l.ult") == 4), "bw-two-unversioned"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(m, "bw_desc", "l.ult") == 1), "bw-desc-one-ult"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(m, "bw_desc", "l.ge") == 1), "bw-desc-sign"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(m, "bw_join", "l.ult") == 2), "bw-join-versioned"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(m, "bw_rv", "l.ult") == 3), "bw-rv-kind-vec-kept"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(m, "bw_ft", "l.ult") == 3), "bw-ft-untagged-kept"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(m, "bw_ft0", "l.ult") == 2), "bw-ft0-tag0-versioned"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(m, "bw_pb", "l.ult") == 3), "bw-pb-pointer-bits-kept"),
				xaAirOptLicmStCheck((xaAirOptBwStHot(m, "bw_ent", "l.ult") == 3), "bw-ent-entry-param-own-root"),
			},
			xaAirOptLicmStFails(xaAirOptBwStUnits(), nil),
		)
	}
}

