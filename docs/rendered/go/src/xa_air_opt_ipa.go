// [Alien pure view (go) | 136 fns, 0 structs | 0 effectful]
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}

// True when `fn` carries the `-O2` `loop-opt` attribute.
func xaAirIpaLoopOptP(fn any) any {
	return xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt")
}

// True when any block of `blocks` from `b` carries a `handler` attribute.
func xaAirIpaHasHandlerP(blocks any, b int64, nb int64) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(alVecRef(blocks, b)), "handler")) {
		return true
	} else {
		return xaAirIpaHasHandlerP(blocks, alWrap((b + 1)), nb)
	}
}

// True when `fn` is eligible as an IPA callee within `max-insts` total instructions.
func xaAirIpaCalleeOkP(fn any, maxInsts int64) any {
	if ((fn == nil) || alTruthy(xaAirOptHInlineFnForbiddenAttrP(fn))) {
		return nil
	} else {
		blks := xaAirFnBlocks(fn)
		nb := alLen(blks)
		return ((nb > 0) &&
			(xaListLen(xaAirBlkParams(alVecRef(blks, 0))) == xaListLen(xaAirFnParams(fn))) &&
			(!(alTruthy(xaAirIpaHasHandlerP(blks, 0, nb)))) &&
			(xaAirOptHInlineCountInstsBlks(blks, 0, nb, 0) <= maxInsts))
	}
}

// True when a `call` instruction has no attributes or facts blocking IPA specialization.
func xaAirIpaCallOkP(ins any, vt any) any {
	attrs := xaAirInstAttrs(ins)
	facts := xaAirInstFacts(ins)
	return ((!(alTruthy(xaAirVHasAttrP(attrs, "noinline")))) &&
		(!(alTruthy(xaAirVHasAttrP(attrs, "ret-guard")))) &&
		(!(alTruthy(xaAirVHasAttrP(attrs, "cap")))) &&
		(!(alTruthy(xaAirVHasAttrP(attrs, "caps")))) &&
		(!(alTruthy(xaAirVHasFactP(facts, "unique")))) &&
		(!(alTruthy(xaAirVHasFactP(facts, "consuming")))) &&
		(!(alTruthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), vt)))))
}

// Returns the originating source function name of `fn`, preserving any existing `ipa-owner` attribute.
func xaAirIpaOriginName(fn any) any {
	a := xaAirVGetAttr(xaAirFnAttrs(fn), "ipa-owner")
	if (pairp(a) && stringp(alTail(a))) {
		return alTail(a)
	} else {
		return xaAirFnName(fn)
	}
}

// Strips `entry`, `ffi-export`, and `ipa-owner` attributes from `attrs` for a specialized clone.
func xaAirIpaStripCloneAttrs(attrs any, acc any) any {
	if (attrs == nil) {
		return reverse(acc)
	} else if alTruthy(func() any {
		a := alHead(attrs)
		return alOr(
			alEqual(a, "entry"),
			func() any {
				return alOr(
					alEqual(a, "ffi-export"),
					func() any {
						return alAnd(
							pairp(a),
							func() any {
								return func() any {
									k := alStr(alHead(a))
									return (alEqual(k, "entry") || alEqual(k, "ffi-export") || alEqual(k, "ipa-owner"))
								}()
							},
						)
					},
				)
			},
		)
	}()) {
		return xaAirIpaStripCloneAttrs(alTail(attrs), acc)
	} else {
		return xaAirIpaStripCloneAttrs(alTail(attrs), alCons(alHead(attrs), acc))
	}
}

// Builds clone function attributes from `attrs`, `caller-attrs`, and originating source name `own`:
// strips `entry`/`ffi-export`, copies `loop-opt`/`no-loop-vec`/`acr-preempt` from `caller-attrs`, and attaches `ipa-owner`.
func xaAirIpaCloneAttrs(attrs any, callerAttrs any, own any) any {
	base := xaAirIpaStripCloneAttrs(attrs, nil)
	a1 := func() any { if alTruthy(xaAirOptLicmTagP(base, "loop-opt")) { return base }; return alCons("loop-opt", base) }()
	a2 := func() any {
		if (alTruthy(xaAirOptLicmTagP(callerAttrs, "no-loop-vec")) &&
			(!(alTruthy(xaAirOptLicmTagP(a1, "no-loop-vec"))))) {
			return alCons("no-loop-vec", a1)
		} else {
			return a1
		}
	}()
	a3 := func() any {
		if (alTruthy(xaAirOptLicmTagP(callerAttrs, "acr-preempt")) &&
			(!(alTruthy(xaAirOptLicmTagP(a2, "acr-preempt"))))) {
			return alCons("acr-preempt", a2)
		} else {
			return a2
		}
	}()
	return alCons([]any{alSym("ipa-owner"), own}, a3)
}

// Drops any `(bmask ...)` attribute from `attrs` (argument positions change when HOF calls are specialized).
func xaAirIpaDropBmask(attrs any, acc any) any {
	if (attrs == nil) {
		return reverse(acc)
	} else if (pairp(alHead(attrs)) && alEqual(alStr(alHead(alHead(attrs))), "bmask")) {
		return xaAirIpaDropBmask(alTail(attrs), acc)
	} else {
		return xaAirIpaDropBmask(alTail(attrs), alCons(alHead(attrs), acc))
	}
}

// Allocates a fresh ASCII-safe module-private function name `__ipa_<pfx>_<id>` not in `fm`.
func xaAirIpaFreshName(pfx any, id int64, fm any) any {
	cand := alCat("__ipa_", alCat(pfx, alCat("_", alStr(id))))
	if alHas(fm, cand) {
		return xaAirIpaFreshName(pfx, alWrap((id + 1)), fm)
	} else {
		return alCons(cand, alWrap((id + 1)))
	}
}

// True when every operand of `ops` has type `val` in `vt` and carries neither `unique` nor `consuming`.
func xaAirIpaValCapsOkP(ops any, vt any) any {
	if (ops == nil) {
		return true
	} else if (!(alEq(xaAirVOpTag(alHead(ops)), alSym("var")))) {
		return nil
	} else {
		nm := xaAirVOpArg1(alHead(ops))
		ty := xaAirVOpType(alHead(ops), vt)
		fs := xaAirVValFacts(nm, vt)
		if ((!(ty == nil)) &&
			alEqual(alStr(ty), "val") &&
			(!(alTruthy(xaAirVHasFactP(fs, "unique")))) &&
			(!(alTruthy(xaAirVHasFactP(fs, "consuming"))))) {
			return xaAirIpaValCapsOkP(alTail(ops), vt)
		} else {
			return nil
		}
	}
}

// True when every operand of `ops` has type `val` in `vt`.
func xaAirIpaOpsAllValP(ops any, vt any) any {
	if (ops == nil) {
		return true
	} else {
		ty := xaAirVOpType(alHead(ops), vt)
		if ((!(ty == nil)) && alEqual(alStr(ty), "val")) {
			return xaAirIpaOpsAllValP(alTail(ops), vt)
		} else {
			return nil
		}
	}
}

// True when any operand of `ops` references a variable in `vset` (recursing into blk-ref/sw-arm).
func xaAirIpaOpsRefP(ops any, vset any) any {
	if (ops == nil) {
		return nil
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("var")) {
			if alHas(vset, nth(1, op)) {
				return true
			} else {
				return xaAirIpaOpsRefP(alTail(ops), vset)
			}
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAirIpaOpsRefP(xaAppendFast(nth(2, op), alTail(ops)), vset)
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirIpaOpsRefP(alCons(nth(2, op), alTail(ops)), vset)
		} else {
			return xaAirIpaOpsRefP(alTail(ops), vset)
		}
	}
}

// True when any operand of `ops` except index `skip` references a variable in `vset`.
func xaAirIpaOpsRefExceptP(ops any, i int64, skip int64, vset any) any {
	if (ops == nil) {
		return nil
	} else if (i == skip) {
		return xaAirIpaOpsRefExceptP(alTail(ops), alWrap((i + 1)), skip, vset)
	} else if (alEq(xaAirVOpTag(alHead(ops)), alSym("var")) && alHas(vset, xaAirVOpArg1(alHead(ops)))) {
		return true
	} else {
		return xaAirIpaOpsRefExceptP(alTail(ops), alWrap((i + 1)), skip, vset)
	}
}

// Builds a list of `n` copies of `v`.
func xaAirIpaRepeat(n int64, v any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaAirIpaRepeat(alWrap((n - 1)), v, alCons(v, acc))
	}
}

// Gets the integer count for `k` in map `m`, defaulting to 0.
func xaAirIpaGetCnt(m any, k any) any {
	v := alGet(m, k)
	if (v == nil) {
		return 0
	} else {
		return v
	}
}

// Resolves `opnd` to a known local `h.clo.new` closure `(lam-name lam-fn caps k)` in `caller`, or nil.
func xaAirIpaCloOrigin(opnd any, caller any, fm any) any {
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return nil
	} else {
		vt := xaAirFnValtbl(caller)
		ve := alGet(vt, xaAirVOpArg1(opnd))
		if ((ve == nil) || (!(alEqual(nth(5, ve), "h.clo.new")))) {
			return nil
		} else {
			ins := alVecRef(xaAirBlkInsts(alVecRef(xaAirFnBlocks(caller), nth(3, ve))), nth(4, ve))
			args := xaAirInstArgs(ins)
			lname := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) { return alStr(xaAirVOpArg1(alHead(args))) }; return nil }()
			lfn := func() any { if (lname == nil) { return nil }; return alGet(fm, lname) }()
			caps := func() any { if pairp(args) { return alTail(args) }; return nil }()
			nc := xaListLen(caps)
			if ((lfn == nil) ||
				(nc > 4) ||
				(!alTruthy(xaAirSroaLamOkP(lfn))) ||
				(!(alTruthy(xaAirIpaValCapsOkP(caps, vt))))) {
				return nil
			} else {
				lblks := xaAirFnBlocks(lfn)
				lnb := alLen(lblks)
				ok := func() any { if (nc == 0) { return (alLen(xaAirSroaSelfScan(lblks, 0, lnb, map[any]any{})) == 0) }; return (!(alTruthy(xaAirOptHInlineEntryHasPredP(lblks, 0, lnb, xaAirFnBlkidx(lfn))))) }()
				if alTruthy(ok) {
					return []any{lname, lfn, caps, nc}
				} else {
					return nil
				}
			}
		}
	}
}

// Records incoming block-reference argument lists for each target block name into `inc`.
func xaAirIpaAddIncOps(ops any, inc any) any {
	if (ops == nil) {
		return inc
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("blk-ref")) {
			bn := nth(1, op)
			return xaAirIpaAddIncOps(alTail(ops), alPut(inc, bn, alCons(nth(2, op), alGet(inc, bn))))
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirIpaAddIncOps(alCons(nth(2, op), alTail(ops)), inc)
		} else {
			return xaAirIpaAddIncOps(alTail(ops), inc)
		}
	}
}

// Collects all incoming edge argument lists per block name across `blocks`.
func xaAirIpaCollectInc(blocks any, b int64, nb int64, inc any) any {
	if (b >= nb) {
		return inc
	} else {
		term := xaAirBlkTerm(alVecRef(blocks, b))
		return xaAirIpaCollectInc(
			blocks,
			alWrap((b + 1)),
			nb,
			func() any { if (term == nil) { return inc }; return xaAirIpaAddIncOps(xaAirTermArgs(term), inc) }(),
		)
	}
}

// True when every incoming edge list in `edges` passes a variable in `aset` at index `pos`.
func xaAirIpaEdgesAllInP(edges any, pos int64, aset any) any {
	if (edges == nil) {
		return true
	} else {
		a := nth(pos, alHead(edges))
		if ((!(a == nil)) && alEq(xaAirVOpTag(a), alSym("var")) && alHas(aset, xaAirVOpArg1(a))) {
			return xaAirIpaEdgesAllInP(alTail(edges), pos, aset)
		} else {
			return nil
		}
	}
}

// Seeds candidate alias set with `root` and every non-entry block parameter of type `val`.
func xaAirIpaSeedBp(params any, j int64, bname any, pinfo any, aset any) any {
	if (params == nil) {
		return alCons(pinfo, aset)
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		ty := alStr(xaAirVParamType(p))
		if alEqual(ty, "val") {
			return xaAirIpaSeedBp(
				alTail(params),
				alWrap((j + 1)),
				bname,
				alPut(pinfo, nm, alCons(bname, j)),
				alPut(aset, nm, true),
			)
		} else {
			return xaAirIpaSeedBp(alTail(params), alWrap((j + 1)), bname, pinfo, aset)
		}
	}
}

// Seeds candidate alias block parameters across blocks `1..nb-1`.
func xaAirIpaSeedBlks(blocks any, b int64, nb int64, pinfo any, aset any) any {
	if (b >= nb) {
		return alCons(pinfo, aset)
	} else {
		blk := alVecRef(blocks, b)
		r := xaAirIpaSeedBp(xaAirBlkParams(blk), 0, xaAirBlkName(blk), pinfo, aset)
		return xaAirIpaSeedBlks(blocks, alWrap((b + 1)), nb, alHead(r), alTail(r))
	}
}

// Prunes one round of candidate block parameters whose incoming edges are not all in `aset`.
func xaAirIpaPruneBp(ks any, pinfo any, inc any, aset any, chg any) any {
	if (ks == nil) {
		return alCons(aset, chg)
	} else {
		nm := alHead(ks)
		pj := alGet(pinfo, nm)
		edges := alGet(inc, alHead(pj))
		ok := alAnd(pairp(edges), func() any { return xaAirIpaEdgesAllInP(edges, alTail(pj), aset) })
		if alTruthy(ok) {
			return xaAirIpaPruneBp(alTail(ks), pinfo, inc, aset, chg)
		} else {
			return xaAirIpaPruneBp(alTail(ks), pinfo, inc, alDel(aset, nm), true)
		}
	}
}

// Greatest-fixed-point computation of block-parameter aliases of entry parameter `root`.
func xaAirIpaAliasGfp(pinfo any, inc any, aset any, fuel int64) any {
	if (fuel <= 0) {
		return aset
	} else {
		r := xaAirIpaPruneBp(mapKeys(pinfo), pinfo, inc, aset, nil)
		if alTruthy(alTail(r)) {
			return xaAirIpaAliasGfp(pinfo, inc, alHead(r), alWrap((fuel - 1)))
		} else {
			return alHead(r)
		}
	}
}

// Computes the alias set of entry parameter `idx` in `hof`, or nil if entry back-edges break it.
func xaAirIpaHofAliases(hof any, idx int64) any {
	blocks := xaAirFnBlocks(hof)
	nb := alLen(blocks)
	e := alVecRef(blocks, 0)
	p := nth(idx, xaAirBlkParams(e))
	if ((p == nil) || (!(alEqual(alStr(xaAirVParamType(p)), "val")))) {
		return nil
	} else {
		root := xaAirVParamName(p)
		inc := xaAirIpaCollectInc(blocks, 0, nb, map[any]any{})
		sd := xaAirIpaSeedBlks(blocks, 1, nb, map[any]any{}, alPut(map[any]any{}, root, true))
		aset := xaAirIpaAliasGfp(alHead(sd), inc, alTail(sd), alWrap((alLen(alHead(sd)) + 2)))
		eEdges := alGet(inc, xaAirBlkName(e))
		if ((eEdges == nil) || alTruthy(xaAirIpaEdgesAllInP(eEdges, idx, aset))) {
			return aset
		} else {
			return nil
		}
	}
}

