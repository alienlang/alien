// [Alien pure view (go) | 154 fns, 0 structs | 0 effectful]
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alApply(fn any, args any) any { _ = args; return fn }

// Lookup integer key `k` in peephole alist `al`, returning its cdr or nil.
func xaBeX64PeepAlGet(k any, al any) any {
	if (al == nil) {
		return nil
	} else if (alHead(alHead(al)) == k) {
		return alTail(alHead(al))
	} else {
		return xaBeX64PeepAlGet(k, alTail(al))
	}
}

// Return true if GPR `r` appears as destination or source in register-copy alist `al`.
func xaBeX64PeepAlHasCopyP(r any, al any) any {
	if (al == nil) {
		return nil
	} else if ((alHead(alHead(al)) == r) || (alTail(alHead(al)) == r)) {
		return true
	} else {
		return xaBeX64PeepAlHasCopyP(r, alTail(al))
	}
}

// Tail-recursively filter register-copy cache entries involving GPR `r`.
func xaBeX64PeepAlDelCopyLoop(r any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		return xaBeX64PeepAlDelCopyLoop(
			r,
			alTail(al),
			func() any { if ((alHead(p) == r) || (alTail(p) == r)) { return acc }; return alCons(p, acc) }(),
		)
	}
}

// Remove all register-copy cache entries involving GPR `r` (zero-alloc when absent).
func xaBeX64PeepAlDelCopy(r any, al any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeX64PeepAlHasCopyP(r, al))))) {
		return al
	} else {
		return xaBeX64PeepAlDelCopyLoop(r, al, acc)
	}
}

// Return true if GPR `r` appears as result or input in cached `and`-mask alist `al`.
func xaBeX64PeepAlHasAndP(r any, al any) any {
	if (al == nil) {
		return nil
	} else if ((alHead(alHead(al)) == r) || (alHead(alTail(alHead(al))) == r)) {
		return true
	} else {
		return xaBeX64PeepAlHasAndP(r, alTail(al))
	}
}

// Tail-recursively filter cached `and`-mask facts involving GPR `r`.
func xaBeX64PeepAlDelAndLoop(r any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		return xaBeX64PeepAlDelAndLoop(
			r,
			alTail(al),
			func() any { if ((alHead(p) == r) || (alHead(alTail(p)) == r)) { return acc }; return alCons(p, acc) }(),
		)
	}
}

// Remove all cached `and`-mask facts involving GPR `r` (zero-alloc when absent).
func xaBeX64PeepAlDelAnd(r any, al any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeX64PeepAlHasAndP(r, al))))) {
		return al
	} else {
		return xaBeX64PeepAlDelAndLoop(r, al, acc)
	}
}

// Return true if any stack-slot cache entry currently maps to GPR `r`.
func xaBeX64PeepAlHasSlotRegP(r any, al any) any {
	if (al == nil) {
		return nil
	} else if (alTail(alHead(al)) == r) {
		return true
	} else {
		return xaBeX64PeepAlHasSlotRegP(r, alTail(al))
	}
}

// Tail-recursively filter stack-slot cache entries whose cached value resides in GPR `r`.
func xaBeX64PeepAlDelSlotRegLoop(r any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		return xaBeX64PeepAlDelSlotRegLoop(
			r,
			alTail(al),
			func() any { if (alTail(p) == r) { return acc }; return alCons(p, acc) }(),
		)
	}
}

// Invalidate stack-slot cache entries whose cached value resides in GPR `r` (zero-alloc when absent).
func xaBeX64PeepAlDelSlotReg(r any, al any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeX64PeepAlHasSlotRegP(r, al))))) {
		return al
	} else {
		return xaBeX64PeepAlDelSlotRegLoop(r, al, acc)
	}
}

// Return true if frame offset `off` is present in stack-slot cache `al`.
func xaBeX64PeepAlHasSlotOffP(off any, al any) any {
	if (al == nil) {
		return nil
	} else if (alHead(alHead(al)) == off) {
		return true
	} else {
		return xaBeX64PeepAlHasSlotOffP(off, alTail(al))
	}
}

// Tail-recursively filter the stack-slot cache entry for frame offset `off`.
func xaBeX64PeepAlDelSlotOffLoop(off any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		return xaBeX64PeepAlDelSlotOffLoop(
			off,
			alTail(al),
			func() any { if (alHead(p) == off) { return acc }; return alCons(p, acc) }(),
		)
	}
}

// Invalidate the stack-slot cache entry for frame offset `off` (zero-alloc when absent).
func xaBeX64PeepAlDelSlotOff(off any, al any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeX64PeepAlHasSlotOffP(off, al))))) {
		return al
	} else {
		return xaBeX64PeepAlDelSlotOffLoop(off, al, acc)
	}
}

// Invalidate cached stack-slot entries whose `[k, k+w)` byte range overlaps `[off, off+w)`.
func xaBeX64PeepAlDelSlotOverlap(off any, w any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		k := alHead(p)
		if ((alWrap((k + w)) > off) && (k < alWrap((off + w)))) {
			return xaBeX64PeepAlDelSlotOverlap(off, w, alTail(al), acc)
		} else {
			return xaBeX64PeepAlDelSlotOverlap(off, w, alTail(al), alCons(p, acc))
		}
	}
}

// Drops leading local labels that no jump references (fallthrough-only block entries) from an IR suffix
// (`ref-m` is the `(referenced-labels . flag-users)` pair of `xa-be-x64-peep-label-info`).
func xaBeX64PeepSkipUnrefLbls(xs any, refM any) any {
	if (pairp(xs) &&
		(alHead(alHead(xs)) == 0) &&
		alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(xs)))) &&
		(!(alHas(alHead(refM), nth(1, alHead(xs)))))) {
		return xaBeX64PeepSkipUnrefLbls(alTail(xs), refM)
	} else {
		return xs
	}
}

// Return true if `lbl` is a function-local label (numeric ID or `.L`-prefixed string).
func xaBeX64PeepLocalLblP(lbl any) any {
	return (numberp(lbl) ||
		(stringp(lbl) && (alLen(lbl) >= 2) && (alAt(lbl, 0) == 46) && (alAt(lbl, 1) == 76)))
}

// Record a predecessor fact once. Any disagreement (including an unknown input) is absorbing.
// local
func xaBeX64PeepNotePred(m any, lbl any, fact any) any {
	old := alGet(m, lbl)
	if alEq(old, alSym("bad")) {
		return m
	} else if (old == nil) {
		return alPut(m, lbl, fact)
	} else if alEqual(old, fact) {
		return m
	} else {
		return alPut(m, lbl, alSym("bad"))
	}
}

// A single predecessor can supply either a slot store or a register copy, never both.
// local
func xaBeX64PeepPredFact(ins any) any {
	if (ins == nil) {
		return alSym("bad")
	} else if ((alHead(ins) == 3) && (alHead(alTail(ins)) == 5) && (nth(2, ins) < 0) && (!(nth(3, ins) == 5))) {
		return alCons(alSym("slot"), alCons(nth(2, ins), nth(3, ins)))
	} else if (alHead(ins) == 1) {
		d := alHead(alTail(ins))
		src := nth(2, ins)
		if ((d == src) || (d == 4) || (d == 5) || (src == 4) || (src == 5)) {
			return alSym("bad")
		} else {
			return alCons(alSym("copy"), alCons(d, src))
		}
	} else {
		return alSym("bad")
	}
}

// Collect refs, flags, back edges, and a uniform predecessor fact for each local target.
// A target with mixed or unknown inputs gets no fact, just as with separate store/copy tables.
// The labels already passed live in a bit table over the span of the fixnum labels `xs` defines when `seen` starts
// empty and the span is at most 65536 (`xa-be-x64-peep-label-info-bs`), else in the `seen` map.
func xaBeX64PeepLabelInfoR2(xs any, refM any, flagM any, seen any, backM any, predM any, prevIns any) any {
	rg := func() any { if (alLen(seen) == 0) { return xaBeX64PeepDefLblSpan(xs, 0, 0, nil) }; return nil }()
	if ((rg == nil) || (alWrap((alTail(rg) - alHead(rg))) > 65535)) {
		return xaBeX64PeepLabelInfoM(xs, refM, flagM, seen, backM, predM, prevIns)
	} else {
		return xaBeX64PeepLabelInfoBs(
			xs,
			refM,
			flagM,
			i64VecMake(alWrap((alWrap((alTail(rg) - alHead(rg))) + 1)), 0),
			alHead(rg),
			alTail(rg),
			seen,
			backM,
			predM,
			prevIns,
		)
	}
}

// `(lo . hi)` of the fixnum labels that label instructions of `xs` define, or nil when there are none.
func xaBeX64PeepDefLblSpan(xs any, lo any, hi any, found any) any {
	if (xs == nil) {
		if alTruthy(found) {
			return alCons(lo, hi)
		} else {
			return nil
		}
	} else {
		ins := alHead(xs)
		if ((alHead(ins) == 0) && numberp(alHead(alTail(ins)))) {
			l := alHead(alTail(ins))
			if alTruthy(found) {
				return xaBeX64PeepDefLblSpan(
					alTail(xs),
					func() any { if (l < lo) { return l }; return lo }(),
					func() any { if (l > hi) { return l }; return hi }(),
					true,
				)
			} else {
				return xaBeX64PeepDefLblSpan(alTail(xs), l, l, true)
			}
		} else {
			return xaBeX64PeepDefLblSpan(alTail(xs), lo, hi, found)
		}
	}
}

// xa-be-x64-peep-label-info-m with the passed fixnum labels `lo..hi` marked in slot `l - lo` of `sb`, filled in place
// (other labels go to the `seen` map).
// local
// !unique: sb: !i64-vec
func xaBeX64PeepLabelInfoBs(xs any, refM any, flagM any, sb []int64, lo int64, hi int64, seen any, backM any, predM any, prevIns any) any {
	if (xs == nil) {
		return []any{refM, flagM, backM, predM}
	} else {
		ins := alHead(xs)
		rest := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			l := alHead(alTail(ins))
			inP := (numberp(l) && (l >= lo) && (l <= hi))
			return xaBeX64PeepLabelInfoBs(
				rest,
				refM,
				func() any { if alTruthy(xaBeX64PeepFlagsDeadNextP(rest, nil, 8)) { return alPut(flagM, l, true) }; return flagM }(),
				func() any { if alTruthy(inP) { return i64VecSet(sb, alWrap((l - lo)), 1) }; return sb }(),
				lo,
				hi,
				func() any { if alTruthy(inP) { return seen }; return alPut(seen, l, true) }(),
				backM,
				predM,
				nil,
			)
		case 51, 191:
			return xaBeX64PeepLabelInfoBs(rest, refM, flagM, sb, lo, hi, seen, backM, predM, prevIns)
		case 5, 6, 7, 8:
			jcc := (op <= 6)
			l := func() any { if alTruthy(jcc) { return nth(2, ins) }; return alHead(alTail(ins)) }()
			pred1 := func() any {
				if alTruthy(xaBeX64PeepLocalLblP(l)) {
					return xaBeX64PeepNotePred(
						predM,
						l,
						func() any { if alTruthy(jcc) { return alSym("bad") }; return xaBeX64PeepPredFact(prevIns) }(),
					)
				} else {
					return predM
				}
			}()
			seenP := func() any { if (numberp(l) && (l >= lo) && (l <= hi)) { return (alVecRef(sb, alWrap((l - lo))) == 1) }; return alHas(seen, l) }()
			return xaBeX64PeepLabelInfoBs(
				rest,
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				sb,
				lo,
				hi,
				seen,
				func() any { if alTruthy(seenP) { return alPut(backM, l, true) }; return backM }(),
				pred1,
				nil,
			)
		case 15, 16, 17, 47:
			l := func() any { if (op <= 16) { return nth(2, ins) }; return alHead(alTail(ins)) }()
			pred1 := func() any { if alTruthy(xaBeX64PeepLocalLblP(l)) { return xaBeX64PeepNotePred(predM, l, alSym("bad")) }; return predM }()
			return xaBeX64PeepLabelInfoBs(
				rest,
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				sb,
				lo,
				hi,
				seen,
				alPut(backM, l, true),
				pred1,
				nil,
			)
		default:
			return xaBeX64PeepLabelInfoBs(rest, refM, flagM, sb, lo, hi, seen, backM, predM, ins)
		}
	}
}

// xa-be-x64-peep-label-info-r2 with every passed label in the `seen` map.
// local
func xaBeX64PeepLabelInfoM(xs any, refM any, flagM any, seen any, backM any, predM any, prevIns any) any {
	if (xs == nil) {
		return []any{refM, flagM, backM, predM}
	} else {
		ins := alHead(xs)
		rest := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			l := alHead(alTail(ins))
			return xaBeX64PeepLabelInfoM(
				rest,
				refM,
				func() any { if alTruthy(xaBeX64PeepFlagsDeadNextP(rest, nil, 8)) { return alPut(flagM, l, true) }; return flagM }(),
				alPut(seen, l, true),
				backM,
				predM,
				nil,
			)
		case 51, 191:
			return xaBeX64PeepLabelInfoM(rest, refM, flagM, seen, backM, predM, prevIns)
		case 5, 6, 7, 8:
			jcc := (op <= 6)
			l := func() any { if alTruthy(jcc) { return nth(2, ins) }; return alHead(alTail(ins)) }()
			pred1 := func() any {
				if alTruthy(xaBeX64PeepLocalLblP(l)) {
					return xaBeX64PeepNotePred(
						predM,
						l,
						func() any { if alTruthy(jcc) { return alSym("bad") }; return xaBeX64PeepPredFact(prevIns) }(),
					)
				} else {
					return predM
				}
			}()
			return xaBeX64PeepLabelInfoM(
				rest,
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				seen,
				func() any { if alHas(seen, l) { return alPut(backM, l, true) }; return backM }(),
				pred1,
				nil,
			)
		case 15, 16, 17, 47:
			l := func() any { if (op <= 16) { return nth(2, ins) }; return alHead(alTail(ins)) }()
			pred1 := func() any { if alTruthy(xaBeX64PeepLocalLblP(l)) { return xaBeX64PeepNotePred(predM, l, alSym("bad")) }; return predM }()
			return xaBeX64PeepLabelInfoM(
				rest,
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				seen,
				alPut(backM, l, true),
				pred1,
				nil,
			)
		default:
			return xaBeX64PeepLabelInfoM(rest, refM, flagM, seen, backM, predM, ins)
		}
	}
}

// Single-pass IR label scan collecting referenced labels, flag-discarding label entries, and backward/indirect
// targets (`back-m`), returning `(list ref-m flag-m back-m)` so forward-only labels can safely intersect `copy-m`.
func xaBeX64PeepLabelInfoEx(xs any, refM any, flagM any, seen any, backM any) any {
	r := xaBeX64PeepLabelInfoR2(xs, refM, flagM, seen, backM, map[any]any{}, nil)
	return []any{nth(0, r), nth(1, r), nth(2, r)}
}

// Collect referenced labels and independently prove which label entries discard incoming flags.
func xaBeX64PeepLabelInfo(xs any, refM any, flagM any) any {
	r := xaBeX64PeepLabelInfoEx(xs, refM, flagM, map[any]any{}, map[any]any{})
	return alCons(nth(0, r), nth(1, r))
}

// Follow copy-m chains (max 4 hops) to find the canonical GPR holding the same value as r.
func xaBeX64PeepCopyRoot(r any, copyM any, fuel any) any {
	if ((copyM == nil) || (fuel <= 0)) {
		return r
	} else {
		hit := xaBeX64PeepAlGet(r, copyM)
		if (hit == nil) {
			return r
		} else {
			return xaBeX64PeepCopyRoot(hit, copyM, alWrap((fuel - 1)))
		}
	}
}

// Substitute READ-ONLY GPR source operands of `ins` using `copy-m` so redundant copies become dead.
// Never substitutes into destination/RMW operands, never places rsp/r12 in a SIB index, never substitutes rbp
// (copy-m excludes rsp/rbp), and never rewrites `mov-ripr` to source r11 (far JIT invariant).
func xaBeX64PeepSubstIns(ins any, copyM any) any {
	if (copyM == nil) {
		return ins
	} else {
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 1:
			d := nth(1, ins)
			s := nth(2, ins)
			s1 := xaBeX64PeepCopyRoot(s, copyM, 4)
			if (s1 == s) {
				return ins
			} else {
				return []any{1, d, s1}
			}
		case 10, 13:
			r := nth(1, ins)
			r1 := xaBeX64PeepCopyRoot(r, copyM, 4)
			if (r1 == r) {
				return ins
			} else {
				return []any{op, r1, nth(2, ins)}
			}
		case 22, 28:
			a := nth(1, ins)
			b := nth(2, ins)
			a1 := xaBeX64PeepCopyRoot(a, copyM, 4)
			b1 := xaBeX64PeepCopyRoot(b, copyM, 4)
			if ((a1 == a) && (b1 == b)) {
				return ins
			} else {
				return []any{op, a1, b1}
			}
		case 2, 14, 38, 135, 143:
			b := nth(2, ins)
			b1 := func() any { if (b == 5) { return 5 }; return xaBeX64PeepCopyRoot(b, copyM, 4) }()
			if (b1 == b) {
				return ins
			} else {
				return []any{op, nth(1, ins), b1, nth(3, ins)}
			}
		case 3, 39, 136, 144:
			b := nth(1, ins)
			v := nth(3, ins)
			b1 := func() any { if (b == 5) { return 5 }; return xaBeX64PeepCopyRoot(b, copyM, 4) }()
			v1 := xaBeX64PeepCopyRoot(v, copyM, 4)
			if ((b1 == b) && (v1 == v)) {
				return ins
			} else {
				return []any{op, b1, nth(2, ins), v1}
			}
		case 148:
			b := nth(2, ins)
			idx := nth(3, ins)
			b1 := func() any { if (b == 5) { return 5 }; return xaBeX64PeepCopyRoot(b, copyM, 4) }()
			i0 := xaBeX64PeepCopyRoot(idx, copyM, 4)
			i1 := func() any { if ((i0 & 7) == 4) { return idx }; return i0 }()
			if ((b1 == b) && (i1 == idx)) {
				return ins
			} else {
				return []any{148, nth(1, ins), b1, i1, nth(4, ins), nth(5, ins)}
			}
		case 40, 42, 44, 187, 120:
			b := nth(2, ins)
			idx := nth(3, ins)
			b1 := func() any { if (b == 5) { return 5 }; return xaBeX64PeepCopyRoot(b, copyM, 4) }()
			i0 := xaBeX64PeepCopyRoot(idx, copyM, 4)
			i1 := func() any { if ((i0 & 7) == 4) { return idx }; return i0 }()
			if ((b1 == b) && (i1 == idx)) {
				return ins
			} else {
				t4 := alTail(alTail(alTail(alTail(ins))))
				if pairp(t4) {
					return []any{op, nth(1, ins), b1, i1, alHead(t4)}
				} else {
					return []any{op, nth(1, ins), b1, i1}
				}
			}
		case 41, 43, 45, 188:
			b := nth(1, ins)
			idx := nth(2, ins)
			v := nth(3, ins)
			b1 := func() any { if (b == 5) { return 5 }; return xaBeX64PeepCopyRoot(b, copyM, 4) }()
			i0 := xaBeX64PeepCopyRoot(idx, copyM, 4)
			i1 := func() any { if ((i0 & 7) == 4) { return idx }; return i0 }()
			v1 := xaBeX64PeepCopyRoot(v, copyM, 4)
			if ((b1 == b) && (i1 == idx) && (v1 == v)) {
				return ins
			} else {
				t4 := alTail(alTail(alTail(alTail(ins))))
				if pairp(t4) {
					return []any{op, b1, i1, v1, alHead(t4)}
				} else {
					return []any{op, b1, i1, v1}
				}
			}
		case 23, 24, 25, 26, 27, 37, 56, 69, 78, 189, 79, 92, 139:
			d := nth(1, ins)
			s := nth(2, ins)
			if ((op == 27) && (d == s)) {
				return ins
			} else {
				s1 := xaBeX64PeepCopyRoot(s, copyM, 4)
				if (s1 == s) {
					return ins
				} else {
					return []any{op, d, s1}
				}
			}
		case 77:
			s := nth(2, ins)
			s1 := xaBeX64PeepCopyRoot(s, copyM, 4)
			if (s1 == s) {
				return ins
			} else {
				return []any{77, nth(1, ins), s1, nth(3, ins)}
			}
		case 76:
			s := nth(3, ins)
			s1 := xaBeX64PeepCopyRoot(s, copyM, 4)
			if (s1 == s) {
				return ins
			} else {
				return []any{76, nth(1, ins), nth(2, ins), s1}
			}
		case 145:
			s := nth(3, ins)
			s1 := xaBeX64PeepCopyRoot(s, copyM, 4)
			if (s1 == s) {
				return ins
			} else {
				return []any{145, nth(1, ins), nth(2, ins), s1}
			}
		case 71:
			v := nth(2, ins)
			v1 := xaBeX64PeepCopyRoot(v, copyM, 4)
			if (v1 == v) {
				return ins
			} else {
				return []any{71, nth(1, ins), v1}
			}
		case 17:
			v := nth(2, ins)
			v0 := xaBeX64PeepCopyRoot(v, copyM, 4)
			v1 := func() any { if (v0 == 11) { return v }; return v0 }()
			if (v1 == v) {
				return ins
			} else {
				return []any{17, nth(1, ins), v1}
			}
		default:
			return ins
		}
	}
}

// Preserve a non-nested base flag fact (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`) across a flag-free def of GPR `d`.
func xaBeX64PeepBaseFlagsOnDef(lf any, d any) any {
	if ((lf == nil) || alEq(alHead(lf), alSym("logic"))) {
		return nil
	} else {
		__xar_case_k := alHead(lf)
		switch __xar_case_k {
		case alSym("cmp-ri"), alSym("test-ri"):
			if (nth(1, lf) == d) {
				return nil
			} else {
				return lf
			}
		case alSym("cmp-rr"), alSym("test-rr"):
			if ((nth(1, lf) == d) || (nth(2, lf) == d)) {
				return nil
			} else {
				return lf
			}
		default:
			return nil
		}
	}
}

// Preserve non-logic `last-flags` (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`/`setcc`) across flag-free defs that do not
// modify any compared register; `'logic` is invalidated to preserve existing `test`-after-`mov` expectations.
func xaBeX64PeepFlagsOnDef(lastFlags any, d any) any {
	if ((lastFlags == nil) || alEq(alHead(lastFlags), alSym("logic"))) {
		return nil
	} else if alEq(alHead(lastFlags), alSym("setcc")) {
		b1 := xaBeX64PeepBaseFlagsOnDef(nth(1, lastFlags), d)
		if (nth(2, lastFlags) == d) {
			return b1
		} else {
			return []any{alSym("setcc"), b1, nth(2, lastFlags), nth(3, lastFlags)}
		}
	} else {
		return xaBeX64PeepBaseFlagsOnDef(lastFlags, d)
	}
}

// Upsert `(r . v)` into `const-m`, removing any prior binding for `r` (and skipping rsp/rbp).
func xaBeX64PeepConstSet(r any, v any, constM any) any {
	if ((r == 4) || (r == 5)) {
		return constM
	} else {
		return alCons(alCons(r, v), func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }())
	}
}

// Statically evaluate `(5 cc tgt)` against `last-flags` and `const-m`; returns `'taken`, `'not-taken`, or nil.
func xaBeX64PeepStaticJcc(cc any, lastFlags any, constM any) any {
	lf := func() any {
		if ((lastFlags == nil) || (constM == nil)) {
			return nil
		} else if alEq(alHead(lastFlags), alSym("setcc")) {
			return nth(1, lastFlags)
		} else {
			return lastFlags
		}
	}()
	if (lf == nil) {
		return nil
	} else {
		tag := alHead(lf)
		if ((alEq(tag, alSym("test-rr")) && (nth(1, lf) == nth(2, lf))) || alEq(tag, alSym("logic"))) {
			k := xaBeX64PeepAlGet(
				func() any { if alEq(tag, alSym("logic")) { return alTail(lf) }; return nth(1, lf) }(),
				constM,
			)
			if (k == nil) {
				return nil
			} else if alEqual(k, 0) {
				__xar_case_k := cc
				switch __xar_case_k {
				case "e":
					return alSym("taken")
				case "ne":
					return alSym("not-taken")
				default:
					return nil
				}
			} else if (alEq(k, alSym("nz")) || (numberp(k) && (!(alEqual(k, 0))))) {
				__xar_case_k := cc
				switch __xar_case_k {
				case "e":
					return alSym("not-taken")
				case "ne":
					return alSym("taken")
				default:
					return nil
				}
			} else {
				return nil
			}
		} else if alEq(tag, alSym("cmp-ri")) {
			imm := nth(2, lf)
			k := xaBeX64PeepAlGet(nth(1, lf), constM)
			if (alEq(k, alSym("nz")) && alEqual(imm, 0)) {
				__xar_case_k := cc
				switch __xar_case_k {
				case "e":
					return alSym("not-taken")
				case "ne":
					return alSym("taken")
				default:
					return nil
				}
			} else if (numberp(k) && alTruthy(xaBeX64I32Fits(k)) && alTruthy(xaBeX64I32Fits(imm))) {
				__xar_case_k := cc
				switch __xar_case_k {
				case "e":
					if alEqual(k, imm) {
						return alSym("taken")
					} else {
						return alSym("not-taken")
					}
				case "ne":
					if alEqual(k, imm) {
						return alSym("not-taken")
					} else {
						return alSym("taken")
					}
				case "l":
					if (k < imm) {
						return alSym("taken")
					} else {
						return alSym("not-taken")
					}
				case "le":
					if (k <= imm) {
						return alSym("taken")
					} else {
						return alSym("not-taken")
					}
				case "g":
					if (k > imm) {
						return alSym("taken")
					} else {
						return alSym("not-taken")
					}
				case "ge":
					if (k >= imm) {
						return alSym("taken")
					} else {
						return alSym("not-taken")
					}
				default:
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

// Refine `const-m` along the taken and fallthrough edges of `(5 cc tgt)` using `last-flags` (`cmp-ri`, `test-rr`,
// `logic`, and `setcc+movzx` boolean flags); returns `(cons taken-const-m fall-const-m)`.
func xaBeX64PeepBranchConsts(cc any, lastFlags any, constM any) any {
	if (lastFlags == nil) {
		return alCons(constM, constM)
	} else {
		isSc := alEq(alHead(lastFlags), alSym("setcc"))
		baseLf := func() any { if alTruthy(isSc) { return nth(1, lastFlags) }; return lastFlags }()
		inv := xaBeX64InvertCc(cc)
		tk0 := func() any {
			if alTruthy(isSc) {
				sr := nth(2, lastFlags)
				scc := nth(3, lastFlags)
				if alEqual(cc, scc) {
					return xaBeX64PeepConstSet(sr, 1, constM)
				} else if alEqual(inv, scc) {
					return xaBeX64PeepConstSet(sr, 0, constM)
				} else {
					return constM
				}
			} else {
				return constM
			}
		}()
		fl0 := func() any {
			if alTruthy(isSc) {
				sr := nth(2, lastFlags)
				scc := nth(3, lastFlags)
				if alEqual(cc, scc) {
					return xaBeX64PeepConstSet(sr, 0, constM)
				} else if alEqual(inv, scc) {
					return xaBeX64PeepConstSet(sr, 1, constM)
				} else {
					return constM
				}
			} else {
				return constM
			}
		}()
		if (baseLf == nil) {
			return alCons(tk0, fl0)
		} else {
			tag := alHead(baseLf)
			if alEq(tag, alSym("cmp-ri")) {
				r := nth(1, baseLf)
				imm := nth(2, baseLf)
				if alEqual(cc, "e") {
					return alCons(xaBeX64PeepConstSet(r, imm, tk0), func() any { if alEqual(imm, 0) { return xaBeX64PeepConstSet(r, alSym("nz"), fl0) }; return fl0 }())
				} else if alEqual(cc, "ne") {
					return alCons(func() any { if alEqual(imm, 0) { return xaBeX64PeepConstSet(r, alSym("nz"), tk0) }; return tk0 }(), xaBeX64PeepConstSet(r, imm, fl0))
				} else {
					return alCons(tk0, fl0)
				}
			} else if ((alEq(tag, alSym("test-rr")) && (nth(1, baseLf) == nth(2, baseLf))) ||
				alEq(tag, alSym("logic"))) {
				r := func() any { if alEq(tag, alSym("logic")) { return alTail(baseLf) }; return nth(1, baseLf) }()
				if alEqual(cc, "e") {
					return alCons(xaBeX64PeepConstSet(r, 0, tk0), xaBeX64PeepConstSet(r, alSym("nz"), fl0))
				} else if alEqual(cc, "ne") {
					return alCons(xaBeX64PeepConstSet(r, alSym("nz"), tk0), xaBeX64PeepConstSet(r, 0, fl0))
				} else {
					return alCons(tk0, fl0)
				}
			} else {
				return alCons(tk0, fl0)
			}
		}
	}
}

// Drop a dead `cmp`/`test` immediately at the head of reversed `acc` after folding a statically not-taken `jcc`,
// provided RFLAGS is dead in `r1`.
func xaBeX64PeepTrimDeadCmp(acc any, r1 any, flagM any) any {
	if (pairp(acc) &&
		alTruthy(func() any {
			op0 := alHead(alHead(acc))
			return ((op0 == 10) || (op0 == 13) || (op0 == 22) || (op0 == 28))
		}()) &&
		alTruthy(xaBeX64PeepFlagsDeadNextP(r1, flagM, 12))) {
		return alTail(acc)
	} else {
		return acc
	}
}

// Skip unreachable straight-line non-label instructions immediately following a statically folded unconditional jump.
func xaBeX64PeepSkipDeadToLbl(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(alHead(xs)) == 0) {
		return xs
	} else {
		return xaBeX64PeepSkipDeadToLbl(alTail(xs))
	}
}

// Recognize complete arithmetic flag overwrites and AIR ABI calls/returns/indirect tailcalls, which pass no flags.
// Return true if `op` overwrites RFLAGS without reading it (O(1) jump-table dispatch).
func xaBeX64PeepFlagSinkP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 9, 10, 11, 12, 13, 21, 22, 23, 24, 25, 26, 27, 28, 31, 32, 33, 59, 60, 69, 91, 163:
		return true
	default:
		return nil
	}
}

// Allow straight-line copies and address calculations between a zero and its flag overwrite.
func xaBeX64PeepFlagTranspP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 1, 2, 3, 4, 14, 15, 16, 17, 18, 19, 20, 34, 35, 36, 38, 39, 40, 41, 42, 43, 44, 187, 45, 188, 51, 191, 56, 70, 71, 79, 80, 81, 92, 93, 94, 95, 96, 97, 98, 114, 115, 120, 135, 136, 141, 142, 143, 144, 145, 148, 150, 151, 152, 168, 180, 181, 192, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 203, 204, 205, 206, 208, 209, 210, 211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226:
		return true
	default:
		return nil
	}
}

