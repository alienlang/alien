// [Alien pure view (go) | 100 fns, 0 structs | 0 effectful]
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

// Extract a 1..4-instruction straight-line stub body followed by `(7 tgt)`, returning `(cons body tgt)` or nil.
func xaBeX64StubBody(xs any, k any, acc any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 7) && (k > 0)) {
			return alCons(reverse(acc), nth(1, ins))
		} else if ((k >= 4) ||
			(op == 0) ||
			(op == 5) ||
			(op == 6) ||
			(op == 7) ||
			(op == 8) ||
			(op == 9) ||
			(op == 21) ||
			(op == 51) ||
			(op == 191) ||
			(op == 59) ||
			(op == 60) ||
			(op == 75) ||
			(op == 186)) {
			return nil
		} else {
			return xaBeX64StubBody(alTail(xs), alWrap((k + 1)), alCons(ins, acc))
		}
	}
}

// Find possible hoistable stubs before allocating the full reference and fallthrough tables.
// A stub must follow a terminator, cannot alias the next label, and ends in a local direct jump.
// local
func xaBeX64StubCandidates(xs any, prevTerm any, keepLbl any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		rest := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			l := alHead(alTail(ins))
			sb := func() any { if (alTruthy(prevTerm) && alTruthy(xaBeX64PeepLocalLblP(l)) && (!(alEqual(l, keepLbl)))) { return xaBeX64StubBody(rest, 0, nil) }; return nil }()
			dst := func() any { if alTruthy(sb) { return alTail(sb) }; return nil }()
			return xaBeX64StubCandidates(
				rest,
				nil,
				keepLbl,
				func() any {
					if (alTruthy(sb) &&
						alTruthy(xaBeX64PeepLocalLblP(dst)) &&
						(!(alEqual(l, dst))) &&
						(!(alEqual(dst, keepLbl)))) {
						return alCons(alCons(l, sb), acc)
					} else {
						return acc
					}
				}(),
			)
		case 7, 8, 21, 60:
			return xaBeX64StubCandidates(rest, true, keepLbl, acc)
		default:
			return xaBeX64StubCandidates(rest, nil, keepLbl, acc)
		}
	}
}

// Select stubs with one destination predecessor and neither fallthrough nor address-taken aliases.
// Process them in source order so conflicting candidates keep the original winner.
// local
func xaBeX64StubCollect(cands any, refCnt any, fallM any, badM any, dropM any, redirM any, spliceM any, usedM any) any {
	if (cands == nil) {
		return []any{dropM, redirM, spliceM}
	} else {
		entry := alHead(cands)
		ls := alHead(entry)
		sb := alTail(entry)
		lt := alTail(sb)
		sc := alGet(refCnt, ls)
		if ((!(sc == nil)) &&
			(sc >= 1) &&
			alEqual(alGet(refCnt, lt), 1) &&
			(!(alHas(fallM, ls))) &&
			(!(alHas(badM, ls))) &&
			(!(alHas(usedM, ls))) &&
			(!(alHas(fallM, lt))) &&
			(!(alHas(badM, lt))) &&
			(!(alHas(usedM, lt)))) {
			return xaBeX64StubCollect(
				alTail(cands),
				refCnt,
				fallM,
				badM,
				alPut(dropM, ls, true),
				alPut(redirM, ls, lt),
				alPut(spliceM, lt, alHead(sb)),
				alPut(alPut(usedM, ls, true), lt, true),
			)
		} else {
			return xaBeX64StubCollect(alTail(cands), refCnt, fallM, badM, dropM, redirM, spliceM, usedM)
		}
	}
}

// Skip a dropped stub's instructions up through its terminating `(7 tgt)`.
func xaBeX64StubSkip(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(alHead(xs)) == 7) {
		return alTail(xs)
	} else {
		return xaBeX64StubSkip(alTail(xs))
	}
}

// Apply single-predecessor stub hoisting: drop hoisted stubs, redirect branches to `L_tgt`, and splice body at `L_tgt`.
func xaBeX64StubRewrite(xs any, dropM any, redirM any, spliceM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 0) && alHas(dropM, nth(1, ins))) {
			return xaBeX64StubRewrite(xaBeX64StubSkip(alTail(xs)), dropM, redirM, spliceM, acc)
		} else if ((op == 0) && alHas(spliceM, nth(1, ins))) {
			return xaBeX64StubRewrite(
				alTail(xs),
				dropM,
				redirM,
				spliceM,
				xaRevPrepend(alGet(spliceM, nth(1, ins)), alCons(ins, acc)),
			)
		} else if (((op == 5) || (op == 6)) && alHas(redirM, nth(2, ins))) {
			return xaBeX64StubRewrite(
				alTail(xs),
				dropM,
				redirM,
				spliceM,
				alCons([]any{op, nth(1, ins), alGet(redirM, nth(2, ins))}, acc),
			)
		} else if (((op == 7) || (op == 8)) && alHas(redirM, nth(1, ins))) {
			return xaBeX64StubRewrite(
				alTail(xs),
				dropM,
				redirM,
				spliceM,
				alCons([]any{op, alGet(redirM, nth(1, ins))}, acc),
			)
		} else {
			return xaBeX64StubRewrite(alTail(xs), dropM, redirM, spliceM, alCons(ins, acc))
		}
	}
}

// Collect branch/address references and the only label shapes that may need CFG cleanup.
// Keep candidate trampolines until all RIP-relative references are known, including forward ones.
// local
func xaBeX64DdbIndex(xs any, afterTerm any, allM any, addrM any, dead any, tramps any) any {
	if (xs == nil) {
		return []any{allM, addrM, dead, tramps}
	} else {
		ins := alHead(xs)
		rest := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			l := nth(1, ins)
			if alTruthy(xaBeX64PeepLocalLblP(l)) {
				next := func() any { if (rest == nil) { return nil }; return alHead(rest) }()
				dst := func() any { if (pairp(next) && (alHead(next) == 7)) { return nth(1, next) }; return nil }()
				return xaBeX64DdbIndex(
					rest,
					afterTerm,
					allM,
					addrM,
					func() any { if (alTruthy(afterTerm) && (!(alHas(allM, l)))) { return alCons(l, dead) }; return dead }(),
					func() any { if ((!(dst == nil)) && alTruthy(xaBeX64PeepLocalLblP(dst)) && (!(alEqual(l, dst)))) { return alPut(tramps, l, dst) }; return tramps }(),
				)
			} else {
				return xaBeX64DdbIndex(rest, nil, allM, addrM, dead, tramps)
			}
		case 5, 6, 7, 8, 15, 16, 17, 47:
			l := func() any { if ((op == 5) || (op == 6) || (op == 15) || (op == 16)) { return nth(2, ins) }; return nth(1, ins) }()
			locP := xaBeX64PeepLocalLblP(l)
			all1 := func() any { if (alTruthy(locP) && (!(alHas(allM, l)))) { return alPut(allM, l, true) }; return allM }()
			addr1 := func() any {
				if (alTruthy(locP) &&
					((op == 15) || (op == 16) || (op == 17) || (op == 47)) &&
					(!(alHas(addrM, l)))) {
					return alPut(addrM, l, true)
				} else {
					return addrM
				}
			}()
			dead1 := func() any { if (alTruthy(afterTerm) && ((dead == nil) || (!(alEq(alHead(dead), alSym("unlabeled-dead")))))) { return alCons(alSym("unlabeled-dead"), dead) }; return dead }()
			return xaBeX64DdbIndex(rest, ((op == 7) || (op == 8)), all1, addr1, dead1, tramps)
		case 21, 60, 75:
			return xaBeX64DdbIndex(
				rest,
				true,
				allM,
				addrM,
				func() any { if (alTruthy(afterTerm) && ((dead == nil) || (!(alEq(alHead(dead), alSym("unlabeled-dead")))))) { return alCons(alSym("unlabeled-dead"), dead) }; return dead }(),
				tramps,
			)
		case 51, 191:
			return xaBeX64DdbIndex(rest, afterTerm, allM, addrM, dead, tramps)
		default:
			return xaBeX64DdbIndex(
				rest,
				nil,
				allM,
				addrM,
				func() any { if (alTruthy(afterTerm) && ((dead == nil) || (!(alEq(alHead(dead), alSym("unlabeled-dead")))))) { return alCons(alSym("unlabeled-dead"), dead) }; return dead }(),
				tramps,
			)
		}
	}
}

// xa-be-x64-ddb-index with each referenced fixnum label of `lo..hi` marked in slot `l - lo` of `sb` (filled in place)
// instead of `all-m`, which keeps every other referenced label; returns `(list all-m addr-m dead tramps sb)`.
// local
// !unique: sb: !i64-vec
func xaBeX64DdbIndexBs(xs any, afterTerm any, allM any, sb []int64, lo int64, hi int64, addrM any, dead any, tramps any) any {
	if (xs == nil) {
		return []any{allM, addrM, dead, tramps, sb}
	} else {
		ins := alHead(xs)
		rest := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			l := nth(1, ins)
			if alTruthy(xaBeX64PeepLocalLblP(l)) {
				next := func() any { if (rest == nil) { return nil }; return alHead(rest) }()
				dst := func() any { if (pairp(next) && (alHead(next) == 7)) { return nth(1, next) }; return nil }()
				dead1 := func() any {
					if (alTruthy(afterTerm) &&
						(!(alTruthy(func() any { if (numberp(l) && (l >= lo) && (l <= hi)) { return (alVecRef(sb, alWrap((l - lo))) == 1) }; return alHas(allM, l) }())))) {
						return alCons(l, dead)
					} else {
						return dead
					}
				}()
				return xaBeX64DdbIndexBs(
					rest,
					afterTerm,
					allM,
					sb,
					lo,
					hi,
					addrM,
					dead1,
					func() any { if ((!(dst == nil)) && alTruthy(xaBeX64PeepLocalLblP(dst)) && (!(alEqual(l, dst)))) { return alPut(tramps, l, dst) }; return tramps }(),
				)
			} else {
				return xaBeX64DdbIndexBs(rest, nil, allM, sb, lo, hi, addrM, dead, tramps)
			}
		case 5, 6, 7, 8, 15, 16, 17, 47:
			l := func() any { if ((op == 5) || (op == 6) || (op == 15) || (op == 16)) { return nth(2, ins) }; return nth(1, ins) }()
			termP := ((op == 7) || (op == 8))
			dead1 := func() any { if (alTruthy(afterTerm) && ((dead == nil) || (!(alEq(alHead(dead), alSym("unlabeled-dead")))))) { return alCons(alSym("unlabeled-dead"), dead) }; return dead }()
			addrM1 := func() any { if ((op == 15) || (op == 16) || (op == 17) || (op == 47)) { return func() any { if (alTruthy(xaBeX64PeepLocalLblP(l)) && (!(alHas(addrM, l)))) { return alPut(addrM, l, true) }; return addrM }() }; return addrM }()
			if (numberp(l) && (l >= lo) && (l <= hi)) {
				return xaBeX64DdbIndexBs(
					rest,
					termP,
					allM,
					i64VecSet(sb, alWrap((l - lo)), 1),
					lo,
					hi,
					addrM1,
					dead1,
					tramps,
				)
			} else {
				return xaBeX64DdbIndexBs(
					rest,
					termP,
					func() any { if (alTruthy(xaBeX64PeepLocalLblP(l)) && (!(alHas(allM, l)))) { return alPut(allM, l, true) }; return allM }(),
					sb,
					lo,
					hi,
					addrM1,
					dead1,
					tramps,
				)
			}
		case 21, 60, 75:
			return xaBeX64DdbIndexBs(
				rest,
				true,
				allM,
				sb,
				lo,
				hi,
				addrM,
				func() any { if (alTruthy(afterTerm) && ((dead == nil) || (!(alEq(alHead(dead), alSym("unlabeled-dead")))))) { return alCons(alSym("unlabeled-dead"), dead) }; return dead }(),
				tramps,
			)
		case 51, 191:
			return xaBeX64DdbIndexBs(rest, afterTerm, allM, sb, lo, hi, addrM, dead, tramps)
		default:
			return xaBeX64DdbIndexBs(
				rest,
				nil,
				allM,
				sb,
				lo,
				hi,
				addrM,
				func() any { if (alTruthy(afterTerm) && ((dead == nil) || (!(alEq(alHead(dead), alSym("unlabeled-dead")))))) { return alCons(alSym("unlabeled-dead"), dead) }; return dead }(),
				tramps,
			)
		}
	}
}

// Marks the fixnum labels of `ks` within `lo..hi` in `sb` (the jump-table seed labels of xa-be-x64-ddb-index-bs).
// local
// !unique: sb: !i64-vec, -> !i64-vec
func xaBeX64DdbSeedBits(ks any, sb []int64, lo int64, hi int64) []int64 {
	if (ks == nil) {
		return sb
	} else if alTruthy(func() any {
		k := alHead(ks)
		return (numberp(k) && (k >= lo) && (k <= hi))
	}()) {
		return xaBeX64DdbSeedBits(alTail(ks), i64VecSet(sb, alWrap((alHead(ks) - lo)), 1), lo, hi)
	} else {
		return xaBeX64DdbSeedBits(alTail(ks), sb, lo, hi)
	}
}

// xa-be-x64-ddb-unreferenced-p over the referenced set of xa-be-x64-ddb-index-bs (`sb` for `lo..hi`, else `refs`).
func xaBeX64DdbUnreferencedBsP(candidates any, refs any, sb any, lo any, hi any) any {
	if (candidates == nil) {
		return nil
	} else if alTruthy(func() any {
		c := alHead(candidates)
		return (!(alTruthy(func() any { if (numberp(c) && (c >= lo) && (c <= hi)) { return (alVecRef(sb, alWrap((c - lo))) == 1) }; return alHas(refs, c) }())))
	}()) {
		return true
	} else {
		return xaBeX64DdbUnreferencedBsP(alTail(candidates), refs, sb, lo, hi)
	}
}

// If every candidate is referenced, no local block can trigger dead-block reachability.
// local
func xaBeX64DdbUnreferencedP(candidates any, refs any) any {
	if (candidates == nil) {
		return nil
	} else if (!(alHas(refs, alHead(candidates)))) {
		return true
	} else {
		return xaBeX64DdbUnreferencedP(alTail(candidates), refs)
	}
}

// True if any label in `lbls` is non-local or present in `root-m` (jump-table target or address-taken handler).
func xaBeX64DdbRootLblsP(lbls any, rootM any) any {
	if (lbls == nil) {
		return nil
	} else if alTruthy(func() any {
		l := nth(1, alHead(lbls))
		return ((!alTruthy(xaBeX64PeepLocalLblP(l))) || alHas(rootM, l))
	}()) {
		return true
	} else {
		return xaBeX64DdbRootLblsP(alTail(lbls), rootM)
	}
}