// Classifies one instruction's uses of `aset` inside `hof`; returns updated `sites` or nil on escape.
func xaAirIpaHofClsInst(ins any, key any, hofName any, hofParams any, hofRets any, idx int64, larity int64, vt any, aset any, sites any) any {
	args := xaAirInstArgs(ins)
	if (!(alTruthy(xaAirIpaOpsRefP(args, aset)))) {
		return sites
	} else {
		op := alStr(xaAirInstOp(ins))
		dsts := xaAirInstDsts(ins)
		if (alEqual(op, "call.clo") &&
			pairp(args) &&
			alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
			alHas(aset, xaAirVOpArg1(alHead(args))) &&
			(!(alTruthy(xaAirIpaOpsRefP(alTail(args), aset)))) &&
			pairp(dsts) &&
			(alTail(dsts) == nil) &&
			alEqual(alStr(xaAirVDstType(alHead(dsts))), "val") &&
			alTruthy(xaAirSroaCloAttrsOk(xaAirInstAttrs(ins))) &&
			(xaListLen(alTail(args)) == larity) &&
			alTruthy(xaAirIpaOpsAllValP(alTail(args), vt))) {
			return alPut(sites, key, alSym("clo"))
		} else if (alEqual(op, "call.rt") &&
			pairp(args) &&
			pairp(alTail(args)) &&
			alEqual(xaAirVCalleeName(args), "rt_b_funcall") &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
			alHas(aset, xaAirVOpArg1(nth(1, args))) &&
			(!(alTruthy(xaAirIpaOpsRefP(alTail(alTail(args)), aset)))) &&
			pairp(dsts) &&
			(alTail(dsts) == nil) &&
			alEqual(alStr(xaAirVDstType(alHead(dsts))), "val") &&
			alTruthy(xaAirSroaCloAttrsOk(xaAirInstAttrs(ins))) &&
			(xaListLen(alTail(alTail(args))) == larity) &&
			alTruthy(xaAirIpaOpsAllValP(alTail(alTail(args)), vt))) {
			return alPut(sites, key, alSym("fc"))
		} else if (alEqual(op, "call") &&
			pairp(args) &&
			alEqual(xaAirVCalleeName(args), hofName) &&
			alTruthy(xaAirIpaCallOkP(ins, vt)) &&
			alTruthy(xaAirOptHInlineArgsMatchP(alTail(args), hofParams, vt)) &&
			alTruthy(xaAirOptHInlineDstsMatchP(dsts, hofRets)) &&
			alTruthy(func() any {
				a := nth(idx, alTail(args))
				return ((!(a == nil)) && alEq(xaAirVOpTag(a), alSym("var")) && alHas(aset, xaAirVOpArg1(a)))
			}()) &&
			(!(alTruthy(xaAirIpaOpsRefExceptP(alTail(args), 0, idx, aset))))) {
			return alPut(sites, key, alSym("self"))
		} else {
			return nil
		}
	}
}

// Classifies all instructions of block `b` inside `hof`.
func xaAirIpaHofClsInsts(insts any, i int64, n int64, b int64, hofName any, hofParams any, hofRets any, idx int64, larity int64, vt any, aset any, sites any) any {
	if (sites == nil) {
		return nil
	} else if (i >= n) {
		return sites
	} else {
		ns := xaAirIpaHofClsInst(
			alVecRef(insts, i),
			xaAirSroaKey(b, i),
			hofName,
			hofParams,
			hofRets,
			idx,
			larity,
			vt,
			aset,
			sites,
		)
		return xaAirIpaHofClsInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			hofName,
			hofParams,
			hofRets,
			idx,
			larity,
			vt,
			aset,
			ns,
		)
	}
}

// Checks that every edge argument in `bargs` that belongs to `aset` lands on a target param in `aset`.
func xaAirIpaHofEdgeOkP(bargs any, tparams any, aset any) any {
	if ((bargs == nil) && (tparams == nil)) {
		return true
	} else if ((bargs == nil) || (tparams == nil)) {
		return nil
	} else {
		a := alHead(bargs)
		tp := alHead(tparams)
		if (alEq(xaAirVOpTag(a), alSym("var")) &&
			alHas(aset, xaAirVOpArg1(a)) &&
			(!(alHas(aset, xaAirVParamName(tp))))) {
			return nil
		} else {
			return xaAirIpaHofEdgeOkP(alTail(bargs), alTail(tparams), aset)
		}
	}
}

// Checks all `blk-ref` targets of a jump/br/switch terminator for `aset` escapes.
func xaAirIpaHofBranchOkP(ops any, blocks any, blkidx any, aset any) any {
	if (ops == nil) {
		return true
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("var")) {
			if alHas(aset, nth(1, op)) {
				return nil
			} else {
				return xaAirIpaHofBranchOkP(alTail(ops), blocks, blkidx, aset)
			}
		} else if alEq(tag, alSym("blk-ref")) {
			bi := alGet(blkidx, nth(1, op))
			if ((bi == nil) ||
				(!(alTruthy(xaAirIpaHofEdgeOkP(nth(2, op), xaAirBlkParams(alVecRef(blocks, bi)), aset))))) {
				return nil
			} else {
				return xaAirIpaHofBranchOkP(alTail(ops), blocks, blkidx, aset)
			}
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirIpaHofBranchOkP(alCons(nth(2, op), alTail(ops)), blocks, blkidx, aset)
		} else {
			return xaAirIpaHofBranchOkP(alTail(ops), blocks, blkidx, aset)
		}
	}
}

// Classifies one block's terminator for `aset`; returns updated `tsites` or nil on escape.
func xaAirIpaHofClsTerm(term any, b int64, blocks any, blkidx any, hofName any, hofParams any, hofRets any, idx int64, larity int64, vt any, aset any, tsites any) any {
	if (term == nil) {
		return tsites
	} else {
		args := xaAirTermArgs(term)
		if (!(alTruthy(xaAirIpaOpsRefP(args, aset)))) {
			return tsites
		} else {
			op := alStr(xaAirTermOp(term))
			if (alEqual(op, "jump") || alEqual(op, "br") || alEqual(op, "switch")) {
				if alTruthy(xaAirIpaHofBranchOkP(args, blocks, blkidx, aset)) {
					return tsites
				} else {
					return nil
				}
			} else if (alEqual(op, "tailcall.clo") &&
				pairp(args) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
				alHas(aset, xaAirVOpArg1(alHead(args))) &&
				(!(alTruthy(xaAirIpaOpsRefP(alTail(args), aset)))) &&
				alEqual(hofRets, []any{"val"}) &&
				alTruthy(xaAirSroaCloAttrsOk(xaAirTermAttrs(term))) &&
				(xaListLen(alTail(args)) == larity) &&
				alTruthy(xaAirIpaOpsAllValP(alTail(args), vt))) {
				return alPut(tsites, b, alSym("tail-clo"))
			} else if (alEqual(op, "tailcall") &&
				pairp(args) &&
				alEqual(xaAirVCalleeName(args), hofName) &&
				(xaAirTermAttrs(term) == nil) &&
				alTruthy(xaAirOptHInlineArgsMatchP(alTail(args), hofParams, vt)) &&
				alTruthy(func() any {
					a := nth(idx, alTail(args))
					return ((!(a == nil)) && alEq(xaAirVOpTag(a), alSym("var")) && alHas(aset, xaAirVOpArg1(a)))
				}()) &&
				(!(alTruthy(xaAirIpaOpsRefExceptP(alTail(args), 0, idx, aset))))) {
				return alPut(tsites, b, alSym("tail-self"))
			} else {
				return nil
			}
		}
	}
}

// True when `sites` or `tsites` contains at least one actual closure invocation (`clo`/`fc`/`tail-clo`).
func xaAirIpaHasInvokeP(ks any, m any) any {
	if (ks == nil) {
		return nil
	} else if alTruthy(func() any {
		v := alGet(m, alHead(ks))
		return (alEq(v, alSym("clo")) || alEq(v, alSym("fc")) || alEq(v, alSym("tail-clo")))
	}()) {
		return true
	} else {
		return xaAirIpaHasInvokeP(alTail(ks), m)
	}
}

// Walks all blocks of `hof` classifying uses of `aset`; returns `(aset sites tsites)` or nil.
func xaAirIpaHofScanBlks(blocks any, b int64, nb int64, blkidx any, hofName any, hofParams any, hofRets any, idx int64, larity int64, vt any, aset any, sites any, tsites any) any {
	if (b >= nb) {
		if (alTruthy(xaAirIpaHasInvokeP(mapKeys(sites), sites)) ||
			alTruthy(xaAirIpaHasInvokeP(mapKeys(tsites), tsites))) {
			return []any{aset, sites, tsites}
		} else {
			return nil
		}
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		s1 := xaAirIpaHofClsInsts(
			insts,
			0,
			alLen(insts),
			b,
			hofName,
			hofParams,
			hofRets,
			idx,
			larity,
			vt,
			aset,
			sites,
		)
		if (s1 == nil) {
			return nil
		} else {
			t1 := xaAirIpaHofClsTerm(
				xaAirBlkTerm(blk),
				b,
				blocks,
				blkidx,
				hofName,
				hofParams,
				hofRets,
				idx,
				larity,
				vt,
				aset,
				tsites,
			)
			if (t1 == nil) {
				return nil
			} else {
				return xaAirIpaHofScanBlks(
					blocks,
					alWrap((b + 1)),
					nb,
					blkidx,
					hofName,
					hofParams,
					hofRets,
					idx,
					larity,
					vt,
					aset,
					s1,
					t1,
				)
			}
		}
	}
}

// Analyzes whether `hof` can be specialized for parameter `idx` with a lambda of arity `larity`.
func xaAirIpaHofAnalyze(hof any, idx int64, larity int64) any {
	aset := xaAirIpaHofAliases(hof, idx)
	if (aset == nil) {
		return nil
	} else {
		blocks := xaAirFnBlocks(hof)
		return xaAirIpaHofScanBlks(
			blocks,
			0,
			alLen(blocks),
			xaAirFnBlkidx(hof),
			xaAirFnName(hof),
			xaAirFnParams(hof),
			xaAirFnRets(hof),
			idx,
			larity,
			xaAirFnValtbl(hof),
			aset,
			map[any]any{},
			map[any]any{},
		)
	}
}

// Drops parameters whose names belong to `aset` from `params`.
func xaAirIpaDropAliasParams(params any, aset any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		p := alHead(params)
		return xaAirIpaDropAliasParams(
			alTail(params),
			aset,
			func() any { if alHas(aset, xaAirVParamName(p)) { return acc }; return alCons(p, acc) }(),
		)
	}
}

// Drops edge arguments corresponding to target block parameters in `aset`.
func xaAirIpaDropAliasArgs(bargs any, tparams any, aset any, acc any) any {
	if ((bargs == nil) || (tparams == nil)) {
		return reverse(acc)
	} else {
		return xaAirIpaDropAliasArgs(
			alTail(bargs),
			alTail(tparams),
			aset,
			func() any { if alHas(aset, xaAirVParamName(alHead(tparams))) { return acc }; return alCons(alHead(bargs), acc) }(),
		)
	}
}

// Rewrites one `blk-ref` operand for a cloned HOF terminator: drops alias args and prepends `cap-vars` on entry edges.
func xaAirIpaHofRwBlkRef(op any, blocks any, blkidx any, entryName any, capVars any, aset any) any {
	bn := nth(1, op)
	bi := alGet(blkidx, bn)
	tparams := xaAirBlkParams(alVecRef(blocks, bi))
	kept := xaAirIpaDropAliasArgs(nth(2, op), tparams, aset, nil)
	nargs := func() any { if alEqual(bn, entryName) { return xaAppendFast(capVars, kept) }; return kept }()
	return []any{alSym("blk-ref"), bn, nargs}
}

// Rewrites `blk-ref` / `sw-arm` operands in a cloned HOF terminator: drops alias args and prepends `cap-vars` on entry edges.
func xaAirIpaHofRwTermOps(ops any, blocks any, blkidx any, entryName any, capVars any, aset any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("blk-ref")) {
			return xaAirIpaHofRwTermOps(
				alTail(ops),
				blocks,
				blkidx,
				entryName,
				capVars,
				aset,
				alCons(xaAirIpaHofRwBlkRef(op, blocks, blkidx, entryName, capVars, aset), acc),
			)
		} else if alEq(tag, alSym("sw-arm")) {
			tgt := nth(2, op)
			nr := func() any { if (pairp(tgt) && alEq(alHead(tgt), alSym("blk-ref"))) { return xaAirIpaHofRwBlkRef(tgt, blocks, blkidx, entryName, capVars, aset) }; return tgt }()
			return xaAirIpaHofRwTermOps(
				alTail(ops),
				blocks,
				blkidx,
				entryName,
				capVars,
				aset,
				alCons([]any{alSym("sw-arm"), nth(1, op), nr}, acc),
			)
		} else {
			return xaAirIpaHofRwTermOps(alTail(ops), blocks, blkidx, entryName, capVars, aset, alCons(op, acc))
		}
	}
}

// Rewrites one block's instructions for a specialized HOF clone.
func xaAirIpaHofRwInsts(insts any, i int64, n int64, b int64, sites any, lamTgt any, newName any, capVars any, idx int64, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(insts, i)
		s := alGet(sites, xaAirSroaKey(b, i))
		args := xaAirInstArgs(ins)
		nins := func() any {
			if alEq(s, alSym("clo")) {
				return xaAirMkInst(
					xaAirInstDsts(ins),
					"call",
					alCons([]any{alSym("imm-sym"), lamTgt}, xaAppendFast(capVars, alTail(args))),
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					nil,
				)
			} else if alEq(s, alSym("fc")) {
				return xaAirMkInst(
					xaAirInstDsts(ins),
					"call",
					alCons([]any{alSym("imm-sym"), lamTgt}, xaAppendFast(capVars, alTail(alTail(args)))),
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					nil,
				)
			} else if alEq(s, alSym("self")) {
				return xaAirMkInst(
					xaAirInstDsts(ins),
					"call",
					alCons([]any{alSym("imm-sym"), newName}, xaAppendFast(capVars, xaAirSroaDropNth(alTail(args), idx, nil))),
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					xaAirIpaDropBmask(xaAirInstAttrs(ins), nil),
				)
			} else {
				return ins
			}
		}()
		return xaAirIpaHofRwInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			sites,
			lamTgt,
			newName,
			capVars,
			idx,
			alCons(nins, acc),
		)
	}
}

// Rewrites all blocks of `hof` into its specialized clone body.
func xaAirIpaHofRwBlks(blocks any, b int64, nb int64, blkidx any, entryName any, pre any, capVars any, idx int64, lamTgt any, newName any, aset any, sites any, tsites any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		ninsts := xaAirIpaHofRwInsts(insts, 0, alLen(insts), b, sites, lamTgt, newName, capVars, idx, nil)
		bparams0 := xaAirIpaDropAliasParams(xaAirBlkParams(blk), aset, nil)
		nbparams := func() any { if (b == 0) { return xaAppendFast(pre, bparams0) }; return bparams0 }()
		t0 := xaAirBlkTerm(blk)
		ts := alGet(tsites, b)
		nterm := func() any {
			if alEq(ts, alSym("tail-clo")) {
				return xaAirMkTerm(
					"tailcall",
					alCons([]any{alSym("imm-sym"), lamTgt}, xaAppendFast(capVars, alTail(xaAirTermArgs(t0)))),
					xaAirTermSrc(t0),
					nil,
				)
			} else if alEq(ts, alSym("tail-self")) {
				return xaAirMkTerm(
					"tailcall",
					alCons([]any{alSym("imm-sym"), newName}, xaAppendFast(capVars, xaAirSroaDropNth(alTail(xaAirTermArgs(t0)), idx, nil))),
					xaAirTermSrc(t0),
					nil,
				)
			} else if (t0 == nil) {
				return t0
			} else {
				return xaAirMkTerm(
					xaAirTermOp(t0),
					xaAirIpaHofRwTermOps(xaAirTermArgs(t0), blocks, blkidx, entryName, capVars, aset, nil),
					xaAirTermSrc(t0),
					xaAirTermAttrs(t0),
				)
			}
		}()
		return xaAirIpaHofRwBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			entryName,
			pre,
			capVars,
			idx,
			lamTgt,
			newName,
			aset,
			sites,
			tsites,
			alCons(xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), nbparams, ninsts, nterm, xaAirBlkAttrs(blk)), acc),
		)
	}
}

// Clones `hof` specialized for parameter `idx` -> direct calls to `lam-tgt` with `ncaps` leading capture params.
func xaAirIpaHofClone(hof any, idx int64, newName any, lamTgt any, ncaps int64, an any, callerAttrs any) any {
	blocks := xaAirFnBlocks(hof)
	nb := alLen(blocks)
	blkidx := xaAirFnBlkidx(hof)
	entryName := xaAirBlkName(alVecRef(blocks, 0))
	pre := xaAirSroaCapParams(
		ncaps,
		0,
		xaAirSroaDefnames(blocks, 0, nb, map[any]any{}),
		map[any]any{},
		nil,
	)
	capVars := xaAirSroaParamVars(pre, nil)
	nblks := xaAirIpaHofRwBlks(
		blocks,
		0,
		nb,
		blkidx,
		entryName,
		pre,
		capVars,
		idx,
		lamTgt,
		newName,
		nth(0, an),
		nth(1, an),
		nth(2, an),
		nil,
	)
	nparams := xaAppendFast(pre, xaAirSroaDropNth(xaAirFnParams(hof), idx, nil))
	nattrs := xaAirIpaCloneAttrs(xaAirFnAttrs(hof), callerAttrs, xaAirIpaOriginName(hof))
	return xaAirOptRebuildFn(
		xaAirMkFn(
			newName,
			nparams,
			xaAirFnRets(hof),
			xaAirFnEffects(hof),
			xaAirFnCaps(hof),
			nblks,
			map[any]any{},
			nil,
			map[any]any{},
			nattrs,
		),
		nblks,
	)
}

