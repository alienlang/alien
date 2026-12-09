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

// Scans the instructions between `alloc-idx+1` and `tag-idx-1` for the stores of raw struct `pnm` whose `nf` fields
// have type `fty`. Returns `(sym-name slots-map del-map store-cnt)` or nil on any other use.
func xaAirIpaScanRawStores(insts any, i int64, end int64, pnm any, nf int64, fty any, fn any, symNm any, slots any, dels any, scnt int64) any {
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
			return xaAirIpaScanRawStores(insts, alWrap((i + 1)), end, pnm, nf, fty, fn, symNm, slots, dels, scnt)
		} else if (!(alEqual(op, "l.store") &&
			(xaListLen(args) == 4) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(1, args)), pnm) &&
			(!(alTruthy(xaAirIpaOpsRefP([]any{nth(3, args)}, alPut(map[any]any{}, pnm, true))))))) {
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
						fty,
						fn,
						sn,
						slots,
						alPut(dels, i, true),
						alWrap((scnt + 1)),
					)
				}
			} else if (alEqual(sty, fty) && (!(off == nil)) && (off >= 16) && (alMod(alWrap((off - 16)), 8) == 0)) {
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
						fty,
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

// Recognizes a fresh raw `i64` (header subtag 152) or `f64` (120) struct of 1..4 fields tagged at `tag-idx` of
// `insts`, returning the site record `('raw fops fty (size hdr sym) nil dels)` or nil.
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
			sub := func() any { if (hdr == nil) { return -1 }; return (hdr & 255) }()
			fty := func() any {
				if (sub == 152) {
					return "i64"
				} else if (sub == 120) {
					return "f64"
				} else {
					return nil
				}
			}()
			nf := func() any { if ((!(sz == nil)) && (sz >= 24) && (alMod(alWrap((sz - 16)), 8) == 0)) { return alWrap(alDiv(alWrap((sz - 16)), 8)) }; return -1 }()
			if ((nf < 1) || (nf > 4) || (fty == nil) || (!(xaAirIpaGetCnt(useCnt, pnm) == alWrap((nf + 2))))) {
				return nil
			} else {
				sr := xaAirIpaScanRawStores(
					insts,
					alWrap((aidx + 1)),
					tagIdx,
					pnm,
					nf,
					fty,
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
						alSym("raw"),
						xaAirIpaSlotsList(nth(1, sr), 0, nf, nil),
						fty,
						[]any{sz, hdr, nth(0, sr)},
						nil,
						nth(2, sr),
					}
				}
			}
		}
	}
}

// True when `ops` are exactly `(var p)` of the parameters `ps`, in order.
func xaAirIpaOpsAreParamsP(ops any, ps any) any {
	if ((ops == nil) && (ps == nil)) {
		return true
	} else if ((ops == nil) || (ps == nil)) {
		return nil
	} else if (alEq(xaAirVOpTag(alHead(ops)), alSym("var")) &&
		alEqual(xaAirVOpArg1(alHead(ops)), xaAirVParamName(alHead(ps)))) {
		return xaAirIpaOpsAreParamsP(alTail(ops), alTail(ps))
	} else {
		return nil
	}
}

// Return-join role of block `b` for `n` return slots: `t` for a root (an instruction-free, non-entry, non-handler block
// of `n` parameters whose `ret` returns exactly them), the parent block name for an inner join (one that `jump`s
// exactly its parameters to another block), or nil.
func xaAirIpaRjRole(blk any, b int64, n int64) any {
	term := xaAirBlkTerm(blk)
	op := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
	ps := xaAirBlkParams(blk)
	targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	if ((b == 0) ||
		(alLen(xaAirBlkInsts(blk)) > 0) ||
		(!(xaListLen(ps) == n)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler"))) {
		return nil
	} else if alEqual(op, "ret") {
		if alTruthy(xaAirIpaOpsAreParamsP(targs, ps)) {
			return true
		} else {
			return nil
		}
	} else if (alEqual(op, "jump") &&
		pairp(targs) &&
		(alTail(targs) == nil) &&
		alEq(xaAirVOpTag(alHead(targs)), alSym("blk-ref")) &&
		alTruthy(xaAirIpaOpsAreParamsP(xaAirVOpArg2(alHead(targs)), ps))) {
		return xaAirVOpArg1(alHead(targs))
	} else {
		return nil
	}
}

// Records each block-reference target of the operands `ops` of block `b` in `inc` (name -> list of `(b kind args)`,
// `kind` 'j for a `jump` and 'o for any other terminator or instruction).
func xaAirIpaIncOps(ops any, b int64, kind any, inc any) any {
	if (ops == nil) {
		return inc
	} else if alEq(xaAirVOpTag(alHead(ops)), alSym("blk-ref")) {
		nm := xaAirVOpArg1(alHead(ops))
		return xaAirIpaIncOps(
			alTail(ops),
			b,
			kind,
			alPut(inc, nm, alCons([]any{b, kind, xaAirVOpArg2(alHead(ops))}, alGet(inc, nm))),
		)
	} else if alEq(xaAirVOpTag(alHead(ops)), alSym("sw-arm")) {
		return xaAirIpaIncOps(alCons(nth(2, alHead(ops)), alTail(ops)), b, kind, inc)
	} else {
		return xaAirIpaIncOps(alTail(ops), b, kind, inc)
	}
}

// Incoming edges of every block (`xa-air-ipa-inc-ops`); targets of instruction operands (handlers, `h.case` arms) get
// `(-1 o nil)` edges, so they never count as return joins or single-edge blocks.
func xaAirIpaIncBlks(blocks any, b int64, nb int64, inc any) any {
	if (b >= nb) {
		return inc
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		k := func() any { if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "jump")) { return alSym("j") }; return alSym("o") }()
		inc1 := func() any { if (term == nil) { return inc }; return xaAirIpaIncOps(xaAirTermArgs(term), b, k, inc) }()
		return xaAirIpaIncBlks(blocks, alWrap((b + 1)), nb, xaAirIpaIncInsts(xaAirBlkInsts(blk), 0, inc1))
	}
}

// Records the block-reference targets of instruction operands as `(-1 o nil)` edges.
func xaAirIpaIncInsts(insts any, i int64, inc any) any {
	if (i >= alLen(insts)) {
		return inc
	} else {
		return xaAirIpaIncInsts(
			insts,
			alWrap((i + 1)),
			xaAirIpaIncOps(xaAirInstArgs(alVecRef(insts, i)), -1, alSym("o"), inc),
		)
	}
}

// True when every edge of `es` comes from a `jump` terminator.
func xaAirIpaAllJumpsP(es any) any {
	if (es == nil) {
		return true
	} else if (!(alEq(nth(1, alHead(es)), alSym("j")))) {
		return nil
	} else {
		return xaAirIpaAllJumpsP(alTail(es))
	}
}

// Candidate return joins of `blocks` from `b`: block name -> role for each block with a role whose incoming edges are
// all `jump`s.
func xaAirIpaRjCands(blocks any, b int64, nb int64, n int64, inc any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		role := xaAirIpaRjRole(blk, b, n)
		es := func() any { if (role == nil) { return nil }; return alGet(inc, xaAirBlkName(blk)) }()
		return xaAirIpaRjCands(
			blocks,
			alWrap((b + 1)),
			nb,
			n,
			inc,
			func() any { if ((!(role == nil)) && pairp(es) && alTruthy(xaAirIpaAllJumpsP(es))) { return alPut(acc, xaAirBlkName(blk), role) }; return acc }(),
		)
	}
}

// True when following the parent roles from join `nm` reaches a root within `fuel` steps.
func xaAirIpaRjRootedP(nm any, cands any, fuel int64) any {
	role := alGet(cands, nm)
	if alEq(role, true) {
		return true
	} else if ((role == nil) || (fuel <= 0)) {
		return nil
	} else {
		return xaAirIpaRjRootedP(role, cands, alWrap((fuel - 1)))
	}
}

// The candidate joins of `ks` whose parent chain reaches a root.
func xaAirIpaRjKeep(ks any, cands any, fuel int64, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaAirIpaRjKeep(
			alTail(ks),
			cands,
			fuel,
			func() any { if alTruthy(xaAirIpaRjRootedP(alHead(ks), cands, fuel)) { return alPut(acc, alHead(ks), alGet(cands, alHead(ks))) }; return acc }(),
		)
	}
}

// Return sites of `blocks` from `b`: returns `(sites fwds)` with sites `(b ops)` (the block whose `ret`, or `jump` into
// a return join of `joins`, supplies the slot operands `ops`) and fwds `(b callee args)` (a plain `tailcall` of a
// direct callee), or nil when a path ends in any other terminator.
func xaAirIpaRetSites(blocks any, b int64, nb int64, joins any, sites any, fwds any) any {
	if (b >= nb) {
		return []any{sites, fwds}
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		op := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
		targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
		jP := alHas(joins, xaAirBlkName(blk))
		if (alEqual(op, "trap") ||
			alEqual(op, "unreachable") ||
			alEqual(op, "br") ||
			alEqual(op, "switch")) {
			return xaAirIpaRetSites(blocks, alWrap((b + 1)), nb, joins, sites, fwds)
		} else if alEqual(op, "jump") {
			tgt := xaAirVOpArg1(alHead(targs))
			return xaAirIpaRetSites(
				blocks,
				alWrap((b + 1)),
				nb,
				joins,
				func() any { if (alHas(joins, tgt) && (!alTruthy(jP))) { return alCons([]any{b, xaAirVOpArg2(alHead(targs))}, sites) }; return sites }(),
				fwds,
			)
		} else if alEqual(op, "ret") {
			return xaAirIpaRetSites(
				blocks,
				alWrap((b + 1)),
				nb,
				joins,
				func() any { if alTruthy(jP) { return sites }; return alCons([]any{b, targs}, sites) }(),
				fwds,
			)
		} else if (alEqual(op, "tailcall") &&
			(xaAirTermAttrs(term) == nil) &&
			pairp(targs) &&
			alEq(xaAirVOpTag(alHead(targs)), alSym("imm-sym"))) {
			return xaAirIpaRetSites(
				blocks,
				alWrap((b + 1)),
				nb,
				joins,
				sites,
				alCons([]any{b, alStr(xaAirVOpArg1(alHead(targs))), alTail(targs)}, fwds),
			)
		} else {
			return nil
		}
	}
}

// Sole incoming argument lists: block name -> arguments, for every non-entry block of `ks` with exactly one incoming
// terminator edge.
func xaAirIpaInc1(ks any, inc any, entry any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		es := alGet(inc, alHead(ks))
		return xaAirIpaInc1(
			alTail(ks),
			inc,
			entry,
			func() any {
				if (pairp(es) &&
					(alTail(es) == nil) &&
					(nth(0, alHead(es)) >= 0) &&
					(!(alEqual(alHead(ks), entry)))) {
					return alPut(acc, alHead(ks), nth(2, alHead(es)))
				} else {
					return acc
				}
			}(),
		)
	}
}

// Index of parameter `nm` in `ps`, or -1.
func xaAirIpaParamIdx(ps any, nm any, j int64) any {
	if (ps == nil) {
		return -1
	} else if alEqual(xaAirVParamName(alHead(ps)), nm) {
		return j
	} else {
		return xaAirIpaParamIdx(alTail(ps), nm, alWrap((j + 1)))
	}
}

// Defining instruction of variable `nm` under value table `vt` (nil for a parameter or an unknown name).
func xaAirIpaDefInst(nm any, vt any, blocks any) any {
	ve := alGet(vt, nm)
	if ((ve == nil) || (!(numberp(nth(4, ve)))) || (nth(4, ve) < 0) || (nth(3, ve) >= alLen(blocks))) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, nth(3, ve)))
		if (nth(4, ve) >= alLen(insts)) {
			return nil
		} else {
			return alVecRef(insts, nth(4, ve))
		}
	}
}

// Operand whose value `op` carries: walks `h.check` / `h.refine` sources and the parameters of single-edge blocks
// (`inc1`) for at most `fuel` steps.
func xaAirIpaResolve(op any, vt any, blocks any, inc1 any, fuel int64) any {
	if ((fuel <= 0) || (!(alEq(xaAirVOpTag(op), alSym("var"))))) {
		return op
	} else {
		nm := xaAirVOpArg1(op)
		ve := alGet(vt, nm)
		dop := func() any { if (ve == nil) { return "" }; return nth(5, ve) }()
		if alEqual(dop, "param") {
			blk := alVecRef(blocks, nth(3, ve))
			args := alGet(inc1, xaAirBlkName(blk))
			j := func() any { if (args == nil) { return -1 }; return xaAirIpaParamIdx(xaAirBlkParams(blk), nm, 0) }()
			if ((j < 0) || (j >= xaListLen(args))) {
				return op
			} else {
				return xaAirIpaResolve(nth(j, args), vt, blocks, inc1, alWrap((fuel - 1)))
			}
		} else if (alEqual(dop, "h.check") || alEqual(dop, "h.refine")) {
			ins := xaAirIpaDefInst(nm, vt, blocks)
			args := func() any { if (ins == nil) { return nil }; return xaAirInstArgs(ins) }()
			src := func() any { if alEqual(dop, "h.check") { return nth(1, args) }; return alHead(args) }()
			if (src == nil) {
				return op
			} else {
				return xaAirIpaResolve(src, vt, blocks, inc1, alWrap((fuel - 1)))
			}
		} else {
			return op
		}
	}
}

// Box class of slot operand `op` (`ctx` = `(vt blocks inc1 dk)`): 'fresh for an `h.f64.box` result or an `f64`
// runtime result that H-to-L boxes (`rt_b_f64*`, `rt_b_f32_vec*`), 'const for an `f64` datum, 'f64 for any other
// proven `f64` (a parameter or field passed through, whose box already exists), or nil.
func xaAirIpaF64Class(op any, ctx any) any {
	r := xaAirIpaResolve(op, nth(0, ctx), nth(1, ctx), nth(2, ctx), 16)
	if (!(alEq(xaAirVOpTag(r), alSym("var")))) {
		return nil
	} else {
		nm := xaAirVOpArg1(r)
		ve := alGet(nth(0, ctx), nm)
		ins := xaAirIpaDefInst(nm, nth(0, ctx), nth(1, ctx))
		if (ve == nil) {
			return nil
		} else if (ins == nil) {
			if alTruthy(xaAirOptHFactsSatisfyP(nth(2, ve), "f64")) {
				return alSym("f64")
			} else {
				return nil
			}
		} else {
			opstr := alStr(xaAirInstOp(ins))
			args := xaAirInstArgs(ins)
			if (!(alTruthy(xaAirSroaBxDefF64P(ins, opstr, args, nth(3, ctx))))) {
				return nil
			} else if (alEqual(opstr, "h.f64.box") ||
				(alEqual(opstr, "call.rt") && alTruthy(xaAirSroaBxRawDefP(opstr, args, true)))) {
				return alSym("fresh")
			} else if alEqual(opstr, "h.const") {
				return alSym("const")
			} else {
				return alSym("f64")
			}
		}
	}
}