// Seed BFS worklist and reachable `!map` with entry block 0 plus all non-local/data-ref/address-taken root blocks,
// then run `xa-be-x64-ddb-bfs` directly to keep `reach` uniquely owned (`!map`).
// !unique: reach: !map
func xaBeX64DdbSeed(blks any, i any, nb any, rootM any, l2b any, work any, reach map[any]any) any {
	if (i >= nb) {
		return xaBeX64DdbBfs(blks, nb, l2b, work, reach)
	} else if ((i == 0) || alTruthy(xaBeX64DdbRootLblsP(alAt(alVecRef(blks, i), 1), rootM))) {
		return xaBeX64DdbSeed(blks, alWrap((i + 1)), nb, rootM, l2b, alCons(i, work), alPut(reach, i, true))
	} else {
		return xaBeX64DdbSeed(blks, alWrap((i + 1)), nb, rootM, l2b, work, reach)
	}
}

// Iterative BFS over local CFG edges computing the exact `!map` of reachable block ids.
// !unique: reach: !map
func xaBeX64DdbBfs(blks any, nb any, l2b any, work any, reach map[any]any) any {
	if (work == nil) {
		return reach
	} else {
		bid := alHead(work)
		b := alVecRef(blks, bid)
		return xaBeX64DdbBfsIns(alAt(b, 2), alAt(b, 3), alWrap((bid + 1)), blks, nb, l2b, alTail(work), reach)
	}
}

// Walks one block's reversed instructions pushing unseen local branch/jump targets onto BFS `work` and `!map` `reach`.
// local
// !unique: reach: !map
func xaBeX64DdbBfsIns(revIns any, ftP any, ftId any, blks any, nb any, l2b any, work any, reach map[any]any) any {
	if (revIns == nil) {
		if (alTruthy(ftP) && (ftId < nb) && (!(alHas(reach, ftId)))) {
			return xaBeX64DdbBfs(blks, nb, l2b, alCons(ftId, work), alPut(reach, ftId, true))
		} else {
			return xaBeX64DdbBfs(blks, nb, l2b, work, reach)
		}
	} else {
		ins := alHead(revIns)
		op := alHead(ins)
		tgt := func() any {
			if ((op == 5) || (op == 6)) {
				return nth(2, ins)
			} else if ((op == 7) || (op == 8)) {
				return nth(1, ins)
			} else {
				return nil
			}
		}()
		tbid := func() any { if (tgt == nil) { return nil }; return alGet(l2b, tgt) }()
		if ((!(tbid == nil)) && (!(alHas(reach, tbid)))) {
			return xaBeX64DdbBfsIns(
				alTail(revIns),
				ftP,
				ftId,
				blks,
				nb,
				l2b,
				alCons(tbid, work),
				alPut(reach, tbid, true),
			)
		} else {
			return xaBeX64DdbBfsIns(alTail(revIns), ftP, ftId, blks, nb, l2b, work, reach)
		}
	}
}

// Emit reachable blocks back into a flat x86-64 IR list, keeping any bare `(51)` alignment directive
// that `lv-split` separated immediately before a reachable block header.
func xaBeX64DdbEmit(blks any, i any, nb any, reach any, acc any) any {
	if (i >= nb) {
		return reverse(acc)
	} else if alHas(reach, i) {
		b := alVecRef(blks, i)
		__th_1 := acc
		__th_2 := xaRevPrepend(alAt(b, 1), __th_1)
		__th_3 := xaRevPrepend(reverse(alAt(b, 2)), __th_2)
		return xaBeX64DdbEmit(blks, alWrap((i + 1)), nb, reach, __th_3)
	} else if ((alWrap((i + 1)) < nb) &&
		alHas(reach, alWrap((i + 1))) &&
		alTruthy(func() any {
			b := alVecRef(blks, i)
			return ((alAt(b, 1) == nil) &&
				(alEqual(alAt(b, 2), []any{[]any{51}}) || alEqual(alAt(b, 2), []any{[]any{191}})))
		}())) {
		return xaBeX64DdbEmit(
			blks,
			alWrap((i + 1)),
			nb,
			reach,
			alCons(alHead(alAt(alVecRef(blks, i), 2)), acc),
		)
	} else {
		return xaBeX64DdbEmit(blks, alWrap((i + 1)), nb, reach, acc)
	}
}

// Exclude address-taken trampoline labels and caller-supplied roots from threading.
// local
func xaBeX64DdbPruneTramps(labels any, rootM any, tramps any) any {
	if (labels == nil) {
		return tramps
	} else {
		l := alHead(labels)
		return xaBeX64DdbPruneTramps(
			alTail(labels),
			rootM,
			func() any { if alHas(rootM, l) { return alDel(tramps, l) }; return tramps }(),
		)
	}
}

// Resolve local trampoline chain `L -> tramp-m[L] -> ...` with bounded fuel (safe on cycles).
func xaBeX64DdbResolve(lbl any, trampM any, fuel any) any {
	if ((fuel <= 0) || (!(alHas(trampM, lbl)))) {
		return lbl
	} else {
		nxt := alGet(trampM, lbl)
		if alEqual(nxt, lbl) {
			return lbl
		} else {
			return xaBeX64DdbResolve(nxt, trampM, alWrap((fuel - 1)))
		}
	}
}

// Rewrite `(5/6 cc L)` and `(7/8 L)` through `tramp-m`, returning `(cons rewritten-ir changed-p)`.
func xaBeX64DdbApplyTramps(xs any, trampM any, chg any, acc any) any {
	if (xs == nil) {
		return alCons(reverse(acc), chg)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 5) || (op == 6)) && alHas(trampM, nth(2, ins))) {
			nt := xaBeX64DdbResolve(nth(2, ins), trampM, 8)
			if alEqual(nt, nth(2, ins)) {
				return xaBeX64DdbApplyTramps(alTail(xs), trampM, chg, alCons(ins, acc))
			} else {
				return xaBeX64DdbApplyTramps(alTail(xs), trampM, true, alCons([]any{op, nth(1, ins), nt}, acc))
			}
		} else if (((op == 7) || (op == 8)) && alHas(trampM, nth(1, ins))) {
			nt := xaBeX64DdbResolve(nth(1, ins), trampM, 8)
			if alEqual(nt, nth(1, ins)) {
				return xaBeX64DdbApplyTramps(alTail(xs), trampM, chg, alCons(ins, acc))
			} else {
				return xaBeX64DdbApplyTramps(alTail(xs), trampM, true, alCons([]any{op, nt}, acc))
			}
		} else {
			return xaBeX64DdbApplyTramps(alTail(xs), trampM, chg, alCons(ins, acc))
		}
	}
}

// Thread empty local trampolines and remove unreachable local basic blocks (such as 0-indegree trampolines or dead
// exits left after branch folding, jump threading, shrink-wrapping, or external-tailcall rewrites) so ACR CFG
// verification sees no orphan roots and `xa-peephole-o2` leaves no dead trampoline blocks behind.
func xaBeX64DropDeadBlks(ir any, ref0 any) any {
	if (ir == nil) {
		return ir
	} else {
		r0 := func() any { if (ref0 == nil) { return map[any]any{} }; return ref0 }()
		rg := xaBeX64PeepDefLblSpan(ir, 0, 0, nil)
		bsP := ((!(rg == nil)) && (alWrap((alTail(rg) - alHead(rg))) <= 65535))
		lo := func() any { if alTruthy(bsP) { return alHead(rg) }; return 0 }()
		hi := func() any { if alTruthy(bsP) { return alTail(rg) }; return -1 }()
		idx := func() any {
			if alTruthy(bsP) {
				return xaBeX64DdbIndexBs(
					ir,
					nil,
					r0,
					xaBeX64DdbSeedBits(
						func() any { if (alLen(r0) == 0) { return nil }; return mapKeys(r0) }(),
						i64VecMake(alWrap((alWrap((hi - lo)) + 1)), 0),
						lo,
						hi,
					),
					lo,
					hi,
					r0,
					nil,
					map[any]any{},
				)
			} else {
				return xaBeX64DdbIndex(ir, nil, r0, r0, nil, map[any]any{})
			}
		}()
		tm0 := nth(3, idx)
		tm := func() any { if (alLen(tm0) == 0) { return tm0 }; return xaBeX64DdbPruneTramps(mapKeys(tm0), nth(1, idx), tm0) }()
		tr := func() any { if (alLen(tm) == 0) { return alCons(ir, nil) }; return xaBeX64DdbApplyTramps(ir, tm, nil, nil) }()
		ir1 := alHead(tr)
		if (!(alTruthy(alTail(tr)) ||
			alTruthy(func() any { if alTruthy(bsP) { return xaBeX64DdbUnreferencedBsP(nth(2, idx), nth(0, idx), nth(4, idx), lo, hi) }; return xaBeX64DdbUnreferencedP(nth(2, idx), nth(0, idx)) }()))) {
			return ir1
		} else {
			sp := xaBeX64LvSplit(ir1, nil, nil, 0, nil, nil, nil, nil, nil, map[any]any{})
			blksRaw := nth(0, sp)
			l2b := nth(1, sp)
			if (blksRaw == nil) {
				return ir1
			} else {
				blks := xaAirListToVec(blksRaw)
				nb := alLen(blks)
				reach := xaBeX64DdbSeed(blks, 0, nb, nth(1, idx), l2b, nil, map[any]any{})
				if (alLen(reach) == nb) {
					return ir1
				} else {
					return xaBeX64DdbEmit(blks, 0, nb, reach, nil)
				}
			}
		}
	}
}

// Hoist single-predecessor cold edge stubs into their unique target blocks and collapse exposed fallthrough branches.
func xaBeX64PostLvBrClean(ir any, ref0 any, coldFirst any, countedP any) any {
	keepLbl := func() any { if (pairp(coldFirst) && (alHead(coldFirst) == 0)) { return nth(1, coldFirst) }; return nil }()
	bc1 := xaBeX64BrClean(ir)
	ir1 := alHead(bc1)
	cands := func() any { if alTruthy(alTail(bc1)) { return xaBeX64StubCandidates(ir1, nil, keepLbl, nil) }; return nil }()
	ir2 := func() any {
		if (cands == nil) {
			return ir1
		} else {
			sc := xaBeX64StubScan(ir1, nil, map[any]any{}, map[any]any{}, ref0)
			col := xaBeX64StubCollect(
				cands,
				nth(0, sc),
				nth(1, sc),
				nth(2, sc),
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
			)
			if (alLen(nth(0, col)) == 0) {
				return ir1
			} else {
				return alHead(xaBeX64BrClean(xaBeX64StubRewrite(ir1, nth(0, col), nth(1, col), nth(2, col), nil)))
			}
		}
	}()
	return xaBeX64DropDeadBlks(
		ir2,
		func() any { if (keepLbl == nil) { return ref0 }; return alPut(func() any { if (ref0 == nil) { return map[any]any{} }; return ref0 }(), keepLbl, true) }(),
	)
}

// Mark an 8-byte aligned range `[off .. off + n - 8]` in `used-m` for dead stack-slot store analysis.
func xaBeX64DssMarkSpan(off any, n any, usedM any) any {
	if (n <= 0) {
		return usedM
	} else {
		return xaBeX64DssMarkSpan(
			alWrap((off + 8)),
			alWrap((n - 8)),
			func() any { if alHas(usedM, off) { return usedM }; return alPut(usedM, off, true) }(),
		)
	}
}

// Mark the `[rbp - 8q]` save slot of one no-heap-regs header field `q` (`2..6`, `0` = none) in `used-m`.
// local
func xaBeX64DssNhrQ(q any, usedM any) any {
	if ((q >= 2) && (q <= 6)) {
		return alPut(usedM, alWrap((0 - alWrap(alShl(q, 3)))), true)
	} else {
		return usedM
	}
}

// Mark the `r12`/`r13` save slots a `push-i` no-heap-regs header `0x5A5A5A00 | (q12 << 4) | q13` declares: on an error
// trap rt_restore_heap_regs reloads `r12`/`r13` from them, so their saves stay live after the epilogue reload is folded.
// local
func xaBeX64DssNhrMark(h any, usedM any) any {
	if (numberp(h) && ((h & -256) == 1515870720)) {
		return xaBeX64DssNhrQ((h & 15), xaBeX64DssNhrQ((alShr(h, 4) & 15), usedM))
	} else {
		return usedM
	}
}