// Finds the first argument index `idx` of `cargs` backed by a known local closure whose HOF parameter is specializable.
// Returns `(idx lam-name lam-fn caps nc an)` or nil.
func xaAirIpaPickHofArg(cargs any, idx int64, caller any, hof any, fm any) any {
	if (cargs == nil) {
		return nil
	} else {
		orig := xaAirIpaCloOrigin(alHead(cargs), caller, fm)
		if (orig == nil) {
			return xaAirIpaPickHofArg(alTail(cargs), alWrap((idx + 1)), caller, hof, fm)
		} else {
			lfn := nth(1, orig)
			hcaps := func() any {
				c := xaAirFnCaps(hof)
				if numberp(c) {
					return c
				} else {
					return 0
				}
			}()
			lcaps := func() any {
				c := xaAirFnCaps(lfn)
				if numberp(c) {
					return c
				} else {
					return 0
				}
			}()
			an := func() any { if alTruthy(xaAirCapAllowedP(lcaps, hcaps)) { return xaAirIpaHofAnalyze(hof, idx, xaListLen(xaAirFnParams(lfn))) }; return nil }()
			if (!(an == nil)) {
				return []any{idx, nth(0, orig), lfn, nth(2, orig), nth(3, orig), an}
			} else {
				return xaAirIpaPickHofArg(alTail(cargs), alWrap((idx + 1)), caller, hof, fm)
			}
		}
	}
}

// Obtains or builds the unpacked lambda target for `(lam-name lfn nc)` in HOF pass state `st`.
// State `st` is `(fm lam-cache hof-cache per-cnt tot-cnt next-id new-fns)`. Returns `(tgt-name . st2)` or nil.
func xaAirIpaGetLamTgt(lname any, lfn any, nc int64, callerAttrs any, st any) any {
	if (nc == 0) {
		return alCons(lname, st)
	} else {
		lcache := nth(1, st)
		lkey := alCat(lname, alCat(":", alStr(nc)))
		hit := alGet(lcache, lkey)
		if (!(hit == nil)) {
			return alCons(hit, st)
		} else {
			fr := xaAirIpaFreshName("lam", nth(5, st), nth(0, st))
			enm := alHead(fr)
			nid := alTail(fr)
			ef0 := xaAirSroaEnvFn(lfn, nc, enm)
			if (ef0 == nil) {
				return nil
			} else {
				ef := xaAirMkFn(
					xaAirFnName(ef0),
					xaAirFnParams(ef0),
					xaAirFnRets(ef0),
					xaAirFnEffects(ef0),
					xaAirFnCaps(ef0),
					xaAirFnBlocks(ef0),
					xaAirFnValtbl(ef0),
					xaAirFnValord(ef0),
					xaAirFnBlkidx(ef0),
					xaAirIpaCloneAttrs(xaAirFnAttrs(ef0), callerAttrs, xaAirIpaOriginName(lfn)),
				)
				st2 := []any{
					alPut(nth(0, st), enm, ef),
					alPut(lcache, lkey, enm),
					nth(2, st),
					nth(3, st),
					nth(4, st),
					nid,
					alCons(ef, nth(6, st)),
				}
				return alCons(enm, st2)
			}
		}
	}
}

// Obtains or builds the specialized HOF clone for `(hof idx lname lfn nc an)` within clone budgets (<=4/callee, <=24/mod).
// Returns `(spec-name . st2)` or nil. The cache key `<idx>:<nc>:<len hname>:<hname><lname>` is injective (decimal
// integers, length-prefixed `hname`), so no function-name text can make two specializations share one clone.
func xaAirIpaGetHofSpec(hof any, idx int64, lname any, lfn any, nc int64, an any, callerAttrs any, st any) any {
	hname := xaAirFnName(hof)
	hcache := nth(2, st)
	hkey := alCat(alStr(idx), alCat(":", alCat(alStr(nc), alCat(":", alCat(alStr(alLen(hname)), alCat(":", alCat(hname, lname)))))))
	hit := alGet(hcache, hkey)
	if (!(hit == nil)) {
		return alCons(hit, st)
	} else {
		pc := xaAirIpaGetCnt(nth(3, st), hname)
		tc := nth(4, st)
		if ((pc >= 4) || (tc >= 24)) {
			return nil
		} else {
			lr := xaAirIpaGetLamTgt(lname, lfn, nc, callerAttrs, st)
			if (lr == nil) {
				return nil
			} else {
				ltgt := alHead(lr)
				st1 := alTail(lr)
				fr := xaAirIpaFreshName("hof", nth(5, st1), nth(0, st1))
				snm := alHead(fr)
				nid := alTail(fr)
				sfn := xaAirIpaHofClone(hof, idx, snm, ltgt, nc, an, callerAttrs)
				st2 := []any{
					alPut(nth(0, st1), snm, sfn),
					nth(1, st1),
					alPut(nth(2, st1), hkey, snm),
					alPut(nth(3, st1), hname, alWrap((pc + 1))),
					alWrap((tc + 1)),
					nid,
					alCons(sfn, nth(6, st1)),
				}
				return alCons(snm, st2)
			}
		}
	}
}

// Attempts to specialize one `call` instruction in `caller`; returns `(new-inst st2 changed)`.
func xaAirIpaHofRwCall(ins any, caller any, callerCaps any, st any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	vt := xaAirFnValtbl(caller)
	if (!(alEqual(op, "call") &&
		pairp(args) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")) &&
		alTruthy(xaAirIpaCallOkP(ins, vt)))) {
		return []any{ins, st, nil}
	} else {
		hname := alStr(xaAirVOpArg1(alHead(args)))
		hof := func() any { if alEqual(hname, xaAirFnName(caller)) { return nil }; return alGet(nth(0, st), hname) }()
		if ((hof == nil) ||
			(!(alTruthy(xaAirIpaCalleeOkP(hof, 180)))) ||
			(!(alTruthy(xaAirCapAllowedP(
				func() any {
					c := xaAirFnCaps(hof)
					if numberp(c) {
						return c
					} else {
						return 0
					}
				}(),
				callerCaps,
			)))) ||
			(!(alTruthy(xaAirOptHInlineArgsMatchP(alTail(args), xaAirFnParams(hof), vt)))) ||
			(!(alTruthy(xaAirOptHInlineDstsMatchP(xaAirInstDsts(ins), xaAirFnRets(hof)))))) {
			return []any{ins, st, nil}
		} else {
			pick := xaAirIpaPickHofArg(alTail(args), 0, caller, hof, nth(0, st))
			if (pick == nil) {
				return []any{ins, st, nil}
			} else {
				sr := xaAirIpaGetHofSpec(
					hof,
					nth(0, pick),
					nth(1, pick),
					nth(2, pick),
					nth(4, pick),
					nth(5, pick),
					xaAirFnAttrs(caller),
					st,
				)
				if (sr == nil) {
					return []any{ins, st, nil}
				} else {
					snm := alHead(sr)
					nargs := alCons([]any{alSym("imm-sym"), snm}, xaAppendFast(nth(3, pick), xaAirSroaDropNth(alTail(args), nth(0, pick), nil)))
					nins := xaAirMkInst(
						xaAirInstDsts(ins),
						"call",
						nargs,
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						xaAirIpaDropBmask(xaAirInstAttrs(ins), nil),
					)
					return []any{nins, alTail(sr), true}
				}
			}
		}
	}
}

// Attempts to specialize one `tailcall` terminator in `caller`; returns `(new-term st2 changed)`.
func xaAirIpaHofRwTail(term any, caller any, callerCaps any, st any) any {
	if ((term == nil) ||
		(!(alEqual(alStr(xaAirTermOp(term)), "tailcall"))) ||
		(!(xaAirTermAttrs(term) == nil))) {
		return []any{term, st, nil}
	} else {
		args := xaAirTermArgs(term)
		vt := xaAirFnValtbl(caller)
		if (!(pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")))) {
			return []any{term, st, nil}
		} else {
			hname := alStr(xaAirVOpArg1(alHead(args)))
			hof := func() any { if alEqual(hname, xaAirFnName(caller)) { return nil }; return alGet(nth(0, st), hname) }()
			if ((hof == nil) ||
				(!(alTruthy(xaAirIpaCalleeOkP(hof, 180)))) ||
				(!(alTruthy(xaAirCapAllowedP(
					func() any {
						c := xaAirFnCaps(hof)
						if numberp(c) {
							return c
						} else {
							return 0
						}
					}(),
					callerCaps,
				)))) ||
				(!(alTruthy(xaAirOptHInlineArgsMatchP(alTail(args), xaAirFnParams(hof), vt)))) ||
				(!(alEqual(xaAirFnRets(hof), xaAirFnRets(caller))))) {
				return []any{term, st, nil}
			} else {
				pick := xaAirIpaPickHofArg(alTail(args), 0, caller, hof, nth(0, st))
				if (pick == nil) {
					return []any{term, st, nil}
				} else {
					sr := xaAirIpaGetHofSpec(
						hof,
						nth(0, pick),
						nth(1, pick),
						nth(2, pick),
						nth(4, pick),
						nth(5, pick),
						xaAirFnAttrs(caller),
						st,
					)
					if (sr == nil) {
						return []any{term, st, nil}
					} else {
						snm := alHead(sr)
						nargs := alCons([]any{alSym("imm-sym"), snm}, xaAppendFast(nth(3, pick), xaAirSroaDropNth(alTail(args), nth(0, pick), nil)))
						nterm := xaAirMkTerm("tailcall", nargs, xaAirTermSrc(term), nil)
						return []any{nterm, alTail(sr), true}
					}
				}
			}
		}
	}
}

// Rewrites instructions of one caller block for HOF specialization.
func xaAirIpaHofCallerInsts(insts any, i int64, n int64, caller any, callerCaps any, st any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			st,
			chg,
		}
	} else {
		r := xaAirIpaHofRwCall(alVecRef(insts, i), caller, callerCaps, st)
		return xaAirIpaHofCallerInsts(
			insts,
			alWrap((i + 1)),
			n,
			caller,
			callerCaps,
			nth(1, r),
			alCons(nth(0, r), acc),
			alOr(chg, func() any { return nth(2, r) }),
		)
	}
}

// Rewrites all blocks of `caller` for HOF specialization.
func xaAirIpaHofCallerBlks(blocks any, b int64, nb int64, caller any, callerCaps any, st any, acc any, chg any) any {
	if (b >= nb) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return blocks }(),
			st,
			chg,
		}
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		ir := xaAirIpaHofCallerInsts(insts, 0, alLen(insts), caller, callerCaps, st, nil, nil)
		tr := xaAirIpaHofRwTail(xaAirBlkTerm(blk), caller, callerCaps, nth(1, ir))
		bchg := alOr(nth(2, ir), func() any { return nth(2, tr) })
		nblk := func() any {
			if alTruthy(bchg) {
				return xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					nth(0, ir),
					nth(0, tr),
					xaAirBlkAttrs(blk),
				)
			} else {
				return blk
			}
		}()
		return xaAirIpaHofCallerBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			caller,
			callerCaps,
			nth(1, tr),
			alCons(nblk, acc),
			alOr(chg, func() any { return bchg }),
		)
	}
}

// Drops unused `h.clo.new` instructions in one block after HOF specialization.
func xaAirIpaDropDeadCloInsts(insts any, i int64, n int64, uses any, acc any, chg any) any {
	if (i >= n) {
		return alCons(func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(), chg)
	} else {
		ins := alVecRef(insts, i)
		d0 := xaAirSroaDst1(ins)
		dead := ((!(d0 == nil)) && alEqual(alStr(xaAirInstOp(ins)), "h.clo.new") && (!(alHas(uses, d0))))
		return xaAirIpaDropDeadCloInsts(
			insts,
			alWrap((i + 1)),
			n,
			uses,
			func() any { if alTruthy(dead) { return acc }; return alCons(ins, acc) }(),
			alOr(chg, func() any { return dead }),
		)
	}
}

// Drops unused `h.clo.new` instructions across all blocks of a rewritten caller.
func xaAirIpaDropDeadCloBlks(blocks any, b int64, nb int64, uses any, acc any, chg any) any {
	if (b >= nb) {
		if alTruthy(chg) {
			return xaAirListToVec(reverse(acc))
		} else {
			return blocks
		}
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		r := xaAirIpaDropDeadCloInsts(insts, 0, alLen(insts), uses, nil, nil)
		nblk := func() any {
			if alTruthy(alTail(r)) {
				return xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					alHead(r),
					xaAirBlkTerm(blk),
					xaAirBlkAttrs(blk),
				)
			} else {
				return blk
			}
		}()
		return xaAirIpaDropDeadCloBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			uses,
			alCons(nblk, acc),
			alOr(chg, func() any { return alTail(r) }),
		)
	}
}

// True when `fn` is a synthetic one-shot top-level init function (`__air_top_init` or `__air_top_init_<N>`).
func xaAirIpaTopInitP(fn any) any {
	nm := xaAirFnName(fn)
	n := alLen(nm)
	return alOr(
		alEqual(nm, "__air_top_init"),
		func() any {
			return alAnd((n > 15), func() any { return stringEqAt(nm, 0, "__air_top_init_") })
		},
	)
}

// True when a block of `blocks` from `b` makes a closure (`h.clo.new`): every HOF specialization needs a known local
// closure argument (xa-air-ipa-clo-origin), so a caller without one is skipped before any call site is screened.
func xaAirIpaBlksCloNewP(blocks any, b int64, nb int64) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(func() any {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirIpaInstsCloNewP(insts, 0, alLen(insts))
	}()) {
		return true
	} else {
		return xaAirIpaBlksCloNewP(blocks, alWrap((b + 1)), nb)
	}
}

// True when an instruction of `insts` from `i` is an `h.clo.new`.
func xaAirIpaInstsCloNewP(insts any, i int64, n int64) any {
	if (i >= n) {
		return nil
	} else if alEqual(alStr(xaAirInstOp(alVecRef(insts, i))), "h.clo.new") {
		return true
	} else {
		return xaAirIpaInstsCloNewP(insts, alWrap((i + 1)), n)
	}
}

// Specializes HOF call sites inside one `-O2` (`loop-opt`) caller function, skipping one-shot `__air_top_init`.
func xaAirIpaHofCaller(fn any, st any) any {
	if ((!alTruthy(xaAirIpaLoopOptP(fn))) ||
		alTruthy(xaAirIpaTopInitP(fn)) ||
		(!(alTruthy(xaAirIpaBlksCloNewP(xaAirFnBlocks(fn), 0, alLen(xaAirFnBlocks(fn))))))) {
		return alCons(fn, st)
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		ccaps := func() any {
			c := xaAirFnCaps(fn)
			if numberp(c) {
				return c
			} else {
				return 0
			}
		}()
		r := xaAirIpaHofCallerBlks(blocks, 0, nb, fn, ccaps, st, nil, nil)
		if (!(alTruthy(nth(2, r)))) {
			return alCons(fn, nth(1, r))
		} else {
			b1 := nth(0, r)
			uses := xaAirOptCountUsesBlks(b1, 0, nb, map[any]any{})
			b2 := xaAirIpaDropDeadCloBlks(b1, 0, nb, uses, nil, nil)
			return alCons(xaAirOptRebuildFn(fn, b2), nth(1, r))
		}
	}
}

// Iterates Pass A across all module functions, returning `(funcs . final-st)`.
func xaAirIpaSpecHofLoop(fs any, orig any, st any, acc any, chg any) any {
	if (fs == nil) {
		if (!alTruthy(chg)) {
			return alCons(orig, st)
		} else {
			return alCons(xaAppendFast(reverse(acc), reverse(nth(6, st))), st)
		}
	} else {
		fn := alHead(fs)
		r := xaAirIpaHofCaller(fn, st)
		nfn := alHead(r)
		return xaAirIpaSpecHofLoop(
			alTail(fs),
			orig,
			alTail(r),
			alCons(nfn, acc),
			alOr(chg, func() any { return (!(alEq(nfn, fn))) }),
		)
	}
}

// Pass A entry point: specializes HOF call sites in `-O2` (`loop-opt`) callers (up to 2 rounds, <= 24 HOF clones total).
func xaAirIpaSpecHof(funcs any, dataKinds any) any {
	fm := xaAirSroaFnMap(funcs, map[any]any{})
	st := []any{fm, map[any]any{}, map[any]any{}, map[any]any{}, 0, 0, nil}
	p1 := xaAirIpaSpecHofLoop(funcs, funcs, st, nil, nil)
	r1 := alHead(p1)
	st1 := alTail(p1)
	if alEq(r1, funcs) {
		return funcs
	} else {
		fm2 := xaAirSroaFnMap(r1, map[any]any{})
		st2 := []any{fm2, nth(1, st1), nth(2, st1), nth(3, st1), nth(4, st1), nth(5, st1), nil}
		return alHead(xaAirIpaSpecHofLoop(r1, r1, st2, nil, nil))
	}
}