// Look through a bounded run of transparent instructions or to a separately proven jump target or non-local tailcall.
func xaBeX64PeepFlagsDeadNextP(rest any, flagM any, fuel any) any {
	if ((rest == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(rest)
		op := alHead(ins)
		if alTruthy(xaBeX64PeepFlagSinkP(op)) {
			return (!alTruthy(xaPeepNopP(ins)))
		} else if ((op == 7) || (op == 8)) {
			tgt := nth(1, ins)
			return ((!alTruthy(xaBeX64PeepLocalLblP(tgt))) || ((!(flagM == nil)) && alHas(flagM, tgt)))
		} else if alTruthy(xaBeX64PeepFlagTranspP(op)) {
			return xaBeX64PeepFlagsDeadNextP(alTail(rest), flagM, alWrap((fuel - 1)))
		} else {
			return nil
		}
	}
}

// Check whether target-lbl appears among consecutive leading labels or align16 NOPs of xs.
func xaBeX64PeepLeadingLblP(xs any, targetLbl any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 0) {
			if alEqual(nth(1, ins), targetLbl) {
				return true
			} else {
				return xaBeX64PeepLeadingLblP(alTail(xs), targetLbl)
			}
		} else if ((op == 51) || (op == 191)) {
			return xaBeX64PeepLeadingLblP(alTail(xs), targetLbl)
		} else {
			return nil
		}
	}
}

// Strictly check whether ins1 unconditionally overwrites GPR d without reading d.
func xaBeX64PeepOverwritesGprP(ins1 any, d any) any {
	op1 := alHead(ins1)
	if (op1 == 1) {
		return ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
	} else if (op1 == 4) {
		return (nth(1, ins1) == d)
	} else if (op1 == 2) {
		return ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
	} else if (op1 == 14) {
		return ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
	} else if ((op1 == 27) || (op1 == 163)) {
		return ((nth(1, ins1) == d) && (nth(2, ins1) == d))
	} else {
		return nil
	}
}

// Clean up fallthrough jmp/jcc or jcc-over-jmp at the tail of acc immediately before label lbl.
func xaBeX64PeepTrimAccLbl(acc any, lbl any) any {
	if (acc == nil) {
		return acc
	} else {
		p0 := alHead(acc)
		op0 := alHead(p0)
		if ((op0 == 7) && alEqual(nth(1, p0), lbl)) {
			return xaBeX64PeepTrimAccLbl(alTail(acc), lbl)
		} else if ((op0 == 5) && alEqual(nth(2, p0), lbl)) {
			return xaBeX64PeepTrimAccLbl(alTail(acc), lbl)
		} else if ((op0 == 7) &&
			pairp(alTail(acc)) &&
			(alHead(alHead(alTail(acc))) == 5) &&
			alEqual(nth(2, alHead(alTail(acc))), lbl) &&
			alTruthy(xaBeX64PeepLocalLblP(nth(1, p0)))) {
			return alCons([]any{5, xaBeX64InvertCc(nth(1, alHead(alTail(acc)))), nth(1, p0)}, alTail(alTail(acc)))
		} else {
			return acc
		}
	}
}

// Return true if `op` defines a single destination GPR in operand slot 1 (O(1) jump-table dispatch).
func xaBeX64PeepSingleGprDefP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 1, 2, 4, 11, 12, 14, 15, 16, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 40, 42, 44, 187, 56, 57, 58, 61, 62, 67, 69, 70, 77, 78, 189, 80, 84, 93, 120, 132, 135, 137, 183, 138, 207, 139, 141, 143, 148:
		return true
	default:
		return nil
	}
}

// Return true if an x86-64 IR opcode is a bitwise logic op (`and`/`or`/`xor` reg or imm) that sets ZF/SF on its result.
func xaBeX64PeepLogicOpP(op any) any {
	return ((op == 25) || (op == 26) || (op == 27) || (op == 31) || (op == 32) || (op == 33))
}

// Return true if an x86-64 IR opcode is an `add`/`sub` reg or imm op that sets flags on its result.
func xaBeX64PeepAddsubOpP(op any) any {
	return ((op == 11) || (op == 12) || (op == 23) || (op == 24))
}

// Fold `(14 r base disp)` + load OR scale-0 `lea-sib` consuming `r` and overwriting `r`.
func xaBeX64PeepFoldLeaLoad(ins any, ins1 any) any {
	r := nth(1, ins)
	base := nth(2, ins)
	disp := nth(3, ins)
	op1 := alHead(ins1)
	if (((op1 == 40) || (op1 == 42) || (op1 == 44) || (op1 == 187) || (op1 == 120)) &&
		(nth(1, ins1) == r) &&
		(nth(2, ins1) == r) &&
		(!(nth(3, ins1) == r)) &&
		alTruthy(xaBeX64SibRegsOkP(base, nth(3, ins1)))) {
		t4 := alTail(alTail(alTail(alTail(ins1))))
		disp2 := func() any { if pairp(t4) { return alHead(t4) }; return 0 }()
		sum := (disp + disp2)
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			if (sum == 0) {
				return []any{op1, r, base, nth(3, ins1)}
			} else {
				return []any{op1, r, base, nth(3, ins1), sum}
			}
		} else {
			return nil
		}
	} else if (((op1 == 2) || (op1 == 38) || (op1 == 135) || (op1 == 143)) &&
		(nth(1, ins1) == r) &&
		(nth(2, ins1) == r)) {
		sum := (disp + nth(3, ins1))
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			return []any{op1, r, base, sum}
		} else {
			return nil
		}
	} else if ((op1 == 148) && (nth(1, ins1) == r) && (nth(4, ins1) == 0)) {
		b2 := nth(2, ins1)
		i2 := nth(3, ins1)
		sum := (disp + nth(5, ins1))
		if (!alTruthy(xaBeX64I32Fits(sum))) {
			return nil
		} else if ((i2 == r) &&
			(!(b2 == r)) &&
			(!((base & 7) == 4)) &&
			(!(((b2 == 5) || (base == 5)) && (sum < 0)))) {
			return []any{148, r, b2, base, 0, sum}
		} else if ((b2 == r) &&
			(!(i2 == r)) &&
			(!((i2 & 7) == 4)) &&
			(!(((base == 5) || (i2 == 5)) && (sum < 0)))) {
			return []any{148, r, base, i2, 0, sum}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Retarget an address calculation copied back to its base when the next instruction kills the temporary.
func xaBeX64PeepFoldLeaCopy(ins any, rest any) any {
	mv := alHead(rest)
	tmp := nth(1, ins)
	base := nth(2, ins)
	if ((alHead(mv) == 1) &&
		(nth(1, mv) == base) &&
		(nth(2, mv) == tmp) &&
		(!(base == tmp)) &&
		(!((base == 4) || (base == 5) || (tmp == 4) || (tmp == 5))) &&
		pairp(alTail(rest))) {
		kill := alHead(alTail(rest))
		kOp := alHead(kill)
		if (((kOp == 1) || (kOp == 4) || (kOp == 14)) &&
			(nth(1, kill) == tmp) &&
			((kOp == 4) || (!(nth(2, kill) == tmp)))) {
			return []any{14, base, base, nth(3, ins)}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Intersect two alists keyed by integer, keeping only exact `(k . v)` pairs equal in both (`copy-m`/`slot-m`/`const-m`).
func xaBeX64PeepAlIsect(a1 any, a2 any, acc any) any {
	if ((a1 == nil) || (a2 == nil)) {
		return acc
	} else {
		p := alHead(a1)
		hit := xaBeX64PeepAlGet(alHead(p), a2)
		if ((!(hit == nil)) && alEqual(hit, alTail(p))) {
			return xaBeX64PeepAlIsect(alTail(a1), a2, alCons(p, acc))
		} else {
			return xaBeX64PeepAlIsect(alTail(a1), a2, acc)
		}
	}
}

// Intersect two `copy-m` alists, keeping only exact `(dst . src)` register equalities present in both.
func xaBeX64PeepCopyIsect(cm1 any, cm2 any, acc any) any {
	return xaBeX64PeepAlIsect(cm1, cm2, acc)
}

// Extract the back-edge map from a bare map/nil or the peephole configuration vector.
func xaBeX64PeepCfgBm(cfg any) any {
	if vecp(cfg) {
		return alVecRef(cfg, 0)
	} else {
		return cfg
	}
}

// Record `(list copy-m slot-m const-m)` along a forward local edge to `tgt` into `edge-cm` (intersecting on join).
func xaBeX64PeepRecordEdgeEx(tgt any, copyM any, slotM any, constM any, backM any, edgeCm any) any {
	bm := xaBeX64PeepCfgBm(backM)
	if ((bm == nil) || (!alTruthy(xaBeX64PeepLocalLblP(tgt))) || alHas(bm, tgt)) {
		return edgeCm
	} else {
		prev := alGet(edgeCm, tgt)
		if (prev == nil) {
			return alPut(edgeCm, tgt, []any{copyM, slotM, constM})
		} else if ((alHead(prev) == nil) && (alHead(alTail(prev)) == nil) && (nth(2, prev) == nil)) {
			return edgeCm
		} else {
			return alPut(edgeCm, tgt, []any{
				xaBeX64PeepAlIsect(alHead(prev), copyM, nil),
				xaBeX64PeepAlIsect(alHead(alTail(prev)), slotM, nil),
				xaBeX64PeepAlIsect(nth(2, prev), constM, nil),
			})
		}
	}
}

// Backwards-compatible forward-edge recorder carrying `copy-m` only.
func xaBeX64PeepRecordEdge(tgt any, copyM any, backM any, edgeCm any) any {
	return xaBeX64PeepRecordEdgeEx(tgt, copyM, nil, nil, backM, edgeCm)
}

// Return true if key `r` is bound in constant-reg alist `al`.
func xaBeX64PeepAlHasConstP(r any, al any) any {
	if (al == nil) {
		return nil
	} else if (alHead(alHead(al)) == r) {
		return true
	} else {
		return xaBeX64PeepAlHasConstP(r, alTail(al))
	}
}

// Tail-recursively filter constant-reg binding `r` from `const-m`.
func xaBeX64PeepAlDelConstLoop(r any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		return xaBeX64PeepAlDelConstLoop(
			r,
			alTail(al),
			func() any { if (alHead(p) == r) { return acc }; return alCons(p, acc) }(),
		)
	}
}

// Remove any constant-reg binding for `r` from `const-m` (zero-alloc when absent).
func xaBeX64PeepAlDelConst(r any, al any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeX64PeepAlHasConstP(r, al))))) {
		return al
	} else {
		return xaBeX64PeepAlDelConstLoop(r, al, acc)
	}
}

// Return true for single-value AIR runtime helpers guaranteed to return with `gs:[224] == 0`.
func xaBeX64PeepRtSvP(lbl any) any {
	return alAnd(
		stringp(lbl),
		func() any {
			return alAnd(
				(alLen(lbl) >= 6),
				func() any {
					return alAnd(
						(alAt(lbl, 0) == 114),
						func() any {
							return alAnd(
								(alAt(lbl, 1) == 116),
								func() any {
									return alAnd(
										(alAt(lbl, 2) == 95),
										func() any {
											return func() any {
												__xar_case_k := alAt(lbl, 3)
												switch __xar_case_k {
												case 97:
													return (alEqual(lbl, "rt_add2") || alEqual(lbl, "rt_add2_fold"))
												case 98:
													return (alEqual(lbl, "rt_b_vec_ref") ||
														alEqual(lbl, "rt_b_at") ||
														alEqual(lbl, "rt_b_cons") ||
														alEqual(lbl, "rt_b_equal") ||
														alEqual(lbl, "rt_b_bytes_skip_ws") ||
														alEqual(lbl, "rt_b_bytes_find_html_special") ||
														alEqual(lbl, "rt_b_bytes_scan_atom") ||
														alEqual(lbl, "rt_b_bytes_find_byte") ||
														alEqual(lbl, "rt_b_map_get") ||
														alEqual(lbl, "rt_b_map_put") ||
														alEqual(lbl, "rt_b_reverse") ||
														alEqual(lbl, "rt_b_substring"))
												case 99:
													return alEqual(lbl, "rt_cmp")
												case 100:
													return alEqual(lbl, "rt_div2")
												case 101:
													return alEqual(lbl, "rt_equal_bool")
												case 102:
													return alEqual(lbl, "rt_fbip_reverse")
												case 109:
													return (alEqual(lbl, "rt_mul2") || alEqual(lbl, "rt_mod2") || alEqual(lbl, "rt_mul2_fold"))
												case 110:
													return alEqual(lbl, "rt_neg")
												case 115:
													return (alEqual(lbl, "rt_sub2") ||
														alEqual(lbl, "rt_str_append2") ||
														alEqual(lbl, "rt_sub2_fold") ||
														alEqual(lbl, "rt_str_range_to_sym") ||
														alEqual(lbl, "rt_str_range_to_str"))
												default:
													return nil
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
		},
	)
}

// Fold `(148 r base idx sc disp)` (`lea-sib`) + following load `(2/38/135 r r disp2)` into one direct SIB load.
func xaBeX64PeepFoldLeasibLoad(ins any, ins1 any) any {
	r := nth(1, ins)
	base := nth(2, ins)
	idx := nth(3, ins)
	sc := nth(4, ins)
	op1 := alHead(ins1)
	sop := func() any {
		if ((op1 == 2) && (sc == 3)) {
			return 44
		} else if ((op1 == 2) && (sc == 0)) {
			return 187
		} else if ((op1 == 135) && (sc == 2)) {
			return 42
		} else if ((op1 == 38) && (sc == 0)) {
			return 40
		} else {
			return 0
		}
	}()
	if ((!(sop == 0)) &&
		(nth(1, ins1) == r) &&
		(nth(2, ins1) == r) &&
		alTruthy(xaBeX64SibRegsOkP(base, idx))) {
		sum := (nth(5, ins) + nth(3, ins1))
		if (alTruthy(xaBeX64I32Fits(sum)) && (!(((base == 5) || (idx == 5)) && (sum < 0)))) {
			if (sum == 0) {
				return []any{sop, r, base, idx}
			} else {
				return []any{sop, r, base, idx, sum}
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Return true when `(1 d s)` immediately precedes `(7 tgt)`, `(8 tgt)`, or `(0 tgt)` (past markers) whose
// precomputed `pred-m` entry relies on that copy edge (including post-`subst-ins` `copy-root` sources), so
// rewriting `(1 d s)` to `(4 d sc)` would break R1 copy tracking.
// local
func xaBeX64PeepPredCopyP(d int64, s int64, xs any, copyM any, backM any) any {
	if ((xs == nil) || (!vecp(backM)) || (alLen(backM) <= 1)) {
		return nil
	} else if alTruthy(func() any {
		op := alHead(alHead(xs))
		return ((op == 51) || (op == 191))
	}()) {
		return xaBeX64PeepPredCopyP(d, s, alTail(xs), copyM, backM)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		pm := alVecRef(backM, 1)
		return alAnd(
			(!(pm == nil)),
			func() any {
				return alAnd(
					((op == 7) || (op == 8) || (op == 0)),
					func() any {
						return func() any {
							fact := alGet(pm, alHead(alTail(ins)))
							return alAnd(
								pairp(fact),
								func() any {
									return alAnd(
										alEq(alHead(fact), alSym("copy")),
										func() any {
											return func() any {
												fd := alHead(alTail(fact))
												fs := alTail(alTail(fact))
												return (((fd == d) && ((fs == s) || (xaBeX64PeepCopyRoot(fs, copyM, 4) == s))) ||
													((op == 0) && (fs == d) && ((fd == s) || (xaBeX64PeepCopyRoot(fd, copyM, 4) == s))))
											}()
										},
									)
								},
							)
						}()
					},
				)
			},
		)
	}
}

// Return true when register `d` feeds a nearby fixnum tag guard (`or`/`test`/`and` with 7) before being
// overwritten or crossing control flow, so `(1 d s)` keeps its copy link for R1 verification.
// local
func xaBeX64PeepFeedsFxGuardP(d int64, xs any, fuel int64) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 25) && ((nth(1, ins) == d) || (nth(2, ins) == d))) {
			return true
		} else if (((op == 13) || (op == 31)) && (nth(1, ins) == d) && alEqual(nth(2, ins), 7)) {
			return true
		} else if ((op == 0) ||
			(op == 5) ||
			(op == 6) ||
			(op == 7) ||
			(op == 8) ||
			(op == 9) ||
			(op == 21) ||
			(op == 75) ||
			(op == 186)) {
			return nil
		} else if alTruthy(xaBeX64PeepOverwritesGprP(ins, d)) {
			return nil
		} else {
			return xaBeX64PeepFeedsFxGuardP(d, alTail(xs), alWrap((fuel - 1)))
		}
	}
}

// Forward streaming x86-64 peephole with constant-reg propagation (`const-m`), copy propagation (including
// exact intersection across forward-only local CFG edges via `back-m`/`edge-cm`), redundant cmp/test/mov/reload/store
// elimination, 3-op mov+add/lea+add -> lea/lea-sib, lea-sib+load -> SIB load, lea-rip+mov-rm -> mov-rrip, and branch cleanup.
func xaBeX64PeepRunEx(xs any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins0 := alHead(xs)
		ins := xaBeX64PeepSubstIns(ins0, copyM)
		r1 := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			return xaBeX64PeepArm0(
				ins,
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		case 51, 191:
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		case 1:
			return xaBeX64PeepArm1(
				ins,
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		case 2:
			return xaBeX64PeepArm2(
				ins,
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		default:
			return xaBeX64PeepRunExTail(
				ins,
				op,
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		}
	}
}

// Dispatch remaining (less-common) opcode arms of `xa-be-x64-peep-run-ex` to keep the main dispatcher under 150 LOC.
func xaBeX64PeepRunExTail(ins any, op any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 3:
		base := alHead(alTail(ins))
		off := nth(2, ins)
		r := nth(3, ins)
		if (!(base == 5)) {
			rc := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlGet(r, constM) }()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
			if (numberp(rc) && alTruthy(xaBeX64I32Fits(rc))) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					km1,
					lastFlags,
					backM,
					edgeCm,
					alCons([]any{142, base, off, rc}, acc),
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					km1,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		} else if ((off < 0) && (off >= safeSlotMin)) {
			cached := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlGet(off, slotM) }()
			if ((!(cached == nil)) && (cached == r)) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				sm0 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotOverlap(off, 8, slotM, nil) }()
				sm1 := func() any { if (r == 5) { return sm0 }; return alCons(alCons(off, r), sm0) }()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					sm1,
					constM,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				nil,
				constM,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 4:
		r := alHead(alTail(ins))
		imm := nth(2, ins)
		curK := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlGet(r, constM) }()
		if ((!(curK == nil)) && alEqual(curK, imm)) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else {
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, slotM, nil) }()
			km0 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
			km1 := func() any { if ((r == 4) || (r == 5)) { return km0 }; return alCons(alCons(r, imm), km0) }()
			if (alEqual(imm, 0) && alTruthy(xaBeX64PeepFlagsDeadNextP(r1, alTail(refM), 8))) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					alCons(alSym("logic"), r),
					backM,
					edgeCm,
					alCons([]any{163, r, r}, acc),
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					xaBeX64PeepFlagsOnDef(lastFlags, r),
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		}
	case 5:
		return xaBeX64PeepArm5(
			ins,
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	case 6:
		ecm1 := xaBeX64PeepRecordEdgeEx(nth(2, ins), copyM, slotM, constM, backM, edgeCm)
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			ecm1,
			alCons(ins, acc),
		)
	case 7:
		if alTruthy(xaBeX64PeepLeadingLblP(r1, alHead(alTail(ins)))) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else if (pairp(acc) &&
			(alHead(alHead(acc)) == 5) &&
			alTruthy(xaBeX64PeepLocalLblP(alHead(alTail(ins)))) &&
			alTruthy(xaBeX64PeepLeadingLblP(r1, nth(2, alHead(acc))))) {
			inv := []any{5, xaBeX64InvertCc(nth(1, alHead(acc))), alHead(alTail(ins))}
			ecm1 := xaBeX64PeepRecordEdgeEx(alHead(alTail(ins)), copyM, slotM, constM, backM, edgeCm)
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				nil,
				nil,
				nil,
				nil,
				nil,
				backM,
				ecm1,
				alCons(inv, alTail(acc)),
			)
		} else {
			ecm1 := xaBeX64PeepRecordEdgeEx(alHead(alTail(ins)), copyM, slotM, constM, backM, edgeCm)
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				nil,
				nil,
				nil,
				nil,
				nil,
				backM,
				ecm1,
				alCons(ins, acc),
			)
		}
	case 8:
		ecm1 := xaBeX64PeepRecordEdgeEx(alHead(alTail(ins)), copyM, slotM, constM, backM, edgeCm)
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			nil,
			nil,
			nil,
			nil,
			nil,
			backM,
			ecm1,
			alCons(ins, acc),
		)
	case 10:
		r := alHead(alTail(ins))
		imm := nth(2, ins)
		if ((!(lastFlags == nil)) &&
			alEq(alHead(lastFlags), alSym("cmp-ri")) &&
			(nth(1, lastFlags) == r) &&
			alEqual(nth(2, lastFlags), imm)) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				[]any{alSym("cmp-ri"), r, imm},
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 13:
		r := alHead(alTail(ins))
		imm := nth(2, ins)
		if ((!(lastFlags == nil)) &&
			alEq(alHead(lastFlags), alSym("test-ri")) &&
			(nth(1, lastFlags) == r) &&
			alEqual(nth(2, lastFlags), imm)) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				[]any{alSym("test-ri"), r, imm},
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 22:
		a := alHead(alTail(ins))
		b := nth(2, ins)
		bc := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlGet(b, constM) }()
		if (numberp(bc) && alTruthy(xaBeX64I32Fits(bc))) {
			return xaBeX64PeepRunEx(
				alCons([]any{10, a, bc}, r1),
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else if ((!(lastFlags == nil)) &&
			alEq(alHead(lastFlags), alSym("cmp-rr")) &&
			(nth(1, lastFlags) == a) &&
			(nth(2, lastFlags) == b)) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				[]any{alSym("cmp-rr"), a, b},
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 28:
		a := alHead(alTail(ins))
		b := nth(2, ins)
		if ((!(lastFlags == nil)) &&
			(a == b) &&
			alEq(alHead(lastFlags), alSym("logic")) &&
			(alTail(lastFlags) == a)) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else if ((!(lastFlags == nil)) &&
			alEq(alHead(lastFlags), alSym("test-rr")) &&
			(((nth(1, lastFlags) == a) && (nth(2, lastFlags) == b)) ||
				((nth(1, lastFlags) == b) && (nth(2, lastFlags) == a)))) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				[]any{alSym("test-rr"), a, b},
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 15:
		r := alHead(alTail(ins))
		lbl := nth(2, ins)
		if (pairp(r1) &&
			(alHead(alHead(r1)) == 2) &&
			(nth(1, alHead(r1)) == r) &&
			(nth(2, alHead(r1)) == r) &&
			(nth(3, alHead(r1)) == 0)) {
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, slotM, nil) }()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
			lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
			return xaBeX64PeepRunEx(
				alTail(r1),
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				lf1,
				backM,
				edgeCm,
				alCons([]any{16, r, lbl}, acc),
			)
		} else {
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, slotM, nil) }()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
			lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				lf1,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 14:
		return xaBeX64PeepArm14(
			ins,
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	case 148:
		fls := func() any { if pairp(r1) { return xaBeX64PeepFoldLeasibLoad(ins, alHead(r1)) }; return nil }()
		if (!(fls == nil)) {
			r := nth(1, fls)
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, slotM, nil) }()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
			lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
			return xaBeX64PeepRunEx(
				alTail(r1),
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				lf1,
				backM,
				edgeCm,
				alCons(fls, acc),
			)
		} else {
			d := alHead(alTail(ins))
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
			sm1 := func() any {
				if ((nth(2, ins) == 5) || (nth(3, ins) == 5)) {
					return nil
				} else if (slotM == nil) {
					return nil
				} else {
					return xaBeX64PeepAlDelSlotReg(d, slotM, nil)
				}
			}()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
			lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				lf1,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 145:
		return xaBeX64PeepArm145(
			ins,
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	default:
		return xaBeX64PeepRunExTailB(
			ins,
			op,
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	}
}

// Sign-extend an integer immediate `v` to sub-64-bit AIR width `wty` ("i8"/"i16"/"i32"), matching `movsx`
// (normalizes negative `mod` remainders so negative fixnums and BigInts match 2's-complement bit truncation).
func xaBeX64FoldTruncImm(v any, wty any) any {
	if alEqual(wty, "i8") {
		b := alMod(v, 256)
		u := func() any { if (b < 0) { return (b + 256) }; return b }()
		if (u >= 128) {
			return (u - 256)
		} else {
			return u
		}
	} else if alEqual(wty, "i16") {
		b := alMod(v, 65536)
		u := func() any { if (b < 0) { return (b + 65536) }; return b }()
		if (u >= 32768) {
			return (u - 65536)
		} else {
			return u
		}
	} else if alEqual(wty, "i32") {
		b := alMod(v, 4294967296)
		u := func() any { if (b < 0) { return (b + 4294967296) }; return b }()
		if (u >= 2147483648) {
			return (u - 4294967296)
		} else {
			return u
		}
	} else {
		return v
	}
}

// True when `op` is a narrow memory store whose width (8/16/32) is at most `w`, so it only reads the low bits.
// local
func xaBeX64PeepNarrowStoreP(op any, w any) any {
	return (((op == 39) && (w >= 8)) || ((op == 144) && (w >= 16)) || ((op == 136) && (w >= 32)))
}

// True when GPR `d` is neither a multi-value return register (rax/rcx/rdx/r8) nor callee-saved/frame/stack reg.
// local
func xaBeX64PeepDeadAtRetP(d any) any {
	return ((!(d == 0)) &&
		(!(d == 1)) &&
		(!(d == 2)) &&
		(!(d == 8)) &&
		(!(d == 3)) &&
		(!(d == 4)) &&
		(!(d == 5)) &&
		(!(d == 12)) &&
		(!(d == 13)) &&
		(!(d == 14)) &&
		(!(d == 15)))
}

// True when GPR `d` is immediately dead (overwritten without being read, or function returns with d dead) in `xs`.
// local
func xaBeX64PeepDeadAfterP(d any, xs any, fuel int64) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 21) {
			return xaBeX64PeepDeadAtRetP(d)
		} else if (op == 4) {
			if (alHead(alTail(ins)) == d) {
				return true
			} else {
				return xaBeX64PeepDeadAfterP(d, alTail(xs), alWrap((fuel - 1)))
			}
		} else if (((op == 27) || (op == 163)) && (alHead(alTail(ins)) == nth(2, ins))) {
			if (alHead(alTail(ins)) == d) {
				return true
			} else {
				return xaBeX64PeepDeadAfterP(d, alTail(xs), alWrap((fuel - 1)))
			}
		} else if ((op == 1) || (op == 2) || (op == 14) || (op == 38) || (op == 135) || (op == 143)) {
			if ((alHead(alTail(ins)) == d) && (!(nth(2, ins) == d))) {
				return true
			} else if (nth(2, ins) == d) {
				return nil
			} else {
				return xaBeX64PeepDeadAfterP(d, alTail(xs), alWrap((fuel - 1)))
			}
		} else if ((op == 40) || (op == 42) || (op == 44) || (op == 148) || (op == 187)) {
			if ((alHead(alTail(ins)) == d) && (!(nth(2, ins) == d)) && (!(nth(3, ins) == d))) {
				return true
			} else if ((nth(2, ins) == d) || (nth(3, ins) == d)) {
				return nil
			} else {
				return xaBeX64PeepDeadAfterP(d, alTail(xs), alWrap((fuel - 1)))
			}
		} else if ((op == 10) ||
			(op == 11) ||
			(op == 12) ||
			(op == 13) ||
			(op == 31) ||
			(op == 32) ||
			(op == 33) ||
			(op == 34) ||
			(op == 35) ||
			(op == 36)) {
			if ((alHead(alTail(ins)) == d) || (!(numberp(nth(2, ins))))) {
				return nil
			} else {
				return xaBeX64PeepDeadAfterP(d, alTail(xs), alWrap((fuel - 1)))
			}
		} else if ((op == 39) || (op == 136) || (op == 144) || (op == 3)) {
			if ((alHead(alTail(ins)) == d) || (nth(3, ins) == d)) {
				return nil
			} else {
				return xaBeX64PeepDeadAfterP(d, alTail(xs), alWrap((fuel - 1)))
			}
		} else if (op == 150) {
			return xaBeX64PeepDeadAfterP(d, alTail(xs), alWrap((fuel - 1)))
		} else if (op == 142) {
			if (alHead(alTail(ins)) == d) {
				return nil
			} else {
				return xaBeX64PeepDeadAfterP(d, alTail(xs), alWrap((fuel - 1)))
			}
		} else {
			return nil
		}
	}
}