// Scan IR for all read/address-taken `[rbp + off]` slots (including the no-heap-regs header save slots, see
// xa-be-x64-dss-nhr-mark); returns `'bail` if any negative-rbp address escapes or is unaligned.
func xaBeX64DssScan(xs any, usedM any) any {
	if (xs == nil) {
		return usedM
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 20:
			return xaBeX64DssScan(alTail(xs), xaBeX64DssNhrMark(nth(1, ins), usedM))
		case 2, 38, 135, 143, 245:
			if (nth(2, ins) == 5) {
				off := nth(3, ins)
				if (off < 0) {
					if (!((off & 7) == 0)) {
						return alSym("bail")
					} else {
						return xaBeX64DssScan(
							alTail(xs),
							func() any { if alHas(usedM, off) { return usedM }; return alPut(usedM, off, true) }(),
						)
					}
				} else {
					return xaBeX64DssScan(alTail(xs), usedM)
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 95, 114:
			if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
				if (!((nth(3, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), alPut(usedM, nth(3, ins), true))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 81, 97, 111, 126, 134, 171:
			if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
				if (!((nth(3, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), xaBeX64DssMarkSpan(nth(3, ins), 16, usedM))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 106, 121, 127:
			if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
				if (!((nth(3, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), xaBeX64DssMarkSpan(nth(3, ins), 32, usedM))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 98, 151:
			if ((nth(1, ins) == 5) && (nth(2, ins) < 0)) {
				if (!((nth(2, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), xaBeX64DssMarkSpan(nth(2, ins), 16, usedM))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 107, 122, 128:
			if ((nth(1, ins) == 5) && (nth(2, ins) < 0)) {
				if (!((nth(2, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), xaBeX64DssMarkSpan(nth(2, ins), 32, usedM))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 39, 136, 144, 96, 115:
			if ((nth(1, ins) == 5) && (nth(2, ins) < 0)) {
				if (!((nth(2, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), alPut(usedM, nth(2, ins), true))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 14, 148:
			if ((nth(2, ins) == 5) &&
				(func() any { if (op == 14) { return nth(3, ins) }; return nth(5, ins) }() < 0)) {
				return alSym("bail")
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 40, 42, 44, 187, 196, 197, 120, 246, 247:
			if (nth(2, ins) == 5) {
				return alSym("bail")
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 41, 43, 45, 188, 190, 248, 72, 73, 74:
			if (nth(1, ins) == 5) {
				return alSym("bail")
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 210:
			if ((nth(2, ins) == 5) || (nth(3, ins) == 5)) {
				return alSym("bail")
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 211:
			if ((nth(1, ins) == 5) || (nth(2, ins) == 5)) {
				return alSym("bail")
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		default:
			return xaBeX64DssScan(alTail(xs), usedM)
		}
	}
}

// Drop stores `(3 5 off r)` / `(142 5 off imm)` to raw/tmp slots strictly below `gc-floor` that are never read.
func xaBeX64DssFilter(xs any, gcFloor any, safeSlotMin any, usedM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 3) || (op == 142)) &&
			(nth(1, ins) == 5) &&
			alTruthy(func() any {
				off := nth(2, ins)
				return ((off < gcFloor) && (off >= safeSlotMin) && (!(alHas(usedM, off))))
			}())) {
			return xaBeX64DssFilter(alTail(xs), gcFloor, safeSlotMin, usedM, acc)
		} else {
			return xaBeX64DssFilter(alTail(xs), gcFloor, safeSlotMin, usedM, alCons(ins, acc))
		}
	}
}

// Eliminate dead stores to non-GC raw/scratch stack slots (`off < gc-floor`, `off >= safe-slot-min`) with zero reads.
func xaBeX64DeadSlotStores(ir any, fr any, safeSlotMin any, hasFpGetP any) any {
	gcFloor := func() any { if alTruthy(xaBeX64FrCountedP(fr)) { return alWrap((-8 - alWrap((8 * xaBeX64FrNTot(fr))))) }; return -8 }()
	if (alTruthy(hasFpGetP) ||
		alTruthy(xaBeX64FrFramelessP(fr)) ||
		(safeSlotMin >= gcFloor) ||
		(alWrap((0 - xaBeX64FrTotBytes(fr))) >= gcFloor)) {
		return ir
	} else {
		usedM := xaBeX64DssScan(ir, map[any]any{})
		if (alEq(usedM, alSym("bail")) ||
			(!(alTruthy(xaBeX64DssAnyDeadP(ir, gcFloor, safeSlotMin, usedM))))) {
			return ir
		} else {
			return xaBeX64DssFilter(ir, gcFloor, safeSlotMin, usedM, nil)
		}
	}
}

// True when some store of `xs` is one `xa-be-x64-dss-filter` drops (so a function without any keeps its list).
func xaBeX64DssAnyDeadP(xs any, gcFloor any, safeSlotMin any, usedM any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(func() any {
		ins := alHead(xs)
		op := alHead(ins)
		return alAnd(
			((op == 3) || (op == 142)),
			func() any {
				return alAnd(
					(nth(1, ins) == 5),
					func() any {
						return func() any {
							off := nth(2, ins)
							return ((off < gcFloor) && (off >= safeSlotMin) && (!(alHas(usedM, off))))
						}()
					},
				)
			},
		)
	}()) {
		return true
	} else {
		return xaBeX64DssAnyDeadP(alTail(xs), gcFloor, safeSlotMin, usedM)
	}
}

// Drop every lea fact `(d . (s . disp))` of alist `lm` that defines or reads register `r`.
func xaBeX64LcseKill(lm any, r any, acc any) any {
	if (lm == nil) {
		return acc
	} else if ((alHead(alHead(lm)) == r) || (alHead(alTail(alHead(lm))) == r)) {
		return xaBeX64LcseKill(alTail(lm), r, acc)
	} else {
		return xaBeX64LcseKill(alTail(lm), r, alCons(alHead(lm), acc))
	}
}

// One pre-scan for the post-forward passes: returns `(list has-align16 lea-cse-worth jmp-targets)`, where
// lea-cse-worth is true once `n` register-based `lea d, [s + disp]` (d != s, the only shape `xa-be-x64-lea-cse`
// drops) have been seen and jmp-targets maps every label an unconditional `(7 L)` targets.
func xaBeX64LlPrescan(xs any, n any, a16 any, jm any) any {
	if (xs == nil) {
		return []any{a16, (n <= 0), jm}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 7) {
			return xaBeX64LlPrescan(alTail(xs), n, a16, alPut(jm, nth(1, ins), true))
		} else if ((op == 51) || (op == 191)) {
			return xaBeX64LlPrescan(alTail(xs), n, true, jm)
		} else if ((op == 14) &&
			(!(nth(1, ins) == nth(2, ins))) &&
			(!(nth(2, ins) == 4)) &&
			(!(nth(2, ins) == 5))) {
			return xaBeX64LlPrescan(alTail(xs), alWrap((n - 1)), a16, jm)
		} else {
			return xaBeX64LlPrescan(alTail(xs), n, a16, jm)
		}
	}
}

// Forward redundant-`lea` elimination over the peepholed IR: `lea d, [s + disp]` is dropped when d already holds
// exactly s + disp (the same lea executed earlier on every path, with neither d nor s written since). Facts survive
// fallthrough-only labels and the fallthrough of a jcc, and are dropped at referenced labels, unconditional
// transfers, calls and any instruction whose GPR writes are not known exactly.
func xaBeX64LeaCse(xs any, ref any, lm any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if ((op == 1) || (op == 2) || (op == 4)) {
			return xaBeX64LeaCse(
				r1,
				ref,
				func() any { if (lm == nil) { return lm }; return xaBeX64LcseKill(lm, nth(1, ins), nil) }(),
				alCons(ins, acc),
			)
		} else if (op == 3) {
			return xaBeX64LeaCse(r1, ref, lm, alCons(ins, acc))
		} else if (op == 0) {
			return xaBeX64LeaCse(
				r1,
				ref,
				func() any { if (alHas(ref, nth(1, ins)) || (!(alTruthy(xaBeX64PeepLocalLblP(nth(1, ins)))))) { return nil }; return lm }(),
				alCons(ins, acc),
			)
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case 5, 6, 10, 13, 22, 28, 51, 191, 91:
				return true
			default:
				return nil
			}
		}()) {
			return xaBeX64LeaCse(r1, ref, lm, alCons(ins, acc))
		} else if (op == 14) {
			d := nth(1, ins)
			b := nth(2, ins)
			disp := nth(3, ins)
			if ((!(d == b)) &&
				(!(b == 4)) &&
				(!(b == 5)) &&
				alTruthy(func() any {
					h := xaBeX64PeepAlGet(d, lm)
					return (pairp(h) && (alHead(h) == b) && alEqual(alTail(h), disp))
				}())) {
				return xaBeX64LeaCse(r1, ref, lm, acc)
			} else if ((d == b) || (b == 4) || (b == 5) || (d == 4) || (d == 5)) {
				return xaBeX64LeaCse(r1, ref, xaBeX64LcseKill(lm, d, nil), alCons(ins, acc))
			} else {
				return xaBeX64LeaCse(
					r1,
					ref,
					alCons(alCons(d, alCons(b, disp)), xaBeX64LcseKill(lm, d, nil)),
					alCons(ins, acc),
				)
			}
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case 39, 41, 43, 45, 188, 190, 248, 71, 96, 98, 107, 115, 122, 128, 136, 142, 144, 150, 151:
				return true
			default:
				return nil
			}
		}()) {
			return xaBeX64LeaCse(r1, ref, lm, alCons(ins, acc))
		} else if (alTruthy(xaBeX64PeepSingleGprDefP(op)) || (op == 163)) {
			return xaBeX64LeaCse(
				r1,
				ref,
				func() any { if (lm == nil) { return lm }; return xaBeX64LcseKill(lm, nth(1, ins), nil) }(),
				alCons(ins, acc),
			)
		} else if ((op == 76) || (op == 140) || (op == 145)) {
			return xaBeX64LeaCse(
				r1,
				ref,
				func() any { if (lm == nil) { return lm }; return xaBeX64LcseKill(lm, nth(2, ins), nil) }(),
				alCons(ins, acc),
			)
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case 79, 81, 82, 83, 85, 86, 87, 88, 89, 90, 92, 94, 95, 97, 99, 100, 101, 102, 105, 106, 108, 109, 110, 111, 112, 113, 114, 116, 117, 118, 119, 121, 123, 124, 125, 126, 127, 129, 130, 131, 133, 134, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 179, 180, 181, 184, 185, 192, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 203, 204, 205, 206, 208, 209, 210, 211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226:
				return true
			default:
				return nil
			}
		}()) {
			return xaBeX64LeaCse(r1, ref, lm, alCons(ins, acc))
		} else {
			return xaBeX64LeaCse(r1, ref, nil, alCons(ins, acc))
		}
	}
}

// True for the condition codes `xa-be-x64-invert-cc` accepts (integer and overflow/sign flags; never parity).
func xaBeX64InvertibleCcP(cc any) any {
	return (stringp(cc) &&
		(alEqual(cc, "e") ||
			alEqual(cc, "ne") ||
			alEqual(cc, "l") ||
			alEqual(cc, "ge") ||
			alEqual(cc, "le") ||
			alEqual(cc, "g") ||
			alEqual(cc, "b") ||
			alEqual(cc, "ae") ||
			alEqual(cc, "be") ||
			alEqual(cc, "a") ||
			alEqual(cc, "o") ||
			alEqual(cc, "no") ||
			alEqual(cc, "s") ||
			alEqual(cc, "ns")))
}

// True for straight-line ops a moved or duplicated loop test or return block may contain: anything but a label,
// branch, call, return, pause, syscall, data or alignment directive.
func xaBeX64RotPlainOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 5, 6, 7, 8, 9, 21, 46, 47, 48, 49, 50, 51, 191, 53, 59, 60, 75, 186:
		return nil
	default:
		return true
	}
}

// Parse a loop-header test right after its label: 1..12 straight-line instructions, one `(5 cc E)` exit with an
// invertible integer cc to a local label, then the body's local label `(0 B1)`. Returns
// `(list rev-code cc E B1 rest)` (rest follows the `(0 B1)`), or nil.
func xaBeX64RotHdr(xs any, k any, acc any) any {
	if ((xs == nil) || (k > 12)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 5) &&
			(k > 0) &&
			alTruthy(xaBeX64InvertibleCcP(nth(1, ins))) &&
			alTruthy(xaBeX64PeepLocalLblP(nth(2, ins))) &&
			pairp(alTail(xs)) &&
			(alHead(alHead(alTail(xs))) == 0) &&
			alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(alTail(xs))))) &&
			(!(alEqual(nth(1, alHead(alTail(xs))), nth(2, ins))))) {
			return []any{acc, nth(1, ins), nth(2, ins), nth(1, alHead(alTail(xs))), alTail(alTail(xs))}
		} else if alTruthy(xaBeX64RotPlainOpP(op)) {
			return xaBeX64RotHdr(alTail(xs), alWrap((k + 1)), alCons(ins, acc))
		} else {
			return nil
		}
	}
}

// Scan the hot remainder `xs` (stopping at `cold-first`) for the LAST unconditional back edge `(7 h)`, counting
// calls before it. Returns `(list idx calls-before)` for that jump, or nil when there is none.
func xaBeX64RotLastBack(xs any, h any, coldFirst any, i any, calls any, best any) any {
	if ((xs == nil) ||
		(pairp(coldFirst) &&
			alEq(alHead(alHead(xs)), alHead(coldFirst)) &&
			alEqual(alHead(xs), coldFirst))) {
		return best
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 7) && alEqual(nth(1, ins), h)) {
			return xaBeX64RotLastBack(alTail(xs), h, coldFirst, alWrap((i + 1)), calls, []any{i, calls})
		} else if ((op == 9) || (op == 59)) {
			return xaBeX64RotLastBack(alTail(xs), h, coldFirst, alWrap((i + 1)), alWrap((calls + 1)), best)
		} else {
			return xaBeX64RotLastBack(alTail(xs), h, coldFirst, alWrap((i + 1)), calls, best)
		}
	}
}

// Split `xs` after `n` elements, returning `(cons reversed-prefix suffix)`.
func xaBeX64RotSplit(xs any, n any, acc any) any {
	if ((n <= 0) || (xs == nil)) {
		return alCons(acc, xs)
	} else {
		return xaBeX64RotSplit(alTail(xs), alWrap((n - 1)), alCons(alHead(xs), acc))
	}
}

// True when the last emitted instruction `(car acc)` can fall through into what follows it.
func xaBeX64RotFallsP(acc any) any {
	if (acc == nil) {
		return true
	} else {
		op := alHead(alHead(acc))
		return (!((op == 7) || (op == 8) || (op == 21) || (op == 60)))
	}
}

// Turn the reversed loop body `rev` into forward order, replacing every other latch `(7 h)` by the inverted test copy
// `test; j!cc B1; jmp E` (`rtest` is the reversed test code), so no iteration pays a jump to the bottom test plus the
// jump back.
func xaBeX64RotLatches(rev any, h any, rtest any, invCc any, b1 any, eLbl any, acc any) any {
	if (rev == nil) {
		return acc
	} else if ((alHead(alHead(rev)) == 7) && alEqual(nth(1, alHead(rev)), h)) {
		return xaBeX64RotLatches(
			alTail(rev),
			h,
			rtest,
			invCc,
			b1,
			eLbl,
			xaRevPrepend(rtest, alCons([]any{5, invCc, b1}, alCons([]any{7, eLbl}, acc))),
		)
	} else {
		return xaBeX64RotLatches(alTail(rev), h, rtest, invCc, b1, eLbl, alCons(alHead(rev), acc))
	}
}

// Rotate aligned loops of the forward-peepholed IR (before liveness) so their exit test sits at the bottom:
//   [P] (51) H: test; jcc E; B1: body; jmp H          ->  [P] [jmp H] (51) B1: body; H: test; j!cc B1; jmp E
// Every CFG edge is kept (H's exit and fallthrough edges become the inverted jcc and the explicit jmp E; the old
// fallthrough into H becomes jmp H), so the back-edge jmp disappears from every iteration and the 16-byte padding
// now follows an unconditional jump instead of executing on loop entry. Other latches `jmp H` inside the body get
// their own copy of a test of at most 6 instructions (`test; j!cc B1; jmp E`). Loops whose body (up to the last back
// edge) contains a call are not rotated and lose their alignment padding, which only costs NOPs there. Only the hot
// region (before `cold-first`) is searched for back edges. Returns `(cons ir referenced-label-map)`.
func xaBeX64RotateLoops(xs any, ref any, coldFirst any, acc any) any {
	if (xs == nil) {
		return alCons(reverse(acc), ref)
	} else if ((alHead(alHead(xs)) == 51) &&
		pairp(alTail(xs)) &&
		(alHead(alHead(alTail(xs))) == 0) &&
		alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(alTail(xs)))))) {
		h := nth(1, alHead(alTail(xs)))
		hdr := xaBeX64RotHdr(alTail(alTail(xs)), 0, nil)
		scanFrom := func() any { if (hdr == nil) { return alTail(alTail(xs)) }; return nth(4, hdr) }()
		lb := xaBeX64RotLastBack(scanFrom, h, coldFirst, 0, 0, nil)
		if ((!(lb == nil)) && (nth(1, lb) > 0)) {
			return xaBeX64RotateLoops(alTail(xs), ref, coldFirst, acc)
		} else if ((hdr == nil) || (lb == nil)) {
			return xaBeX64RotateLoops(alTail(xs), ref, coldFirst, alCons(alHead(xs), acc))
		} else {
			cc := nth(1, hdr)
			eLbl := nth(2, hdr)
			b1 := nth(3, hdr)
			sp := xaBeX64RotSplit(nth(4, hdr), nth(0, lb), nil)
			tail := alTail(alTail(sp))
			acc1 := func() any { if alTruthy(xaBeX64RotFallsP(acc)) { return alCons([]any{7, h}, acc) }; return acc }()
			acc2 := alCons([]any{0, b1}, alCons([]any{51}, acc1))
			inv := xaBeX64InvertCc(cc)
			body := func() any { if alTruthy(xaBeX64ListLongerP(nth(0, hdr), 6)) { return reverse(alHead(sp)) }; return xaBeX64RotLatches(alHead(sp), h, nth(0, hdr), inv, b1, eLbl, nil) }()
			moved := alCons([]any{0, h}, xaRevPrepend(nth(0, hdr), alCons([]any{5, inv, b1}, alCons([]any{7, eLbl}, tail))))
			return xaBeX64RotateLoops(xaAppendFast(body, moved), alPut(ref, b1, true), coldFirst, acc2)
		}
	} else {
		return xaBeX64RotateLoops(alTail(xs), ref, coldFirst, alCons(alHead(xs), acc))
	}
}