// Finds the instruction index defining SSA variable `nm` in `insts`, or -1.
func xaAirIpaFindDefIdx(insts any, i int64, n int64, nm any) any {
	if (i >= n) {
		return -1
	} else if alEqual(xaAirSroaDst1(alVecRef(insts, i)), nm) {
		return i
	} else {
		return xaAirIpaFindDefIdx(insts, alWrap((i + 1)), n, nm)
	}
}

// Resolves `opnd` to a constant symbol name if defined in `fn` by `(h.const (sym S))`, else nil.
func xaAirIpaConstSymOf(opnd any, fn any) any {
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return nil
	} else {
		ve := alGet(xaAirFnValtbl(fn), xaAirVOpArg1(opnd))
		if ((ve == nil) || (!(alEqual(nth(5, ve), "h.const")))) {
			return nil
		} else {
			ins := alVecRef(xaAirBlkInsts(alVecRef(xaAirFnBlocks(fn), nth(3, ve))), nth(4, ve))
			args := xaAirInstArgs(ins)
			if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
				return alStr(xaAirVOpArg1(alHead(args)))
			} else {
				return nil
			}
		}
	}
}

// Scans instructions between `alloc-idx+1` and `tag-idx-1` for stores into raw-i64-struct `pnm`.
// Returns `(sym-name slots-map del-map store-cnt)` or nil on mismatch.
func xaAirIpaScanRawStores(insts any, i int64, end int64, pnm any, nf int64, fn any, symNm any, slots any, dels any, scnt int64) any {
	if (i >= end) {
		if ((!(symNm == nil)) && (alLen(slots) == nf) && (scnt == alWrap((nf + 1)))) {
			return []any{symNm, slots, dels, scnt}
		} else {
			return nil
		}
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		pUsed := xaAirIpaOpsRefP(args, alPut(map[any]any{}, pnm, true))
		if (!alTruthy(pUsed)) {
			return xaAirIpaScanRawStores(insts, alWrap((i + 1)), end, pnm, nf, fn, symNm, slots, dels, scnt)
		} else if (!(alEqual(op, "l.store") &&
			(xaListLen(args) == 4) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(1, args)), pnm))) {
			return nil
		} else {
			sty := xaAirSroaImmType(nth(0, args))
			off := xaAirSroaImmInt(nth(2, args))
			valOp := nth(3, args)
			if (alEqual(sty, "val") && (!(off == nil)) && (off == 8) && (symNm == nil)) {
				sn := xaAirIpaConstSymOf(valOp, fn)
				if (sn == nil) {
					return nil
				} else {
					return xaAirIpaScanRawStores(
						insts,
						alWrap((i + 1)),
						end,
						pnm,
						nf,
						fn,
						sn,
						slots,
						alPut(dels, i, true),
						alWrap((scnt + 1)),
					)
				}
			} else if (alEqual(sty, "i64") && (!(off == nil)) && (off >= 16) && (alMod(alWrap((off - 16)), 8) == 0)) {
				slot := alWrap(alDiv(alWrap((off - 16)), 8))
				if ((slot < 0) || (slot >= nf) || alHas(slots, slot)) {
					return nil
				} else {
					return xaAirIpaScanRawStores(
						insts,
						alWrap((i + 1)),
						end,
						pnm,
						nf,
						fn,
						symNm,
						alPut(slots, slot, valOp),
						alPut(dels, i, true),
						alWrap((scnt + 1)),
					)
				}
			} else {
				return nil
			}
		}
	}
}

// Collects ordered slot operands `0..nf-1` from `slots-map`.
func xaAirIpaSlotsList(slots any, k int64, nf int64, acc any) any {
	if (k >= nf) {
		return reverse(acc)
	} else {
		return xaAirIpaSlotsList(slots, alWrap((k + 1)), nf, alCons(alGet(slots, k), acc))
	}
}

// Recognizes a fresh `raw-i64-struct` allocation ending at `tag-idx` in `insts`, returning `(shape ftys fops dels)` or nil.
func xaAirIpaMatchRawRet(insts any, tagIdx int64, tagIns any, fn any, useCnt any) any {
	targs := xaAirInstArgs(tagIns)
	if (!((xaListLen(targs) == 2) &&
		alEq(xaAirVOpTag(alHead(targs)), alSym("var")) &&
		alEqual(xaAirSroaImmInt(nth(1, targs)), 5))) {
		return nil
	} else {
		pnm := xaAirVOpArg1(alHead(targs))
		aidx := xaAirIpaFindDefIdx(insts, 0, tagIdx, pnm)
		if (aidx < 0) {
			return nil
		} else {
			ains := alVecRef(insts, aidx)
			aop := alStr(xaAirInstOp(ains))
			aargs := xaAirInstArgs(ains)
			sz := func() any { if (alEqual(aop, "l.alloc") && (xaListLen(aargs) == 2)) { return xaAirSroaImmInt(nth(0, aargs)) }; return nil }()
			hdr := func() any { if (!(sz == nil)) { return xaAirSroaImmInt(nth(1, aargs)) }; return nil }()
			nf := func() any { if ((!(sz == nil)) && (sz >= 24) && (alMod(alWrap((sz - 16)), 8) == 0)) { return alWrap(alDiv(alWrap((sz - 16)), 8)) }; return -1 }()
			if ((nf < 1) ||
				(nf > 4) ||
				(hdr == nil) ||
				(!((hdr & 255) == 152)) ||
				(!(xaAirIpaGetCnt(useCnt, pnm) == alWrap((nf + 2))))) {
				return nil
			} else {
				sr := xaAirIpaScanRawStores(
					insts,
					alWrap((aidx + 1)),
					tagIdx,
					pnm,
					nf,
					fn,
					nil,
					map[any]any{},
					alPut(alPut(map[any]any{}, aidx, true), tagIdx, true),
					0,
				)
				if (sr == nil) {
					return nil
				} else {
					return []any{
						[]any{alSym("raw-i64"), sz, hdr, nth(0, sr), nf},
						xaAirIpaRepeat(nf, "i64", nil),
						xaAirIpaSlotsList(nth(1, sr), 0, nf, nil),
						nth(2, sr),
					}
				}
			}
		}
	}
}

// Recognizes a single `ret` block's fresh aggregate return `(shape ftys fops dels)` or nil.
func xaAirIpaMatchRetBlk(blk any, fn any, useCnt any) any {
	term := xaAirBlkTerm(blk)
	targs := xaAirTermArgs(term)
	if (!(pairp(targs) && (alTail(targs) == nil) && alEq(xaAirVOpTag(alHead(targs)), alSym("var")))) {
		return nil
	} else {
		rv := xaAirVOpArg1(alHead(targs))
		insts := xaAirBlkInsts(blk)
		ni := alLen(insts)
		didx := func() any { if (xaAirIpaGetCnt(useCnt, rv) == 1) { return xaAirIpaFindDefIdx(insts, 0, ni, rv) }; return -1 }()
		if (didx < 0) {
			return nil
		} else {
			ins := alVecRef(insts, didx)
			op := alStr(xaAirInstOp(ins))
			args := xaAirInstArgs(ins)
			na := xaListLen(args)
			if (alEqual(op, "h.cons") && (na == 2)) {
				return []any{[]any{alSym("cons")}, []any{"val", "val"}, args, alPut(map[any]any{}, didx, true)}
			} else if (alEqual(op, "h.vec.new") && (na >= 1) && (na <= 5)) {
				sym0 := func() any { if (na >= 2) { return xaAirIpaConstSymOf(alHead(args), fn) }; return nil }()
				if (!(sym0 == nil)) {
					return []any{
						[]any{alSym("vec"), na, sym0},
						xaAirIpaRepeat(alWrap((na - 1)), "val", nil),
						alTail(args),
						alPut(map[any]any{}, didx, true),
					}
				} else if (na <= 4) {
					return []any{
						[]any{alSym("vec"), na, nil},
						xaAirIpaRepeat(na, "val", nil),
						args,
						alPut(map[any]any{}, didx, true),
					}
				} else {
					return nil
				}
			} else if alEqual(op, "l.tag") {
				return xaAirIpaMatchRawRet(insts, didx, ins, fn, useCnt)
			} else {
				return nil
			}
		}
	}
}

// Walks all blocks of `fn` verifying every `ret` returns the same fresh aggregate shape; returns `(shape ftys rmap)` or nil.
func xaAirIpaRetScanBlks(blocks any, b int64, nb int64, fn any, useCnt any, shape any, ftys any, rmap any) any {
	if (b >= nb) {
		if ((shape == nil) || (alLen(rmap) == 0)) {
			return nil
		} else {
			return []any{shape, ftys, rmap}
		}
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		op := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
		if (alEqual(op, "jump") || alEqual(op, "br") || alEqual(op, "switch") || alEqual(op, "trap")) {
			return xaAirIpaRetScanBlks(blocks, alWrap((b + 1)), nb, fn, useCnt, shape, ftys, rmap)
		} else if alEqual(op, "ret") {
			m := xaAirIpaMatchRetBlk(blk, fn, useCnt)
			if ((m == nil) || ((!(shape == nil)) && (!(alEqual(shape, nth(0, m)))))) {
				return nil
			} else {
				return xaAirIpaRetScanBlks(
					blocks,
					alWrap((b + 1)),
					nb,
					fn,
					useCnt,
					nth(0, m),
					nth(1, m),
					alPut(rmap, b, alCons(nth(2, m), nth(3, m))),
				)
			}
		} else {
			return nil
		}
	}
}

// True when every terminator of `blocks` from `b` is a `jump` / `br` / `switch` / `trap`, or a `ret` of one variable
// its own block defines by `h.cons`, `h.vec.new` or `l.tag`: the use-count-free shape test xa-air-ipa-ret-scan-blks
// needs to pass, so the whole-function use count is only taken for a function that can still match.
func xaAirIpaRetShapeP(blocks any, b int64, nb int64) any {
	if (b >= nb) {
		return true
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		op := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
		if (alEqual(op, "jump") || alEqual(op, "br") || alEqual(op, "switch") || alEqual(op, "trap")) {
			return xaAirIpaRetShapeP(blocks, alWrap((b + 1)), nb)
		} else if (!(alEqual(op, "ret"))) {
			return nil
		} else {
			targs := xaAirTermArgs(term)
			insts := xaAirBlkInsts(blk)
			di := func() any { if (pairp(targs) && (alTail(targs) == nil) && alEq(xaAirVOpTag(alHead(targs)), alSym("var"))) { return xaAirIpaFindDefIdx(insts, 0, alLen(insts), xaAirVOpArg1(alHead(targs))) }; return -1 }()
			dop := func() any { if (di < 0) { return "" }; return alStr(xaAirInstOp(alVecRef(insts, di))) }()
			if (alEqual(dop, "h.cons") || alEqual(dop, "h.vec.new") || alEqual(dop, "l.tag")) {
				return xaAirIpaRetShapeP(blocks, alWrap((b + 1)), nb)
			} else {
				return nil
			}
		}
	}
}

// Analyzes `fn` as a single-shape fresh-aggregate returner; returns `(shape ftys rmap)` or nil.
func xaAirIpaRetAnalyze(fn any) any {
	if ((!(alEqual(xaAirFnRets(fn), []any{"val"}))) ||
		(!(alTruthy(xaAirIpaRetShapeP(xaAirFnBlocks(fn), 0, alLen(xaAirFnBlocks(fn)))))) ||
		(!(alTruthy(xaAirIpaCalleeOkP(fn, 600))))) {
		return nil
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		useCnt := xaAirOptCountUsesBlks(blocks, 0, nb, map[any]any{})
		return xaAirIpaRetScanBlks(blocks, 0, nb, fn, useCnt, nil, nil, map[any]any{})
	}
}

// Drops instruction indices in `dels` from `insts`.
func xaAirIpaDropInstIdxs(insts any, i int64, n int64, dels any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirIpaDropInstIdxs(
			insts,
			alWrap((i + 1)),
			n,
			dels,
			func() any { if alHas(dels, i) { return acc }; return alCons(alVecRef(insts, i), acc) }(),
		)
	}
}

// Rewrites blocks of `fn` into its unboxed multi-return clone body.
func xaAirIpaRetCloneBlks(blocks any, b int64, nb int64, rmap any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		ri := alGet(rmap, b)
		if (ri == nil) {
			return xaAirIpaRetCloneBlks(blocks, alWrap((b + 1)), nb, rmap, alCons(blk, acc))
		} else {
			insts := xaAirBlkInsts(blk)
			ninsts := xaAirIpaDropInstIdxs(insts, 0, alLen(insts), alTail(ri), nil)
			t0 := xaAirBlkTerm(blk)
			nterm := xaAirMkTerm("ret", alHead(ri), xaAirTermSrc(t0), nil)
			return xaAirIpaRetCloneBlks(
				blocks,
				alWrap((b + 1)),
				nb,
				rmap,
				alCons(xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					ninsts,
					nterm,
					xaAirBlkAttrs(blk),
				), acc),
			)
		}
	}
}

// Clones `fn` into an unboxed multi-return function `new-name` returning `ftys`.
func xaAirIpaRetClone(fn any, newName any, ftys any, rmap any, callerAttrs any) any {
	blocks := xaAirFnBlocks(fn)
	nblks := xaAirIpaRetCloneBlks(blocks, 0, alLen(blocks), rmap, nil)
	nattrs := xaAirIpaCloneAttrs(xaAirFnAttrs(fn), callerAttrs, xaAirIpaOriginName(fn))
	return xaAirOptRebuildFn(
		xaAirMkFn(
			newName,
			xaAirFnParams(fn),
			ftys,
			xaAirFnEffects(fn),
			xaAirFnCaps(fn),
			nblks,
			map[any]any{},
			nil,
			map[any]any{},
			nattrs,
		),
		nblks,
	)
}

// True when `nm` immediately escapes in `insts` (passed to any call or compared by `h.eq`).
func xaAirIpaVarEscapesInstsP(insts any, i int64, n int64, vset any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		if ((alEqual(op, "call") ||
				alEqual(op, "call.u") ||
				alEqual(op, "call.rt") ||
				alEqual(op, "call.clo") ||
				alEqual(op, "h.mv.call") ||
				alEqual(op, "h.eq")) &&
			alTruthy(xaAirIpaOpsRefP(xaAirInstArgs(ins), vset))) {
			return true
		} else {
			return xaAirIpaVarEscapesInstsP(insts, alWrap((i + 1)), n, vset)
		}
	}
}

// True when `nm` immediately escapes in non-cold `blocks` (direct `ret`, `tailcall*`, call arg, or `h.eq`).
func xaAirIpaVarEscapesP(blocks any, b int64, nb int64, vset any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := alVecRef(blocks, b)
		coldP := xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		top := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
		if ((!alTruthy(coldP)) &&
			(alTruthy(xaAirIpaVarEscapesInstsP(insts, 0, alLen(insts), vset)) ||
				((alEqual(top, "ret") ||
						alEqual(top, "tailcall") ||
						alEqual(top, "tailcall.u") ||
						alEqual(top, "tailcall.clo")) &&
					alTruthy(xaAirIpaOpsRefP(xaAirTermArgs(term), vset))))) {
			return true
		} else {
			return xaAirIpaVarEscapesP(blocks, alWrap((b + 1)), nb, vset)
		}
	}
}

// Allocates fresh SSA destination specs `(name ty)` for each field type in `ftys`.
func xaAirIpaFreshDsts(ftys any, used any, cnt int64, dsts any, vars any) any {
	if (ftys == nil) {
		return []any{reverse(dsts), reverse(vars), used, cnt}
	} else {
		fr := xaAirOptFreshVar("ipa_f", cnt, used)
		nm := alHead(fr)
		ncnt := alTail(fr)
		return xaAirIpaFreshDsts(
			alTail(ftys),
			alPut(used, nm, true),
			ncnt,
			alCons([]any{nm, alHead(ftys)}, dsts),
			alCons([]any{alSym("var"), nm}, vars),
		)
	}
}

// Emits raw-i64-struct field stores `off = 16 + 8*k` onto reversed `acc`.
func xaAirIpaEmitRawStores(fvars any, pvar any, k int64, src any, acc any) any {
	if (fvars == nil) {
		return acc
	} else {
		return xaAirIpaEmitRawStores(
			alTail(fvars),
			pvar,
			alWrap((k + 1)),
			src,
			alCons(xaAirMkInst(
				nil,
				"l.store",
				[]any{
					[]any{alSym("imm-type"), "i64"},
					pvar,
					[]any{alSym("imm-i"), alWrap((16 + alWrap((k * 8))))},
					alHead(fvars),
				},
				nil,
				src,
				nil,
			), acc),
		)
	}
}