// True when an operand of box class `c` may travel as a raw `f64` lane: a fresh box or an `f64` datum (unboxing a box
// that already exists and re-boxing it at the call site would add an allocation).
func xaAirIpaUnboxableP(c any) any {
	return (alEq(c, alSym("fresh")) || alEq(c, alSym("const")))
}

// Constant immediate a field operand stands for (a fixnum, symbol, nil or t immediate, or the `h.const` of one), or nil.
func xaAirIpaConstImm(op any, ctx any) any {
	tag := xaAirVOpTag(op)
	if (alEq(tag, alSym("imm-sym")) || alEq(tag, alSym("imm-nil")) || alEq(tag, alSym("imm-t"))) {
		return op
	} else if alEq(tag, alSym("imm-i")) {
		if (xaAirSroaImmInt(op) == nil) {
			return nil
		} else {
			return op
		}
	} else if alEq(tag, alSym("var")) {
		ins := xaAirIpaDefInst(xaAirVOpArg1(op), nth(0, ctx), nth(1, ctx))
		if ((!(ins == nil)) &&
			alEqual(alStr(xaAirInstOp(ins)), "h.const") &&
			pairp(xaAirInstArgs(ins)) &&
			(!(alEq(xaAirVOpTag(alHead(xaAirInstArgs(ins))), alSym("var"))))) {
			return xaAirIpaConstImm(alHead(xaAirInstArgs(ins)), ctx)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Record a site returns in its single slot: `(kind fops fty rinfo nil dels)` for an `h.cons` (`pair`), an
// `h.vec.new` of 1..8 elements (`vec`) or a raw struct (`raw`), defined in the site block `b` and used only by the
// site; `dels` holds the indices of its construction. Nil otherwise.
func xaAirIpaSiteRec(op any, b int64, fn any, useCnt any) any {
	nm := func() any { if alEq(xaAirVOpTag(op), alSym("var")) { return xaAirVOpArg1(op) }; return nil }()
	ve := func() any { if (nm == nil) { return nil }; return alGet(xaAirFnValtbl(fn), nm) }()
	if ((ve == nil) ||
		(!(alEqual(nth(3, ve), b))) ||
		(!(numberp(nth(4, ve)))) ||
		(nth(4, ve) < 0) ||
		(!(xaAirIpaGetCnt(useCnt, nm) == 1))) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(xaAirFnBlocks(fn), b))
		didx := nth(4, ve)
		ins := alVecRef(insts, didx)
		opstr := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		na := xaListLen(args)
		if (alEqual(opstr, "h.cons") && (na == 2)) {
			return []any{alSym("pair"), args, nil, nil, nil, alPut(map[any]any{}, didx, true)}
		} else if (alEqual(opstr, "h.vec.new") && (na >= 1) && (na <= 8)) {
			return []any{alSym("vec"), args, nil, nil, nil, alPut(map[any]any{}, didx, true)}
		} else if alEqual(opstr, "l.tag") {
			return xaAirIpaMatchRawRet(insts, didx, ins, fn, useCnt)
		} else {
			return nil
		}
	}
}

// Site records of every site of `sites` (in order), or nil when one site returns no fresh record of the first one's
// kind, arity and raw layout.
func xaAirIpaSiteRecs(sites any, fn any, useCnt any, r0 any, acc any) any {
	if (sites == nil) {
		return reverse(acc)
	} else {
		s := alHead(sites)
		ops := nth(1, s)
		r := func() any { if (pairp(ops) && (alTail(ops) == nil)) { return xaAirIpaSiteRec(alHead(ops), nth(0, s), fn, useCnt) }; return nil }()
		if ((r == nil) ||
			((!(r0 == nil)) &&
				(!(alEq(nth(0, r), nth(0, r0)) &&
					(xaListLen(nth(1, r)) == xaListLen(nth(1, r0))) &&
					alEqual(nth(2, r), nth(2, r0)) &&
					alEqual(nth(3, r), nth(3, r0)))))) {
			return nil
		} else {
			return xaAirIpaSiteRecs(
				alTail(sites),
				fn,
				useCnt,
				func() any { if (r0 == nil) { return r }; return r0 }(),
				alCons(r, acc),
			)
		}
	}
}

// Field operands `k` of every site record of `recs`.
func xaAirIpaFieldOps(recs any, k int64, acc any) any {
	if (recs == nil) {
		return reverse(acc)
	} else {
		return xaAirIpaFieldOps(alTail(recs), k, alCons(nth(k, nth(1, alHead(recs))), acc))
	}
}

// True when every element of `xs` is non-nil and `equal` to `x0`.
func xaAirIpaAllSameP(xs any, x0 any) any {
	if (xs == nil) {
		return true
	} else if ((alHead(xs) == nil) || (!(alEqual(alHead(xs), x0)))) {
		return nil
	} else {
		return xaAirIpaAllSameP(alTail(xs), x0)
	}
}

// True when no element of `xs` is nil.
func xaAirIpaAllSomeP(xs any) any {
	if (xs == nil) {
		return true
	} else if (alHead(xs) == nil) {
		return nil
	} else {
		return xaAirIpaAllSomeP(alTail(xs))
	}
}

// Mapping over `ops`: the constant immediate of each operand (`xa-air-ipa-const-imm`).
func xaAirIpaMapConst(ops any, ctx any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		return xaAirIpaMapConst(alTail(ops), ctx, alCons(xaAirIpaConstImm(alHead(ops), ctx), acc))
	}
}

// Mapping over `ops`: `t` for each operand that may travel as a raw `f64` lane (`xa-air-ipa-unboxable-p`), else nil.
func xaAirIpaMapF64(ops any, ctx any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		return xaAirIpaMapF64(
			alTail(ops),
			ctx,
			alCons(xaAirIpaUnboxableP(xaAirIpaF64Class(alHead(ops), ctx)), acc),
		)
	}
}

// Tags (`tags`, one per site) whose sites hold an unboxable `f64` (`fs`) when the tags decide the class consistently:
// returns `(ftags . ok)`.
func xaAirIpaMixTags(tags any, fs any, ftags any, vtags any) any {
	if (tags == nil) {
		return alCons(ftags, true)
	} else if (!(alHead(fs) == nil)) {
		if alTruthy(xaAirVInListP(alHead(tags), vtags)) {
			return alCons(nil, nil)
		} else {
			return xaAirIpaMixTags(
				alTail(tags),
				alTail(fs),
				func() any { if alTruthy(xaAirVInListP(alHead(tags), ftags)) { return ftags }; return alCons(alHead(tags), ftags) }(),
				vtags,
			)
		}
	} else {
		if alTruthy(xaAirVInListP(alHead(tags), ftags)) {
			return alCons(nil, nil)
		} else {
			return xaAirIpaMixTags(
				alTail(tags),
				alTail(fs),
				ftags,
				func() any { if alTruthy(xaAirVInListP(alHead(tags), vtags)) { return vtags }; return alCons(alHead(tags), vtags) }(),
			)
		}
	}
}

// Class of field `k` of record kind `kind` over the site operands `ops` (`tags` = the per-site constant tags of field
// 0, or nil when one is not constant).
func xaAirIpaFieldCls(kind any, k int64, fty any, ops any, tags any, ctx any) any {
	if alEq(kind, alSym("raw")) {
		if alEqual(fty, "i64") {
			return []any{alSym("i64")}
		} else {
			return []any{alSym("rf64")}
		}
	} else {
		cs := xaAirIpaMapConst(ops, ctx, nil)
		fs := xaAirIpaMapF64(ops, ctx, nil)
		if alTruthy(xaAirIpaAllSameP(cs, alHead(cs))) {
			return []any{alSym("const"), alHead(cs)}
		} else if alTruthy(xaAirIpaAllSomeP(fs)) {
			return []any{alSym("f64")}
		} else if (alEq(kind, alSym("vec")) &&
			(k > 0) &&
			alTruthy(xaAirIpaAllSomeP(tags)) &&
			(!(alTruthy(xaAirIpaAllSameP(tags, alHead(tags)))))) {
			mt := xaAirIpaMixTags(tags, fs, nil, nil)
			if (alTruthy(alTail(mt)) && pairp(alHead(mt))) {
				return []any{alSym("mix"), alHead(mt)}
			} else {
				return []any{alSym("val")}
			}
		} else {
			return []any{alSym("val")}
		}
	}
}

// Classes of fields `k..nf-1` of the site records `recs`.
func xaAirIpaFieldsCls(recs any, kind any, k int64, nf int64, fty any, tags any, ctx any, acc any) any {
	if (k >= nf) {
		return reverse(acc)
	} else {
		return xaAirIpaFieldsCls(
			recs,
			kind,
			alWrap((k + 1)),
			nf,
			fty,
			tags,
			ctx,
			alCons(xaAirIpaFieldCls(kind, k, fty, xaAirIpaFieldOps(recs, k, nil), tags, ctx), acc),
		)
	}
}

// Distinct elements of `xs` in first-seen order.
func xaAirIpaDistinct(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if alTruthy(xaAirVInListP(alHead(xs), acc)) {
		return xaAirIpaDistinct(alTail(xs), acc)
	} else {
		return xaAirIpaDistinct(alTail(xs), alCons(alHead(xs), acc))
	}
}

// True when some field class of `fcls` is `mix`.
func xaAirIpaHasMixP(fcls any) any {
	if (fcls == nil) {
		return nil
	} else if alEq(alHead(alHead(fcls)), alSym("mix")) {
		return true
	} else {
		return xaAirIpaHasMixP(alTail(fcls))
	}
}

// Return lane types of a spec: one per `val` / `f64` / `i64` / `rf64` lane, two for `mix`, none for `const`.
func xaAirIpaSpecRets(sp any) any {
	if alEq(alHead(sp), alSym("mv")) {
		return xaAirIpaMvRets(nth(1, sp), nil)
	} else {
		return xaAirIpaAggRets(nth(3, sp), nil)
	}
}

// Lane types of `mv` slot classes.
func xaAirIpaMvRets(cls any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else {
		return xaAirIpaMvRets(
			alTail(cls),
			alCons(func() any { if alEq(alHead(cls), alSym("f64")) { return "f64" }; return "val" }(), acc),
		)
	}
}

// Lane types of aggregate field classes.
func xaAirIpaAggRets(fcls any, acc any) any {
	if (fcls == nil) {
		return reverse(acc)
	} else {
		c := alHead(alHead(fcls))
		return xaAirIpaAggRets(
			alTail(fcls),
			func() any {
				if alEq(c, alSym("const")) {
					return acc
				} else if alEq(c, alSym("mix")) {
					return alCons("f64", alCons("val", acc))
				} else if (alEq(c, alSym("f64")) || alEq(c, alSym("rf64"))) {
					return alCons("f64", acc)
				} else if alEq(c, alSym("i64")) {
					return alCons("i64", acc)
				} else {
					return alCons("val", acc)
				}
			}(),
		)
	}
}

// Number of lanes of type `f64` (`fp` true) or of any other type among `rets`.
func xaAirIpaCountLanes(rets any, fp any, n int64) any {
	if (rets == nil) {
		return n
	} else {
		return xaAirIpaCountLanes(
			alTail(rets),
			fp,
			func() any { if alEq(alEqual(alHead(rets), "f64"), fp) { return alWrap((n + 1)) }; return n }(),
		)
	}
}

// True when the lanes of spec `sp` fit every target's return registers (1..4 GPR-class and 0..4 `f64` lanes; the
// x86-64, AArch64 and wasm32 conventions all return up to 4 of each without spilling).
func xaAirIpaLanesOkP(sp any) any {
	rets := xaAirIpaSpecRets(sp)
	return (pairp(rets) &&
		(xaAirIpaCountLanes(rets, nil, 0) <= 4) &&
		(xaAirIpaCountLanes(rets, true, 0) <= 4))
}

// Per-site tags `cs` when every one is a fixnum immediate (an ADT constructor tag, compared by value), else nil, so a
// `mix` field never has to tell two spellings of one symbol apart.
func xaAirIpaFixTags(cs any, acc any) any {
	if (cs == nil) {
		return reverse(acc)
	} else if (!(alEq(xaAirVOpTag(alHead(cs)), alSym("imm-i")))) {
		return nil
	} else {
		return xaAirIpaFixTags(alTail(cs), alCons(alHead(cs), acc))
	}
}

// Aggregate spec of the site records `recs`, or nil (more than 4 tags, or no lane to return).
func xaAirIpaAggSpec(recs any, ctx any) any {
	r0 := alHead(recs)
	kind := nth(0, r0)
	nf := xaListLen(nth(1, r0))
	tags := func() any { if alEq(kind, alSym("vec")) { return xaAirIpaFixTags(xaAirIpaMapConst(xaAirIpaFieldOps(recs, 0, nil), ctx, nil), nil) }; return nil }()
	fcls := xaAirIpaFieldsCls(recs, kind, 0, nf, nth(2, r0), tags, ctx, nil)
	dtags := func() any { if alTruthy(xaAirIpaHasMixP(fcls)) { return xaAirIpaDistinct(tags, nil) }; return nil }()
	sp := []any{alSym("agg"), kind, nf, fcls, nth(3, r0), dtags}
	if ((xaListLen(dtags) > 4) || (!alTruthy(xaAirIpaLanesOkP(sp)))) {
		return nil
	} else {
		return sp
	}
}

// Slot classes of an `mv` spec over `sites` from slot `j`: 'f64 when every site's operand is a fresh box.
func xaAirIpaMvCls(sites any, j int64, n int64, ctx any, acc any) any {
	if (j >= n) {
		return reverse(acc)
	} else {
		return xaAirIpaMvCls(
			sites,
			alWrap((j + 1)),
			n,
			ctx,
			alCons(func() any { if alTruthy(xaAirIpaSitesFreshP(sites, j, ctx)) { return alSym("f64") }; return alSym("val") }(), acc),
		)
	}
}

// True when slot `j` of every site of `sites` is a fresh `f64` box.
func xaAirIpaSitesFreshP(sites any, j int64, ctx any) any {
	if (sites == nil) {
		return true
	} else if (!(alEq(xaAirIpaF64Class(nth(j, nth(1, alHead(sites))), ctx), alSym("fresh")))) {
		return nil
	} else {
		return xaAirIpaSitesFreshP(alTail(sites), j, ctx)
	}
}

// True when every site of `sites` supplies exactly `n` operands.
func xaAirIpaSitesArityP(sites any, n int64) any {
	if (sites == nil) {
		return true
	} else if (!(xaListLen(nth(1, alHead(sites))) == n)) {
		return nil
	} else {
		return xaAirIpaSitesArityP(alTail(sites), n)
	}
}

// Spec of the local return sites `sites` of a function with `n` slots: an aggregate spec when `n` = 1 and every site
// returns a fresh record, else an `mv` spec when some slot unboxes; nil otherwise.
func xaAirIpaSitesSpec(sites any, n int64, fn any, useCnt any, ctx any) any {
	if (!(alTruthy(xaAirIpaSitesArityP(sites, n)))) {
		return nil
	} else {
		recs := func() any { if (n == 1) { return xaAirIpaSiteRecs(sites, fn, useCnt, nil, nil) }; return nil }()
		if pairp(recs) {
			return xaAirIpaAggSpec(recs, ctx)
		} else {
			cls := xaAirIpaMvCls(sites, 0, n, ctx, nil)
			sp := []any{alSym("mv"), cls}
			if (alTruthy(xaAirVInListP(alSym("f64"), cls)) && alTruthy(xaAirIpaLanesOkP(sp))) {
				return sp
			} else {
				return nil
			}
		}
	}
}