// True when list `xs` has more than `n` elements (stops after n + 1).
func xaBeX64ListLongerP(xs any, n any) any {
	if (xs == nil) {
		return nil
	} else if (n <= 0) {
		return true
	} else {
		return xaBeX64ListLongerP(alTail(xs), alWrap((n - 1)))
	}
}

// True when inverted loop body starting at `xs` reaches back-edge `(7 h)` within `k` ops without calls or indirect jumps.
// local
func xaBeX64TightB1P(xs any, h any, k any) any {
	if ((xs == nil) || (k <= 0)) {
		return nil
	} else if ((alHead(alHead(xs)) == 7) && alEqual(nth(1, alHead(xs)), h)) {
		return true
	} else if alTruthy(func() any {
		op := alHead(alHead(xs))
		return ((op == 9) || (op == 59) || (op == 60))
	}()) {
		return nil
	} else {
		return xaBeX64TightB1P(alTail(xs), h, alWrap((k - 1)))
	}
}

// Replace each hot back-edge `jmp H` to a collected unaligned loop header by a copy of H's test that branches back
// into the body: `H-test; j!cc B1; jmp E` (loop inversion by duplication), aligning tight `B1` bodies to 16 bytes.
func xaBeX64DupBackEdges(xs any, hdrs any, seen any, coldFirst any, inCold any, acc any, ref any) any {
	if (xs == nil) {
		return alCons(reverse(acc), ref)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		cold1 := alOr(
			inCold,
			func() any {
				return (pairp(coldFirst) && alEq(alHead(ins), alHead(coldFirst)) && alEqual(ins, coldFirst))
			},
		)
		if alTruthy(cold1) {
			return alCons(xaRevPrepend(acc, xs), ref)
		} else if ((op == 0) && alHas(hdrs, nth(1, ins))) {
			lbl := nth(1, ins)
			b1 := nth(3, alGet(hdrs, lbl))
			s0 := alPut(seen, lbl, true)
			s1 := func() any { if (alHas(s0, alSym("no-align")) || alEq(alGet(s0, b1), true)) { return s0 }; return alPut(s0, b1, alCons(alSym("b1"), lbl)) }()
			return xaBeX64DupBackEdges(alTail(xs), hdrs, s1, coldFirst, cold1, alCons(ins, acc), ref)
		} else if ((op == 0) &&
			pairp(alGet(seen, nth(1, ins))) &&
			alEq(alHead(alGet(seen, nth(1, ins))), alSym("b1")) &&
			(!(pairp(acc) && ((alHead(alHead(acc)) == 51) || (alHead(alHead(acc)) == 191)))) &&
			alTruthy(xaBeX64TightB1P(alTail(xs), alTail(alGet(seen, nth(1, ins))), 64))) {
			return xaBeX64DupBackEdges(
				alTail(xs),
				hdrs,
				seen,
				coldFirst,
				cold1,
				alCons(ins, alCons([]any{51}, acc)),
				ref,
			)
		} else if ((op == 7) && (!alTruthy(cold1)) && alEq(alGet(seen, nth(1, ins)), true)) {
			h := alGet(hdrs, nth(1, ins))
			b1 := nth(3, h)
			acc1 := alCons([]any{7, nth(2, h)}, alCons([]any{5, xaBeX64InvertCc(nth(1, h)), b1}, xaAppendFast(nth(0, h), acc)))
			return xaBeX64DupBackEdges(alTail(xs), hdrs, seen, coldFirst, cold1, acc1, alPut(ref, b1, true))
		} else {
			return xaBeX64DupBackEdges(alTail(xs), hdrs, seen, coldFirst, cold1, alCons(ins, acc), ref)
		}
	}
}

// One walk collecting both halves of the layout pass's label survey: `label -> (list rev-code cc E B1)` for unaligned
// loop-header candidates (a local label some `jmp` targets, per `jm`, whose block is a 1..6 instruction straight-line
// test, one invertible `jcc E`, then the body label B1) and `label -> code` for every local label whose block is a
// small return block (a local label followed by at most 4 straight-line instructions and `ret`, the `ret`
// included). Headers stop at `cold-first` (rotation never moves cold code); return
// blocks span the whole list and are collected for all local labels, not only the jmp-targeted ones, because header
// duplication grows the jump-target set with the header exits and must not pay a second traversal to see them.
// Back-edge duplication only rewrites `jmp H` edges, which `xa-be-x64-ret-body` already refuses, so no return block
// it collected here changes and none appears. Returns `(hdrs . rets)`.
// local
func xaBeX64HdrRetScan(xs any, coldFirst any, prevOp int64, inCold any, jm any, hdrs any, rets any) any {
	if (xs == nil) {
		return alCons(hdrs, rets)
	} else {
		ins := alHead(xs)
		cold1 := alOr(
			inCold,
			func() any {
				return (pairp(coldFirst) && alEq(alHead(ins), alHead(coldFirst)) && alEqual(ins, coldFirst))
			},
		)
		if ((alHead(ins) == 0) && alTruthy(xaBeX64PeepLocalLblP(nth(1, ins)))) {
			lbl := nth(1, ins)
			tgtP := alHas(jm, lbl)
			hdr := func() any { if (alTruthy(cold1) || (prevOp == 51) || (!alTruthy(tgtP))) { return nil }; return xaBeX64RotHdr(alTail(xs), 0, nil) }()
			body := xaBeX64RetBody(alTail(xs), 0, nil)
			return xaBeX64HdrRetScan(
				alTail(xs),
				coldFirst,
				0,
				cold1,
				jm,
				func() any { if ((!(hdr == nil)) && (!(alTruthy(xaBeX64ListLongerP(nth(0, hdr), 6))))) { return alPut(hdrs, lbl, []any{nth(0, hdr), nth(1, hdr), nth(2, hdr), nth(3, hdr)}) }; return hdrs }(),
				func() any { if (body == nil) { return rets }; return alPut(rets, lbl, body) }(),
			)
		} else {
			return xaBeX64HdrRetScan(alTail(xs), coldFirst, alHead(ins), cold1, jm, hdrs, rets)
		}
	}
}

// Keep only the surveyed return blocks whose label some `jmp` targets (per `jm`): the set xa-be-x64-dup-ret-jumps
// may copy, so no edge is lost by duplicating a block that only ends a function path.
// local
func xaBeX64RetsForTgts(ks any, rets any, jm any, m any) any {
	if (ks == nil) {
		return m
	} else {
		k := alHead(ks)
		return xaBeX64RetsForTgts(
			alTail(ks),
			rets,
			jm,
			func() any { if alHas(jm, k) { return alPut(m, k, alGet(rets, k)) }; return m }(),
		)
	}
}

// Return the forward code of a return block body (up to and including `ret`, at most 4 plain instructions), or nil.
func xaBeX64RetBody(xs any, k any, acc any) any {
	if ((xs == nil) || (k > 4)) {
		return nil
	} else if (alHead(alHead(xs)) == 21) {
		return reverse(alCons(alHead(xs), acc))
	} else if alTruthy(xaBeX64RotPlainOpP(alHead(alHead(xs)))) {
		return xaBeX64RetBody(alTail(xs), alWrap((k + 1)), alCons(alHead(xs), acc))
	} else {
		return nil
	}
}

// Replace hot `jmp L` to a small return block by a copy of that block (saving the jump on every such exit).
func xaBeX64DupRetJumps(xs any, rets any, coldFirst any, inCold any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		cold1 := alOr(
			inCold,
			func() any {
				return (pairp(coldFirst) && alEq(alHead(ins), alHead(coldFirst)) && alEqual(ins, coldFirst))
			},
		)
		if alTruthy(cold1) {
			return xaRevPrepend(acc, xs)
		} else if ((alHead(ins) == 7) && alHas(rets, nth(1, ins))) {
			return xaBeX64DupRetJumps(
				alTail(xs),
				rets,
				coldFirst,
				cold1,
				xaRevPrepend(alGet(rets, nth(1, ins)), acc),
			)
		} else {
			return xaBeX64DupRetJumps(alTail(xs), rets, coldFirst, cold1, alCons(ins, acc))
		}
	}
}

// Collect local jump/address references for liveness label stripping. Global labels are never stripped.
func xaBeX64CollectRefLbls(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 5, 6, 15, 16:
			lbl := nth(2, ins)
			return xaBeX64CollectRefLbls(
				alTail(xs),
				func() any { if alTruthy(xaBeX64PeepLocalLblP(lbl)) { return alPut(m, lbl, true) }; return m }(),
			)
		case 7, 8, 17, 47:
			lbl := alHead(alTail(ins))
			return xaBeX64CollectRefLbls(
				alTail(xs),
				func() any { if alTruthy(xaBeX64PeepLocalLblP(lbl)) { return alPut(m, lbl, true) }; return m }(),
			)
		default:
			return xaBeX64CollectRefLbls(alTail(xs), m)
		}
	}
}

// Collect the labels targeted by an unconditional `(7 L)` into map `m`.
func xaBeX64JmpTgts(xs any, m any) any {
	if (xs == nil) {
		return m
	} else if (alHead(alHead(xs)) == 7) {
		return xaBeX64JmpTgts(alTail(xs), alPut(m, nth(1, alHead(xs)), true))
	} else {
		return xaBeX64JmpTgts(alTail(xs), m)
	}
}

// Add the exit label E of every collected header (`label -> (list rev-code cc E B1)`) to map `m`.
func xaBeX64HdrExits(ks any, hdrs any, m any) any {
	if (ks == nil) {
		return m
	} else {
		return xaBeX64HdrExits(alTail(ks), hdrs, alPut(m, nth(2, alGet(hdrs, alHead(ks))), true))
	}
}

// Loop layout and exit cleanup between the forward passes and liveness: rotate aligned loops, invert small unaligned
// loops by duplicating their test at each back edge, then copy small return blocks over the jumps that reach them.
// `jm0` maps the `jmp` targets of `xs`. Returns `(cons ir referenced-label-map)`; the IR is the input list itself
// (`eq`) when nothing applied.
func xaBeX64LoopLayout(xs any, ref any, coldFirst any, has51P any, jm0 any) any {
	rot := func() any { if alTruthy(has51P) { return xaBeX64RotateLoops(xs, ref, coldFirst, nil) }; return alCons(xs, ref) }()
	jm := func() any { if alTruthy(has51P) { return xaBeX64JmpTgts(alHead(rot), map[any]any{}) }; return jm0 }()
	hr := func() any { if (alLen(jm) == 0) { return alCons(jm, jm) }; return xaBeX64HdrRetScan(alHead(rot), coldFirst, 0, nil, jm, map[any]any{}, map[any]any{}) }()
	hdrs := alHead(hr)
	rets0 := alTail(hr)
	noHdr := (alLen(hdrs) == 0)
	dup := func() any {
		if alTruthy(noHdr) {
			return rot
		} else {
			return xaBeX64DupBackEdges(
				alHead(rot),
				hdrs,
				func() any {
					if (pairp(xs) &&
						(alHead(alHead(xs)) == 0) &&
						stringp(nth(1, alHead(xs))) &&
						alTruthy(stringEqAt(nth(1, alHead(xs)), 0, "rt_"))) {
						return alPut(map[any]any{}, alSym("no-align"), true)
					} else {
						return map[any]any{}
					}
				}(),
				coldFirst,
				nil,
				nil,
				alTail(rot),
			)
		}
	}()
	jm2 := func() any { if alTruthy(noHdr) { return jm }; return xaBeX64HdrExits(mapKeys(hdrs), hdrs, jm) }()
	rets := func() any { if (alLen(jm2) == 0) { return jm2 }; return xaBeX64RetsForTgts(mapKeys(rets0), rets0, jm2, map[any]any{}) }()
	if (alLen(rets) == 0) {
		return dup
	} else {
		return alCons(xaBeX64DupRetJumps(alHead(dup), rets, coldFirst, nil, nil), alTail(dup))
	}
}

// Bitmask of callee-saved GPRs (`rbx=3, r12..r15`) written by `ins`, or `61448` (all five) for unlisted ops.
// Returning direct calls (op 9) preserve `saved-cs` in uncounted frames (`r12`/`r13` only enter `saved-cs` in NHR).
// local
func xaBeX64FcsWriteCsMask(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 3, 5, 6, 7, 8, 9, 10, 13, 17, 18, 20, 21, 22, 28, 39, 41, 43, 45, 50, 51, 52, 63, 64, 65, 66, 238, 71, 75, 79, 81, 82, 83, 85, 86, 87, 88, 89, 90, 91, 92, 94, 95, 96, 97, 98, 99, 100, 101, 102, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 133, 134, 136, 142, 144, 150, 151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 178, 179, 180, 181, 184, 185, 186, 188, 190, 191, 192, 248, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 203, 204, 205, 206, 208, 209, 210, 211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226:
		return 0
	case 1, 2, 4, 11, 12, 14, 15, 16, 19, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 40, 42, 44, 56, 57, 58, 61, 62, 67, 69, 70, 77, 78, 80, 84, 93, 120, 132, 135, 137, 138, 207, 139, 141, 143, 148, 163, 177, 183, 187, 189, 245, 246, 247:
		r := nth(1, ins)
		if ((r == 3) || (r == 12) || (r == 13) || (r == 14) || (r == 15)) {
			return alWrap(alShl(1, r))
		} else {
			return 0
		}
	case 76, 140, 145:
		r := nth(2, ins)
		if ((r == 3) || (r == 12) || (r == 13) || (r == 14) || (r == 15)) {
			return alWrap(alShl(1, r))
		} else {
			return 0
		}
	case 72, 73, 74:
		r := nth(3, ins)
		if ((r == 3) || (r == 12) || (r == 13) || (r == 14) || (r == 15)) {
			return alWrap(alShl(1, r))
		} else {
			return 0
		}
	default:
		return 61448
	}
}