// Try to eliminate `(189 d s)` + `(1 r d)` (e.g. `tzcnt rsi, rcx; mov rcx, rsi`) by targeting `r` directly and
// substituting straight-line uses of `d` -> `r` until `d` dies (ret/overwrite) before `r` is modified.
// Returns the rewritten tail `(cons (list 189 r s) rest')` or nil.
// local
func xaBeX64PeepTzcntCoal(d any, s any, r any, rest any, fuel int64, acc any) any {
	if ((rest == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(rest)
		op := alHead(ins)
		if ((op == 21) && alTruthy(xaBeX64PeepDeadAtRetP(d))) {
			return xaRevPrepend(alCons(ins, acc), alTail(rest))
		} else if ((op == 0) ||
			(op == 5) ||
			(op == 6) ||
			(op == 7) ||
			(op == 8) ||
			(op == 9) ||
			(op == 59) ||
			(op == 60)) {
			return nil
		} else if ((op == 4) && (!(alHead(alTail(ins)) == r))) {
			if (alHead(alTail(ins)) == d) {
				return xaRevPrepend(acc, rest)
			} else {
				return xaBeX64PeepTzcntCoal(d, s, r, alTail(rest), alWrap((fuel - 1)), alCons(ins, acc))
			}
		} else if (((op == 57) || (op == 58) || (op == 67)) &&
			(!(d == 1)) &&
			(!(r == 1)) &&
			(!(alHead(alTail(ins)) == r)) &&
			(!(alHead(alTail(ins)) == d))) {
			return xaBeX64PeepTzcntCoal(d, s, r, alTail(rest), alWrap((fuel - 1)), alCons(ins, acc))
		} else if (((op == 34) || (op == 35) || (op == 36) || (op == 11) || (op == 12)) &&
			(!(alHead(alTail(ins)) == r)) &&
			(!(alHead(alTail(ins)) == d))) {
			return xaBeX64PeepTzcntCoal(d, s, r, alTail(rest), alWrap((fuel - 1)), alCons(ins, acc))
		} else if ((op == 1) && (!(alHead(alTail(ins)) == r)) && (!(alHead(alTail(ins)) == d))) {
			s2 := func() any { if (nth(2, ins) == d) { return r }; return nth(2, ins) }()
			return xaBeX64PeepTzcntCoal(
				d,
				s,
				r,
				alTail(rest),
				alWrap((fuel - 1)),
				alCons([]any{1, alHead(alTail(ins)), s2}, acc),
			)
		} else if (((op == 23) || (op == 24) || (op == 25) || (op == 26) || (op == 27)) &&
			(!(alHead(alTail(ins)) == r)) &&
			(!(alHead(alTail(ins)) == d))) {
			s2 := func() any { if (nth(2, ins) == d) { return r }; return nth(2, ins) }()
			return xaBeX64PeepTzcntCoal(
				d,
				s,
				r,
				alTail(rest),
				alWrap((fuel - 1)),
				alCons([]any{op, alHead(alTail(ins)), s2}, acc),
			)
		} else if (((op == 188) || (op == 45)) && (!(nth(1, ins) == d)) && (!(nth(2, ins) == d))) {
			sv := func() any { if (nth(3, ins) == d) { return r }; return nth(3, ins) }()
			nins := func() any { if pairp(alTail(alTail(alTail(alTail(ins))))) { return []any{op, nth(1, ins), nth(2, ins), sv, nth(4, ins)} }; return []any{op, nth(1, ins), nth(2, ins), sv} }()
			return xaBeX64PeepTzcntCoal(d, s, r, alTail(rest), alWrap((fuel - 1)), alCons(nins, acc))
		} else if ((op == 148) && (!(alHead(alTail(ins)) == r)) && (!(alHead(alTail(ins)) == d))) {
			b := func() any { if (nth(2, ins) == d) { return r }; return nth(2, ins) }()
			ix := func() any { if (nth(3, ins) == d) { return r }; return nth(3, ins) }()
			if (ix == 4) {
				return nil
			} else {
				return xaBeX64PeepTzcntCoal(
					d,
					s,
					r,
					alTail(rest),
					alWrap((fuel - 1)),
					alCons([]any{148, alHead(alTail(ins)), b, ix, nth(4, ins), nth(5, ins)}, acc),
				)
			}
		} else {
			return nil
		}
	}
}

// `(145 w d s)` arm: drop redundant movsx before narrow stores (or 8-bit `and 255`) by forwarding `s` directly.
func xaBeX64PeepArm145(ins any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	w := alHead(alTail(ins))
	d := nth(2, ins)
	s := nth(3, ins)
	if ((w == 8) &&
		(d == s) &&
		pairp(r1) &&
		(alHead(alHead(r1)) == 31) &&
		(nth(1, alHead(r1)) == d) &&
		(nth(2, alHead(r1)) == 255)) {
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else if (pairp(r1) &&
		(!(s == 4)) &&
		(!(s == 5)) &&
		alTruthy(xaBeX64PeepNarrowStoreP(alHead(alHead(r1)), w)) &&
		(nth(3, alHead(r1)) == d) &&
		(!(nth(1, alHead(r1)) == d))) {
		stIns := alHead(r1)
		nst := []any{alHead(stIns), nth(1, stIns), nth(2, stIns), s}
		if alTruthy(xaBeX64PeepDeadAfterP(d, alTail(r1), 4)) {
			return xaBeX64PeepRunEx(
				alCons(nst, alTail(r1)),
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else {
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
			lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
			return xaBeX64PeepRunEx(
				alCons(nst, alTail(r1)),
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				lf1,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	} else {
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			lf1,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	}
}

// `(189 d s)` arm: coalesce `(189 d s)` + `(1 r d)` into `(189 r s)` when `d` dies before `r` changes.
func xaBeX64PeepArm189(ins any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	d := alHead(alTail(ins))
	s := nth(2, ins)
	coal := func() any {
		if (pairp(r1) &&
			(alHead(alHead(r1)) == 1) &&
			(nth(2, alHead(r1)) == d) &&
			alTruthy(func() any {
				r := alHead(alTail(alHead(r1)))
				return ((!(r == d)) && (!(r == 4)) && (!(r == 5)))
			}())) {
			return xaBeX64PeepTzcntCoal(d, s, alHead(alTail(alHead(r1))), alTail(r1), 12, nil)
		} else {
			return nil
		}
	}()
	if (!(coal == nil)) {
		r := alHead(alTail(alHead(r1)))
		acc0 := func() any {
			if (pairp(acc) &&
				(alHead(alHead(acc)) == 163) &&
				(alHead(alTail(alHead(acc))) == d) &&
				(nth(2, alHead(acc)) == d)) {
				return alTail(acc)
			} else {
				return acc
			}
		}()
		acc1 := func() any { if (r == s) { return acc0 }; return alCons([]any{163, r, r}, acc0) }()
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, xaBeX64PeepAlDelCopy(d, copyM, nil), nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, xaBeX64PeepAlDelAnd(d, andM, nil), nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, xaBeX64PeepAlDelSlotReg(d, slotM, nil), nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, xaBeX64PeepAlDelConst(d, constM, nil), nil) }()
		return xaBeX64PeepRunEx(
			coal,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			nil,
			backM,
			edgeCm,
			alCons([]any{189, r, s}, acc1),
		)
	} else {
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			nil,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	}
}

// Fold `(34 d k)` (`shl d, k`, k in 1..3) + optional `(11 d imm)` / `(14 t d imm)` + optional independent
// stack reload `(2 tmp 5 off)` + `(148 dst b idx 0 disp2)` into one scaled `lea-sib` `(148 dst b d k disp)`
// when `d` (and `t`) and flags are dead after the `lea-sib`. Returns `(cons emitted-list rest)` or nil.
// local
func xaBeX64PeepFoldShlLeasib(ins any, r1 any, refM any) any {
	d := alHead(alTail(ins))
	k := nth(2, ins)
	if ((r1 == nil) || (!numberp(k)) || (k < 1) || (k > 3) || (d == 4) || (d == 5)) {
		return nil
	} else {
		ins1 := alHead(r1)
		op1 := alHead(ins1)
		if ((op1 == 148) && (nth(4, ins1) == 0)) {
			dst := nth(1, ins1)
			b := nth(2, ins1)
			i := nth(3, ins1)
			disp := nth(5, ins1)
			other := func() any {
				if ((i == d) && (!(b == d))) {
					return b
				} else if ((b == d) && (!(i == d))) {
					return i
				} else {
					return -1
				}
			}()
			r2 := alTail(r1)
			if ((other >= 0) &&
				(!((other == 5) && (disp < 0))) &&
				((dst == d) || alTruthy(xaBeX64PeepDeadAfterP(d, r2, 8))) &&
				alTruthy(xaBeX64PeepFlagsDeadNextP(r2, alTail(refM), 16))) {
				return alCons([]any{[]any{148, dst, other, d, k, disp}}, r2)
			} else {
				return nil
			}
		} else if (pairp(alTail(r1)) &&
			(((op1 == 11) && (alHead(alTail(ins1)) == d)) ||
				((op1 == 14) &&
					(nth(2, ins1) == d) &&
					(!(alHead(alTail(ins1)) == 4)) &&
					(!(alHead(alTail(ins1)) == 5))))) {
			treg := alHead(alTail(ins1))
			imm := func() any { if (op1 == 11) { return nth(2, ins1) }; return nth(3, ins1) }()
			m1 := alHead(alTail(r1))
			skipLd := ((alHead(m1) == 2) &&
				(nth(2, m1) == 5) &&
				(!(alHead(alTail(m1)) == d)) &&
				(!(alHead(alTail(m1)) == treg)) &&
				pairp(alTail(alTail(r1))) &&
				(alHead(alHead(alTail(alTail(r1)))) == 148))
			ins2 := func() any { if alTruthy(skipLd) { return alHead(alTail(alTail(r1))) }; return m1 }()
			r3 := func() any { if alTruthy(skipLd) { return alTail(alTail(alTail(r1))) }; return alTail(alTail(r1)) }()
			if (!((alHead(ins2) == 148) && (nth(4, ins2) == 0))) {
				return nil
			} else {
				dst := nth(1, ins2)
				b := nth(2, ins2)
				i := nth(3, ins2)
				sum := (imm + nth(5, ins2))
				other := func() any {
					if ((i == treg) && (!(b == treg)) && (!(b == d))) {
						return b
					} else if ((b == treg) && (!(i == treg)) && (!(i == d))) {
						return i
					} else {
						return -1
					}
				}()
				if ((other >= 0) &&
					alTruthy(xaBeX64I32Fits(sum)) &&
					(!((other == 5) && (sum < 0))) &&
					((!alTruthy(skipLd)) || ((!(alHead(alTail(m1)) == other)) && (!(alHead(alTail(m1)) == dst)))) &&
					((dst == d) || alTruthy(xaBeX64PeepDeadAfterP(d, r3, 8))) &&
					((treg == d) || (dst == treg) || alTruthy(xaBeX64PeepDeadAfterP(treg, r3, 8))) &&
					alTruthy(xaBeX64PeepFlagsDeadNextP(r3, alTail(refM), 16))) {
					return alCons(func() any { if alTruthy(skipLd) { return []any{m1, []any{148, dst, other, d, k, sum}} }; return []any{[]any{148, dst, other, d, k, sum}} }(), r3)
				} else {
					return nil
				}
			}
		} else {
			return nil
		}
	}
}

// True when `(31 d 65535)` immediately after `(143 d base disp)` is dead because `d` only feeds a 16-bit/8-bit
// store `(144/39 sb sd d)` (with `sb != d`) across up to 2 pure address instructions, then `d` and flags are dead.
// local
func xaBeX64PeepU16StoreDeadMaskP(d any, xs any, refM any, fuel int64) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 144) || (op == 39)) && (nth(3, ins) == d) && (!(nth(1, ins) == d))) {
			return alAnd(
				xaBeX64PeepDeadAfterP(d, alTail(xs), 10),
				func() any {
					return xaBeX64PeepFlagsDeadNextP(alTail(xs), alTail(refM), 32)
				},
			)
		} else if (((op == 14) || (op == 148)) &&
			(!(nth(1, ins) == d)) &&
			(!(nth(2, ins) == d)) &&
			((op == 14) || (!(nth(3, ins) == d)))) {
			return xaBeX64PeepU16StoreDeadMaskP(d, alTail(xs), refM, alWrap((fuel - 1)))
		} else {
			return nil
		}
	}
}