// Local return analysis of `fn`: `(sites fwds joins spec ctx use-cnt)` (`spec` from the local sites alone, nil when they
// do not agree on one), or nil when `fn` returns a non-`val` slot, holds a handler, exceeds 600 instructions or ends a
// path in an unsupported terminator.
func xaAirIpaRetLocal(fn any, dk any) any {
	rets := xaAirFnRets(fn)
	if ((rets == nil) ||
		(!alTruthy(xaAirIpaAllValP(rets))) ||
		(xaListLen(rets) > 4) ||
		(!(alTruthy(xaAirIpaCalleeOkP(fn, 600))))) {
		return nil
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		n := xaListLen(rets)
		inc := xaAirIpaIncBlks(blocks, 0, nb, map[any]any{})
		rc := xaAirIpaRjCands(blocks, 0, nb, n, inc, map[any]any{})
		joins := xaAirIpaRjKeep(mapKeys(rc), rc, alWrap((alLen(rc) + 1)), map[any]any{})
		sf := xaAirIpaRetSites(blocks, 0, nb, joins, nil, nil)
		if ((sf == nil) || ((nth(0, sf) == nil) && (nth(1, sf) == nil))) {
			return nil
		} else {
			vt := xaAirFnValtbl(fn)
			useCnt := xaAirOptCountUsesBlks(blocks, 0, nb, map[any]any{})
			ctx := []any{
				vt,
				blocks,
				xaAirIpaInc1(mapKeys(inc), inc, xaAirBlkName(alVecRef(blocks, 0)), map[any]any{}),
				dk,
			}
			sp := func() any { if (nth(0, sf) == nil) { return nil }; return xaAirIpaSitesSpec(nth(0, sf), n, fn, useCnt, ctx) }()
			return []any{nth(0, sf), nth(1, sf), joins, sp, ctx, useCnt}
		}
	}
}

// True when every type of `tys` is `val`.
func xaAirIpaAllValP(tys any) any {
	if (tys == nil) {
		return true
	} else if (!(alEqual(alStr(alHead(tys)), "val"))) {
		return nil
	} else {
		return xaAirIpaAllValP(alTail(tys))
	}
}

// Spec of a function from its local analysis `lc` and the specs `specs` known so far: 'pending while a forwarding
// target is unresolved, 'none when no spec exists, else the spec its own sites and every target agree on.
func xaAirIpaFnSpec(nm any, lc any, specs any, fm any, lcs any) any {
	fw := xaAirIpaFwdSpec(nth(1, lc), nm, specs, fm, lcs, nil)
	own := nth(3, lc)
	if alEq(fw, alSym("none")) {
		return alSym("none")
	} else if alEq(fw, alSym("pending")) {
		return alSym("pending")
	} else if (fw == nil) {
		if (own == nil) {
			return alSym("none")
		} else {
			return own
		}
	} else if (nth(0, lc) == nil) {
		return fw
	} else if alEqual(own, fw) {
		return fw
	} else {
		return alSym("none")
	}
}

// Common spec of the forwarding sites `fwds` of function `nm` (self-forwards skipped): nil without other targets,
// 'pending while one is unknown, 'none when one disagrees or is ineligible, else the spec.
func xaAirIpaFwdSpec(fwds any, nm any, specs any, fm any, lcs any, acc any) any {
	if (fwds == nil) {
		return acc
	} else {
		g := nth(1, alHead(fwds))
		gs := alGet(specs, g)
		gfn := alGet(fm, g)
		if alEqual(g, nm) {
			return xaAirIpaFwdSpec(alTail(fwds), nm, specs, fm, lcs, acc)
		} else if ((gfn == nil) ||
			(alGet(lcs, g) == nil) ||
			alEq(gs, alSym("none")) ||
			(!(alEqual(xaAirFnRets(gfn), xaAirFnRets(alGet(fm, nm))))) ||
			(!(alTruthy(xaAirOptHInlineArgsMatchP(
				nth(2, alHead(fwds)),
				xaAirFnParams(gfn),
				xaAirFnValtbl(alGet(fm, nm)),
			))))) {
			return alSym("none")
		} else if ((gs == nil) || alEq(gs, alSym("pending"))) {
			return alSym("pending")
		} else if ((!(acc == nil)) && (!(alEqual(acc, gs)))) {
			return alSym("none")
		} else {
			return xaAirIpaFwdSpec(alTail(fwds), nm, specs, fm, lcs, gs)
		}
	}
}

// Direct callees named by `call` instructions of the `loop-opt` functions of `fs` (the only sites Pass B rewrites).
func xaAirIpaCalledNames(fs any, acc any) any {
	if (fs == nil) {
		return acc
	} else {
		fn := alHead(fs)
		return xaAirIpaCalledNames(
			alTail(fs),
			func() any { if alTruthy(xaAirIpaLoopOptP(fn)) { return xaAirIpaCalledBlks(xaAirFnBlocks(fn), 0, alLen(xaAirFnBlocks(fn)), acc) }; return acc }(),
		)
	}
}

// Adds the direct `call` callees of `blocks` from `b` to the set `acc`.
func xaAirIpaCalledBlks(blocks any, b int64, nb int64, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirIpaCalledBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			xaAirIpaCalledInsts(insts, 0, alLen(insts), acc),
		)
	}
}

// Adds the direct `call` callees of `insts` from `i` to the set `acc`.
func xaAirIpaCalledInsts(insts any, i int64, n int64, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		args := xaAirInstArgs(ins)
		return xaAirIpaCalledInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any {
				if (alEqual(alStr(xaAirInstOp(ins)), "call") &&
					pairp(args) &&
					alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
					return alPut(acc, alStr(xaAirVOpArg1(alHead(args))), true)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Local analyses of the functions named in `work` and, transitively, of their forwarding targets: name -> analysis
// (absent when ineligible). `seen` bounds the walk.
func xaAirIpaRetLocals(work any, fm any, dk any, seen any, acc any) any {
	if (work == nil) {
		return acc
	} else if alHas(seen, alHead(work)) {
		return xaAirIpaRetLocals(alTail(work), fm, dk, seen, acc)
	} else {
		nm := alHead(work)
		fn := alGet(fm, nm)
		lc := func() any { if (fn == nil) { return nil }; return xaAirIpaRetLocal(fn, dk) }()
		return xaAirIpaRetLocals(
			func() any { if (lc == nil) { return alTail(work) }; return xaAirIpaFwdNames(nth(1, lc), alTail(work)) }(),
			fm,
			dk,
			alPut(seen, nm, true),
			func() any { if (lc == nil) { return acc }; return alPut(acc, nm, lc) }(),
		)
	}
}

// Pushes the forwarding target names of `fwds` onto `work`.
func xaAirIpaFwdNames(fwds any, work any) any {
	if (fwds == nil) {
		return work
	} else {
		return xaAirIpaFwdNames(alTail(fwds), alCons(nth(1, alHead(fwds)), work))
	}
}

// One resolution round over `ks`: records every spec or 'none that can now be decided. Returns `(specs . changed)`.
func xaAirIpaSpecRound(ks any, lcs any, specs any, fm any, chg any) any {
	if (ks == nil) {
		return alCons(specs, chg)
	} else {
		nm := alHead(ks)
		cur := alGet(specs, nm)
		if ((!(cur == nil)) && (!(alEq(cur, alSym("pending"))))) {
			return xaAirIpaSpecRound(alTail(ks), lcs, specs, fm, chg)
		} else {
			sp := xaAirIpaFnSpec(nm, alGet(lcs, nm), specs, fm, lcs)
			return xaAirIpaSpecRound(
				alTail(ks),
				lcs,
				alPut(specs, nm, sp),
				fm,
				alOr(chg, func() any { return (!(alEqual(sp, cur))) }),
			)
		}
	}
}

// Specs of every analyzed function: rounds until stable (bounded by `fuel`); a still-pending forwarder gets 'none.
func xaAirIpaSpecFix(ks any, lcs any, specs any, fm any, fuel int64) any {
	r := xaAirIpaSpecRound(ks, lcs, specs, fm, nil)
	if (alTruthy(alTail(r)) && (fuel > 0)) {
		return xaAirIpaSpecFix(ks, lcs, alHead(r), fm, alWrap((fuel - 1)))
	} else {
		return xaAirIpaSpecSettle(ks, alHead(r))
	}
}

// Replaces every 'pending spec of `ks` by 'none.
func xaAirIpaSpecSettle(ks any, specs any) any {
	if (ks == nil) {
		return specs
	} else if alEq(alGet(specs, alHead(ks)), alSym("pending")) {
		return xaAirIpaSpecSettle(alTail(ks), alPut(specs, alHead(ks), alSym("none")))
	} else {
		return xaAirIpaSpecSettle(alTail(ks), specs)
	}
}

// Fresh SSA name `base` + n in neither `vt` nor `taken`; returns `(name . taken2)`.
func xaAirIpaFresh(base any, vt any, taken any) any {
	nm := xaAirOptLicmFresh(base, "", 0, vt, taken)
	return alCons(nm, alPut(taken, nm, true))
}

// Unboxes operand `op` into a fresh `f64` lane. Returns `(lane-op insts-rev taken)`.
func xaAirIpaUnboxLane(op any, src any, vt any, taken any, acc any) any {
	fr := xaAirIpaFresh("ipa_u", vt, taken)
	return []any{
		[]any{alSym("var"), alHead(fr)},
		alCons(xaAirMkInst([]any{[]any{alHead(fr), "f64"}}, "h.f64.unbox", []any{op}, nil, src, nil), acc),
		alTail(fr),
	}
}

// Materializes a raw `0.0` lane (the unused `f64` lane of a `mix` field holding a `val`). Returns `(lane-op insts-rev
// taken)`.
func xaAirIpaZeroLane(src any, vt any, taken any, acc any) any {
	fr := xaAirIpaFresh("ipa_z", vt, taken)
	return []any{
		[]any{alSym("var"), alHead(fr)},
		alCons(xaAirMkInst(
			[]any{[]any{alHead(fr), "f64"}},
			"l.bitcast",
			[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("imm-i"), 0}},
			nil,
			src,
			nil,
		), acc),
		alTail(fr),
	}
}

// Lanes of an `mv` site: slot operands `ops` under classes `cls`. Returns `(lanes-rev insts-rev taken)`.
func xaAirIpaMvLanes(cls any, ops any, src any, vt any, taken any, lanes any, acc any) any {
	if (cls == nil) {
		return []any{lanes, acc, taken}
	} else if alEq(alHead(cls), alSym("f64")) {
		u := xaAirIpaUnboxLane(alHead(ops), src, vt, taken, acc)
		return xaAirIpaMvLanes(
			alTail(cls),
			alTail(ops),
			src,
			vt,
			nth(2, u),
			alCons(nth(0, u), lanes),
			nth(1, u),
		)
	} else {
		return xaAirIpaMvLanes(alTail(cls), alTail(ops), src, vt, taken, alCons(alHead(ops), lanes), acc)
	}
}

// Lanes of an aggregate site: the field operands `fops` under the field classes `fcls` (`ctx` decides each `mix`
// operand's lane). Returns `(lanes-rev insts-rev taken)`.
func xaAirIpaAggLanes(fcls any, fops any, ctx any, src any, vt any, taken any, lanes any, acc any) any {
	if (fcls == nil) {
		return []any{lanes, acc, taken}
	} else {
		c := alHead(alHead(fcls))
		o := alHead(fops)
		if alEq(c, alSym("const")) {
			return xaAirIpaAggLanes(alTail(fcls), alTail(fops), ctx, src, vt, taken, lanes, acc)
		} else if alEq(c, alSym("f64")) {
			u := xaAirIpaUnboxLane(o, src, vt, taken, acc)
			return xaAirIpaAggLanes(
				alTail(fcls),
				alTail(fops),
				ctx,
				src,
				vt,
				nth(2, u),
				alCons(nth(0, u), lanes),
				nth(1, u),
			)
		} else if alEq(c, alSym("mix")) {
			if (!(alTruthy(xaAirIpaUnboxableP(xaAirIpaF64Class(o, ctx))))) {
				z := xaAirIpaZeroLane(src, vt, taken, acc)
				return xaAirIpaAggLanes(
					alTail(fcls),
					alTail(fops),
					ctx,
					src,
					vt,
					nth(2, z),
					alCons(nth(0, z), alCons(o, lanes)),
					nth(1, z),
				)
			} else {
				u := xaAirIpaUnboxLane(o, src, vt, taken, acc)
				return xaAirIpaAggLanes(
					alTail(fcls),
					alTail(fops),
					ctx,
					src,
					vt,
					nth(2, u),
					alCons(nth(0, u), alCons([]any{alSym("imm-nil")}, lanes)),
					nth(1, u),
				)
			}
		} else {
			return xaAirIpaAggLanes(alTail(fcls), alTail(fops), ctx, src, vt, taken, alCons(o, lanes), acc)
		}
	}
}

// Rewrites site block `blk` (index `b`, slot operands `ops`) of the clone: the record construction is dropped and its
// terminator returns or forwards the lanes of spec `sp`. Returns `(block . taken)`.
func xaAirIpaCloneSite(blk any, b int64, ops any, sp any, lc any, fn any, taken any) any {
	vt := xaAirFnValtbl(fn)
	term := xaAirBlkTerm(blk)
	src := xaAirTermSrc(term)
	aggP := alEq(alHead(sp), alSym("agg"))
	rec := func() any { if alTruthy(aggP) { return xaAirIpaSiteRec(alHead(ops), b, fn, nth(5, lc)) }; return nil }()
	lr := func() any { if alTruthy(aggP) { return xaAirIpaAggLanes(nth(3, sp), nth(1, rec), nth(4, lc), src, vt, taken, nil, nil) }; return xaAirIpaMvLanes(nth(1, sp), ops, src, vt, taken, nil, nil) }()
	insts := xaAirBlkInsts(blk)
	kept := func() any { if alTruthy(aggP) { return xaAirIpaDropInstIdxs(insts, 0, alLen(insts), nth(5, rec), nil) }; return insts }()
	ninsts := xaAirListToVec(xaAppendFast(xaAirOptLicmVecToList(kept, alWrap((alLen(kept) - 1)), nil), reverse(nth(1, lr))))
	lanes := reverse(nth(0, lr))
	targs := xaAirTermArgs(term)
	nterm := func() any {
		if alEqual(alStr(xaAirTermOp(term)), "ret") {
			return xaAirMkTerm("ret", lanes, src, nil)
		} else {
			return xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), xaAirVOpArg1(alHead(targs)), lanes}},
				src,
				nil,
			)
		}
	}()
	return alCons(xaAirMkBlk(
		xaAirBlkId(blk),
		xaAirBlkName(blk),
		xaAirBlkParams(blk),
		ninsts,
		nterm,
		xaAirBlkAttrs(blk),
	), nth(2, lr))
}