// Skip leading entry labels and match canonical uncounted prologue; returns `(list rev-prefix saves tail)` or nil.
func xaBeX64FcsSplitPro(xs any, acc any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(alHead(xs)) == 0) {
		return xaBeX64FcsSplitPro(alTail(xs), alCons(alHead(xs), acc))
	} else if (alEqual(alHead(xs), []any{18, 5}) &&
		pairp(alTail(xs)) &&
		alEqual(alHead(alTail(xs)), []any{1, 5, 4}) &&
		pairp(alTail(alTail(xs))) &&
		pairp(alHead(alTail(alTail(xs)))) &&
		(alHead(alHead(alTail(alTail(xs)))) == 20)) {
		a1 := alCons(alHead(alTail(alTail(xs))), alCons(alHead(alTail(xs)), alCons(alHead(xs), acc)))
		r0 := alTail(alTail(alTail(xs)))
		hasSub := (pairp(r0) && pairp(alHead(r0)) && (alHead(alHead(r0)) == 12) && (nth(1, alHead(r0)) == 4))
		a2 := func() any { if alTruthy(hasSub) { return alCons(alHead(r0), a1) }; return a1 }()
		r1 := func() any { if alTruthy(hasSub) { return alTail(r0) }; return r0 }()
		return xaBeX64FcsMatchSaves(r1, map[any]any{}, nil, a2)
	} else {
		return nil
	}
}

// Match consecutive callee-saved prologue stores `(3 5 off cs)` into `(list rev-prefix saves tail)`.
// local
func xaBeX64FcsMatchSaves(xs any, seen any, saves any, acc any) any {
	if (pairp(xs) &&
		pairp(alHead(xs)) &&
		(alHead(alHead(xs)) == 3) &&
		(nth(1, alHead(xs)) == 5) &&
		(nth(2, alHead(xs)) < -8) &&
		alTruthy(func() any {
			r := nth(3, alHead(xs))
			return (((r == 3) || (r == 12) || (r == 13) || (r == 14) || (r == 15)) && (!(alHas(seen, r))))
		}())) {
		off := nth(2, alHead(xs))
		r := nth(3, alHead(xs))
		return xaBeX64FcsMatchSaves(
			alTail(xs),
			alPut(seen, r, true),
			alCons(alCons(off, r), saves),
			alCons(alHead(xs), acc),
		)
	} else if (saves == nil) {
		return nil
	} else {
		return []any{acc, reverse(saves), xs}
	}
}

// Walk consecutive entry `(3 5 off src)` spills, `(1 dst src)` moves, and unreferenced entry labels recording origins
// and chronological `cs-ord` (so duplicate coalescing always keeps the earliest-defined callee-saved register).
// local
func xaBeX64FcsScanEntry(xs any, refLbls any, savedCs any, savedOffs any, safeMin any, valM any, slotM any, csM any, csOrd any, acc any) any {
	if (xs == nil) {
		return []any{acc, slotM, csM, xs, reverse(csOrd)}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 0) && (!(alHas(refLbls, nth(1, ins))))) {
			return xaBeX64FcsScanEntry(
				alTail(xs),
				refLbls,
				savedCs,
				savedOffs,
				safeMin,
				valM,
				slotM,
				csM,
				csOrd,
				alCons(ins, acc),
			)
		} else if ((op == 3) &&
			(nth(1, ins) == 5) &&
			(nth(2, ins) < -8) &&
			(nth(2, ins) >= safeMin) &&
			(!(alHas(savedOffs, nth(2, ins)))) &&
			(!(nth(3, ins) == 4)) &&
			(!(nth(3, ins) == 5))) {
			off := nth(2, ins)
			src := nth(3, ins)
			orig := func() any { if alHas(valM, src) { return alGet(valM, src) }; return src }()
			sm1 := alPut(slotM, off, func() any { if alHas(slotM, off) { return -1 }; return orig }())
			return xaBeX64FcsScanEntry(
				alTail(xs),
				refLbls,
				savedCs,
				savedOffs,
				safeMin,
				valM,
				sm1,
				csM,
				csOrd,
				alCons(ins, acc),
			)
		} else if ((op == 1) &&
			(!(nth(1, ins) == 4)) &&
			(!(nth(1, ins) == 5)) &&
			(!(nth(2, ins) == 4)) &&
			(!(nth(2, ins) == 5))) {
			dst := nth(1, ins)
			src := nth(2, ins)
			orig := func() any { if alHas(valM, src) { return alGet(valM, src) }; return src }()
			vm1 := alPut(valM, dst, orig)
			isCs := alHas(savedCs, dst)
			cm1 := func() any { if alTruthy(isCs) { return alPut(csM, dst, func() any { if alHas(csM, dst) { return -1 }; return orig }()) }; return csM }()
			co1 := func() any { if (alTruthy(isCs) && (!(alHas(csM, dst)))) { return alCons(dst, csOrd) }; return csOrd }()
			return xaBeX64FcsScanEntry(
				alTail(xs),
				refLbls,
				savedCs,
				savedOffs,
				safeMin,
				vm1,
				slotM,
				cm1,
				co1,
				alCons(ins, acc),
			)
		} else {
			return []any{acc, slotM, csM, xs, reverse(csOrd)}
		}
	}
}

// Build initial `off -> cs` candidate map from entry spills and callee-saved moves sharing an entry origin.
// local
func xaBeX64FcsBuildCands(offs any, slotM any, csKs any, csM any, acc any) any {
	if (offs == nil) {
		return acc
	} else {
		off := alHead(offs)
		orig := alGet(slotM, off)
		hit := func() any { if (orig < 0) { return -1 }; return xaBeX64FcsFindCs(csKs, csM, orig) }()
		return xaBeX64FcsBuildCands(
			alTail(offs),
			slotM,
			csKs,
			csM,
			func() any { if (hit >= 0) { return alPut(acc, off, hit) }; return acc }(),
		)
	}
}

// Find a callee-saved register in `cs-ks` whose entry origin equals `orig`, or -1.
// local
func xaBeX64FcsFindCs(ks any, csM any, orig any) any {
	if (ks == nil) {
		return -1
	} else if (alGet(csM, alHead(ks)) == orig) {
		return alHead(ks)
	} else {
		return xaBeX64FcsFindCs(alTail(ks), csM, orig)
	}
}

// Match an epilogue restore suffix (0..6 restores matching `save-m` followed by `mov rsp,rbp; pop rbp; ret`).
// local
func xaBeX64FcsEpiTail(xs any, saveM any, n any) any {
	if (n > 6) {
		return nil
	} else if (pairp(xs) &&
		alEqual(alHead(xs), []any{1, 4, 5}) &&
		pairp(alTail(xs)) &&
		alEqual(alHead(alTail(xs)), []any{19, 5}) &&
		pairp(alTail(alTail(xs))) &&
		alEqual(alHead(alTail(alTail(xs))), []any{21})) {
		return alTail(alTail(alTail(xs)))
	} else if (pairp(xs) &&
		(alHead(alHead(xs)) == 2) &&
		(nth(2, alHead(xs)) == 5) &&
		alTruthy(func() any {
			r := nth(1, alHead(xs))
			off := nth(3, alHead(xs))
			return (alHas(saveM, r) && (alGet(saveM, r) == off))
		}())) {
		return xaBeX64FcsEpiTail(alTail(xs), saveM, alWrap((n + 1)))
	} else {
		return nil
	}
}

// Drop every `off -> cs` entry in `cands` whose slot overlaps `[d, d+sz)` or whose register bit is in `wmask`.
// local
func xaBeX64FcsPrune(ks any, cands any, d any, sz any, wmask any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		off := alHead(ks)
		cs := alGet(cands, off)
		slotHit := ((!(d == nil)) && (alWrap((d + sz)) > off) && (d < alWrap((off + 8))))
		regHit := (!((wmask & alWrap(alShl(1, cs))) == 0))
		return xaBeX64FcsPrune(
			alTail(ks),
			cands,
			d,
			sz,
			wmask,
			func() any { if (alTruthy(slotHit) || alTruthy(regHit)) { return acc }; return alPut(acc, off, cs) }(),
		)
	}
}

// Validate `cands` over the entire post-entry body, dropping any candidate whose slot or callee-saved reg is written.
// local
func xaBeX64FcsValidate(xs any, cands any, saveM any) any {
	if ((xs == nil) || (alLen(cands) == 0)) {
		return cands
	} else if (!(xaBeX64FcsEpiTail(xs, saveM, 0) == nil)) {
		return xaBeX64FcsValidate(xaBeX64FcsEpiTail(xs, saveM, 0), cands, saveM)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 14) && (nth(2, ins) == 5)) {
			return map[any]any{}
		} else if ((op == 148) && ((nth(2, ins) == 5) || (nth(3, ins) == 5))) {
			return map[any]any{}
		} else if (((op == 41) ||
				(op == 43) ||
				(op == 45) ||
				(op == 188) ||
				(op == 190) ||
				(op == 211) ||
				(op == 248)) &&
			((nth(1, ins) == 5) || (nth(2, ins) == 5))) {
			return map[any]any{}
		} else {
			stBp := alAnd(
				func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case 3, 39, 136, 144, 142, 72, 73, 74, 96, 98, 115, 151, 107, 122, 128:
						return true
					default:
						return nil
					}
				}(),
				func() any {
					return (nth(1, ins) == 5)
				},
			)
			d := func() any { if alTruthy(stBp) { return nth(2, ins) }; return nil }()
			sz := func() any {
				if (!alTruthy(stBp)) {
					return 0
				} else if ((op == 107) || (op == 122) || (op == 128)) {
					return 32
				} else if ((op == 98) || (op == 151)) {
					return 16
				} else {
					return 8
				}
			}()
			wm := xaBeX64FcsWriteCsMask(ins)
			c1 := func() any { if (alTruthy(stBp) || (!(wm == 0))) { return xaBeX64FcsPrune(mapKeys(cands), cands, d, sz, wm, map[any]any{}) }; return cands }()
			return xaBeX64FcsValidate(alTail(xs), c1, saveM)
		}
	}
}

// Rewrite `(2 dst 5 off)` reloads in `xs` to `(1 dst cs)` for each proven invariant `off -> cs` in `cands`.
// local
func xaBeX64FcsRewrite(xs any, cands any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		if ((alHead(ins) == 2) && (nth(2, ins) == 5) && alHas(cands, nth(3, ins))) {
			return xaBeX64FcsRewrite(
				alTail(xs),
				cands,
				alCons([]any{1, nth(1, ins), alGet(cands, nth(3, ins))}, acc),
			)
		} else {
			return xaBeX64FcsRewrite(alTail(xs), cands, alCons(ins, acc))
		}
	}
}

// Build maps `saved-cs` (`cs -> off`) and `saved-offs` (`off -> t`) from prologue `saves`.
func xaBeX64FcsSaveMaps(saves any, csm any, offm any) any {
	if (saves == nil) {
		return alCons(csm, offm)
	} else {
		return xaBeX64FcsSaveMaps(
			alTail(saves),
			alPut(csm, alTail(alHead(saves)), alHead(alHead(saves))),
			alPut(offm, alHead(alHead(saves)), true),
		)
	}
}

// Build `cs1 -> cs2` duplicate map for pairs of invariant entry callee-saved registers sharing the same origin.
// local
func xaBeX64FcsBuildDupCs(ks any, csM any, seen any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		cs := alHead(ks)
		orig := alGet(csM, cs)
		if (orig < 0) {
			return xaBeX64FcsBuildDupCs(alTail(ks), csM, seen, acc)
		} else if alHas(seen, orig) {
			return xaBeX64FcsBuildDupCs(alTail(ks), csM, seen, alPut(acc, cs, alGet(seen, orig)))
		} else {
			return xaBeX64FcsBuildDupCs(alTail(ks), csM, alPut(seen, orig, cs), acc)
		}
	}
}

// Substitute every register occurrence of key `cs1` -> `cs2` in `dup-m` across straight-line/body instruction `ins`.
// local
func xaBeX64FcsSubstReg(r any, dupM any) any {
	if (numberp(r) && alHas(dupM, r)) {
		return alGet(dupM, r)
	} else {
		return r
	}
}

// Substitute register operands of `ins` using `dup-m` (returns `(cons ok new-ins)`; `ok=nil` on unmodeled op).
// Passthrough ops (`0 5 6 7 8 9 20 21 50 51 52 75 150 186 191`) have zero callee-saved GPR operands per xa_ir_asm_enc;
// `18` (`push r`) and `19` (`pop r`) intentionally bail out via `else`.
// local
func xaBeX64FcsSubstIns(ins any, dupM any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 5, 6, 7, 8, 9, 20, 21, 50, 51, 52, 75, 150, 186, 191:
		return alCons(true, ins)
	case 1, 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 78, 139, 189, 163:
		return alCons(true, []any{op, xaBeX64FcsSubstReg(nth(1, ins), dupM), xaBeX64FcsSubstReg(nth(2, ins), dupM)})
	case 2, 14, 38, 135, 143, 245:
		return alCons(true, []any{
			op,
			xaBeX64FcsSubstReg(nth(1, ins), dupM),
			xaBeX64FcsSubstReg(nth(2, ins), dupM),
			nth(3, ins),
		})
	case 3, 39, 136, 144, 72, 73, 74:
		return alCons(true, []any{
			op,
			xaBeX64FcsSubstReg(nth(1, ins), dupM),
			nth(2, ins),
			xaBeX64FcsSubstReg(nth(3, ins), dupM),
		})
	case 4, 10, 11, 12, 13, 31, 32, 33, 34, 35, 36, 137, 183:
		return alCons(true, []any{op, xaBeX64FcsSubstReg(nth(1, ins), dupM), nth(2, ins)})
	case 57, 58, 61, 62, 63, 64, 65, 66, 238, 67, 138, 207, 141:
		return alCons(true, []any{op, xaBeX64FcsSubstReg(nth(1, ins), dupM)})
	case 142:
		return alCons(true, []any{op, xaBeX64FcsSubstReg(nth(1, ins), dupM), nth(2, ins), nth(3, ins)})
	case 15, 16, 70:
		return alCons(true, []any{op, xaBeX64FcsSubstReg(nth(1, ins), dupM), nth(2, ins)})
	case 17, 71:
		return alCons(true, []any{op, nth(1, ins), xaBeX64FcsSubstReg(nth(2, ins), dupM)})
	case 40, 42, 44, 120, 187, 41, 43, 45, 188, 246, 247, 248:
		a1 := xaBeX64FcsSubstReg(nth(1, ins), dupM)
		a2 := xaBeX64FcsSubstReg(nth(2, ins), dupM)
		a3 := xaBeX64FcsSubstReg(nth(3, ins), dupM)
		return alCons(true, func() any { if pairp(alTail(alTail(alTail(alTail(ins))))) { return []any{op, a1, a2, a3, nth(4, ins)} }; return []any{op, a1, a2, a3} }())
	case 148, 190:
		return alCons(true, []any{
			op,
			xaBeX64FcsSubstReg(nth(1, ins), dupM),
			xaBeX64FcsSubstReg(nth(2, ins), dupM),
			xaBeX64FcsSubstReg(nth(3, ins), dupM),
			nth(4, ins),
			nth(5, ins),
		})
	case 76, 145:
		return alCons(true, []any{
			op,
			nth(1, ins),
			xaBeX64FcsSubstReg(nth(2, ins), dupM),
			xaBeX64FcsSubstReg(nth(3, ins), dupM),
		})
	case 77:
		return alCons(true, []any{
			op,
			xaBeX64FcsSubstReg(nth(1, ins), dupM),
			xaBeX64FcsSubstReg(nth(2, ins), dupM),
			nth(3, ins),
		})
	case 140:
		return alCons(true, []any{op, nth(1, ins), xaBeX64FcsSubstReg(nth(2, ins), dupM)})
	default:
		return alCons(nil, ins)
	}
}