// Emits local reconstruction of `r-dst` from unboxed field vars `fvars` according to `shape`, onto reversed `acc`.
func xaAirIpaEmitRecon(shape any, rDst any, fvars any, src any, used any, cnt int64, acc any) any {
	kind := alHead(shape)
	if alEq(kind, alSym("cons")) {
		return []any{alCons(xaAirMkInst([]any{rDst}, "h.cons", fvars, nil, src, nil), acc), used, cnt}
	} else if alEq(kind, alSym("vec")) {
		sym0 := nth(2, shape)
		if (sym0 == nil) {
			return []any{alCons(xaAirMkInst([]any{rDst}, "h.vec.new", fvars, nil, src, nil), acc), used, cnt}
		} else {
			fr := xaAirOptFreshVar("ipa_s", cnt, used)
			snm := alHead(fr)
			ncnt := alTail(fr)
			u1 := alPut(used, snm, true)
			cins := xaAirMkInst(
				[]any{[]any{snm, "val"}},
				"h.const",
				[]any{[]any{alSym("imm-sym"), sym0}},
				nil,
				src,
				nil,
			)
			vins := xaAirMkInst([]any{rDst}, "h.vec.new", alCons([]any{alSym("var"), snm}, fvars), nil, src, nil)
			return []any{alCons(vins, alCons(cins, acc)), u1, ncnt}
		}
	} else if alEq(kind, alSym("raw-i64")) {
		sz := nth(1, shape)
		hdr := nth(2, shape)
		sym0 := nth(3, shape)
		f1 := xaAirOptFreshVar("ipa_s", cnt, used)
		snm := alHead(f1)
		u1 := alPut(used, snm, true)
		f2 := xaAirOptFreshVar("ipa_p", alTail(f1), u1)
		pnm := alHead(f2)
		u2 := alPut(u1, pnm, true)
		pvar := []any{alSym("var"), pnm}
		cins := xaAirMkInst(
			[]any{[]any{snm, "val"}},
			"h.const",
			[]any{[]any{alSym("imm-sym"), sym0}},
			nil,
			src,
			nil,
		)
		ains := xaAirMkInst(
			[]any{[]any{pnm, "ptr"}},
			"l.alloc",
			[]any{[]any{alSym("imm-i"), sz}, []any{alSym("imm-i"), hdr}},
			nil,
			src,
			nil,
		)
		s0 := xaAirMkInst(
			nil,
			"l.store",
			[]any{[]any{alSym("imm-type"), "val"}, pvar, []any{alSym("imm-i"), 8}, []any{alSym("var"), snm}},
			nil,
			src,
			nil,
		)
		acc1 := xaAirIpaEmitRawStores(fvars, pvar, 0, src, alCons(s0, alCons(ains, alCons(cins, acc))))
		tins := xaAirMkInst([]any{rDst}, "l.tag", []any{pvar, []any{alSym("imm-i"), 5}}, nil, src, nil)
		return []any{alCons(tins, acc1), u2, alTail(f2)}
	} else {
		return []any{acc, used, cnt}
	}
}

// Obtains or builds the unboxed multi-return clone of `helper` in state `st = (fm ret-info rcache tot next-id new-fns)`.
func xaAirIpaGetRetSpec(hname any, hfn any, info any, callerAttrs any, st any) any {
	rcache := nth(2, st)
	hit := alGet(rcache, hname)
	if (!(hit == nil)) {
		return alCons(hit, st)
	} else if (nth(3, st) >= 24) {
		return nil
	} else {
		fr := xaAirIpaFreshName("ret", nth(4, st), nth(0, st))
		snm := alHead(fr)
		nid := alTail(fr)
		sfn := xaAirIpaRetClone(hfn, snm, nth(1, info), nth(2, info), callerAttrs)
		st2 := []any{
			alPut(nth(0, st), snm, sfn),
			nth(1, st),
			alPut(rcache, hname, snm),
			alWrap((nth(3, st) + 1)),
			nid,
			alCons(sfn, nth(5, st)),
		}
		return alCons(snm, st2)
	}
}

// Rewrites eligible fresh-aggregate return calls in one caller block.
func xaAirIpaRetCallerInsts(insts any, i int64, n int64, caller any, callerCaps any, cblocks any, cnb any, st any, used any, cnt int64, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			st,
			used,
			cnt,
			chg,
		}
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		dsts := xaAirInstDsts(ins)
		vt := xaAirFnValtbl(caller)
		hname := func() any {
			if (alEqual(op, "call") &&
				pairp(args) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")) &&
				pairp(dsts) &&
				(alTail(dsts) == nil) &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "val") &&
				alTruthy(xaAirIpaCallOkP(ins, vt))) {
				return alStr(xaAirVOpArg1(alHead(args)))
			} else {
				return nil
			}
		}()
		info := func() any { if ((hname == nil) || alEqual(hname, xaAirFnName(caller))) { return nil }; return alGet(nth(1, st), hname) }()
		hfn := func() any { if (info == nil) { return nil }; return alGet(nth(0, st), hname) }()
		if ((hfn == nil) ||
			(!(alTruthy(xaAirCapAllowedP(
				func() any {
					c := xaAirFnCaps(hfn)
					if numberp(c) {
						return c
					} else {
						return 0
					}
				}(),
				callerCaps,
			)))) ||
			(!(alTruthy(xaAirOptHInlineArgsMatchP(alTail(args), xaAirFnParams(hfn), vt)))) ||
			alTruthy(xaAirIpaVarEscapesP(cblocks, 0, cnb, alPut(map[any]any{}, xaAirVDstName(alHead(dsts)), true)))) {
			return xaAirIpaRetCallerInsts(
				insts,
				alWrap((i + 1)),
				n,
				caller,
				callerCaps,
				cblocks,
				cnb,
				st,
				used,
				cnt,
				alCons(ins, acc),
				chg,
			)
		} else {
			sr := xaAirIpaGetRetSpec(hname, hfn, info, xaAirFnAttrs(caller), st)
			if (sr == nil) {
				return xaAirIpaRetCallerInsts(
					insts,
					alWrap((i + 1)),
					n,
					caller,
					callerCaps,
					cblocks,
					cnb,
					st,
					used,
					cnt,
					alCons(ins, acc),
					chg,
				)
			} else {
				snm := alHead(sr)
				st2 := alTail(sr)
				ftys := nth(1, info)
				fd := xaAirIpaFreshDsts(ftys, used, cnt, nil, nil)
				cattrs := func() any { if (xaListLen(ftys) >= 2) { return []any{[]any{"mv-exact", true}} }; return nil }()
				cins := xaAirMkInst(
					nth(0, fd),
					"call",
					alCons([]any{alSym("imm-sym"), snm}, alTail(args)),
					nil,
					xaAirInstSrc(ins),
					cattrs,
				)
				rc := xaAirIpaEmitRecon(
					nth(0, info),
					alHead(dsts),
					nth(1, fd),
					xaAirInstSrc(ins),
					nth(2, fd),
					nth(3, fd),
					alCons(cins, acc),
				)
				return xaAirIpaRetCallerInsts(
					insts,
					alWrap((i + 1)),
					n,
					caller,
					callerCaps,
					cblocks,
					cnb,
					st2,
					nth(1, rc),
					nth(2, rc),
					nth(0, rc),
					true,
				)
			}
		}
	}
}

// Rewrites all blocks of `caller` for return-value SROA.
func xaAirIpaRetCallerBlks(blocks any, b int64, nb int64, caller any, callerCaps any, st any, used any, cnt int64, acc any, chg any) any {
	if (b >= nb) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return blocks }(),
			st,
			chg,
		}
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		ir := xaAirIpaRetCallerInsts(
			insts,
			0,
			alLen(insts),
			caller,
			callerCaps,
			blocks,
			nb,
			st,
			used,
			cnt,
			nil,
			nil,
		)
		nblk := func() any {
			if alTruthy(nth(4, ir)) {
				return xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					nth(0, ir),
					xaAirBlkTerm(blk),
					xaAirBlkAttrs(blk),
				)
			} else {
				return blk
			}
		}()
		return xaAirIpaRetCallerBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			caller,
			callerCaps,
			nth(1, ir),
			nth(2, ir),
			nth(3, ir),
			alCons(nblk, acc),
			alOr(chg, func() any { return nth(4, ir) }),
		)
	}
}

// Applies return-value SROA call-site rewriting to one `-O2` (`loop-opt`) caller.
func xaAirIpaRetCaller(fn any, st any) any {
	if (!alTruthy(xaAirIpaLoopOptP(fn))) {
		return alCons(fn, st)
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		ccaps := func() any {
			c := xaAirFnCaps(fn)
			if numberp(c) {
				return c
			} else {
				return 0
			}
		}()
		used := func() any {
			v := xaAirFnValtbl(fn)
			if mapp(v) {
				return v
			} else {
				return map[any]any{}
			}
		}()
		r := xaAirIpaRetCallerBlks(blocks, 0, nb, fn, ccaps, st, used, 0, nil, nil)
		if alTruthy(nth(2, r)) {
			return alCons(xaAirOptRebuildFn(fn, nth(0, r)), nth(1, r))
		} else {
			return alCons(fn, nth(1, r))
		}
	}
}

// Builds the map of single-shape fresh-aggregate returners across `funcs`.
func xaAirIpaBuildRetInfo(fs any, acc any) any {
	if (fs == nil) {
		return acc
	} else {
		fn := alHead(fs)
		an := xaAirIpaRetAnalyze(fn)
		return xaAirIpaBuildRetInfo(
			alTail(fs),
			func() any { if (an == nil) { return acc }; return alPut(acc, xaAirFnName(fn), an) }(),
		)
	}
}

// Iterates Pass B across all module functions, appending cloned unboxed return helpers.
func xaAirIpaRetSroaLoop(fs any, orig any, st any, acc any, chg any) any {
	if (fs == nil) {
		if (!alTruthy(chg)) {
			return orig
		} else {
			return xaAppendFast(reverse(acc), reverse(nth(5, st)))
		}
	} else {
		fn := alHead(fs)
		r := xaAirIpaRetCaller(fn, st)
		nfn := alHead(r)
		return xaAirIpaRetSroaLoop(
			alTail(fs),
			orig,
			alTail(r),
			alCons(nfn, acc),
			alOr(chg, func() any { return (!(alEq(nfn, fn))) }),
		)
	}
}

// Pass B entry point: specializes fresh-aggregate returners for `-O2` (`loop-opt`) callers.
func xaAirIpaRetSroa(funcs any, dataKinds any) any {
	rinfo := xaAirIpaBuildRetInfo(funcs, map[any]any{})
	if (alLen(rinfo) == 0) {
		return funcs
	} else {
		fm := xaAirSroaFnMap(funcs, map[any]any{})
		st := []any{fm, rinfo, map[any]any{}, 0, 0, nil}
		return xaAirIpaRetSroaLoop(funcs, funcs, st, nil, nil)
	}
}

// The callee map of xa-air-opt-h-inline-build-cands over `new`, given the map `cands` it returned for the same-length,
// same-order `old` list: a pass that keeps a function `eq` keeps its candidacy (callee-ok-p reads only the function and
// `data-kinds`, and no pass changes a signature, so the return map is the same), so only rewritten functions are
// screened again. Returns `cands` itself when no function changed.
func xaAirOptHInlineUpdateCands(old any, new_2 any, dataKinds any, retsMap any, cands any) any {
	if ((old == nil) || (new_2 == nil)) {
		return cands
	} else if alEq(alHead(old), alHead(new_2)) {
		return xaAirOptHInlineUpdateCands(alTail(old), alTail(new_2), dataKinds, retsMap, cands)
	} else {
		fn := alHead(new_2)
		nm := xaAirFnName(fn)
		r := xaAirOptHInlineBuildCandsLoop([]any{fn}, dataKinds, retsMap, map[any]any{})
		nc := func() any {
			if alHas(r, nm) {
				return alPut(cands, nm, alGet(r, nm))
			} else if alHas(cands, nm) {
				return alDel(cands, nm)
			} else {
				return cands
			}
		}()
		return xaAirOptHInlineUpdateCands(alTail(old), alTail(new_2), dataKinds, retsMap, nc)
	}
}

// True when a block of `blocks` from `b` holds a direct `call` to a `cand-map` name other than `self`: the only sites
// xa-air-opt-h-inline-insts can splice, so a caller without one skips the RPO walk and name seeding.
func xaAirOptHInlineHasSiteP(blocks any, b int64, nb int64, candMap any, self any) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(func() any {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirOptHInlineInstsSiteP(insts, 0, alLen(insts), candMap, self)
	}()) {
		return true
	} else {
		return xaAirOptHInlineHasSiteP(blocks, alWrap((b + 1)), nb, candMap, self)
	}
}

// True when an instruction of `insts` from `i` is a direct `call` to a `cand-map` name other than `self`.
func xaAirOptHInlineInstsSiteP(insts any, i int64, n int64, candMap any, self any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		args := xaAirInstArgs(ins)
		if (alEqual(alStr(xaAirInstOp(ins)), "call") &&
			pairp(args) &&
			alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")) &&
			alTruthy(func() any {
				cn := alStr(xaAirVOpArg1(alHead(args)))
				return (alHas(candMap, cn) && (!(alEqual(cn, self))))
			}())) {
			return true
		} else {
			return xaAirOptHInlineInstsSiteP(insts, alWrap((i + 1)), n, candMap, self)
		}
	}
}

// Runtime routines that read only the `f64` payload of their `val` arguments, never their identity.
func xaAirSroaBxRtP(rtn any) any {
	return (alEqual(rtn, "rt_b_f64_add") ||
		alEqual(rtn, "rt_b_f64_sub") ||
		alEqual(rtn, "rt_b_f64_mul") ||
		alEqual(rtn, "rt_b_f64_div") ||
		alEqual(rtn, "rt_b_f64_lt") ||
		alEqual(rtn, "rt_b_f64_gt") ||
		alEqual(rtn, "rt_b_f64_eq") ||
		alEqual(rtn, "rt_b_f64_sqrt") ||
		alEqual(rtn, "rt_b_f64_to_bits") ||
		alEqual(rtn, "rt_b_f64_to_int") ||
		alEqual(rtn, "rt_b_f64_to_str"))
}

// Identity class of an instruction's variable operands: 'value when each is read only for its numeric value or kind,
// 'alias for `h.check` / `h.refine` (whose result is the operand itself), 'load for an `f64` payload read at tagged
// offset 3, 'lane for a packed f64/f32 setter (its lane value stored raw), or nil when an operand may escape.
func xaAirSroaBxUseClass(opstr any, args any) any {
	if (alEqual(opstr, "h.f64.unbox") ||
		alEqual(opstr, "h.is") ||
		alEqual(opstr, "h.null?") ||
		alEqual(opstr, "h.add") ||
		alEqual(opstr, "h.sub") ||
		alEqual(opstr, "h.mul") ||
		alEqual(opstr, "h.div") ||
		alEqual(opstr, "h.lt") ||
		alEqual(opstr, "h.le") ||
		alEqual(opstr, "h.gt") ||
		alEqual(opstr, "h.ge")) {
		return alSym("value")
	} else if (alEqual(opstr, "call.rt") &&
		pairp(args) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")) &&
		alTruthy(xaAirSroaBxRtP(alStr(xaAirVOpArg1(alHead(args)))))) {
		return alSym("value")
	} else if (alEqual(opstr, "call.rt") &&
		(xaListLen(args) == 4) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")) &&
		alTruthy(xaAirOptFsetRtP(alStr(xaAirVOpArg1(alHead(args)))))) {
		return alSym("lane")
	} else if (alEqual(opstr, "h.check") || alEqual(opstr, "h.refine")) {
		return alSym("alias")
	} else if (alEqual(opstr, "l.load") &&
		(xaListLen(args) == 3) &&
		alEqual(xaAirSroaImmType(nth(0, args)), "f64") &&
		alEqual(xaAirSroaImmInt(nth(2, args)), 3)) {
		return alSym("load")
	} else {
		return nil
	}
}