// Fresh return-join parameters for the lane types `tys`. Returns `(params vars taken)`.
func xaAirIpaJoinParams(tys any, vt any, taken any, ps any, vs any) any {
	if (tys == nil) {
		return []any{reverse(ps), reverse(vs), taken}
	} else {
		fr := xaAirIpaFresh("ipa_j", vt, taken)
		return xaAirIpaJoinParams(
			alTail(tys),
			vt,
			alTail(fr),
			alCons([]any{alHead(fr), alHead(tys)}, ps),
			alCons([]any{alSym("var"), alHead(fr)}, vs),
		)
	}
}

// Rewrites return join `blk` (role `role`) of the clone to carry the lanes `tys`. Returns `(block . taken)`.
func xaAirIpaCloneJoin(blk any, role any, tys any, vt any, taken any) any {
	jp := xaAirIpaJoinParams(tys, vt, taken, nil, nil)
	src := xaAirTermSrc(xaAirBlkTerm(blk))
	nterm := func() any { if alEq(role, true) { return xaAirMkTerm("ret", nth(1, jp), src, nil) }; return xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), role, nth(1, jp)}}, src, nil) }()
	return alCons(xaAirMkBlk(
		xaAirBlkId(blk),
		xaAirBlkName(blk),
		nth(0, jp),
		xaAirBlkInsts(blk),
		nterm,
		xaAirBlkAttrs(blk),
	), nth(2, jp))
}

// Map of the blocks of `xs` (`(b ...)` records) by block index.
func xaAirIpaByBlk(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaAirIpaByBlk(alTail(xs), alPut(acc, nth(0, alHead(xs)), alHead(xs)))
	}
}

// Rewrites every block of `fn` from `b` for its clone: sites (`sm`), return joins (`joins`) and forwarding tail calls
// (`fwm`, retargeted through `names`). Returns the block list (reversed in `acc`).
func xaAirIpaCloneBlks(blocks any, b int64, nb int64, fn any, sp any, lc any, sm any, fwm any, names any, tys any, taken any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		site := alGet(sm, b)
		fwd := alGet(fwm, b)
		role := alGet(nth(2, lc), xaAirBlkName(blk))
		r := func() any {
			if (!(site == nil)) {
				return xaAirIpaCloneSite(blk, b, nth(1, site), sp, lc, fn, taken)
			} else if (!(role == nil)) {
				return xaAirIpaCloneJoin(blk, role, tys, xaAirFnValtbl(fn), taken)
			} else if (!(fwd == nil)) {
				t0 := xaAirBlkTerm(blk)
				return alCons(xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					xaAirBlkInsts(blk),
					xaAirMkTerm(
						"tailcall",
						alCons([]any{alSym("imm-sym"), alGet(names, nth(1, fwd))}, nth(2, fwd)),
						xaAirTermSrc(t0),
						nil,
					),
					xaAirBlkAttrs(blk),
				), taken)
			} else {
				return alCons(blk, taken)
			}
		}()
		return xaAirIpaCloneBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			fn,
			sp,
			lc,
			sm,
			fwm,
			names,
			tys,
			alTail(r),
			alCons(alHead(r), acc),
		)
	}
}