// Prune any `cs1 -> cs2` pair from `dup-m` where either `cs1` or `cs2` is written in `xs` (outside epilogues).
// local
func xaBeX64FcsValDup(xs any, dupM any, saveM any) any {
	if ((xs == nil) || (alLen(dupM) == 0)) {
		return dupM
	} else if (!(xaBeX64FcsEpiTail(xs, saveM, 0) == nil)) {
		return xaBeX64FcsValDup(xaBeX64FcsEpiTail(xs, saveM, 0), dupM, saveM)
	} else {
		ins := alHead(xs)
		wm := xaBeX64FcsWriteCsMask(ins)
		d1 := func() any { if (wm == 0) { return dupM }; return xaBeX64FcsPruneDup(mapKeys(dupM), dupM, wm, map[any]any{}) }()
		return xaBeX64FcsValDup(alTail(xs), d1, saveM)
	}
}

// Filter `dup-m` dropping any `cs1 -> cs2` where either `cs1` or `cs2` appears in `wmask`.
// local
func xaBeX64FcsPruneDup(ks any, dupM any, wmask any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		c1 := alHead(ks)
		c2 := alGet(dupM, c1)
		return xaBeX64FcsPruneDup(
			alTail(ks),
			dupM,
			wmask,
			func() any { if (((wmask & alWrap(alShl(1, c1))) == 0) && ((wmask & alWrap(alShl(1, c2))) == 0)) { return alPut(acc, c1, c2) }; return acc }(),
		)
	}
}

// Rewrite body `xs` substituting `dup-m` (leaving epilogues intact); returns rewritten list or nil on unmodeled op.
// local
func xaBeX64FcsRewriteDup(xs any, dupM any, saveM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (!(xaBeX64FcsEpiTail(xs, saveM, 0) == nil)) {
		et := xaBeX64FcsEpiTail(xs, saveM, 0)
		return xaBeX64FcsRewriteDup(et, dupM, saveM, xaBeX64FcsPushUntil(xs, et, acc))
	} else {
		sr := xaBeX64FcsSubstIns(alHead(xs), dupM)
		if (alHead(sr) == nil) {
			return nil
		} else {
			return xaBeX64FcsRewriteDup(alTail(xs), dupM, saveM, alCons(alTail(sr), acc))
		}
	}
}

// Push elements of `xs` onto `acc` until `eq` to `stop`.
// local
func xaBeX64FcsPushUntil(xs any, stop any, acc any) any {
	if ((xs == nil) || alEq(xs, stop)) {
		return acc
	} else {
		return xaBeX64FcsPushUntil(alTail(xs), stop, alCons(alHead(xs), acc))
	}
}

// Drop entry `(1 cs1 src)` moves in reversed post-prologue `rev-ent` for eliminated duplicate regs in `dup-m`,
// and substitute `cs1 -> cs2` in any remaining entry move/spill reading `cs1`.
// local
func xaBeX64FcsDropDupEntry(revEnt any, dupM any, acc any) any {
	if (revEnt == nil) {
		return acc
	} else {
		ins := alHead(revEnt)
		op := alHead(ins)
		if ((op == 1) && alHas(dupM, nth(1, ins))) {
			return xaBeX64FcsDropDupEntry(alTail(revEnt), dupM, acc)
		} else if (op == 1) {
			return xaBeX64FcsDropDupEntry(
				alTail(revEnt),
				dupM,
				alCons([]any{1, nth(1, ins), xaBeX64FcsSubstReg(nth(2, ins), dupM)}, acc),
			)
		} else if (op == 3) {
			return xaBeX64FcsDropDupEntry(
				alTail(revEnt),
				dupM,
				alCons([]any{3, nth(1, ins), nth(2, ins), xaBeX64FcsSubstReg(nth(3, ins), dupM)}, acc),
			)
		} else {
			return xaBeX64FcsDropDupEntry(alTail(revEnt), dupM, alCons(ins, acc))
		}
	}
}

// Forward function-invariant entry spill slots `[rbp+off]` to callee-saved registers holding the same entry value,
// and coalesce duplicate invariant entry callee-saved registers (`cs1 -> cs2`) so `trim-framed-cs` can drop `cs1`.
// Runs only on uncounted framed functions (`counted-p == nil` strictly implies `n-tot == 0`, zero GC-rooted slots per
// `xa-be-x64-build-frame-opts`) without `l.fp.get`, before forward peephole copy propagation.
func xaBeX64FwdConstSlots(irList any, refLbls any, fr any, safeSlotMin any, hasFpGetP any) any {
	if ((irList == nil) ||
		alTruthy(hasFpGetP) ||
		alTruthy(xaBeX64FrCountedP(fr)) ||
		(!(xaBeX64FrNTot(fr) == 0)) ||
		alTruthy(xaBeX64FrFramelessP(fr))) {
		return irList
	} else {
		sp := xaBeX64FcsSplitPro(irList, nil)
		if (sp == nil) {
			return irList
		} else {
			sms := xaBeX64FcsSaveMaps(nth(1, sp), map[any]any{}, map[any]any{})
			er := xaBeX64FcsScanEntry(
				nth(2, sp),
				refLbls,
				alHead(sms),
				alTail(sms),
				safeSlotMin,
				map[any]any{},
				map[any]any{},
				map[any]any{},
				nil,
				nil,
			)
			csOrd := nth(4, er)
			c0 := xaBeX64FcsBuildCands(mapKeys(nth(1, er)), nth(1, er), csOrd, nth(2, er), map[any]any{})
			c1 := func() any { if (alLen(c0) == 0) { return c0 }; return xaBeX64FcsValidate(nth(3, er), c0, alHead(sms)) }()
			b1 := func() any { if (alLen(c1) == 0) { return nth(3, er) }; return xaBeX64FcsRewrite(nth(3, er), c1, nil) }()
			d0 := xaBeX64FcsBuildDupCs(csOrd, nth(2, er), map[any]any{}, map[any]any{})
			d1 := func() any { if (alLen(d0) == 0) { return d0 }; return xaBeX64FcsValDup(b1, d0, alHead(sms)) }()
			b2 := func() any { if (alLen(d1) == 0) { return nil }; return xaBeX64FcsRewriteDup(b1, d1, alHead(sms), nil) }()
			if (!(b2 == nil)) {
				return xaRevPrepend(nth(0, sp), xaAppendFast(xaBeX64FcsDropDupEntry(nth(0, er), d1, nil), b2))
			} else if (alLen(c1) > 0) {
				return xaRevPrepend(nth(0, sp), xaRevPrepend(nth(0, er), b1))
			} else {
				return irList
			}
		}
	}
}

// True when `(0 lbl)` is followed within `fuel` call-free instructions by a backward branch to `lbl` (tight inner loop).
func xaBeX64PpTightLoopP(lbl any, xs any, fuel int64) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 5) || (op == 6)) && alEqual(nth(2, ins), lbl)) {
			return true
		} else if (((op == 7) || (op == 8)) && alEqual(nth(1, ins), lbl)) {
			return true
		} else if ((op == 9) || (op == 21) || (op == 59) || (op == 60)) {
			return nil
		} else {
			return xaBeX64PpTightLoopP(lbl, alTail(xs), alWrap((fuel - 1)))
		}
	}
}

// Bit contribution of a GPR read of `r` for CRF `cs -> r11` analysis: bit 0 = reads `cs`, bit 3 = reads `r11`.
// local
func xaBeX64CrfRd(r any, cs any) any {
	if (r == cs) {
		return 1
	} else if (r == 11) {
		return 8
	} else {
		return 0
	}
}

// Bit contribution of an unconditional 64-bit write of `r` (write + kill): bits 1..2 for `cs`, bits 4..5 for `r11`.
// local
func xaBeX64CrfWk(r any, cs any) any {
	if (r == cs) {
		return 6
	} else if (r == 11) {
		return 48
	} else {
		return 0
	}
}

// Bit contribution of a partial or conditional write of `r` (write, no kill): bit 1 for `cs`, bit 4 for `r11`.
// local
func xaBeX64CrfWr(r any, cs any) any {
	if (r == cs) {
		return 2
	} else if (r == 11) {
		return 16
	} else {
		return 0
	}
}

// Classify `ins` with respect to `(cs, r11)` for CRF demotion: bits 0..2 = read/write/kill `cs`,
// bits 3..5 = read/write/kill `r11`, bit 6 = returning call, or `-1` on any unmodeled or disallowed op.
// local
func xaBeX64CrfRw11(ins any, cs any, saveOff any) any {
	op := alHead(ins)
	if ((op == 3) && (nth(1, ins) == 5) && (nth(2, ins) == saveOff) && (nth(3, ins) == cs)) {
		return 0
	} else if ((op == 2) && (nth(1, ins) == cs) && (nth(2, ins) == 5) && (nth(3, ins) == saveOff)) {
		return 0
	} else if (alEqual(ins, []any{18, 5}) || alEqual(ins, []any{19, 5}) || (op == 20)) {
		return 0
	} else {
		__xar_case_k := op
		switch __xar_case_k {
		case 0, 5, 6, 7, 8, 21, 50, 51, 52, 75, 186, 191:
			return 0
		case 9:
			tgt := nth(1, ins)
			if alTruthy(xaBeX64NoreturnRtP(tgt)) {
				return 0
			} else if (alEqual(tgt, "rt_tail_guard") || alEqual(tgt, "rt_tail_guard_chk")) {
				return -1
			} else {
				return 112
			}
		case 27, 163:
			d := nth(1, ins)
			s := nth(2, ins)
			if (d == s) {
				return xaBeX64CrfWk(d, cs)
			} else {
				return (xaBeX64CrfWk(d, cs) | (xaBeX64CrfRd(d, cs) | xaBeX64CrfRd(s, cs)))
			}
		case 4, 15, 16:
			return xaBeX64CrfWk(nth(1, ins), cs)
		case 1, 2, 14, 38, 56, 69, 77, 135, 143, 245, 189:
			return (xaBeX64CrfWk(nth(1, ins), cs) | xaBeX64CrfRd(nth(2, ins), cs))
		case 78, 139:
			return (xaBeX64CrfWr(nth(1, ins), cs) | (xaBeX64CrfRd(nth(1, ins), cs) | xaBeX64CrfRd(nth(2, ins), cs)))
		case 40, 42, 44, 120, 148, 187, 246, 247:
			return (xaBeX64CrfWk(nth(1, ins), cs) | (xaBeX64CrfRd(nth(2, ins), cs) | xaBeX64CrfRd(nth(3, ins), cs)))
		case 23, 24, 25, 26, 29, 30, 37:
			return (xaBeX64CrfWk(nth(1, ins), cs) | (xaBeX64CrfRd(nth(1, ins), cs) | xaBeX64CrfRd(nth(2, ins), cs)))
		case 11, 12, 31, 32, 33, 34, 35, 36, 57, 58, 61, 62, 67, 137, 138, 207, 141, 183:
			return (xaBeX64CrfWk(nth(1, ins), cs) | xaBeX64CrfRd(nth(1, ins), cs))
		case 10, 13, 63, 64, 65, 66, 238, 142:
			return xaBeX64CrfRd(nth(1, ins), cs)
		case 22, 28:
			return (xaBeX64CrfRd(nth(1, ins), cs) | xaBeX64CrfRd(nth(2, ins), cs))
		case 3, 39, 136, 144, 74:
			return (xaBeX64CrfRd(nth(1, ins), cs) | xaBeX64CrfRd(nth(3, ins), cs))
		case 41, 43, 45, 188, 190, 248:
			return (xaBeX64CrfRd(nth(1, ins), cs) | (xaBeX64CrfRd(nth(2, ins), cs) | xaBeX64CrfRd(nth(3, ins), cs)))
		case 17:
			if (nth(2, ins) == cs) {
				return -1
			} else {
				return xaBeX64CrfRd(nth(2, ins), cs)
			}
		case 72, 73:
			return (xaBeX64CrfRd(nth(1, ins), cs) | (xaBeX64CrfRd(nth(3, ins), cs) | xaBeX64CrfWk(nth(3, ins), cs)))
		case 76:
			return (xaBeX64CrfWr(nth(2, ins), cs) | (xaBeX64CrfRd(nth(2, ins), cs) | xaBeX64CrfRd(nth(3, ins), cs)))
		case 140:
			return (xaBeX64CrfWr(nth(2, ins), cs) | xaBeX64CrfRd(nth(2, ins), cs))
		case 145:
			return (xaBeX64CrfWk(nth(2, ins), cs) | xaBeX64CrfRd(nth(3, ins), cs))
		default:
			return -1
		}
	}
}

// Build `lbl -> index` map for instruction vector `v`; returns nil if any label is duplicated.
// local
func xaBeX64CrfLblIdx(v any, i any, n any, lblM any) any {
	if (i >= n) {
		return lblM
	} else {
		ins := alVecRef(v, i)
		if (alHead(ins) == 0) {
			lbl := nth(1, ins)
			if alHas(lblM, lbl) {
				return nil
			} else {
				return xaBeX64CrfLblIdx(v, alWrap((i + 1)), n, alPut(lblM, lbl, i))
			}
		} else {
			return xaBeX64CrfLblIdx(v, alWrap((i + 1)), n, lblM)
		}
	}
}

// Populate per-instruction `(cs, r11)` rw masks in `rw`; returns nil on any unmodeled op or same-ins `cs`+`r11` touch.
// local
// !unique: rw: !i64-vec
func xaBeX64CrfFillRw(v any, i any, n any, cs any, saveOff any, rw []int64) any {
	if (i >= n) {
		return rw
	} else {
		m := xaBeX64CrfRw11(alVecRef(v, i), cs, saveOff)
		if ((m < 0) || ((!((m & 7) == 0)) && (!((m & 56) == 0)))) {
			return nil
		} else {
			return xaBeX64CrfFillRw(v, alWrap((i + 1)), n, cs, saveOff, i64VecSet(rw, i, m))
		}
	}
}