// True when an instruction's single result is a proven `f64`: by its facts, by its defining operation, or as an
// `h.const` of a datum that the module data kinds `dk` (label -> kind, or nil) declare `f64`.
func xaAirSroaBxDefF64P(ins any, opstr any, args any, dk any) any {
	return alOr(
		xaAirOptHFactsSatisfyP(xaAirInstFacts(ins), "f64"),
		func() any {
			return alOr(
				func() any {
					pf := xaAirOptHDefProvenFact(opstr, args)
					return alAnd((!(pf == nil)), func() any { return xaAirOptHFactSatisfyP(pf, "f64") })
				}(),
				func() any {
					return (alEqual(opstr, "h.const") &&
						mapp(dk) &&
						pairp(args) &&
						alEq(xaAirVOpTag(alHead(args)), alSym("imm-data")) &&
						alEqual(alGet(dk, alStr(xaAirVOpArg1(alHead(args)))), "f64"))
				},
			)
		},
	)
}

// True for an op that opens or closes a catch or arena region (the pass leaves such functions alone: values live into a
// handler or across an arena exit keep the representation the region lowering expects).
func xaAirSroaBxRegionOpP(opstr any) any {
	return (alEqual(opstr, "h.catch.enter") ||
		alEqual(opstr, "h.catch.exit") ||
		alEqual(opstr, "h.arena.enter") ||
		alEqual(opstr, "h.arena.exit"))
}

// Adds the parameters whose facts prove `f64` to the set `fs`.
func xaAirSroaBxParamF64s(ps any, fs any) any {
	if (ps == nil) {
		return fs
	} else if (pairp(alTail(alHead(ps))) &&
		pairp(alTail(alTail(alHead(ps)))) &&
		alTruthy(xaAirOptHFactsSatisfyP(nth(2, alHead(ps)), "f64"))) {
		return xaAirSroaBxParamF64s(alTail(ps), alPut(fs, nth(0, alHead(ps)), true))
	} else {
		return xaAirSroaBxParamF64s(alTail(ps), fs)
	}
}

// Adds every parameter of `ps` (a non-entry block's: H-to-L keeps an `f64` join or loop parameter unboxed, while a
// boxed function argument is reloaded) to the raw-available set `ra`.
func xaAirSroaBxParamNames(ps any, ra any) any {
	if (ps == nil) {
		return ra
	} else {
		return xaAirSroaBxParamNames(alTail(ps), alPut(ra, nth(0, alHead(ps)), true))
	}
}