// Clones `fn` (local analysis `lc`, spec `sp`) into `new-name` returning the lanes of `sp`; forwarding tail calls
// target the clones named in `names` (original name -> clone name).
func xaAirIpaRetClone(fn any, newName any, sp any, lc any, names any, callerAttrs any) any {
	blocks := xaAirFnBlocks(fn)
	tys := xaAirIpaSpecRets(sp)
	nblks := xaAirIpaCloneBlks(
		blocks,
		0,
		alLen(blocks),
		fn,
		sp,
		lc,
		xaAirIpaByBlk(nth(0, lc), map[any]any{}),
		xaAirIpaByBlk(nth(1, lc), map[any]any{}),
		names,
		tys,
		map[any]any{},
		nil,
	)
	nattrs := xaAirIpaCloneAttrs(xaAirFnAttrs(fn), callerAttrs, xaAirIpaOriginName(fn))
	return xaAirOptRebuildFn(
		xaAirMkFn(
			newName,
			xaAirFnParams(fn),
			tys,
			func() any { if alTruthy(xaAirIpaSpecUnboxP(sp)) { return (xaAirFnEffects(fn) | xaAirEffBit("trap")) }; return xaAirFnEffects(fn) }(),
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

// True when a clone under spec `sp` unboxes a site value into an `f64` lane (`h.f64.unbox`, which carries the trap
// effect): an `f64` slot of an `mv` spec, or an `f64` or `mix` field of an aggregate one.
func xaAirIpaSpecUnboxP(sp any) any {
	if alEq(alHead(sp), alSym("mv")) {
		return (!(xaAirIpaMemqSym(alSym("f64"), nth(1, sp)) == nil))
	} else {
		return xaAirIpaFclsUnboxP(nth(3, sp))
	}
}

// True when a field class of `fcls` is `f64` or `mix`.
func xaAirIpaFclsUnboxP(fcls any) any {
	if (fcls == nil) {
		return nil
	} else if (alEq(alHead(alHead(fcls)), alSym("f64")) || alEq(alHead(alHead(fcls)), alSym("mix"))) {
		return true
	} else {
		return xaAirIpaFclsUnboxP(alTail(fcls))
	}
}

// Tail of `xs` starting at the symbol `x`, or nil.
func xaAirIpaMemqSym(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEq(alHead(xs), x) {
		return xs
	} else {
		return xaAirIpaMemqSym(x, alTail(xs))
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

// Names of `fs` not yet cloned (`rc`) plus, transitively, their forwarding targets, in discovery order.
func xaAirIpaCloneClosure(work any, lcs any, rc any, seen any, acc any) any {
	if (work == nil) {
		return reverse(acc)
	} else if (alHas(seen, alHead(work)) || alHas(rc, alHead(work))) {
		return xaAirIpaCloneClosure(alTail(work), lcs, rc, seen, acc)
	} else {
		lc := alGet(lcs, alHead(work))
		return xaAirIpaCloneClosure(
			xaAirIpaFwdNames(nth(1, lc), alTail(work)),
			lcs,
			rc,
			alPut(seen, alHead(work), true),
			alCons(alHead(work), acc),
		)
	}
}

// Total instruction count of the functions named by `ns`.
func xaAirIpaNamesInsts(ns any, fm any, acc int64) any {
	if (ns == nil) {
		return acc
	} else {
		blks := xaAirFnBlocks(alGet(fm, alHead(ns)))
		return xaAirIpaNamesInsts(
			alTail(ns),
			fm,
			alWrap((acc + xaAirOptHInlineCountInstsBlks(blks, 0, alLen(blks), 0))),
		)
	}
}

// Allocates a fresh clone name for each of `ns`. Returns `(names . next-id)`.
func xaAirIpaAllocNames(ns any, fm any, names any, id int64) any {
	if (ns == nil) {
		return alCons(names, id)
	} else {
		fr := xaAirIpaFreshName("ret", id, fm)
		return xaAirIpaAllocNames(
			alTail(ns),
			alPut(fm, alHead(fr), true),
			alPut(names, alHead(ns), alHead(fr)),
			alTail(fr),
		)
	}
}

// Builds the clones of `ns` under `names`, adding them to `fm` and `new-fns`. Returns `(fm . new-fns)`.
func xaAirIpaBuildClones(ns any, st any, names any, callerAttrs any, fm any, newFns any) any {
	if (ns == nil) {
		return alCons(fm, newFns)
	} else {
		nm := alHead(ns)
		cf := xaAirIpaRetClone(
			alGet(nth(0, st), nm),
			alGet(names, nm),
			alGet(nth(1, st), nm),
			alGet(nth(7, st), nm),
			names,
			callerAttrs,
		)
		return xaAirIpaBuildClones(
			alTail(ns),
			st,
			names,
			callerAttrs,
			alPut(fm, xaAirFnName(cf), cf),
			alCons(cf, newFns),
		)
	}
}

// Obtains or builds the unboxed clone of `hname` (and of the forwarding targets it reaches) in state
// `st = (fm specs rcache nclones ninsts next-id new-fns lcs)`, within 64 clones and 24000 cloned instructions per module.
// Returns `(clone-name . st2)` or nil.
func xaAirIpaGetRetSpec(hname any, callerAttrs any, st any) any {
	hit := alGet(nth(2, st), hname)
	if (!(hit == nil)) {
		return alCons(hit, st)
	} else {
		ns := xaAirIpaCloneClosure([]any{hname}, nth(7, st), nth(2, st), map[any]any{}, nil)
		ni := xaAirIpaNamesInsts(ns, nth(0, st), 0)
		if ((alWrap((nth(3, st) + xaListLen(ns))) > 64) || (alWrap((nth(4, st) + ni)) > 24000)) {
			return nil
		} else {
			an := xaAirIpaAllocNames(ns, nth(0, st), nth(2, st), nth(5, st))
			bc := xaAirIpaBuildClones(ns, st, alHead(an), callerAttrs, nth(0, st), nth(6, st))
			return alCons(alGet(alHead(an), hname), []any{
				alHead(bc),
				nth(1, st),
				alHead(an),
				alWrap((nth(3, st) + xaListLen(ns))),
				alWrap((nth(4, st) + ni)),
				alTail(an),
				alTail(bc),
				nth(7, st),
			})
		}
	}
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

// Allocates fresh SSA destination specs `(name ty)` for each lane type in `ftys`.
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

// Element of field class `c` rebuilt from `lanes`: a fresh `h.const` for `const`, a fresh box for `f64`, else the lane.
// Returns `(elem lanes-rest insts-rev used cnt)`.
func xaAirIpaReconElem(c any, lanes any, src any, used any, cnt int64, acc any) any {
	k := alHead(c)
	if alEq(k, alSym("const")) {
		fr := xaAirOptFreshVar("ipa_s", cnt, used)
		return []any{
			[]any{alSym("var"), alHead(fr)},
			lanes,
			alCons(xaAirMkInst([]any{[]any{alHead(fr), "val"}}, "h.const", []any{nth(1, c)}, nil, src, nil), acc),
			alPut(used, alHead(fr), true),
			alTail(fr),
		}
	} else if alEq(k, alSym("f64")) {
		fr := xaAirOptFreshVar("ipa_b", cnt, used)
		return []any{
			[]any{alSym("var"), alHead(fr)},
			alTail(lanes),
			alCons(xaAirMkInst(
				[]any{[]any{alHead(fr), "val"}},
				"h.f64.box",
				[]any{alHead(lanes)},
				[]any{[]any{"kind", "f64"}},
				src,
				nil,
			), acc),
			alPut(used, alHead(fr), true),
			alTail(fr),
		}
	} else {
		return []any{alHead(lanes), alTail(lanes), acc, used, cnt}
	}
}

// Elements of a record rebuilt from `lanes` under the field classes `fcls`; the constant `tag` of a dispatch arm (or
// nil) decides each `mix` field. Returns `(elems insts-rev used cnt)`.
func xaAirIpaReconElems(fcls any, lanes any, tag any, src any, used any, cnt int64, elems any, acc any) any {
	if (fcls == nil) {
		return []any{reverse(elems), acc, used, cnt}
	} else {
		c := alHead(fcls)
		mixP := alEq(alHead(c), alSym("mix"))
		r := func() any {
			if (!alTruthy(mixP)) {
				return xaAirIpaReconElem(c, lanes, src, used, cnt, acc)
			} else if alTruthy(xaAirVInListP(tag, nth(1, c))) {
				return xaAirIpaReconElem([]any{alSym("f64")}, alTail(lanes), src, used, cnt, acc)
			} else {
				return []any{alHead(lanes), alTail(alTail(lanes)), acc, used, cnt}
			}
		}()
		return xaAirIpaReconElems(
			alTail(fcls),
			nth(1, r),
			tag,
			src,
			nth(3, r),
			nth(4, r),
			alCons(nth(0, r), elems),
			nth(2, r),
		)
	}
}

// Emits raw struct field stores of type `fty` at offsets `16 + 8k` onto reversed `acc`.
func xaAirIpaEmitRawStores(fvars any, pvar any, k int64, fty any, src any, acc any) any {
	if (fvars == nil) {
		return acc
	} else {
		return xaAirIpaEmitRawStores(
			alTail(fvars),
			pvar,
			alWrap((k + 1)),
			fty,
			src,
			alCons(xaAirMkInst(
				nil,
				"l.store",
				[]any{
					[]any{alSym("imm-type"), fty},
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

// Instructions (reversed onto `acc`) rebuilding record `r-dst` of aggregate spec `sp` from `elems`. Returns
// `(insts-rev used cnt)`.
func xaAirIpaReconRec(sp any, rDst any, elems any, src any, used any, cnt int64, acc any) any {
	kind := nth(1, sp)
	if alEq(kind, alSym("pair")) {
		return []any{alCons(xaAirMkInst([]any{rDst}, "h.cons", elems, nil, src, nil), acc), used, cnt}
	} else if alEq(kind, alSym("vec")) {
		return []any{alCons(xaAirMkInst([]any{rDst}, "h.vec.new", elems, nil, src, nil), acc), used, cnt}
	} else {
		ri := nth(4, sp)
		f1 := xaAirOptFreshVar("ipa_s", cnt, used)
		u1 := alPut(used, alHead(f1), true)
		f2 := xaAirOptFreshVar("ipa_p", alTail(f1), u1)
		pvar := []any{alSym("var"), alHead(f2)}
		fty := func() any { if alEq(alHead(alHead(nth(3, sp))), alSym("i64")) { return "i64" }; return "f64" }()
		cins := xaAirMkInst(
			[]any{[]any{alHead(f1), "val"}},
			"h.const",
			[]any{[]any{alSym("imm-sym"), nth(2, ri)}},
			nil,
			src,
			nil,
		)
		ains := xaAirMkInst(
			[]any{[]any{alHead(f2), "ptr"}},
			"l.alloc",
			[]any{[]any{alSym("imm-i"), nth(0, ri)}, []any{alSym("imm-i"), nth(1, ri)}},
			nil,
			src,
			nil,
		)
		s0 := xaAirMkInst(
			nil,
			"l.store",
			[]any{
				[]any{alSym("imm-type"), "val"},
				pvar,
				[]any{alSym("imm-i"), 8},
				[]any{alSym("var"), alHead(f1)},
			},
			nil,
			src,
			nil,
		)
		acc1 := xaAirIpaEmitRawStores(elems, pvar, 0, fty, src, alCons(s0, alCons(ains, alCons(cins, acc))))
		return []any{
			alCons(xaAirMkInst([]any{rDst}, "l.tag", []any{pvar, []any{alSym("imm-i"), 5}}, nil, src, nil), acc1),
			alPut(u1, alHead(f2), true),
			alTail(f2),
		}
	}
}

// Destinations of an `mv` call (the original `dsts`, with a fresh `f64` lane for each unboxed slot) and the re-boxing
// of those slots. Returns `(dsts insts-rev used cnt)`.
func xaAirIpaMvDsts(cls any, dsts any, src any, used any, cnt int64, nd any, acc any) any {
	if (cls == nil) {
		return []any{reverse(nd), acc, used, cnt}
	} else if alEq(alHead(cls), alSym("f64")) {
		fr := xaAirOptFreshVar("ipa_f", cnt, used)
		return xaAirIpaMvDsts(
			alTail(cls),
			alTail(dsts),
			src,
			alPut(used, alHead(fr), true),
			alTail(fr),
			alCons([]any{alHead(fr), "f64"}, nd),
			alCons(xaAirMkInst(
				[]any{[]any{xaAirVDstName(alHead(dsts)), "val"}},
				"h.f64.box",
				[]any{[]any{alSym("var"), alHead(fr)}},
				[]any{[]any{"kind", "f64"}},
				src,
				nil,
			), acc),
		)
	} else {
		return xaAirIpaMvDsts(alTail(cls), alTail(dsts), src, used, cnt, alCons(alHead(dsts), nd), acc)
	}
}

// Call-site entry of `ins` in caller `caller`: `(callee spec)` for a plain direct `call` of a callee with a spec other
// than `caller` itself, whose capabilities, arguments and `val` results match, or nil.
func xaAirIpaSiteSpec(ins any, caller any, vt any, ccaps any, st any) any {
	args := xaAirInstArgs(ins)
	hname := func() any {
		if (alEqual(alStr(xaAirInstOp(ins)), "call") &&
			pairp(args) &&
			alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
			return alStr(xaAirVOpArg1(alHead(args)))
		} else {
			return nil
		}
	}()
	sp := func() any { if ((hname == nil) || alEqual(hname, xaAirFnName(caller))) { return nil }; return alGet(nth(1, st), hname) }()
	hfn := func() any { if ((!pairp(sp)) || alEq(sp, alSym("none")) || alEq(sp, alSym("pending"))) { return nil }; return alGet(nth(0, st), hname) }()
	if ((!(hfn == nil)) &&
		alTruthy(xaAirIpaCallOkP(ins, vt)) &&
		alTruthy(xaAirCapAllowedP(
			func() any {
				c := xaAirFnCaps(hfn)
				if numberp(c) {
					return c
				} else {
					return 0
				}
			}(),
			ccaps,
		)) &&
		alTruthy(xaAirOptHInlineArgsMatchP(alTail(args), xaAirFnParams(hfn), vt)) &&
		alTruthy(xaAirOptHInlineDstsMatchP(xaAirInstDsts(ins), xaAirFnRets(hfn)))) {
		return []any{hname, sp}
	} else {
		return nil
	}
}

// Block under construction `(name params attrs insts-rev)` with `ins` appended.
func xaAirIpaRcPush(cur any, ins any) any {
	return []any{nth(0, cur), nth(1, cur), nth(2, cur), alCons(ins, nth(3, cur))}
}

// Block under construction with the reversed instructions `insts-rev` appended.
func xaAirIpaRcPushAll(cur any, instsRev any) any {
	return []any{nth(0, cur), nth(1, cur), nth(2, cur), xaAppendFast(instsRev, nth(3, cur))}
}

// Finished block of `cur` ending in `term` (the rebuild renumbers ids).
func xaAirIpaRcClose(cur any, term any) any {
	return xaAirMkBlk(0, nth(0, cur), nth(1, cur), xaAirListToVec(reverse(nth(3, cur))), term, nth(2, cur))
}

// Fresh block names for `k` blocks. Returns `(names used cnt)`.
func xaAirIpaFreshBlks(k int64, used any, cnt int64, acc any) any {
	if (k <= 0) {
		return []any{reverse(acc), used, cnt}
	} else {
		fr := xaAirOptFreshVar("ipa_rb", cnt, used)
		return xaAirIpaFreshBlks(
			alWrap((k - 1)),
			alPut(used, alHead(fr), true),
			alTail(fr),
			alCons(alHead(fr), acc),
		)
	}
}

// Dispatch arm rebuilding the `mix` record with constant `tag` from the call `lanes` (the tag lane first) and jumping
// to `kname` with it. Returns `(block used cnt)`.
func xaAirIpaRcArm(sp any, tag any, lanes any, aname any, kname any, src any, attrs any, used any, cnt int64) any {
	er := xaAirIpaReconElems(
		alCons([]any{alSym("const"), tag}, alTail(nth(3, sp))),
		alTail(lanes),
		tag,
		src,
		used,
		cnt,
		nil,
		nil,
	)
	fr := xaAirOptFreshVar("ipa_r", nth(3, er), nth(2, er))
	rr := xaAirIpaReconRec(
		sp,
		[]any{alHead(fr), "val"},
		nth(0, er),
		src,
		alPut(nth(2, er), alHead(fr), true),
		alTail(fr),
		nth(1, er),
	)
	term := xaAirMkTerm(
		"jump",
		[]any{[]any{alSym("blk-ref"), kname, []any{[]any{alSym("var"), alHead(fr)}}}},
		src,
		nil,
	)
	return []any{xaAirIpaRcClose([]any{aname, nil, attrs, nth(0, rr)}, term), nth(1, rr), nth(2, rr)}
}

// Test instructions (reversed onto `acc`) and branch of one dispatch step: `tag-lane == tag` goes to `then`.
// Returns `(insts-rev term used cnt)`.
func xaAirIpaRcTest(tag any, tagLane any, then any, els any, src any, used any, cnt int64, acc any) any {
	f1 := xaAirOptFreshVar("ipa_k", cnt, used)
	u1 := alPut(used, alHead(f1), true)
	f2 := xaAirOptFreshVar("ipa_q", alTail(f1), u1)
	return []any{
		alCons(xaAirMkInst(
			[]any{[]any{alHead(f2), "b1"}},
			"h.eq",
			[]any{tagLane, []any{alSym("var"), alHead(f1)}},
			nil,
			src,
			nil,
		), alCons(xaAirMkInst([]any{[]any{alHead(f1), "val"}}, "h.const", []any{tag}, nil, src, nil), acc)),
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), alHead(f2)},
				[]any{alSym("blk-ref"), then, nil},
				[]any{alSym("blk-ref"), els, nil},
			},
			src,
			nil,
		),
		alPut(u1, alHead(f2), true),
		alTail(f2),
	}
}

// Emits the dispatch of the remaining tags `tags` (arm names `anames`, test block names `tnames`): `cur` is closed with
// the test of the first tag, the later tests and every arm are added to `out`. Returns `(out used cnt)`.
func xaAirIpaRcChain(sp any, tags any, anames any, tnames any, lanes any, kname any, cur any, out any, src any, attrs any, used any, cnt int64) any {
	ar := xaAirIpaRcArm(sp, alHead(tags), lanes, alHead(anames), kname, src, attrs, used, cnt)
	if (alTail(tags) == nil) {
		return []any{
			alCons(nth(0, ar), alCons(xaAirIpaRcClose(
				cur,
				xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), alHead(anames), nil}}, src, nil),
			), out)),
			nth(1, ar),
			nth(2, ar),
		}
	} else {
		els := func() any { if (alTail(alTail(tags)) == nil) { return alHead(alTail(anames)) }; return alHead(tnames) }()
		tr := xaAirIpaRcTest(
			alHead(tags),
			alHead(lanes),
			alHead(anames),
			els,
			src,
			nth(1, ar),
			nth(2, ar),
			nth(3, cur),
		)
		closed := xaAirIpaRcClose([]any{nth(0, cur), nth(1, cur), nth(2, cur), nth(0, tr)}, nth(1, tr))
		out1 := alCons(nth(0, ar), alCons(closed, out))
		if (alTail(alTail(tags)) == nil) {
			lr := xaAirIpaRcArm(
				sp,
				alHead(alTail(tags)),
				lanes,
				alHead(alTail(anames)),
				kname,
				src,
				attrs,
				nth(2, tr),
				nth(3, tr),
			)
			return []any{alCons(nth(0, lr), out1), nth(1, lr), nth(2, lr)}
		} else {
			return xaAirIpaRcChain(
				sp,
				alTail(tags),
				alTail(anames),
				alTail(tnames),
				lanes,
				kname,
				[]any{alHead(tnames), nil, attrs, nil},
				out1,
				src,
				attrs,
				nth(2, tr),
				nth(3, tr),
			)
		}
	}
}

// Rewrites call `ins` (callee `snm`, spec `sp`) onto block `cur`: an `mv` or plain aggregate site in place; a `mix`
// site closes `cur` with its tag dispatch and continues in a fresh block taking the record. Returns
// `(cur out used cnt)`.
func xaAirIpaRcSite(ins any, snm any, sp any, cur any, out any, attrs any, used any, cnt int64) any {
	dsts := xaAirInstDsts(ins)
	src := xaAirInstSrc(ins)
	tys := xaAirIpaSpecRets(sp)
	cattrs := func() any { if (xaListLen(tys) >= 2) { return []any{[]any{"mv-exact", true}} }; return nil }()
	cargs := alCons([]any{alSym("imm-sym"), snm}, alTail(xaAirInstArgs(ins)))
	if alEq(alHead(sp), alSym("mv")) {
		md := xaAirIpaMvDsts(nth(1, sp), dsts, src, used, cnt, nil, nil)
		cins := xaAirMkInst(nth(0, md), "call", cargs, nil, src, cattrs)
		return []any{
			xaAirIpaRcPushAll(cur, xaAppendFast(nth(1, md), []any{cins})),
			out,
			nth(2, md),
			nth(3, md),
		}
	} else {
		fd := xaAirIpaFreshDsts(tys, used, cnt, nil, nil)
		cins := xaAirMkInst(nth(0, fd), "call", cargs, nil, src, cattrs)
		cur1 := xaAirIpaRcPush(cur, cins)
		if (nth(5, sp) == nil) {
			er := xaAirIpaReconElems(nth(3, sp), nth(1, fd), nil, src, nth(2, fd), nth(3, fd), nil, nil)
			rr := xaAirIpaReconRec(sp, alHead(dsts), nth(0, er), src, nth(2, er), nth(3, er), nth(1, er))
			return []any{xaAirIpaRcPushAll(cur1, nth(0, rr)), out, nth(1, rr), nth(2, rr)}
		} else {
			m := xaListLen(nth(5, sp))
			bn := xaAirIpaFreshBlks(alWrap((alWrap((m + alWrap((m - 2)))) + 1)), nth(2, fd), nth(3, fd), nil)
			names := nth(0, bn)
			kname := alHead(names)
			anames := xaAirIpaTake(alTail(names), m, nil)
			tnames := xaAirIpaDrop(alTail(names), m)
			cr := xaAirIpaRcChain(
				sp,
				nth(5, sp),
				anames,
				tnames,
				nth(1, fd),
				kname,
				cur1,
				out,
				src,
				attrs,
				nth(1, bn),
				nth(2, bn),
			)
			return []any{
				[]any{kname, []any{[]any{xaAirVDstName(alHead(dsts)), "val"}}, attrs, nil},
				nth(0, cr),
				nth(1, cr),
				nth(2, cr),
			}
		}
	}
}

// First `k` elements of `xs`.
func xaAirIpaTake(xs any, k int64, acc any) any {
	if ((k <= 0) || (xs == nil)) {
		return reverse(acc)
	} else {
		return xaAirIpaTake(alTail(xs), alWrap((k - 1)), alCons(alHead(xs), acc))
	}
}

// `xs` without its first `k` elements.
func xaAirIpaDrop(xs any, k int64) any {
	if ((k <= 0) || (xs == nil)) {
		return xs
	} else {
		return xaAirIpaDrop(alTail(xs), alWrap((k - 1)))
	}
}

// True when an aggregate call site with destination record `r` may be rewritten under spec `sp` in caller context `cx`:
// the record must not escape, and a `mix` site needs a caller whose blocks may be split.
func xaAirIpaAggSiteOkP(sp any, r any, cx any) any {
	return alAnd(
		(!(alTruthy(xaAirIpaVarEscapesP(nth(2, cx), 0, nth(3, cx), alPut(map[any]any{}, r, true))))),
		func() any {
			return alOr((nth(5, sp) == nil), func() any { return nth(5, cx) })
		},
	)
}

// Rewrites the call sites of `insts` from `i` in the non-cold caller block `blk` (`cx` = `(caller ccaps cblocks cnb vt
// split-ok)`): `cur` is the block being built `(name params attrs insts-rev)` and `out` the finished blocks
// (reversed). Returns `(out st used cnt chg)`.
func xaAirIpaRcInsts(insts any, i int64, n int64, blk any, cx any, cur any, out any, st any, used any, cnt int64, chg any) any {
	if (i >= n) {
		return []any{alCons(xaAirIpaRcClose(cur, xaAirBlkTerm(blk)), out), st, used, cnt, chg}
	} else {
		ins := alVecRef(insts, i)
		ss := func() any { if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")) { return nil }; return xaAirIpaSiteSpec(ins, nth(0, cx), nth(4, cx), nth(1, cx), st) }()
		sp := func() any { if (ss == nil) { return nil }; return nth(1, ss) }()
		ok := alAnd(
			(!(sp == nil)),
			func() any {
				return alOr(
					alEq(alHead(sp), alSym("mv")),
					func() any {
						return xaAirIpaAggSiteOkP(sp, xaAirVDstName(alHead(xaAirInstDsts(ins))), cx)
					},
				)
			},
		)
		sr := func() any { if alTruthy(ok) { return xaAirIpaGetRetSpec(nth(0, ss), xaAirFnAttrs(nth(0, cx)), st) }; return nil }()
		if (sr == nil) {
			return xaAirIpaRcInsts(
				insts,
				alWrap((i + 1)),
				n,
				blk,
				cx,
				xaAirIpaRcPush(cur, ins),
				out,
				st,
				used,
				cnt,
				chg,
			)
		} else {
			r := xaAirIpaRcSite(
				ins,
				alHead(sr),
				sp,
				cur,
				out,
				func() any { if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")) { return []any{"cold"} }; return nil }(),
				used,
				cnt,
			)
			return xaAirIpaRcInsts(
				insts,
				alWrap((i + 1)),
				n,
				blk,
				cx,
				nth(0, r),
				nth(1, r),
				alTail(sr),
				nth(2, r),
				nth(3, r),
				true,
			)
		}
	}
}

// Rewrites the call sites of every block of the caller from `b`. Returns `(blocks-rev st used cnt chg)`.
func xaAirIpaRcBlks(blocks any, b int64, nb int64, cx any, st any, used any, cnt int64, acc any, chg any) any {
	if (b >= nb) {
		return []any{acc, st, used, cnt, chg}
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		r := xaAirIpaRcInsts(
			insts,
			0,
			alLen(insts),
			blk,
			cx,
			[]any{xaAirBlkName(blk), xaAirBlkParams(blk), xaAirBlkAttrs(blk), nil},
			nil,
			st,
			used,
			cnt,
			nil,
		)
		return xaAirIpaRcBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			cx,
			nth(1, r),
			nth(2, r),
			nth(3, r),
			func() any { if alTruthy(nth(4, r)) { return xaAppendFast(nth(0, r), acc) }; return alCons(blk, acc) }(),
			alOr(chg, func() any { return nth(4, r) }),
		)
	}
}

// True when a caller may have blocks split at call sites: no handler block and no catch, arena or `h.case` op.
func xaAirIpaSplitOkP(blocks any, b int64, nb int64) any {
	if (b >= nb) {
		return true
	} else if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(alVecRef(blocks, b)), "handler")) {
		return nil
	} else if alTruthy(xaAirIpaRegionInstsP(xaAirBlkInsts(alVecRef(blocks, b)), 0)) {
		return nil
	} else {
		return xaAirIpaSplitOkP(blocks, alWrap((b + 1)), nb)
	}
}

// True when an instruction of `insts` from `i` opens or closes a catch or arena region or is an `h.case`.
func xaAirIpaRegionInstsP(insts any, i int64) any {
	if (i >= alLen(insts)) {
		return nil
	} else if alTruthy(func() any {
		op := alStr(xaAirInstOp(alVecRef(insts, i)))
		return alOr(xaAirSroaBxRegionOpP(op), func() any { return alEqual(op, "h.case") })
	}()) {
		return true
	} else {
		return xaAirIpaRegionInstsP(insts, alWrap((i + 1)))
	}
}

// Adds every block name of `blocks` from `b` to the name set `used`.
func xaAirIpaBlkNames(blocks any, b int64, nb int64, used any) any {
	if (b >= nb) {
		return used
	} else {
		return xaAirIpaBlkNames(
			blocks,
			alWrap((b + 1)),
			nb,
			alPut(used, xaAirBlkName(alVecRef(blocks, b)), true),
		)
	}
}

// Applies return-value rewriting to the call sites of one `-O2` (`loop-opt`) caller.
func xaAirIpaRetCaller(fn any, st any) any {
	if (!alTruthy(xaAirIpaLoopOptP(fn))) {
		return alCons(fn, st)
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		vt := xaAirFnValtbl(fn)
		ccaps := func() any {
			c := xaAirFnCaps(fn)
			if numberp(c) {
				return c
			} else {
				return 0
			}
		}()
		cx := []any{fn, ccaps, blocks, nb, vt, xaAirIpaSplitOkP(blocks, 0, nb)}
		used := xaAirIpaBlkNames(
			blocks,
			0,
			nb,
			func() any { if mapp(vt) { return vt }; return map[any]any{} }(),
		)
		r := xaAirIpaRcBlks(blocks, 0, nb, cx, st, used, 0, nil, nil)
		if alTruthy(nth(4, r)) {
			return alCons(xaAirOptRebuildFn(fn, xaAirListToVec(reverse(nth(0, r)))), nth(1, r))
		} else {
			return alCons(fn, nth(1, r))
		}
	}
}

// True when a block of `blocks` from `b` is a `loop-header` (the caller is a loop).
func xaAirIpaLoopFnP(blocks any, b int64, nb int64) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(alVecRef(blocks, b)), "loop-header")) {
		return true
	} else {
		return xaAirIpaLoopFnP(blocks, alWrap((b + 1)), nb)
	}
}