// Compute 2-bit live-out mask `(bit0=cs, bit1=r11)` after instruction `i` in `v`, or `-1` on invalid control flow.
// local
func xaBeX64CrfLiveOut(v any, i any, n any, lblM any, liveIn any) any {
	ins := alVecRef(v, i)
	op := alHead(ins)
	next := alWrap((i + 1))
	if (op == 21) {
		return 0
	} else if ((op == 9) && alTruthy(xaBeX64NoreturnRtP(nth(1, ins)))) {
		return 0
	} else if ((op == 7) || (op == 8)) {
		tgt := nth(1, ins)
		if alHas(lblM, tgt) {
			return alVecRef(liveIn, alGet(lblM, tgt))
		} else if alTruthy(xaBeX64NoreturnRtP(tgt)) {
			return 0
		} else {
			return -1
		}
	} else if ((op == 5) || (op == 6)) {
		tgt := nth(2, ins)
		tIn := func() any {
			if alHas(lblM, tgt) {
				return alVecRef(liveIn, alGet(lblM, tgt))
			} else if alTruthy(xaBeX64NoreturnRtP(tgt)) {
				return 0
			} else {
				return -1
			}
		}()
		if ((tIn < 0) || (next >= n)) {
			return -1
		} else {
			return (alVecRef(liveIn, next) | tIn)
		}
	} else if (next < n) {
		return alVecRef(liveIn, next)
	} else if (op == 75) {
		return 0
	} else {
		return -1
	}
}

// Backward fixed-point liveness sweep for `(cs, r11)` across `v[n-1..0]`; returns converged `live-in` or nil.
// local
// !unique: liveIn: !i64-vec
func xaBeX64CrfLvSweep(v any, i any, n any, lblM any, rw any, liveIn []int64, iter any, chg any) any {
	if (i < 0) {
		if (!alTruthy(chg)) {
			return liveIn
		} else if (iter >= alWrap((n + 4))) {
			return nil
		} else {
			return xaBeX64CrfLvSweep(v, alWrap((n - 1)), n, lblM, rw, liveIn, alWrap((iter + 1)), nil)
		}
	} else {
		ins := alVecRef(v, i)
		op := alHead(ins)
		next := alWrap((i + 1))
		out := func() any {
			if (op == 21) {
				return 0
			} else if ((op == 9) && alTruthy(xaBeX64NoreturnRtP(nth(1, ins)))) {
				return 0
			} else if ((op == 7) || (op == 8)) {
				tgt := nth(1, ins)
				if alHas(lblM, tgt) {
					return alVecRef(liveIn, alGet(lblM, tgt))
				} else if alTruthy(xaBeX64NoreturnRtP(tgt)) {
					return 0
				} else {
					return -1
				}
			} else if ((op == 5) || (op == 6)) {
				tgt := nth(2, ins)
				tIn := func() any {
					if alHas(lblM, tgt) {
						return alVecRef(liveIn, alGet(lblM, tgt))
					} else if alTruthy(xaBeX64NoreturnRtP(tgt)) {
						return 0
					} else {
						return -1
					}
				}()
				if ((tIn < 0) || (next >= n)) {
					return -1
				} else {
					return (alVecRef(liveIn, next) | tIn)
				}
			} else if (next < n) {
				return alVecRef(liveIn, next)
			} else if (op == 75) {
				return 0
			} else {
				return -1
			}
		}()
		if (out < 0) {
			return nil
		} else {
			m := alVecRef(rw, i)
			rd := (func() any { if (!((m & 1) == 0)) { return 1 }; return 0 }() | func() any { if (!((m & 8) == 0)) { return 2 }; return 0 }())
			kl := (func() any { if (!((m & 4) == 0)) { return 1 }; return 0 }() | func() any { if (!((m & 32) == 0)) { return 2 }; return 0 }())
			nin := ((out & (kl ^ 3)) | rd)
			old := alVecRef(liveIn, i)
			if (nin == old) {
				return xaBeX64CrfLvSweep(v, alWrap((i - 1)), n, lblM, rw, liveIn, iter, chg)
			} else {
				return xaBeX64CrfLvSweep(v, alWrap((i - 1)), n, lblM, rw, i64VecSet(liveIn, i, nin), iter, true)
			}
		}
	}
}

// Verify zero interference between `cs` and `r11` (and zero returning calls with `cs` live-out) across `v[i..n)`.
// local
func xaBeX64CrfNoConflictP(v any, i any, n any, lblM any, rw any, liveIn any) any {
	if (i >= n) {
		return true
	} else {
		in := alVecRef(liveIn, i)
		out := xaBeX64CrfLiveOut(v, i, n, lblM, liveIn)
		m := alVecRef(rw, i)
		if ((out < 0) ||
			(in == 3) ||
			(out == 3) ||
			((!((m & 2) == 0)) && (!((out & 2) == 0))) ||
			((!((m & 16) == 0)) && (!((out & 1) == 0))) ||
			((!((m & 64) == 0)) && (!((out & 1) == 0)))) {
			return nil
		} else {
			return xaBeX64CrfNoConflictP(v, alWrap((i + 1)), n, lblM, rw, liveIn)
		}
	}
}

// Rewrite every body occurrence of `cs` to `r11` (11), keeping prologue save `(3 5 save-off cs)`, epilogue restore
// `(2 cs 5 save-off)`, and frame push/pop `(18 5)` / `(19 5)` intact for `xa-be-x64-crf-rewrite`.
// local
func xaBeX64CrfSubstAll(xs any, cs any, saveOff any, dupM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 3) && (nth(1, ins) == 5) && (nth(2, ins) == saveOff) && (nth(3, ins) == cs)) ||
			((op == 2) && (nth(1, ins) == cs) && (nth(2, ins) == 5) && (nth(3, ins) == saveOff)) ||
			alEqual(ins, []any{18, 5}) ||
			alEqual(ins, []any{19, 5})) {
			return xaBeX64CrfSubstAll(alTail(xs), cs, saveOff, dupM, alCons(ins, acc))
		} else {
			sr := xaBeX64FcsSubstIns(ins, dupM)
			if alTruthy(alHead(sr)) {
				return xaBeX64CrfSubstAll(alTail(xs), cs, saveOff, dupM, alCons(alTail(sr), acc))
			} else {
				return nil
			}
		}
	}
}

// True when RFLAGS is dead (overwritten before any flag-reading op) in straight-line `xs` (up to `fuel` ops).
func xaBeX64PpFlagsDeadP(xs any, fuel int64) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 9) ||
			(op == 21) ||
			(op == 10) ||
			(op == 11) ||
			(op == 12) ||
			(op == 13) ||
			(op == 22) ||
			(op == 23) ||
			(op == 24) ||
			(op == 25) ||
			(op == 26) ||
			(op == 27) ||
			(op == 28) ||
			(op == 31) ||
			(op == 32) ||
			(op == 33) ||
			(op == 163)) {
			return true
		} else if ((op == 5) ||
			(op == 6) ||
			(op == 7) ||
			(op == 8) ||
			(op == 76) ||
			(op == 140) ||
			(op == 29) ||
			(op == 30)) {
			return nil
		} else if ((op == 0) ||
			(op == 1) ||
			(op == 2) ||
			(op == 3) ||
			(op == 4) ||
			(op == 14) ||
			(op == 38) ||
			(op == 39) ||
			(op == 40) ||
			(op == 41) ||
			(op == 42) ||
			(op == 43) ||
			(op == 44) ||
			(op == 45) ||
			(op == 51) ||
			(op == 186) ||
			(op == 191) ||
			(op == 135) ||
			(op == 136) ||
			(op == 142) ||
			(op == 143) ||
			(op == 144) ||
			(op == 148) ||
			(op == 187) ||
			(op == 188) ||
			(op == 245) ||
			(op == 246) ||
			(op == 247) ||
			(op == 248)) {
			return xaBeX64PpFlagsDeadP(alTail(xs), alWrap((fuel - 1)))
		} else {
			return nil
		}
	}
}

// Scan a framed `no-tc`+`noguard` body collecting callee-saved regs referenced outside exact save/restore slots.
// local
func xaBeX64FramedUsedCs(xs any, saveM any, used any) any {
	if (xs == nil) {
		return used
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 2) &&
			(nth(2, ins) == 5) &&
			alHas(saveM, nth(1, ins)) &&
			(alGet(saveM, nth(1, ins)) == nth(3, ins))) {
			return xaBeX64FramedUsedCs(alTail(xs), saveM, used)
		} else if (alEqual(ins, []any{1, 4, 5}) || alEqual(ins, []any{19, 5}) || alEqual(ins, []any{18, 5})) {
			return xaBeX64FramedUsedCs(alTail(xs), saveM, used)
		} else {
			return xaBeX64FramedUsedCs(alTail(xs), saveM, (used | xaBeX64CrfInsCsMask(ins)))
		}
	}
}

// Rewrite a callee-saved reg `cs` to `r11` (11) across `xs` when exact CFG liveness proves `cs` is never live on
// entry, never live across a returning call, and never interferes with `r11`. Returns rewritten `xs` or nil.
// local
func xaBeX64CrfDemoteOne(xs any, cs any, saveOff any, _ltM any, _acc any) any {
	v := xaAirListToVec(xs)
	n := alLen(v)
	lblM := func() any { if (n <= 0) { return nil }; return xaBeX64CrfLblIdx(v, 0, n, map[any]any{}) }()
	rw := func() any { if (lblM == nil) { return nil }; return xaBeX64CrfFillRw(v, 0, n, cs, saveOff, i64VecMake(n, 0)) }()
	liveIn := func() any { if (rw == nil) { return nil }; return xaBeX64CrfLvSweep(v, alWrap((n - 1)), n, lblM, rw, i64VecMake(n, 0), 0, nil) }()
	if ((!(liveIn == nil)) &&
		(alVecRef(liveIn, 0) == 0) &&
		alTruthy(xaBeX64CrfNoConflictP(v, 0, n, lblM, rw, liveIn))) {
		return xaBeX64CrfSubstAll(xs, cs, saveOff, alPut(map[any]any{}, cs, 11), nil)
	} else {
		return nil
	}
}

// Try to demote each callee-saved reg in `kept` to `r11` (eliminating `push`/`pop`); returns `(cons new-ir new-kept)`.
func xaBeX64CrfDemoteLoop(ir any, kept any, ltM any, accKept any) any {
	if (kept == nil) {
		return alCons(ir, reverse(accKept))
	} else {
		sv := alHead(kept)
		dem := xaBeX64CrfDemoteOne(ir, alTail(sv), alHead(sv), ltM, nil)
		if (dem == nil) {
			return xaBeX64CrfDemoteLoop(ir, alTail(kept), ltM, alCons(sv, accKept))
		} else {
			return xaBeX64CrfDemoteLoop(dem, alTail(kept), ltM, accKept)
		}
	}
}

// Drop unused callee-saved saves/restores from a framed `no-tc`+`noguard` function and update its `(20 hdr)` tag.
// local
func xaBeX64FramedStripCs(xs any, dropM any, newHdr any, donePro any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((!alTruthy(donePro)) && (op == 20)) {
			return xaBeX64FramedStripCs(alTail(xs), dropM, newHdr, true, alCons([]any{20, newHdr}, acc))
		} else if ((op == 3) &&
			(nth(1, ins) == 5) &&
			alHas(dropM, nth(3, ins)) &&
			(alGet(dropM, nth(3, ins)) == nth(2, ins))) {
			return xaBeX64FramedStripCs(alTail(xs), dropM, newHdr, donePro, acc)
		} else if ((op == 2) &&
			(nth(2, ins) == 5) &&
			alHas(dropM, nth(1, ins)) &&
			(alGet(dropM, nth(1, ins)) == nth(3, ins))) {
			return xaBeX64FramedStripCs(alTail(xs), dropM, newHdr, donePro, acc)
		} else {
			return xaBeX64FramedStripCs(alTail(xs), dropM, newHdr, donePro, alCons(ins, acc))
		}
	}
}

// Build `cs -> off` map for unused saves (absent from `used-cs`) and `kept` `(reg-name . off)` pairs for hdr tag.
// Names all 5 callee-saved GPRs (`rbx`, `r12`..`r15`) and returns nil if any kept register or `r12`/`r13` slot is unsupported.
// local
func xaBeX64FramedSplitCs(saves any, usedCs any, dropM any, kept any) any {
	if (saves == nil) {
		return alCons(dropM, reverse(kept))
	} else {
		sv := alHead(saves)
		off := alHead(sv)
		r := alTail(sv)
		if ((usedCs & alWrap(alShl(1, r))) == 0) {
			return xaBeX64FramedSplitCs(alTail(saves), usedCs, alPut(dropM, r, off), kept)
		} else {
			rn := func() any {
				if (r == 3) {
					return "rbx"
				} else if (r == 12) {
					return "r12"
				} else if (r == 13) {
					return "r13"
				} else if (r == 14) {
					return "r14"
				} else if (r == 15) {
					return "r15"
				} else {
					return nil
				}
			}()
			q := alShr(alWrap((0 - off)), 3)
			if ((rn == nil) || (((r == 12) || (r == 13)) && ((!((off & 7) == 0)) || (q < 2) || (q > 6)))) {
				return nil
			} else {
				return xaBeX64FramedSplitCs(alTail(saves), usedCs, dropM, alCons(alCons(rn, off), kept))
			}
		}
	}
}

// Trim unused callee-saved saves/restores in a framed `no-tc`+`noguard` function (when `crf` could not fire).
func xaBeX64TrimFramedCs(ir any) any {
	sp := xaBeX64FcsSplitPro(ir, nil)
	if (sp == nil) {
		return ir
	} else {
		saves := nth(1, sp)
		sm := alHead(xaBeX64FcsSaveMaps(saves, map[any]any{}, map[any]any{}))
		used := xaBeX64FramedUsedCs(nth(2, sp), sm, 0)
		sd := xaBeX64FramedSplitCs(saves, used, map[any]any{}, nil)
		if ((sd == nil) || (alLen(alHead(sd)) == 0)) {
			return ir
		} else {
			return xaBeX64FramedStripCs(ir, alHead(sd), xaBeX64NhrHdrTag(alTail(sd)), nil, nil)
		}
	}
}

// True when GPR `r` (non-callee-saved caller reg) is dead at label `lbl`: the target returns a constant
// (`mov r0, imm` / `xor r0, r0`) after optional callee-saved pops (`19`), `add rsp` (`11 4`), or rbp epilogue.
func xaBeX64PpDeadAtLblP(r any, lbl any, ltM any, singleRetP any) any {
	tail := alGet(ltM, lbl)
	if ((tail == nil) ||
		(r == 3) ||
		(r == 4) ||
		(r == 5) ||
		(r == 12) ||
		(r == 13) ||
		(r == 14) ||
		(r == 15)) {
		return nil
	} else {
		return xaBeX64PpConstRetP(r, tail, 12, singleRetP)
	}
}

// True when GPR `r` is a caller-saved scratch register never used as a SysV argument (only rax=0, r10=10, r11=11).
// local
func xaBeX64PpNonArgP(r any) any {
	return ((r == 0) || (r == 10) || (r == 11))
}