// True when an instruction's result is a value whose raw payload H-to-L keeps in a register wherever it is used: an
// `h.const`, an `h.f64.box`, or a proven `f64` result of an `f64` arithmetic or `f64` / `f32` vector read routine
// (the box producers H-to-L may elide).
func xaAirSroaBxRawDefP(opstr any, args any, f64P any) any {
	return alOr(
		alEqual(opstr, "h.const"),
		func() any {
			return alOr(
				alEqual(opstr, "h.f64.box"),
				func() any {
					return alAnd(
						f64P,
						func() any {
							return alAnd(
								alEqual(opstr, "call.rt"),
								func() any {
									return alAnd(
										pairp(args),
										func() any {
											return alAnd(
												alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")),
												func() any {
													return func() any {
														rtn := alStr(xaAirVOpArg1(alHead(args)))
														return alOr(stringEqAt(rtn, 0, "rt_b_f64"), func() any { return stringEqAt(rtn, 0, "rt_b_f32_vec") })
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
}

// Scan over one block's instructions: `h.f64.box` operands `bx` (box -> raw operand), `h.f64.unbox` operands `ub`, alias
// sources `al` (`h.check` / `h.refine` result -> operand), proven `f64` results `fs`, whether a region op occurs, and
// the raw-available results `ra`. Returns `(bx ub al fs region ra)`.
func xaAirSroaBxScanInsts(insts any, i any, n any, dk any, st any) any {
	if (i >= n) {
		return st
	} else {
		ins := alVecRef(insts, i)
		d0 := xaAirSroaDst1(ins)
		opstr := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		a0 := func() any { if pairp(args) { return xaAirSroaVname(alHead(args)) }; return nil }()
		a1 := func() any { if (pairp(args) && pairp(alTail(args))) { return xaAirSroaVname(nth(1, args)) }; return nil }()
		one := ((!(a0 == nil)) && (alTail(args) == nil))
		rg := alOr(nth(4, st), func() any { return xaAirSroaBxRegionOpP(opstr) })
		f64P := alAnd((!(d0 == nil)), func() any { return xaAirSroaBxDefF64P(ins, opstr, args, dk) })
		return xaAirSroaBxScanInsts(
			insts,
			alWrap((i + 1)),
			n,
			dk,
			func() any {
				if (d0 == nil) {
					return []any{nth(0, st), nth(1, st), nth(2, st), nth(3, st), rg, nth(5, st)}
				} else {
					return []any{
						func() any { if (alTruthy(one) && alEqual(opstr, "h.f64.box")) { return alPut(nth(0, st), d0, a0) }; return nth(0, st) }(),
						func() any { if (alTruthy(one) && alEqual(opstr, "h.f64.unbox")) { return alPut(nth(1, st), d0, a0) }; return nth(1, st) }(),
						func() any {
							if (alEqual(opstr, "h.refine") && (!(a0 == nil))) {
								return alPut(nth(2, st), d0, a0)
							} else if (alEqual(opstr, "h.check") && (!(a1 == nil))) {
								return alPut(nth(2, st), d0, a1)
							} else {
								return nth(2, st)
							}
						}(),
						func() any { if alTruthy(f64P) { return alPut(nth(3, st), d0, true) }; return nth(3, st) }(),
						rg,
						func() any { if alTruthy(xaAirSroaBxRawDefP(opstr, args, f64P)) { return alPut(nth(5, st), d0, true) }; return nth(5, st) }(),
					}
				}
			}(),
		)
	}
}

// Scan over all blocks (a handler block counts as a region). Returns `(bx ub al fs region bps ra)`, `bps` mapping each
// block name to its parameter list.
func xaAirSroaBxScan(blocks any, b any, nb any, dk any, st any, bps any) any {
	if (b >= nb) {
		return []any{nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), bps, nth(5, st)}
	} else {
		blk := alVecRef(blocks, b)
		ps := xaAirBlkParams(blk)
		insts := xaAirBlkInsts(blk)
		st1 := []any{
			nth(0, st),
			nth(1, st),
			nth(2, st),
			xaAirSroaBxParamF64s(ps, nth(3, st)),
			alOr(nth(4, st), func() any { return xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler") }),
			func() any { if (b == 0) { return nth(5, st) }; return xaAirSroaBxParamNames(ps, nth(5, st)) }(),
		}
		return xaAirSroaBxScan(
			blocks,
			alWrap((b + 1)),
			nb,
			dk,
			xaAirSroaBxScanInsts(insts, 0, alLen(insts), dk, st1),
			alPut(bps, xaAirBlkName(blk), ps),
		)
	}
}

// Marks every variable of `ops` (block-reference arguments included) in the set `bad`.
func xaAirSroaBxBadOps(ops any, bad any) any {
	if (ops == nil) {
		return bad
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("var")) {
			return xaAirSroaBxBadOps(alTail(ops), alPut(bad, nth(1, op), true))
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaBxBadOps(xaAppendFast(nth(2, op), alTail(ops)), bad)
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaBxBadOps(alCons(nth(2, op), alTail(ops)), bad)
		} else {
			return xaAirSroaBxBadOps(alTail(ops), bad)
		}
	}
}

// Adds `n` to the dependents of `m` in `deps` (`n` stays value-only only while `m` does).
func xaAirSroaBxDep(deps any, m any, n any) any {
	return alPut(deps, m, alCons(n, alGet(deps, m)))
}

// True when `facts` pin the identity of their value (`unique` or `young`): the verifier requires every edge into such a
// parameter to pass a matching value, so neither the value nor what flows into it may be replaced.
func xaAirSroaBxPinnedP(facts any) any {
	return alOr(xaAirVHasFactP(facts, "unique"), func() any { return xaAirVHasFactP(facts, "young") })
}

// Marks the parameters of `ps` with pinned facts in the set `bad`.
func xaAirSroaBxPinnedParams(ps any, bad any) any {
	if (ps == nil) {
		return bad
	} else if (pairp(alTail(alHead(ps))) &&
		pairp(alTail(alTail(alHead(ps)))) &&
		alTruthy(xaAirSroaBxPinnedP(nth(2, alHead(ps))))) {
		return xaAirSroaBxPinnedParams(alTail(ps), alPut(bad, nth(0, alHead(ps)), true))
	} else {
		return xaAirSroaBxPinnedParams(alTail(ps), bad)
	}
}

// Use scan over one block's instructions. `st` is `(bad . deps)`: `bad` holds the names some use may observe by
// identity (and results with pinned facts), `deps` maps a name to the names that depend on it (alias sources on their
// results).
func xaAirSroaBxUseInsts(insts any, i any, n any, st any) any {
	if (i >= n) {
		return st
	} else {
		ins := alVecRef(insts, i)
		opstr := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		cls := xaAirSroaBxUseClass(opstr, args)
		d0 := xaAirSroaDst1(ins)
		w := func() any {
			if (!(alEq(cls, alSym("alias")))) {
				return nil
			} else if alEqual(opstr, "h.refine") {
				return xaAirSroaVname(alHead(args))
			} else {
				return xaAirSroaVname(nth(1, args))
			}
		}()
		st1 := func() any {
			if (alEq(cls, alSym("value")) || alEq(cls, alSym("load"))) {
				return st
			} else if alEq(cls, alSym("lane")) {
				return alCons(xaAirSroaBxBadOps([]any{nth(1, args), nth(2, args)}, alHead(st)), alTail(st))
			} else if (alEq(cls, alSym("alias")) && (!(d0 == nil)) && (!(w == nil))) {
				return alCons(alHead(st), xaAirSroaBxDep(alTail(st), d0, w))
			} else {
				return alCons(xaAirSroaBxBadOps(args, alHead(st)), alTail(st))
			}
		}()
		return xaAirSroaBxUseInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if ((!(d0 == nil)) && alTruthy(xaAirSroaBxPinnedP(xaAirInstFacts(ins)))) { return alCons(alPut(alHead(st1), d0, true), alTail(st1)) }; return st1 }(),
		)
	}
}

// One edge's arguments against its target's parameters `ps`: a variable argument depends on its parameter, and one
// without a parameter is marked in `bad`.
func xaAirSroaBxUseEdge(args any, ps any, st any) any {
	if (args == nil) {
		return st
	} else {
		an := xaAirSroaVname(alHead(args))
		rest := func() any { if pairp(ps) { return alTail(ps) }; return nil }()
		if (an == nil) {
			return xaAirSroaBxUseEdge(alTail(args), rest, st)
		} else if (!pairp(ps)) {
			return xaAirSroaBxUseEdge(alTail(args), nil, alCons(alPut(alHead(st), an, true), alTail(st)))
		} else {
			return xaAirSroaBxUseEdge(
				alTail(args),
				rest,
				alCons(alHead(st), xaAirSroaBxDep(alTail(st), nth(0, alHead(ps)), an)),
			)
		}
	}
}

// Use scan over a terminator's operands: edge arguments depend on the target parameters (`bps`), every other variable
// operand (a `ret` or tail-call value, a branch condition) is marked in `bad`.
func xaAirSroaBxUseTerm(ops any, bps any, st any) any {
	if (ops == nil) {
		return st
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("var")) {
			return xaAirSroaBxUseTerm(alTail(ops), bps, alCons(alPut(alHead(st), nth(1, op), true), alTail(st)))
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaBxUseTerm(alTail(ops), bps, xaAirSroaBxUseEdge(nth(2, op), alGet(bps, nth(1, op)), st))
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaBxUseTerm(alCons(nth(2, op), alTail(ops)), bps, st)
		} else {
			return xaAirSroaBxUseTerm(alTail(ops), bps, st)
		}
	}
}

// Use scan over all blocks (parameters with pinned facts are bad). Returns `(bad . deps)`.
func xaAirSroaBxUses(blocks any, b any, nb any, bps any, st any) any {
	if (b >= nb) {
		return st
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		st0 := alCons(xaAirSroaBxPinnedParams(xaAirBlkParams(blk), alHead(st)), alTail(st))
		st1 := xaAirSroaBxUseInsts(insts, 0, alLen(insts), st0)
		term := xaAirBlkTerm(blk)
		return xaAirSroaBxUses(
			blocks,
			alWrap((b + 1)),
			nb,
			bps,
			func() any { if (term == nil) { return st1 }; return xaAirSroaBxUseTerm(xaAirTermArgs(term), bps, st1) }(),
		)
	}
}

// Closes `bad` under the dependencies: every dependent of a bad name is bad. `work` queues bad names whose dependents
// are still to visit and `ns` holds the dependents of the name being visited. Linear in the dependency edges.
func xaAirSroaBxClose(work any, ns any, bad any, deps any) any {
	if pairp(ns) {
		if alHas(bad, alHead(ns)) {
			return xaAirSroaBxClose(work, alTail(ns), bad, deps)
		} else {
			return xaAirSroaBxClose(alCons(alHead(ns), work), alTail(ns), alPut(bad, alHead(ns), true), deps)
		}
	} else if (work == nil) {
		return bad
	} else {
		return xaAirSroaBxClose(alTail(work), alGet(deps, alHead(work)), bad, deps)
	}
}

// The names among `ks` that `bad` holds (the seeds of the closure).
func xaAirSroaBxSeeds(ks any, bad any, acc any) any {
	if (ks == nil) {
		return acc
	} else if alHas(bad, alHead(ks)) {
		return xaAirSroaBxSeeds(alTail(ks), bad, alCons(alHead(ks), acc))
	} else {
		return xaAirSroaBxSeeds(alTail(ks), bad, acc)
	}
}

// Source of `w` through `h.check` / `h.refine` aliases (bounded walk).
func xaAirSroaBxRoot(w any, al any, fuel int64) any {
	s := alGet(al, w)
	if ((s == nil) || (fuel <= 0)) {
		return w
	} else {
		return xaAirSroaBxRoot(s, al, alWrap((fuel - 1)))
	}
}

// True when `w` (or the source it aliases) is a proven `f64`.
func xaAirSroaBxProvenP(w any, ctx any) any {
	return ((!(w == nil)) &&
		(alHas(nth(3, ctx), w) || alHas(nth(3, ctx), xaAirSroaBxRoot(w, nth(2, ctx), 16))))
}

// True when the source of `w` is raw-available (`ra`, ctx index 6): reading it in any block costs no reload.
func xaAirSroaBxRawP(w any, ctx any) any {
	return ((!(w == nil)) && alHas(nth(6, ctx), xaAirSroaBxRoot(w, nth(2, ctx), 16)))
}

// Forwarding target of an unbox of `b`: `(raw . x)` when `b` resolves through aliases to a box of a raw value `x` that is
// not itself an unbox result, `(op . w)` when that chain of boxes of unboxes ends at a value `w` the unbox can read
// instead, or nil when `b` is no box. `hit` says a box was already passed.
func xaAirSroaBxChase(b any, ctx any, hit any, fuel int64) any {
	x := alGet(nth(0, ctx), xaAirSroaBxRoot(b, nth(2, ctx), 16))
	if (x == nil) {
		if alTruthy(hit) {
			return alCons(alSym("op"), b)
		} else {
			return nil
		}
	} else if ((fuel <= 0) || (!(alHas(nth(1, ctx), x)))) {
		return alCons(alSym("raw"), x)
	} else {
		return xaAirSroaBxChase(alGet(nth(1, ctx), x), ctx, true, alWrap((fuel - 1)))
	}
}

// Plans the unboxes `us`: one whose box chain ends at a raw value is replaced by that value (`subst`), one whose chain
// ends at a raw-available boxed value reads that value instead (`uop`, unbox -> new operand name). Returns
// `(subst . uop)`.
func xaAirSroaBxPlanUb(us any, ctx any, subst any, uop any) any {
	if (us == nil) {
		return alCons(subst, uop)
	} else {
		f := xaAirSroaBxChase(alGet(nth(1, ctx), alHead(us)), ctx, nil, 16)
		return xaAirSroaBxPlanUb(
			alTail(us),
			ctx,
			func() any { if (pairp(f) && alEq(alHead(f), alSym("raw"))) { return alPut(subst, alHead(us), []any{alSym("var"), alTail(f)}) }; return subst }(),
			func() any { if (pairp(f) && alEq(alHead(f), alSym("op")) && alTruthy(xaAirSroaBxRawP(alTail(f), ctx))) { return alPut(uop, alHead(us), alTail(f)) }; return uop }(),
		)
	}
}

// Replaces each value-only box of `bs` that re-boxes the unbox of a proven, raw-available `f64` value by that value.
func xaAirSroaBxPlanBx(bs any, ctx any, bad any, subst any) any {
	if (bs == nil) {
		return subst
	} else {
		w := alGet(nth(1, ctx), alGet(nth(0, ctx), alHead(bs)))
		return xaAirSroaBxPlanBx(
			alTail(bs),
			ctx,
			bad,
			func() any {
				if ((!(w == nil)) &&
					(!(alHas(bad, alHead(bs)))) &&
					alTruthy(xaAirSroaBxProvenP(w, ctx)) &&
					alTruthy(xaAirSroaBxRawP(w, ctx))) {
					return alPut(subst, alHead(bs), []any{alSym("var"), w})
				} else {
					return subst
				}
			}(),
		)
	}
}

// Maps every name of `path` to the operand `op` in `out`.
func xaAirSroaBxFlatPut(path any, op any, out any) any {
	if (path == nil) {
		return out
	} else {
		return xaAirSroaBxFlatPut(alTail(path), op, alPut(out, alHead(path), op))
	}
}

// Follows the substitution chain from name `k` (`path` holds the names walked) to its first operand that is not
// substituted, or to a name `out` already resolved, and maps the whole path there (`fuel` bounds the walk).
func xaAirSroaBxFlatOne(k any, subst any, out any, path any, fuel int64) any {
	op := alGet(subst, k)
	nm := xaAirSroaVname(op)
	if alHas(out, k) {
		return xaAirSroaBxFlatPut(path, alGet(out, k), out)
	} else if ((nm == nil) || (!(alHas(subst, nm))) || (fuel <= 0)) {
		return xaAirSroaBxFlatPut(alCons(k, path), op, out)
	} else {
		return xaAirSroaBxFlatOne(nm, subst, out, alCons(k, path), alWrap((fuel - 1)))
	}
}

// `subst` with every chain resolved to its final operand (SSA keeps the chains acyclic), so each rewrite and use count
// reads one step however long a chain of re-boxes is. Linear in the substituted names.
func xaAirSroaBxFlatten(ks any, subst any, out any) any {
	if (ks == nil) {
		return out
	} else {
		return xaAirSroaBxFlatten(
			alTail(ks),
			subst,
			xaAirSroaBxFlatOne(alHead(ks), subst, out, nil, alLen(subst)),
		)
	}
}

// Collects base variable names of `f64` payload loads (`l.load (type f64) base (i 3)`) in `insts` from `i`.
func xaAirSroaBxLoadsInsts(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		args := xaAirInstArgs(ins)
		bn := func() any { if alEq(xaAirSroaBxUseClass(alStr(xaAirInstOp(ins)), args), alSym("load")) { return xaAirSroaVname(nth(1, args)) }; return nil }()
		return xaAirSroaBxLoadsInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if (bn == nil) { return acc }; return alCons(bn, acc) }(),
		)
	}
}

// Collects base variable names of all `f64` payload loads across `blocks` from `b` to `nb`.
func xaAirSroaBxLoads(blocks any, b any, nb any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirSroaBxLoads(
			blocks,
			alWrap((b + 1)),
			nb,
			xaAirSroaBxLoadsInsts(insts, 0, alLen(insts), acc),
		)
	}
}

// True when verifier kind/tag facts `(kf, tf)` permit an 8-byte `f64` payload load at tagged offset 3 on a `val` base,
// matching `xa-air-v-offset-window` and `xa-air-v-check-const-offset`.
func xaAirSroaBxWinOkP(kf any, tf any) any {
	if (kf == nil) {
		return true
	} else {
		ki := xaAirKindInfo(alTail(kf))
		if (ki == nil) {
			return true
		} else {
			tg := func() any { if (tf == nil) { return nil }; return alTail(tf) }()
			return (((!numberp(tg)) || (tg == nth(1, ki))) &&
				(nth(2, ki) <= 3) &&
				((!(nth(4, ki) == nil)) || (11 <= alWrap((nth(3, ki) + 8)))))
		}
	}
}

// Walks `cur`'s `h.refine` chain under flattened substitution `subst` (up to 64 steps, cycle-guarded), matching
// `xa-air-v-chain-get-fact-loop` for both `"kind"` (`kf`) and `"tag"` (`tf`), and recording every substituted box name
// crossed in `crossed` (deepest first). Returns `(kf tf crossed)`.
func xaAirSroaBxWalk(cur any, vt any, blocks any, subst any, kf any, tf any, crossed any, vis any, steps any) any {
	if ((cur == nil) || (steps >= 64) || alTruthy(xaSbHasP(cur, vis))) {
		return []any{kf, tf, crossed}
	} else {
		vf := xaAirVValFacts(cur, vt)
		kf1 := func() any { if (kf == nil) { return xaAirVGetFact(vf, "kind") }; return kf }()
		tf1 := func() any { if (tf == nil) { return xaAirVGetFact(vf, "tag") }; return tf }()
		if ((!(kf1 == nil)) && (!(tf1 == nil))) {
			return []any{kf1, tf1, crossed}
		} else {
			ri := xaAirVRefineInfo(cur, vt, blocks)
			if (ri == nil) {
				ve := func() any { if (kf1 == nil) { return xaAirVValEntry(cur, vt) }; return nil }()
				return []any{
					func() any { if ((!(ve == nil)) && alEqual(alStr(nth(5, ve)), "h.f64.box")) { return alCons(true, "f64") }; return kf1 }(),
					tf1,
					crossed,
				}
			} else {
				rf := alTail(ri)
				rfs := func() any { if (rf == nil) { return nil }; return []any{rf} }()
				kf2 := func() any { if ((kf1 == nil) && (!(rfs == nil))) { return xaAirVGetFact(rfs, "kind") }; return kf1 }()
				tf2 := func() any { if ((tf1 == nil) && (!(rfs == nil))) { return xaAirVGetFact(rfs, "tag") }; return tf1 }()
				if ((!(kf2 == nil)) && (!(tf2 == nil))) {
					return []any{kf2, tf2, crossed}
				} else {
					p := alHead(ri)
					hit := ((!(p == nil)) && alHas(subst, p))
					nxt := func() any { if alTruthy(hit) { return xaAirSroaVname(alGet(subst, p)) }; return p }()
					cr1 := func() any { if alTruthy(hit) { return alCons(p, crossed) }; return crossed }()
					return xaAirSroaBxWalk(
						nxt,
						vt,
						blocks,
						subst,
						kf2,
						tf2,
						cr1,
						xaSbPut(cur, true, vis),
						alWrap((steps + 1)),
					)
				}
			}
		}
	}
}

// Checks every payload load base in `lds` under flattened `subst`; drops the deepest crossed box from `subst0` for each
// load whose rewritten offset window fails. Returns `(subst0 . changed-p)`.
func xaAirSroaBxCheckLoads(lds any, vt any, blocks any, subst any, subst0 any, chg any) any {
	if (lds == nil) {
		return alCons(subst0, chg)
	} else {
		bn := alHead(lds)
		hit := alHas(subst, bn)
		cur := func() any { if alTruthy(hit) { return xaAirSroaVname(alGet(subst, bn)) }; return bn }()
		cr0 := func() any { if alTruthy(hit) { return []any{bn} }; return nil }()
		res := xaAirSroaBxWalk(cur, vt, blocks, subst, nil, nil, cr0, map[any]any{}, 0)
		cr := nth(2, res)
		if (pairp(cr) && (!(alTruthy(xaAirSroaBxWinOkP(nth(0, res), nth(1, res)))))) {
			return xaAirSroaBxCheckLoads(alTail(lds), vt, blocks, subst, alDel(subst0, alHead(cr)), true)
		} else {
			return xaAirSroaBxCheckLoads(alTail(lds), vt, blocks, subst, subst0, chg)
		}
	}
}

// Iteratively flattens `subst0` and drops any box forwarding whose rewritten payload-load offset window breaks
// `xa-air-v-check-const-offset`, until every payload load verifies or no offending box substitution remains.
func xaAirSroaBxPruneLoop(lds any, vt any, blocks any, subst0 any) any {
	subst := xaAirSroaBxFlatten(mapKeys(subst0), subst0, map[any]any{})
	chk := xaAirSroaBxCheckLoads(lds, vt, blocks, subst, subst0, nil)
	if alTruthy(alTail(chk)) {
		return xaAirSroaBxPruneLoop(lds, vt, blocks, alHead(chk))
	} else {
		return subst
	}
}

// Flattens `subst0` and prunes box forwardings that would violate a payload load's verifier offset window (including
// through `h.refine` chains). Functions without `f64` payload loads skip the walk and return the flattened plan directly.
func xaAirSroaBxPruneLoads(blocks any, nb any, vt any, subst0 any) any {
	if ((alLen(subst0) == 0) || (!mapp(vt))) {
		return xaAirSroaBxFlatten(mapKeys(subst0), subst0, map[any]any{})
	} else {
		lds := xaAirSroaBxLoads(blocks, 0, nb, nil)
		if (lds == nil) {
			return xaAirSroaBxFlatten(mapKeys(subst0), subst0, map[any]any{})
		} else {
			return xaAirSroaBxPruneLoop(lds, vt, blocks, subst0)
		}
	}
}

// Remaining use count of `nm` in `cnt` (0 when absent).
func xaAirSroaBxNuse(nm any, cnt any) any {
	c := alGet(cnt, nm)
	if (c == nil) {
		return 0
	} else {
		return c
	}
}

// Adds one use to `cnt` for the substituted name of each variable of `ops` (block-reference arguments included).
func xaAirSroaBxCountOps(ops any, subst any, cnt any) any {
	if (ops == nil) {
		return cnt
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("var")) {
			nm := xaAirSroaVname(xaAirSroaResolve(op, subst, 64))
			return xaAirSroaBxCountOps(
				alTail(ops),
				subst,
				func() any { if (nm == nil) { return cnt }; return alPut(cnt, nm, alWrap((xaAirSroaBxNuse(nm, cnt) + 1))) }(),
			)
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaBxCountOps(xaAppendFast(nth(2, op), alTail(ops)), subst, cnt)
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaBxCountOps(alCons(nth(2, op), alTail(ops)), subst, cnt)
		} else {
			return xaAirSroaBxCountOps(alTail(ops), subst, cnt)
		}
	}
}

// Operands an instruction reads after the rewrite (before substitution): a re-targeted unbox (`uop`, ctx index 5)
// reads its new operand.
func xaAirSroaBxInstArgs(ins any, d0 any, ctx any) any {
	w := func() any { if (d0 == nil) { return nil }; return alGet(nth(5, ctx), d0) }()
	if (w == nil) {
		return xaAirInstArgs(ins)
	} else {
		return []any{[]any{alSym("var"), w}}
	}
}

// Use counts after substitution over one block's surviving instructions (`dd` holds the deleted results).
func xaAirSroaBxCountInsts(insts any, i any, n any, ctx any, subst any, dd any, cnt any) any {
	if (i >= n) {
		return cnt
	} else {
		ins := alVecRef(insts, i)
		d0 := xaAirSroaDst1(ins)
		return xaAirSroaBxCountInsts(
			insts,
			alWrap((i + 1)),
			n,
			ctx,
			subst,
			dd,
			func() any { if ((!(d0 == nil)) && alHas(dd, d0)) { return cnt }; return xaAirSroaBxCountOps(xaAirSroaBxInstArgs(ins, d0, ctx), subst, cnt) }(),
		)
	}
}

// Use counts after substitution over all blocks, terminators included.
func xaAirSroaBxCount(blocks any, b any, nb any, ctx any, subst any, dd any, cnt any) any {
	if (b >= nb) {
		return cnt
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		c1 := xaAirSroaBxCountInsts(insts, 0, alLen(insts), ctx, subst, dd, cnt)
		term := xaAirBlkTerm(blk)
		return xaAirSroaBxCount(
			blocks,
			alWrap((b + 1)),
			nb,
			ctx,
			subst,
			dd,
			func() any { if (term == nil) { return c1 }; return xaAirSroaBxCountOps(xaAirTermArgs(term), subst, c1) }(),
		)
	}
}

// Substituted operand name of a box or unbox `nm` after the rewrite.
func xaAirSroaBxSrc(nm any, ctx any, subst any) any {
	s := func() any {
		if alHas(nth(0, ctx), nm) {
			return alGet(nth(0, ctx), nm)
		} else if alHas(nth(5, ctx), nm) {
			return alGet(nth(5, ctx), nm)
		} else {
			return alGet(nth(1, ctx), nm)
		}
	}()
	if (s == nil) {
		return nil
	} else {
		return xaAirSroaVname(xaAirSroaResolve([]any{alSym("var"), s}, subst, 64))
	}
}

// True when `nm` is a box, or an unbox of a proven `f64` value (it cannot trap), that is not yet deleted.
func xaAirSroaBxDeletableP(nm any, ctx any, subst any, dd any) any {
	return alAnd(
		(!(nm == nil)),
		func() any {
			return alAnd(
				(!(alHas(dd, nm))),
				func() any {
					return alOr(
						alHas(nth(0, ctx), nm),
						func() any {
							return alAnd(
								alHas(nth(1, ctx), nm),
								func() any {
									return xaAirSroaBxProvenP(xaAirSroaBxSrc(nm, ctx, subst), ctx)
								},
							)
						},
					)
				},
			)
		},
	)
}

// The names among `ks` that are deletable and have no uses left in `cnt`.
func xaAirSroaBxDeadSeeds(ks any, ctx any, subst any, dd any, cnt any, acc any) any {
	if (ks == nil) {
		return acc
	} else if ((xaAirSroaBxNuse(alHead(ks), cnt) == 0) &&
		alTruthy(xaAirSroaBxDeletableP(alHead(ks), ctx, subst, dd))) {
		return xaAirSroaBxDeadSeeds(alTail(ks), ctx, subst, dd, cnt, alCons(alHead(ks), acc))
	} else {
		return xaAirSroaBxDeadSeeds(alTail(ks), ctx, subst, dd, cnt, acc)
	}
}

// Deletes the dead boxes and unboxes queued in `work`, releasing one use of each operand and queueing an operand that
// is left deletable and unused. Returns the deleted set.
func xaAirSroaBxDead(work any, ctx any, subst any, dd any, cnt any) any {
	if (work == nil) {
		return dd
	} else if alHas(dd, alHead(work)) {
		return xaAirSroaBxDead(alTail(work), ctx, subst, dd, cnt)
	} else {
		nm := alHead(work)
		dd1 := alPut(dd, nm, true)
		s := xaAirSroaBxSrc(nm, ctx, subst)
		c1 := func() any { if (s == nil) { return 0 }; return alWrap((xaAirSroaBxNuse(s, cnt) - 1)) }()
		return xaAirSroaBxDead(
			func() any { if ((c1 == 0) && (!(s == nil)) && alTruthy(xaAirSroaBxDeletableP(s, ctx, subst, dd1))) { return alCons(s, alTail(work)) }; return alTail(work) }(),
			ctx,
			subst,
			dd1,
			func() any { if (s == nil) { return cnt }; return alPut(cnt, s, func() any { if (c1 < 0) { return 0 }; return c1 }()) }(),
		)
	}
}

// The deleted set: every substituted name, then the boxes and unboxes left without uses.
func xaAirSroaBxDels(blocks any, nb any, ctx any, subst any) any {
	del0 := xaAirSroaBxFlatPut(mapKeys(subst), true, map[any]any{})
	cnt := xaAirSroaBxCount(blocks, 0, nb, ctx, subst, del0, map[any]any{})
	ks := xaAppendFast(mapKeys(nth(0, ctx)), mapKeys(nth(1, ctx)))
	return xaAirSroaBxDead(xaAirSroaBxDeadSeeds(ks, ctx, subst, del0, cnt, nil), ctx, subst, del0, cnt)
}

// Rewrites one block's instructions: deleted results are dropped, every operand is substituted under the plan `tb`
// (`xa-air-sroa-subst-ops`), and a re-targeted unbox reads its new operand without the `k0` attribute of the old one.
func xaAirSroaBxRwInsts(insts any, i any, n any, ctx any, tb any, dd any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(insts, i)
		d0 := xaAirSroaDst1(ins)
		re := ((!(d0 == nil)) && alHas(nth(5, ctx), d0))
		return xaAirSroaBxRwInsts(
			insts,
			alWrap((i + 1)),
			n,
			ctx,
			tb,
			dd,
			func() any {
				if ((!(d0 == nil)) && alHas(dd, d0)) {
					return acc
				} else {
					return alCons(xaAirMkInst(
						xaAirInstDsts(ins),
						xaAirInstOp(ins),
						xaAirSroaSubstOps(xaAirSroaBxInstArgs(ins, d0, ctx), tb, nil),
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						func() any { if alTruthy(re) { return xaAirOptAttrsDel(xaAirInstAttrs(ins), "k0") }; return xaAirInstAttrs(ins) }(),
					), acc)
				}
			}(),
		)
	}
}

// Rewrites every block under the plan `tb`.
func xaAirSroaBxRwBlocks(blocks any, b any, nb any, ctx any, tb any, dd any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		nterm := func() any {
			if (term == nil) {
				return term
			} else {
				return xaAirMkTerm(
					xaAirTermOp(term),
					xaAirSroaSubstOps(xaAirTermArgs(term), tb, nil),
					xaAirTermSrc(term),
					xaAirTermAttrs(term),
				)
			}
		}()
		return xaAirSroaBxRwBlocks(
			blocks,
			alWrap((b + 1)),
			nb,
			ctx,
			tb,
			dd,
			alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				xaAirSroaBxRwInsts(insts, 0, alLen(insts), ctx, tb, dd, nil),
				nterm,
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Plans and applies the forwarding to a function whose scan `sc` found boxes and no region; `ctx` is
// `(bx ub al fs bps uop ra)`, `fs` also holding each reachable join or loop parameter every reachable edge feeds a
// proven `f64` (xa-air-opt-edge-fed-params). Prunes any box forwarding whose rewritten `f64` payload load (including
// through `h.refine` chains) would break `xa-air-v-check-const-offset`. Returns `fn` itself when nothing changes.
func xaAirSroaBxApply(fn any, blocks any, nb any, sc any) any {
	us := xaAirSroaBxUses(blocks, 0, nb, nth(5, sc), alCons(map[any]any{}, map[any]any{}))
	bad := xaAirSroaBxClose(
		xaAirSroaBxSeeds(mapKeys(alTail(us)), alHead(us), nil),
		nil,
		alHead(us),
		alTail(us),
	)
	fs := xaAirOptEdgeFedParams(blocks, nb, nth(5, sc), nth(3, sc))
	ctx0 := []any{nth(0, sc), nth(1, sc), nth(2, sc), fs, nth(5, sc), map[any]any{}, nth(6, sc)}
	pu := xaAirSroaBxPlanUb(mapKeys(nth(1, sc)), ctx0, map[any]any{}, map[any]any{})
	ctx := []any{nth(0, sc), nth(1, sc), nth(2, sc), fs, nth(5, sc), alTail(pu), nth(6, sc)}
	subst0 := xaAirSroaBxPlanBx(mapKeys(nth(0, sc)), ctx, bad, alHead(pu))
	subst := xaAirSroaBxPruneLoads(blocks, nb, xaAirFnValtbl(fn), subst0)
	dd := xaAirSroaBxDels(blocks, nb, ctx, subst)
	if ((alLen(dd) == 0) && (alLen(alTail(pu)) == 0)) {
		return fn
	} else {
		return xaAirOptRebuildFn(
			fn,
			xaAirSroaBxRwBlocks(
				blocks,
				0,
				nb,
				ctx,
				[]any{map[any]any{}, subst, map[any]any{}, map[any]any{}, map[any]any{}, nil},
				dd,
				nil,
			),
		)
	}
}

// True when an instruction of `insts` from `i` is an `h.f64.box`.
func xaAirSroaBxHasBoxInsts(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alEqual(alStr(xaAirInstOp(alVecRef(insts, i))), "h.f64.box") {
		return true
	} else {
		return xaAirSroaBxHasBoxInsts(insts, alWrap((i + 1)), n)
	}
}

// True when a block of `blocks` from `b` holds an `h.f64.box` (the allocation-free gate in front of the scan).
func xaAirSroaBxHasBoxP(blocks any, b any, nb any) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(func() any {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirSroaBxHasBoxInsts(insts, 0, alLen(insts))
	}()) {
		return true
	} else {
		return xaAirSroaBxHasBoxP(blocks, alWrap((b + 1)), nb)
	}
}

// f64 box forwarding over one function, with module data kinds `dk` (label -> kind, or nil). Returns `fn` itself when
// it has no box, has a catch or arena region or a handler block, or nothing changes.
func xaAirSroaBxFn(fn any, dk any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if (!(alTruthy(xaAirSroaBxHasBoxP(blocks, 0, nb)))) {
		return fn
	} else {
		sc := xaAirSroaBxScan(
			blocks,
			0,
			nb,
			dk,
			[]any{map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}, nil, map[any]any{}},
			map[any]any{},
		)
		if ((alLen(nth(0, sc)) == 0) || alTruthy(nth(4, sc))) {
			return fn
		} else {
			return xaAirSroaBxApply(fn, blocks, nb, sc)
		}
	}
}

// Self-test IR fixture part 1: looping HOF called with a capturing lambda (specialized), a zero-capture
// function (specialized), a non-`loop-opt` caller (untouched), and a wrong-arity HOF (untouched).
func xaAirIpaStSrcA() any {
	lo := "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
	nolo := "    (attrs (effects read write alloc move hp trap div))\n"
	return alCat("  (func hof_loop ((f val) (n i64) (acc val)) -> (val)\n", lo, "    (block entry ((f val) (n i64) (acc val))\n      (jump hd f (i 0) acc))\n", "    (block hd ((fp val) (i i64) (a val))\n      (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n      (br c bd ex))\n", "    (block bd ()\n      (= (iv val) (l.fix.word i))\n", "      (= (r val) (call.rt (sym rt_b_funcall) fp a iv))\n", "      (= (i1 i64) (l.add i (i 1)))\n      (jump hd fp i1 r))\n", "    (block ex ()\n      (ret a)))\n", "  (func hof_bad_arity ((f val) (a val)) -> (val)\n", lo, "    (block entry ((f val) (a val))\n      (= (r val) (call.rt (sym rt_b_funcall) f a a))\n      (ret r)))\n", "  (func lam_cap ((a val) (x val)) -> (val)\n    (attrs (effects read trap))\n", "    (block entry ((a val) (x val))\n      (= (s val) (l.clo.self))\n", "      (= (k val) (l.load (type val) s (i 36)))\n      (= (m val) (h.fx.mul x k))\n", "      (= (y val) (h.fx.add a m))\n      (ret y)))\n", "  (func fn_add ((a val) (x val)) -> (val)\n    (attrs (effects trap))\n", "    (block entry ((a val) (x val))\n      (= (y val) (h.fx.add a x))\n      (ret y)))\n", "  (func fn_one ((a val)) -> (val)\n    (attrs (effects trap))\n", "    (block entry ((a val))\n      (ret a)))\n", "  (func call_hof_cap ((n i64) (k val)) -> (val)\n", lo, "    (block entry ((n i64) (k val))\n      (= (c val) (h.clo.new (sym lam_cap) k))\n", "      (= (z val) (h.const (i 0)))\n      (tailcall (sym hof_loop) c n z)))\n", "  (func call_hof_fn ((n i64)) -> (val)\n", lo, "    (block entry ((n i64))\n      (= (c val) (h.clo.new (sym fn_add)))\n", "      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym hof_loop) c n z))\n      (ret r)))\n", "  (func call_hof_noattr ((n i64)) -> (val)\n", nolo, "    (block entry ((n i64))\n      (= (c val) (h.clo.new (sym fn_add)))\n", "      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym hof_loop) c n z))\n      (ret r)))\n", "  (func call_hof_arity ((a val)) -> (val)\n", lo, "    (block entry ((a val))\n      (= (c val) (h.clo.new (sym fn_one)))\n", "      (= (r val) (call (sym hof_bad_arity) c a))\n      (ret r)))\n")
}

// Self-test IR fixture part 2: cyclic fresh-aggregate returners (raw-i64-struct and pair), a mixed-shape
// returner (kept), a `-O2` loop consumer (0 alloc after SROA), an escaping caller (kept), and non-`loop-opt` (kept).
func xaAirIpaStSrcB() any {
	lo := "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
	nolo := "    (attrs (effects read write alloc move hp trap div))\n"
	return alCat("  (func mk_pt_loop ((a i64) (b i64)) -> (val)\n", lo, "    (block entry ((a i64) (b i64))\n      (jump lp a b (i 2)))\n", "    (block lp ((x i64) (y i64) (k i64))\n      (attrs loop-header)\n", "      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (x1 i64) (l.add x (i 1)))\n      (= (y1 i64) (l.add y (i 2)))\n", "      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y1 k1))\n", "    (block dn ()\n      (= (s val) (h.const (sym __struct_pt)))\n", "      (= (p ptr) (l.alloc (i 32) (i 8344)))\n      (l.store (type val) p (i 8) s)\n", "      (l.store (type i64) p (i 16) x)\n      (l.store (type i64) p (i 24) y)\n", "      (= (r val) (l.tag p (i 5)))\n      (ret r)))\n", "  (func mk_pair_loop ((a val) (b val)) -> (val)\n", lo, "    (block entry ((a val) (b val))\n      (jump lp a b (i 1)))\n", "    (block lp ((x val) (y val) (k i64))\n      (attrs loop-header)\n", "      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp y x k1))\n", "    (block dn ()\n      (= (c val) (h.cons x y))\n      (ret c)))\n", "  (func mk_mixed ((f b1) (a val) (b val)) -> (val)\n", lo, "    (block entry ((f b1) (a val) (b val))\n      (br f t1 t2))\n", "    (block t1 ()\n      (= (c val) (h.cons a b))\n      (ret c))\n", "    (block t2 ()\n      (= (v val) (h.vec.new a b))\n      (ret v)))\n", "  (func use_pt ((a i64) (b i64)) -> (val)\n", lo, "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n", "      (= (x i64) (l.load (type i64) r (i 11)))\n      (= (y i64) (l.load (type i64) r (i 19)))\n", "      (= (z i64) (l.add x y))\n      (= (zv val) (l.fix.word z))\n      (ret zv)))\n", "  (func use_pair ((a val) (b val)) -> (val)\n", lo, "    (block entry ((a val) (b val))\n      (= (r val) (call (sym mk_pair_loop) a b))\n", "      (= (x val) (h.car r))\n      (ret x)))\n", "  (func use_pt_esc ((a i64) (b i64)) -> (val)\n", lo, "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n      (ret r)))\n", "  (func use_pt_noattr ((a i64) (b i64)) -> (val)\n", nolo, "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n", "      (= (x i64) (l.load (type i64) r (i 11)))\n      (= (xv val) (l.fix.word x))\n      (ret xv)))\n", "  (func use_mixed ((f b1) (a val) (b val)) -> (val)\n", lo, "    (block entry ((f b1) (a val) (b val))\n      (= (r val) (call (sym mk_mixed) f a b))\n      (ret r))))\n")
}

// Runs the IPA self-test: checks HOF specialization, return-value SROA, gating, arity safety, `ipa-owner`,
// mode-attr propagation (`no-loop-vec`, `acr-preempt`), `bmask` stripping, and AIR verifier.
// Returns nil on success or a list of failing check names.
func xaAirIpaSelftest() any {
	pr := xaAirParseStr(alCat("(air-module st_ipa\n", alCat(xaAirIpaStSrcA(), xaAirIpaStSrcB())))
	if alTruthy(xaAirErrP(pr)) {
		return []any{alCat("ipa-parse: ", alStr(alTail(pr)))}
	} else {
		m0 := alTail(pr)
		f1 := xaAirIpaSpecHof(xaAirModFuncs(m0), map[any]any{})
		f2 := xaAirIpaRetSroa(f1, map[any]any{})
		f3 := xaAirSroaStMap(f2, nil)
		m := xaAirMkMod(xaAirModName(m0), xaAirModData(m0), f3, xaAirModAttrs(m0))
		v0 := xaAirVerifyMod(m0)
		v1 := xaAirVerifyMod(m)
		h1 := xaAirOptLicmStFindFn(m, "__ipa_hof_1")
		l0 := xaAirOptLicmStFindFn(m, "__ipa_lam_0")
		r0 := xaAirOptLicmStFindFn(m, "__ipa_ret_0")
		ma := xaAirIpaCloneAttrs([]any{"entry"}, []any{"loop-opt", "no-loop-vec", "acr-preempt"}, "orig_fn")
		bm := xaAirIpaDropBmask([]any{[]any{"bmask", 3}, []any{"pure", true}}, nil)
		return xaAirOptLicmStFails(
			[]any{
				xaAirOptLicmStCheck((!(alHead(v0) == nil)), "ipa-fixture-verify"),
				xaAirOptLicmStCheck((!(alHead(v1) == nil)), "ipa-out-verify"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "call_hof_cap", "h.clo.new") == 0), "ipa-hof-cap-clo-gone"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "call_hof_fn", "h.clo.new") == 0), "ipa-hof-fn-clo-gone"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "__ipa_hof_1", "call.rt") == 0), "ipa-hof-spec1-direct"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "__ipa_hof_2", "call.rt") == 0), "ipa-hof-spec2-direct"),
				xaAirOptLicmStCheck(
					(xaAirSroaStN(m, "call_hof_noattr", "h.clo.new") == 1),
					"ipa-hof-noattr-kept",
				),
				xaAirOptLicmStCheck(
					(xaAirSroaStN(m, "call_hof_arity", "h.clo.new") == 1),
					"ipa-hof-wrong-arity-kept",
				),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(m, "use_pt", "l.alloc") == 0) &&
						(xaAirSroaStN(m, "__ipa_ret_0", "l.alloc") == 0)),
					"ipa-ret-pt-zero-alloc",
				),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(m, "use_pair", "h.cons") == 0) &&
						(xaAirSroaStN(m, "__ipa_ret_1", "h.cons") == 0)),
					"ipa-ret-pair-zero-alloc",
				),
				xaAirOptLicmStCheck(
					(xaAirSroaStN(m, "use_pt_esc", "l.alloc") == 0),
					"ipa-ret-esc-not-rewritten",
				),
				xaAirOptLicmStCheck(
					alEq(xaAirOptLicmStFindFn(m, "use_pt_noattr"), xaAirOptLicmStFindFn(m0, "use_pt_noattr")),
					"ipa-ret-noattr-untouched",
				),
				xaAirOptLicmStCheck((xaAirOptLicmStFindFn(m, "__ipa_ret_2") == nil), "ipa-ret-mixed-not-cloned"),
				xaAirOptLicmStCheck(
					((!(h1 == nil)) &&
						alEqual(xaAirVGetAttr(xaAirFnAttrs(h1), "ipa-owner"), alCons(true, "hof_loop")) &&
						(!(l0 == nil)) &&
						alEqual(xaAirVGetAttr(xaAirFnAttrs(l0), "ipa-owner"), alCons(true, "lam_cap")) &&
						(!(r0 == nil)) &&
						alEqual(xaAirVGetAttr(xaAirFnAttrs(r0), "ipa-owner"), alCons(true, "mk_pt_loop"))),
					"ipa-owner-attrs",
				),
				xaAirOptLicmStCheck(
					alAnd(
						xaAirOptLicmTagP(ma, "loop-opt"),
						func() any {
							return alAnd(
								xaAirOptLicmTagP(ma, "no-loop-vec"),
								func() any {
									return alAnd(
										xaAirOptLicmTagP(ma, "acr-preempt"),
										func() any {
											return ((!(alTruthy(xaAirOptLicmTagP(ma, "entry")))) &&
												alEqual(xaAirVGetAttr(ma, "ipa-owner"), alCons(true, "orig_fn")))
										},
									)
								},
							)
						},
					),
					"ipa-clone-mode-attrs",
				),
				xaAirOptLicmStCheck(
					((xaAirVGetAttr(bm, "bmask") == nil) && (!(xaAirVGetAttr(bm, "pure") == nil))),
					"ipa-drop-bmask",
				),
			},
			nil,
		)
	}
}