// One Pass B sweep over `fs` rewriting the callers whose loop-ness is `loops` (loops first, so the module clone
// budget goes to the call sites that repeat). Returns `(funcs st changed)`.
func xaAirIpaRetSroaLoop(fs any, loops any, st any, acc any, chg any) any {
	if (fs == nil) {
		return []any{reverse(acc), st, chg}
	} else {
		fn := alHead(fs)
		blks := xaAirFnBlocks(fn)
		r := func() any { if alEq(loops, xaAirIpaLoopFnP(blks, 0, alLen(blks))) { return xaAirIpaRetCaller(fn, st) }; return alCons(fn, st) }()
		nfn := alHead(r)
		return xaAirIpaRetSroaLoop(
			alTail(fs),
			loops,
			alTail(r),
			alCons(nfn, acc),
			alOr(chg, func() any { return (!(alEq(nfn, fn))) }),
		)
	}
}

// True when some name of `ks` has a spec in `specs`.
func xaAirIpaAnySpecP(ks any, specs any) any {
	if (ks == nil) {
		return nil
	} else if pairp(alGet(specs, alHead(ks))) {
		return true
	} else {
		return xaAirIpaAnySpecP(alTail(ks), specs)
	}
}

// Pass B entry point: unboxes the returns of the callees of `-O2` (`loop-opt`) callers (module data kinds
// `data-kinds` name the `f64` literals).
func xaAirIpaRetSroa(funcs any, dataKinds any) any {
	fm := xaAirSroaFnMap(funcs, map[any]any{})
	lcs := xaAirIpaRetLocals(
		mapKeys(xaAirIpaCalledNames(funcs, map[any]any{})),
		fm,
		dataKinds,
		map[any]any{},
		map[any]any{},
	)
	if (alLen(lcs) == 0) {
		return funcs
	} else {
		specs := xaAirIpaSpecFix(mapKeys(lcs), lcs, map[any]any{}, fm, alWrap((alLen(lcs) + 1)))
		if (!(alTruthy(xaAirIpaAnySpecP(mapKeys(specs), specs)))) {
			return funcs
		} else {
			p1 := xaAirIpaRetSroaLoop(funcs, true, []any{fm, specs, map[any]any{}, 0, 0, 0, nil, lcs}, nil, nil)
			p2 := xaAirIpaRetSroaLoop(nth(0, p1), nil, nth(1, p1), nil, nil)
			c1 := reverse(nth(6, nth(1, p2)))
			st2 := xaAirIpaStNewFns(nth(1, p2), nil)
			p3 := xaAirIpaRetSroaLoop(c1, true, st2, nil, nil)
			p4 := xaAirIpaRetSroaLoop(nth(0, p3), nil, nth(1, p3), nil, nil)
			if (alTruthy(nth(2, p1)) || alTruthy(nth(2, p2))) {
				return xaAppendFast(nth(0, p2), xaAppendFast(nth(0, p4), reverse(nth(6, nth(1, p4)))))
			} else {
				return funcs
			}
		}
	}
}

// Pass B state `st` with its list of new clones replaced by `fns`.
func xaAirIpaStNewFns(st any, fns any) any {
	return []any{nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), nth(5, st), fns, nth(7, st)}
}

// Operand `op` as a comparable immediate (a fixnum, symbol, `nil` or `t`), or nil.
func xaAirSroaTtImm(op any) any {
	tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
	if alEq(tag, alSym("imm-i")) {
		if (xaAirSroaImmInt(op) == nil) {
			return nil
		} else {
			return op
		}
	} else if (alEq(tag, alSym("imm-sym")) || alEq(tag, alSym("imm-nil")) || alEq(tag, alSym("imm-t"))) {
		return op
	} else {
		return nil
	}
}

// Value of operand `op` during a thread walk: its binding in `env` (an operand, `(cst imm)` for a skipped `h.const`, or
// 'true / 'false for a decided test), then the `h.const` immediate `cvm` records for a variable, else the operand.
func xaAirSroaTtVal(op any, env any, cvm any) any {
	nm := xaAirSroaVname(op)
	v0 := func() any { if ((!(nm == nil)) && alHas(env, nm)) { return alGet(env, nm) }; return op }()
	v := func() any { if (pairp(v0) && alEq(alHead(v0), alSym("cst"))) { return nth(1, v0) }; return v0 }()
	vn := func() any { if symbolp(v) { return nil }; return xaAirSroaVname(v) }()
	if ((!(vn == nil)) && alHas(cvm, vn)) {
		return alGet(cvm, vn)
	} else {
		return v
	}
}

// Truth ('true / 'false) of `h.eq` on two walk values, decided like AIR-H constant folding (`xa-air-opt-h-eval-eq`:
// symbols compare case-insensitively and `t` is the symbol `t`), or nil unless both are comparable immediates.
func xaAirSroaTtEq(a any, b any) any {
	ia := func() any { if symbolp(a) { return nil }; return xaAirSroaTtImm(a) }()
	ib := func() any { if symbolp(b) { return nil }; return xaAirSroaTtImm(b) }()
	if ((ia == nil) || (ib == nil)) {
		return nil
	} else {
		r := xaAirOptHEvalEq(ia, ib, map[any]any{})
		if (r == nil) {
			return nil
		} else if alTruthy(alTail(r)) {
			return alSym("true")
		} else {
			return alSym("false")
		}
	}
}

// Walk environment after the constant and test instructions of a skipped block: constants bind `(cst imm)` (their
// immediate for tests only: an edge argument never becomes an immediate, which a `val` parameter would read as a raw
// word), decided tests their truth and undecided ones their own name. Returns nil at any other instruction (the walk
// stops before such a block).
func xaAirSroaTtInsts(insts any, i any, n any, env any, cvm any) any {
	if (i >= n) {
		return env
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		d := xaAirSroaDst1(ins)
		args := xaAirInstArgs(ins)
		if ((d == nil) || (!pairp(args))) {
			return nil
		} else if alEqual(op, "h.const") {
			c := xaAirSroaTtImm(alHead(args))
			return xaAirSroaTtInsts(
				insts,
				alWrap((i + 1)),
				n,
				alPut(env, d, func() any { if (c == nil) { return []any{alSym("var"), d} }; return []any{alSym("cst"), c} }()),
				cvm,
			)
		} else if ((alEqual(op, "h.eq") || alEqual(op, "h.ne")) && pairp(alTail(args))) {
			r := xaAirSroaTtEq(xaAirSroaTtVal(nth(0, args), env, cvm), xaAirSroaTtVal(nth(1, args), env, cvm))
			return xaAirSroaTtInsts(
				insts,
				alWrap((i + 1)),
				n,
				alPut(env, d, func() any {
					if (r == nil) {
						return []any{alSym("var"), d}
					} else if alEqual(op, "h.eq") {
						return r
					} else if alEq(r, alSym("true")) {
						return alSym("false")
					} else {
						return alSym("true")
					}
				}()),
				cvm,
			)
		} else {
			return nil
		}
	}
}

// Edge arguments `args` under the walk environment (a decided test or a skipped constant stands for its own,
// region-local, name, which the safety check then rejects).
func xaAirSroaTtArgs(args any, env any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		nm := xaAirSroaVname(a)
		v := func() any { if ((!(nm == nil)) && alHas(env, nm)) { return alGet(env, nm) }; return a }()
		return xaAirSroaTtArgs(
			alTail(args),
			env,
			alCons(func() any { if (symbolp(v) || alEq(alHead(v), alSym("cst"))) { return a }; return v }(), acc),
		)
	}
}

// Successor edge `(name args decided)` of a skipped block's terminator under `env`: a `jump`, or the arm of a `br`
// whose condition the walk decided. Nil for any other terminator or an undecided `br`.
func xaAirSroaTtNext(term any, env any) any {
	op := alStr(xaAirTermOp(term))
	args := xaAirTermArgs(term)
	c := func() any { if (alEqual(op, "br") && pairp(args)) { return xaAirSroaTtVal(alHead(args), env, map[any]any{}) }; return nil }()
	e := func() any {
		if alEqual(op, "jump") {
			return alHead(args)
		} else if alEq(c, alSym("true")) {
			return nth(1, args)
		} else if alEq(c, alSym("false")) {
			return nth(2, args)
		} else {
			return nil
		}
	}()
	if alEq(xaAirVOpTag(e), alSym("blk-ref")) {
		return []any{nth(1, e), xaAirSroaTtArgs(nth(2, e), env, nil), (!(alEqual(op, "jump")))}
	} else {
		return nil
	}
}

// Binds block parameters to the walk values of their edge arguments.
func xaAirSroaTtBind(ps any, args any, env any) any {
	if ((ps == nil) || (args == nil)) {
		return env
	} else {
		return xaAirSroaTtBind(alTail(ps), alTail(args), alPut(env, xaAirVParamName(alHead(ps)), alHead(args)))
	}
}

// Follows the edge into block `name` carrying `args` (`cx` = `(blocks blkidx inc badt cvm)`). The first block (the
// join) may have any number of predecessors; each later one is skipped only when the previous block is its sole
// predecessor and it holds nothing but constants and tests. Returns `(target targs decided region)` for the first block
// the walk cannot skip, or nil to abort (a loop header, a special block, an arity mismatch, a cycle, or too long a
// chain). A loop header is never walked through: the retargeted edge would enter its loop below the header, leaving a
// cycle without one.
func xaAirSroaTtWalk(name any, args any, env any, cx any, steps int64, decided any, region any) any {
	bi := alGet(nth(1, cx), name)
	blk := func() any { if (bi == nil) { return nil }; return alVecRef(nth(0, cx), bi) }()
	first := (alLen(region) == 0)
	if ((blk == nil) ||
		alHas(nth(3, cx), name) ||
		alHas(region, name) ||
		(steps <= 0) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "loop-header")) ||
		(!(xaListLen(xaAirBlkParams(blk)) == xaListLen(args)))) {
		return nil
	} else {
		single := alOr(first, func() any { return (xaListLen(alGet(nth(2, cx), name)) == 1) })
		insts := xaAirBlkInsts(blk)
		env1 := xaAirSroaTtBind(xaAirBlkParams(blk), args, env)
		env2 := func() any { if alTruthy(single) { return xaAirSroaTtInsts(insts, 0, alLen(insts), env1, nth(4, cx)) }; return nil }()
		nx := func() any { if (env2 == nil) { return nil }; return xaAirSroaTtNext(xaAirBlkTerm(blk), env2) }()
		if (!(nx == nil)) {
			return xaAirSroaTtWalk(
				nth(0, nx),
				nth(1, nx),
				env2,
				cx,
				alWrap((steps - 1)),
				alOr(decided, func() any { return nth(2, nx) }),
				alPut(region, name, true),
			)
		} else if alTruthy(first) {
			return nil
		} else {
			return []any{name, args, decided, region}
		}
	}
}

// Adds the parameters and destinations of the region blocks `names` to the set `s`.
func xaAirSroaTtDefs(names any, cx any, s any) any {
	if (names == nil) {
		return s
	} else {
		blk := alVecRef(nth(0, cx), alGet(nth(1, cx), alHead(names)))
		return xaAirSroaTtDefs(
			alTail(names),
			cx,
			xaAirSroaDefsInsts(
				xaAirBlkInsts(blk),
				0,
				alLen(xaAirBlkInsts(blk)),
				xaAirSroaDefsDsts(xaAirBlkParams(blk), s),
			),
		)
	}
}

// True when an operand of `ops` (block-reference arguments included) names a member of `rn`.
func xaAirSroaTtOpsUseP(ops any, rn any) any {
	if (ops == nil) {
		return nil
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if (alEq(tag, alSym("var")) && alHas(rn, nth(1, op))) {
			return true
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaTtOpsUseP(xaAppendFast(nth(2, op), alTail(ops)), rn)
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaTtOpsUseP(alCons(nth(2, op), alTail(ops)), rn)
		} else {
			return xaAirSroaTtOpsUseP(alTail(ops), rn)
		}
	}
}