// `(143 d base disp)` arm: drop dead `(31 d 65535)` mask when `d` only feeds a 16-bit/8-bit store.
// local
func xaBeX64PeepArm143(ins any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	d := alHead(alTail(ins))
	dropMask := alAnd(
		(!(d == 4)),
		func() any {
			return alAnd(
				(!(d == 5)),
				func() any {
					return alAnd(
						pairp(r1),
						func() any {
							return alAnd(
								(alHead(alHead(r1)) == 31),
								func() any {
									return alAnd(
										(alHead(alTail(alHead(r1))) == d),
										func() any {
											return alAnd(
												alEqual(nth(2, alHead(r1)), 65535),
												func() any {
													return xaBeX64PeepU16StoreDeadMaskP(d, alTail(r1), refM, 3)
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
	cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
	am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
	sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
	km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
	lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
	return xaBeX64PeepRunEx(
		func() any { if alTruthy(dropMask) { return alTail(r1) }; return r1 }(),
		refM,
		safeSlotMin,
		hasJtblP,
		cm1,
		am1,
		sm1,
		km1,
		lf1,
		backM,
		edgeCm,
		alCons(ins, acc),
	)
}

// `(34 d k)` arm: fold shift + optional add/lea + optional stack reload + scale-0 `lea-sib` into one scaled `lea-sib`.
// local
func xaBeX64PeepArm34(ins any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	fl := xaBeX64PeepFoldShlLeasib(ins, r1, refM)
	if (!(fl == nil)) {
		return xaBeX64PeepRunEx(
			xaAppendFast(alHead(fl), alTail(fl)),
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else {
		d := alHead(alTail(ins))
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			nil,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	}
}

// Continuation of `xa-be-x64-peep-run-ex-tail`: remaining opcode arms.
func xaBeX64PeepRunExTailB(ins any, op any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 76:
		d := nth(2, ins)
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			lf1,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	case 140:
		d := nth(2, ins)
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		lf0 := xaBeX64PeepFlagsOnDef(lastFlags, d)
		if (pairp(r1) &&
			(alHead(alHead(r1)) == 141) &&
			(nth(1, alHead(r1)) == d) &&
			(!(d == 4)) &&
			(!(d == 5))) {
			return xaBeX64PeepRunEx(
				alTail(r1),
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				[]any{alSym("setcc"), lf0, d, alHead(alTail(ins))},
				backM,
				edgeCm,
				alCons(alHead(r1), alCons(ins, acc)),
			)
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				lf0,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 150:
		off := alHead(alTail(ins))
		imm := nth(2, ins)
		if ((off == 224) && alEqual(imm, 0)) {
			if (!(xaBeX64PeepAlGet(-1, constM) == nil)) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					alCons(alCons(-1, true), constM),
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		} else if ((off >= 217) && (off <= 231)) {
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				km1,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 71:
		off := alHead(alTail(ins))
		r := nth(2, ins)
		if ((off == 224) && (!(constM == nil)) && alEqual(xaBeX64PeepAlGet(r, constM), 0)) {
			km1 := func() any { if (!(xaBeX64PeepAlGet(-1, constM) == nil)) { return constM }; return alCons(alCons(-1, true), constM) }()
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				km1,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		} else if ((off >= 217) && (off <= 231)) {
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				km1,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 17:
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(11, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(11, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(11, slotM, nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(11, constM, nil) }()
		lf1 := xaBeX64PeepFlagsOnDef(lastFlags, 11)
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			lf1,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	case 79, 94, 95, 97, 114, 168, 196, 197, 210:
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	case 41, 43, 45, 188, 211:
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
		if ((alHead(alTail(ins)) == 5) || (nth(2, ins) == 5)) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				nil,
				km1,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				km1,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 142:
		base := alHead(alTail(ins))
		off := nth(2, ins)
		if (!(base == 5)) {
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				km1,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		} else if ((off < 0) && (off >= safeSlotMin)) {
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotOverlap(off, 8, slotM, nil) }()
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				sm1,
				constM,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				nil,
				constM,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 39, 136, 144, 96, 98, 115:
		if (!(alHead(alTail(ins)) == 5)) {
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				km1,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		} else {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				nil,
				constM,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 25, 26, 27, 31, 32, 33:
		d := alHead(alTail(ins))
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
		zself := ((op == 27) && (d == nth(2, ins)))
		km0 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		km1 := func() any { if (alTruthy(zself) && (!(d == 4)) && (!(d == 5))) { return alCons(alCons(d, 0), km0) }; return km0 }()
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			func() any { if alTruthy(xaPeepNopP(ins)) { return nil }; return alCons(alSym("logic"), d) }(),
			backM,
			edgeCm,
			alCons(func() any { if alTruthy(zself) { return []any{163, d, d} }; return ins }(), acc),
		)
	case 11, 12:
		return xaBeX64PeepArm1112(
			ins,
			op,
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	case 143:
		return xaBeX64PeepArm143(
			ins,
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	case 16, 38, 40, 42, 44, 187, 56, 70, 80, 84, 93, 120, 132, 135, 141:
		d := alHead(alTail(ins))
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			lf1,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	case 77:
		d := alHead(alTail(ins))
		s := nth(2, ins)
		imm := nth(3, ins)
		sc := func() any {
			if ((!(d == 4)) &&
				(!(d == 5)) &&
				(!(s == 4)) &&
				(!(s == 5)) &&
				(!((s & 7) == 4)) &&
				alTruthy(xaBeX64PeepFlagsDeadNextP(r1, alTail(refM), 8))) {
				return xaBeX64MulLeaSc(imm)
			} else {
				return 0
			}
		}()
		if (sc > 0) {
			return xaBeX64PeepRunEx(
				alCons([]any{148, d, s, s, sc, 0}, r1),
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else {
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				nil,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	case 189:
		return xaBeX64PeepArm189(
			ins,
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	case 34:
		return xaBeX64PeepArm34(
			ins,
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	case 23, 24, 29, 30, 35, 36, 37, 57, 58, 61, 62, 67, 69, 78, 137, 183, 138, 207, 139, 163:
		d := alHead(alTail(ins))
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
		km0 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		km1 := func() any { if ((op == 163) && (d == nth(2, ins)) && (!(d == 4)) && (!(d == 5))) { return alCons(alCons(d, 0), km0) }; return km0 }()
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			nil,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	case 9:
		tgt := alHead(alTail(ins))
		svHit := alOr(
			xaBeX64PeepRtSvP(tgt),
			func() any {
				return alAnd(
					vecp(backM),
					func() any {
						return alAnd(
							(alLen(backM) > 3),
							func() any {
								return func() any {
									svm := alVecRef(backM, 3)
									return ((!(svm == nil)) && alHas(svm, tgt))
								}()
							},
						)
					},
				)
			},
		)
		km1 := func() any { if alTruthy(svHit) { return []any{alCons(-1, true)} }; return nil }()
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			nil,
			nil,
			nil,
			km1,
			nil,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	default:
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			nil,
			nil,
			nil,
			nil,
			nil,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	}
}

// `(0 lbl)` arm: drop unreferenced local labels and refresh alias/const/slot state at join points from edge records.
func xaBeX64PeepArm0(ins any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	lbl := alHead(alTail(ins))
	fallP := alAnd(
		pairp(acc),
		func() any {
			return func() any {
				pop := alHead(alHead(acc))
				return (!((pop == 7) || (pop == 8) || (pop == 21) || (pop == 60)))
			}()
		},
	)
	acc1 := xaBeX64PeepTrimAccLbl(acc, lbl)
	bm := xaBeX64PeepCfgBm(backM)
	if ((!alTruthy(hasJtblP)) && alTruthy(xaBeX64PeepLocalLblP(lbl)) && (!(alHas(alHead(refM), lbl)))) {
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			alCons(ins, acc1),
		)
	} else if ((!(bm == nil)) &&
		(!(alHas(bm, lbl))) &&
		alTruthy(xaBeX64PeepLocalLblP(lbl)) &&
		alHas(edgeCm, lbl)) {
		ec := alGet(edgeCm, lbl)
		ecCm := nth(0, ec)
		ecSm := nth(1, ec)
		ecKm := nth(2, ec)
		cmIn := func() any { if alTruthy(fallP) { return xaBeX64PeepAlIsect(copyM, ecCm, nil) }; return ecCm }()
		smIn := func() any { if alTruthy(fallP) { return xaBeX64PeepAlIsect(slotM, ecSm, nil) }; return ecSm }()
		kmIn := func() any { if alTruthy(fallP) { return xaBeX64PeepAlIsect(constM, ecKm, nil) }; return ecKm }()
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cmIn,
			nil,
			smIn,
			kmIn,
			nil,
			backM,
			edgeCm,
			alCons(ins, acc1),
		)
	} else if (vecp(backM) && alTruthy(xaBeX64PeepLocalLblP(lbl)) && (!(alHas(alVecRef(backM, 2), lbl)))) {
		fact := alGet(alVecRef(backM, 1), lbl)
		ps := func() any { if (pairp(fact) && alEq(alHead(fact), alSym("slot"))) { return alTail(fact) }; return nil }()
		smIn := func() any {
			if (pairp(ps) &&
				(alHead(ps) >= safeSlotMin) &&
				((!alTruthy(fallP)) ||
					alTruthy(func() any {
						h := xaBeX64PeepAlGet(alHead(ps), slotM)
						return ((!(h == nil)) && (h == alTail(ps)))
					}()))) {
				return []any{ps}
			} else {
				return nil
			}
		}()
		pc := func() any { if (pairp(fact) && alEq(alHead(fact), alSym("copy"))) { return alTail(fact) }; return nil }()
		cmIn := func() any {
			if (pairp(pc) &&
				((!alTruthy(fallP)) ||
					alTruthy(func() any {
						h1 := xaBeX64PeepAlGet(alHead(pc), copyM)
						h2 := xaBeX64PeepAlGet(alTail(pc), copyM)
						return (((!(h1 == nil)) && (h1 == alTail(pc))) || ((!(h2 == nil)) && (h2 == alHead(pc))))
					}()))) {
				return []any{pc}
			} else {
				return nil
			}
		}()
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cmIn,
			nil,
			smIn,
			nil,
			nil,
			backM,
			edgeCm,
			alCons(ins, acc1),
		)
	} else {
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			nil,
			nil,
			nil,
			nil,
			nil,
			backM,
			edgeCm,
			alCons(ins, acc1),
		)
	}
}

// `(1 d s)` mov-rr arm: see earlier commit for full behavior comment.
func xaBeX64PeepArm1(ins any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	d := alHead(alTail(ins))
	s := nth(2, ins)
	sc := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlGet(s, constM) }()
	fcl := func() any { if (pairp(r1) && (!(d == 4)) && (!(d == 5)) && (!(d == s))) { return xaBeX64PeepFoldLeaLoad([]any{14, d, s, 0}, alHead(r1)) }; return nil }()
	if (d == s) {
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else if (!(fcl == nil)) {
		return xaBeX64PeepRunEx(
			alCons(fcl, alTail(r1)),
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else if ((!(d == 4)) &&
		(!(d == 5)) &&
		(!(d == 11)) &&
		(!(s == 4)) &&
		(!(s == 5)) &&
		(!(s == 11)) &&
		(!(d == s)) &&
		pairp(r1) &&
		(alHead(alHead(r1)) == 2) &&
		(alHead(alTail(alHead(r1))) == 11) &&
		(nth(2, alHead(r1)) == 5) &&
		pairp(alTail(r1)) &&
		alTruthy(func() any {
			i2 := alHead(alTail(r1))
			return alAnd(
				((alHead(i2) == 23) ||
					(alHead(i2) == 25) ||
					(alHead(i2) == 26) ||
					(alHead(i2) == 27) ||
					(alHead(i2) == 37)),
				func() any {
					return alAnd(
						(alHead(alTail(i2)) == d),
						func() any {
							return alAnd(
								(nth(2, i2) == 11),
								func() any {
									return xaBeX64PeepDeadAfterP(11, alTail(alTail(r1)), 10)
								},
							)
						},
					)
				},
			)
		}())) {
		ld := alHead(r1)
		alu := alHead(alTail(r1))
		r3 := alTail(alTail(r1))
		return xaBeX64PeepRunEx(
			alCons([]any{2, d, 5, nth(3, ld)}, alCons([]any{alHead(alu), d, s}, r3)),
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else if ((s == 11) &&
		(!(d == 4)) &&
		(!(d == 5)) &&
		(!(d == 11)) &&
		pairp(r1) &&
		(alHead(alHead(r1)) == 33) &&
		(nth(1, alHead(r1)) == d) &&
		pairp(alTail(r1)) &&
		(alHead(alHead(alTail(r1))) == 190) &&
		alTruthy(func() any {
			rmw := alHead(alTail(r1))
			return alAnd(
				(nth(3, rmw) == d),
				func() any {
					return alAnd(
						(!(nth(1, rmw) == d)),
						func() any {
							return alAnd(
								(!(nth(2, rmw) == d)),
								func() any {
									return alAnd(
										(!(nth(1, rmw) == 11)),
										func() any {
											return alAnd(
												(!(nth(2, rmw) == 11)),
												func() any {
													return alAnd(
														xaBeX64PeepDeadAfterP(d, alTail(alTail(r1)), 6),
														func() any {
															return xaBeX64PeepDeadAfterP(11, alTail(alTail(r1)), 6)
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
		}())) {
		xorI := alHead(r1)
		rmw := alHead(alTail(r1))
		nxor := []any{33, 11, nth(2, xorI)}
		nrmw := []any{190, nth(1, rmw), nth(2, rmw), 11, nth(4, rmw), nth(5, rmw)}
		return xaBeX64PeepRunEx(
			alCons(nxor, alCons(nrmw, alTail(alTail(r1)))),
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else if ((!(d == 4)) && (!(d == 5)) && pairp(r1) && alTruthy(xaBeX64PeepOverwritesGprP(alHead(r1), d))) {
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else if (pairp(r1) && (alHead(alHead(r1)) == 31) && (nth(1, alHead(r1)) == d)) {
		ins1 := alHead(r1)
		imm := nth(2, ins1)
		r2 := alTail(r1)
		curAnd := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlGet(d, andM) }()
		nextCmpP := alAnd(
			(!(curAnd == nil)),
			func() any {
				return alAnd(
					(alHead(curAnd) == s),
					func() any {
						return alAnd(
							(alTail(curAnd) == imm),
							func() any {
								return alAnd(
									pairp(r2),
									func() any {
										return func() any {
											op2 := alHead(alHead(r2))
											return (((op2 == 10) && (nth(1, alHead(r2)) == d)) ||
												((op2 == 22) && ((nth(1, alHead(r2)) == d) || (nth(2, alHead(r2)) == d))))
										}()
									},
								)
							},
						)
					},
				)
			},
		)
		if alTruthy(nextCmpP) {
			return xaBeX64PeepRunEx(
				r2,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				nil,
				backM,
				edgeCm,
				acc,
			)
		} else {
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			am1 := alCons(alCons(d, alCons(s, imm)), func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }())
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
			return xaBeX64PeepRunEx(
				r2,
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				alCons(alSym("logic"), d),
				backM,
				edgeCm,
				alCons(ins1, alCons(ins, acc)),
			)
		}
	} else if ((!(copyM == nil)) &&
		alTruthy(func() any {
			c1 := xaBeX64PeepAlGet(d, copyM)
			c2 := xaBeX64PeepAlGet(s, copyM)
			return (((!(c1 == nil)) && (c1 == s)) || ((!(c2 == nil)) && (c2 == d)))
		}())) {
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else if ((!(d == 4)) &&
		(!(d == 5)) &&
		numberp(sc) &&
		alTruthy(xaBeX64I32Fits(sc)) &&
		(!(alTruthy(xaBeX64PeepFeedsFxGuardP(d, r1, 4)))) &&
		(!(alTruthy(xaBeX64PeepPredCopyP(d, s, r1, copyM, backM))))) {
		return xaBeX64PeepRunEx(
			alCons([]any{4, d, sc}, r1),
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else if ((!(d == 4)) &&
		(!(s == 4)) &&
		(!(d == 5)) &&
		(!(s == 5)) &&
		pairp(r1) &&
		((alHead(alHead(r1)) == 11) || (alHead(alHead(r1)) == 12)) &&
		(nth(1, alHead(r1)) == d) &&
		alTruthy(func() any {
			disp := func() any { if (alHead(alHead(r1)) == 11) { return nth(2, alHead(r1)) }; return alWrap((0 - nth(2, alHead(r1)))) }()
			return alAnd(
				xaBeX64I32Fits(disp),
				func() any {
					return xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8)
				},
			)
		}())) {
		disp := func() any { if (alHead(alHead(r1)) == 11) { return nth(2, alHead(r1)) }; return alWrap((0 - nth(2, alHead(r1)))) }()
		if (disp == 0) {
			return xaBeX64PeepRunEx(
				alCons(ins, alTail(r1)),
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else {
			cmPost := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			return xaBeX64PeepRunEx(
				alCons([]any{14, d, s, disp}, alTail(r1)),
				refM,
				safeSlotMin,
				hasJtblP,
				cmPost,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		}
	} else if ((!(d == 4)) &&
		(!(s == 4)) &&
		(!(d == 5)) &&
		(!(s == 5)) &&
		pairp(r1) &&
		(alHead(alHead(r1)) == 23) &&
		(nth(1, alHead(r1)) == d) &&
		alTruthy(func() any {
			rawR2 := nth(2, alHead(r1))
			cmD := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			r2 := xaBeX64PeepCopyRoot(rawR2, cmD, 4)
			return alAnd(
				(!(rawR2 == d)),
				func() any {
					return alAnd(
						(!(r2 == d)),
						func() any {
							return alAnd(
								(!(r2 == 4)),
								func() any {
									return alAnd(
										(!(r2 == 5)),
										func() any {
											return alAnd(
												((!((r2 & 7) == 4)) || (!((s & 7) == 4))),
												func() any {
													return xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8)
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
		}())) {
		cmD := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		r2 := xaBeX64PeepCopyRoot(nth(2, alHead(r1)), cmD, 4)
		swp := ((r2 & 7) == 4)
		lb := func() any { if alTruthy(swp) { return r2 }; return s }()
		li := func() any { if alTruthy(swp) { return s }; return r2 }()
		return xaBeX64PeepRunEx(
			alCons([]any{148, d, lb, li, 0, 0}, alTail(r1)),
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else if ((!(d == 4)) &&
		(!(s == 4)) &&
		(!(d == 5)) &&
		(!(s == 5)) &&
		(!((s & 7) == 4)) &&
		pairp(r1) &&
		(alHead(alHead(r1)) == 34) &&
		(nth(1, alHead(r1)) == d) &&
		(nth(2, alHead(r1)) == 1) &&
		alTruthy(xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8))) {
		return xaBeX64PeepRunEx(
			alCons([]any{148, d, s, s, 0, 0}, alTail(r1)),
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else {
		cm0 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		cm1 := func() any { if ((d == 4) || (d == 5) || (s == 4) || (s == 5)) { return cm0 }; return alCons(alCons(d, s), cm0) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			lf1,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	}
}

// `(2 r base off)` load arm.
func xaBeX64PeepArm2(ins any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	r := alHead(alTail(ins))
	base := nth(2, ins)
	off := nth(3, ins)
	if ((base == 5) && (off < 0) && (off >= safeSlotMin)) {
		cached := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlGet(off, slotM) }()
		if ((!(cached == nil)) && (cached == r)) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else if (!(cached == nil)) {
			return xaBeX64PeepRunEx(
				alCons([]any{1, r, cached}, r1),
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else {
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
			sm0 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, xaBeX64PeepAlDelSlotOff(off, slotM, nil), nil) }()
			sm1 := func() any { if (r == 5) { return sm0 }; return alCons(alCons(off, r), sm0) }()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
			lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				lf1,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	} else {
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, slotM, nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
		lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			lf1,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	}
}

// `(5 cc tgt)` jcc arm.
func xaBeX64PeepArm5(ins any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	cc := alHead(alTail(ins))
	tgt := nth(2, ins)
	jtblFnP := alOr(
		hasJtblP,
		func() any {
			return alOr(
				alAnd(
					vecp(backM),
					func() any {
						return alAnd(
							(alLen(backM) > 2),
							func() any {
								return func() any {
									r0 := alVecRef(backM, 2)
									return ((!(r0 == nil)) && (alLen(r0) > 0))
								}()
							},
						)
					},
				),
				func() any {
					return (vecp(backM) && (alLen(backM) > 4) && (!(alVecRef(backM, 4) == nil)))
				},
			)
		},
	)
	stJcc := func() any { if ((!alTruthy(jtblFnP)) && alTruthy(xaBeX64PeepLocalLblP(tgt))) { return xaBeX64PeepStaticJcc(cc, lastFlags, constM) }; return nil }()
	if alEq(stJcc, alSym("not-taken")) {
		acc1 := xaBeX64PeepTrimDeadCmp(acc, r1, alTail(refM))
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			copyM,
			andM,
			slotM,
			constM,
			func() any { if alEq(acc1, acc) { return lastFlags }; return nil }(),
			backM,
			edgeCm,
			acc1,
		)
	} else if alEq(stJcc, alSym("taken")) {
		if alTruthy(xaBeX64PeepLeadingLblP(r1, tgt)) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else {
			ecm1 := xaBeX64PeepRecordEdgeEx(tgt, copyM, slotM, constM, backM, edgeCm)
			return xaBeX64PeepRunEx(
				xaBeX64PeepSkipDeadToLbl(r1),
				refM,
				safeSlotMin,
				hasJtblP,
				nil,
				nil,
				nil,
				nil,
				nil,
				backM,
				ecm1,
				alCons([]any{7, tgt}, acc),
			)
		}
	} else {
		r1s := func() any { if alTruthy(hasJtblP) { return r1 }; return xaBeX64PeepSkipUnrefLbls(r1, refM) }()
		if alTruthy(xaBeX64PeepLeadingLblP(r1, tgt)) {
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				acc,
			)
		} else if (pairp(r1s) &&
			(alHead(alHead(r1s)) == 7) &&
			alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(r1s)))) &&
			alTruthy(xaBeX64PeepLeadingLblP(alTail(r1s), tgt))) {
			bc := xaBeX64PeepBranchConsts(cc, lastFlags, constM)
			tkKm := alHead(bc)
			flKm := alTail(bc)
			tgt2 := nth(1, alHead(r1s))
			inv := []any{5, xaBeX64InvertCc(cc), tgt2}
			dropInv := xaBeX64PeepLeadingLblP(alTail(r1s), tgt2)
			ecm1 := func() any { if alTruthy(dropInv) { return edgeCm }; return xaBeX64PeepRecordEdgeEx(tgt2, copyM, slotM, flKm, backM, edgeCm) }()
			return xaBeX64PeepRunEx(
				alTail(r1s),
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				func() any { if alTruthy(dropInv) { return constM }; return tkKm }(),
				lastFlags,
				backM,
				ecm1,
				func() any { if alTruthy(dropInv) { return acc }; return alCons(inv, acc) }(),
			)
		} else {
			bc := xaBeX64PeepBranchConsts(cc, lastFlags, constM)
			tkKm := alHead(bc)
			flKm := alTail(bc)
			ecm1 := xaBeX64PeepRecordEdgeEx(tgt, copyM, slotM, tkKm, backM, edgeCm)
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				flKm,
				lastFlags,
				backM,
				ecm1,
				alCons(ins, acc),
			)
		}
	}
}

// `(14 d base disp)` lea-disp arm.
func xaBeX64PeepArm14(ins any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	folded := func() any {
		if pairp(r1) {
			return alOr(
				xaBeX64PeepFoldLeaCopy(ins, r1),
				func() any {
					return xaBeX64PeepFoldLeaLoad(ins, alHead(r1))
				},
			)
		} else {
			return nil
		}
	}()
	if (!(folded == nil)) {
		r := nth(1, folded)
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
		fpEsc := ((alHead(folded) == 148) && ((nth(2, folded) == 5) || (nth(3, folded) == 5)))
		sm1 := func() any {
			if alTruthy(fpEsc) {
				return nil
			} else if (slotM == nil) {
				return nil
			} else {
				return xaBeX64PeepAlDelSlotReg(r, slotM, nil)
			}
		}()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
		lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
		return xaBeX64PeepRunEx(
			alTail(r1),
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			lf1,
			backM,
			edgeCm,
			alCons(folded, acc),
		)
	} else if (pairp(r1) &&
		alTruthy(func() any {
			d := alHead(alTail(ins))
			base := nth(2, ins)
			ins1 := alHead(r1)
			return alAnd(
				(!(d == 4)),
				func() any {
					return alAnd(
						(!(d == 5)),
						func() any {
							return alAnd(
								(!(base == 4)),
								func() any {
									return alAnd(
										(!(base == 5)),
										func() any {
											return alAnd(
												((alHead(ins1) == 11) || (alHead(ins1) == 12)),
												func() any {
													return alAnd(
														(nth(1, ins1) == d),
														func() any {
															return func() any {
																sum := (nth(3, ins) + func() any { if (alHead(ins1) == 11) { return nth(2, ins1) }; return alWrap((0 - nth(2, ins1))) }())
																return alAnd(
																	xaBeX64I32Fits(sum),
																	func() any {
																		return xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8)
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
						},
					)
				},
			)
		}())) {
		d := alHead(alTail(ins))
		base := nth(2, ins)
		ins1 := alHead(r1)
		sum := (nth(3, ins) + func() any { if (alHead(ins1) == 11) { return nth(2, ins1) }; return alWrap((0 - nth(2, ins1))) }())
		if ((sum == 0) && (d == base)) {
			return xaBeX64PeepRunEx(
				alTail(r1),
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				nil,
				backM,
				edgeCm,
				acc,
			)
		} else if (sum == 0) {
			cmPost := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			return xaBeX64PeepRunEx(
				alCons([]any{1, d, base}, alTail(r1)),
				refM,
				safeSlotMin,
				hasJtblP,
				cmPost,
				andM,
				slotM,
				constM,
				nil,
				backM,
				edgeCm,
				acc,
			)
		} else {
			cmPost := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			return xaBeX64PeepRunEx(
				alCons([]any{14, d, base, sum}, alTail(r1)),
				refM,
				safeSlotMin,
				hasJtblP,
				cmPost,
				andM,
				slotM,
				constM,
				nil,
				backM,
				edgeCm,
				acc,
			)
		}
	} else if (pairp(r1) &&
		(alHead(alHead(r1)) == 23) &&
		(nth(1, alHead(r1)) == alHead(alTail(ins))) &&
		alTruthy(func() any {
			d := alHead(alTail(ins))
			base := nth(2, ins)
			rawR2 := nth(2, alHead(r1))
			cmD := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			r2 := xaBeX64PeepCopyRoot(rawR2, cmD, 4)
			return alAnd(
				(!(d == 4)),
				func() any {
					return alAnd(
						(!(d == 5)),
						func() any {
							return alAnd(
								(!(base == 4)),
								func() any {
									return alAnd(
										(!(base == 5)),
										func() any {
											return alAnd(
												(!(rawR2 == d)),
												func() any {
													return alAnd(
														(!(r2 == d)),
														func() any {
															return alAnd(
																(!(r2 == 4)),
																func() any {
																	return alAnd(
																		(!(r2 == 5)),
																		func() any {
																			return alAnd(
																				((!((r2 & 7) == 4)) || (!((base & 7) == 4))),
																				func() any {
																					return xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8)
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
		}())) {
		d := alHead(alTail(ins))
		base := nth(2, ins)
		cmD := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		r2 := xaBeX64PeepCopyRoot(nth(2, alHead(r1)), cmD, 4)
		swp := ((r2 & 7) == 4)
		lb := func() any { if alTruthy(swp) { return r2 }; return base }()
		li := func() any { if alTruthy(swp) { return base }; return r2 }()
		return xaBeX64PeepRunEx(
			alCons([]any{148, d, lb, li, 0, nth(3, ins)}, alTail(r1)),
			refM,
			safeSlotMin,
			hasJtblP,
			cmD,
			andM,
			slotM,
			constM,
			nil,
			backM,
			edgeCm,
			acc,
		)
	} else {
		d := alHead(alTail(ins))
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any {
			if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
				return nil
			} else if (slotM == nil) {
				return nil
			} else {
				return xaBeX64PeepAlDelSlotReg(d, slotM, nil)
			}
		}()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			lf1,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	}
}

// `(11 d k)` / `(12 d k)` add-ri/sub-ri arm.
func xaBeX64PeepArm1112(ins any, op any, r1 any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	d := alHead(alTail(ins))
	dRoot := func() any { if ((copyM == nil) || (d == 4) || (d == 5)) { return d }; return xaBeX64PeepCopyRoot(d, copyM, 4) }()
	disp0 := func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()
	if ((!(d == 4)) &&
		(!(d == 5)) &&
		pairp(r1) &&
		((alHead(alHead(r1)) == 11) || (alHead(alHead(r1)) == 12)) &&
		(nth(1, alHead(r1)) == d) &&
		alTruthy(func() any {
			op1 := alHead(alHead(r1))
			d2 := func() any { if (op1 == 11) { return nth(2, alHead(r1)) }; return alWrap((0 - nth(2, alHead(r1)))) }()
			delta := alWrap((disp0 + d2))
			return alAnd(
				(delta >= -2147483647),
				func() any {
					return alAnd(
						(delta <= 2147483647),
						func() any {
							return xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8)
						},
					)
				},
			)
		}())) {
		op1 := alHead(alHead(r1))
		d2 := func() any { if (op1 == 11) { return nth(2, alHead(r1)) }; return alWrap((0 - nth(2, alHead(r1)))) }()
		delta := alWrap((disp0 + d2))
		if (delta == 0) {
			return xaBeX64PeepRunEx(
				alTail(r1),
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				nil,
				backM,
				edgeCm,
				acc,
			)
		} else {
			folded := func() any { if (delta > 0) { return []any{11, d, delta} }; return []any{12, d, alWrap((0 - delta))} }()
			return xaBeX64PeepRunEx(
				alCons(folded, alTail(r1)),
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				nil,
				backM,
				edgeCm,
				acc,
			)
		}
	} else if ((!(dRoot == d)) &&
		(!(dRoot == 4)) &&
		(!(dRoot == 5)) &&
		(!(disp0 == 0)) &&
		alTruthy(xaBeX64I32Fits(disp0)) &&
		alTruthy(xaBeX64PeepFlagsDeadNextP(r1, alTail(refM), 8))) {
		cmPost := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		return xaBeX64PeepRunEx(
			alCons([]any{14, d, dRoot, disp0}, r1),
			refM,
			safeSlotMin,
			hasJtblP,
			cmPost,
			andM,
			slotM,
			constM,
			lastFlags,
			backM,
			edgeCm,
			acc,
		)
	} else {
		cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
		am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
		sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
		km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
		return xaBeX64PeepRunEx(
			r1,
			refM,
			safeSlotMin,
			hasJtblP,
			cm1,
			am1,
			sm1,
			km1,
			nil,
			backM,
			edgeCm,
			alCons(ins, acc),
		)
	}
}

// Backwards-compatible 9-argument entry point for direct selftests and callers without an initial `const-m`.
func xaBeX64PeepRun(xs any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, lastFlags any, acc any) any {
	return xaBeX64PeepRunEx(
		xs,
		refM,
		safeSlotMin,
		hasJtblP,
		copyM,
		andM,
		slotM,
		nil,
		lastFlags,
		nil,
		nil,
		acc,
	)
}

// Scan all blocks of an AIR function and return `(has-switch-p . has-fp-get-p)` for peephole safety bounds.
func xaBeX64FnHasJtblOrFpP(blks any, i any, n any, hasSw any, hasFp any) any {
	if (i >= n) {
		return alCons(hasSw, hasFp)
	} else {
		blk := xaAirVBlkAt(blks, i)
		tm := xaAirBlkTerm(blk)
		sw1 := alOr(hasSw, func() any { return ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "switch")) })
		fp1 := alOr(
			hasFp,
			func() any {
				return xaBeX64BlkHasFpGetP(xaAirBlkInsts(blk), 0, xaAirVNinsts(xaAirBlkInsts(blk)))
			},
		)
		return xaBeX64FnHasJtblOrFpP(blks, alWrap((i + 1)), n, sw1, fp1)
	}
}

// Return true if any instruction in a block is `l.fp.get`, which may alias stack slots via raw frame pointers.
func xaBeX64BlkHasFpGetP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		op := xaAirInstOp(xaAirVInstAt(insts, i))
		return (alEq(op, alSym("l.fp.get")) || alEqual(op, "l.fp.get"))
	}()) {
		return true
	} else {
		return xaBeX64BlkHasFpGetP(insts, alWrap((i + 1)), n)
	}
}

// Collect `(47 lbl)` data-table relocation labels appended between `d-old` and `d-new` into `ref-m`.
func xaBeX64PeepCollectDataLbls(dNew any, dOld any, refM any) any {
	if ((dNew == nil) || alEq(dNew, dOld)) {
		return refM
	} else {
		it := alHead(dNew)
		if (pairp(it) && (alHead(it) == 47)) {
			l := nth(1, it)
			return xaBeX64PeepCollectDataLbls(
				alTail(dNew),
				dOld,
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
			)
		} else {
			return xaBeX64PeepCollectDataLbls(alTail(dNew), dOld, refM)
		}
	}
}

// Scan a block's instructions for direct user calls and record `flbl -> declared-arity` (0..5) in `m`.
func xaBeX64CollectBlkArities(insts any, i any, n any, fnLblMap any, m any) any {
	if (i >= n) {
		return m
	} else {
		ins := xaAirVInstAt(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any {
			if stringp(op0) {
				return op0
			} else if symbolp(op0) {
				return alStr(op0)
			} else {
				return alStr(op0)
			}
		}()
		if ((alLen(op) > 0) && (alAt(op, 0) == 99) && (alEqual(op, "call") || alEqual(op, "call.u"))) {
			cname := xaAirVCalleeName(xaAirInstArgs(ins))
			h := func() any { if ((cname == nil) || (fnLblMap == nil)) { return nil }; return alGet(fnLblMap, cname) }()
			if ((!(h == nil)) && numberp(nth(2, h)) && (nth(2, h) >= 0) && (nth(2, h) <= 5)) {
				return xaBeX64CollectBlkArities(insts, alWrap((i + 1)), n, fnLblMap, alPut(m, nth(0, h), nth(2, h)))
			} else {
				return xaBeX64CollectBlkArities(insts, alWrap((i + 1)), n, fnLblMap, m)
			}
		} else {
			return xaBeX64CollectBlkArities(insts, alWrap((i + 1)), n, fnLblMap, m)
		}
	}
}

// Collect declared fixed arities (0..5) of direct user callees/tailcallees referenced by one function.
func xaBeX64CollectFnArities(blks any, i any, n any, fnLblMap any, m any) any {
	if ((i >= n) || (fnLblMap == nil)) {
		return m
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		m1 := xaBeX64CollectBlkArities(insts, 0, xaAirVNinsts(insts), fnLblMap, m)
		tm := xaAirBlkTerm(blk)
		if (tm == nil) {
			return xaBeX64CollectFnArities(blks, alWrap((i + 1)), n, fnLblMap, m1)
		} else {
			top0 := xaAirTermOp(tm)
			top := func() any {
				if stringp(top0) {
					return top0
				} else if symbolp(top0) {
					return alStr(top0)
				} else {
					return alStr(top0)
				}
			}()
			if ((alLen(top) > 0) &&
				(alAt(top, 0) == 116) &&
				(alEqual(top, "tailcall") || alEqual(top, "tailcall.u"))) {
				cname := xaAirVCalleeName(xaAirTermArgs(tm))
				h := func() any { if (cname == nil) { return nil }; return alGet(fnLblMap, cname) }()
				if ((!(h == nil)) && numberp(nth(2, h)) && (nth(2, h) >= 0) && (nth(2, h) <= 5)) {
					return xaBeX64CollectFnArities(blks, alWrap((i + 1)), n, fnLblMap, alPut(m1, nth(0, h), nth(2, h)))
				} else {
					return xaBeX64CollectFnArities(blks, alWrap((i + 1)), n, fnLblMap, m1)
				}
			} else {
				return xaBeX64CollectFnArities(blks, alWrap((i + 1)), n, fnLblMap, m1)
			}
		}
	}
}

// Frame facts `fr` for xa-air-ra-resolve-parcopy-fp: nil when the function has SIMD values (their 16-byte XMM moves
// go through the frame scratch), else `(list "xmm15")` when the RA target reserves the free FP scratch `xmm15` (SysV
// and Android x86-64), or `(list nil)` (Win64, where `xmm15` is callee-saved and only `r11` may break FP cycles).
func xaBeX64ParcopyFpo(fr any) any {
	if alTruthy(xaBeX64FrHasSimd(fr)) {
		return nil
	} else if alTruthy(xaBeX64XmmFreeP(fr, 15)) {
		return []any{"xmm15"}
	} else {
		return []any{nil}
	}
}

// Resolves the x86-64 parallel copy `pairs` of a call, entry, result or syscall setup with the frame facts of `fr`, so
// its cycles break through registers instead of frame scratch slots (xa-air-ra-resolve-parcopy-fp).
func xaBeX64ResolveParcopyFr(pairs any, fr any) any {
	return xaAirRaResolveParcopyFp(pairs, "r11", xaBeX64ParcopyFpo(fr))
}

// Count all references (branches, jumps, calls, RIP-relative loads/stores, jump-table `.quad`) to each label.
// local
func xaBeX64ExtLblRefs(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 5) || (op == 6) || (op == 15) || (op == 16) || (op == 180)) {
			l := nth(2, ins)
			return xaBeX64ExtLblRefs(
				alTail(xs),
				alPut(m, l, alWrap((func() any { if alHas(m, l) { return alGet(m, l) }; return 0 }() + 1))),
			)
		} else if ((op == 7) || (op == 8) || (op == 9) || (op == 17) || (op == 47)) {
			l := nth(1, ins)
			return xaBeX64ExtLblRefs(
				alTail(xs),
				alPut(m, l, alWrap((func() any { if alHas(m, l) { return alGet(m, l) }; return 0 }() + 1))),
			)
		} else {
			return xaBeX64ExtLblRefs(alTail(xs), m)
		}
	}
}

// True when `xs` contains an indirect register jump (`op 60` `jmp-r`), so CFG/label passes fail closed.
// local
func xaBeX64ExtHasIndirectP(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(alHead(xs)) == 60) {
		return true
	} else {
		return xaBeX64ExtHasIndirectP(alTail(xs))
	}
}

// Convert unsigned 16-bit constant `k` (`0..65535`) to its sign-extended 64-bit value.
// local
func xaBeX64ExtSext16(k any) any {
	if (k >= 32768) {
		return (k - 65536)
	} else {
		return k
	}
}

// True when `ins` is a straight-line op that neither reads nor writes GPR `r` (safe inside a u16-skip prefix).
// local
func xaBeX64ExtIndepInsP(ins any, r any) any {
	op := alHead(ins)
	if ((op == 51) || (op == 191)) {
		return true
	} else if ((op == 1) ||
		(op == 2) ||
		(op == 14) ||
		(op == 22) ||
		(op == 26) ||
		(op == 28) ||
		(op == 38) ||
		(op == 135) ||
		(op == 143)) {
		return ((!(alHead(alTail(ins)) == r)) && (!(nth(2, ins) == r)))
	} else if ((op == 4) || (op == 10) || (op == 31) || (op == 141)) {
		return (!(alHead(alTail(ins)) == r))
	} else if (op == 140) {
		return (!(nth(2, ins) == r))
	} else {
		return nil
	}
}

// Skip an `r`-independent prefix before `(10 r K)` allowing forward join labels `(0 L)` whose every reference in
// `lrc-m` originates inside the skipped prefix (zero external predecessors). Returns `(cons rev-prefix tail)` or nil.
// local
func xaBeX64ExtSkipU16(r any, xs any, ltM any, lrcM any, inM any, pendM any, fuel int64, acc any) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 10) && (alHead(alTail(ins)) == r)) {
			if (alLen(pendM) == 0) {
				return alCons(acc, xs)
			} else {
				return nil
			}
		} else if (op == 0) {
			l := nth(1, ins)
			if (alHas(inM, l) &&
				(alGet(inM, l) == func() any { if alHas(lrcM, l) { return alGet(lrcM, l) }; return 0 }())) {
				return xaBeX64ExtSkipU16(
					r,
					alTail(xs),
					ltM,
					lrcM,
					inM,
					func() any { if alHas(pendM, l) { return alDel(pendM, l) }; return pendM }(),
					alWrap((fuel - 1)),
					alCons(ins, acc),
				)
			} else {
				return nil
			}
		} else if ((op == 5) || (op == 6)) {
			l := nth(2, ins)
			in1 := alPut(inM, l, alWrap((func() any { if alHas(inM, l) { return alGet(inM, l) }; return 0 }() + 1)))
			deadP := xaBeX64PpDeadAtTgtP(r, l, ltM, true)
			p1 := func() any { if alTruthy(deadP) { return pendM }; return alPut(pendM, l, true) }()
			return xaBeX64ExtSkipU16(r, alTail(xs), ltM, lrcM, in1, p1, alWrap((fuel - 1)), alCons(ins, acc))
		} else if alTruthy(xaBeX64ExtIndepInsP(ins, r)) {
			return xaBeX64ExtSkipU16(r, alTail(xs), ltM, lrcM, inM, pendM, alWrap((fuel - 1)), alCons(ins, acc))
		} else {
			return nil
		}
	}
}

// Fold `(143 r b d) (31 r 65535)` across an internal-only join prefix into signed 16-bit equality `cmp`s.
// local
func xaBeX64ExtTryU16Join(ins any, r1 any, ltM any, lrcM any) any {
	r := alHead(alTail(ins))
	if ((r == 4) ||
		(r == 5) ||
		(r1 == nil) ||
		(!(alHead(alHead(r1)) == 31)) ||
		(!(alHead(alTail(alHead(r1))) == r)) ||
		(!(alEqual(nth(2, alHead(r1)), 65535))) ||
		(alTail(r1) == nil) ||
		(!(alTruthy(xaBeX64PpFlagsDeadP(alTail(r1), 16))))) {
		return nil
	} else {
		sk := xaBeX64ExtSkipU16(r, alTail(r1), ltM, lrcM, map[any]any{}, map[any]any{}, 28, nil)
		if (sk == nil) {
			return nil
		} else {
			preRev := alHead(sk)
			c2 := alTail(sk)
			ci := alHead(c2)
			if (!((alHead(ci) == 10) &&
				(alHead(alTail(ci)) == r) &&
				numberp(nth(2, ci)) &&
				(nth(2, ci) >= 0) &&
				(nth(2, ci) <= 65535) &&
				pairp(alTail(c2)) &&
				((alHead(alHead(alTail(c2))) == 5) || (alHead(alHead(alTail(c2))) == 6)) &&
				(alEqual(alHead(alTail(alHead(alTail(c2)))), "e") ||
					alEqual(alHead(alTail(alHead(alTail(c2)))), "ne")) &&
				alTruthy(xaBeX64PpDeadAtTgtP(r, nth(2, alHead(alTail(c2))), ltM, true)) &&
				alTruthy(xaBeX64PpFlagsDeadP(alGet(ltM, nth(2, alHead(alTail(c2)))), 16)))) {
				return nil
			} else {
				sk1 := xaBeX64ExtSext16(nth(2, ci))
				j1 := alHead(alTail(c2))
				r3 := alTail(alTail(c2))
				mid := xaAppendFast(preRev, []any{ins})
				if (alTruthy(xaBeX64PpOverwritesSoonP(r, r3, ltM, 12)) && alTruthy(xaBeX64PpFlagsDeadP(r3, 16))) {
					return alCons(alCons(j1, alCons([]any{10, r, sk1}, mid)), r3)
				} else if (pairp(r3) &&
					(alHead(alHead(r3)) == 10) &&
					(alHead(alTail(alHead(r3))) == r) &&
					numberp(nth(2, alHead(r3))) &&
					(nth(2, alHead(r3)) >= 0) &&
					(nth(2, alHead(r3)) <= 65535) &&
					pairp(alTail(r3)) &&
					((alHead(alHead(alTail(r3))) == 5) || (alHead(alHead(alTail(r3))) == 6)) &&
					(alEqual(alHead(alTail(alHead(alTail(r3)))), "e") ||
						alEqual(alHead(alTail(alHead(alTail(r3)))), "ne")) &&
					alTruthy(xaBeX64PpDeadAtTgtP(r, nth(2, alHead(alTail(r3))), ltM, true)) &&
					alTruthy(xaBeX64PpFlagsDeadP(alGet(ltM, nth(2, alHead(alTail(r3)))), 16)) &&
					alTruthy(xaBeX64PpFlagsDeadP(alTail(alTail(r3)), 16)) &&
					alTruthy(xaBeX64PpOverwritesSoonP(r, alTail(alTail(r3)), ltM, 16))) {
					return alCons(alCons(alHead(alTail(r3)), alCons([]any{10, r, xaBeX64ExtSext16(nth(2, alHead(r3)))}, alCons(j1, alCons([]any{10, r, sk1}, mid)))), alTail(alTail(r3)))
				} else {
					return nil
				}
			}
		}
	}
}

// Scan from `(143 r1 b1 d1) (31 r1 65535)` to a matching `(143 r2 b2 d2) (31 r2 65535) (22 r1/r2) (jcc e/ne)`
// rewriting any intermediate `(10 r1 K) (140 e/ne t)` to signed `sext16(K)` and dropping both `and 0xffff` masks.
// local
func xaBeX64ExtScanU16Pair(r1 any, xs any, ltM any, fuel int64, acc any) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		rest := alTail(xs)
		if ((op == 143) &&
			(!(alHead(alTail(ins)) == r1)) &&
			(!(alHead(alTail(ins)) == 4)) &&
			(!(alHead(alTail(ins)) == 5)) &&
			(!(nth(2, ins) == r1)) &&
			pairp(rest) &&
			(alHead(alHead(rest)) == 31) &&
			(alHead(alTail(alHead(rest))) == alHead(alTail(ins))) &&
			alEqual(nth(2, alHead(rest)), 65535) &&
			pairp(alTail(rest)) &&
			(alHead(alHead(alTail(rest))) == 22) &&
			pairp(alTail(alTail(rest))) &&
			((alHead(alHead(alTail(alTail(rest)))) == 5) || (alHead(alHead(alTail(alTail(rest)))) == 6)) &&
			(alEqual(alHead(alTail(alHead(alTail(alTail(rest))))), "e") ||
				alEqual(alHead(alTail(alHead(alTail(alTail(rest))))), "ne"))) {
			r2 := alHead(alTail(ins))
			cmpi := alHead(alTail(rest))
			jcc := alHead(alTail(alTail(rest)))
			tail := alTail(alTail(alTail(rest)))
			ca := alHead(alTail(cmpi))
			cb := nth(2, cmpi)
			if ((((ca == r1) && (cb == r2)) || ((ca == r2) && (cb == r1))) &&
				alTruthy(xaBeX64PpFlagsDeadP(tail, 16)) &&
				alTruthy(xaBeX64PpFlagsDeadP(alGet(ltM, nth(2, jcc)), 16)) &&
				alTruthy(xaBeX64PpDeadAtTgtP(r1, nth(2, jcc), ltM, true)) &&
				alTruthy(xaBeX64PpDeadAtTgtP(r2, nth(2, jcc), ltM, true)) &&
				alTruthy(xaBeX64PpOverwritesSoonP(r1, tail, ltM, 16)) &&
				alTruthy(xaBeX64PpOverwritesSoonP(r2, tail, ltM, 16))) {
				return alCons(alCons(jcc, alCons(cmpi, alCons(ins, acc))), tail)
			} else {
				return nil
			}
		} else if ((op == 10) &&
			(alHead(alTail(ins)) == r1) &&
			numberp(nth(2, ins)) &&
			(nth(2, ins) >= 0) &&
			(nth(2, ins) <= 65535) &&
			pairp(rest) &&
			(alHead(alHead(rest)) == 140) &&
			(alEqual(alHead(alTail(alHead(rest))), "e") || alEqual(alHead(alTail(alHead(rest))), "ne")) &&
			(!(nth(2, alHead(rest)) == r1)) &&
			alTruthy(xaBeX64PpFlagsDeadP(alTail(rest), 16))) {
			return xaBeX64ExtScanU16Pair(
				r1,
				alTail(rest),
				ltM,
				alWrap((fuel - 2)),
				alCons(alHead(rest), alCons([]any{10, r1, xaBeX64ExtSext16(nth(2, ins))}, acc)),
			)
		} else if (((op == 5) || (op == 6)) && alTruthy(xaBeX64PpDeadAtTgtP(r1, nth(2, ins), ltM, true))) {
			return xaBeX64ExtScanU16Pair(r1, rest, ltM, alWrap((fuel - 1)), alCons(ins, acc))
		} else if alTruthy(xaBeX64ExtIndepInsP(ins, r1)) {
			return xaBeX64ExtScanU16Pair(r1, rest, ltM, alWrap((fuel - 1)), alCons(ins, acc))
		} else {
			return nil
		}
	}
}

// Try folding paired `movswq + and 65535` equality comparisons (`r1 == r2`) without either 65535 mask.
// local
func xaBeX64ExtTryU16Pair(ins any, r1 any, ltM any) any {
	r := alHead(alTail(ins))
	if ((r == 4) ||
		(r == 5) ||
		(r1 == nil) ||
		(!(alHead(alHead(r1)) == 31)) ||
		(!(alHead(alTail(alHead(r1))) == r)) ||
		(!(alEqual(nth(2, alHead(r1)), 65535))) ||
		(alTail(r1) == nil) ||
		(!(alTruthy(xaBeX64PpFlagsDeadP(alTail(r1), 16))))) {
		return nil
	} else {
		return xaBeX64ExtScanU16Pair(r, alTail(r1), ltM, 24, []any{ins})
	}
}

// Fold `(148 tmp b i 0 d0)` (`lea [b+i+d0]`) into indexed 64-bit/8-bit load/store `(187/188/40/41)` when `tmp` dies.
// local
func xaBeX64ExtTryLeaMem(ins any, r1 any, ltM any) any {
	if ((r1 == nil) || (!(nth(4, ins) == 0))) {
		return nil
	} else {
		tmp := nth(1, ins)
		b := nth(2, ins)
		ix := nth(3, ins)
		d0 := nth(5, ins)
		i1 := alHead(r1)
		op1 := alHead(i1)
		r2 := alTail(r1)
		if ((tmp == 4) || (tmp == 5) || (ix == 4)) {
			return nil
		} else if ((op1 == 38) &&
			(nth(2, i1) == tmp) &&
			(!(tmp == b)) &&
			(!(tmp == ix)) &&
			(!(alHead(alTail(i1)) == tmp)) &&
			(!(alHead(alTail(i1)) == b)) &&
			(!(alHead(alTail(i1)) == ix)) &&
			pairp(r2) &&
			(alHead(alHead(r2)) == 34) &&
			(alHead(alTail(alHead(r2))) == alHead(alTail(i1))) &&
			pairp(alTail(r2)) &&
			(alHead(alHead(alTail(r2))) == 38) &&
			(alHead(alTail(alHead(alTail(r2)))) == tmp) &&
			(nth(2, alHead(alTail(r2))) == tmp) &&
			alTruthy(xaBeX64I32Fits((d0 + nth(3, i1)))) &&
			alTruthy(xaBeX64I32Fits((d0 + nth(3, alHead(alTail(r2)))))) &&
			(!((b == 5) && (((d0 + nth(3, i1)) < 0) || ((d0 + nth(3, alHead(alTail(r2)))) < 0))))) {
			return alCons([]any{
				[]any{40, tmp, b, ix, (d0 + nth(3, alHead(alTail(r2))))},
				alHead(r2),
				[]any{40, alHead(alTail(i1)), b, ix, (d0 + nth(3, i1))},
			}, alTail(alTail(r2)))
		} else if (((op1 == 2) || (op1 == 38)) &&
			(nth(2, i1) == tmp) &&
			alTruthy(xaBeX64I32Fits((d0 + nth(3, i1)))) &&
			(!((b == 5) && ((d0 + nth(3, i1)) < 0))) &&
			((alHead(alTail(i1)) == tmp) || alTruthy(xaBeX64PpOverwritesSoonP(tmp, r2, ltM, 12)))) {
			return alCons([]any{
				[]any{
					func() any { if (op1 == 2) { return 187 }; return 40 }(),
					alHead(alTail(i1)),
					b,
					ix,
					(d0 + nth(3, i1)),
				},
			}, r2)
		} else if (((op1 == 3) || (op1 == 39)) &&
			(nth(1, i1) == tmp) &&
			(!(nth(3, i1) == tmp)) &&
			alTruthy(xaBeX64I32Fits((d0 + nth(2, i1)))) &&
			(!((b == 5) && ((d0 + nth(2, i1)) < 0))) &&
			alTruthy(xaBeX64PpOverwritesSoonP(tmp, r2, ltM, 12))) {
			return alCons([]any{
				[]any{
					func() any { if (op1 == 3) { return 188 }; return 41 }(),
					b,
					ix,
					nth(3, i1),
					(d0 + nth(2, i1)),
				},
			}, r2)
		} else {
			return nil
		}
	}
}

// Linear pass for extended u16-mask elision and `lea` + indexed load/store folding.
// local
func xaBeX64ExtU16LeaLoop(xs any, ltM any, lrcM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if ((op == 143) && (!(xaBeX64ExtTryU16Join(ins, r1, ltM, lrcM) == nil))) {
			m := xaBeX64ExtTryU16Join(ins, r1, ltM, lrcM)
			return xaBeX64ExtU16LeaLoop(alTail(m), ltM, lrcM, append(alHead(m), acc))
		} else if ((op == 148) && (!(xaBeX64ExtTryLeaMem(ins, r1, ltM) == nil))) {
			m := xaBeX64ExtTryLeaMem(ins, r1, ltM)
			return xaBeX64ExtU16LeaLoop(alTail(m), ltM, lrcM, append(alHead(m), acc))
		} else {
			return xaBeX64ExtU16LeaLoop(r1, ltM, lrcM, alCons(ins, acc))
		}
	}
}

// Second linear pass for paired `movswq + and 65535` equality comparisons (after internal-join u16 folding).
// local
func xaBeX64ExtU16PairLoop(xs any, ltM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if ((op == 143) && (!(xaBeX64ExtTryU16Pair(ins, r1, ltM) == nil))) {
			m := xaBeX64ExtTryU16Pair(ins, r1, ltM)
			return xaBeX64ExtU16PairLoop(alTail(m), ltM, append(alHead(m), acc))
		} else {
			return xaBeX64ExtU16PairLoop(r1, ltM, alCons(ins, acc))
		}
	}
}

// Bitmask of GPRs overwritten by `ins` (65535 for calls/unknown ops so range facts stay conservative).
// local
func xaBeX64ExtDefMask(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 3, 5, 6, 7, 8, 10, 13, 18, 20, 21, 22, 28, 39, 41, 43, 45, 50, 51, 71, 75, 136, 142, 144, 186, 188, 190, 191, 210, 211:
		return 0
	case 17:
		return 2048
	case 1, 2, 4, 11, 12, 14, 15, 16, 19, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 40, 42, 44, 56, 57, 58, 61, 62, 67, 69, 70, 77, 78, 80, 84, 93, 120, 132, 135, 137, 138, 207, 139, 141, 143, 148, 163, 183, 187, 189:
		return alWrap(alShl(1, nth(1, ins)))
	case 76, 140, 145:
		return alWrap(alShl(1, nth(2, ins)))
	case 52:
		return 4
	case 63, 64, 65, 66, 238:
		return 5
	default:
		return 65535
	}
}

// Clear bit `r` from a 16-bit GPR mask.
// local
func xaBeX64ExtClr(m any, r any) any {
	return (m & (65535 ^ alWrap(alShl(1, r))))
}

// Update straight-line `(u8 . (u16 . lo))` value-range bitmasks across `ins` (reset at labels/calls).
// local
func xaBeX64ExtStepU16m(ins any, u8 any, u16 any, lo any) any {
	op := alHead(ins)
	if ((op == 0) || (op == 9) || (op == 59) || (op == 60)) {
		return []any{0, 0, 0}
	} else if ((op == 38) || (op == 40)) {
		b := alWrap(alShl(1, alHead(alTail(ins))))
		return []any{(u8 | b), (u16 | b), (lo | b)}
	} else if ((op == 31) && numberp(nth(2, ins)) && (nth(2, ins) >= 0) && (nth(2, ins) <= 65535)) {
		d := alHead(alTail(ins))
		b := alWrap(alShl(1, d))
		k := nth(2, ins)
		return []any{
			func() any { if (k <= 255) { return (u8 | b) }; return xaBeX64ExtClr(u8, d) }(),
			(u16 | b),
			func() any { if (k <= 60000) { return (lo | b) }; return xaBeX64ExtClr(lo, d) }(),
		}
	} else if ((op == 34) &&
		alEqual(nth(2, ins), 8) &&
		(!((u8 & alWrap(alShl(1, alHead(alTail(ins))))) == 0))) {
		d := alHead(alTail(ins))
		b := alWrap(alShl(1, d))
		return []any{xaBeX64ExtClr(u8, d), (u16 | b), xaBeX64ExtClr(lo, d)}
	} else if ((op == 25) &&
		(!((u16 & alWrap(alShl(1, alHead(alTail(ins))))) == 0)) &&
		(!((u16 & alWrap(alShl(1, nth(2, ins)))) == 0))) {
		d := alHead(alTail(ins))
		return []any{xaBeX64ExtClr(u8, d), (u16 | alWrap(alShl(1, d))), xaBeX64ExtClr(lo, d)}
	} else if ((op == 33) &&
		alEqual(nth(2, ins), 65535) &&
		(!((u16 & alWrap(alShl(1, alHead(alTail(ins))))) == 0))) {
		d := alHead(alTail(ins))
		return []any{xaBeX64ExtClr(u8, d), (u16 | alWrap(alShl(1, d))), xaBeX64ExtClr(lo, d)}
	} else if ((op == 32) &&
		numberp(nth(2, ins)) &&
		(nth(2, ins) >= 0) &&
		(nth(2, ins) <= 65535) &&
		(!((u16 & alWrap(alShl(1, alHead(alTail(ins))))) == 0))) {
		d := alHead(alTail(ins))
		return []any{xaBeX64ExtClr(u8, d), (u16 | alWrap(alShl(1, d))), xaBeX64ExtClr(lo, d)}
	} else if (op == 1) {
		d := alHead(alTail(ins))
		s := nth(2, ins)
		bd := alWrap(alShl(1, d))
		bs := alWrap(alShl(1, s))
		return []any{
			func() any { if ((u8 & bs) == 0) { return xaBeX64ExtClr(u8, d) }; return (u8 | bd) }(),
			func() any { if ((u16 & bs) == 0) { return xaBeX64ExtClr(u16, d) }; return (u16 | bd) }(),
			func() any { if ((lo & bs) == 0) { return xaBeX64ExtClr(lo, d) }; return (lo | bd) }(),
		}
	} else if ((op == 14) &&
		numberp(nth(3, ins)) &&
		(nth(3, ins) >= 0) &&
		(nth(3, ins) <= 4096) &&
		(!((lo & alWrap(alShl(1, nth(2, ins)))) == 0))) {
		d := alHead(alTail(ins))
		b := alWrap(alShl(1, d))
		return []any{xaBeX64ExtClr(u8, d), (u16 | b), xaBeX64ExtClr(lo, d)}
	} else {
		km := (65535 ^ xaBeX64ExtDefMask(ins))
		return []any{(u8 & km), (u16 & km), (lo & km)}
	}
}

// Fold 16-bit byte-swap `(shr v 8) | ((shl v 8) & 0xff00)` into `(1 a v) (138 a) (35 a 16)` when `v` is proven u16.
// local
func xaBeX64ExtBs16Loop(xs any, ltM any, lrc any, u8 any, u16 any, lo any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if ((op == 28) &&
			(alHead(alTail(ins)) == nth(2, ins)) &&
			pairp(r1) &&
			((alHead(alHead(r1)) == 5) || (alHead(alHead(r1)) == 6)) &&
			alEqual(alHead(alTail(alHead(r1))), "s") &&
			pairp(alTail(r1)) &&
			(alHead(alHead(alTail(r1))) == 10) &&
			(alHead(alTail(alHead(alTail(r1)))) == alHead(alTail(ins))) &&
			numberp(nth(2, alHead(alTail(r1)))) &&
			(nth(2, alHead(alTail(r1))) >= 0) &&
			(nth(2, alHead(alTail(r1))) <= 60000) &&
			pairp(alTail(alTail(r1))) &&
			((alHead(alHead(alTail(alTail(r1)))) == 5) || (alHead(alHead(alTail(alTail(r1)))) == 6)) &&
			alEqual(alHead(alTail(alHead(alTail(alTail(r1))))), "g")) {
			b := alWrap(alShl(1, alHead(alTail(ins))))
			return xaBeX64ExtBs16Loop(
				alTail(alTail(alTail(r1))),
				ltM,
				lrc,
				u8,
				(u16 | b),
				(lo | b),
				alCons(alHead(alTail(alTail(r1))), alCons(alHead(alTail(r1)), alCons(alHead(r1), alCons(ins, acc)))),
			)
		} else if ((op == 10) &&
			numberp(nth(2, ins)) &&
			(nth(2, ins) >= 65535) &&
			(!((u16 & alWrap(alShl(1, alHead(alTail(ins))))) == 0)) &&
			pairp(r1) &&
			((alHead(alHead(r1)) == 5) || (alHead(alHead(r1)) == 6)) &&
			alEqual(alHead(alTail(alHead(r1))), "a") &&
			alTruthy(xaBeX64PpFlagsDeadP(alTail(r1), 16))) {
			return xaBeX64ExtBs16Loop(alTail(r1), ltM, lrc, u8, u16, lo, acc)
		} else if ((op == 56) &&
			(!(alHead(alTail(ins)) == nth(2, ins))) &&
			(!(xaBeX64ExtMatchCsumFold(ins, r1, lrc) == nil))) {
			mf := xaBeX64ExtMatchCsumFold(ins, r1, lrc)
			res := nth(0, mf)
			oth := nth(1, mf)
			hasCl := nth(4, mf)
			return xaBeX64ExtBs16Loop(
				nth(2, mf),
				ltM,
				lrc,
				func() any { if alTruthy(hasCl) { return 0 }; return xaBeX64ExtClr(xaBeX64ExtClr(u8, res), oth) }(),
				func() any { if alTruthy(hasCl) { return alWrap(alShl(1, res)) }; return (xaBeX64ExtClr(u16, oth) | alWrap(alShl(1, res))) }(),
				func() any { if alTruthy(hasCl) { return 0 }; return xaBeX64ExtClr(xaBeX64ExtClr(lo, res), oth) }(),
				append(nth(3, mf), acc),
			)
		} else if ((op == 1) &&
			(!(alHead(alTail(ins)) == nth(2, ins))) &&
			(!(alHead(alTail(ins)) == 4)) &&
			(!(alHead(alTail(ins)) == 5)) &&
			(!((u16 & alWrap(alShl(1, nth(2, ins)))) == 0)) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{35, alHead(alTail(ins)), 8}) &&
			pairp(alTail(r1)) &&
			alEqual(alHead(alTail(r1)), []any{34, nth(2, ins), 8}) &&
			pairp(alTail(alTail(r1))) &&
			alEqual(alHead(alTail(alTail(r1))), []any{31, nth(2, ins), 65280}) &&
			pairp(alTail(alTail(alTail(r1)))) &&
			alEqual(alHead(alTail(alTail(alTail(r1)))), []any{25, alHead(alTail(ins)), nth(2, ins)}) &&
			alTruthy(xaBeX64PpOverwritesSoonP(nth(2, ins), alTail(alTail(alTail(alTail(r1)))), ltM, 20)) &&
			alTruthy(xaBeX64PpFlagsDeadP(alTail(alTail(alTail(alTail(r1)))), 16))) {
			a := alHead(alTail(ins))
			v := nth(2, ins)
			return xaBeX64ExtBs16Loop(
				alTail(alTail(alTail(alTail(r1)))),
				ltM,
				lrc,
				xaBeX64ExtClr(u8, a),
				(u16 | alWrap(alShl(1, a))),
				xaBeX64ExtClr(lo, a),
				alCons([]any{35, a, 16}, alCons([]any{138, a}, alCons([]any{1, a, v}, acc))),
			)
		} else if ((op == 1) &&
			(!(alHead(alTail(ins)) == nth(2, ins))) &&
			(!(alHead(alTail(ins)) == 4)) &&
			(!(alHead(alTail(ins)) == 5)) &&
			(!((u16 & alWrap(alShl(1, nth(2, ins)))) == 0)) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{35, alHead(alTail(ins)), 8}) &&
			pairp(alTail(r1)) &&
			(alHead(alHead(alTail(r1))) == 1) &&
			(nth(2, alHead(alTail(r1))) == nth(2, ins)) &&
			alTruthy(func() any {
				a := alHead(alTail(ins))
				v := nth(2, ins)
				b := alHead(alTail(alHead(alTail(r1))))
				r3 := alTail(alTail(r1))
				return alAnd(
					(!(b == a)),
					func() any {
						return alAnd(
							(!(b == v)),
							func() any {
								return alAnd(
									(!(b == 4)),
									func() any {
										return alAnd(
											(!(b == 5)),
											func() any {
												return alAnd(
													pairp(r3),
													func() any {
														return alAnd(
															alEqual(alHead(r3), []any{34, b, 8}),
															func() any {
																return alAnd(
																	pairp(alTail(r3)),
																	func() any {
																		return alAnd(
																			alEqual(alHead(alTail(r3)), []any{31, b, 65280}),
																			func() any {
																				return alAnd(
																					pairp(alTail(alTail(r3))),
																					func() any {
																						return alAnd(
																							alEqual(alHead(alTail(alTail(r3))), []any{25, a, b}),
																							func() any {
																								return alAnd(
																									xaBeX64PpOverwritesSoonP(b, alTail(alTail(alTail(r3))), ltM, 20),
																									func() any {
																										return xaBeX64PpFlagsDeadP(alTail(alTail(alTail(r3))), 16)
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
							},
						)
					},
				)
			}())) {
			a := alHead(alTail(ins))
			v := nth(2, ins)
			tail := alTail(alTail(alTail(alTail(alTail(r1)))))
			return xaBeX64ExtBs16Loop(
				tail,
				ltM,
				lrc,
				xaBeX64ExtClr(u8, a),
				(u16 | alWrap(alShl(1, a))),
				xaBeX64ExtClr(lo, a),
				alCons([]any{35, a, 16}, alCons([]any{138, a}, alCons([]any{1, a, v}, acc))),
			)
		} else {
			st := xaBeX64ExtStepU16m(ins, u8, u16, lo)
			return xaBeX64ExtBs16Loop(r1, ltM, lrc, nth(0, st), nth(1, st), nth(2, st), alCons(ins, acc))
		}
	}
}

// Match 4-instruction 16-bit fold step `(1 dst src) (31 dst 65535) (35 src 16) (23 dst src)`; returns `(rev-4 . tail)`.
// local
func xaBeX64ExtMatchF16(xs any, dst any, src any) any {
	if (pairp(xs) &&
		alEqual(alHead(xs), []any{1, dst, src}) &&
		pairp(alTail(xs)) &&
		alEqual(alHead(alTail(xs)), []any{31, dst, 65535}) &&
		pairp(alTail(alTail(xs))) &&
		alEqual(alHead(alTail(alTail(xs))), []any{35, src, 16}) &&
		pairp(alTail(alTail(alTail(xs)))) &&
		alEqual(alHead(alTail(alTail(alTail(xs)))), []any{23, dst, src})) {
		return alCons([]any{
			alHead(alTail(alTail(alTail(xs)))),
			alHead(alTail(alTail(xs))),
			alHead(alTail(xs)),
			alHead(xs),
		}, alTail(alTail(alTail(alTail(xs)))))
	} else {
		return nil
	}
}

// Match full 64->16-bit 1's-complement fold `(56 d s) (35 s 32) (23 d s)` + 3x `f16` steps (+ optional `xor 0xffff`
// and single-reference `jne L; mov s, 65535; (0 L)` clamp). Returns `(list res other tail rev has-cl)` or nil.
// local
func xaBeX64ExtMatchCsumFold(ins any, r1 any, lrc any) any {
	d := alHead(alTail(ins))
	s := nth(2, ins)
	if (!(pairp(r1) &&
		alEqual(alHead(r1), []any{35, s, 32}) &&
		pairp(alTail(r1)) &&
		alEqual(alHead(alTail(r1)), []any{23, d, s}))) {
		return nil
	} else {
		p0 := []any{alHead(alTail(r1)), alHead(r1), ins}
		m1 := xaBeX64ExtMatchF16(alTail(alTail(r1)), s, d)
		if (m1 == nil) {
			return nil
		} else {
			m2 := xaBeX64ExtMatchF16(alTail(m1), d, s)
			if (m2 == nil) {
				return nil
			} else {
				m3 := xaBeX64ExtMatchF16(alTail(m2), s, d)
				if (m3 == nil) {
					return nil
				} else {
					acc0 := append(alHead(m3), append(alHead(m2), append(alHead(m1), p0)))
					t0 := alTail(m3)
					hasX := (pairp(t0) && alEqual(alHead(t0), []any{33, s, 65535}))
					acc1 := func() any { if alTruthy(hasX) { return alCons(alHead(t0), acc0) }; return acc0 }()
					t1 := func() any { if alTruthy(hasX) { return alTail(t0) }; return t0 }()
					hasCl := alAnd(
						hasX,
						func() any {
							return (pairp(t1) &&
								((alHead(alHead(t1)) == 5) || (alHead(alHead(t1)) == 6)) &&
								alEqual(alHead(alTail(alHead(t1))), "ne") &&
								pairp(alTail(t1)) &&
								alEqual(alHead(alTail(t1)), []any{4, s, 65535}) &&
								pairp(alTail(alTail(t1))) &&
								alEqual(alHead(alTail(alTail(t1))), []any{0, nth(2, alHead(t1))}) &&
								(func() any { if alHas(lrc, nth(2, alHead(t1))) { return alGet(lrc, nth(2, alHead(t1))) }; return 0 }() == 1))
						},
					)
					if alTruthy(hasCl) {
						return []any{
							s,
							d,
							alTail(alTail(alTail(t1))),
							alCons(alHead(alTail(alTail(t1))), alCons(alHead(alTail(t1)), alCons(alHead(t1), acc1))),
							true,
						}
					} else {
						return []any{s, d, t1, acc1, nil}
					}
				}
			}
		}
	}
}

// Fold `(4 m 4294967295)` (`0xffffffff`) followed by 1..2 32-bit zero-extension masks (`(1 d s) (26 d m)` and/or
// `(26 m s2)`) into zero-extending 32-bit `mov r32, r32` (`56`), dropping `(4 m 0xffffffff)` when `m` dies.
// local
func xaBeX64ExtTryZext32(ins any, r1 any, ltM any) any {
	m := alHead(alTail(ins))
	if ((m == 4) || (m == 5) || (!(alEqual(nth(2, ins), 4294967295))) || (r1 == nil)) {
		return nil
	} else {
		i1 := alHead(r1)
		r2 := alTail(r1)
		if ((alHead(i1) == 1) &&
			(!(alHead(alTail(i1)) == m)) &&
			(!(nth(2, i1) == m)) &&
			(!(alHead(alTail(i1)) == 4)) &&
			(!(alHead(alTail(i1)) == 5)) &&
			pairp(r2) &&
			(alHead(alHead(r2)) == 26) &&
			(alHead(alTail(alHead(r2))) == alHead(alTail(i1))) &&
			(nth(2, alHead(r2)) == m) &&
			alTruthy(xaBeX64PpFlagsDeadP(alTail(r2), 16))) {
			d := alHead(alTail(i1))
			s := nth(2, i1)
			tail := alTail(r2)
			p2 := xaBeX64ExtScanZext32Second(m, tail, ltM, 4, nil)
			if (!(p2 == nil)) {
				return alCons(xaAppendFast(alHead(p2), []any{[]any{56, d, s}}), alTail(p2))
			} else if alTruthy(xaBeX64PpOverwritesSoonP(m, tail, ltM, 12)) {
				return alCons([]any{[]any{56, d, s}}, tail)
			} else {
				return nil
			}
		} else if ((alHead(i1) == 26) &&
			(alHead(alTail(i1)) == m) &&
			(!(nth(2, i1) == m)) &&
			alTruthy(xaBeX64PpFlagsDeadP(r2, 16))) {
			return alCons([]any{[]any{56, m, nth(2, i1)}}, r2)
		} else {
			return nil
		}
	}
}

// Scan up to `fuel` `m`-free instructions for `(26 m s2)` (flags dead afterward) to replace with `(56 m s2)`.
// local
func xaBeX64ExtScanZext32Second(m any, xs any, ltM any, fuel int64, acc any) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		rest := alTail(xs)
		if ((op == 26) &&
			(alHead(alTail(ins)) == m) &&
			(!(nth(2, ins) == m)) &&
			alTruthy(xaBeX64PpFlagsDeadP(rest, 16))) {
			return alCons(alCons([]any{56, m, nth(2, ins)}, acc), rest)
		} else if (((op == 35) || (op == 34) || (op == 36) || (op == 11) || (op == 12)) &&
			(!(alHead(alTail(ins)) == m))) {
			return xaBeX64ExtScanZext32Second(m, rest, ltM, alWrap((fuel - 1)), alCons(ins, acc))
		} else if (((op == 23) || (op == 24) || (op == 25) || (op == 27) || (op == 1)) &&
			(!(alHead(alTail(ins)) == m)) &&
			(!(nth(2, ins) == m))) {
			return xaBeX64ExtScanZext32Second(m, rest, ltM, alWrap((fuel - 1)), alCons(ins, acc))
		} else {
			return nil
		}
	}
}

// Fold `(4 m 0xffffffff)` + `and` into `(56 d s)` and drop local duplicate `(22 a b) (5/6 cc trap)` bounds checks.
// local
func xaBeX64ExtZextDupLoop(xs any, ltM any, pA any, pB any, pCc any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if ((op == 4) && (!(xaBeX64ExtTryZext32(ins, r1, ltM) == nil))) {
			m := xaBeX64ExtTryZext32(ins, r1, ltM)
			return xaBeX64ExtZextDupLoop(alTail(m), ltM, -1, -1, "", append(alHead(m), acc))
		} else if ((op == 22) &&
			pairp(r1) &&
			((alHead(alHead(r1)) == 5) || (alHead(alHead(r1)) == 6)) &&
			alTruthy(xaBeX64SpTrapLblP(nth(2, alHead(r1)), ltM))) {
			a := alHead(alTail(ins))
			b := nth(2, ins)
			cc := alHead(alTail(alHead(r1)))
			if ((a == pA) && (b == pB) && alEqual(cc, pCc) && alTruthy(xaBeX64PpFlagsDeadP(alTail(r1), 16))) {
				return xaBeX64ExtZextDupLoop(alTail(r1), ltM, pA, pB, pCc, acc)
			} else {
				return xaBeX64ExtZextDupLoop(alTail(r1), ltM, a, b, cc, alCons(alHead(r1), alCons(ins, acc)))
			}
		} else if ((op == 0) ||
			(op == 5) ||
			(op == 6) ||
			(op == 7) ||
			(op == 8) ||
			(op == 9) ||
			(op == 21) ||
			(op == 59) ||
			(op == 60)) {
			return xaBeX64ExtZextDupLoop(r1, ltM, -1, -1, "", alCons(ins, acc))
		} else {
			dm := xaBeX64ExtDefMask(ins)
			keep := ((pA >= 0) && ((dm & alWrap(alShl(1, pA))) == 0) && ((dm & alWrap(alShl(1, pB))) == 0))
			return xaBeX64ExtZextDupLoop(
				r1,
				ltM,
				func() any { if alTruthy(keep) { return pA }; return -1 }(),
				func() any { if alTruthy(keep) { return pB }; return -1 }(),
				func() any { if alTruthy(keep) { return pCc }; return "" }(),
				alCons(ins, acc),
			)
		}
	}
}

// Extended post-liveness micro-peepholes for `single-ret-p` functions (u16-join/pair, lea+mem, bs16, zext32, dup-cmp).
// Fails closed if the function contains any indirect register jump (`op 60`).
func xaBeX64PpExtPass(ir any) any {
	if ((ir == nil) || alTruthy(xaBeX64ExtHasIndirectP(ir))) {
		return ir
	} else {
		lt1 := xaBeX64PpLblTails(ir, map[any]any{})
		lrc1 := xaBeX64ExtLblRefs(ir, map[any]any{})
		ir1 := xaBeX64ExtU16LeaLoop(ir, lt1, lrc1, nil)
		lt2 := xaBeX64PpLblTails(ir1, map[any]any{})
		ir2 := xaBeX64ExtU16PairLoop(ir1, lt2, nil)
		lt3 := xaBeX64PpLblTails(ir2, map[any]any{})
		lrc3 := xaBeX64ExtLblRefs(ir2, map[any]any{})
		ir3 := xaBeX64ExtBs16Loop(ir2, lt3, lrc3, 0, 0, 0, nil)
		lt4 := xaBeX64PpLblTails(ir3, map[any]any{})
		return xaBeX64ExtZextDupLoop(ir3, lt4, -1, -1, "", nil)
	}
}

// Mark every `[rbp+off]` slot touched by non-64-bit, address-taking, or overlapping accesses as ineligible.
// Fails closed (`nil`) if any body op writes `rbp`/`rsp` or reads/escapes `rbp` (5) or `rsp` (4) outside epilogue.
// local
func xaBeX64SpScanRbp(xs any, badM any, offsM any) any {
	if (xs == nil) {
		return alCons(badM, offsM)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 2) && (nth(2, ins) == 5)) {
			if ((alHead(alTail(ins)) == 5) || (alHead(alTail(ins)) == 4)) {
				return nil
			} else {
				off := nth(3, ins)
				return xaBeX64SpScanRbp(
					alTail(xs),
					func() any { if ((off >= -8) || (!((off & 7) == 0))) { return alPut(badM, off, true) }; return badM }(),
					alPut(offsM, off, alWrap((func() any { if alHas(offsM, off) { return alGet(offsM, off) }; return 0 }() + 1))),
				)
			}
		} else if (((op == 3) || (op == 142)) && (nth(1, ins) == 5)) {
			if ((op == 3) && ((nth(3, ins) == 5) || (nth(3, ins) == 4))) {
				return nil
			} else {
				off := nth(2, ins)
				return xaBeX64SpScanRbp(
					alTail(xs),
					func() any { if ((off >= -8) || (!((off & 7) == 0))) { return alPut(badM, off, true) }; return badM }(),
					alPut(offsM, off, alWrap((func() any { if alHas(offsM, off) { return alGet(offsM, off) }; return 0 }() + 1))),
				)
			}
		} else if (alEqual(ins, []any{18, 5}) ||
			alEqual(ins, []any{19, 5}) ||
			alEqual(ins, []any{1, 5, 4}) ||
			alEqual(ins, []any{1, 4, 5})) {
			return xaBeX64SpScanRbp(alTail(xs), badM, offsM)
		} else if (alTruthy(xaBeX64SpMentionsRegP(ins, 5)) || alTruthy(xaBeX64SpMentionsRegP(ins, 4))) {
			return nil
		} else {
			return xaBeX64SpScanRbp(alTail(xs), badM, offsM)
		}
	}
}

// True when `ins` uses GPR `r` in any explicit operand position (conservative `t` on unknown ops).
// local
func xaBeX64SpMentionsRegP(ins any, r any) any {
	op := alHead(ins)
	if ((op == 0) ||
		(op == 5) ||
		(op == 6) ||
		(op == 7) ||
		(op == 8) ||
		(op == 9) ||
		(op == 20) ||
		(op == 21) ||
		(op == 50) ||
		(op == 51) ||
		(op == 52) ||
		(op == 75) ||
		(op == 186) ||
		(op == 191)) {
		return nil
	} else if ((op == 1) ||
		(op == 2) ||
		(op == 14) ||
		(op == 22) ||
		(op == 23) ||
		(op == 24) ||
		(op == 25) ||
		(op == 26) ||
		(op == 27) ||
		(op == 28) ||
		(op == 29) ||
		(op == 30) ||
		(op == 37) ||
		(op == 38) ||
		(op == 56) ||
		(op == 69) ||
		(op == 77) ||
		(op == 78) ||
		(op == 135) ||
		(op == 139) ||
		(op == 143) ||
		(op == 163) ||
		(op == 189)) {
		return ((nth(1, ins) == r) || (nth(2, ins) == r))
	} else if ((op == 3) ||
		(op == 39) ||
		(op == 72) ||
		(op == 73) ||
		(op == 74) ||
		(op == 136) ||
		(op == 144)) {
		return ((nth(1, ins) == r) || (nth(3, ins) == r))
	} else if ((op == 4) ||
		(op == 10) ||
		(op == 11) ||
		(op == 12) ||
		(op == 13) ||
		(op == 15) ||
		(op == 16) ||
		(op == 18) ||
		(op == 19) ||
		(op == 31) ||
		(op == 32) ||
		(op == 33) ||
		(op == 34) ||
		(op == 35) ||
		(op == 36) ||
		(op == 57) ||
		(op == 58) ||
		(op == 61) ||
		(op == 62) ||
		(op == 63) ||
		(op == 64) ||
		(op == 65) ||
		(op == 66) ||
		(op == 238) ||
		(op == 67) ||
		(op == 70) ||
		(op == 137) ||
		(op == 138) ||
		(op == 207) ||
		(op == 141) ||
		(op == 142) ||
		(op == 183)) {
		return (nth(1, ins) == r)
	} else if ((op == 40) ||
		(op == 41) ||
		(op == 42) ||
		(op == 43) ||
		(op == 44) ||
		(op == 45) ||
		(op == 120) ||
		(op == 148) ||
		(op == 187) ||
		(op == 188) ||
		(op == 190)) {
		return ((nth(1, ins) == r) || (nth(2, ins) == r) || (nth(3, ins) == r))
	} else if ((op == 76) || (op == 145)) {
		return ((nth(2, ins) == r) || (nth(3, ins) == r))
	} else if ((op == 17) || (op == 140)) {
		return (nth(2, ins) == r)
	} else {
		return true
	}
}

// Index instructions into a vector and map each local label `(0 L)` to its vector index.
// local
func xaBeX64SpIndexIr(xs any, idx any, lblM any, acc any) any {
	if (xs == nil) {
		return alCons(alApply(vec, reverse(acc)), lblM)
	} else {
		ins := alHead(xs)
		lm1 := func() any { if (alHead(ins) == 0) { return alPut(lblM, nth(1, ins), idx) }; return lblM }()
		return xaBeX64SpIndexIr(alTail(xs), alWrap((idx + 1)), lm1, alCons(ins, acc))
	}
}

// Count definitions of each callee-saved GPR (`3, 12, 13, 14, 15`) across `v` (outside prologue/epilogue saves and direct calls).
// local
func xaBeX64SpCsDefs(v any, i any, n any, saveOffM any, cntM any, idxM any) any {
	if (i >= n) {
		return alCons(cntM, idxM)
	} else {
		ins := alVecRef(v, i)
		op := alHead(ins)
		if ((op == 9) || ((op == 2) && (nth(2, ins) == 5) && alHas(saveOffM, nth(3, ins)))) {
			return xaBeX64SpCsDefs(v, alWrap((i + 1)), n, saveOffM, cntM, idxM)
		} else {
			dm := (xaBeX64ExtDefMask(ins) & 61448)
			if (dm == 0) {
				return xaBeX64SpCsDefs(v, alWrap((i + 1)), n, saveOffM, cntM, idxM)
			} else {
				c1 := xaBeX64SpAddCsBits(dm, cntM, []any{3, 12, 13, 14, 15})
				ix1 := xaBeX64SpSetCsIdx(dm, i, idxM, []any{3, 12, 13, 14, 15})
				return xaBeX64SpCsDefs(v, alWrap((i + 1)), n, saveOffM, c1, ix1)
			}
		}
	}
}

// Increment def counts for callee-saved regs set in bitmask `dm`.
// local
func xaBeX64SpAddCsBits(dm any, m any, rs any) any {
	if (rs == nil) {
		return m
	} else {
		r := alHead(rs)
		return xaBeX64SpAddCsBits(
			dm,
			func() any { if ((dm & alWrap(alShl(1, r))) == 0) { return m }; return alPut(m, r, alWrap((func() any { if alHas(m, r) { return alGet(m, r) }; return 0 }() + 1))) }(),
			alTail(rs),
		)
	}
}

// Record instruction index `i` for callee-saved regs set in bitmask `dm`.
// local
func xaBeX64SpSetCsIdx(dm any, i any, m any, rs any) any {
	if (rs == nil) {
		return m
	} else {
		r := alHead(rs)
		return xaBeX64SpSetCsIdx(
			dm,
			i,
			func() any { if ((dm & alWrap(alShl(1, r))) == 0) { return m }; return alPut(m, r, i) }(),
			alTail(rs),
		)
	}
}

// Exact 2-state `(idx . dirty)` BFS from `store-idx + 1` proving zero writes to callee-saved reg `xreg` occur on
// any CFG path from `store-idx` to any load `(2 _ 5 off)` (stopping at re-definition `store-idx`, `ret`, or traps).
// local
func xaBeX64SpXCleanP(v any, n any, lblM any, storeIdx any, off any, xreg any, work any, vis any) any {
	if (work == nil) {
		return true
	} else {
		st := alHead(work)
		i := alHead(st)
		dirty := alTail(st)
		key := (alWrap(alShl(i, 1)) | dirty)
		rest := alTail(work)
		if ((i < 0) || (i >= n) || (i == storeIdx) || alHas(vis, key)) {
			return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, rest, vis)
		} else {
			vis1 := alPut(vis, key, true)
			ins := alVecRef(v, i)
			op := alHead(ins)
			if ((dirty == 1) && (op == 2) && (nth(2, ins) == 5) && (nth(3, ins) == off)) {
				return nil
			} else if ((op == 60) || (op == 59) || (op == 46) || (op == 47) || (op == 48) || (op == 49)) {
				return nil
			} else if (op == 21) {
				return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, rest, vis1)
			} else if (((op == 7) || (op == 8)) && alTruthy(xaBeX64NoreturnRtP(nth(1, ins)))) {
				return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, rest, vis1)
			} else if ((op == 9) && alTruthy(xaBeX64NoreturnRtP(nth(1, ins)))) {
				return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, rest, vis1)
			} else if ((op == 7) || (op == 8)) {
				tgt := func() any { if alHas(lblM, nth(1, ins)) { return alGet(lblM, nth(1, ins)) }; return -1 }()
				if (tgt < 0) {
					return nil
				} else {
					return xaBeX64SpXCleanP(v, n, lblM, storeIdx, off, xreg, alCons(alCons(tgt, dirty), rest), vis1)
				}
			} else if ((op == 5) || (op == 6)) {
				tgt := nth(2, ins)
				if alTruthy(xaBeX64NoreturnRtP(tgt)) {
					return xaBeX64SpXCleanP(
						v,
						n,
						lblM,
						storeIdx,
						off,
						xreg,
						alCons(alCons(alWrap((i + 1)), dirty), rest),
						vis1,
					)
				} else if alHas(lblM, tgt) {
					return xaBeX64SpXCleanP(
						v,
						n,
						lblM,
						storeIdx,
						off,
						xreg,
						alCons(alCons(alGet(lblM, tgt), dirty), alCons(alCons(alWrap((i + 1)), dirty), rest)),
						vis1,
					)
				} else {
					return nil
				}
			} else {
				writesX := ((!(op == 9)) && (!((xaBeX64ExtDefMask(ins) & alWrap(alShl(1, xreg))) == 0)))
				d1 := func() any { if alTruthy(writesX) { return 1 }; return dirty }()
				return xaBeX64SpXCleanP(
					v,
					n,
					lblM,
					storeIdx,
					off,
					xreg,
					alCons(alCons(alWrap((i + 1)), d1), rest),
					vis1,
				)
			}
		}
	}
}

// Inspect spill slot `off` in body vector `v`: returns `(list kind store-idx base-r x-r disp)` where `kind` is
// `'remat` (delete store, emit `lea disp(base-r, x-r, 1)`) or `'fold` (fold `base-r` into store), or nil.
// local
func xaBeX64SpCheckAddSlot(v any, n any, lblM any, ltM any, off any, csCnt any, csIdx any) any {
	st := xaBeX64SpScanSlotUses(v, 0, n, ltM, off, -1, 0, -1, 0)
	if ((st == nil) || (!(nth(1, st) == 1)) || (nth(3, st) <= 0) || (nth(2, st) < 0)) {
		return nil
	} else {
		sidx := nth(0, st)
		baseR := nth(2, st)
		if ((sidx <= 0) ||
			(!(func() any { if alHas(csCnt, baseR) { return alGet(csCnt, baseR) }; return 0 }() == 1)) ||
			(alGet(csIdx, baseR) >= sidx)) {
			return nil
		} else {
			sins := alVecRef(v, sidx)
			pins := alVecRef(v, alWrap((sidx - 1)))
			if (!((alHead(sins) == 3) &&
				(nth(1, sins) == 5) &&
				(nth(2, sins) == off) &&
				(alHead(pins) == 14) &&
				(alHead(alTail(pins)) == nth(3, sins)) &&
				(!(nth(2, pins) == 4)) &&
				(!(nth(2, pins) == 5)) &&
				(!(nth(2, pins) == baseR)) &&
				(!(alHead(alTail(pins)) == 4)) &&
				(!(alHead(alTail(pins)) == 5)) &&
				alTruthy(xaBeX64I32Fits(nth(3, pins))) &&
				alTruthy(xaBeX64PpOverwritesSoonP(nth(3, sins), xaBeX64SpVecTail(v, alWrap((sidx + 1)), n, nil), ltM, 32)))) {
				return nil
			} else {
				xr := nth(2, pins)
				disp := nth(3, pins)
				if (((xr == 3) || (xr == 12) || (xr == 13) || (xr == 14) || (xr == 15)) &&
					alTruthy(xaBeX64SpXCleanP(v, n, lblM, sidx, off, xr, []any{alCons(alWrap((sidx + 1)), 0)}, map[any]any{}))) {
					return []any{alSym("remat"), sidx, baseR, xr, disp}
				} else if (nth(3, st) >= 2) {
					return []any{alSym("fold"), sidx, baseR, xr, disp}
				} else {
					return nil
				}
			}
		}
	}
}

// Build a short tail list of up to 40 instructions from `v` starting at `i` for dead-register/flag checks.
// local
func xaBeX64SpVecTail(v any, i any, n any, acc any) any {
	if ((i >= n) || (xaListLen(acc) >= 40)) {
		return reverse(acc)
	} else {
		return xaBeX64SpVecTail(v, alWrap((i + 1)), n, alCons(alVecRef(v, i), acc))
	}
}

// Scan all stores and loads of `[rbp+off]` in `v`, verifying every load is `(2 d 5 off) (23 d B)` with same `B`.
// local
func xaBeX64SpScanSlotUses(v any, i any, n any, ltM any, off any, sidx any, scnt any, baseR any, lcnt any) any {
	if (i >= n) {
		return []any{sidx, scnt, baseR, lcnt}
	} else {
		ins := alVecRef(v, i)
		op := alHead(ins)
		if ((op == 3) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
			return xaBeX64SpScanSlotUses(v, alWrap((i + 1)), n, ltM, off, i, alWrap((scnt + 1)), baseR, lcnt)
		} else if ((op == 142) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
			return nil
		} else if ((op == 2) && (nth(2, ins) == 5) && (nth(3, ins) == off)) {
			if (alWrap((i + 1)) >= n) {
				return nil
			} else {
				nxt := alVecRef(v, alWrap((i + 1)))
				d := alHead(alTail(ins))
				b := nth(2, nxt)
				if ((alHead(nxt) == 23) &&
					(alHead(alTail(nxt)) == d) &&
					(!(b == d)) &&
					((b == 3) || (b == 12) || (b == 13) || (b == 14) || (b == 15)) &&
					((baseR < 0) || (baseR == b)) &&
					alTruthy(xaBeX64PpFlagsDeadP(xaBeX64SpVecTail(v, alWrap((i + 2)), n, nil), 40))) {
					return xaBeX64SpScanSlotUses(v, alWrap((i + 2)), n, ltM, off, sidx, scnt, b, alWrap((lcnt + 1)))
				} else {
					return nil
				}
			}
		} else {
			return xaBeX64SpScanSlotUses(v, alWrap((i + 1)), n, ltM, off, sidx, scnt, baseR, lcnt)
		}
	}
}

// Collect eligible `'remat` / `'fold` plans across candidate spill offsets `ks` (`off -> plan`).
// local
func xaBeX64SpCollectAddPlans(ks any, badM any, csFloor any, v any, n any, lblM any, ltM any, csCnt any, csIdx any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		off := alHead(ks)
		if ((off >= csFloor) || alHas(badM, off)) {
			return xaBeX64SpCollectAddPlans(alTail(ks), badM, csFloor, v, n, lblM, ltM, csCnt, csIdx, acc)
		} else {
			pl := xaBeX64SpCheckAddSlot(v, n, lblM, ltM, off, csCnt, csIdx)
			return xaBeX64SpCollectAddPlans(
				alTail(ks),
				badM,
				csFloor,
				v,
				n,
				lblM,
				ltM,
				csCnt,
				csIdx,
				func() any { if (pl == nil) { return acc }; return alPut(acc, off, pl) }(),
			)
		}
	}
}

// Apply `'remat` and `'fold` plans (`off -> (list kind sidx base-r xr disp)`) to `v`, returning rewritten IR list.
// local
func xaBeX64SpApplyAddPlans(v any, i any, n any, plans any, sidxM any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := alVecRef(v, i)
		op := alHead(ins)
		if alHas(sidxM, alWrap((i + 1))) {
			pl := alGet(sidxM, alWrap((i + 1)))
			kind := nth(0, pl)
			sins := alVecRef(v, alWrap((i + 1)))
			if alEq(kind, alSym("remat")) {
				return xaBeX64SpApplyAddPlans(v, alWrap((i + 2)), n, plans, sidxM, acc)
			} else {
				return xaBeX64SpApplyAddPlans(
					v,
					alWrap((i + 2)),
					n,
					plans,
					sidxM,
					alCons(sins, alCons([]any{148, alHead(alTail(ins)), nth(2, pl), nth(3, pl), 0, nth(4, pl)}, acc)),
				)
			}
		} else if ((op == 2) && (nth(2, ins) == 5) && alHas(plans, nth(3, ins))) {
			pl := alGet(plans, nth(3, ins))
			kind := nth(0, pl)
			d := alHead(alTail(ins))
			if alEq(kind, alSym("remat")) {
				return xaBeX64SpApplyAddPlans(
					v,
					alWrap((i + 2)),
					n,
					plans,
					sidxM,
					alCons([]any{148, d, nth(2, pl), nth(3, pl), 0, nth(4, pl)}, acc),
				)
			} else {
				return xaBeX64SpApplyAddPlans(v, alWrap((i + 2)), n, plans, sidxM, alCons(ins, acc))
			}
		} else {
			return xaBeX64SpApplyAddPlans(v, alWrap((i + 1)), n, plans, sidxM, alCons(ins, acc))
		}
	}
}

// Index `plans` by `sidx -> plan` for O(1) lookup at `(sidx - 1)`.
// local
func xaBeX64SpPlansBySidx(ks any, plans any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		pl := alGet(plans, alHead(ks))
		return xaBeX64SpPlansBySidx(alTail(ks), plans, alPut(acc, nth(1, pl), pl))
	}
}

// Rematerialize or base-fold single-def `[rbp+off]` spills whose every load immediately adds an entry-constant GPR.
// local
func xaBeX64RematAddSpills(ir any) any {
	sp := xaBeX64FcsSplitPro(ir, nil)
	if (sp == nil) {
		return ir
	} else {
		saves := nth(1, sp)
		sm := xaBeX64FcsSaveMaps(saves, map[any]any{}, map[any]any{})
		csFloor := xaBeX64SpMinOff(saves, -8)
		scan := xaBeX64SpScanRbp(nth(2, sp), map[any]any{}, map[any]any{})
		if (scan == nil) {
			return ir
		} else {
			ix := xaBeX64SpIndexIr(nth(2, sp), 0, map[any]any{}, nil)
			v := alHead(ix)
			lblM := alTail(ix)
			n := alLen(v)
			ltM := xaBeX64PpLblTails(nth(2, sp), map[any]any{})
			cd := xaBeX64SpCsDefs(v, 0, n, alTail(sm), map[any]any{}, map[any]any{})
			plans := xaBeX64SpCollectAddPlans(
				mapKeys(alTail(scan)),
				alHead(scan),
				csFloor,
				v,
				n,
				lblM,
				ltM,
				alHead(cd),
				alTail(cd),
				map[any]any{},
			)
			if (alLen(plans) == 0) {
				return ir
			} else {
				sidxM := xaBeX64SpPlansBySidx(mapKeys(plans), plans, map[any]any{})
				nb := xaBeX64SpApplyAddPlans(v, 0, n, plans, sidxM, nil)
				return xaRevPrepend(nth(0, sp), nb)
			}
		}
	}
}

// Minimum negative rbp offset among prologue `saves`, or `cur` when empty.
// local
func xaBeX64SpMinOff(saves any, cur any) any {
	if (saves == nil) {
		return cur
	} else {
		o := alHead(alHead(saves))
		return xaBeX64SpMinOff(alTail(saves), func() any { if (o < cur) { return o }; return cur }())
	}
}

// Extract `(hdr . sub-k)` from reversed prologue prefix `pro-rev`, or nil when not an NHR `sub rsp, K` prologue.
// local
func xaBeX64SpProNhrInfo(proRev any, hdr any, subK any) any {
	if (proRev == nil) {
		if (numberp(hdr) && ((hdr & -256) == 1515870720) && numberp(subK) && (subK >= 48)) {
			return alCons(hdr, subK)
		} else {
			return nil
		}
	} else {
		ins := alHead(proRev)
		op := alHead(ins)
		if (op == 20) {
			return xaBeX64SpProNhrInfo(alTail(proRev), nth(1, ins), subK)
		} else if ((op == 12) && (nth(1, ins) == 4) && numberp(nth(2, ins))) {
			return xaBeX64SpProNhrInfo(alTail(proRev), hdr, nth(2, ins))
		} else {
			return xaBeX64SpProNhrInfo(alTail(proRev), hdr, subK)
		}
	}
}

// Verify every `(21)` (`ret`) in framed body `xs` is directly preceded by `(1 4 5) (19 5)`, with zero indirect jumps
// (`op 60`) and zero external non-noreturn `op 7`/`8` tail-jumps.
// local
func xaBeX64SpAllFramedRetsP(xs any, lblM any, prev2 any, prev1 any) any {
	if (xs == nil) {
		return true
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 60) {
			return nil
		} else if (((op == 7) || (op == 8)) &&
			(!(alHas(lblM, nth(1, ins)))) &&
			(!(alTruthy(xaBeX64NoreturnRtP(nth(1, ins)))))) {
			return nil
		} else if ((op == 21) && (!(alEqual(prev2, []any{1, 4, 5}) && alEqual(prev1, []any{19, 5})))) {
			return nil
		} else {
			return xaBeX64SpAllFramedRetsP(alTail(xs), lblM, prev1, ins)
		}
	}
}

// BFS from index 0 proving zero load `(2 _ 5 off)` is reachable before a store `(3/142 5 off _)`.
// Fails closed on indirect control flow (`op 59`/`60`) or inline data (`46..49`).
// local
func xaBeX64SpDefBeforeUseP(v any, n any, lblM any, off any, work any, vis any) any {
	if (work == nil) {
		return true
	} else {
		i := alHead(work)
		rest := alTail(work)
		if ((i < 0) || (i >= n) || alHas(vis, i)) {
			return xaBeX64SpDefBeforeUseP(v, n, lblM, off, rest, vis)
		} else {
			vis1 := alPut(vis, i, true)
			ins := alVecRef(v, i)
			op := alHead(ins)
			if ((op == 2) && (nth(2, ins) == 5) && (nth(3, ins) == off)) {
				return nil
			} else if ((op == 60) || (op == 59) || (op == 46) || (op == 47) || (op == 48) || (op == 49)) {
				return nil
			} else if (((op == 3) || (op == 142)) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
				return xaBeX64SpDefBeforeUseP(v, n, lblM, off, rest, vis1)
			} else if (op == 21) {
				return xaBeX64SpDefBeforeUseP(v, n, lblM, off, rest, vis1)
			} else if (((op == 7) || (op == 8) || (op == 9)) && alTruthy(xaBeX64NoreturnRtP(nth(1, ins)))) {
				return xaBeX64SpDefBeforeUseP(v, n, lblM, off, rest, vis1)
			} else if ((op == 7) || (op == 8)) {
				tgt := func() any { if alHas(lblM, nth(1, ins)) { return alGet(lblM, nth(1, ins)) }; return -1 }()
				if (tgt < 0) {
					return nil
				} else {
					return xaBeX64SpDefBeforeUseP(v, n, lblM, off, alCons(tgt, rest), vis1)
				}
			} else if ((op == 5) || (op == 6)) {
				tgt := nth(2, ins)
				if alTruthy(xaBeX64NoreturnRtP(tgt)) {
					return xaBeX64SpDefBeforeUseP(v, n, lblM, off, alCons(alWrap((i + 1)), rest), vis1)
				} else if alHas(lblM, tgt) {
					return xaBeX64SpDefBeforeUseP(
						v,
						n,
						lblM,
						off,
						alCons(alGet(lblM, tgt), alCons(alWrap((i + 1)), rest)),
						vis1,
					)
				} else {
					return nil
				}
			} else {
				return xaBeX64SpDefBeforeUseP(v, n, lblM, off, alCons(alWrap((i + 1)), rest), vis1)
			}
		}
	}
}

// First unused 8-byte save slot in `(-16 -24 -32 -40 -48)` absent from `used-offs` and within `sub-k`.
// local
func xaBeX64SpFreeSaveSlot(cands any, usedOffs any, minOff any) any {
	if (cands == nil) {
		return nil
	} else if ((alHead(cands) >= minOff) && (!(alHas(usedOffs, alHead(cands))))) {
		return alHead(cands)
	} else {
		return xaBeX64SpFreeSaveSlot(alTail(cands), usedOffs, minOff)
	}
}

// Pick the highest-access clean spill slot `off < -48` with `>= 4` accesses and def-before-use proven.
// local
func xaBeX64SpPickHotSlot(ks any, badM any, offsM any, v any, n any, lblM any, bestOff any, bestCnt any) any {
	if (ks == nil) {
		return bestOff
	} else {
		off := alHead(ks)
		cnt := alGet(offsM, off)
		if ((off < -48) &&
			(!(alHas(badM, off))) &&
			(cnt >= 4) &&
			(cnt > bestCnt) &&
			alTruthy(xaBeX64SpDefBeforeUseP(v, n, lblM, off, []any{0}, map[any]any{}))) {
			return xaBeX64SpPickHotSlot(alTail(ks), badM, offsM, v, n, lblM, off, cnt)
		} else {
			return xaBeX64SpPickHotSlot(alTail(ks), badM, offsM, v, n, lblM, bestOff, bestCnt)
		}
	}
}

// Rewrite body replacing `[rbp+off]` accesses with free callee-saved GPR `reg` and inserting `(2 reg 5 save-off)`
// before every `(1 4 5) (19 5) (21)` epilogue.
// local
func xaBeX64SpRewriteBody(xs any, off any, reg any, saveOff any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (alEqual(ins, []any{1, 4, 5}) &&
			pairp(alTail(xs)) &&
			alEqual(alHead(alTail(xs)), []any{19, 5}) &&
			pairp(alTail(alTail(xs))) &&
			alEqual(alHead(alTail(alTail(xs))), []any{21})) {
			return xaBeX64SpRewriteBody(
				alTail(alTail(alTail(xs))),
				off,
				reg,
				saveOff,
				alCons([]any{21}, alCons([]any{19, 5}, alCons([]any{1, 4, 5}, alCons([]any{2, reg, 5, saveOff}, acc)))),
			)
		} else if ((op == 2) && (nth(2, ins) == 5) && (nth(3, ins) == off)) {
			d := alHead(alTail(ins))
			return xaBeX64SpRewriteBody(
				alTail(xs),
				off,
				reg,
				saveOff,
				func() any { if (d == reg) { return acc }; return alCons([]any{1, d, reg}, acc) }(),
			)
		} else if ((op == 3) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
			s := nth(3, ins)
			return xaBeX64SpRewriteBody(
				alTail(xs),
				off,
				reg,
				saveOff,
				func() any { if (s == reg) { return acc }; return alCons([]any{1, reg, s}, acc) }(),
			)
		} else if ((op == 142) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
			k := nth(3, ins)
			return xaBeX64SpRewriteBody(
				alTail(xs),
				off,
				reg,
				saveOff,
				alCons(func() any { if (alEqual(k, 0) && alTruthy(xaBeX64PpFlagsDeadP(alTail(xs), 16))) { return []any{163, reg, reg} }; return []any{4, reg, k} }(), acc),
			)
		} else {
			return xaBeX64SpRewriteBody(alTail(xs), off, reg, saveOff, alCons(ins, acc))
		}
	}
}

// Patch reversed prologue prefix updating `(20 hdr)` to `new-hdr` and appending `(3 5 save-off reg)`.
// local
func xaBeX64SpPatchPro(proRev any, newHdr any, saveOff any, reg any, acc any) any {
	if (proRev == nil) {
		return alCons([]any{3, 5, saveOff, reg}, reverse(acc))
	} else {
		ins := alHead(proRev)
		return xaBeX64SpPatchPro(
			alTail(proRev),
			newHdr,
			saveOff,
			reg,
			alCons(func() any { if (alHead(ins) == 20) { return []any{20, newHdr} }; return ins }(), acc),
		)
	}
}

// Map GPR id in `{3, 12, 13, 14, 15}` to its NHR name string.
// local
func xaBeX64SpCsName(r any) any {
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
}

// Convert prologue `(off . r)` saves plus `(save-off . reg)` to `(reg-name . off)` pairs for `xa-be-x64-nhr-hdr-tag`.
// local
func xaBeX64SpSavesToNamed(saves any, acc any) any {
	if (saves == nil) {
		return acc
	} else {
		sv := alHead(saves)
		return xaBeX64SpSavesToNamed(
			alTail(saves),
			alCons(alCons(xaBeX64SpCsName(alTail(sv)), alHead(sv)), acc),
		)
	}
}

// Cleanup immediate register copies introduced by spill promotion into `reg` (e.g. `mov reg, r11; mov [b+d], r11`).
// local
func xaBeX64SpCleanupReg(xs any, reg any, ltM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if ((op == 2) &&
			(!(alHead(alTail(ins)) == reg)) &&
			(!(alHead(alTail(ins)) == 4)) &&
			(!(alHead(alTail(ins)) == 5)) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{1, reg, alHead(alTail(ins))}) &&
			alTruthy(xaBeX64PpOverwritesSoonP(alHead(alTail(ins)), alTail(r1), ltM, 12))) {
			return xaBeX64SpCleanupReg(alTail(r1), reg, ltM, alCons([]any{2, reg, nth(2, ins), nth(3, ins)}, acc))
		} else if (alEqual(ins, []any{1, 11, reg}) &&
			pairp(r1) &&
			(alHead(alHead(r1)) == 3) &&
			(nth(3, alHead(r1)) == 11) &&
			(!(nth(1, alHead(r1)) == 11)) &&
			alTruthy(xaBeX64PpOverwritesSoonP(11, alTail(r1), ltM, 12))) {
			return xaBeX64SpCleanupReg(
				alTail(r1),
				reg,
				ltM,
				alCons([]any{3, nth(1, alHead(r1)), nth(2, alHead(r1)), reg}, acc),
			)
		} else if ((op == 1) &&
			(nth(2, ins) == reg) &&
			(!(alHead(alTail(ins)) == reg)) &&
			(!(alHead(alTail(ins)) == 4)) &&
			(!(alHead(alTail(ins)) == 5)) &&
			pairp(r1) &&
			((alHead(alHead(r1)) == 23) || (alHead(alHead(r1)) == 11)) &&
			(alHead(alTail(alHead(r1))) == alHead(alTail(ins))) &&
			((alHead(alHead(r1)) == 11) || (!(nth(2, alHead(r1)) == alHead(alTail(ins))))) &&
			pairp(alTail(r1)) &&
			alEqual(alHead(alTail(r1)), []any{1, reg, alHead(alTail(ins))}) &&
			alTruthy(xaBeX64PpOverwritesSoonP(alHead(alTail(ins)), alTail(alTail(r1)), ltM, 12))) {
			return xaBeX64SpCleanupReg(
				alTail(alTail(r1)),
				reg,
				ltM,
				alCons([]any{alHead(alHead(r1)), reg, nth(2, alHead(r1))}, acc),
			)
		} else {
			return xaBeX64SpCleanupReg(r1, reg, ltM, alCons(ins, acc))
		}
	}
}

// Find the first completely unused callee-saved GPR in `cands` absent from `used-mask`.
// local
func xaBeX64SpFindFreeCs(cands any, usedMask any) any {
	if (cands == nil) {
		return nil
	} else if ((usedMask & alWrap(alShl(1, alHead(cands)))) == 0) {
		return alHead(cands)
	} else {
		return xaBeX64SpFindFreeCs(alTail(cands), usedMask)
	}
}

// Collect bitmask of callee-saved GPRs referenced in framed body `xs` (ignoring frame-pointer push/pop/mov).
// local
func xaBeX64SpUsedCsMask(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		ins := alHead(xs)
		if (alEqual(ins, []any{18, 5}) ||
			alEqual(ins, []any{19, 5}) ||
			alEqual(ins, []any{1, 5, 4}) ||
			alEqual(ins, []any{1, 4, 5}) ||
			(alHead(ins) == 20)) {
			return xaBeX64SpUsedCsMask(alTail(xs), acc)
		} else {
			return xaBeX64SpUsedCsMask(alTail(xs), (acc | xaBeX64CrfInsCsMask(ins)))
		}
	}
}

// Collect bitmask of callee-saved GPRs already saved in prologue `saves` (`(off . reg)` pairs).
// local
func xaBeX64SpSavesMask(saves any, acc any) any {
	if (saves == nil) {
		return acc
	} else {
		return xaBeX64SpSavesMask(alTail(saves), (acc | alWrap(alShl(1, alTail(alHead(saves))))))
	}
}

// Promote the hottest clean def-before-use `[rbp+off]` spill slot into a completely unused NHR callee-saved GPR.
// local
func xaBeX64PromoteOneSpill(ir any) any {
	sp := xaBeX64FcsSplitPro(ir, nil)
	if (sp == nil) {
		return ir
	} else {
		proRev := nth(0, sp)
		saves := nth(1, sp)
		body := nth(2, sp)
		nhrInfo := xaBeX64SpProNhrInfo(proRev, nil, nil)
		ix := xaBeX64SpIndexIr(body, 0, map[any]any{}, nil)
		if ((nhrInfo == nil) || (!(alTruthy(xaBeX64SpAllFramedRetsP(body, alTail(ix), nil, nil))))) {
			return ir
		} else {
			usedCs := xaBeX64SpUsedCsMask(body, xaBeX64SpSavesMask(saves, 0))
			freeR := xaBeX64SpFindFreeCs([]any{13, 12, 3, 14, 15}, usedCs)
			if (freeR == nil) {
				return ir
			} else {
				scan := xaBeX64SpScanRbp(body, map[any]any{}, map[any]any{})
				if (scan == nil) {
					return ir
				} else {
					sm := xaBeX64FcsSaveMaps(saves, map[any]any{}, map[any]any{})
					usedOffs := xaBeX64SpMergeKeys(mapKeys(alTail(scan)), alTail(sm))
					saveOff := xaBeX64SpFreeSaveSlot([]any{-16, -24, -32, -40, -48}, usedOffs, alWrap((-8 - alTail(nhrInfo))))
					if (saveOff == nil) {
						return ir
					} else {
						hotOff := xaBeX64SpPickHotSlot(
							mapKeys(alTail(scan)),
							alHead(scan),
							alTail(scan),
							alHead(ix),
							alLen(alHead(ix)),
							alTail(ix),
							nil,
							0,
						)
						if (hotOff == nil) {
							return ir
						} else {
							nsaves := alCons(alCons(saveOff, freeR), saves)
							newHdr := xaBeX64NhrHdrTag(xaBeX64SpSavesToNamed(nsaves, nil))
							nproRev := xaBeX64SpPatchPro(proRev, newHdr, saveOff, freeR, nil)
							nb0 := xaBeX64SpRewriteBody(body, hotOff, freeR, saveOff, nil)
							nb1 := xaBeX64SpCleanupReg(nb0, freeR, xaBeX64PpLblTails(nb0, map[any]any{}), nil)
							return xaRevPrepend(nproRev, nb1)
						}
					}
				}
			}
		}
	}
}

// Insert every key of list `ks` into map `m` with value `t`.
// local
func xaBeX64SpMergeKeys(ks any, m any) any {
	if (ks == nil) {
		return m
	} else {
		return xaBeX64SpMergeKeys(alTail(ks), alPut(m, alHead(ks), true))
	}
}

// Maximum numeric local label in `xs` (used to mint guaranteed-fresh local labels without `cmod`).
// local
func xaBeX64SpMaxLbl(xs any, cur any) any {
	if (xs == nil) {
		return cur
	} else {
		ins := alHead(xs)
		return xaBeX64SpMaxLbl(
			alTail(xs),
			func() any { if ((alHead(ins) == 0) && numberp(nth(1, ins)) && (nth(1, ins) > cur)) { return nth(1, ins) }; return cur }(),
		)
	}
}

// True when `xs` starts with a straight-line noreturn trap jump/call `(5/6 "ne" L_trap)` where `L_trap` jumps
// directly to a noreturn runtime trap (`rt_prim_oob`, etc.).
// local
func xaBeX64SpTrapLblP(lbl any, ltM any) any {
	if alTruthy(xaBeX64NoreturnRtP(lbl)) {
		return true
	} else if (!(alHas(ltM, lbl))) {
		return nil
	} else {
		tail := alGet(ltM, lbl)
		return alAnd(
			pairp(tail),
			func() any {
				return alAnd(
					((alHead(alHead(tail)) == 7) || (alHead(alHead(tail)) == 9)),
					func() any {
						return xaBeX64NoreturnRtP(nth(1, alHead(tail)))
					},
				)
			},
		)
	}
}

// Bitmask of callee-saved GPRs in `rs` whose total non-epilogue def count in `cs-cnt` is exactly 1.
// local
func xaBeX64SpSingleCsMask(csCnt any, rs any, acc any) any {
	if (rs == nil) {
		return acc
	} else {
		r := alHead(rs)
		return xaBeX64SpSingleCsMask(
			csCnt,
			alTail(rs),
			func() any { if (alHas(csCnt, r) && (alGet(csCnt, r) == 1)) { return (acc | alWrap(alShl(1, r))) }; return acc }(),
		)
	}
}

// Collect `(cs . mask)` alignment checks `(13 r K) (5/6 "ne" L_trap)` proven in the straight-line entry block
// ONLY after `cs`'s unique def (`single-m`) has already executed (`seen-def`), or via an unmodified `src -> cs` copy.
// local
func xaBeX64SpEntryTests(xs any, ltM any, singleM any, seenDef any, srcOfCs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if (op == 0) {
			return acc
		} else if ((op == 1) &&
			(!(alHead(alTail(ins)) == nth(2, ins))) &&
			(!((singleM & alWrap(alShl(1, alHead(alTail(ins))))) == 0))) {
			cs := alHead(alTail(ins))
			src := nth(2, ins)
			cb := alWrap(alShl(1, cs))
			sm1 := alPut(xaBeX64SpDropSrcMap(mapKeys(srcOfCs), cb, srcOfCs), src, cs)
			return xaBeX64SpEntryTests(r1, ltM, singleM, (seenDef | cb), sm1, acc)
		} else if ((op == 13) &&
			numberp(nth(2, ins)) &&
			pairp(r1) &&
			((alHead(alHead(r1)) == 5) || (alHead(alHead(r1)) == 6)) &&
			alEqual(alHead(alTail(alHead(r1))), "ne") &&
			alTruthy(xaBeX64SpTrapLblP(nth(2, alHead(r1)), ltM))) {
			r := alHead(alTail(ins))
			k := nth(2, ins)
			cs := func() any {
				if (!((seenDef & alWrap(alShl(1, r))) == 0)) {
					return r
				} else if alHas(srcOfCs, r) {
					return alGet(srcOfCs, r)
				} else {
					return -1
				}
			}()
			return xaBeX64SpEntryTests(
				alTail(r1),
				ltM,
				singleM,
				seenDef,
				srcOfCs,
				func() any { if (cs >= 0) { return alPut(acc, cs, (func() any { if alHas(acc, cs) { return alGet(acc, cs) }; return 0 }() | k)) }; return acc }(),
			)
		} else if ((op == 7) || (op == 8) || (op == 9) || (op == 21) || (op == 59) || (op == 60)) {
			return acc
		} else if (((op == 5) || (op == 6)) && (!(alTruthy(xaBeX64SpTrapLblP(nth(2, ins), ltM))))) {
			return acc
		} else {
			dm := xaBeX64ExtDefMask(ins)
			return xaBeX64SpEntryTests(
				r1,
				ltM,
				singleM,
				(seenDef | (dm & singleM)),
				xaBeX64SpDropSrcMap(mapKeys(srcOfCs), dm, srcOfCs),
				acc,
			)
		}
	}
}

// Drop any `src -> cs` entry in `m` whose `src` register is overwritten by `dm`.
// local
func xaBeX64SpDropSrcMap(ks any, dm any, m any) any {
	if (ks == nil) {
		return m
	} else {
		k := alHead(ks)
		return xaBeX64SpDropSrcMap(
			alTail(ks),
			dm,
			func() any { if ((dm & alWrap(alShl(1, k))) == 0) { return m }; return alDel(m, k) }(),
		)
	}
}

// Drop dominated redundant `(13 cs K) (5/6 "ne" L_trap)` alignment checks after entry when `(proven & K) == K`.
// local
func xaBeX64SpDropDomTests(xs any, ltM any, proven any, seenLbl any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if (op == 0) {
			return xaBeX64SpDropDomTests(r1, ltM, proven, true, alCons(ins, acc))
		} else if (alTruthy(seenLbl) &&
			(op == 13) &&
			alHas(proven, alHead(alTail(ins))) &&
			numberp(nth(2, ins)) &&
			((alGet(proven, alHead(alTail(ins))) & nth(2, ins)) == nth(2, ins)) &&
			pairp(r1) &&
			((alHead(alHead(r1)) == 5) || (alHead(alHead(r1)) == 6)) &&
			alEqual(alHead(alTail(alHead(r1))), "ne") &&
			alTruthy(xaBeX64SpTrapLblP(nth(2, alHead(r1)), ltM)) &&
			alTruthy(xaBeX64PpFlagsDeadP(alTail(r1), 16))) {
			return xaBeX64SpDropDomTests(alTail(r1), ltM, proven, seenLbl, acc)
		} else {
			return xaBeX64SpDropDomTests(r1, ltM, proven, seenLbl, alCons(ins, acc))
		}
	}
}

// Eliminate redundant post-entry `(test cs, K; jne trap)` checks already proved in the straight-line entry block.
// local
func xaBeX64DropEntryDomTests(ir any) any {
	sp := xaBeX64FcsSplitPro(ir, nil)
	if (sp == nil) {
		return ir
	} else {
		body := nth(2, sp)
		sm := xaBeX64FcsSaveMaps(nth(1, sp), map[any]any{}, map[any]any{})
		ix := xaBeX64SpIndexIr(body, 0, map[any]any{}, nil)
		cd := xaBeX64SpCsDefs(alHead(ix), 0, alLen(alHead(ix)), alTail(sm), map[any]any{}, map[any]any{})
		singleM := xaBeX64SpSingleCsMask(alHead(cd), []any{3, 12, 13, 14, 15}, 0)
		ltM := xaBeX64PpLblTails(body, map[any]any{})
		proven := xaBeX64SpEntryTests(body, ltM, singleM, 0, map[any]any{}, map[any]any{})
		if (alLen(proven) == 0) {
			return ir
		} else {
			return xaRevPrepend(nth(0, sp), xaBeX64SpDropDomTests(body, ltM, proven, nil, nil))
		}
	}
}

// True when `(0 lbl)` appears somewhere ahead in `xs` (ensures forward-only diamond threading).
// local
func xaBeX64SpLblAheadP(lbl any, xs any) any {
	if (xs == nil) {
		return nil
	} else if ((alHead(alHead(xs)) == 0) && alEqual(nth(1, alHead(xs)), lbl)) {
		return true
	} else {
		return xaBeX64SpLblAheadP(lbl, alTail(xs))
	}
}

// Thread a fast-path diamond branch `(1 d1 A) (24 d1 B) (31 d1 M) (3 5 off B) (10 d1 K) (5 "l" L_join)` past
// `L_join`'s identical re-test `(0 L_join) (1 d2 A) (2 tmp 5 off) (24 d2 tmp) (31 d2 M) (10 d2 K) (5 "ge" L_full)`
// directly to a fresh label right after `(5 "ge" L_full)` when `d2`, `tmp`, and flags die afterward.
// local
func xaBeX64SpThreadDiamond(xs any, ltM any, nextLbl any, insM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if ((op == 0) && alHas(insM, nth(1, ins))) {
			nlbl := alGet(insM, nth(1, ins))
			i1 := alHead(r1)
			i2 := alHead(alTail(r1))
			i3 := alHead(alTail(alTail(r1)))
			i4 := alHead(alTail(alTail(alTail(r1))))
			i5 := alHead(alTail(alTail(alTail(alTail(r1)))))
			i6 := alHead(alTail(alTail(alTail(alTail(alTail(r1))))))
			tail := alTail(alTail(alTail(alTail(alTail(alTail(r1))))))
			return xaBeX64SpThreadDiamond(
				tail,
				ltM,
				nextLbl,
				alDel(insM, nth(1, ins)),
				alCons([]any{0, nlbl}, alCons(i6, alCons(i5, alCons(i4, alCons(i3, alCons(i2, alCons(i1, alCons(ins, acc)))))))),
			)
		} else if ((op == 1) &&
			pairp(r1) &&
			(alHead(alHead(r1)) == 24) &&
			(alHead(alTail(alHead(r1))) == alHead(alTail(ins))) &&
			pairp(alTail(r1)) &&
			(alHead(alHead(alTail(r1))) == 31) &&
			(alHead(alTail(alHead(alTail(r1)))) == alHead(alTail(ins))) &&
			pairp(alTail(alTail(r1))) &&
			(alHead(alHead(alTail(alTail(r1)))) == 3) &&
			(nth(1, alHead(alTail(alTail(r1)))) == 5) &&
			(nth(3, alHead(alTail(alTail(r1)))) == nth(2, alHead(r1))) &&
			pairp(alTail(alTail(alTail(r1)))) &&
			(alHead(alHead(alTail(alTail(alTail(r1))))) == 10) &&
			(alHead(alTail(alHead(alTail(alTail(alTail(r1)))))) == alHead(alTail(ins))) &&
			pairp(alTail(alTail(alTail(alTail(r1))))) &&
			((alHead(alHead(alTail(alTail(alTail(alTail(r1)))))) == 5) ||
				(alHead(alHead(alTail(alTail(alTail(alTail(r1)))))) == 6)) &&
			alEqual(alHead(alTail(alHead(alTail(alTail(alTail(alTail(r1))))))), "l")) {
			a := nth(2, ins)
			b := nth(2, alHead(r1))
			m := nth(2, alHead(alTail(r1)))
			off := nth(2, alHead(alTail(alTail(r1))))
			k := nth(2, alHead(alTail(alTail(alTail(r1)))))
			jcc := alHead(alTail(alTail(alTail(alTail(r1)))))
			ljoin := nth(2, jcc)
			jt := func() any {
				if ((!(a == b)) &&
					(!(a == alHead(alTail(ins)))) &&
					(!(b == alHead(alTail(ins)))) &&
					(!(a == 5)) &&
					(!(b == 5)) &&
					(!(alHas(insM, ljoin))) &&
					alHas(ltM, ljoin) &&
					alTruthy(xaBeX64SpLblAheadP(ljoin, alTail(alTail(alTail(alTail(alTail(r1)))))))) {
					return alGet(ltM, ljoin)
				} else {
					return nil
				}
			}()
			if (pairp(jt) &&
				pairp(alTail(jt)) &&
				pairp(alTail(alTail(jt))) &&
				pairp(alTail(alTail(alTail(jt)))) &&
				pairp(alTail(alTail(alTail(alTail(jt))))) &&
				pairp(alTail(alTail(alTail(alTail(alTail(jt)))))) &&
				alTruthy(func() any {
					t1 := alHead(jt)
					t2 := alHead(alTail(jt))
					t3 := alHead(alTail(alTail(jt)))
					t4 := alHead(alTail(alTail(alTail(jt))))
					t5 := alHead(alTail(alTail(alTail(alTail(jt)))))
					t6 := alHead(alTail(alTail(alTail(alTail(alTail(jt))))))
					after := alTail(alTail(alTail(alTail(alTail(alTail(jt))))))
					return alAnd(
						(alHead(t1) == 1),
						func() any {
							return alAnd(
								(nth(2, t1) == a),
								func() any {
									return alAnd(
										(alHead(t2) == 2),
										func() any {
											return alAnd(
												(nth(2, t2) == 5),
												func() any {
													return alAnd(
														(nth(3, t2) == off),
														func() any {
															return alAnd(
																(!(alHead(alTail(t2)) == alHead(alTail(t1)))),
																func() any {
																	return alAnd(
																		(alHead(t3) == 24),
																		func() any {
																			return alAnd(
																				(alHead(alTail(t3)) == alHead(alTail(t1))),
																				func() any {
																					return alAnd(
																						(nth(2, t3) == alHead(alTail(t2))),
																						func() any {
																							return alAnd(
																								(alHead(t4) == 31),
																								func() any {
																									return alAnd(
																										(alHead(alTail(t4)) == alHead(alTail(t1))),
																										func() any {
																											return alAnd(
																												alEqual(nth(2, t4), m),
																												func() any {
																													return alAnd(
																														(alHead(t5) == 10),
																														func() any {
																															return alAnd(
																																(alHead(alTail(t5)) == alHead(alTail(t1))),
																																func() any {
																																	return alAnd(
																																		alEqual(nth(2, t5), k),
																																		func() any {
																																			return alAnd(
																																				((alHead(t6) == 5) || (alHead(t6) == 6)),
																																				func() any {
																																					return alAnd(
																																						alEqual(alHead(alTail(t6)), "ge"),
																																						func() any {
																																							return alAnd(
																																								xaBeX64PpOverwritesSoonP(alHead(alTail(t1)), after, ltM, 16),
																																								func() any {
																																									return alAnd(
																																										xaBeX64PpOverwritesSoonP(alHead(alTail(t2)), after, ltM, 16),
																																										func() any {
																																											return xaBeX64PpFlagsDeadP(after, 16)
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
						},
					)
				}())) {
				nlbl := nextLbl
				return xaBeX64SpThreadDiamond(
					alTail(alTail(alTail(alTail(alTail(r1))))),
					ltM,
					alWrap((nextLbl + 1)),
					alPut(insM, ljoin, nlbl),
					alCons([]any{alHead(jcc), "l", nlbl}, alCons(alHead(alTail(alTail(alTail(r1)))), alCons(alHead(alTail(alTail(r1))), alCons(alHead(alTail(r1)), alCons(alHead(r1), alCons(ins, acc)))))),
				)
			} else {
				return xaBeX64SpThreadDiamond(r1, ltM, nextLbl, insM, alCons(ins, acc))
			}
		} else {
			return xaBeX64SpThreadDiamond(r1, ltM, nextLbl, insM, alCons(ins, acc))
		}
	}
}

// Exact CFG BFS proving GPR `r` is never read before being overwritten or returned from index `start` in `v`.
// Fails closed on indirect control flow (`op 59`/`60`), inline data (`46..49`), and non-scratch regs at `ret`.
// local
func xaBeX64SpRegDeadBfs(v any, n any, lblM any, r any, saveOffM any, work any, vis any) any {
	if (work == nil) {
		return true
	} else {
		i := alHead(work)
		rest := alTail(work)
		if ((i < 0) || (i >= n) || alHas(vis, i)) {
			return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis)
		} else {
			vis1 := alPut(vis, i, true)
			ins := alVecRef(v, i)
			op := alHead(ins)
			if ((op == 60) || (op == 59) || (op == 46) || (op == 47) || (op == 48) || (op == 49)) {
				return nil
			} else if (op == 21) {
				if ((r == 10) || (r == 11)) {
					return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1)
				} else {
					return nil
				}
			} else if (((op == 7) || (op == 8) || (op == 9)) && alTruthy(xaBeX64NoreturnRtP(nth(1, ins)))) {
				return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1)
			} else if ((op == 7) || (op == 8)) {
				tgt := func() any { if alHas(lblM, nth(1, ins)) { return alGet(lblM, nth(1, ins)) }; return -1 }()
				if (tgt < 0) {
					return nil
				} else {
					return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, alCons(tgt, rest), vis1)
				}
			} else if ((op == 5) || (op == 6)) {
				tgt := nth(2, ins)
				if alTruthy(xaBeX64NoreturnRtP(tgt)) {
					return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, alCons(alWrap((i + 1)), rest), vis1)
				} else if alHas(lblM, tgt) {
					return xaBeX64SpRegDeadBfs(
						v,
						n,
						lblM,
						r,
						saveOffM,
						alCons(alGet(lblM, tgt), alCons(alWrap((i + 1)), rest)),
						vis1,
					)
				} else {
					return nil
				}
			} else if (op == 9) {
				if ((r == 3) || (r == 12) || (r == 13) || (r == 14) || (r == 15)) {
					return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, alCons(alWrap((i + 1)), rest), vis1)
				} else {
					return nil
				}
			} else if (((op == 1) || (op == 2) || (op == 14) || (op == 38) || (op == 135) || (op == 143)) &&
				(alHead(alTail(ins)) == r) &&
				(!(nth(2, ins) == r))) {
				return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1)
			} else if (((op == 40) || (op == 42) || (op == 44) || (op == 120) || (op == 148) || (op == 187)) &&
				(alHead(alTail(ins)) == r) &&
				(!(nth(2, ins) == r)) &&
				(!(nth(3, ins) == r))) {
				return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1)
			} else if ((op == 4) && (alHead(alTail(ins)) == r)) {
				return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1)
			} else if (((op == 27) || (op == 163)) && (alHead(alTail(ins)) == r) && (nth(2, ins) == r)) {
				return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, rest, vis1)
			} else if (alEqual(ins, []any{1, 4, 5}) || alEqual(ins, []any{19, 5})) {
				return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, alCons(alWrap((i + 1)), rest), vis1)
			} else if (!((xaBeX64CrfInsCsMask(ins) & alWrap(alShl(1, r))) == 0)) {
				return nil
			} else {
				return xaBeX64SpRegDeadBfs(v, n, lblM, r, saveOffM, alCons(alWrap((i + 1)), rest), vis1)
			}
		}
	}
}

// Fold `(148 r B X 0 D1) (142 r 0 0) (11 X D2) (163 c c) (148 r X B 0 0) (136 r 0 c)` into `(136 r (D2-D1) c)`
// using exact CFG deadness for callee-saved `X`, plus local duplicate `[rbp+off]` reload and `add+lea` folding.
// Clause (b) requires non-nil `bad-m` (proving zero `rbp`/`rsp` escapes) and `off` absent from `bad-m`.
// local
func xaBeX64SpPostPolish(v any, i any, n any, lblM any, ltM any, badM any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := alVecRef(v, i)
		op := alHead(ins)
		if ((op == 148) &&
			(nth(4, ins) == 0) &&
			(alWrap((i + 5)) < n) &&
			alTruthy(func() any {
				r := alHead(alTail(ins))
				b := nth(2, ins)
				x := nth(3, ins)
				d1 := nth(5, ins)
				st1 := alVecRef(v, alWrap((i + 1)))
				addi := alVecRef(v, alWrap((i + 2)))
				zro := alVecRef(v, alWrap((i + 3)))
				lea2 := alVecRef(v, alWrap((i + 4)))
				st2 := alVecRef(v, alWrap((i + 5)))
				return alAnd(
					(alHead(st1) == 142),
					func() any {
						return alAnd(
							(nth(1, st1) == r),
							func() any {
								return alAnd(
									alEqual(nth(2, st1), 0),
									func() any {
										return alAnd(
											(alHead(addi) == 11),
											func() any {
												return alAnd(
													(alHead(alTail(addi)) == x),
													func() any {
														return alAnd(
															(alHead(zro) == 163),
															func() any {
																return alAnd(
																	(alHead(alTail(zro)) == nth(2, zro)),
																	func() any {
																		return alAnd(
																			(!(alHead(alTail(zro)) == r)),
																			func() any {
																				return alAnd(
																					(alHead(lea2) == 148),
																					func() any {
																						return alAnd(
																							(alHead(alTail(lea2)) == r),
																							func() any {
																								return alAnd(
																									(nth(4, lea2) == 0),
																									func() any {
																										return alAnd(
																											alEqual(nth(5, lea2), 0),
																											func() any {
																												return alAnd(
																													(((nth(2, lea2) == x) && (nth(3, lea2) == b)) || ((nth(2, lea2) == b) && (nth(3, lea2) == x))),
																													func() any {
																														return alAnd(
																															(alHead(st2) == 136),
																															func() any {
																																return alAnd(
																																	(nth(1, st2) == r),
																																	func() any {
																																		return alAnd(
																																			alEqual(nth(2, st2), 0),
																																			func() any {
																																				return alAnd(
																																					(nth(3, st2) == alHead(alTail(zro))),
																																					func() any {
																																						return alAnd(
																																							(!(r == b)),
																																							func() any {
																																								return alAnd(
																																									(!(r == x)),
																																									func() any {
																																										return alAnd(
																																											((x == 3) || (x == 12) || (x == 13) || (x == 14) || (x == 15)),
																																											func() any {
																																												return alAnd(
																																													xaBeX64I32Fits((nth(2, addi) - d1)),
																																													func() any {
																																														return alAnd(
																																															xaBeX64SpRegDeadBfs(v, n, lblM, x, nil, []any{alWrap((i + 6))}, map[any]any{}),
																																															func() any {
																																																return xaBeX64PpFlagsDeadP(xaBeX64SpVecTail(v, alWrap((i + 6)), n, nil), 16)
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
											},
										)
									},
								)
							},
						)
					},
				)
			}())) {
			r := alHead(alTail(ins))
			d1 := nth(5, ins)
			st1 := alVecRef(v, alWrap((i + 1)))
			d2 := nth(2, alVecRef(v, alWrap((i + 2))))
			zro := alVecRef(v, alWrap((i + 3)))
			return xaBeX64SpPostPolish(
				v,
				alWrap((i + 6)),
				n,
				lblM,
				ltM,
				badM,
				alCons([]any{136, r, (d2 - d1), alHead(alTail(zro))}, alCons(zro, alCons(st1, alCons(ins, acc)))),
			)
		} else if ((!(badM == nil)) &&
			(op == 2) &&
			(nth(2, ins) == 5) &&
			(alWrap((i + 5)) < n) &&
			alTruthy(func() any {
				d := alHead(alTail(ins))
				off := nth(3, ins)
				i1 := alVecRef(v, alWrap((i + 1)))
				i2 := alVecRef(v, alWrap((i + 2)))
				i3 := alVecRef(v, alWrap((i + 3)))
				i4 := alVecRef(v, alWrap((i + 4)))
				i5 := alVecRef(v, alWrap((i + 5)))
				return alAnd(
					(!(alHas(badM, off))),
					func() any {
						return alAnd(
							(!(d == 11)),
							func() any {
								return alAnd(
									(!(d == 4)),
									func() any {
										return alAnd(
											(!(d == 5)),
											func() any {
												return alAnd(
													(alHead(i1) == 31),
													func() any {
														return alAnd(
															(alHead(alTail(i1)) == d),
															func() any {
																return alAnd(
																	(alHead(i2) == 2),
																	func() any {
																		return alAnd(
																			(nth(2, i2) == 5),
																			func() any {
																				return alAnd(
																					(!(alHead(alTail(i2)) == d)),
																					func() any {
																						return alAnd(
																							(!(alHead(alTail(i2)) == 11)),
																							func() any {
																								return alAnd(
																									(alHead(i3) == 148),
																									func() any {
																										return alAnd(
																											(alHead(alTail(i3)) == 11),
																											func() any {
																												return alAnd(
																													(nth(3, i3) == d),
																													func() any {
																														return alAnd(
																															(!(nth(2, i3) == d)),
																															func() any {
																																return alAnd(
																																	(!(nth(2, i3) == 4)),
																																	func() any {
																																		return alAnd(
																																			(!(nth(2, i3) == 5)),
																																			func() any {
																																				return alAnd(
																																					(!(nth(2, i3) == 11)),
																																					func() any {
																																						return alAnd(
																																							(alHead(i4) == 144),
																																							func() any {
																																								return alAnd(
																																									(nth(1, i4) == 11),
																																									func() any {
																																										return alAnd(
																																											(nth(3, i4) == alHead(alTail(i2))),
																																											func() any {
																																												return alAnd(
																																													alEqual(i5, ins),
																																													func() any {
																																														return xaBeX64PpFlagsDeadP(xaBeX64SpVecTail(v, alWrap((i + 6)), n, nil), 16)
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
									},
								)
							},
						)
					},
				)
			}())) {
			d := alHead(alTail(ins))
			i1 := alVecRef(v, alWrap((i + 1)))
			i2 := alVecRef(v, alWrap((i + 2)))
			i3 := alVecRef(v, alWrap((i + 3)))
			i4 := alVecRef(v, alWrap((i + 4)))
			return xaBeX64SpPostPolish(
				v,
				alWrap((i + 6)),
				n,
				lblM,
				ltM,
				badM,
				alCons(i4, alCons([]any{148, 11, nth(2, i3), 11, nth(4, i3), nth(5, i3)}, alCons(i2, alCons([]any{31, 11, nth(2, i1)}, alCons([]any{1, 11, d}, alCons(ins, acc)))))),
			)
		} else if ((op == 11) &&
			(!(alHead(alTail(ins)) == 4)) &&
			(!(alHead(alTail(ins)) == 5)) &&
			(!(xaBeX64SpTryAddLeaFold(v, i, n, ltM) == nil))) {
			m := xaBeX64SpTryAddLeaFold(v, i, n, ltM)
			return xaBeX64SpPostPolish(v, alTail(m), n, lblM, ltM, badM, append(alHead(m), acc))
		} else {
			return xaBeX64SpPostPolish(v, alWrap((i + 1)), n, lblM, ltM, badM, alCons(ins, acc))
		}
	}
}

// Scan up to 5 `r`-free ops after `(11 r imm1)` for `(148 r b r 0 imm2)` (folding `imm1` into the `lea` disp).
// local
func xaBeX64SpTryAddLeaFold(v any, i any, n any, ltM any) any {
	ins := alVecRef(v, i)
	r := alHead(alTail(ins))
	imm1 := nth(2, ins)
	if (!(alTruthy(xaBeX64PpFlagsDeadP(xaBeX64SpVecTail(v, alWrap((i + 1)), n, nil), 16)))) {
		return nil
	} else {
		return xaBeX64SpScanAddLea(v, alWrap((i + 1)), n, r, imm1, ltM, 5, nil)
	}
}

// Helper walk for `xa-be-x64-sp-try-add-lea-fold`.
// local
func xaBeX64SpScanAddLea(v any, j any, n any, r any, imm1 any, ltM any, fuel int64, acc any) any {
	if ((j >= n) || (fuel <= 0)) {
		return nil
	} else {
		ins := alVecRef(v, j)
		op := alHead(ins)
		if ((op == 148) &&
			(alHead(alTail(ins)) == r) &&
			(nth(4, ins) == 0) &&
			(((nth(3, ins) == r) && (!(nth(2, ins) == r))) || ((nth(2, ins) == r) && (!(nth(3, ins) == r)))) &&
			alTruthy(func() any {
				b := func() any { if (nth(3, ins) == r) { return nth(2, ins) }; return nth(3, ins) }()
				d2 := (imm1 + nth(5, ins))
				return alAnd(xaBeX64I32Fits(d2), func() any { return (!((b == 5) && (d2 < 0))) })
			}())) {
			b := func() any { if (nth(3, ins) == r) { return nth(2, ins) }; return nth(3, ins) }()
			return alCons(alCons([]any{148, r, b, r, 0, (imm1 + nth(5, ins))}, acc), alWrap((j + 1)))
		} else if (((op == 4) || (op == 10) || (op == 11) || (op == 12)) && (!(alHead(alTail(ins)) == r))) {
			return xaBeX64SpScanAddLea(v, alWrap((j + 1)), n, r, imm1, ltM, alWrap((fuel - 1)), alCons(ins, acc))
		} else if ((op == 22) && (!(alHead(alTail(ins)) == r)) && (!(nth(2, ins) == r))) {
			return xaBeX64SpScanAddLea(v, alWrap((j + 1)), n, r, imm1, ltM, alWrap((fuel - 1)), alCons(ins, acc))
		} else if (((op == 5) || (op == 6)) && alTruthy(xaBeX64SpTrapLblP(nth(2, ins), ltM))) {
			return xaBeX64SpScanAddLea(v, alWrap((j + 1)), n, r, imm1, ltM, alWrap((fuel - 1)), alCons(ins, acc))
		} else {
			return nil
		}
	}
}

// Framed `no-tc`+`noguard` spill optimization: base-add remat/fold, free NHR cs promotion, redundant diamond threading,
// entry-dominated alignment-check elision, and post-polish (dead-cs lea-delta, dup-reload, add+lea).
// Fails closed if `ir` contains any indirect register jump (`op 60`).
func xaBeX64FramedRawOpt(ir any, allowP any) any {
	if ((ir == nil) || (!alTruthy(allowP)) || alTruthy(xaBeX64ExtHasIndirectP(ir))) {
		return ir
	} else {
		ir1 := xaBeX64RematAddSpills(ir)
		ir2 := xaBeX64PromoteOneSpill(ir1)
		ir3 := xaBeX64DropEntryDomTests(ir2)
		lt := xaBeX64PpLblTails(ir3, map[any]any{})
		mx := alWrap((xaBeX64SpMaxLbl(ir3, 100000) + 1))
		ir4 := xaBeX64SpThreadDiamond(ir3, lt, mx, map[any]any{}, nil)
		sp4 := xaBeX64FcsSplitPro(ir4, nil)
		sc4 := func() any { if (sp4 == nil) { return nil }; return xaBeX64SpScanRbp(nth(2, sp4), map[any]any{}, map[any]any{}) }()
		bad4 := func() any { if (sc4 == nil) { return nil }; return alHead(sc4) }()
		ix := xaBeX64SpIndexIr(ir4, 0, map[any]any{}, nil)
		lt4 := xaBeX64PpLblTails(ir4, map[any]any{})
		return xaBeX64SpPostPolish(alHead(ix), 0, alLen(alHead(ix)), alTail(ix), lt4, bad4, nil)
	}
}

// Fold `(23 d s)` (`add d, s`) into a directly following `[d+disp]` load or store as a scale-1 SIB op when `d` and flags die.
func xaBeX64LvFoldAddSib(d any, s any, o0 any, l0 any) any {
	if ((d == 4) || (d == 5) || (s == 4) || (s == 5) || (!((l0 & 65536) == 0))) {
		return nil
	} else {
		op0 := alHead(o0)
		dDead := ((l0 & alWrap(alShl(1, d))) == 0)
		if (((op0 == 11) || (op0 == 12)) &&
			(nth(1, o0) == d) &&
			alTruthy(func() any {
				dp := func() any { if (op0 == 11) { return nth(2, o0) }; return alWrap((0 - nth(2, o0))) }()
				return xaBeX64I32Fits(dp)
			}())) {
			return []any{
				148,
				d,
				d,
				s,
				0,
				func() any { if (op0 == 11) { return nth(2, o0) }; return alWrap((0 - nth(2, o0))) }(),
			}
		} else if ((op0 == 14) &&
			(nth(2, o0) == d) &&
			((nth(1, o0) == d) || alTruthy(dDead)) &&
			(!(nth(1, o0) == 4)) &&
			(!(nth(1, o0) == 5)) &&
			alTruthy(xaBeX64I32Fits(nth(3, o0)))) {
			return []any{148, nth(1, o0), d, s, 0, nth(3, o0)}
		} else if (((op0 == 2) || (op0 == 38)) &&
			(nth(2, o0) == d) &&
			((nth(1, o0) == d) || alTruthy(dDead)) &&
			alTruthy(xaBeX64I32Fits(nth(3, o0)))) {
			nop := func() any { if (op0 == 2) { return 187 }; return 40 }()
			dp := nth(3, o0)
			if (dp == 0) {
				return []any{nop, nth(1, o0), d, s}
			} else {
				return []any{nop, nth(1, o0), d, s, dp}
			}
		} else if (((op0 == 3) || (op0 == 39)) &&
			(nth(1, o0) == d) &&
			alTruthy(dDead) &&
			(!(nth(3, o0) == d)) &&
			alTruthy(xaBeX64I32Fits(nth(2, o0)))) {
			nop := func() any { if (op0 == 3) { return 188 }; return 41 }()
			dp := nth(2, o0)
			if (dp == 0) {
				return []any{nop, d, s, nth(3, o0)}
			} else {
				return []any{nop, d, s, nth(3, o0), dp}
			}
		} else {
			return nil
		}
	}
}

// Fold `(34 a k)` (k in 1..3) into following `(23 d b)`, `(148 d b i 0 disp)`, or (k=3) `(187/188)` scaled SIB op.
func xaBeX64LvFoldShlAdd(a any, k any, o0 any, l0 any) any {
	if ((!numberp(k)) || (k < 1) || (k > 3) || (a == 4) || (a == 5) || (!((l0 & 65536) == 0))) {
		return nil
	} else {
		op0 := alHead(o0)
		ad := ((l0 & alWrap(alShl(1, a))) == 0)
		if (op0 == 23) {
			d := nth(1, o0)
			b := nth(2, o0)
			if ((d == 4) || (d == 5) || (b == 4) || (b == 5) || (d == b)) {
				return nil
			} else if (d == a) {
				return []any{148, a, b, a, k, 0}
			} else if ((b == a) && alTruthy(ad)) {
				return []any{148, d, d, a, k, 0}
			} else {
				return nil
			}
		} else if ((op0 == 148) && (nth(4, o0) == 0) && ((nth(1, o0) == a) || alTruthy(ad))) {
			b := nth(2, o0)
			ix := nth(3, o0)
			other := func() any {
				if ((ix == a) && (!(b == a))) {
					return b
				} else if ((b == a) && (!(ix == a))) {
					return ix
				} else {
					return -1
				}
			}()
			if ((other < 0) || (other == 5)) {
				return nil
			} else {
				return []any{148, nth(1, o0), other, a, k, nth(5, o0)}
			}
		} else if ((k == 3) && (op0 == 187) && ((nth(1, o0) == a) || alTruthy(ad))) {
			b := nth(2, o0)
			ix := nth(3, o0)
			dp := xaIdxDisp(o0)
			other := func() any {
				if ((ix == a) && (!(b == a))) {
					return b
				} else if ((b == a) && (!(ix == a))) {
					return ix
				} else {
					return -1
				}
			}()
			if ((other < 0) || (other == 5)) {
				return nil
			} else if (dp == 0) {
				return []any{44, nth(1, o0), other, a}
			} else {
				return []any{44, nth(1, o0), other, a, dp}
			}
		} else if ((k == 3) && (op0 == 188) && alTruthy(ad) && (!(nth(3, o0) == a))) {
			b := nth(1, o0)
			ix := nth(2, o0)
			dp := xaIdxDisp(o0)
			other := func() any {
				if ((ix == a) && (!(b == a))) {
					return b
				} else if ((b == a) && (!(ix == a))) {
					return ix
				} else {
					return -1
				}
			}()
			if ((other < 0) || (other == 5)) {
				return nil
			} else if (dp == 0) {
				return []any{45, other, a, nth(3, o0)}
			} else {
				return []any{45, other, a, nth(3, o0), dp}
			}
		} else {
			return nil
		}
	}
}

// Fold `(148 d b idx sc disp1)` into a directly following displacement add/lea or matching-scale SIB load/store.
func xaBeX64LvFoldLeasib(ins any, o0 any, l0 any) any {
	d := nth(1, ins)
	b := nth(2, ins)
	ix := nth(3, ins)
	sc := nth(4, ins)
	dp1 := nth(5, ins)
	op0 := alHead(o0)
	dDead := ((l0 & alWrap(alShl(1, d))) == 0)
	if ((b == 5) || (ix == 4) || (ix == 5)) {
		return nil
	} else if (((op0 == 11) || (op0 == 12)) && (nth(1, o0) == d) && ((l0 & 65536) == 0)) {
		sum := (dp1 + func() any { if (op0 == 11) { return nth(2, o0) }; return alWrap((0 - nth(2, o0))) }())
		if alTruthy(xaBeX64I32Fits(sum)) {
			return []any{148, d, b, ix, sc, sum}
		} else {
			return nil
		}
	} else if ((op0 == 14) &&
		(nth(2, o0) == d) &&
		((nth(1, o0) == d) || alTruthy(dDead)) &&
		(!(nth(1, o0) == 4)) &&
		(!(nth(1, o0) == 5)) &&
		alTruthy(xaBeX64I32Fits((dp1 + nth(3, o0))))) {
		return []any{148, nth(1, o0), b, ix, sc, (dp1 + nth(3, o0))}
	} else if (((op0 == 2) || (op0 == 38) || (op0 == 135)) &&
		(nth(2, o0) == d) &&
		((nth(1, o0) == d) || alTruthy(dDead)) &&
		alTruthy(xaBeX64I32Fits((dp1 + nth(3, o0))))) {
		sum := (dp1 + nth(3, o0))
		nop := func() any {
			if ((op0 == 2) && (sc == 3)) {
				return 44
			} else if ((op0 == 2) && (sc == 0)) {
				return 187
			} else if ((op0 == 38) && (sc == 0)) {
				return 40
			} else if ((op0 == 135) && (sc == 2)) {
				return 42
			} else {
				return 0
			}
		}()
		if (nop == 0) {
			return nil
		} else if (sum == 0) {
			return []any{nop, nth(1, o0), b, ix}
		} else {
			return []any{nop, nth(1, o0), b, ix, sum}
		}
	} else if (((op0 == 3) || (op0 == 39) || (op0 == 136)) &&
		(nth(1, o0) == d) &&
		alTruthy(dDead) &&
		(!(nth(3, o0) == d)) &&
		alTruthy(xaBeX64I32Fits((dp1 + nth(2, o0))))) {
		sum := (dp1 + nth(2, o0))
		nop := func() any {
			if ((op0 == 3) && (sc == 3)) {
				return 45
			} else if ((op0 == 3) && (sc == 0)) {
				return 188
			} else if ((op0 == 39) && (sc == 0)) {
				return 41
			} else if ((op0 == 136) && (sc == 2)) {
				return 43
			} else {
				return 0
			}
		}()
		if (nop == 0) {
			return nil
		} else if (sum == 0) {
			return []any{nop, b, ix, nth(3, o0)}
		} else {
			return []any{nop, b, ix, nth(3, o0), sum}
		}
	} else {
		return nil
	}
}

// Match 1..2 consecutive integer `jcc` ops whose targets keep `r` dead for `shl`+`cmp` chain elision.
// local
func xaBeX64LvShlCmpJccs(r any, xs any, ls any, lblToBid any, liveInM any, jn any, acc any) any {
	if ((jn > 0) &&
		pairp(xs) &&
		alTruthy(func() any {
			x := alHead(xs)
			return alAnd(
				((alHead(x) == 5) || (alHead(x) == 6)),
				func() any {
					return alAnd(
						xaBeX64InvertibleCcP(nth(1, x)),
						func() any {
							return func() any {
								tin := xaBeX64LvTgtIn(nth(2, x), lblToBid, liveInM)
								return ((tin >= 0) && ((tin & alWrap(alShl(1, r))) == 0))
							}()
						},
					)
				},
			)
		}())) {
		return xaBeX64LvShlCmpJccs(
			r,
			alTail(xs),
			alTail(ls),
			lblToBid,
			liveInM,
			alWrap((jn - 1)),
			alCons(alHead(xs), acc),
		)
	} else {
		return []any{acc, xs, ls}
	}
}

// Match 1..8 `(10 r K_i)` + `jcc` comparisons right after zero-extended load + `shl r, k` (k in 1..3) with `r` dead at
// every exit, returning `(list rev-rewritten live-after tail-out tail-lives)` or nil.
func xaBeX64LvShlCmpChain(r any, k any, mask any, xs any, ls any, lblToBid any, liveInM any, n any, acc any) any {
	if ((n <= 0) || (xs == nil)) {
		return nil
	} else {
		x := alHead(xs)
		lx := alHead(ls)
		if ((alHead(x) == 10) &&
			(nth(1, x) == r) &&
			alTruthy(func() any {
				imm := nth(2, x)
				return (numberp(imm) && (imm >= 0) && ((imm & mask) == 0))
			}())) {
			ncmp := []any{10, r, alShr(nth(2, x), k)}
			if ((lx & alWrap(alShl(1, r))) == 0) {
				if ((alTail(xs) == nil) ||
					(!((alHead(alHead(alTail(xs))) == 5) || (alHead(alHead(alTail(xs))) == 6))) ||
					alTruthy(xaBeX64InvertibleCcP(nth(1, alHead(alTail(xs)))))) {
					return []any{alCons(ncmp, acc), lx, alTail(xs), alTail(ls)}
				} else {
					return nil
				}
			} else {
				jr := xaBeX64LvShlCmpJccs(r, alTail(xs), alTail(ls), lblToBid, liveInM, 2, alCons(ncmp, acc))
				if alEq(nth(1, jr), alTail(xs)) {
					return nil
				} else {
					return xaBeX64LvShlCmpChain(
						r,
						k,
						mask,
						nth(1, jr),
						nth(2, jr),
						lblToBid,
						liveInM,
						alWrap((n - 1)),
						nth(0, jr),
					)
				}
			}
		} else {
			return nil
		}
	}
}