// Walk up to `fuel` instructions at a target checking that `r` is never read before `ret` or an overwrite of `r`.
func xaBeX64PpConstRetP(r any, xs any, fuel int64, singleRetP any) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 21) {
			if alTruthy(singleRetP) {
				return (!(r == 0))
			} else {
				return ((r == 10) || (r == 11))
			}
		} else if (((op == 7) || (op == 9)) && alTruthy(xaBeX64NoreturnRtP(nth(1, ins)))) {
			return xaBeX64PpNonArgP(r)
		} else if ((op == 4) && (alHead(alTail(ins)) == r)) {
			return true
		} else if (((op == 27) || (op == 163)) && (alHead(alTail(ins)) == r) && (nth(2, ins) == r)) {
			return true
		} else if ((op == 4) || (((op == 27) || (op == 163)) && (alHead(alTail(ins)) == nth(2, ins)))) {
			return xaBeX64PpConstRetP(r, alTail(xs), alWrap((fuel - 1)), singleRetP)
		} else if ((op == 2) && (nth(2, ins) == 5) && (!(alHead(alTail(ins)) == r))) {
			return xaBeX64PpConstRetP(r, alTail(xs), alWrap((fuel - 1)), singleRetP)
		} else if ((op == 33) && (!(alHead(alTail(ins)) == r))) {
			return xaBeX64PpConstRetP(r, alTail(xs), alWrap((fuel - 1)), singleRetP)
		} else if ((op == 190) && (!(nth(1, ins) == r)) && (!(nth(2, ins) == r)) && (!(nth(3, ins) == r))) {
			return xaBeX64PpConstRetP(r, alTail(xs), alWrap((fuel - 1)), singleRetP)
		} else if (alEqual(ins, []any{1, 4, 5}) || (op == 19) || ((op == 11) && (alHead(alTail(ins)) == 4))) {
			return xaBeX64PpConstRetP(r, alTail(xs), alWrap((fuel - 1)), singleRetP)
		} else {
			return nil
		}
	}
}

// True when the first non-label instruction at label `lbl` in `lt-m` immediately overwrites GPR `a` without reading it.
func xaBeX64PpLblOverwritesP(a any, lbl any, ltM any) any {
	return xaBeX64PpFirstOwP(a, alGet(ltM, lbl), 4)
}

// Walk up to `fuel` leading labels/NOPs checking if the first real instruction overwrites `a` without reading `a`.
// Single-base `[base+disp]` ops (`2, 14, 135`) check `base=(nth 2)`; indexed ops (`40, 42, 44, 120, 148, 187`) check both `base` and `idx`.
// local
func xaBeX64PpFirstOwP(a any, xs any, fuel int64) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 0) || (op == 51) || (op == 191)) {
			return xaBeX64PpFirstOwP(a, alTail(xs), alWrap((fuel - 1)))
		} else if ((op == 4) && (alHead(alTail(ins)) == a)) {
			return true
		} else if (((op == 27) || (op == 163)) && (alHead(alTail(ins)) == a) && (nth(2, ins) == a)) {
			return true
		} else if (((op == 1) ||
				(op == 2) ||
				(op == 14) ||
				(op == 38) ||
				(op == 135) ||
				(op == 143) ||
				(op == 245)) &&
			(alHead(alTail(ins)) == a) &&
			(!(nth(2, ins) == a))) {
			return true
		} else if (((op == 40) ||
				(op == 42) ||
				(op == 44) ||
				(op == 120) ||
				(op == 148) ||
				(op == 187) ||
				(op == 246) ||
				(op == 247)) &&
			(alHead(alTail(ins)) == a) &&
			(!(nth(2, ins) == a)) &&
			(!(nth(3, ins) == a))) {
			return true
		} else {
			return nil
		}
	}
}

// Tail-recursive worklist proving GPR `a` is overwritten before any read along every `(xs . fuel)` branch path.
// At `ret` (21) `r10`/`r11` are always dead; volatile non-return GPRs (`rcx,rdx,r8,r9`) are dead only when `single-ret-p` is true.
// local
func xaBeX64PpOwWork(a any, work any, ltM any, singleRetP any) any {
	if (work == nil) {
		return true
	} else {
		item := alHead(work)
		xs := alHead(item)
		fuel := alTail(item)
		restW := alTail(work)
		if ((xs == nil) || (fuel <= 0)) {
			return nil
		} else {
			ins := alHead(xs)
			op := alHead(ins)
			if ((op == 0) || (op == 51) || (op == 191) || (op == 186)) {
				return xaBeX64PpOwWork(a, alCons(alCons(alTail(xs), alWrap((fuel - 1))), restW), ltM, singleRetP)
			} else if (op == 21) {
				if ((a == 10) ||
					(a == 11) ||
					(alTruthy(singleRetP) && ((a == 1) || (a == 2) || (a == 8) || (a == 9)))) {
					return xaBeX64PpOwWork(a, restW, ltM, singleRetP)
				} else {
					return nil
				}
			} else if (((op == 7) || (op == 9)) && alTruthy(xaBeX64NoreturnRtP(nth(1, ins)))) {
				if alTruthy(xaBeX64PpNonArgP(a)) {
					return xaBeX64PpOwWork(a, restW, ltM, singleRetP)
				} else {
					return nil
				}
			} else if (((op == 7) || (op == 8)) && alHas(ltM, nth(1, ins))) {
				return xaBeX64PpOwWork(
					a,
					alCons(alCons(alGet(ltM, nth(1, ins)), alWrap((fuel - 1))), restW),
					ltM,
					singleRetP,
				)
			} else if ((((op == 1) ||
						(op == 2) ||
						(op == 14) ||
						(op == 38) ||
						(op == 135) ||
						(op == 143) ||
						(op == 245)) &&
					(alHead(alTail(ins)) == a) &&
					(!(nth(2, ins) == a))) ||
				(((op == 40) ||
						(op == 42) ||
						(op == 44) ||
						(op == 120) ||
						(op == 148) ||
						(op == 187) ||
						(op == 246) ||
						(op == 247)) &&
					(alHead(alTail(ins)) == a) &&
					(!(nth(2, ins) == a)) &&
					(!(nth(3, ins) == a))) ||
				((op == 4) && (alHead(alTail(ins)) == a)) ||
				(((op == 27) || (op == 163)) && (alHead(alTail(ins)) == a) && (nth(2, ins) == a))) {
				return xaBeX64PpOwWork(a, restW, ltM, singleRetP)
			} else if ((((op == 1) ||
						(op == 2) ||
						(op == 14) ||
						(op == 38) ||
						(op == 135) ||
						(op == 143) ||
						(op == 245)) &&
					(!(alHead(alTail(ins)) == a)) &&
					(!(nth(2, ins) == a))) ||
				(((op == 40) ||
						(op == 42) ||
						(op == 44) ||
						(op == 120) ||
						(op == 148) ||
						(op == 187) ||
						(op == 246) ||
						(op == 247)) &&
					(!(alHead(alTail(ins)) == a)) &&
					(!(nth(2, ins) == a)) &&
					(!(nth(3, ins) == a))) ||
				(((op == 4) ||
						(op == 10) ||
						(op == 11) ||
						(op == 12) ||
						(op == 13) ||
						(op == 31) ||
						(op == 32) ||
						(op == 33) ||
						(op == 34) ||
						(op == 35) ||
						(op == 36) ||
						(op == 61) ||
						(op == 62) ||
						(op == 137) ||
						(op == 138) ||
						(op == 207) ||
						(op == 141) ||
						(op == 142) ||
						(op == 183)) &&
					(!(alHead(alTail(ins)) == a))) ||
				((op == 140) && (!(nth(2, ins) == a))) ||
				(((op == 22) ||
						(op == 25) ||
						(op == 26) ||
						(op == 27) ||
						(op == 23) ||
						(op == 24) ||
						(op == 28) ||
						(op == 163)) &&
					(!(alHead(alTail(ins)) == a)) &&
					(!(nth(2, ins) == a))) ||
				(((op == 3) || (op == 39) || (op == 136) || (op == 144)) &&
					(!(alHead(alTail(ins)) == a)) &&
					(!(nth(3, ins) == a))) ||
				(((op == 188) || (op == 190) || (op == 248)) &&
					(!(nth(1, ins) == a)) &&
					(!(nth(2, ins) == a)) &&
					(!(nth(3, ins) == a))) ||
				((op == 77) && (!(alHead(alTail(ins)) == a)) && (!(nth(2, ins) == a)))) {
				return xaBeX64PpOwWork(a, alCons(alCons(alTail(xs), alWrap((fuel - 1))), restW), ltM, singleRetP)
			} else if ((op == 5) || (op == 6)) {
				tgt := nth(2, ins)
				if (alTruthy(xaBeX64PpDeadAtLblP(a, tgt, ltM, singleRetP)) ||
					alTruthy(xaBeX64PpLblOverwritesP(a, tgt, ltM))) {
					return xaBeX64PpOwWork(a, alCons(alCons(alTail(xs), alWrap((fuel - 1))), restW), ltM, singleRetP)
				} else if ((fuel > 12) && alHas(ltM, tgt)) {
					return xaBeX64PpOwWork(
						a,
						alCons(alCons(alTail(xs), alWrap((fuel - 1))), alCons(alCons(alGet(ltM, tgt), alWrap((fuel - 12))), restW)),
						ltM,
						singleRetP,
					)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// True when `xs` overwrites GPR `a` without reading it (conservative: only `r10`/`r11` dead at `ret`).
func xaBeX64PpOverwritesSoonP(a any, xs any, ltM any, fuel int64) any {
	return xaBeX64PpOwWork(a, []any{alCons(xs, fuel)}, ltM, nil)
}

// Single-return-aware variant: treats volatile non-return GPRs (`rcx,rdx,r8,r9`) as dead at `ret` only when `single-ret-p` is true.
func xaBeX64PpOverwritesSoonSrP(a any, xs any, ltM any, fuel int64, singleRetP any) any {
	return xaBeX64PpOwWork(a, []any{alCons(xs, fuel)}, ltM, singleRetP)
}

// True when `r` is dead at branch target `lbl` (either returning a constant or overwritten before any read).
func xaBeX64PpDeadAtTgtP(r any, lbl any, ltM any, singleRetP any) any {
	return alOr(
		xaBeX64PpDeadAtLblP(r, lbl, ltM, singleRetP),
		func() any {
			return alOr(
				xaBeX64PpLblOverwritesP(r, lbl, ltM),
				func() any {
					return xaBeX64PpOverwritesSoonSrP(r, alGet(ltM, lbl), ltM, 36, singleRetP)
				},
			)
		},
	)
}

// Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 16B constant pool entry matching `(lo, hi)`
// whose label carries prefix `pfx` (`"xbx_dfk_"` or `"xbx_vb16_"`), returning the existing label or nil.
// local
func xaBeX64FindFpPoolLbl(xs any, lo any, hi any, pfx any, lim any) any {
	if ((xs == nil) || (lim <= 0)) {
		return nil
	} else {
		d0 := alHead(xs)
		r1 := alTail(xs)
		if (pairp(d0) &&
			alEq(alHead(d0), 46) &&
			alEqual(alHead(alTail(d0)), hi) &&
			pairp(r1) &&
			pairp(alHead(r1)) &&
			alEq(alHead(alHead(r1)), 46) &&
			alEqual(alHead(alTail(alHead(r1))), lo)) {
			r2 := alTail(r1)
			if (pairp(r2) &&
				pairp(alHead(r2)) &&
				alEq(alHead(alHead(r2)), 0) &&
				stringp(alHead(alTail(alHead(r2)))) &&
				alTruthy(func() any {
					p := stringFind(alHead(alTail(alHead(r2))), pfx, 0)
					return (numberp(p) && (p >= 0))
				}()) &&
				pairp(alTail(r2)) &&
				alEqual(alHead(alTail(r2)), []any{50})) {
				return alHead(alTail(alHead(r2)))
			} else {
				return xaBeX64FindFpPoolLbl(r1, lo, hi, pfx, alWrap((lim - 1)))
			}
		} else {
			return xaBeX64FindFpPoolLbl(r1, lo, hi, pfx, alWrap((lim - 1)))
		}
	}
}

// Load a deduplicated 16-byte static data constant `(lo, hi)` into `xreg` via RIP-relative `movdqu` (op 180),
// reusing any matching `pfx` pool slot already emitted in `cmod`.
func xaBeX64EmitPoolV16Load(lo any, hi any, pfx any, xreg any, st any) any {
	hit := xaBeX64FindFpPoolLbl(xaCmodXcmdata(nth(2, st)), lo, hi, pfx, 512)
	if (!(hit == nil)) {
		return xaBeX64Emit([]any{180, xreg, hit}, st)
	} else {
		lp := xaBeX64NewDataLbl(pfx, st)
		lbl := alHead(lp)
		st1 := alTail(lp)
		cm1 := func() any {
			__th_1 := nth(2, st1)
			__th_2 := xaCmodEmitData([]any{50}, __th_1)
			__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
			__th_4 := xaCmodEmitData([]any{46, lo}, __th_3)
			return xaCmodEmitData([]any{46, hi}, __th_4)
		}()
		return xaBeX64Emit([]any{180, xreg, lbl}, []any{nth(0, st1), nth(1, st1), cm1})
	}
}

// Materialize 64-bit IEEE-754 bits into `xreg`: `pxor` for +0.0 (never -0.0), else deduplicated RIP-relative `movdqu`.
func xaBeX64EmitF64BitsXmm(bits any, xreg any, st any) any {
	if alEqual(bits, 0) {
		return xaBeX64Emit([]any{168, xreg, xreg}, st)
	} else {
		return xaBeX64EmitPoolV16Load(bits, 0, "xbx_dfk_", xreg, st)
	}
}

// Load an AIR operand into `xreg`, pooling `imm-f` constants via `xa-be-x64-emit-f64-bits-xmm` and narrowing to f32
// via `cvtsd2ss` when `ety` is `"f32"` (skipping `cvtsd2ss` for +0.0).
func xaBeX64LoadOpXmmPooled(op any, ety any, xreg any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if alEq(xaAirVOpTag(op), alSym("imm-f")) {
		bits := xaBeA64ImmFBits(xaAirVOpArg1(op))
		if alEqual(bits, 0) {
			return xaBeX64Emit([]any{168, xreg, xreg}, st)
		} else {
			st1 := xaBeX64EmitPoolV16Load(bits, 0, "xbx_dfk_", xreg, st)
			if alEqual(ety, "f32") {
				return xaBeX64Emit([]any{117, xreg, xreg}, st1)
			} else {
				return st1
			}
		}
	} else {
		st1 := xaBeX64LoadOpXmm(op, xreg, locMap, vmap, fr, dataMap, st)
		if (alEqual(ety, "f32") && (!(alEq(xaAirVOpTag(op), alSym("var"))))) {
			return xaBeX64Emit([]any{117, xreg, xreg}, st1)
		} else {
			return st1
		}
	}
}