// True when a `len-of` fact of `facts` names a member of `rn`.
func xaAirSroaTtFactsUseP(facts any, rn any) any {
	if (facts == nil) {
		return nil
	} else if (pairp(alHead(facts)) &&
		alEqual(alHead(alHead(facts)), "len-of") &&
		alHas(rn, nth(1, alHead(facts)))) {
		return true
	} else {
		return xaAirSroaTtFactsUseP(alTail(facts), rn)
	}
}

// True when an instruction of `insts` from `i` reads a member of `rn`.
func xaAirSroaTtInstsUseP(insts any, i any, n any, rn any) any {
	if (i >= n) {
		return nil
	} else if (alTruthy(xaAirSroaTtOpsUseP(xaAirInstArgs(alVecRef(insts, i)), rn)) ||
		alTruthy(xaAirSroaTtFactsUseP(xaAirInstFacts(alVecRef(insts, i)), rn))) {
		return true
	} else {
		return xaAirSroaTtInstsUseP(insts, alWrap((i + 1)), n, rn)
	}
}

// True when the facts of a block parameter of `ps` name a member of `rn` (a `len-of` fact).
func xaAirSroaTtParamsUseP(ps any, rn any) any {
	if (ps == nil) {
		return nil
	} else if alTruthy(xaAirSroaTtFactsUseP(
		func() any { if (pairp(alTail(alHead(ps))) && pairp(alTail(alTail(alHead(ps))))) { return nth(2, alHead(ps)) }; return nil }(),
		rn,
	)) {
		return true
	} else {
		return xaAirSroaTtParamsUseP(alTail(ps), rn)
	}
}

// Worklist search from the thread target: true when a block reachable without entering the region reads a region
// name in an instruction, a terminator or a parameter fact (the retargeted edge would bypass its definition).
func xaAirSroaTtUnsafeP(work any, cx any, region any, rn any, seen any) any {
	if (work == nil) {
		return nil
	} else {
		nm := alHead(work)
		bi := alGet(nth(1, cx), nm)
		if (alHas(seen, nm) || alHas(region, nm) || (bi == nil)) {
			return xaAirSroaTtUnsafeP(alTail(work), cx, region, rn, seen)
		} else {
			blk := alVecRef(nth(0, cx), bi)
			insts := xaAirBlkInsts(blk)
			if (alTruthy(xaAirSroaTtInstsUseP(insts, 0, alLen(insts), rn)) ||
				alTruthy(xaAirSroaTtParamsUseP(xaAirBlkParams(blk), rn)) ||
				alTruthy(xaAirSroaTtOpsUseP(xaAirTermArgs(xaAirBlkTerm(blk)), rn))) {
				return true
			} else {
				return xaAirSroaTtUnsafeP(
					xaAppendFast(xaAirSroaSuccNames(blk, map[any]any{}), alTail(work)),
					cx,
					region,
					rn,
					alPut(seen, nm, true),
				)
			}
		}
	}
}

// Threaded replacement of the edge `e` leaving block `pname`, or nil: the walk must decide a branch, end at an
// ordinary block other than `pname` that is not a loop header, pass it only values defined outside the region, and no
// block it reaches without re-entering the region may read a region name.
func xaAirSroaTtEdge(e any, pname any, cx any) any {
	w := func() any { if alEq(xaAirVOpTag(e), alSym("blk-ref")) { return xaAirSroaTtWalk(nth(1, e), nth(2, e), map[any]any{}, cx, 12, nil, map[any]any{}) }; return nil }()
	if ((w == nil) || (!(alTruthy(nth(2, w)))) || alEqual(nth(0, w), pname) || alHas(nth(3, w), pname)) {
		return nil
	} else {
		tb := alVecRef(nth(0, cx), alGet(nth(1, cx), nth(0, w)))
		rn := xaAirSroaTtDefs(mapKeys(nth(3, w)), cx, map[any]any{})
		if (alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(tb), "loop-header")) ||
			alTruthy(xaAirSroaTtOpsUseP(nth(1, w), rn)) ||
			alTruthy(xaAirSroaTtUnsafeP([]any{nth(0, w)}, cx, nth(3, w), rn, map[any]any{}))) {
			return nil
		} else {
			return []any{alSym("blk-ref"), nth(0, w), nth(1, w)}
		}
	}
}

// Terminator arguments `ops` with the first threadable block reference replaced. Returns `(ops . changed)`.
func xaAirSroaTtTermOps(ops any, pname any, cx any, acc any) any {
	if (ops == nil) {
		return alCons(reverse(acc), nil)
	} else {
		ne := xaAirSroaTtEdge(alHead(ops), pname, cx)
		if (ne == nil) {
			return xaAirSroaTtTermOps(alTail(ops), pname, cx, alCons(alHead(ops), acc))
		} else {
			return alCons(xaAppendFast(reverse(acc), alCons(ne, alTail(ops))), true)
		}
	}
}

// Blocks with the first threadable `jump` / `br` edge (from block `b`) retargeted, or nil when no edge threads.
func xaAirSroaTtScan(blocks any, b int64, nb int64, cx any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		op := alStr(xaAirTermOp(term))
		r := func() any { if (alEqual(op, "jump") || alEqual(op, "br")) { return xaAirSroaTtTermOps(xaAirTermArgs(term), xaAirBlkName(blk), cx, nil) }; return nil }()
		if ((r == nil) || (!alTruthy(alTail(r)))) {
			return xaAirSroaTtScan(blocks, alWrap((b + 1)), nb, cx)
		} else {
			return xaAirOptHMergeBlks(
				blocks,
				0,
				nb,
				alPut(map[any]any{}, b, xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					xaAirBlkInsts(blk),
					xaAirMkTerm(op, alHead(r), xaAirTermSrc(term), xaAirTermAttrs(term)),
					xaAirBlkAttrs(blk),
				)),
				nil,
			)
		}
	}
}

// Threads up to `fuel` edges, one per round over a freshly indexed CFG. Returns the new blocks, or nil if none threads.
func xaAirSroaTtLoop(blocks any, nb int64, blkidx any, cvm any, fuel int64, chg any) any {
	if (fuel <= 0) {
		if alTruthy(chg) {
			return blocks
		} else {
			return nil
		}
	} else {
		cfg := xaAirSroaCfgLoop(blocks, 0, nb, map[any]any{}, map[any]any{})
		r := xaAirSroaTtScan(blocks, 0, nb, []any{blocks, blkidx, alHead(cfg), alTail(cfg), cvm})
		if (r == nil) {
			if alTruthy(chg) {
				return blocks
			} else {
				return nil
			}
		} else {
			return xaAirSroaTtLoop(r, nb, blkidx, cvm, alWrap((fuel - 1)), true)
		}
	}
}

// Constant-tag jump threading of a handler-free function of at most 600 blocks (`fn` itself when nothing threads).
func xaAirSroaTtFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if ((nb < 3) || (nb > 600) || alTruthy(xaAirOptHasHandlerP(blocks, 0, nb))) {
		return fn
	} else {
		r := xaAirSroaTtLoop(
			blocks,
			nb,
			xaAirSroaBlkidx(blocks, 0, nb, map[any]any{}),
			xaAirSroaCvScan(blocks, 0, nb, map[any]any{}),
			8,
			nil,
		)
		if (r == nil) {
			return fn
		} else {
			return xaAirOptRebuildFn(fn, r)
		}
	}
}

// Adds, for each fact-free parameter of `ps` whose argument is a variable, `param -> argument` to `subst` and its index
// to the dropped list of block `bname` in `drop`. Returns `(subst . drop)`.
func xaAirSroaF1Params(ps any, args any, j int64, bname any, acc any) any {
	if ((ps == nil) || (args == nil)) {
		return acc
	} else {
		p := alHead(ps)
		a := alHead(args)
		ok := ((func() any { if (pairp(alTail(p)) && pairp(alTail(alTail(p)))) { return nth(2, p) }; return nil }() == nil) &&
			(!(xaAirSroaVname(a) == nil)) &&
			(!(alEqual(xaAirSroaVname(a), xaAirVParamName(p)))))
		return xaAirSroaF1Params(
			alTail(ps),
			alTail(args),
			alWrap((j + 1)),
			bname,
			func() any { if alTruthy(ok) { return alCons(alPut(alHead(acc), xaAirVParamName(p), a), alPut(alTail(acc), bname, alCons(j, alGet(alTail(acc), bname)))) }; return acc }(),
		)
	}
}

// Folding plan of blocks `b`.. with exactly one incoming terminator edge (`inc` maps a block to its incoming argument
// lists; entry, handler and instruction-target blocks excluded). Returns `(subst . drop)`.
func xaAirSroaF1Plan(blocks any, b int64, nb int64, inc any, badt any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		nm := xaAirBlkName(blk)
		es := alGet(inc, nm)
		return xaAirSroaF1Plan(
			blocks,
			alWrap((b + 1)),
			nb,
			inc,
			badt,
			func() any { if ((xaAirBlkParams(blk) == nil) || alHas(badt, nm) || (!pairp(es)) || (!(alTail(es) == nil))) { return acc }; return xaAirSroaF1Params(xaAirBlkParams(blk), alHead(es), 0, nm, acc) }(),
		)
	}
}

// Final operand of the substitution chain from `op` (at most `fuel` steps), or nil when the chain does not end within
// them (a cycle).
func xaAirSroaF1Final(op any, subst any, fuel int64) any {
	nm := xaAirSroaVname(op)
	rep := func() any { if (nm == nil) { return nil }; return alGet(subst, nm) }()
	if (rep == nil) {
		return op
	} else if (fuel <= 0) {
		return nil
	} else {
		return xaAirSroaF1Final(rep, subst, alWrap((fuel - 1)))
	}
}

// `subst` with every chain of `keys` resolved to its final operand, or nil when one does not end. Flattening first
// keeps the rewrite independent of `xa-air-sroa-resolve`'s fixed step bound, which a longer chain of folded
// single-predecessor parameters would exceed and leave a dropped parameter in use.
func xaAirSroaF1Flatten(keys any, subst any, out any) any {
	if (keys == nil) {
		return out
	} else {
		fin := xaAirSroaF1Final(alGet(subst, alHead(keys)), subst, alLen(subst))
		if (fin == nil) {
			return nil
		} else {
			return xaAirSroaF1Flatten(alTail(keys), subst, alPut(out, alHead(keys), fin))
		}
	}
}

// Replaces the fact-free parameters of every single-predecessor block by the arguments of its incoming edge (`fn`
// itself when none folds, or when a substitution chain is cyclic: unreachable blocks are pruned first, so none is).
func xaAirSroaF1Fn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	cfg := xaAirSroaCfgLoop(blocks, 0, nb, map[any]any{}, map[any]any{})
	pl := xaAirSroaF1Plan(blocks, 1, nb, alHead(cfg), alTail(cfg), alCons(map[any]any{}, map[any]any{}))
	flat := func() any { if (alLen(alHead(pl)) == 0) { return nil }; return xaAirSroaF1Flatten(mapKeys(alHead(pl)), alHead(pl), map[any]any{}) }()
	if (flat == nil) {
		return fn
	} else {
		return xaAirOptRebuildFn(
			fn,
			xaAirSroaRwBlocks(
				blocks,
				0,
				nb,
				xaAirSroaBlkidx(blocks, 0, nb, map[any]any{}),
				map[any]any{},
				[]any{map[any]any{}, flat, map[any]any{}, alTail(pl), map[any]any{}, nil},
				nil,
			),
		)
	}
}

// Parameter folding, constant folding and pruning, repeated (at most `fuel` more times) while one of them changes
// the function: a dispatch whose tag a fold made constant then loses its dead arm and its join a predecessor.
func xaAirSroaTtSettle(fn any, fuel int64) any {
	f1 := xaAirSroaF1Fn(fn)
	cf := xaAirOptHCfold(f1)
	pr := xaAirOptPruneUnreachable(cf)
	if ((fuel <= 0) || (alEq(f1, fn) && alEq(cf, f1) && alEq(pr, cf))) {
		return pr
	} else {
		return xaAirSroaTtSettle(pr, alWrap((fuel - 1)))
	}
}

// Constant-tag threading of `fn` followed by the settle loop, or `fn` itself when nothing threads.
func xaAirSroaTtClean(fn any) any {
	t1 := xaAirSroaTtFn(fn)
	if alEq(t1, fn) {
		return fn
	} else {
		return xaAirSroaTtSettle(xaAirOptPruneUnreachable(t1), 4)
	}
}

// Self-test fixture functions, part 1: an `f64` pair returner, its tailcall forwarder and their callers (unboxed
// `(f64 f64)` lanes), and a raw-f64-struct constructor read field by field (unboxed fields, no allocation left).
func xaAirIpaRetStSrcA() any {
	lo := "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
	return alCat("  (func rmv_loop ((a f64) (b f64)) -> (val val)\n", lo, "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n", "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (x1 f64) (l.fadd x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n", "    (block dn ()\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n      (= (by val) (h.f64.box y) (facts (kind f64)))\n", "      (ret bx by)))\n", "  (func rmv_fwd ((a f64) (b f64)) -> (val val)\n", lo, "    (block entry ((a f64) (b f64))\n      (tailcall (sym rmv_loop) a b)))\n", "  (func use_rmv ((a f64) (b f64)) -> (f64)\n", lo, "    (block entry ((a f64) (b f64))\n      (= ((p val) (q val)) (call (sym rmv_fwd) a b) (attr mv-exact t))\n", "      (= (u f64) (h.f64.unbox p))\n      (= (w f64) (h.f64.unbox q))\n      (= (s f64) (l.fadd u w))\n      (ret s)))\n", "  (func rv2_loop ((a f64) (b f64)) -> (val)\n", lo, "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n", "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (x1 f64) (l.fmul x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n", "    (block dn ()\n      (= (s val) (h.const (sym __struct_v2)))\n      (= (p ptr) (l.alloc (i 32) (i 8312)))\n", "      (l.store (type val) p (i 8) s)\n      (l.store (type f64) p (i 16) x)\n      (l.store (type f64) p (i 24) y)\n", "      (= (r val) (l.tag p (i 5)))\n      (ret r)))\n", "  (func use_rv2 ((a f64) (b f64)) -> (f64)\n", lo, "    (block entry ((a f64) (b f64))\n      (= (r val) (call (sym rv2_loop) a b))\n", "      (= (x f64) (l.load (type f64) r (i 11)))\n      (= (y f64) (l.load (type f64) r (i 19)))\n", "      (= (z f64) (l.fadd x y))\n      (ret z)))\n")
}