// Blocks of `rpo` (in order) passing the cheap tests both sandbox peelings (try-split-loop / -hdr) require: non-entry,
// `sb == nil` entry state, >= 2 non-handler preds mixing `sb` states (pred-sb-mix), <= 8 insts ending in `br`. Both
// skip every other block, so walking only these finds the same first match without per-block name-clash scans.
func xaAirOptLSbposSplitCands(rpo any, blocks any, preds any, inM any, outM any, blkidx any, info any, acc any) any {
	if (rpo == nil) {
		return reverse(acc)
	} else {
		b := alHead(rpo)
		st := alGet(inM, b)
		ps := alGet(preds, b)
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		ok := ((!(b == 0)) &&
			(!(st == nil)) &&
			(!(alTruthy(nth(0, st)))) &&
			(!(alEq(ps, alSym("handler")))) &&
			pairp(ps) &&
			pairp(alTail(ps)) &&
			(alLen(xaAirBlkInsts(blk)) <= 8) &&
			(!(term == nil)) &&
			alEqual(alStr(xaAirTermOp(term)), "br") &&
			(!(xaAirOptLSbposPredSbMix(ps, b, blocks, outM, blkidx, info, nil, nil) == nil)))
		return xaAirOptLSbposSplitCands(
			alTail(rpo),
			blocks,
			preds,
			inM,
			outM,
			blkidx,
			info,
			func() any { if alTruthy(ok) { return alCons(b, acc) }; return acc }(),
		)
	}
}