// Self-test fixture functions, part 2: a `Result`-shaped returner (`Ok` tag 7 with a fresh `f64` box, `Err` tag 8 with
// a symbol) read by a caller (a `(val val f64)` clone and a tag dispatch at the call site), the same returner whose
// record escapes (kept), and a join of two such records dispatched on their constant tags (threaded: no box left).
func xaAirIpaRetStSrcB() any {
	lo := "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
	return alCat("  (func rres_loop ((a f64) (n i64)) -> (val)\n", lo, "    (block entry ((a f64) (n i64))\n      (jump lp a n))\n", "    (block lp ((x f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (k1 i64) (l.sub k (i 1)))\n      (= (ng b1) (l.lt k1 (i 0)))\n      (br ng er lp2))\n", "    (block lp2 ()\n      (jump lp x k1))\n", "    (block er ()\n      (= (te val) (h.const (i 8)))\n      (= (m val) (h.const (sym oops)))\n", "      (= (e val) (h.vec.new te m))\n      (ret e))\n", "    (block dn ()\n      (= (to val) (h.const (i 7)))\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n", "      (= (o val) (h.vec.new to bx))\n      (ret o)))\n", "  (func use_rres ((a f64)) -> (val)\n", lo, "    (block entry ((a f64))\n      (= (r val) (call (sym rres_loop) a (i 2)))\n", "      (= (i1 val) (h.const (i 1)))\n      (= (pv val) (h.vec.ref r i1))\n      (ret pv)))\n", "  (func use_rres_esc ((a f64)) -> (val)\n", lo, "    (block entry ((a f64))\n      (= (r val) (call (sym rres_loop) a (i 2)))\n      (ret r)))\n", "  (func tt_join ((a f64) (f b1)) -> (f64)\n", lo, "    (block entry ((a f64) (f b1))\n      (br f ok er))\n", "    (block ok ()\n      (= (t1 val) (h.const (i 7)))\n      (= (bx val) (h.f64.box a) (facts (kind f64)))\n", "      (= (r1 val) (h.vec.new t1 bx))\n      (jump j r1))\n", "    (block er ()\n      (= (t2 val) (h.const (i 8)))\n      (= (m val) (h.const (sym oops)))\n", "      (= (r2 val) (h.vec.new t2 m))\n      (jump j r2))\n", "    (block j ((r val))\n      (= (i0 val) (h.const (i 0)))\n      (= (tg val) (h.vec.ref r i0))\n      (jump d tg))\n", "    (block d ((g val))\n      (= (k7 val) (h.const (i 7)))\n      (= (c b1) (h.eq g k7))\n      (br c hit miss))\n", "    (block hit ()\n      (= (i1 val) (h.const (i 1)))\n      (= (pv val) (h.vec.ref r i1))\n", "      (= (u f64) (h.f64.unbox pv))\n      (ret u))\n", "    (block miss ()\n      (= (w f64) (l.fadd a a))\n      (ret w))))\n")
}

// Self-test fixture functions, part 3: a loop whose back edge passes the constant its header dispatches on (never
// threaded past the header), a dispatch whose target block carries a `len-of` fact on a join parameter (never
// threaded), and an `f64` pair returner declared without the trap effect (its clone unboxes, so it gains it).
func xaAirIpaRetStSrcC() any {
	lo := "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
	return alCat("  (func tt_work ((x val)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val))\n      (ret x)))\n", "  (func tt_hdr ((k val) (tag val)) -> (val)\n", lo, "    (block entry ((k val) (tag val))\n      (jump hd k tag))\n", "    (block hd ((a val) (tv val))\n      (attrs loop-header)\n      (= (g val) (h.const (sym go)))\n", "      (= (c b1) (h.eq tv g))\n      (br c th el))\n", "    (block th ()\n      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym tt_work) z))\n", "      (= (n val) (h.const (i 999)))\n      (= (d b1) (h.eq r n))\n      (br d dn bk))\n", "    (block dn ()\n      (ret r))\n", "    (block bk ()\n      (= (o val) (h.const (i 1)))\n      (= (g2 val) (h.const (sym go)))\n      (jump hd o g2))\n", "    (block el ()\n      (= (q val) (h.const (i 0)))\n      (ret q)))\n", "  (func tt_lenf ((x val) (c b1)) -> (val)\n", lo, "    (block entry ((x val) (c b1))\n      (br c pa pb))\n", "    (block pa ()\n      (= (k7 val) (h.const (i 7)))\n      (jump jn k7 x))\n", "    (block pb ()\n      (= (k8 val) (h.const (i 8)))\n      (jump jn k8 x))\n", "    (block jn ((tv val) (v val))\n      (= (s7 val) (h.const (i 7)))\n      (= (e b1) (h.eq tv s7))\n", "      (br e (tg x) (ot x)))\n", "    (block tg ((w val ((len-of v))))\n      (ret w))\n", "    (block ot ((u val))\n      (ret u)))\n", "  (func rmv_nt ((a f64) (b f64)) -> (val val)\n    (attrs (effects read write alloc move hp div) loop-opt)\n", "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n", "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n", "    (block bd ()\n      (= (x1 f64) (l.fadd x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n", "    (block dn ()\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n      (= (by val) (h.f64.box y) (facts (kind f64)))\n", "      (ret bx by)))\n", "  (func use_rmv_nt ((a f64) (b f64)) -> (f64)\n", lo, "    (block entry ((a f64) (b f64))\n      (= ((p val) (q val)) (call (sym rmv_nt) a b) (attr mv-exact t))\n", "      (= (u f64) (h.f64.unbox p))\n      (= (w f64) (h.f64.unbox q))\n      (= (s f64) (l.fadd u w))\n      (ret s)))\n")
}

// Blocks `c<k>`..`c<n>` of the chain fixture, each passing its parameter to the next and the last returning it.
func xaAirIpaRetStChainBlks(k int64, n int64, acc any) any {
	if (k > n) {
		return acc
	} else {
		ks := alStr(k)
		hdr := alCat("    (block c", alCat(ks, alCat(" ((p", alCat(ks, " val))\n"))))
		term := func() any { if (k == n) { return alCat("      (ret p", alCat(ks, ")))\n")) }; return alCat("      (jump c", alCat(alStr(alWrap((k + 1))), alCat(" p", alCat(ks, "))\n")))) }()
		return xaAirIpaRetStChainBlks(alWrap((k + 1)), n, alCat(acc, alCat(hdr, term)))
	}
}

// Self-test fixture: `f1_chain`, a chain of `n` single-predecessor blocks each forwarding one parameter, longer than
// the step bound of `xa-air-sroa-resolve`, so folding them must flatten the substitution first.
func xaAirIpaRetStChainSrc(n int64) any {
	return alCat("  (func f1_chain ((x val)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n", alCat("    (block entry ((x val))\n      (jump c1 x))\n", xaAirIpaRetStChainBlks(1, n, "")))
}

// First block-reference target of the terminator of block `bname` in `fn`, or nil.
func xaAirIpaRetStTarget(fn any, bname any) any {
	blocks := xaAirFnBlocks(fn)
	bi := alGet(xaAirSroaBlkidx(blocks, 0, alLen(blocks), map[any]any{}), bname)
	ops := func() any { if (bi == nil) { return nil }; return xaAirTermArgs(xaAirBlkTerm(alVecRef(blocks, bi))) }()
	ref := xaAirIpaRetStFirstRef(ops)
	if (ref == nil) {
		return nil
	} else {
		return nth(1, ref)
	}
}

// First block reference among the terminator operands `ops`, or nil.
func xaAirIpaRetStFirstRef(ops any) any {
	if (ops == nil) {
		return nil
	} else if alEq(xaAirVOpTag(alHead(ops)), alSym("blk-ref")) {
		return alHead(ops)
	} else {
		return xaAirIpaRetStFirstRef(alTail(ops))
	}
}

// Operand returned by the last block of `fn`.
func xaAirIpaRetStLastRet(fn any) any {
	blocks := xaAirFnBlocks(fn)
	return alHead(xaAirTermArgs(xaAirBlkTerm(alVecRef(blocks, alWrap((alLen(blocks) - 1))))))
}

// Second half of the return-slot self-test: a 75-block parameter chain folds to the entry parameter and verifies,
// threading never passes a loop header or a `len-of` parameter fact naming a skipped value, and a clone that unboxes
// declares the trap effect. Returns the failing check names consed onto `acc`.
func xaAirIpaRetSelftestB(acc any) any {
	pr := xaAirParseStr(alCat("(air-module st_ipa_ret_b\n", alCat(xaAirIpaRetStSrcC(), alCat(xaAirIpaRetStChainSrc(75), ")\n"))))
	if alTruthy(xaAirErrP(pr)) {
		return alCons(alCat("ipa-ret-b-parse: ", alStr(alTail(pr))), acc)
	} else {
		m0 := alTail(pr)
		ch := xaAirSroaF1Fn(xaAirOptLicmStFindFn(m0, "f1_chain"))
		hd := xaAirSroaTtClean(xaAirOptLicmStFindFn(m0, "tt_hdr"))
		lf := xaAirSroaTtClean(xaAirOptLicmStFindFn(m0, "tt_lenf"))
		f1 := xaAirIpaRetSroa(xaAirModFuncs(m0), map[any]any{})
		nt := xaAirIpaRetStClone(f1, "rmv_nt")
		v0 := xaAirVerifyMod(m0)
		v1 := xaAirVerifyMod(xaAirIpaRetStMod(m0, []any{xaAirOptLicmStFindFn(m0, "tt_work"), ch, hd, lf}))
		v2 := xaAirVerifyMod(xaAirIpaRetStMod(m0, f1))
		return xaAppendFast(
			xaAirOptLicmStFails(
				[]any{
					xaAirOptLicmStCheck((!(alHead(v0) == nil)), "ipa-ret-b-fixture-verify"),
					xaAirOptLicmStCheck(
						alEqual(xaAirIpaRetStLastRet(ch), []any{alSym("var"), "x"}),
						"ipa-ret-f1-chain75-flattened",
					),
					xaAirOptLicmStCheck((!(alHead(v1) == nil)), "ipa-ret-f1-thread-verify"),
					xaAirOptLicmStCheck(
						alEqual(xaAirIpaRetStTarget(hd, "bk"), "hd"),
						"ipa-ret-thread-keeps-loop-header",
					),
					xaAirOptLicmStCheck(
						alEqual(xaAirIpaRetStTarget(lf, "pa"), "jn"),
						"ipa-ret-thread-param-fact-use",
					),
					xaAirOptLicmStCheck(
						((!(nt == nil)) && (!((xaAirFnEffects(nt) & xaAirEffBit("trap")) == 0))),
						"ipa-ret-clone-trap-effect",
					),
					xaAirOptLicmStCheck((!(alHead(v2) == nil)), "ipa-ret-b-out-verify"),
				},
				nil,
			),
			acc,
		)
	}
}

// Module `m0` with its functions replaced by `fs`.
func xaAirIpaRetStMod(m0 any, fs any) any {
	return xaAirMkMod(xaAirModName(m0), xaAirModData(m0), fs, xaAirModAttrs(m0))
}

// First Pass B clone in `fns` whose `ipa-owner` is `owner`, or nil.
func xaAirIpaRetStClone(fns any, owner any) any {
	if (fns == nil) {
		return nil
	} else if alEqual(xaAirVGetAttr(xaAirFnAttrs(alHead(fns)), "ipa-owner"), alCons(true, owner)) {
		return alHead(fns)
	} else {
		return xaAirIpaRetStClone(alTail(fns), owner)
	}
}

// Return types of the first function of `fns` whose `ipa-owner` attribute is `owner` (a Pass B clone), or nil.
func xaAirIpaRetStRets(fns any, owner any) any {
	if (fns == nil) {
		return nil
	} else if alEqual(xaAirVGetAttr(xaAirFnAttrs(alHead(fns)), "ipa-owner"), alCons(true, owner)) {
		return xaAirFnRets(alHead(fns))
	} else {
		return xaAirIpaRetStRets(alTail(fns), owner)
	}
}

// Runs the return-slot self-test: Pass B over the fixtures (clone lane types, rewritten and kept call sites), SROA
// after it (no allocation left in the readers), the threading pipeline on the merged dispatch, and the AIR verifier on
// every result. Returns nil on success or a list of failing check names.
func xaAirIpaRetSelftest() any {
	pr := xaAirParseStr(alCat("(air-module st_ipa_ret\n", alCat(xaAirIpaRetStSrcA(), xaAirIpaRetStSrcB())))
	if alTruthy(xaAirErrP(pr)) {
		return []any{alCat("ipa-ret-parse: ", alStr(alTail(pr)))}
	} else {
		m0 := alTail(pr)
		f1 := xaAirIpaRetSroa(xaAirModFuncs(m0), map[any]any{})
		f2 := xaAirSroaStMap(f1, nil)
		mb := xaAirMkMod(xaAirModName(m0), xaAirModData(m0), f1, xaAirModAttrs(m0))
		m := xaAirMkMod(xaAirModName(m0), xaAirModData(m0), f2, xaAirModAttrs(m0))
		tj := xaAirOptHFnDk(xaAirOptLicmStFindFn(m0, "tt_join"), map[any]any{})
		mt := xaAirMkMod(xaAirModName(m0), xaAirModData(m0), []any{tj}, xaAirModAttrs(m0))
		v0 := xaAirVerifyMod(m0)
		v1 := xaAirVerifyMod(m)
		v2 := xaAirVerifyMod(mt)
		return xaAirOptLicmStFails(
			[]any{
				xaAirOptLicmStCheck((!(alHead(v0) == nil)), "ipa-ret-fixture-verify"),
				xaAirOptLicmStCheck((!(alHead(v1) == nil)), "ipa-ret-out-verify"),
				xaAirOptLicmStCheck(
					alEqual(xaAirIpaRetStRets(f1, "rmv_loop"), []any{"f64", "f64"}),
					"ipa-ret-mv-f64-lanes",
				),
				xaAirOptLicmStCheck(
					alEqual(xaAirIpaRetStRets(f1, "rmv_fwd"), []any{"f64", "f64"}),
					"ipa-ret-mv-forwarder",
				),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(m, "use_rmv", "call") == 1) && (xaAirSroaStN(m, "use_rmv", "h.f64.box") == 0)),
					"ipa-ret-mv-caller-unboxed",
				),
				xaAirOptLicmStCheck(
					alEqual(xaAirIpaRetStRets(f1, "rv2_loop"), []any{"f64", "f64"}),
					"ipa-ret-raw-f64-lanes",
				),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "use_rv2", "l.alloc") == 0), "ipa-ret-raw-f64-zero-alloc"),
				xaAirOptLicmStCheck(
					alEqual(xaAirIpaRetStRets(f1, "rres_loop"), []any{"val", "val", "f64"}),
					"ipa-ret-mix-lanes",
				),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(mb, "use_rres", "h.vec.new") == 2) &&
						(xaAirSroaStN(mb, "use_rres", "h.eq") == 1)),
					"ipa-ret-mix-tag-dispatch",
				),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "use_rres", "h.vec.new") == 0), "ipa-ret-mix-record-gone"),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(mb, "use_rres_esc", "h.vec.new") == 0) &&
						alEq(xaAirOptLicmStFindFn(mb, "use_rres_esc"), xaAirOptLicmStFindFn(m0, "use_rres_esc"))),
					"ipa-ret-mix-escape-not-rewritten",
				),
				xaAirOptLicmStCheck((!(alHead(v2) == nil)), "ipa-ret-thread-verify"),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(mt, "tt_join", "h.f64.box") == 0) &&
						(xaAirSroaStN(mt, "tt_join", "h.vec.new") == 0)),
					"ipa-ret-thread-box-gone",
				),
			},
			xaAirIpaRetSelftestB(nil),
		)
	}
}

