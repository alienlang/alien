// [Alien pure view (go) | 294 fns, 0 structs | 0 effectful]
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

// Integer key of instruction `i` of block `b` in the per-function action maps.
func xaAirSroaKey(b any, i any) any {
	return alWrap((alWrap((b * 1048576)) + i))
}

// Variable name of a `(var name)` operand, or nil for any other operand.
func xaAirSroaVname(op any) any {
	if (pairp(op) && alEq(alHead(op), alSym("var"))) {
		return nth(1, op)
	} else {
		return nil
	}
}

// Fixnum payload of an `(imm-i k)` operand, or nil (also for a 64-bit literal outside the fixnum range, so constant
// folding never feeds a BigInt to the `fx*` ops).
func xaAirSroaImmInt(op any) any {
	if (pairp(op) &&
		alEq(alHead(op), alSym("imm-i")) &&
		numberp(nth(1, op)) &&
		(!(f64p(nth(1, op)))) &&
		alTruthy(xaAirLFixnumFits(nth(1, op)))) {
		return nth(1, op)
	} else {
		return nil
	}
}

// Type string of an `(imm-type T)` operand, or nil.
func xaAirSroaImmType(op any) any {
	if (pairp(op) && alEq(alHead(op), alSym("imm-type"))) {
		return alStr(nth(1, op))
	} else {
		return nil
	}
}

// Single destination name of an instruction, or nil when it has none or several.
func xaAirSroaDst1(ins any) any {
	dsts := xaAirInstDsts(ins)
	if (pairp(dsts) && (alTail(dsts) == nil)) {
		return xaAirVDstName(alHead(dsts))
	} else {
		return nil
	}
}

// True when a field operand of AIR type `ty` can stand in for a read: a variable, or an immediate one instruction
// rematerializes (`h.const` for `val`, `l.add k 0` for `i64`).
func xaAirSroaOpOkP(op any, ty any) any {
	tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
	if alEq(tag, alSym("var")) {
		return true
	} else if alEqual(ty, "i64") {
		return alEq(tag, alSym("imm-i"))
	} else if alEqual(ty, "val") {
		return (alEq(tag, alSym("imm-i")) ||
			alEq(tag, alSym("imm-nil")) ||
			alEq(tag, alSym("imm-t")) ||
			alEq(tag, alSym("imm-sym")))
	} else {
		return nil
	}
}

// Root record of one candidate: (kind tag hdr slots elems ptr def-key del-keys). `slots` maps a tagged byte offset to
// `(type . operand)`, `elems` holds the pair fields `(car cdr)`, `ptr` names the raw allocation (or nil), `def-key`
// keys the defining instruction and `del-keys` the allocation and its initializing stores.
func xaAirSroaMkRoot(kind any, tag any, hdr any, slots any, elems any, ptr any, defKey any, delKeys any) any {
	return []any{kind, tag, hdr, slots, elems, ptr, defKey, delKeys}
}

// Kind name of a root record.
func xaAirSroaRKind(r any) any {
	return nth(0, r)
}

// Pointer tag of a root record.
func xaAirSroaRTag(r any) any {
	return nth(1, r)
}

// Header word of a root record (nil for a pair).
func xaAirSroaRHdr(r any) any {
	return nth(2, r)
}

// Tagged-offset slot map of a root record.
func xaAirSroaRSlots(r any) any {
	return nth(3, r)
}

// Pair fields `(car cdr)` of a root record.
func xaAirSroaRElems(r any) any {
	return nth(4, r)
}

// Header kind name of a scalar-replaceable raw allocation (raw i64/f64 struct or boxed vector), or nil.
func xaAirSroaHdrKind(hdr any) any {
	k := (hdr & 255)
	if (k == 152) {
		return "raw-i64-struct"
	} else if (k == 120) {
		return "raw-f64-struct"
	} else if (k == 104) {
		return "vec"
	} else {
		return nil
	}
}

// Static result of an `h.is` / `h.check` kind test on a root ('yes, 'no, or nil when undecided), evaluated exactly as
// H-to-L lowers the test (`xa-air-h2l-kind-spec`): a pair has pointer tag 1, every other root pointer tag 5 and the
// header subtag of its kind (so `vec` also holds for a raw struct), and a fresh record is never nil or a number.
func xaAirSroaKindTest(r any, k any) any {
	spec := xaAirH2lKindSpec(k)
	tag := xaAirSroaRTag(r)
	hdr := xaAirSroaRHdr(r)
	sub := func() any { if (hdr == nil) { return nil }; return (hdr & 248) }()
	if (spec == nil) {
		return nil
	} else if alEq(alHead(spec), alSym("word")) {
		return alSym("no")
	} else if alEq(alHead(spec), alSym("tag")) {
		if alEqual(alTail(spec), tag) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(alHead(spec), alSym("subtags")) {
		if (alEqual(tag, 5) && (!(sub == nil)) && alTruthy(xaAirSroaIntInP(sub, alTail(spec)))) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else if alEq(alHead(spec), alSym("number")) {
		return alSym("no")
	} else if alEq(alHead(spec), alSym("list")) {
		if alEqual(tag, 1) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else {
		return nil
	}
}

// Static truth of an `h.refine` / `h.check` fact on a root: kind and pointer-tag facts are decided, any other fact is not.
func xaAirSroaFactTest(r any, f any) any {
	if (pairp(f) && alEqual(alHead(f), "kind")) {
		return xaAirSroaKindTest(r, nth(1, f))
	} else if (pairp(f) && alEqual(alHead(f), "tag")) {
		if alEqual(nth(1, f), xaAirSroaRTag(r)) {
			return alSym("yes")
		} else {
			return alSym("no")
		}
	} else {
		return nil
	}
}

// Adds one to `cnt[name]` for each `(var name)` of `ops` (block-reference arguments included) that `keys` holds.
func xaAirSroaCountRefs(ops any, keys any, cnt any) any {
	if (ops == nil) {
		return cnt
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("var")) {
			nm := nth(1, op)
			c := alGet(cnt, nm)
			return xaAirSroaCountRefs(
				alTail(ops),
				keys,
				func() any { if alHas(keys, nm) { return alPut(cnt, nm, alWrap((func() any { if (c == nil) { return 0 }; return c }() + 1))) }; return cnt }(),
			)
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaCountRefs(xaAppendFast(nth(2, op), alTail(ops)), keys, cnt)
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaCountRefs(alCons(nth(2, op), alTail(ops)), keys, cnt)
		} else {
			return xaAirSroaCountRefs(alTail(ops), keys, cnt)
		}
	}
}

// Pass A over one block: indexes `l.alloc` results as `name -> (blk idx size hdr)`.
func xaAirSroaScanAllocs(insts any, i any, n any, b any, allocs any) any {
	if (i >= n) {
		return allocs
	} else {
		ins := alVecRef(insts, i)
		args := xaAirInstArgs(ins)
		d0 := xaAirSroaDst1(ins)
		ok := ((!(d0 == nil)) &&
			alEqual(alStr(xaAirInstOp(ins)), "l.alloc") &&
			(xaListLen(args) == 2) &&
			(!(xaAirSroaImmInt(nth(0, args)) == nil)) &&
			(!(xaAirSroaImmInt(nth(1, args)) == nil)))
		return xaAirSroaScanAllocs(
			insts,
			alWrap((i + 1)),
			n,
			b,
			func() any { if alTruthy(ok) { return alPut(allocs, d0, []any{b, i, xaAirSroaImmInt(nth(0, args)), xaAirSroaImmInt(nth(1, args))}) }; return allocs }(),
		)
	}
}

// Pass B over one block: for every `l.alloc` pointer, records its `l.store`s `(b i type off val)` and `l.tag`s
// `(b i dst tag)` and counts every reference. Returns `(stores tags refs)`.
func xaAirSroaScanPtrUses(insts any, i any, n any, b any, allocs any, st any) any {
	if (i >= n) {
		return st
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		p := func() any { if pairp(args) { return xaAirSroaVname(func() any { if alEqual(op, "l.tag") { return alHead(args) }; return nth(1, args) }()) }; return nil }()
		hit := ((!(p == nil)) && alHas(allocs, p))
		refs := xaAirSroaCountRefs(args, allocs, nth(2, st))
		stores := func() any {
			if (alTruthy(hit) &&
				alEqual(op, "l.store") &&
				(xaListLen(args) == 4) &&
				(!(xaAirSroaImmType(nth(0, args)) == nil)) &&
				(!(xaAirSroaImmInt(nth(2, args)) == nil))) {
				return alPut(nth(0, st), p, alCons([]any{b, i, xaAirSroaImmType(nth(0, args)), xaAirSroaImmInt(nth(2, args)), nth(3, args)}, alGet(nth(0, st), p)))
			} else {
				return nth(0, st)
			}
		}()
		tags := func() any {
			if (alTruthy(hit) &&
				alEqual(op, "l.tag") &&
				(xaListLen(args) == 2) &&
				(!(xaAirSroaDst1(ins) == nil)) &&
				(!(xaAirSroaImmInt(nth(1, args)) == nil))) {
				return alPut(nth(1, st), p, alCons([]any{b, i, xaAirSroaDst1(ins), xaAirSroaImmInt(nth(1, args))}, alGet(nth(1, st), p)))
			} else {
				return nth(1, st)
			}
		}()
		return xaAirSroaScanPtrUses(insts, alWrap((i + 1)), n, b, allocs, []any{stores, tags, refs})
	}
}

// Folds a raw allocation's stores into a tagged-offset slot map plus the keys to delete, or nil when a store is not an
// 8-byte aligned in-bounds i64/val/f64 field write between the allocation `ai` and the tag `ti` of block `ab`, writes a
// slot twice, or stores a value no read can rematerialize.
func xaAirSroaStoreSlots(sts any, ab any, ai any, ti any, size any, tag any, slots any, dels any) any {
	if (sts == nil) {
		return alCons(slots, dels)
	} else {
		s := alHead(sts)
		ty := nth(2, s)
		off := nth(3, s)
		key := alWrap((off - tag))
		if ((nth(0, s) == ab) &&
			(nth(1, s) > ai) &&
			(nth(1, s) < ti) &&
			(alEqual(ty, "i64") || alEqual(ty, "val") || alEqual(ty, "f64")) &&
			(off >= 8) &&
			(alWrap((off + 8)) <= size) &&
			(alMod(off, 8) == 0) &&
			(!(alHas(slots, key))) &&
			alTruthy(xaAirSroaOpOkP(nth(4, s), ty))) {
			return xaAirSroaStoreSlots(
				alTail(sts),
				ab,
				ai,
				ti,
				size,
				tag,
				alPut(slots, key, alCons(ty, nth(4, s))),
				alCons(xaAirSroaKey(nth(0, s), nth(1, s)), dels),
			)
		} else {
			return nil
		}
	}
}

// Root record `(name . record)` of one tagged raw allocation, or nil when its tag, header, stores or reference count
// (every reference must be one of its own initializing stores or its single `l.tag`) disqualify it.
func xaAirSroaAllocRoot(p any, ainfo any, stores any, tags any, refs any) any {
	tg := alGet(tags, p)
	sts := alGet(stores, p)
	nref := alGet(refs, p)
	ab := nth(0, ainfo)
	ai := nth(1, ainfo)
	size := nth(2, ainfo)
	hdr := nth(3, ainfo)
	kind := xaAirSroaHdrKind(hdr)
	if (pairp(tg) &&
		(alTail(tg) == nil) &&
		(!(kind == nil)) &&
		(nth(3, alHead(tg)) == 5) &&
		(nth(0, alHead(tg)) == ab) &&
		(alWrap(alDiv(hdr, 256)) == size) &&
		(!(nref == nil)) &&
		(nref == alWrap((xaListLen(sts) + 1)))) {
		sr := xaAirSroaStoreSlots(sts, ab, ai, nth(1, alHead(tg)), size, 5, map[any]any{}, nil)
		if (sr == nil) {
			return nil
		} else {
			return alCons(nth(2, alHead(tg)), xaAirSroaMkRoot(
				kind,
				5,
				hdr,
				alHead(sr),
				nil,
				p,
				xaAirSroaKey(ab, nth(1, alHead(tg))),
				alCons(xaAirSroaKey(ab, ai), alTail(sr)),
			))
		}
	} else {
		return nil
	}
}

// Element slots of an `h.vec.new` root (element k at tagged offset 11+8k), or nil when an element cannot be read back.
func xaAirSroaVecSlots(args any, k any, slots any) any {
	if (args == nil) {
		return slots
	} else if (!(alTruthy(xaAirSroaOpOkP(alHead(args), "val")))) {
		return nil
	} else {
		return xaAirSroaVecSlots(
			alTail(args),
			alWrap((k + 1)),
			alPut(slots, alWrap((11 + alWrap((k * 8)))), alCons("val", alHead(args))),
		)
	}
}

// Root record of a fresh composite value instruction (`h.vec.new` boxed vector or `h.cons` pair), or nil.
func xaAirSroaValueRoot(op any, args any, key any) any {
	if (alEqual(op, "h.cons") &&
		(xaListLen(args) == 2) &&
		alTruthy(xaAirSroaOpOkP(nth(0, args), "val")) &&
		alTruthy(xaAirSroaOpOkP(nth(1, args), "val"))) {
		return xaAirSroaMkRoot("pair", 1, nil, map[any]any{}, args, nil, key, nil)
	} else if (alEqual(op, "h.vec.new") && pairp(args)) {
		n := xaListLen(args)
		slots := xaAirSroaVecSlots(args, 0, alPut(map[any]any{}, 3, alCons("i64", []any{alSym("imm-i"), n})))
		if (slots == nil) {
			return nil
		} else {
			return xaAirSroaMkRoot(
				"vec",
				5,
				alWrap((alWrap((alWrap((16 + alWrap((n * 8)))) * 256)) + 104)),
				slots,
				nil,
				nil,
				key,
				nil,
			)
		}
	} else {
		return nil
	}
}

// Pass C over one block: collects composite value roots, the `h.refine` / `h.check` forwarding pairs `(dst . src)` and
// `h.const` integer and symbol constants. Returns `(roots names fwds)`.
func xaAirSroaScanValues(insts any, i any, n any, b any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		d0 := xaAirSroaDst1(ins)
		r := func() any { if (d0 == nil) { return nil }; return xaAirSroaValueRoot(op, args, xaAirSroaKey(b, i)) }()
		src := func() any {
			if (d0 == nil) {
				return nil
			} else if alEqual(op, "h.refine") {
				return xaAirSroaVname(alHead(args))
			} else if alEqual(op, "h.check") {
				return xaAirSroaVname(nth(1, args))
			} else {
				return nil
			}
		}()
		return xaAirSroaScanValues(
			insts,
			alWrap((i + 1)),
			n,
			b,
			[]any{
				func() any { if (r == nil) { return nth(0, acc) }; return alPut(nth(0, acc), d0, r) }(),
				func() any { if (r == nil) { return nth(1, acc) }; return alCons(d0, nth(1, acc)) }(),
				func() any { if (src == nil) { return nth(2, acc) }; return alCons(alCons(d0, src), nth(2, acc)) }(),
			},
		)
	}
}

// Adds the raw allocation roots of `ps` (allocation pointer names) to `(roots names fwds)`.
func xaAirSroaAddAllocRoots(ps any, allocs any, st any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		pr := xaAirSroaAllocRoot(alHead(ps), alGet(allocs, alHead(ps)), nth(0, st), nth(1, st), nth(2, st))
		return xaAirSroaAddAllocRoots(
			alTail(ps),
			allocs,
			st,
			func() any { if (pr == nil) { return acc }; return []any{alPut(nth(0, acc), alHead(pr), alTail(pr)), alCons(alHead(pr), nth(1, acc)), nth(2, acc)} }(),
		)
	}
}

// Discovery pass C over all blocks: composite value roots and forwarding pairs. Returns `(roots names fwds)`.
func xaAirSroaValuesLoop(blocks any, b any, nb any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirSroaValuesLoop(
			blocks,
			alWrap((b + 1)),
			nb,
			xaAirSroaScanValues(insts, 0, alLen(insts), b, acc),
		)
	}
}

// Discovery pass B over all blocks (terminators included in the reference counts). Returns `(stores tags refs)`.
func xaAirSroaPtrLoop(blocks any, b any, nb any, allocs any, st any) any {
	if (b >= nb) {
		return st
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		st1 := xaAirSroaScanPtrUses(insts, 0, alLen(insts), b, allocs, st)
		refs := xaAirSroaCountRefs(xaAirTermArgs(xaAirBlkTerm(blk)), allocs, nth(2, st1))
		return xaAirSroaPtrLoop(blocks, alWrap((b + 1)), nb, allocs, []any{nth(0, st1), nth(1, st1), refs})
	}
}

// Collects the `l.alloc` pointers of all blocks as `name -> (blk idx size hdr)`.
func xaAirSroaAllocsLoop(blocks any, b any, nb any, allocs any) any {
	if (b >= nb) {
		return allocs
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirSroaAllocsLoop(
			blocks,
			alWrap((b + 1)),
			nb,
			xaAirSroaScanAllocs(insts, 0, alLen(insts), b, allocs),
		)
	}
}

// Runs candidate discovery over a function's blocks. Returns `(roots names fwds)`.
func xaAirSroaDiscover(blocks any, nb any) any {
	acc := xaAirSroaValuesLoop(blocks, 0, nb, []any{map[any]any{}, nil, nil})
	allocs := xaAirSroaAllocsLoop(blocks, 0, nb, map[any]any{})
	if (alLen(allocs) == 0) {
		return acc
	} else {
		st := xaAirSroaPtrLoop(blocks, 0, nb, allocs, []any{map[any]any{}, map[any]any{}, map[any]any{}})
		return xaAirSroaAddAllocRoots(mapKeys(nth(1, st)), allocs, st, acc)
	}
}

// Records every block-reference target of `ops` (and its argument list) into `inc` (name -> list of arg lists).
func xaAirSroaEdges(ops any, inc any) any {
	if (ops == nil) {
		return inc
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaEdges(alTail(ops), alPut(inc, nth(1, op), alCons(nth(2, op), alGet(inc, nth(1, op)))))
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaEdges(alCons(nth(2, op), alTail(ops)), inc)
		} else {
			return xaAirSroaEdges(alTail(ops), inc)
		}
	}
}

// Marks block-reference targets of instruction operands (handlers) as ineligible for parameter aliasing.
func xaAirSroaInstTargets(insts any, i any, n any, badt any) any {
	if (i >= n) {
		return badt
	} else {
		return xaAirSroaInstTargets(
			insts,
			alWrap((i + 1)),
			n,
			xaAirSroaMarkEdgeTargets(xaAirInstArgs(alVecRef(insts, i)), badt),
		)
	}
}

// Adds every block-reference target name of `ops` to the set `badt`.
func xaAirSroaMarkEdgeTargets(ops any, badt any) any {
	if (ops == nil) {
		return badt
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaMarkEdgeTargets(alTail(ops), alPut(badt, nth(1, op), true))
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaMarkEdgeTargets(alCons(nth(2, op), alTail(ops)), badt)
		} else {
			return xaAirSroaMarkEdgeTargets(alTail(ops), badt)
		}
	}
}

// Builds `(inc . badt)`: the terminator edges into each block and the blocks whose parameters may not alias (entry,
// handler blocks and instruction-level targets).
func xaAirSroaCfgLoop(blocks any, b any, nb any, inc any, badt any) any {
	if (b >= nb) {
		return alCons(inc, badt)
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		badt1 := func() any { if ((b == 0) || alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler"))) { return alPut(badt, xaAirBlkName(blk), true) }; return badt }()
		return xaAirSroaCfgLoop(
			blocks,
			alWrap((b + 1)),
			nb,
			xaAirSroaEdges(xaAirTermArgs(xaAirBlkTerm(blk)), inc),
			xaAirSroaInstTargets(insts, 0, alLen(insts), badt1),
		)
	}
}

// Forwards aliases through `h.refine` / `h.check` pairs. Returns `(alias . changed)`.
func xaAirSroaAliasFwds(fwds any, alias any, chg any) any {
	if (fwds == nil) {
		return alCons(alias, chg)
	} else {
		f := alHead(fwds)
		r := alGet(alias, alTail(f))
		if ((r == nil) || alHas(alias, alHead(f))) {
			return xaAirSroaAliasFwds(alTail(fwds), alias, chg)
		} else {
			return xaAirSroaAliasFwds(alTail(fwds), alPut(alias, alHead(f), r), true)
		}
	}
}

// Common root of argument `j` over every incoming argument list, or nil when one is missing or not an alias of it.
func xaAirSroaCommonRoot(arglists any, j any, alias any, root any) any {
	if (arglists == nil) {
		return root
	} else {
		nm := xaAirSroaVname(nth(j, alHead(arglists)))
		r := func() any { if (nm == nil) { return nil }; return alGet(alias, nm) }()
		if ((r == nil) || ((!(root == nil)) && (!(alEqual(r, root))))) {
			return nil
		} else {
			return xaAirSroaCommonRoot(alTail(arglists), j, alias, r)
		}
	}
}

// Aliases each parameter of one block whose incoming arguments all alias one root; records it in `pmap`
// (name -> (block . index)). Returns `(alias pmap changed)`.
func xaAirSroaAliasBparams(ps any, j any, bname any, arglists any, nps any, alias any, pmap any, chg any) any {
	if (ps == nil) {
		return []any{alias, pmap, chg}
	} else {
		nm := xaAirVParamName(alHead(ps))
		r := func() any { if (alHas(alias, nm) || (arglists == nil)) { return nil }; return xaAirSroaCommonRoot(arglists, j, alias, nil) }()
		lensOk := xaAirSroaArgLensP(arglists, nps)
		if ((!(r == nil)) && alTruthy(lensOk)) {
			return xaAirSroaAliasBparams(
				alTail(ps),
				alWrap((j + 1)),
				bname,
				arglists,
				nps,
				alPut(alias, nm, r),
				alPut(pmap, nm, alCons(bname, j)),
				true,
			)
		} else {
			return xaAirSroaAliasBparams(alTail(ps), alWrap((j + 1)), bname, arglists, nps, alias, pmap, chg)
		}
	}
}

// True when every incoming argument list has exactly `n` entries.
func xaAirSroaArgLensP(arglists any, n any) any {
	if (arglists == nil) {
		return true
	} else if (!(xaListLen(alHead(arglists)) == n)) {
		return nil
	} else {
		return xaAirSroaArgLensP(alTail(arglists), n)
	}
}

// One parameter-aliasing sweep over all eligible blocks. Returns `(alias pmap changed)`.
func xaAirSroaAliasBlocks(blocks any, b any, nb any, inc any, badt any, alias any, pmap any, chg any) any {
	if (b >= nb) {
		return []any{alias, pmap, chg}
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		ps := xaAirBlkParams(blk)
		if ((ps == nil) || alHas(badt, bname)) {
			return xaAirSroaAliasBlocks(blocks, alWrap((b + 1)), nb, inc, badt, alias, pmap, chg)
		} else {
			r := xaAirSroaAliasBparams(ps, 0, bname, alGet(inc, bname), xaListLen(ps), alias, pmap, chg)
			return xaAirSroaAliasBlocks(blocks, alWrap((b + 1)), nb, inc, badt, nth(0, r), nth(1, r), nth(2, r))
		}
	}
}

// Alias fixpoint over forwarding instructions and block parameters (bounded by `fuel` sweeps).
// Returns `(alias . pmap)`, `alias` mapping every alias name (roots included) to its root name.
func xaAirSroaAliasFix(blocks any, inc any, badt any, fwds any, alias any, pmap any, fuel int64) any {
	fr := xaAirSroaAliasFwds(fwds, alias, nil)
	br := xaAirSroaAliasBlocks(blocks, 0, alLen(blocks), inc, badt, alHead(fr), pmap, nil)
	if ((fuel > 0) && (alTruthy(alTail(fr)) || alTruthy(nth(2, br)))) {
		return xaAirSroaAliasFix(blocks, inc, badt, fwds, nth(0, br), nth(1, br), alWrap((fuel - 1)))
	} else {
		return alCons(nth(0, br), nth(1, br))
	}
}

// Seeds the alias map with each root naming itself.
func xaAirSroaSeedAlias(names any, alias any) any {
	if (names == nil) {
		return alias
	} else {
		return xaAirSroaSeedAlias(alTail(names), alPut(alias, alHead(names), alHead(names)))
	}
}

// Active root record of an operand (an alias of a root in `good`), or nil.
func xaAirSroaOpRoot(op any, ctx any, good any) any {
	nm := xaAirSroaVname(op)
	rn := func() any { if (nm == nil) { return nil }; return alGet(nth(1, ctx), nm) }()
	if ((!(rn == nil)) && alHas(good, rn)) {
		return alGet(nth(0, ctx), rn)
	} else {
		return nil
	}
}

// Known i64 integer of an operand (`imm-i` or a propagated i64 constant), or nil.
func xaAirSroaCiOf(op any, ci any) any {
	k := xaAirSroaImmInt(op)
	if (!(k == nil)) {
		return k
	} else {
		nm := xaAirSroaVname(op)
		if (nm == nil) {
			return nil
		} else {
			return alGet(ci, nm)
		}
	}
}

// Known val constant of an operand as `(i . k)` or `(s . name)`, or nil.
func xaAirSroaCvOf(op any, cv any) any {
	tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
	if alEq(tag, alSym("imm-i")) {
		if (xaAirSroaImmInt(op) == nil) {
			return nil
		} else {
			return alCons(alSym("i"), nth(1, op))
		}
	} else if alEq(tag, alSym("imm-sym")) {
		return alCons(alSym("s"), alStr(nth(1, op)))
	} else if alEq(tag, alSym("var")) {
		return alGet(cv, nth(1, op))
	} else {
		return nil
	}
}

// 2^k for 0 <= k < 62.
func xaAirSroaPow2(k int64, acc int64) any {
	if (k <= 0) {
		return acc
	} else {
		return xaAirSroaPow2(alWrap((k - 1)), alWrap((acc * 2)))
	}
}

// Folds an `l.shr` / `l.and` of a non-negative known i64 by a small immediate, or nil.
func xaAirSroaFoldI64(op any, args any, ci any) any {
	a := xaAirSroaCiOf(nth(0, args), ci)
	k := xaAirSroaImmInt(nth(1, args))
	if ((a == nil) || (k == nil) || (a < 0) || (k < 0)) {
		return nil
	} else if (alEqual(op, "l.shr") && (k < 62)) {
		return alWrap(alDiv(a, xaAirSroaPow2(k, 1)))
	} else if alEqual(op, "l.and") {
		return (a & k)
	} else {
		return nil
	}
}

// Folds an integer comparison of two non-negative known i64 operands to 'true / 'false, or nil.
func xaAirSroaFoldCmp(op any, args any, ci any) any {
	a := xaAirSroaCiOf(nth(0, args), ci)
	b := xaAirSroaCiOf(nth(1, args), ci)
	if ((a == nil) || (b == nil) || (a < 0) || (b < 0)) {
		return nil
	} else {
		r := func() any {
			if alEqual(op, "l.eq") {
				return (a == b)
			} else if alEqual(op, "l.ne") {
				return (!(a == b))
			} else if (alEqual(op, "l.uge") || alEqual(op, "l.ge")) {
				return (a >= b)
			} else if (alEqual(op, "l.ugt") || alEqual(op, "l.gt")) {
				return (a > b)
			} else if (alEqual(op, "l.ule") || alEqual(op, "l.le")) {
				return (a <= b)
			} else if (alEqual(op, "l.ult") || alEqual(op, "l.lt")) {
				return (a < b)
			} else {
				return alSym("none")
			}
		}()
		if alEq(r, alSym("none")) {
			return nil
		} else if alTruthy(r) {
			return alSym("true")
		} else {
			return alSym("false")
		}
	}
}

// Folds a fixnum comparison or identity test of two known val constants to 'true / 'false, or nil.
func xaAirSroaFoldVcmp(op any, args any, cv any) any {
	a := xaAirSroaCvOf(nth(0, args), cv)
	b := xaAirSroaCvOf(nth(1, args), cv)
	if ((a == nil) || (b == nil)) {
		return nil
	} else if alEqual(op, "h.eq") {
		if (alEq(alHead(a), alHead(b)) && alEqual(alTail(a), alTail(b))) {
			return alSym("true")
		} else {
			return alSym("false")
		}
	} else if (!(alEq(alHead(a), alSym("i")) && alEq(alHead(b), alSym("i")))) {
		return nil
	} else if alEqual(op, "h.fx.eq") {
		if (alTail(a) == alTail(b)) {
			return alSym("true")
		} else {
			return alSym("false")
		}
	} else if alEqual(op, "h.fx.lt") {
		if (alTail(a) < alTail(b)) {
			return alSym("true")
		} else {
			return alSym("false")
		}
	} else if alEqual(op, "h.fx.le") {
		if (alTail(a) <= alTail(b)) {
			return alSym("true")
		} else {
			return alSym("false")
		}
	} else if alEqual(op, "h.fx.gt") {
		if (alTail(a) > alTail(b)) {
			return alSym("true")
		} else {
			return alSym("false")
		}
	} else if alEqual(op, "h.fx.ge") {
		if (alTail(a) >= alTail(b)) {
			return alSym("true")
		} else {
			return alSym("false")
		}
	} else {
		return nil
	}
}

// Field operand a read of root `r` yields, or nil: `l.load` (type `ty`, tagged offset), `h.car` / `h.cdr`, or
// `h.vec.ref` with a known non-negative index. A header read is resolved separately.
func xaAirSroaFieldOp(r any, op any, args any, ci any, cv any) any {
	if alEqual(op, "l.load") {
		ty := xaAirSroaImmType(nth(0, args))
		off := xaAirSroaImmInt(nth(2, args))
		s := func() any { if ((ty == nil) || (off == nil) || (!(xaListLen(args) == 3))) { return nil }; return alGet(xaAirSroaRSlots(r), off) }()
		if (pairp(s) && alEqual(alHead(s), ty)) {
			return alTail(s)
		} else {
			return nil
		}
	} else if (alEqual(op, "h.car") && alEqual(xaAirSroaRKind(r), "pair")) {
		return nth(0, xaAirSroaRElems(r))
	} else if (alEqual(op, "h.cdr") && alEqual(xaAirSroaRKind(r), "pair")) {
		return nth(1, xaAirSroaRElems(r))
	} else if (alEqual(op, "h.vec.ref") && alEqual(xaAirSroaRKind(r), "vec") && (xaListLen(args) == 2)) {
		kc := xaAirSroaCvOf(nth(1, args), cv)
		k := func() any { if (pairp(kc) && alEq(alHead(kc), alSym("i"))) { return alTail(kc) }; return nil }()
		s := func() any { if ((k == nil) || (k < 0)) { return nil }; return alGet(xaAirSroaRSlots(r), alWrap((11 + alWrap((k * 8))))) }()
		if (pairp(s) && alEqual(alHead(s), "val")) {
			return alTail(s)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when an `l.load` of root `r` reads its header word.
func xaAirSroaHdrLoadP(r any, args any) any {
	return ((!(xaAirSroaRHdr(r) == nil)) &&
		(xaListLen(args) == 3) &&
		alEqual(xaAirSroaImmType(nth(0, args)), "i64") &&
		alEqual(xaAirSroaImmInt(nth(2, args)), alWrap((0 - xaAirSroaRTag(r)))))
}

// Vector length of an active vector root, from its length slot, or nil.
func xaAirSroaVecLen(r any) any {
	s := alGet(xaAirSroaRSlots(r), 3)
	if (alEqual(xaAirSroaRKind(r), "vec") && pairp(s) && alEqual(alHead(s), "i64")) {
		return xaAirSroaImmInt(alTail(s))
	} else {
		return nil
	}
}

// Records the constant facts one instruction defines given the active roots: header and field reads, kind tests,
// vector lengths and the comparisons over them. Returns `(ci cv cb)`.
func xaAirSroaConstInst(ins any, ctx any, good any, cs any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	d0 := xaAirSroaDst1(ins)
	ci := nth(0, cs)
	cv := nth(1, cs)
	cb := nth(2, cs)
	r0 := func() any { if pairp(args) { return xaAirSroaOpRoot(alHead(args), ctx, good) }; return nil }()
	r1 := func() any { if (pairp(args) && pairp(alTail(args))) { return xaAirSroaOpRoot(nth(1, args), ctx, good) }; return nil }()
	if ((d0 == nil) || alHas(ci, d0) || alHas(cv, d0) || alHas(cb, d0)) {
		return cs
	} else if alEqual(op, "h.const") {
		c := xaAirSroaCvOf(alHead(args), cv)
		if (c == nil) {
			return cs
		} else {
			return []any{ci, alPut(cv, d0, c), cb}
		}
	} else if ((!(r1 == nil)) && alEqual(op, "l.load") && alTruthy(xaAirSroaHdrLoadP(r1, args))) {
		return []any{alPut(ci, d0, xaAirSroaRHdr(r1)), cv, cb}
	} else if ((!(r1 == nil)) && alEqual(op, "l.load")) {
		f := xaAirSroaFieldOp(r1, op, args, ci, cv)
		ty := xaAirSroaImmType(nth(0, args))
		if (f == nil) {
			return cs
		} else if alEqual(ty, "i64") {
			k := xaAirSroaCiOf(f, ci)
			if (k == nil) {
				return cs
			} else {
				return []any{alPut(ci, d0, k), cv, cb}
			}
		} else if alEqual(ty, "val") {
			c := xaAirSroaCvOf(f, cv)
			if (c == nil) {
				return cs
			} else {
				return []any{ci, alPut(cv, d0, c), cb}
			}
		} else {
			return cs
		}
	} else if ((!(r1 == nil)) && alEqual(op, "h.is") && alEq(xaAirVOpTag(alHead(args)), alSym("imm-kind"))) {
		k := xaAirSroaKindTest(r1, alStr(nth(1, alHead(args))))
		if (k == nil) {
			return cs
		} else {
			return []any{
				ci,
				cv,
				alPut(cb, d0, func() any { if alEq(k, alSym("yes")) { return alSym("true") }; return alSym("false") }()),
			}
		}
	} else if ((!(r0 == nil)) && alEqual(op, "h.null?")) {
		return []any{ci, cv, alPut(cb, d0, alSym("false"))}
	} else if ((!(r0 == nil)) && alEqual(op, "h.vec.len")) {
		n := xaAirSroaVecLen(r0)
		if (n == nil) {
			return cs
		} else {
			return []any{ci, alPut(cv, d0, alCons(alSym("i"), n)), cb}
		}
	} else if ((!(r0 == nil)) && (alEqual(op, "h.car") || alEqual(op, "h.cdr") || alEqual(op, "h.vec.ref"))) {
		f := xaAirSroaFieldOp(r0, op, args, ci, cv)
		c := func() any { if (f == nil) { return nil }; return xaAirSroaCvOf(f, cv) }()
		if (c == nil) {
			return cs
		} else {
			return []any{ci, alPut(cv, d0, c), cb}
		}
	} else if (alEqual(op, "l.shr") || alEqual(op, "l.and")) {
		k := xaAirSroaFoldI64(op, args, ci)
		if (k == nil) {
			return cs
		} else {
			return []any{alPut(ci, d0, k), cv, cb}
		}
	} else if ((alLen(op) > 2) && alEqual(alSub(op, 0, 2), "l.") && (xaListLen(args) == 2)) {
		t1 := xaAirSroaFoldCmp(op, args, ci)
		if (t1 == nil) {
			return cs
		} else {
			return []any{ci, cv, alPut(cb, d0, t1)}
		}
	} else if ((alLen(op) > 2) && alEqual(alSub(op, 0, 2), "h.") && (xaListLen(args) == 2)) {
		t1 := xaAirSroaFoldVcmp(op, args, cv)
		if (t1 == nil) {
			return cs
		} else {
			return []any{ci, cv, alPut(cb, d0, t1)}
		}
	} else {
		return cs
	}
}

// Constant sweep over one block's instructions.
func xaAirSroaConstInsts(insts any, i any, n any, ctx any, good any, cs any) any {
	if (i >= n) {
		return cs
	} else {
		return xaAirSroaConstInsts(
			insts,
			alWrap((i + 1)),
			n,
			ctx,
			good,
			xaAirSroaConstInst(alVecRef(insts, i), ctx, good, cs),
		)
	}
}

// Constant sweeps over all blocks, repeated (bounded by `fuel`) until no new fact appears. Returns `(ci cv cb)`.
func xaAirSroaConsts(blocks any, b any, nb any, ctx any, good any, cs any, fuel int64, n0 int64) any {
	if (b >= nb) {
		n1 := alWrap((alLen(nth(0, cs)) + alWrap((alLen(nth(1, cs)) + alLen(nth(2, cs))))))
		if ((fuel > 0) && (!(n1 == n0))) {
			return xaAirSroaConsts(blocks, 0, nb, ctx, good, cs, alWrap((fuel - 1)), n1)
		} else {
			return cs
		}
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirSroaConsts(
			blocks,
			alWrap((b + 1)),
			nb,
			ctx,
			good,
			xaAirSroaConstInsts(insts, 0, alLen(insts), ctx, good, cs),
			fuel,
			n0,
		)
	}
}

// Successor block names of one block under the decided branches of `cb` (instruction-level targets included).
func xaAirSroaSuccNames(blk any, cb any) any {
	term := xaAirOptCfoldTerm(xaAirBlkTerm(blk), cb)
	insts := xaAirBlkInsts(blk)
	return xaAirSroaInstSuccs(insts, 0, alLen(insts), xaAirSroaEdgeNames(xaAirTermArgs(term), nil))
}

// Appends the instruction-level block-reference targets of `insts` to `acc`.
func xaAirSroaInstSuccs(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirSroaInstSuccs(
			insts,
			alWrap((i + 1)),
			n,
			xaAirSroaEdgeNames(xaAirInstArgs(alVecRef(insts, i)), acc),
		)
	}
}

// Prepends the block-reference target names of `ops` to `acc`.
func xaAirSroaEdgeNames(ops any, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaEdgeNames(alTail(ops), alCons(nth(1, op), acc))
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaEdgeNames(alCons(nth(2, op), alTail(ops)), acc)
		} else {
			return xaAirSroaEdgeNames(alTail(ops), acc)
		}
	}
}

// Worklist reachability from the entry block over decided edges. Returns the set of reachable block names.
func xaAirSroaReach(work any, blocks any, blkidx any, cb any, seen any) any {
	if (work == nil) {
		return seen
	} else {
		nm := alHead(work)
		if alHas(seen, nm) {
			return xaAirSroaReach(alTail(work), blocks, blkidx, cb, seen)
		} else {
			bi := alGet(blkidx, nm)
			if (bi == nil) {
				return xaAirSroaReach(alTail(work), blocks, blkidx, cb, seen)
			} else {
				return xaAirSroaReach(
					xaAppendFast(xaAirSroaSuccNames(alVecRef(blocks, bi), cb), alTail(work)),
					blocks,
					blkidx,
					cb,
					alPut(seen, nm, true),
				)
			}
		}
	}
}

// Positions of the operands of `args` that alias an active root, as a list of `(pos . root-name)`. An alias nested in
// a `blk-ref` or `sw-arm` operand (an `h.case` target argument) gets position -1, which no use action accepts.
func xaAirSroaAliasArgs(args any, j any, ctx any, good any, acc any) any {
	if (args == nil) {
		return acc
	} else {
		op := alHead(args)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		nm := xaAirSroaVname(op)
		rn := func() any { if (nm == nil) { return nil }; return alGet(nth(1, ctx), nm) }()
		return xaAirSroaAliasArgs(
			alTail(args),
			alWrap((j + 1)),
			ctx,
			good,
			func() any {
				if (alEq(tag, alSym("blk-ref")) || alEq(tag, alSym("sw-arm"))) {
					return xaAirSroaAliasNested([]any{op}, ctx, good, acc)
				} else if ((!(rn == nil)) && alHas(good, rn)) {
					return alCons(alCons(j, rn), acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Worklist walk of nested `blk-ref` / `sw-arm` operands: every active alias found is recorded at position -1.
func xaAirSroaAliasNested(ops any, ctx any, good any, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		nm := xaAirSroaVname(op)
		rn := func() any { if (nm == nil) { return nil }; return alGet(nth(1, ctx), nm) }()
		if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaAliasNested(xaAppendFast(nth(2, op), alTail(ops)), ctx, good, acc)
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaAliasNested(alCons(nth(2, op), alTail(ops)), ctx, good, acc)
		} else if ((!(rn == nil)) && alHas(good, rn)) {
			return xaAirSroaAliasNested(alTail(ops), ctx, good, alCons(alCons(-1, rn), acc))
		} else {
			return xaAirSroaAliasNested(alTail(ops), ctx, good, acc)
		}
	}
}

// Marks every root of a `(pos . root)` list bad.
func xaAirSroaMarkBad(hits any, bad any) any {
	if (hits == nil) {
		return bad
	} else {
		return xaAirSroaMarkBad(alTail(hits), alPut(bad, alTail(alHead(hits)), true))
	}
}

// Rewrite action for one use of root `r` at operand `pos` of instruction `ins`, or nil when the use escapes:
// 'del (a decided forwarding check whose result `alias` maps to the same root `rn`), `(rep inst)` or
// `(val dst type operand)` for a field read.
func xaAirSroaUseAction(r any, rn any, pos any, ins any, cs any, alias any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	src := xaAirInstSrc(ins)
	ci := nth(0, cs)
	cv := nth(1, cs)
	if (pos < 0) {
		return nil
	} else if (!(pairp(dsts) && (alTail(dsts) == nil))) {
		return nil
	} else if ((alEqual(op, "h.refine") || alEqual(op, "h.check")) &&
		(!(alEqual(alGet(alias, xaAirVDstName(alHead(dsts))), rn)))) {
		return nil
	} else if (alEqual(op, "h.refine") && (pos == 0) && alEq(xaAirVOpTag(nth(1, args)), alSym("imm-fact"))) {
		if alEq(xaAirSroaFactTest(r, nth(1, nth(1, args))), alSym("yes")) {
			return alSym("del")
		} else {
			return nil
		}
	} else if (alEqual(op, "h.check") && (pos == 1) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-kind"))) {
		if alEq(xaAirSroaKindTest(r, alStr(nth(1, alHead(args)))), alSym("yes")) {
			return alSym("del")
		} else {
			return nil
		}
	} else if (alEqual(op, "h.is") && (pos == 1) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-kind"))) {
		k := xaAirSroaKindTest(r, alStr(nth(1, alHead(args))))
		if (k == nil) {
			return nil
		} else {
			return []any{alSym("rep"), xaAirOptHB1FoldInst(dsts, src, nil, alEq(k, alSym("yes")))}
		}
	} else if (alEqual(op, "h.null?") && (pos == 0)) {
		return []any{alSym("rep"), xaAirOptHB1FoldInst(dsts, src, nil, nil)}
	} else if (alEqual(op, "l.load") && (pos == 1) && alTruthy(xaAirSroaHdrLoadP(r, args))) {
		return []any{
			alSym("rep"),
			xaAirMkInst(
				dsts,
				"l.add",
				[]any{[]any{alSym("imm-i"), xaAirSroaRHdr(r)}, []any{alSym("imm-i"), 0}},
				nil,
				src,
				nil,
			),
		}
	} else if (alEqual(op, "h.vec.len") && (pos == 0) && (!(xaAirSroaVecLen(r) == nil))) {
		c := []any{alSym("imm-i"), xaAirSroaVecLen(r)}
		return []any{alSym("rep"), xaAirMkInst(dsts, "h.const", []any{c}, []any{"fix"}, src, nil)}
	} else if ((alEqual(op, "l.load") && (pos == 1)) ||
		((pos == 0) && (alEqual(op, "h.car") || alEqual(op, "h.cdr") || alEqual(op, "h.vec.ref")))) {
		f := xaAirSroaFieldOp(r, op, args, ci, cv)
		ty := func() any { if alEqual(op, "l.load") { return xaAirSroaImmType(nth(0, args)) }; return "val" }()
		if (f == nil) {
			return nil
		} else {
			return []any{alSym("val"), xaAirVDstName(alHead(dsts)), ty, f}
		}
	} else {
		return nil
	}
}

// Classifies the instructions of one reachable block. Returns `(bad acts)`, `acts` mapping a root name to its list of
// `(key . action)`.
func xaAirSroaClassifyInsts(insts any, i any, n any, b any, ctx any, good any, cs any, bad any, acts any) any {
	if (i >= n) {
		return []any{bad, acts}
	} else {
		ins := alVecRef(insts, i)
		hits := xaAirSroaAliasArgs(xaAirInstArgs(ins), 0, ctx, good, nil)
		if (hits == nil) {
			return xaAirSroaClassifyInsts(insts, alWrap((i + 1)), n, b, ctx, good, cs, bad, acts)
		} else if pairp(alTail(hits)) {
			return xaAirSroaClassifyInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				ctx,
				good,
				cs,
				xaAirSroaMarkBad(hits, bad),
				acts,
			)
		} else {
			rn := alTail(alHead(hits))
			a := xaAirSroaUseAction(alGet(nth(0, ctx), rn), rn, alHead(alHead(hits)), ins, cs, nth(1, ctx))
			if (a == nil) {
				return xaAirSroaClassifyInsts(insts, alWrap((i + 1)), n, b, ctx, good, cs, alPut(bad, rn, true), acts)
			} else {
				return xaAirSroaClassifyInsts(
					insts,
					alWrap((i + 1)),
					n,
					b,
					ctx,
					good,
					cs,
					bad,
					alPut(acts, rn, alCons(alCons(xaAirSroaKey(b, i), a), alGet(acts, rn))),
				)
			}
		}
	}
}

// Checks the block-reference arguments of a reachable terminator: an active alias may only flow into a parameter that
// aliases the same root. Returns the updated bad set.
func xaAirSroaClassifyEdge(bname any, args any, j any, ctx any, good any, bad any) any {
	if (args == nil) {
		return bad
	} else {
		nm := xaAirSroaVname(alHead(args))
		rn := func() any { if (nm == nil) { return nil }; return alGet(nth(1, ctx), nm) }()
		pn := xaAirSroaParamNameAt(ctx, bname, j)
		ok := alOr(
			(rn == nil),
			func() any {
				return alOr(
					(!(alHas(good, rn))),
					func() any {
						return alOr(
							((!(pn == nil)) && alHas(nth(4, ctx), pn) && alEqual(alGet(nth(1, ctx), pn), rn)),
							func() any {
								return xaAirSroaGrpEdgeP(ctx, good, pn, rn)
							},
						)
					},
				)
			},
		)
		return xaAirSroaClassifyEdge(
			bname,
			alTail(args),
			alWrap((j + 1)),
			ctx,
			good,
			func() any { if alTruthy(ok) { return bad }; return alPut(bad, rn, true) }(),
		)
	}
}

// True when root `rn` may flow into active phi-group parameter `pn`: a parameter or feeding root of the same group.
func xaAirSroaGrpEdgeP(ctx any, good any, pn any, rn any) any {
	gid := func() any { if (pn == nil) { return nil }; return alGet(nth(6, ctx), pn) }()
	return alAnd(
		(!(gid == nil)),
		func() any {
			return alAnd(
				alHas(good, pn),
				func() any {
					return alOr(
						alEqual(alGet(nth(6, ctx), rn), gid),
						func() any {
							return xaAirSroaIntInP(gid, alGet(nth(7, ctx), rn))
						},
					)
				},
			)
		},
	)
}

// Name of parameter `j` of block `bname`, or nil.
func xaAirSroaParamNameAt(ctx any, bname any, j any) any {
	bi := alGet(nth(3, ctx), bname)
	if (bi == nil) {
		return nil
	} else {
		p := nth(j, xaAirBlkParams(alVecRef(nth(2, ctx), bi)))
		if (p == nil) {
			return nil
		} else {
			return xaAirVParamName(p)
		}
	}
}

// Checks all operands of a reachable terminator (decided branches folded first): a direct alias operand escapes.
func xaAirSroaClassifyTerm(ops any, ctx any, good any, bad any) any {
	if (ops == nil) {
		return bad
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaClassifyTerm(
				alTail(ops),
				ctx,
				good,
				xaAirSroaClassifyEdge(nth(1, op), nth(2, op), 0, ctx, good, bad),
			)
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaClassifyTerm(alCons(nth(2, op), alTail(ops)), ctx, good, bad)
		} else {
			return xaAirSroaClassifyTerm(
				alTail(ops),
				ctx,
				good,
				xaAirSroaMarkBad(xaAirSroaAliasArgs([]any{op}, 0, ctx, good, nil), bad),
			)
		}
	}
}

// Classifies every reachable block. Returns `(bad acts)`.
func xaAirSroaClassify(blocks any, b any, nb any, ctx any, good any, cs any, reach any, bad any, acts any) any {
	if (b >= nb) {
		return []any{bad, acts}
	} else {
		blk := alVecRef(blocks, b)
		if (!(alHas(reach, xaAirBlkName(blk)))) {
			return xaAirSroaClassify(blocks, alWrap((b + 1)), nb, ctx, good, cs, reach, bad, acts)
		} else {
			insts := xaAirBlkInsts(blk)
			r := xaAirSroaClassifyInsts(insts, 0, alLen(insts), b, ctx, good, cs, bad, acts)
			term := xaAirOptCfoldTerm(xaAirBlkTerm(blk), nth(2, cs))
			bad2 := xaAirSroaClassifyTerm(xaAirTermArgs(term), ctx, good, nth(0, r))
			return xaAirSroaClassify(blocks, alWrap((b + 1)), nb, ctx, good, cs, reach, bad2, nth(1, r))
		}
	}
}

// Removes the roots of `names` that `bad` holds from the active set. Returns `(good . removed-any)`.
func xaAirSroaDropBad(names any, bad any, good any, chg any) any {
	if (names == nil) {
		return alCons(good, chg)
	} else if (alHas(bad, alHead(names)) && alHas(good, alHead(names))) {
		return xaAirSroaDropBad(alTail(names), bad, alDel(good, alHead(names)), true)
	} else {
		return xaAirSroaDropBad(alTail(names), bad, good, chg)
	}
}

// Shrinks the active root set to a fixed point: constant facts and reachability come from the active roots only, and a
// root with an escaping use in a reachable block leaves the set. Returns `(good cs reach acts)`.
func xaAirSroaSolve(ctx any, good any, fuel int64) any {
	blocks := nth(2, ctx)
	nb := alLen(blocks)
	cs := xaAirSroaConsts(
		blocks,
		0,
		nb,
		ctx,
		good,
		[]any{map[any]any{}, map[any]any{}, map[any]any{}},
		6,
		0,
	)
	reach := xaAirSroaReach(
		[]any{xaAirBlkName(alVecRef(blocks, 0))},
		blocks,
		nth(3, ctx),
		nth(2, cs),
		map[any]any{},
	)
	cr := xaAirSroaClassify(blocks, 0, nb, ctx, good, cs, reach, map[any]any{}, map[any]any{})
	dr := xaAirSroaDropBad(nth(5, ctx), nth(0, cr), good, nil)
	gp := xaAirSroaGrpProp(mapKeys(nth(8, ctx)), nth(8, ctx), alHead(dr), nil)
	chg := alOr(alTail(dr), func() any { return alTail(gp) })
	if (alTruthy(chg) && (fuel > 0) && (alLen(alHead(gp)) > 0)) {
		return xaAirSroaSolve(ctx, alHead(gp), alWrap((fuel - 1)))
	} else {
		return []any{
			func() any { if alTruthy(chg) { return map[any]any{} }; return good }(),
			cs,
			reach,
			nth(1, cr),
		}
	}
}

// Drops every parameter of a phi group that has a parameter or feeding root outside the active set. Returns
// `(good . removed-any)`.
func xaAirSroaGrpProp(gids any, gmem any, good any, chg any) any {
	if (gids == nil) {
		return alCons(good, chg)
	} else {
		m := alGet(gmem, alHead(gids))
		dead := ((!(alTruthy(xaAirSroaAllInP(alHead(m), good)))) ||
			(!(alTruthy(xaAirSroaAllInP(alTail(m), good)))))
		live := xaAirSroaAnyInP(alHead(m), good)
		if (alTruthy(dead) && alTruthy(live)) {
			return xaAirSroaGrpProp(alTail(gids), gmem, xaAirSroaDelAll(alHead(m), good), true)
		} else {
			return xaAirSroaGrpProp(alTail(gids), gmem, good, chg)
		}
	}
}

// True when the set `s` holds every name of `xs`.
func xaAirSroaAllInP(xs any, s any) any {
	if (xs == nil) {
		return true
	} else if (!(alHas(s, alHead(xs)))) {
		return nil
	} else {
		return xaAirSroaAllInP(alTail(xs), s)
	}
}

// True when the set `s` holds some name of `xs`.
func xaAirSroaAnyInP(xs any, s any) any {
	if (xs == nil) {
		return nil
	} else if alHas(s, alHead(xs)) {
		return true
	} else {
		return xaAirSroaAnyInP(alTail(xs), s)
	}
}

// Removes every name of `xs` from the set `s`.
func xaAirSroaDelAll(xs any, s any) any {
	if (xs == nil) {
		return s
	} else {
		return xaAirSroaDelAll(
			alTail(xs),
			func() any { if alHas(s, alHead(xs)) { return alDel(s, alHead(xs)) }; return s }(),
		)
	}
}

// Builds the rewrite tables of the surviving roots: `(act subst dead drop)` with `act` (key -> action), `subst`
// (field read dst -> variable), `dead` (alias names) and `drop` (block name -> dropped parameter indices).
func xaAirSroaPlan(names any, ctx any, good any, acts any, tbl any) any {
	if (names == nil) {
		return tbl
	} else {
		rn := alHead(names)
		if (!(alHas(good, rn))) {
			return xaAirSroaPlan(alTail(names), ctx, good, acts, tbl)
		} else {
			r := alGet(nth(0, ctx), rn)
			act0 := xaAirSroaPlanDels(alCons(nth(6, r), nth(7, r)), nth(0, tbl))
			st := xaAirSroaPlanActs(alGet(acts, rn), act0, nth(1, tbl))
			return xaAirSroaPlan(
				alTail(names),
				ctx,
				good,
				acts,
				[]any{alHead(st), alTail(st), nth(2, tbl), nth(3, tbl)},
			)
		}
	}
}

// Marks the defining, allocation and store instruction keys of a surviving root for deletion.
func xaAirSroaPlanDels(keys any, act any) any {
	if (keys == nil) {
		return act
	} else if (alHead(keys) == nil) {
		return xaAirSroaPlanDels(alTail(keys), act)
	} else {
		return xaAirSroaPlanDels(alTail(keys), alPut(act, alHead(keys), alSym("del")))
	}
}

// Adds one root's use actions to `act`, routing variable field reads into `subst`. Returns `(act . subst)`.
func xaAirSroaPlanActs(as any, act any, subst any) any {
	if (as == nil) {
		return alCons(act, subst)
	} else {
		k := alHead(alHead(as))
		a := alTail(alHead(as))
		if (pairp(a) && alEq(alHead(a), alSym("val")) && alEq(xaAirVOpTag(nth(3, a)), alSym("var"))) {
			return xaAirSroaPlanActs(alTail(as), alPut(act, k, alSym("del")), alPut(subst, nth(1, a), nth(3, a)))
		} else {
			return xaAirSroaPlanActs(alTail(as), alPut(act, k, a), subst)
		}
	}
}

// Collects the dead alias names and dropped block parameters of the surviving roots by walking the alias names.
func xaAirSroaPlanAliases(anames any, ctx any, good any, dead any, drop any) any {
	if (anames == nil) {
		return alCons(dead, drop)
	} else {
		nm := alHead(anames)
		rn := alGet(nth(1, ctx), nm)
		pp := alGet(nth(4, ctx), nm)
		if (!(alHas(good, rn))) {
			return xaAirSroaPlanAliases(alTail(anames), ctx, good, dead, drop)
		} else {
			return xaAirSroaPlanAliases(
				alTail(anames),
				ctx,
				good,
				alPut(dead, nm, true),
				func() any { if (pp == nil) { return drop }; return alPut(drop, alHead(pp), alCons(alTail(pp), alGet(drop, alHead(pp)))) }(),
			)
		}
	}
}

// Resolves an operand through the substitution map (bounded chain walk).
func xaAirSroaResolve(op any, subst any, fuel int64) any {
	nm := xaAirSroaVname(op)
	rep := func() any { if (nm == nil) { return nil }; return alGet(subst, nm) }()
	if ((rep == nil) || (fuel <= 0)) {
		return op
	} else {
		return xaAirSroaResolve(rep, subst, alWrap((fuel - 1)))
	}
}

// True when integer `j` occurs in list `xs`.
func xaAirSroaIntInP(j any, xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(xs) == j) {
		return true
	} else {
		return xaAirSroaIntInP(j, alTail(xs))
	}
}

// Substitutes operands under the plan `tbl`, dropping or expanding the arguments of removed or split parameters.
func xaAirSroaSubstOps(ops any, tbl any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		return xaAirSroaSubstOps(
			alTail(ops),
			tbl,
			alCons(func() any {
				if alEq(tag, alSym("var")) {
					return xaAirSroaResolve(op, nth(1, tbl), 64)
				} else if alEq(tag, alSym("blk-ref")) {
					return xaAirSroaSubstBlkRef(op, tbl)
				} else if (alEq(tag, alSym("sw-arm")) && alEq(xaAirVOpTag(nth(2, op)), alSym("blk-ref"))) {
					return []any{alSym("sw-arm"), nth(1, op), xaAirSroaSubstBlkRef(nth(2, op), tbl)}
				} else {
					return op
				}
			}(), acc),
		)
	}
}

// Block reference with the arguments of its target's removed parameters dropped, split ones expanded, rest substituted.
func xaAirSroaSubstBlkRef(op any, tbl any) any {
	return []any{
		alSym("blk-ref"),
		nth(1, op),
		xaAirSroaDropArgs(
			nth(2, op),
			0,
			alGet(nth(3, tbl), nth(1, op)),
			alGet(nth(4, tbl), nth(1, op)),
			tbl,
			nil,
		),
	}
}

// Block-reference argument list without the dropped indices `dj`, split indices `sp` expanded, the rest substituted.
func xaAirSroaDropArgs(args any, j any, dj any, sp any, tbl any, acc any) any {
	se := func() any { if (args == nil) { return nil }; return xaAirSroaAssq(j, sp) }()
	if (args == nil) {
		return reverse(acc)
	} else if alTruthy(xaAirSroaIntInP(j, dj)) {
		return xaAirSroaDropArgs(alTail(args), alWrap((j + 1)), dj, sp, tbl, acc)
	} else if (!(se == nil)) {
		return xaAirSroaDropArgs(
			alTail(args),
			alWrap((j + 1)),
			dj,
			sp,
			tbl,
			xaAirSroaExpand(alHead(args), alTail(se), tbl, acc),
		)
	} else {
		return xaAirSroaDropArgs(
			alTail(args),
			alWrap((j + 1)),
			dj,
			sp,
			tbl,
			alCons(xaAirSroaResolve(alHead(args), nth(1, tbl), 64), acc),
		)
	}
}

// Entry `(j . specs)` of a split list, or nil.
func xaAirSroaAssq(j any, sp any) any {
	if (sp == nil) {
		return nil
	} else if (alHead(alHead(sp)) == j) {
		return alHead(sp)
	} else {
		return xaAirSroaAssq(j, alTail(sp))
	}
}

// Pushes the field operands (spec order) of the root an argument into a split parameter aliases onto `acc`.
func xaAirSroaExpand(op any, specs any, tbl any, acc any) any {
	if (specs == nil) {
		return acc
	} else {
		ctx := nth(5, tbl)
		r := alGet(nth(0, ctx), alGet(nth(1, ctx), xaAirSroaVname(op)))
		k := nth(0, alHead(specs))
		f := func() any {
			if (k == -1) {
				return nth(0, xaAirSroaRElems(r))
			} else if (k == -2) {
				return nth(1, xaAirSroaRElems(r))
			} else {
				return alTail(alGet(xaAirSroaRSlots(r), k))
			}
		}()
		return xaAirSroaExpand(op, alTail(specs), tbl, alCons(xaAirSroaResolve(f, nth(1, tbl), 64), acc))
	}
}

// Facts with `len-of` references renamed through `subst` and dropped when they name a dead alias or a non-variable.
func xaAirSroaFacts(facts any, subst any, dead any, acc any) any {
	if (facts == nil) {
		return reverse(acc)
	} else {
		f := alHead(facts)
		if (pairp(f) && alEqual(alHead(f), "len-of") && pairp(alTail(f))) {
			rep := xaAirSroaResolve([]any{alSym("var"), nth(1, f)}, subst, 64)
			return xaAirSroaFacts(
				alTail(facts),
				subst,
				dead,
				func() any { if ((!(alEq(alHead(rep), alSym("var")))) || alHas(dead, nth(1, rep))) { return acc }; return alCons([]any{"len-of", nth(1, rep)}, acc) }(),
			)
		} else {
			return xaAirSroaFacts(alTail(facts), subst, dead, alCons(f, acc))
		}
	}
}

// Materializes a non-variable field operand read into `dst` of type `ty` (`h.const` or `l.add k 0`).
func xaAirSroaRemat(dst any, ty any, op any, src any) any {
	if alEqual(ty, "i64") {
		return xaAirMkInst(
			[]any{[]any{dst, "i64"}},
			"l.add",
			[]any{op, []any{alSym("imm-i"), 0}},
			nil,
			src,
			nil,
		)
	} else {
		return xaAirMkInst([]any{[]any{dst, "val"}}, "h.const", []any{op}, nil, src, nil)
	}
}

// Rewrites one block's instructions under the plan. Returns the new instruction list (reversed in `acc`).
func xaAirSroaRwInsts(insts any, i any, n any, b any, tbl any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := alVecRef(insts, i)
		a := alGet(nth(0, tbl), xaAirSroaKey(b, i))
		subst := nth(1, tbl)
		if alEq(a, alSym("del")) {
			return xaAirSroaRwInsts(insts, alWrap((i + 1)), n, b, tbl, acc)
		} else if (pairp(a) && alEq(alHead(a), alSym("rep"))) {
			return xaAirSroaRwInsts(insts, alWrap((i + 1)), n, b, tbl, alCons(nth(1, a), acc))
		} else if (pairp(a) && alEq(alHead(a), alSym("val"))) {
			return xaAirSroaRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				tbl,
				alCons(xaAirSroaRemat(nth(1, a), nth(2, a), xaAirSroaResolve(nth(3, a), subst, 64), xaAirInstSrc(ins)), acc),
			)
		} else {
			return xaAirSroaRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				tbl,
				alCons(xaAirMkInst(
					xaAirInstDsts(ins),
					xaAirInstOp(ins),
					xaAirSroaSubstOps(xaAirInstArgs(ins), tbl, nil),
					xaAirSroaFacts(xaAirInstFacts(ins), subst, nth(2, tbl), nil),
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				), acc),
			)
		}
	}
}

// Block parameters without the dropped indices, split ones replaced by their field parameters, the `len-of` facts of
// the rest renamed like instruction facts.
func xaAirSroaRwParams(ps any, j any, dj any, sp any, tbl any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if alTruthy(xaAirSroaIntInP(j, dj)) {
		return xaAirSroaRwParams(alTail(ps), alWrap((j + 1)), dj, sp, tbl, acc)
	} else if (!(xaAirSroaAssq(j, sp) == nil)) {
		return xaAirSroaRwParams(
			alTail(ps),
			alWrap((j + 1)),
			dj,
			sp,
			tbl,
			xaAirSroaSpecParams(alTail(xaAirSroaAssq(j, sp)), acc),
		)
	} else {
		p := alHead(ps)
		return xaAirSroaRwParams(
			alTail(ps),
			alWrap((j + 1)),
			dj,
			sp,
			tbl,
			alCons(func() any { if (pairp(alTail(p)) && pairp(alTail(alTail(p)))) { return []any{nth(0, p), nth(1, p), xaAirSroaFacts(nth(2, p), nth(1, tbl), nth(2, tbl), nil)} }; return p }(), acc),
		)
	}
}

// Rewrites every reachable block (decided branches become jumps) and drops the unreachable ones.
func xaAirSroaRwBlocks(blocks any, b any, nb any, reach any, cb any, tbl any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		if (!(alHas(reach, bname))) {
			return xaAirSroaRwBlocks(blocks, alWrap((b + 1)), nb, reach, cb, tbl, acc)
		} else {
			insts := xaAirBlkInsts(blk)
			term := xaAirOptCfoldTerm(xaAirBlkTerm(blk), cb)
			nterm := xaAirMkTerm(
				xaAirTermOp(term),
				xaAirSroaSubstOps(xaAirTermArgs(term), tbl, nil),
				xaAirTermSrc(term),
				xaAirTermAttrs(term),
			)
			nblk := xaAirMkBlk(
				xaAirBlkId(blk),
				bname,
				xaAirSroaRwParams(
					xaAirBlkParams(blk),
					0,
					alGet(nth(3, tbl), bname),
					alGet(nth(4, tbl), bname),
					tbl,
					nil,
				),
				xaAirListToVec(xaAirSroaRwInsts(insts, 0, alLen(insts), b, tbl, nil)),
				nterm,
				xaAirBlkAttrs(blk),
			)
			return xaAirSroaRwBlocks(blocks, alWrap((b + 1)), nb, reach, cb, tbl, alCons(nblk, acc))
		}
	}
}

// Block-name index of a block vector, rebuilt here because an inliner may leave the function's own index stale.
func xaAirSroaBlkidx(blocks any, b any, nb any, idx any) any {
	if (b >= nb) {
		return idx
	} else {
		return xaAirSroaBlkidx(blocks, alWrap((b + 1)), nb, alPut(idx, xaAirBlkName(alVecRef(blocks, b)), b))
	}
}

// Initial active set: every discovered root.
func xaAirSroaAllGood(names any, good any) any {
	if (names == nil) {
		return good
	} else {
		return xaAirSroaAllGood(alTail(names), alPut(good, alHead(names), true))
	}
}

// One SROA round over a function, retried on a loop-versioned copy when nothing changes (extending the guard tails of
// this pass invocation only when `tails-ok`). Returns `fn` itself when no root survives.
func xaAirSroaRound(fn any, tailsOk any) any {
	r := xaAirSroaRoundCore(fn)
	if alEq(r, fn) {
		return xaAirSroaVersionTry(fn, tailsOk)
	} else {
		return r
	}
}

// One SROA round without loop versioning: discovery, aliasing, loop-carried phi groups, the escape fixed point and
// the rewrite. Returns `fn` itself when no root survives.
func xaAirSroaRoundCore(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	disc := xaAirSroaDiscover(blocks, nb)
	names := nth(1, disc)
	if (names == nil) {
		return fn
	} else {
		cfg := xaAirSroaCfgLoop(blocks, 0, nb, map[any]any{}, map[any]any{})
		af0 := xaAirSroaAliasFix(
			blocks,
			alHead(cfg),
			alTail(cfg),
			nth(2, disc),
			xaAirSroaSeedAlias(names, map[any]any{}),
			map[any]any{},
			8,
		)
		gx := xaAirSroaGx(blocks, nb, cfg, alHead(af0), disc)
		af := func() any {
			if (nth(5, gx) == nil) {
				return af0
			} else {
				return xaAirSroaAliasFix(
					blocks,
					alHead(cfg),
					alTail(cfg),
					nth(2, disc),
					xaAirSroaSeedAlias(nth(1, gx), map[any]any{}),
					map[any]any{},
					8,
				)
			}
		}()
		blkidx := xaAirSroaBlkidx(blocks, 0, nb, map[any]any{})
		ctx := []any{
			nth(0, gx),
			alHead(af),
			blocks,
			blkidx,
			alTail(af),
			nth(1, gx),
			nth(2, gx),
			nth(3, gx),
			nth(4, gx),
		}
		sv := xaAirSroaSolve(
			ctx,
			xaAirSroaAllGood(nth(1, gx), map[any]any{}),
			alWrap((2 * alWrap((xaListLen(nth(1, gx)) + 1)))),
		)
		if (alLen(nth(0, sv)) == 0) {
			return fn
		} else {
			return xaAirSroaApply(fn, blocks, nb, ctx, af, gx, sv)
		}
	}
}

// Rewrites `fn` under the solved active set `sv`: deletions, field substitutions, dropped and split parameters.
func xaAirSroaApply(fn any, blocks any, nb any, ctx any, af any, gx any, sv any) any {
	good := nth(0, sv)
	t0 := xaAirSroaPlan(
		nth(5, ctx),
		ctx,
		good,
		nth(3, sv),
		[]any{map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}},
	)
	dd := xaAirSroaPlanAliases(mapKeys(alHead(af)), ctx, good, map[any]any{}, map[any]any{})
	tbl := []any{
		nth(0, t0),
		nth(1, t0),
		alHead(dd),
		alTail(dd),
		xaAirSroaPlanSplit(nth(5, gx), good, map[any]any{}),
		ctx,
	}
	return xaAirOptRebuildFn(
		fn,
		xaAirSroaRwBlocks(blocks, 0, nb, nth(2, sv), nth(2, nth(1, sv)), tbl, nil),
	)
}

// Split table of the surviving group parameters `(p bname j specs)`: block name -> list of `(j . specs)`.
func xaAirSroaPlanSplit(ps any, good any, spl any) any {
	if (ps == nil) {
		return spl
	} else {
		e := alHead(ps)
		return xaAirSroaPlanSplit(
			alTail(ps),
			good,
			func() any { if alHas(good, nth(0, e)) { return alPut(spl, nth(1, e), alCons(alCons(nth(2, e), nth(3, e)), alGet(spl, nth(1, e)))) }; return spl }(),
		)
	}
}

// Field parameters `(name type)` of one split parameter's specs `((slot type name) ...)`, pushed onto `acc`.
func xaAirSroaSpecParams(specs any, acc any) any {
	if (specs == nil) {
		return acc
	} else {
		return xaAirSroaSpecParams(
			alTail(specs),
			alCons([]any{nth(2, alHead(specs)), nth(1, alHead(specs)), nil}, acc),
		)
	}
}

// Records the `h.const` symbol or fixnum operand of each destination of one block's instructions into `cvm`.
func xaAirSroaCvInsts(insts any, i any, n any, cvm any) any {
	if (i >= n) {
		return cvm
	} else {
		ins := alVecRef(insts, i)
		d0 := xaAirSroaDst1(ins)
		args := xaAirInstArgs(ins)
		a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
		ok := ((!(d0 == nil)) &&
			alEqual(alStr(xaAirInstOp(ins)), "h.const") &&
			pairp(a0) &&
			(alEq(alHead(a0), alSym("imm-sym")) || (!(xaAirSroaImmInt(a0) == nil))))
		return xaAirSroaCvInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if alTruthy(ok) { return alPut(cvm, d0, a0) }; return cvm }(),
		)
	}
}

// Symbol and fixnum constants of every `h.const` destination of a function.
func xaAirSroaCvScan(blocks any, b any, nb any, cvm any) any {
	if (b >= nb) {
		return cvm
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirSroaCvScan(blocks, alWrap((b + 1)), nb, xaAirSroaCvInsts(insts, 0, alLen(insts), cvm))
	}
}

// Constant immediate a field operand stands for (a symbol or fixnum immediate, or an `h.const` of one), or nil.
func xaAirSroaOpConst(op any, cvm any) any {
	tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
	if alEq(tag, alSym("var")) {
		return alGet(cvm, nth(1, op))
	} else if alEq(tag, alSym("imm-sym")) {
		return op
	} else if (!(xaAirSroaImmInt(op) == nil)) {
		return op
	} else {
		return nil
	}
}

// Adds the names one block defines (parameters and destinations) to the set `s`.
func xaAirSroaDefsInsts(insts any, i any, n any, s any) any {
	if (i >= n) {
		return s
	} else {
		return xaAirSroaDefsInsts(
			insts,
			alWrap((i + 1)),
			n,
			xaAirSroaDefsDsts(xaAirInstDsts(alVecRef(insts, i)), s),
		)
	}
}

// Adds the destination names of `ds` (or block parameters) to the set `s`.
func xaAirSroaDefsDsts(ds any, s any) any {
	if (ds == nil) {
		return s
	} else {
		return xaAirSroaDefsDsts(alTail(ds), alPut(s, nth(0, alHead(ds)), true))
	}
}

// Every SSA name the blocks define (rebuilt here because an inliner may leave the value table stale).
func xaAirSroaDefnames(blocks any, b any, nb any, s any) any {
	if (b >= nb) {
		return s
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		return xaAirSroaDefnames(
			blocks,
			alWrap((b + 1)),
			nb,
			xaAirSroaDefsInsts(insts, 0, alLen(insts), xaAirSroaDefsDsts(xaAirBlkParams(blk), s)),
		)
	}
}

// Adds the terminator edges of `ops` leaving block `b` to `inc` as `target -> list of (b . args)`.
func xaAirSroaIncEdges(ops any, b any, inc any) any {
	if (ops == nil) {
		return inc
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("blk-ref")) {
			return xaAirSroaIncEdges(
				alTail(ops),
				b,
				alPut(inc, nth(1, op), alCons(alCons(b, nth(2, op)), alGet(inc, nth(1, op)))),
			)
		} else if alEq(tag, alSym("sw-arm")) {
			return xaAirSroaIncEdges(alCons(nth(2, op), alTail(ops)), b, inc)
		} else {
			return xaAirSroaIncEdges(alTail(ops), b, inc)
		}
	}
}

// Terminator edges into every block with their source block index.
func xaAirSroaIncSrc(blocks any, b any, nb any, inc any) any {
	if (b >= nb) {
		return inc
	} else {
		return xaAirSroaIncSrc(
			blocks,
			alWrap((b + 1)),
			nb,
			xaAirSroaIncEdges(xaAirTermArgs(xaAirBlkTerm(alVecRef(blocks, b))), b, inc),
		)
	}
}

// True when every incoming edge `(src . args)` of `es` carries exactly `n` arguments.
func xaAirSroaSrcLensP(es any, n any) any {
	if (es == nil) {
		return true
	} else if (!(xaListLen(alTail(alHead(es))) == n)) {
		return nil
	} else {
		return xaAirSroaSrcLensP(alTail(es), n)
	}
}

// Adds the unaliased `val` parameters of one block to the candidates `cand` (name -> (block . index)).
func xaAirSroaGcParams(ps any, j any, bname any, alias any, cand any) any {
	if (ps == nil) {
		return cand
	} else {
		nm := xaAirVParamName(alHead(ps))
		return xaAirSroaGcParams(
			alTail(ps),
			alWrap((j + 1)),
			bname,
			alias,
			func() any { if (alEqual(alStr(xaAirVParamType(alHead(ps))), "val") && (!(alHas(alias, nm)))) { return alPut(cand, nm, alCons(bname, j)) }; return cand }(),
		)
	}
}

// Candidate phi parameters: unaliased `val` parameters of blocks eligible for aliasing with uniform incoming edges.
func xaAirSroaGcBlocks(blocks any, b any, nb any, inc any, badt any, alias any, cand any) any {
	if (b >= nb) {
		return cand
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		ps := xaAirBlkParams(blk)
		es := alGet(inc, bname)
		return xaAirSroaGcBlocks(
			blocks,
			alWrap((b + 1)),
			nb,
			inc,
			badt,
			alias,
			func() any {
				if ((ps == nil) ||
					(es == nil) ||
					alHas(badt, bname) ||
					(!(alTruthy(xaAirSroaSrcLensP(es, xaListLen(ps)))))) {
					return cand
				} else {
					return xaAirSroaGcParams(ps, 0, bname, alias, cand)
				}
			}(),
		)
	}
}

// Class of an incoming argument of a candidate: 'param (a candidate), 'root (an alias of a discovered root), 'ext (a
// variable passed by a source block of the set `ext-ok`, or by any block when it is `t`), or nil.
func xaAirSroaArgClass(op any, src any, alias any, roots any, cand any, extOk any) any {
	nm := xaAirSroaVname(op)
	if (nm == nil) {
		return nil
	} else if alHas(cand, nm) {
		return alSym("param")
	} else if (alHas(alias, nm) && alHas(roots, alGet(alias, nm))) {
		return alSym("root")
	} else if ((!(extOk == nil)) && (alEq(extOk, true) || alHas(extOk, src))) {
		return alSym("ext")
	} else {
		return nil
	}
}

// True when argument `j` of every incoming edge of `es` classifies.
func xaAirSroaGcArgsOk(es any, j any, alias any, roots any, cand any, extOk any) any {
	if (es == nil) {
		return true
	} else if (xaAirSroaArgClass(nth(j, alTail(alHead(es))), alHead(alHead(es)), alias, roots, cand, extOk) == nil) {
		return nil
	} else {
		return xaAirSroaGcArgsOk(alTail(es), j, alias, roots, cand, extOk)
	}
}

// One greatest-fixed-point sweep dropping candidates with an unclassifiable incoming argument. Returns (cand . changed).
func xaAirSroaGcSweep(names any, inc any, alias any, roots any, cand any, extOk any, chg any) any {
	if (names == nil) {
		return alCons(cand, chg)
	} else {
		pj := alGet(cand, alHead(names))
		if ((pj == nil) ||
			alTruthy(xaAirSroaGcArgsOk(alGet(inc, alHead(pj)), alTail(pj), alias, roots, cand, extOk))) {
			return xaAirSroaGcSweep(alTail(names), inc, alias, roots, cand, extOk, chg)
		} else {
			return xaAirSroaGcSweep(alTail(names), inc, alias, roots, alDel(cand, alHead(names)), extOk, true)
		}
	}
}

// Coinductive candidate set: sweeps until stable, or no candidate when `fuel` runs out first.
func xaAirSroaGcFix(names any, inc any, alias any, roots any, cand any, extOk any, fuel int64) any {
	r := xaAirSroaGcSweep(names, inc, alias, roots, cand, extOk, nil)
	if (!alTruthy(alTail(r))) {
		return alHead(r)
	} else if (fuel > 0) {
		return xaAirSroaGcFix(names, inc, alias, roots, alHead(r), extOk, alWrap((fuel - 1)))
	} else {
		return map[any]any{}
	}
}

// Appends `(p . q)` for every incoming argument `j` of `es` that names a candidate `q`.
func xaAirSroaGcPairsEs(es any, j any, p any, cand any, acc any) any {
	if (es == nil) {
		return acc
	} else {
		q := xaAirSroaVname(nth(j, alTail(alHead(es))))
		return xaAirSroaGcPairsEs(
			alTail(es),
			j,
			p,
			cand,
			func() any { if ((!(q == nil)) && alHas(cand, q)) { return alCons(alCons(p, q), acc) }; return acc }(),
		)
	}
}

// Parameter flow pairs `(p . q)`: candidate `q` passed into candidate `p`.
func xaAirSroaGcPairs(names any, inc any, cand any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		pj := alGet(cand, alHead(names))
		return xaAirSroaGcPairs(
			alTail(names),
			inc,
			cand,
			func() any { if (pj == nil) { return acc }; return xaAirSroaGcPairsEs(alGet(inc, alHead(pj)), alTail(pj), alHead(names), cand, acc) }(),
		)
	}
}

// Initial component labels: the k-th name gets label k.
func xaAirSroaLabInit(names any, k int64, lab any) any {
	if (names == nil) {
		return lab
	} else {
		return xaAirSroaLabInit(alTail(names), alWrap((k + 1)), alPut(lab, alHead(names), k))
	}
}

// One label sweep: both ends of each pair take the smaller label. Returns (lab . changed).
func xaAirSroaLabSweep(pairs any, lab any, chg any) any {
	if (pairs == nil) {
		return alCons(lab, chg)
	} else {
		p := alHead(alHead(pairs))
		q := alTail(alHead(pairs))
		a := alGet(lab, p)
		b := alGet(lab, q)
		if (a == b) {
			return xaAirSroaLabSweep(alTail(pairs), lab, chg)
		} else if (a < b) {
			return xaAirSroaLabSweep(alTail(pairs), alPut(lab, q, a), true)
		} else {
			return xaAirSroaLabSweep(alTail(pairs), alPut(lab, p, b), true)
		}
	}
}

// Connected-component labels of the flow pairs (bounded sweeps; an unconverged split only forms smaller groups).
func xaAirSroaLabFix(pairs any, lab any, fuel int64) any {
	r := xaAirSroaLabSweep(pairs, lab, nil)
	if (alTruthy(alTail(r)) && (fuel > 0)) {
		return xaAirSroaLabFix(pairs, alHead(r), alWrap((fuel - 1)))
	} else {
		return alHead(r)
	}
}

// Surviving candidates grouped by label: label -> list of names.
func xaAirSroaLabGroups(names any, lab any, cand any, acc any) any {
	if (names == nil) {
		return acc
	} else if (!(alHas(cand, alHead(names)))) {
		return xaAirSroaLabGroups(alTail(names), lab, cand, acc)
	} else {
		l := alGet(lab, alHead(names))
		return xaAirSroaLabGroups(
			alTail(names),
			lab,
			cand,
			alPut(acc, l, alCons(alHead(names), alGet(acc, l))),
		)
	}
}

// Feeding roots of argument `j` of the edges `es` (a set) and whether an entry value feeds it. Returns (fs . ext).
func xaAirSroaGfEs(es any, j any, alias any, roots any, cand any, fs any, ext any) any {
	if (es == nil) {
		return alCons(fs, ext)
	} else {
		op := nth(j, alTail(alHead(es)))
		cl := xaAirSroaArgClass(op, alHead(alHead(es)), alias, roots, cand, true)
		return xaAirSroaGfEs(
			alTail(es),
			j,
			alias,
			roots,
			cand,
			func() any { if alEq(cl, alSym("root")) { return alPut(fs, alGet(alias, xaAirSroaVname(op)), true) }; return fs }(),
			alOr(ext, func() any { return alEq(cl, alSym("ext")) }),
		)
	}
}

// Feeding roots and entry-value flag of the parameters `ps` of one group. Returns (fs . ext).
func xaAirSroaGf(ps any, inc any, alias any, roots any, cand any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		pj := alGet(cand, alHead(ps))
		return xaAirSroaGf(
			alTail(ps),
			inc,
			alias,
			roots,
			cand,
			xaAirSroaGfEs(alGet(inc, alHead(pj)), alTail(pj), alias, roots, cand, alHead(acc), alTail(acc)),
		)
	}
}

// True when every slot of `keys` has the same type in slot maps `a` and `b`.
func xaAirSroaSlotsMatch(keys any, a any, b any) any {
	if (keys == nil) {
		return true
	} else if (!(alHas(b, alHead(keys)) &&
		alEqual(alHead(alGet(a, alHead(keys))), alHead(alGet(b, alHead(keys)))))) {
		return nil
	} else {
		return xaAirSroaSlotsMatch(alTail(keys), a, b)
	}
}

// True when every feeding root of `fs` has the kind, pointer tag, header and slot layout of `r0`.
func xaAirSroaShapesOk(fs any, roots any, r0 any) any {
	if (fs == nil) {
		return true
	} else {
		r := alGet(roots, alHead(fs))
		return alAnd(
			alEqual(xaAirSroaRKind(r), xaAirSroaRKind(r0)),
			func() any {
				return alAnd(
					alEqual(xaAirSroaRTag(r), xaAirSroaRTag(r0)),
					func() any {
						return alAnd(
							alEqual(xaAirSroaRHdr(r), xaAirSroaRHdr(r0)),
							func() any {
								return alAnd(
									(alLen(xaAirSroaRSlots(r)) == alLen(xaAirSroaRSlots(r0))),
									func() any {
										return alAnd(
											xaAirSroaSlotsMatch(mapKeys(xaAirSroaRSlots(r0)), xaAirSroaRSlots(r0), xaAirSroaRSlots(r)),
											func() any {
												return xaAirSroaShapesOk(alTail(fs), roots, r0)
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

// Constant of slot `k` agreed on by every feeding root of `fs`, or nil.
func xaAirSroaSlotConst(fs any, roots any, k any, cvm any, c any) any {
	if (fs == nil) {
		return c
	} else {
		x := xaAirSroaOpConst(alTail(alGet(xaAirSroaRSlots(alGet(roots, alHead(fs))), k)), cvm)
		if ((x == nil) || ((!(c == nil)) && (!(alEqual(x, c))))) {
			return nil
		} else {
			return xaAirSroaSlotConst(alTail(fs), roots, k, cvm, x)
		}
	}
}

// Splits the slots of the group shape into `(consts . fields)`: consts maps a slot to `(type . immediate)`, fields lists
// the varying `(slot . type)` in slot order.
func xaAirSroaSlotSplit(keys any, r0 any, fs any, roots any, cvm any, consts any, fields any) any {
	if (keys == nil) {
		return alCons(consts, reverse(fields))
	} else {
		k := alHead(keys)
		ty := alHead(alGet(xaAirSroaRSlots(r0), k))
		c := xaAirSroaSlotConst(fs, roots, k, cvm, nil)
		if (c == nil) {
			return xaAirSroaSlotSplit(alTail(keys), r0, fs, roots, cvm, consts, alCons(alCons(k, ty), fields))
		} else {
			return xaAirSroaSlotSplit(alTail(keys), r0, fs, roots, cvm, alPut(consts, k, alCons(ty, c)), fields)
		}
	}
}

// True when block `bname` lies on a CFG cycle (it is reachable from one of its successors).
func xaAirSroaOnCycleP(bname any, blocks any, blkidx any) any {
	bi := alGet(blkidx, bname)
	return ((!(bi == nil)) &&
		alHas(xaAirSroaReach(
			xaAirSroaSuccNames(alVecRef(blocks, bi), map[any]any{}),
			blocks,
			blkidx,
			map[any]any{},
			map[any]any{},
		), bname))
}

// True when some parameter of `ps` belongs to a block on a CFG cycle (the group is loop-carried).
func xaAirSroaLoopGrpP(ps any, cand any, blocks any, blkidx any) any {
	if (ps == nil) {
		return nil
	} else if alTruthy(xaAirSroaOnCycleP(alHead(alGet(cand, alHead(ps))), blocks, blkidx)) {
		return true
	} else {
		return xaAirSroaLoopGrpP(alTail(ps), cand, blocks, blkidx)
	}
}

// One phi group `(ps fs fields consts r0 ext)` from a component `ps`, or nil without a uniformly shaped feeding root, a
// parameter on a CFG cycle, or (unless `ext-ok`) with an entry value feeding it.
func xaAirSroaMkGroup(ps any, bx any, inc any, alias any, roots any, cand any, cvm any, extOk any) any {
	fe := xaAirSroaGf(ps, inc, alias, roots, cand, alCons(map[any]any{}, nil))
	fs := mapKeys(alHead(fe))
	r0 := func() any { if (fs == nil) { return nil }; return alGet(roots, alHead(fs)) }()
	if ((r0 == nil) ||
		(alTruthy(alTail(fe)) && (!alTruthy(extOk))) ||
		(!(alTruthy(xaAirSroaShapesOk(fs, roots, r0)))) ||
		(!(alTruthy(xaAirSroaLoopGrpP(ps, cand, alHead(bx), alTail(bx)))))) {
		return nil
	} else {
		sp := func() any { if alEqual(xaAirSroaRKind(r0), "pair") { return alCons(map[any]any{}, []any{alCons(-1, "val"), alCons(-2, "val")}) }; return xaAirSroaSlotSplit(mapKeys(xaAirSroaRSlots(r0)), r0, fs, roots, cvm, map[any]any{}, nil) }()
		if (xaListLen(alTail(sp)) > 16) {
			return nil
		} else {
			return []any{ps, fs, alTail(sp), alHead(sp), r0, alTail(fe)}
		}
	}
}

// Builds the groups of every component label of `labs`.
func xaAirSroaMkGroups(labs any, gm any, bx any, inc any, alias any, roots any, cand any, cvm any, extOk any, acc any) any {
	if (labs == nil) {
		return acc
	} else {
		g := xaAirSroaMkGroup(alGet(gm, alHead(labs)), bx, inc, alias, roots, cand, cvm, extOk)
		return xaAirSroaMkGroups(
			alTail(labs),
			gm,
			bx,
			inc,
			alias,
			roots,
			cand,
			cvm,
			extOk,
			func() any { if (g == nil) { return acc }; return alCons(g, acc) }(),
		)
	}
}

// Phi groups of a function: candidate parameters every incoming edge feeds with a root alias or another candidate
// (greatest fixed point), split into connected components. Returns `(cand . groups)`.
func xaAirSroaGroups(blocks any, nb any, inc any, badt any, alias any, roots any, cvm any, extOk any) any {
	cand0 := xaAirSroaGcBlocks(blocks, 0, nb, inc, badt, alias, map[any]any{})
	names := mapKeys(cand0)
	n := alWrap((xaListLen(names) + 1))
	if (names == nil) {
		return alCons(cand0, nil)
	} else {
		cand := xaAirSroaGcFix(names, inc, alias, roots, cand0, extOk, n)
		pairs := xaAirSroaGcPairs(names, inc, cand, nil)
		lab := xaAirSroaLabFix(pairs, xaAirSroaLabInit(names, 0, map[any]any{}), n)
		gm := xaAirSroaLabGroups(names, lab, cand, map[any]any{})
		return alCons(cand, xaAirSroaMkGroups(
			mapKeys(gm),
			gm,
			alCons(blocks, xaAirSroaBlkidx(blocks, 0, nb, map[any]any{})),
			inc,
			alias,
			roots,
			cand,
			cvm,
			extOk,
			nil,
		))
	}
}

// Field specs `((slot type name) ...)` of group parameter `p` with fresh names. Returns (specs . taken).
func xaAirSroaFnames(fields any, p any, vt any, taken any, k int64, acc any) any {
	if (fields == nil) {
		return alCons(reverse(acc), taken)
	} else {
		nm := xaAirOptLicmFresh(p, "_sr", k, vt, taken)
		return xaAirSroaFnames(
			alTail(fields),
			p,
			vt,
			alPut(taken, nm, true),
			alWrap((k + 1)),
			alCons([]any{alHead(alHead(fields)), alTail(alHead(fields)), nm}, acc),
		)
	}
}

// Slot map of a group parameter's root record: the constants plus one field variable per spec.
func xaAirSroaSpecSlots(specs any, slots any) any {
	if (specs == nil) {
		return slots
	} else {
		return xaAirSroaSpecSlots(
			alTail(specs),
			alPut(slots, nth(0, alHead(specs)), alCons(nth(1, alHead(specs)), []any{alSym("var"), nth(2, alHead(specs))})),
		)
	}
}

// Root record of a group parameter: the group shape read through its field variables (no defining instruction).
func xaAirSroaPseudoRoot(r0 any, consts any, specs any) any {
	if alEqual(xaAirSroaRKind(r0), "pair") {
		return xaAirSroaMkRoot(
			"pair",
			1,
			nil,
			map[any]any{},
			[]any{[]any{alSym("var"), nth(2, nth(0, specs))}, []any{alSym("var"), nth(2, nth(1, specs))}},
			nil,
			nil,
			nil,
		)
	} else {
		return xaAirSroaMkRoot(
			xaAirSroaRKind(r0),
			xaAirSroaRTag(r0),
			xaAirSroaRHdr(r0),
			xaAirSroaSpecSlots(specs, consts),
			nil,
			nil,
			nil,
			nil,
		)
	}
}

// Adds the parameters of group `g` (number `gid`) to the extension `(roots names gmap gfeed gmem psplit taken)`.
func xaAirSroaGxParams(ps any, g any, gid any, cand any, vt any, gx any) any {
	if (ps == nil) {
		return gx
	} else {
		p := alHead(ps)
		fr := xaAirSroaFnames(nth(2, g), p, vt, nth(6, gx), 0, nil)
		pj := alGet(cand, p)
		return xaAirSroaGxParams(
			alTail(ps),
			g,
			gid,
			cand,
			vt,
			[]any{
				alPut(nth(0, gx), p, xaAirSroaPseudoRoot(nth(4, g), nth(3, g), alHead(fr))),
				alCons(p, nth(1, gx)),
				alPut(nth(2, gx), p, gid),
				nth(3, gx),
				nth(4, gx),
				alCons([]any{p, alHead(pj), alTail(pj), alHead(fr)}, nth(5, gx)),
				alTail(fr),
			},
		)
	}
}

// Records group `gid` as a group of each feeding root of `fs`.
func xaAirSroaGxFeed(fs any, gid any, gfeed any) any {
	if (fs == nil) {
		return gfeed
	} else {
		return xaAirSroaGxFeed(
			alTail(fs),
			gid,
			alPut(gfeed, alHead(fs), alCons(gid, alGet(gfeed, alHead(fs)))),
		)
	}
}

// Adds every group of `gs` to the extension.
func xaAirSroaGxLoop(gs any, gid int64, cand any, vt any, gx any) any {
	if (gs == nil) {
		return gx
	} else {
		g := alHead(gs)
		gx1 := xaAirSroaGxParams(nth(0, g), g, gid, cand, vt, gx)
		return xaAirSroaGxLoop(
			alTail(gs),
			alWrap((gid + 1)),
			cand,
			vt,
			[]any{
				nth(0, gx1),
				nth(1, gx1),
				nth(2, gx1),
				xaAirSroaGxFeed(nth(1, g), gid, nth(3, gx1)),
				alPut(nth(4, gx1), gid, alCons(nth(0, g), nth(1, g))),
				nth(5, gx1),
				nth(6, gx1),
			},
		)
	}
}

// Phi-group extension of the discovered roots: `(roots names gmap gfeed gmem psplit taken)`, where group parameters
// become roots of their own read through fresh field variables.
func xaAirSroaGx(blocks any, nb any, cfg any, alias any, disc any) any {
	gr := xaAirSroaGroups(
		blocks,
		nb,
		xaAirSroaIncSrc(blocks, 0, nb, map[any]any{}),
		alTail(cfg),
		alias,
		nth(0, disc),
		xaAirSroaCvScan(blocks, 0, nb, map[any]any{}),
		nil,
	)
	gx0 := []any{
		nth(0, disc),
		nth(1, disc),
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
		map[any]any{},
	}
	if (alTail(gr) == nil) {
		return gx0
	} else {
		return xaAirSroaGxLoop(alTail(gr), 0, alHead(gr), xaAirSroaDefnames(blocks, 0, nb, map[any]any{}), gx0)
	}
}

// Gives a function whose entry block is a loop header a fresh parameter-passing entry block (`fn` when it is not).
func xaAirSroaEntrySplit(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	inc := alHead(xaAirSroaCfgLoop(blocks, 0, nb, map[any]any{}, map[any]any{}))
	if (!(alHas(inc, xaAirBlkName(alVecRef(blocks, 0))))) {
		return fn
	} else {
		return xaAirOptRebuildFn(
			fn,
			xaAirListToVec(
				xaAirOptLicmEntryPre(
					xaAirOptLicmVecToList(blocks, alWrap((nb - 1)), nil),
					nil,
					xaAirSroaBlkidx(blocks, 0, nb, map[any]any{}),
					xaAirSroaDefnames(blocks, 0, nb, map[any]any{}),
				),
			),
		)
	}
}

// Versioned group parameters of the groups `gs` fed by an entry value: block name -> (index -> group).
func xaAirSroaVpMap(gs any, cand any, vp any) any {
	if (gs == nil) {
		return vp
	} else {
		return xaAirSroaVpMap(
			alTail(gs),
			cand,
			func() any { if alTruthy(nth(5, alHead(gs))) { return xaAirSroaVpParams(nth(0, alHead(gs)), alHead(gs), cand, vp) }; return vp }(),
		)
	}
}

// Adds each parameter of group `g` to the versioning map.
func xaAirSroaVpParams(ps any, g any, cand any, vp any) any {
	if (ps == nil) {
		return vp
	} else {
		pj := alGet(cand, alHead(ps))
		m := alGet(vp, alHead(pj))
		return xaAirSroaVpParams(
			alTail(ps),
			g,
			cand,
			alPut(vp, alHead(pj), alPut(func() any { if (m == nil) { return map[any]any{} }; return m }(), alTail(pj), g)),
		)
	}
}

// Versioning plan `(vp alias roots tails)` of a function, or nil when no group needs a guard or the function has
// handlers or instruction-level block targets. Unknown values may enter from the entry block or from the
// tail of an earlier version guard (`tails`: block index -> failure edge).
func xaAirSroaVplan(fn any, tailsOk any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	disc := xaAirSroaDiscover(blocks, nb)
	cfg := xaAirSroaCfgLoop(blocks, 0, nb, map[any]any{}, map[any]any{})
	if ((nth(1, disc) == nil) || (!(alLen(alTail(cfg)) == 1))) {
		return nil
	} else {
		af := xaAirSroaAliasFix(
			blocks,
			alHead(cfg),
			alTail(cfg),
			nth(2, disc),
			xaAirSroaSeedAlias(nth(1, disc), map[any]any{}),
			map[any]any{},
			8,
		)
		inc := xaAirSroaIncSrc(blocks, 0, nb, map[any]any{})
		tails := func() any { if alTruthy(tailsOk) { return xaAirSroaVgTails(blocks, 1, nb, inc, map[any]any{}) }; return map[any]any{} }()
		gr := xaAirSroaGroups(
			blocks,
			nb,
			inc,
			alTail(cfg),
			alHead(af),
			nth(0, disc),
			xaAirSroaCvScan(blocks, 0, nb, map[any]any{}),
			alPut(tails, 0, true),
		)
		vp := xaAirSroaVpMap(alTail(gr), alHead(gr), map[any]any{})
		if (alLen(vp) == 0) {
			return nil
		} else {
			return []any{vp, alHead(af), nth(0, disc), tails}
		}
	}
}

// True when every instruction of `insts` is a side-effect-free guard or copy operation of a version guard chain.
func xaAirSroaVgPureP(insts any, i int64, n int64) any {
	if (i >= n) {
		return true
	} else {
		op := alStr(xaAirInstOp(alVecRef(insts, i)))
		return alAnd(
			(alEqual(op, "l.load") ||
				alEqual(op, "h.refine") ||
				alEqual(op, "h.is") ||
				alEqual(op, "h.const") ||
				alEqual(op, "h.car") ||
				alEqual(op, "h.cdr") ||
				alEqual(op, "l.eq") ||
				alEqual(op, "h.eq") ||
				alEqual(op, "l.alloc") ||
				alEqual(op, "l.store") ||
				alEqual(op, "l.tag") ||
				alEqual(op, "h.cons") ||
				alEqual(op, "h.vec.new") ||
				alEqual(op, "l.add")),
			func() any {
				return xaAirSroaVgPureP(insts, alWrap((i + 1)), n)
			},
		)
	}
}

// Failure edge of a version guard tail: block `b` named `sroa_vg*` ending in a jump, with one predecessor ending in a
// guard `br` to it, both holding only guard and copy instructions. Returns the failure edge or nil.
func xaAirSroaVgTail(blocks any, b any, inc any) any {
	blk := alVecRef(blocks, b)
	bn := xaAirBlkName(blk)
	es := alGet(inc, bn)
	pb := func() any { if (pairp(es) && (alTail(es) == nil)) { return alVecRef(blocks, alHead(alHead(es))) }; return nil }()
	pt := func() any { if (pb == nil) { return nil }; return xaAirBlkTerm(pb) }()
	pa := func() any { if (pt == nil) { return nil }; return xaAirTermArgs(pt) }()
	if ((alLen(bn) > 7) &&
		alEqual(alSub(bn, 0, 7), "sroa_vg") &&
		alEqual(alStr(xaAirTermOp(xaAirBlkTerm(blk))), "jump") &&
		(!(pt == nil)) &&
		alEqual(alStr(xaAirTermOp(pt)), "br") &&
		(xaListLen(pa) == 3) &&
		alEqual(nth(1, nth(1, pa)), bn) &&
		alEq(xaAirVOpTag(nth(2, pa)), alSym("blk-ref")) &&
		(!(alEqual(nth(1, nth(2, pa)), bn))) &&
		alTruthy(xaAirSroaVgPureP(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk)))) &&
		alTruthy(xaAirSroaVgPureP(xaAirBlkInsts(pb), 0, alLen(xaAirBlkInsts(pb))))) {
		return nth(2, pa)
	} else {
		return nil
	}
}

// Version guard tails of blocks `b`..: block index -> failure edge.
func xaAirSroaVgTails(blocks any, b any, nb any, inc any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		f := xaAirSroaVgTail(blocks, b, inc)
		return xaAirSroaVgTails(
			blocks,
			alWrap((b + 1)),
			nb,
			inc,
			func() any { if (f == nil) { return acc }; return alPut(acc, b, f) }(),
		)
	}
}

// Second chance for a function the plain round left unchanged: versions its loops whose phi groups an unknown entry
// value also feeds, kept only when SROA then replaces every guard-built copy.
func xaAirSroaVersionTry(fn any, tailsOk any) any {
	d := xaAirSroaDiscover(xaAirFnBlocks(fn), alLen(xaAirFnBlocks(fn)))
	if (nth(1, d) == nil) {
		return fn
	} else {
		fn1 := xaAirSroaEntrySplit(fn)
		vx := xaAirSroaVplan(fn1, tailsOk)
		if (vx == nil) {
			return fn
		} else {
			b1 := xaAirFnBlocks(fn1)
			full := xaAirSroaVeAnyP(xaAirTermArgs(xaAirBlkTerm(alVecRef(b1, 0))), vx)
			vr := func() any {
				if (!alTruthy(full)) {
					return xaAirSroaChainExtend(fn1, vx)
				} else if (xaAirSroaNInsts(b1, 0, alLen(b1), 0) <= 400) {
					return xaAirSroaVersion(fn1, vx)
				} else {
					return nil
				}
			}()
			r := func() any { if (vr == nil) { return fn }; return xaAirSroaRoundCore(alHead(vr)) }()
			bs := xaAirFnBlocks(r)
			if ((!(vr == nil)) &&
				(!(alEq(r, alHead(vr)))) &&
				(!(alTruthy(xaAirSroaAnyInP(alTail(vr), xaAirSroaDefnames(bs, 0, alLen(bs), map[any]any{})))))) {
				return r
			} else {
				return fn
			}
		}
	}
}

// Names an instruction list defines, pushed onto `acc`.
func xaAirSroaInstsDefs(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirSroaInstsDefs(
			insts,
			alWrap((i + 1)),
			n,
			xaAirSroaDstNames(xaAirInstDsts(alVecRef(insts, i)), acc),
		)
	}
}

// Destination (or parameter) names of `ds`, pushed onto `acc`.
func xaAirSroaDstNames(ds any, acc any) any {
	if (ds == nil) {
		return acc
	} else {
		return xaAirSroaDstNames(alTail(ds), alCons(nth(0, alHead(ds)), acc))
	}
}

// Renaming map entries `name -> (var fresh)` for the names `ns`. Returns (vm . taken).
func xaAirSroaClNames(ns any, vt any, vm any, taken any) any {
	if (ns == nil) {
		return alCons(vm, taken)
	} else {
		nn := xaAirOptLicmFresh(alHead(ns), "_ov", 0, vt, taken)
		return xaAirSroaClNames(
			alTail(ns),
			vt,
			alPut(vm, alHead(ns), []any{alSym("var"), nn}),
			alPut(taken, nn, true),
		)
	}
}

// Clone maps of blocks `b`.. (block and SSA names to fresh `_ov` names). Returns (vm bm bi taken).
func xaAirSroaClMaps(blocks any, b any, nb any, vt any, bi any, vm any, bm any, taken any) any {
	if (b >= nb) {
		return []any{vm, bm, bi, taken}
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		bn := xaAirOptLicmFreshBlk(alCat(xaAirBlkName(blk), "_ov"), 0, bi)
		r := xaAirSroaClNames(
			xaAirSroaInstsDefs(insts, 0, alLen(insts), xaAirSroaDstNames(xaAirBlkParams(blk), nil)),
			vt,
			vm,
			taken,
		)
		return xaAirSroaClMaps(
			blocks,
			alWrap((b + 1)),
			nb,
			vt,
			alPut(bi, bn, true),
			alHead(r),
			alPut(bm, xaAirBlkName(blk), bn),
			alTail(r),
		)
	}
}

// Variable operands renamed through `vm`.
func xaAirSroaClVars(ops any, vm any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		r := func() any { if alEq(xaAirVOpTag(alHead(ops)), alSym("var")) { return alGet(vm, nth(1, alHead(ops))) }; return nil }()
		return xaAirSroaClVars(
			alTail(ops),
			vm,
			alCons(func() any { if (r == nil) { return alHead(ops) }; return r }(), acc),
		)
	}
}

// Block reference retargeted through `bm` with renamed arguments.
func xaAirSroaClRef(op any, vm any, bm any) any {
	n := alGet(bm, nth(1, op))
	return []any{
		alSym("blk-ref"),
		func() any { if (n == nil) { return nth(1, op) }; return n }(),
		xaAirSroaClVars(nth(2, op), vm, nil),
	}
}

// Operands renamed through the clone maps (block references and switch arms included).
func xaAirSroaClOps(ops any, vm any, bm any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		return xaAirSroaClOps(
			alTail(ops),
			vm,
			bm,
			alCons(func() any {
				if alEq(tag, alSym("var")) {
					return alHead(xaAirSroaClVars([]any{op}, vm, nil))
				} else if alEq(tag, alSym("blk-ref")) {
					return xaAirSroaClRef(op, vm, bm)
				} else if (alEq(tag, alSym("sw-arm")) && alEq(xaAirVOpTag(nth(2, op)), alSym("blk-ref"))) {
					return []any{alSym("sw-arm"), nth(1, op), xaAirSroaClRef(nth(2, op), vm, bm)}
				} else {
					return op
				}
			}(), acc),
		)
	}
}

// Renamed destinations or parameters: the name from `vm`, the type and the facts (`len-of` renamed) kept.
func xaAirSroaClDsts(ds any, vm any, acc any) any {
	if (ds == nil) {
		return reverse(acc)
	} else {
		d := alHead(ds)
		nn := nth(1, alGet(vm, nth(0, d)))
		rest := func() any { if (pairp(alTail(d)) && pairp(alTail(alTail(d)))) { return []any{nth(1, d), xaAirSroaFacts(nth(2, d), vm, map[any]any{}, nil)} }; return alTail(d) }()
		return xaAirSroaClDsts(alTail(ds), vm, alCons(alCons(nn, rest), acc))
	}
}

// Renamed copy of an instruction vector.
func xaAirSroaClInsts(insts any, i any, n any, vm any, bm any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(insts, i)
		return xaAirSroaClInsts(
			insts,
			alWrap((i + 1)),
			n,
			vm,
			bm,
			alCons(xaAirMkInst(
				xaAirSroaClDsts(xaAirInstDsts(ins), vm, nil),
				xaAirInstOp(ins),
				xaAirSroaClOps(xaAirInstArgs(ins), vm, bm, nil),
				xaAirSroaFacts(xaAirInstFacts(ins), vm, map[any]any{}, nil),
				xaAirInstSrc(ins),
				xaAirInstAttrs(ins),
			), acc),
		)
	}
}

// Renamed copies of blocks `b`.. (the original loop version a failed entry guard runs).
func xaAirSroaClBlocks(blocks any, b any, nb any, vm any, bm any, acc any) any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		insts := xaAirBlkInsts(blk)
		return xaAirSroaClBlocks(
			blocks,
			alWrap((b + 1)),
			nb,
			vm,
			bm,
			alCons(xaAirMkBlk(
				-1,
				alGet(bm, xaAirBlkName(blk)),
				xaAirSroaClDsts(xaAirBlkParams(blk), vm, nil),
				xaAirSroaClInsts(insts, 0, alLen(insts), vm, bm, nil),
				xaAirMkTerm(
					xaAirTermOp(term),
					xaAirSroaClOps(xaAirTermArgs(term), vm, bm, nil),
					xaAirTermSrc(term),
					xaAirTermAttrs(term),
				),
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Guard builder state `(vt taken bi cnt blocks records cur-name cur-insts)`: fresh SSA name `<base><n>`.
func xaAirSroaVgFresh(base any, st any) any {
	nm := xaAirOptLicmFresh(base, "", nth(3, st), nth(0, st), nth(1, st))
	return alCons(nm, []any{
		nth(0, st),
		alPut(nth(1, st), nm, true),
		nth(2, st),
		alWrap((nth(3, st) + 1)),
		nth(4, st),
		nth(5, st),
		nth(6, st),
		nth(7, st),
	})
}

// Fresh guard block name; returns (name . st).
func xaAirSroaVgFreshBlk(st any) any {
	nm := xaAirOptLicmFreshBlk("sroa_vg", nth(3, st), nth(2, st))
	return alCons(nm, []any{
		nth(0, st),
		nth(1, st),
		alPut(nth(2, st), nm, true),
		alWrap((nth(3, st) + 1)),
		nth(4, st),
		nth(5, st),
		nth(6, st),
		nth(7, st),
	})
}

// Appends an instruction to the current guard block.
func xaAirSroaVgEmit(ins any, st any) any {
	return []any{
		nth(0, st),
		nth(1, st),
		nth(2, st),
		nth(3, st),
		nth(4, st),
		nth(5, st),
		nth(6, st),
		alCons(ins, nth(7, st)),
	}
}

// Emits `(= (<fresh> ty) (op args...))`; returns (var . st).
func xaAirSroaVgDef(base any, ty any, op any, args any, st any) any {
	nr := xaAirSroaVgFresh(base, st)
	return alCons([]any{alSym("var"), alHead(nr)}, xaAirSroaVgEmit(xaAirMkInst([]any{[]any{alHead(nr), ty}}, op, args, nil, nil, nil), alTail(nr)))
}

// Ends the current guard block with `term` and opens block `next` (nil for none).
func xaAirSroaVgClose(term any, next any, st any) any {
	blk := xaAirMkBlk(-1, nth(6, st), nil, xaAirListToVec(reverse(nth(7, st))), term, nil)
	return []any{
		nth(0, st),
		nth(1, st),
		nth(2, st),
		nth(3, st),
		alCons(blk, nth(4, st)),
		nth(5, st),
		next,
		nil,
	}
}

// Ends the current guard block with `br cnd next fail` and continues in a fresh block `next`.
func xaAirSroaVgBr(cnd any, fail any, st any) any {
	nr := xaAirSroaVgFreshBlk(st)
	return xaAirSroaVgClose(
		xaAirMkTerm("br", []any{cnd, []any{alSym("blk-ref"), alHead(nr), nil}, fail}, nil, nil),
		alHead(nr),
		alTail(nr),
	)
}

// Emits one equality check per constant slot of `keys` on the refined entry value `ur`, failing to `fail`.
func xaAirSroaVgConsts(keys any, consts any, ur any, fail any, st any) any {
	if (keys == nil) {
		return st
	} else {
		c := alGet(consts, alHead(keys))
		ty := alHead(c)
		x := xaAirSroaVgDef(
			"sroa_vf",
			ty,
			"l.load",
			[]any{[]any{alSym("imm-type"), ty}, ur, []any{alSym("imm-i"), alHead(keys)}},
			st,
		)
		e := func() any {
			if alEqual(ty, "val") {
				y := xaAirSroaVgDef("sroa_vc", "val", "h.const", []any{alTail(c)}, alTail(x))
				return xaAirSroaVgDef("sroa_vk", "b1", "h.eq", []any{alHead(x), alHead(y)}, alTail(y))
			} else {
				return xaAirSroaVgDef("sroa_vk", "b1", "l.eq", []any{alHead(x), alTail(c)}, alTail(x))
			}
		}()
		return xaAirSroaVgConsts(alTail(keys), consts, ur, fail, xaAirSroaVgBr(alHead(e), fail, alTail(e)))
	}
}

// Loads the varying fields of the refined entry value `ur`. Returns (slot -> (type . var) . st).
func xaAirSroaVgLoads(fields any, ur any, st any, vals any) any {
	if (fields == nil) {
		return alCons(vals, st)
	} else {
		k := alHead(alHead(fields))
		ty := alTail(alHead(fields))
		x := xaAirSroaVgDef(
			"sroa_vf",
			ty,
			"l.load",
			[]any{[]any{alSym("imm-type"), ty}, ur, []any{alSym("imm-i"), k}},
			st,
		)
		return xaAirSroaVgLoads(alTail(fields), ur, alTail(x), alPut(vals, k, alCons(ty, alHead(x))))
	}
}

// Operand `(type . op)` of slot `k` for the copy: a loaded field, an `h.const` of a `val` constant or the immediate.
func xaAirSroaVgSlotOp(k any, vals any, consts any, st any) any {
	v := alGet(vals, k)
	c := alGet(consts, k)
	if (!(v == nil)) {
		return alCons(v, st)
	} else if alEqual(alHead(c), "val") {
		r := xaAirSroaVgDef("sroa_vc", "val", "h.const", []any{alTail(c)}, st)
		return alCons(alCons("val", alHead(r)), alTail(r))
	} else {
		return alCons(c, st)
	}
}

// Emits the initializing stores of a raw copy `p` for the slots `keys`.
func xaAirSroaVgStores(keys any, p any, vals any, consts any, st any) any {
	if (keys == nil) {
		return st
	} else {
		o := xaAirSroaVgSlotOp(alHead(keys), vals, consts, st)
		return xaAirSroaVgStores(
			alTail(keys),
			p,
			vals,
			consts,
			xaAirSroaVgEmit(
				xaAirMkInst(
					nil,
					"l.store",
					[]any{
						[]any{alSym("imm-type"), alHead(alHead(o))},
						p,
						[]any{alSym("imm-i"), alWrap((alHead(keys) + 5))},
						alTail(alHead(o)),
					},
					nil,
					nil,
					nil,
				),
				alTail(o),
			),
		)
	}
}

// Emits the elements `k`.. of a boxed vector copy and the `h.vec.new`. Returns (var . st).
func xaAirSroaVgVec(n any, k any, vals any, consts any, st any, acc any) any {
	if (k >= n) {
		return xaAirSroaVgDef("sroa_vr", "val", "h.vec.new", reverse(acc), st)
	} else {
		o := xaAirSroaVgSlotOp(alWrap((11 + alWrap((k * 8)))), vals, consts, st)
		return xaAirSroaVgVec(n, alWrap((k + 1)), vals, consts, alTail(o), alCons(alTail(alHead(o)), acc))
	}
}

// Emits a fresh record of group `g`'s shape holding the fields of the refined entry value `ur`. Returns (var . st).
func xaAirSroaVgBuild(ur any, g any, st any) any {
	r0 := nth(4, g)
	ld := xaAirSroaVgLoads(nth(2, g), ur, st, map[any]any{})
	if (nth(5, r0) == nil) {
		return xaAirSroaVgVec(xaAirSroaVecLen(r0), 0, alHead(ld), nth(3, g), alTail(ld), nil)
	} else {
		hdr := xaAirSroaRHdr(r0)
		p := xaAirSroaVgDef(
			"sroa_vp",
			"ptr",
			"l.alloc",
			[]any{[]any{alSym("imm-i"), alWrap(alDiv(hdr, 256))}, []any{alSym("imm-i"), hdr}},
			alTail(ld),
		)
		s1 := xaAirSroaVgStores(mapKeys(xaAirSroaRSlots(r0)), alHead(p), alHead(ld), nth(3, g), alTail(p))
		return xaAirSroaVgDef("sroa_vr", "val", "l.tag", []any{alHead(p), []any{alSym("imm-i"), 5}}, s1)
	}
}

// Emits the guard and copy of entry value `u` for group `g`: kind and exact header tests, constant slot checks, field
// loads and a fresh record of the group shape, any failed test jumping to `fail`. Returns (var . st).
func xaAirSroaVgExt(u any, g any, fail any, st any) any {
	r0 := nth(4, g)
	k := xaAirSroaRKind(r0)
	c1 := xaAirSroaVgDef("sroa_vk", "b1", "h.is", []any{[]any{alSym("imm-kind"), k}, u}, st)
	ur := xaAirSroaVgDef(
		"sroa_vu",
		"val",
		"h.refine",
		[]any{u, []any{alSym("imm-fact"), []any{"kind", k}}},
		xaAirSroaVgBr(alHead(c1), fail, alTail(c1)),
	)
	if alEqual(k, "pair") {
		a := xaAirSroaVgDef("sroa_vf", "val", "h.car", []any{alHead(ur)}, alTail(ur))
		d := xaAirSroaVgDef("sroa_vf", "val", "h.cdr", []any{alHead(ur)}, alTail(a))
		return xaAirSroaVgDef("sroa_vr", "val", "h.cons", []any{alHead(a), alHead(d)}, alTail(d))
	} else {
		h := xaAirSroaVgDef(
			"sroa_vh",
			"i64",
			"l.load",
			[]any{
				[]any{alSym("imm-type"), "i64"},
				alHead(ur),
				[]any{alSym("imm-i"), alWrap((0 - xaAirSroaRTag(r0)))},
			},
			alTail(ur),
		)
		c2 := xaAirSroaVgDef(
			"sroa_vk",
			"b1",
			"l.eq",
			[]any{alHead(h), []any{alSym("imm-i"), xaAirSroaRHdr(r0)}},
			alTail(h),
		)
		s3 := xaAirSroaVgConsts(
			mapKeys(nth(3, g)),
			nth(3, g),
			alHead(ur),
			fail,
			xaAirSroaVgBr(alHead(c2), fail, alTail(c2)),
		)
		return xaAirSroaVgBuild(alHead(ur), g, s3)
	}
}

// Entry-value positions `(j . group)` of one entry edge: versioned parameters fed a variable that aliases no root.
func xaAirSroaVeExts(args any, j int64, gm any, vx any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		g := func() any { if (gm == nil) { return nil }; return alGet(gm, j) }()
		nm := xaAirSroaVname(alHead(args))
		ext := ((!(g == nil)) &&
			(!(nm == nil)) &&
			(!(alHas(nth(1, vx), nm) && alHas(nth(2, vx), alGet(nth(1, vx), nm)))))
		return xaAirSroaVeExts(
			alTail(args),
			alWrap((j + 1)),
			gm,
			vx,
			func() any { if alTruthy(ext) { return alCons(alCons(j, g), acc) }; return acc }(),
		)
	}
}

// Guards and copies every entry value of `ex`. Returns (index -> copy var . st), recording the copies in `st`.
func xaAirSroaVgExts(ex any, args any, fail any, st any, subs any) any {
	if (ex == nil) {
		return alCons(subs, st)
	} else {
		j := alHead(alHead(ex))
		r := xaAirSroaVgExt(nth(j, args), alTail(alHead(ex)), fail, st)
		s1 := alTail(r)
		return xaAirSroaVgExts(
			alTail(ex),
			args,
			fail,
			[]any{
				nth(0, s1),
				nth(1, s1),
				nth(2, s1),
				nth(3, s1),
				nth(4, s1),
				alCons(nth(1, alHead(r)), nth(5, s1)),
				nth(6, s1),
				nth(7, s1),
			},
			alPut(subs, j, alHead(r)),
		)
	}
}

// Edge arguments with the guarded positions replaced by their copies.
func xaAirSroaVeSubargs(args any, j int64, subs any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		r := alGet(subs, j)
		return xaAirSroaVeSubargs(
			alTail(args),
			alWrap((j + 1)),
			subs,
			alCons(func() any { if (r == nil) { return alHead(args) }; return r }(), acc),
		)
	}
}

// Routes one edge through a guard chain when it feeds an unknown value to a versioned parameter: success copies the
// value and continues into the loop, failure takes `bm` (a fixed edge, or the clone of the target under the map `bm`).
// Returns (edge . st).
func xaAirSroaVeEdge(ref any, vx any, bm any, st any) any {
	ex := xaAirSroaVeExts(nth(2, ref), 0, alGet(nth(0, vx), nth(1, ref)), vx, nil)
	if (ex == nil) {
		return alCons(ref, st)
	} else {
		nr := xaAirSroaVgFreshBlk(st)
		s0 := alTail(nr)
		s1 := []any{nth(0, s0), nth(1, s0), nth(2, s0), nth(3, s0), nth(4, s0), nth(5, s0), alHead(nr), nil}
		gr := xaAirSroaVgExts(
			ex,
			nth(2, ref),
			func() any { if mapp(bm) { return []any{alSym("blk-ref"), alGet(bm, nth(1, ref)), nth(2, ref)} }; return bm }(),
			s1,
			map[any]any{},
		)
		jt := xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), nth(1, ref), xaAirSroaVeSubargs(nth(2, ref), 0, alHead(gr), nil)}},
			nil,
			nil,
		)
		return alCons([]any{alSym("blk-ref"), alHead(nr), nil}, xaAirSroaVgClose(jt, nil, alTail(gr)))
	}
}

// Rewrites the entry terminator operands edge by edge. Returns (ops . st).
func xaAirSroaVeOps(ops any, vx any, bm any, st any, acc any) any {
	if (ops == nil) {
		return alCons(reverse(acc), st)
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		if alEq(tag, alSym("blk-ref")) {
			r := xaAirSroaVeEdge(op, vx, bm, st)
			return xaAirSroaVeOps(alTail(ops), vx, bm, alTail(r), alCons(alHead(r), acc))
		} else if (alEq(tag, alSym("sw-arm")) && alEq(xaAirVOpTag(nth(2, op)), alSym("blk-ref"))) {
			r := xaAirSroaVeEdge(nth(2, op), vx, bm, st)
			return xaAirSroaVeOps(
				alTail(ops),
				vx,
				bm,
				alTail(r),
				alCons([]any{alSym("sw-arm"), nth(1, op), alHead(r)}, acc),
			)
		} else {
			return xaAirSroaVeOps(alTail(ops), vx, bm, st, alCons(op, acc))
		}
	}
}

// True when some edge of `ops` feeds an unknown value to a versioned parameter.
func xaAirSroaVeAnyP(ops any, vx any) any {
	if (ops == nil) {
		return nil
	} else if (alEq(xaAirVOpTag(alHead(ops)), alSym("blk-ref")) &&
		pairp(xaAirSroaVeExts(nth(2, alHead(ops)), 0, alGet(nth(0, vx), nth(1, alHead(ops))), vx, nil))) {
		return true
	} else if alEq(xaAirVOpTag(alHead(ops)), alSym("sw-arm")) {
		return xaAirSroaVeAnyP(alCons(nth(2, alHead(ops)), alTail(ops)), vx)
	} else {
		return xaAirSroaVeAnyP(alTail(ops), vx)
	}
}

// Extends the guard tails of an already versioned function: each tail edge feeding unknown values (fields an earlier
// copy loaded) to versioned parameters gets its own guard chain failing to the tail's failure edge. Returns
// (fn . copy-names).
func xaAirSroaChainExtend(fn any, vx any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	st0 := []any{
		xaAirSroaDefnames(blocks, 0, nb, map[any]any{}),
		map[any]any{},
		xaAirSroaBlkidx(blocks, 0, nb, map[any]any{}),
		0,
		nil,
		nil,
		nil,
		nil,
	}
	r := xaAirSroaCeBlocks(blocks, 0, nb, vx, st0, nil)
	return alCons(xaAirOptRebuildFn(fn, xaAirListToVec(xaAppendFast(alHead(r), reverse(nth(4, alTail(r)))))), nth(5, alTail(r)))
}

// Blocks with every guard tail terminator routed through new guard chains. Returns (blocks . st).
func xaAirSroaCeBlocks(blocks any, b any, nb any, vx any, st any, acc any) any {
	if (b >= nb) {
		return alCons(reverse(acc), st)
	} else {
		blk := alVecRef(blocks, b)
		f := alGet(nth(3, vx), b)
		term := xaAirBlkTerm(blk)
		er := func() any { if (f == nil) { return nil }; return xaAirSroaVeOps(xaAirTermArgs(term), vx, f, st, nil) }()
		return xaAirSroaCeBlocks(
			blocks,
			alWrap((b + 1)),
			nb,
			vx,
			func() any { if (er == nil) { return st }; return alTail(er) }(),
			alCons(func() any {
				if (er == nil) {
					return blk
				} else {
					return xaAirMkBlk(
						xaAirBlkId(blk),
						xaAirBlkName(blk),
						xaAirBlkParams(blk),
						xaAirBlkInsts(blk),
						xaAirMkTerm(xaAirTermOp(term), alHead(er), xaAirTermSrc(term), xaAirTermAttrs(term)),
						xaAirBlkAttrs(blk),
					)
				}
			}(), acc),
		)
	}
}

// Loop-versioned copy of `fn` under plan `vx`: the entry block, its guard chains, the blocks to optimize and a renamed
// original copy behind every failed guard. Returns (fn . copy-names).
func xaAirSroaVersion(fn any, vx any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	vt := xaAirSroaDefnames(blocks, 0, nb, map[any]any{})
	cm := xaAirSroaClMaps(
		blocks,
		1,
		nb,
		vt,
		xaAirSroaBlkidx(blocks, 0, nb, map[any]any{}),
		map[any]any{},
		map[any]any{},
		map[any]any{},
	)
	e := alVecRef(blocks, 0)
	term := xaAirBlkTerm(e)
	er := xaAirSroaVeOps(
		xaAirTermArgs(term),
		vx,
		nth(1, cm),
		[]any{vt, nth(3, cm), nth(2, cm), 0, nil, nil, nil, nil},
		nil,
	)
	ne := xaAirMkBlk(
		0,
		xaAirBlkName(e),
		xaAirBlkParams(e),
		xaAirBlkInsts(e),
		xaAirMkTerm(xaAirTermOp(term), alHead(er), xaAirTermSrc(term), xaAirTermAttrs(term)),
		xaAirBlkAttrs(e),
	)
	ob := xaAirSroaClBlocks(blocks, 1, nb, nth(0, cm), nth(1, cm), nil)
	body := alTail(xaAirOptLicmVecToList(blocks, alWrap((nb - 1)), nil))
	return alCons(xaAirOptRebuildFn(
		fn,
		xaAirListToVec(alCons(ne, xaAppendFast(body, xaAppendFast(reverse(nth(4, alTail(er))), ob)))),
	), nth(5, alTail(er)))
}

// Name -> function index of a module's functions.
func xaAirSroaFnMap(fns any, m any) any {
	if (fns == nil) {
		return m
	} else {
		return xaAirSroaFnMap(alTail(fns), alPut(m, xaAirFnName(alHead(fns)), alHead(fns)))
	}
}

// True when every attribute of a closure call site is semantic-free for a direct call: `pure`, `cap` (the inliner checks
// the callee's capabilities) or a `ret-guard` of `any`.
func xaAirSroaCloAttrsOk(attrs any) any {
	if (attrs == nil) {
		return true
	} else if (!pairp(alHead(attrs))) {
		return nil
	} else if (alEqual(alHead(alHead(attrs)), "pure") || alEqual(alHead(alHead(attrs)), "cap")) {
		return xaAirSroaCloAttrsOk(alTail(attrs))
	} else if (alEqual(alHead(alHead(attrs)), "ret-guard") && alEqual(nth(1, alHead(attrs)), "any")) {
		return xaAirSroaCloAttrsOk(alTail(attrs))
	} else {
		return nil
	}
}

// True when every parameter spec of `ps` has type `val`.
func xaAirSroaAllValP(ps any) any {
	if (ps == nil) {
		return true
	} else if (!(alEqual(alStr(xaAirVParamType(alHead(ps))), "val"))) {
		return nil
	} else {
		return xaAirSroaAllValP(alTail(ps))
	}
}

// True when `fn` can stand behind a devirtualized closure: one `val` result, `val` parameters, no instrumentation or
// special entry attribute and no variadic result.
func xaAirSroaLamOkP(fn any) any {
	return alAnd(
		(!(fn == nil)),
		func() any {
			return alAnd(
				alEqual(xaAirFnRets(fn), []any{"val"}),
				func() any {
					return alAnd(
						(!alTruthy(xaAirOptHInlineFnForbiddenAttrP(fn))),
						func() any {
							return alAnd(
								xaAirSroaAllValP(xaAirFnParams(fn)),
								func() any {
									return (xaListLen(xaAirBlkParams(alVecRef(xaAirFnBlocks(fn), 0))) == xaListLen(xaAirFnParams(fn)))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Collects `l.clo.self` results of one block's instructions into the set `s`.
func xaAirSroaSelfInsts(insts any, i any, n any, s any) any {
	if (i >= n) {
		return s
	} else {
		ins := alVecRef(insts, i)
		return xaAirSroaSelfInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if (alEqual(alStr(xaAirInstOp(ins)), "l.clo.self") && (!(xaAirSroaDst1(ins) == nil))) { return alPut(s, xaAirSroaDst1(ins), true) }; return s }(),
		)
	}
}

// Environment rewrite of one block of a lambda: capture loads become cap parameters (`subst`), `l.clo.self` and those
// loads are deleted (`dels`). Returns `(subst dels)` or nil when the closure itself is used any other way.
func xaAirSroaEnvInsts(insts any, i any, n any, b any, selfs any, ncaps any, cps any, st any) any {
	if (i >= n) {
		return st
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		hit := (alLen(xaAirSroaCountRefs(args, selfs, map[any]any{})) > 0)
		off := func() any { if (xaListLen(args) == 3) { return xaAirSroaImmInt(nth(2, args)) }; return nil }()
		k := func() any { if (off == nil) { return -1 }; return alWrap(alDiv(alWrap((off - 36)), 8)) }()
		capP := alAnd(
			hit,
			func() any {
				return (alEqual(op, "l.load") &&
					alEqual(xaAirSroaImmType(alHead(args)), "val") &&
					alHas(selfs, xaAirSroaVname(nth(1, args))) &&
					(!(off == nil)) &&
					(off >= 36) &&
					(alMod(alWrap((off - 36)), 8) == 0) &&
					(k < ncaps) &&
					(!(xaAirSroaDst1(ins) == nil)))
			},
		)
		if alEqual(op, "l.clo.self") {
			return xaAirSroaEnvInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				selfs,
				ncaps,
				cps,
				[]any{nth(0, st), alPut(nth(1, st), xaAirSroaKey(b, i), true)},
			)
		} else if (!alTruthy(hit)) {
			return xaAirSroaEnvInsts(insts, alWrap((i + 1)), n, b, selfs, ncaps, cps, st)
		} else if alTruthy(capP) {
			return xaAirSroaEnvInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				selfs,
				ncaps,
				cps,
				[]any{
					alPut(nth(0, st), xaAirSroaDst1(ins), []any{alSym("var"), nth(k, cps)}),
					alPut(nth(1, st), xaAirSroaKey(b, i), true),
				},
			)
		} else {
			return nil
		}
	}
}

// Environment rewrite over every block of a lambda (terminators may not use the closure). Returns `(subst dels)` or nil.
func xaAirSroaEnvBlocks(blocks any, b any, nb any, selfs any, ncaps any, cps any, st any) any {
	if ((st == nil) || (b >= nb)) {
		return st
	} else if (alLen(xaAirSroaCountRefs(xaAirTermArgs(xaAirBlkTerm(alVecRef(blocks, b))), selfs, map[any]any{})) > 0) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirSroaEnvBlocks(
			blocks,
			alWrap((b + 1)),
			nb,
			selfs,
			ncaps,
			cps,
			xaAirSroaEnvInsts(insts, 0, alLen(insts), b, selfs, ncaps, cps, st),
		)
	}
}

// Instructions of one block without the keys of `dels`.
func xaAirSroaKeepInsts(insts any, i any, n any, b any, dels any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirSroaKeepInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			dels,
			func() any { if alHas(dels, xaAirSroaKey(b, i)) { return acc }; return alCons(alVecRef(insts, i), acc) }(),
		)
	}
}

// Blocks without the deleted instructions; the entry block gets `pre` prepended to its parameters.
func xaAirSroaEnvRebuild(blocks any, b any, nb any, dels any, pre any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		return xaAirSroaEnvRebuild(
			blocks,
			alWrap((b + 1)),
			nb,
			dels,
			pre,
			alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				func() any { if (b == 0) { return xaAppendFast(pre, xaAirBlkParams(blk)) }; return xaAirBlkParams(blk) }(),
				xaAirSroaKeepInsts(insts, 0, alLen(insts), b, dels, nil),
				xaAirBlkTerm(blk),
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Fresh parameter specs `(name val nil)` for `n` captured values.
func xaAirSroaCapParams(n any, k int64, vt any, taken any, acc any) any {
	if (k >= n) {
		return reverse(acc)
	} else {
		nm := xaAirOptLicmFresh("sroa_cap", "", k, vt, taken)
		return xaAirSroaCapParams(
			n,
			alWrap((k + 1)),
			vt,
			alPut(taken, nm, true),
			alCons([]any{nm, "val", nil}, acc),
		)
	}
}

// Builds the function `name` taking `pre` (fresh parameter specs) before the parameters of `fn`, over `blocks`.
func xaAirSroaMkLike(fn any, name any, pre any, blocks any) any {
	return xaAirOptRebuildFn(
		xaAirMkFn(
			name,
			xaAppendFast(pre, xaAirFnParams(fn)),
			xaAirFnRets(fn),
			xaAirFnEffects(fn),
			xaAirFnCaps(fn),
			blocks,
			map[any]any{},
			nil,
			map[any]any{},
			xaAirFnAttrs(fn),
		),
		blocks,
	)
}

// Environment-unpacked copy `name` of lambda `fn` for `ncaps` captures: the captures become leading parameters and every
// capture load reads them, or nil when the lambda uses its closure any other way.
func xaAirSroaEnvFn(fn any, ncaps any, name any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	selfs := xaAirSroaSelfScan(blocks, 0, nb, map[any]any{})
	vt := xaAirSroaDefnames(blocks, 0, nb, map[any]any{})
	pre := xaAirSroaCapParams(ncaps, 0, vt, map[any]any{}, nil)
	cps := xaAirSroaDstNames(reverse(pre), nil)
	st := xaAirSroaEnvBlocks(blocks, 0, nb, selfs, ncaps, cps, []any{map[any]any{}, map[any]any{}})
	if (st == nil) {
		return nil
	} else {
		bs := xaAirSroaEnvRebuild(blocks, 0, nb, nth(1, st), pre, nil)
		return xaAirSroaMkLike(fn, name, pre, xaAirOptApplySubstBlks(bs, 0, nb, nth(0, st), nil))
	}
}

// `l.clo.self` results of every block.
func xaAirSroaSelfScan(blocks any, b any, nb any, s any) any {
	if (b >= nb) {
		return s
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirSroaSelfScan(blocks, alWrap((b + 1)), nb, xaAirSroaSelfInsts(insts, 0, alLen(insts), s))
	}
}

// Data kinds under which an unpacked lambda or specialized higher-order function is checked as an inline candidate.
func xaAirSroaCloKinds(dk any) any {
	return alPut(alPut(dk, alSym("rt-ok"), true), alSym("trap-ok"), true)
}

// Fresh module-unique name `<base>__sroa_env<k>`.
func xaAirSroaCloName(base any, fm any, pend any, k int64) any {
	nm := alCat(base, alCat("__sroa_env", alStr(k)))
	if (alHas(fm, nm) || alHas(pend, nm)) {
		return xaAirSroaCloName(base, fm, pend, alWrap((k + 1)))
	} else {
		return nm
	}
}

// Local closure roots of one block: `name -> (target nparams caps)` for each `h.clo.new` of a known lambda.
func xaAirSroaCloInsts(insts any, i any, n any, fm any, roots any) any {
	if (i >= n) {
		return roots
	} else {
		ins := alVecRef(insts, i)
		args := xaAirInstArgs(ins)
		d0 := xaAirSroaDst1(ins)
		tgt := func() any {
			if ((!(d0 == nil)) &&
				alEqual(alStr(xaAirInstOp(ins)), "h.clo.new") &&
				pairp(args) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
				return alGet(fm, alStr(nth(1, alHead(args))))
			} else {
				return nil
			}
		}()
		ok := alAnd(
			(!(tgt == nil)),
			func() any {
				return alAnd(
					xaAirSroaLamOkP(tgt),
					func() any {
						return ((!alTruthy(xaAirVIsConsumingP(ins))) &&
							(!(alTruthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))))
					},
				)
			},
		)
		return xaAirSroaCloInsts(
			insts,
			alWrap((i + 1)),
			n,
			fm,
			func() any { if alTruthy(ok) { return alPut(roots, d0, []any{xaAirFnName(tgt), xaListLen(xaAirFnParams(tgt)), alTail(args)}) }; return roots }(),
		)
	}
}

// Local closure roots of a function.
func xaAirSroaCloRoots(blocks any, b any, nb any, fm any, roots any) any {
	if (b >= nb) {
		return roots
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirSroaCloRoots(
			blocks,
			alWrap((b + 1)),
			nb,
			fm,
			xaAirSroaCloInsts(insts, 0, alLen(insts), fm, roots),
		)
	}
}

// Aliases each parameter of the components `labs` fed by exactly one closure root. Returns (alias . pmap).
func xaAirSroaCloAliasGrps(labs any, gm any, inc any, alias any, roots any, cand any, pmap any) any {
	if (labs == nil) {
		return alCons(alias, pmap)
	} else {
		ps := alGet(gm, alHead(labs))
		fe := xaAirSroaGf(ps, inc, alias, roots, cand, alCons(map[any]any{}, nil))
		fs := mapKeys(alHead(fe))
		if (pairp(fs) && (alTail(fs) == nil) && (!alTruthy(alTail(fe)))) {
			return xaAirSroaCloAliasGrps(
				alTail(labs),
				gm,
				inc,
				xaAirSroaCloAliasPs(ps, alHead(fs), alias),
				roots,
				cand,
				xaAirSroaCloPmap(ps, cand, pmap),
			)
		} else {
			return xaAirSroaCloAliasGrps(alTail(labs), gm, inc, alias, roots, cand, pmap)
		}
	}
}

// Maps every name of `ps` to root `rn`.
func xaAirSroaCloAliasPs(ps any, rn any, alias any) any {
	if (ps == nil) {
		return alias
	} else {
		return xaAirSroaCloAliasPs(alTail(ps), rn, alPut(alias, alHead(ps), rn))
	}
}

// Records the `(block . index)` of every parameter of `ps`.
func xaAirSroaCloPmap(ps any, cand any, pmap any) any {
	if (ps == nil) {
		return pmap
	} else {
		return xaAirSroaCloPmap(alTail(ps), cand, alPut(pmap, alHead(ps), alGet(cand, alHead(ps))))
	}
}

// Aliases of the closure roots through block parameters every edge feeds with one closure (greatest fixed point, so a
// closure carried unchanged around a loop stays known). Returns (alias . pmap).
func xaAirSroaCloAlias(blocks any, nb any, badt any, roots any) any {
	alias := xaAirSroaSeedAlias(mapKeys(roots), map[any]any{})
	inc := xaAirSroaIncSrc(blocks, 0, nb, map[any]any{})
	cand0 := xaAirSroaGcBlocks(blocks, 0, nb, inc, badt, alias, map[any]any{})
	names := mapKeys(cand0)
	n := alWrap((xaListLen(names) + 1))
	if (names == nil) {
		return alCons(alias, map[any]any{})
	} else {
		cand := xaAirSroaGcFix(names, inc, alias, roots, cand0, nil, n)
		pairs := xaAirSroaGcPairs(names, inc, cand, nil)
		gm := xaAirSroaLabGroups(
			names,
			xaAirSroaLabFix(pairs, xaAirSroaLabInit(names, 0, map[any]any{}), n),
			cand,
			map[any]any{},
		)
		return xaAirSroaCloAliasGrps(mapKeys(gm), gm, inc, alias, roots, cand, map[any]any{})
	}
}

// Site of a closure use at operand `pos` of instruction `ins`, or nil when it escapes: 'fc (`rt_b_funcall`), 'clo
// (`call.clo`) with the target's arity, or `(hof . name)` (the closure passed to a known function).
func xaAirSroaCloSite(ins any, pos any, info any, fm any, fname any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	one := (pairp(dsts) && (alTail(dsts) == nil) && alEqual(alStr(xaAirVDstType(alHead(dsts))), "val"))
	aok := xaAirSroaCloAttrsOk(xaAirInstAttrs(ins))
	n := xaListLen(args)
	if (!(alTruthy(one) && alTruthy(aok))) {
		return nil
	} else if (alEqual(op, "call.rt") &&
		(pos == 1) &&
		alEqual(xaAirVCalleeName(args), "rt_b_funcall") &&
		(alWrap((n - 2)) == nth(1, info))) {
		return alSym("fc")
	} else if (alEqual(op, "call.clo") && (pos == 0) && (alWrap((n - 1)) == nth(1, info))) {
		return alSym("clo")
	} else if (alEqual(op, "call") &&
		(pos >= 1) &&
		(xaAirInstAttrs(ins) == nil) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")) &&
		alHas(fm, xaAirVCalleeName(args)) &&
		(!(alEqual(xaAirVCalleeName(args), fname)))) {
		return []any{alSym("hof"), xaAirVCalleeName(args), pos}
	} else {
		return nil
	}
}

// Classifies the closure uses of one block's instructions. Returns `(bad sites)`, sites mapping a root to `(key . site)`.
func xaAirSroaCloClsInsts(insts any, i any, n any, b any, cctx any, st any) any {
	if (i >= n) {
		return st
	} else {
		ins := alVecRef(insts, i)
		good := nth(0, cctx)
		hits := xaAirSroaAliasArgs(xaAirInstArgs(ins), 0, nth(4, cctx), good, nil)
		rn := func() any { if (pairp(hits) && (alTail(hits) == nil)) { return alTail(alHead(hits)) }; return nil }()
		s := func() any { if (rn == nil) { return nil }; return xaAirSroaCloSite(ins, alHead(alHead(hits)), alGet(good, rn), nth(2, cctx), nth(3, cctx)) }()
		return xaAirSroaCloClsInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			cctx,
			func() any {
				if (hits == nil) {
					return st
				} else if (s == nil) {
					return []any{xaAirSroaMarkBad(hits, nth(0, st)), nth(1, st)}
				} else {
					return []any{
						nth(0, st),
						alPut(nth(1, st), rn, alCons(alCons(xaAirSroaKey(b, i), s), alGet(nth(1, st), rn))),
					}
				}
			}(),
		)
	}
}

// Classifies a terminator: a `tailcall.clo` of a closure with matching arity is a 'tail site (keyed -1-b); other
// operands escape unless they are edges into a parameter aliasing the same closure.
func xaAirSroaCloClsTerm(term any, b any, cctx any, st any) any {
	args := xaAirTermArgs(term)
	good := nth(0, cctx)
	hits := xaAirSroaAliasArgs(args, 0, nth(4, cctx), good, nil)
	rn := func() any { if (pairp(hits) && (alTail(hits) == nil) && (alHead(alHead(hits)) == 0)) { return alTail(alHead(hits)) }; return nil }()
	if ((!(rn == nil)) &&
		alEqual(alStr(xaAirTermOp(term)), "tailcall.clo") &&
		alTruthy(xaAirSroaCloAttrsOk(xaAirTermAttrs(term))) &&
		(alWrap((xaListLen(args) - 1)) == nth(1, alGet(good, rn)))) {
		return []any{
			nth(0, st),
			alPut(nth(1, st), rn, alCons(alCons(alWrap((-1 - b)), alSym("tail")), alGet(nth(1, st), rn))),
		}
	} else {
		return []any{xaAirSroaClassifyTerm(args, nth(4, cctx), good, nth(0, st)), nth(1, st)}
	}
}

// Classifies the closure uses of every block. Returns `(bad sites)`.
func xaAirSroaCloCls(blocks any, b any, nb any, cctx any, st any) any {
	if (b >= nb) {
		return st
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		s1 := xaAirSroaCloClsInsts(insts, 0, alLen(insts), b, cctx, st)
		return xaAirSroaCloCls(
			blocks,
			alWrap((b + 1)),
			nb,
			cctx,
			xaAirSroaCloClsTerm(xaAirBlkTerm(blk), b, cctx, s1),
		)
	}
}

// Closure analysis of a function: `(roots alias pmap bad sites)` for the closure roots `roots`.
func xaAirSroaCloAnalyze(fn any, roots any, fm any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	cfg := xaAirSroaCfgLoop(blocks, 0, nb, map[any]any{}, map[any]any{})
	ap := xaAirSroaCloAlias(blocks, nb, alTail(cfg), roots)
	ectx := []any{
		nil,
		alHead(ap),
		blocks,
		xaAirSroaBlkidx(blocks, 0, nb, map[any]any{}),
		alTail(ap),
		nil,
		map[any]any{},
		map[any]any{},
		map[any]any{},
	}
	cl := xaAirSroaCloCls(
		blocks,
		0,
		nb,
		[]any{roots, alHead(ap), fm, xaAirFnName(fn), ectx},
		[]any{map[any]any{}, map[any]any{}},
	)
	return []any{roots, alHead(ap), alTail(ap), nth(0, cl), nth(1, cl)}
}

// First closure root of `rns` free of escapes with at least one site, or nil.
func xaAirSroaCloPick(rns any, an any) any {
	if (rns == nil) {
		return nil
	} else if ((!(alHas(nth(3, an), alHead(rns)))) && pairp(alGet(nth(4, an), alHead(rns)))) {
		return alHead(rns)
	} else {
		return xaAirSroaCloPick(alTail(rns), an)
	}
}

// First higher-order site `(key . (hof . name))` among `sites`, or nil.
func xaAirSroaCloHofSite(sites any) any {
	if (sites == nil) {
		return nil
	} else if pairp(alTail(alHead(sites))) {
		return alHead(sites)
	} else {
		return xaAirSroaCloHofSite(alTail(sites))
	}
}

// Instruction at key `key` of a block vector.
func xaAirSroaInstAt(blocks any, key any) any {
	return alVecRef(xaAirBlkInsts(alVecRef(blocks, alWrap(alDiv(key, 1048576)))), alMod(key, 1048576))
}

// List `xs` without its element at index `k`.
func xaAirSroaDropNth(xs any, k int64, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (k == 0) {
		return xaAppendFast(reverse(acc), alTail(xs))
	} else {
		return xaAirSroaDropNth(alTail(xs), alWrap((k - 1)), alCons(alHead(xs), acc))
	}
}

// Variable operands of parameter specs.
func xaAirSroaParamVars(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaAirSroaParamVars(alTail(ps), alCons([]any{alSym("var"), nth(0, alHead(ps))}, acc))
	}
}

// Direct call of a devirtualized closure site: `(call (sym tgt) caps... rest...)` with the site's results and facts.
func xaAirSroaCloCall(ins any, tgt any, caps any, rest any) any {
	return xaAirMkInst(
		xaAirInstDsts(ins),
		"call",
		alCons([]any{alSym("imm-sym"), tgt}, xaAppendFast(caps, rest)),
		xaAirInstFacts(ins),
		xaAirInstSrc(ins),
		nil,
	)
}

// Instruction replacements of the direct sites `sites` (key -> inst) for target `tgt` and captured operands `caps`.
func xaAirSroaCloReps(sites any, blocks any, tgt any, caps any, reps any) any {
	if (sites == nil) {
		return reps
	} else {
		k := alHead(alHead(sites))
		s := alTail(alHead(sites))
		ins := func() any { if (k < 0) { return nil }; return xaAirSroaInstAt(blocks, k) }()
		args := func() any { if (ins == nil) { return nil }; return xaAirInstArgs(ins) }()
		return xaAirSroaCloReps(
			alTail(sites),
			blocks,
			tgt,
			caps,
			func() any {
				if alEq(s, alSym("fc")) {
					return alPut(reps, k, xaAirSroaCloCall(ins, tgt, caps, alTail(alTail(args))))
				} else if alEq(s, alSym("clo")) {
					return alPut(reps, k, xaAirSroaCloCall(ins, tgt, caps, alTail(args)))
				} else {
					return reps
				}
			}(),
		)
	}
}

// Terminator replacements of the tail sites (block -> (extra-inst . term)): a direct `tailcall` when `spec`, else a
// direct call returning its result. Returns (treps . taken).
func xaAirSroaCloTreps(sites any, blocks any, tgt any, caps any, spec any, vt any, taken any, treps any) any {
	if (sites == nil) {
		return alCons(treps, taken)
	} else {
		k := alHead(alHead(sites))
		b := alWrap((-1 - k))
		term := func() any { if (k < 0) { return xaAirBlkTerm(alVecRef(blocks, b)) }; return nil }()
		rest := func() any { if (term == nil) { return nil }; return alTail(xaAirTermArgs(term)) }()
		cargs := alCons([]any{alSym("imm-sym"), tgt}, xaAppendFast(caps, rest))
		nm := func() any { if ((term == nil) || alTruthy(spec)) { return nil }; return xaAirOptLicmFresh("sroa_ct", "", b, vt, taken) }()
		return xaAirSroaCloTreps(
			alTail(sites),
			blocks,
			tgt,
			caps,
			spec,
			vt,
			func() any { if (nm == nil) { return taken }; return alPut(taken, nm, true) }(),
			func() any {
				if (term == nil) {
					return treps
				} else if alTruthy(spec) {
					return alPut(treps, b, alCons(nil, xaAirMkTerm("tailcall", cargs, xaAirTermSrc(term), nil)))
				} else {
					return alPut(treps, b, alCons(xaAirMkInst([]any{[]any{nm, "val"}}, "call", cargs, nil, xaAirTermSrc(term), nil), xaAirMkTerm("ret", []any{[]any{alSym("var"), nm}}, xaAirTermSrc(term), nil)))
				}
			}(),
		)
	}
}

// Dropped alias parameters of closure root `rn`: block name -> indices.
func xaAirSroaCloDrop(ps any, alias any, pmap any, rn any, drop any) any {
	if (ps == nil) {
		return drop
	} else {
		pj := alGet(pmap, alHead(ps))
		return xaAirSroaCloDrop(
			alTail(ps),
			alias,
			pmap,
			rn,
			func() any { if alEqual(alGet(alias, alHead(ps)), rn) { return alPut(drop, alHead(pj), alCons(alTail(pj), alGet(drop, alHead(pj)))) }; return drop }(),
		)
	}
}

// Instructions of one block under the replacements `reps`, reversed onto `acc`.
func xaAirSroaCloRwInsts(insts any, i any, n any, b any, reps any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		r := alGet(reps, xaAirSroaKey(b, i))
		return xaAirSroaCloRwInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			reps,
			alCons(func() any { if (r == nil) { return alVecRef(insts, i) }; return r }(), acc),
		)
	}
}

// Rewrites every block for closure devirtualization: replaced instructions and terminators, alias parameters and
// their edge arguments dropped.
func xaAirSroaCloRw(blocks any, b any, nb any, reps any, treps any, drop any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		tr := alGet(treps, b)
		tbl := []any{map[any]any{}, map[any]any{}, map[any]any{}, drop, map[any]any{}, nil}
		ri := xaAirSroaCloRwInsts(insts, 0, alLen(insts), b, reps, nil)
		t0 := xaAirBlkTerm(blk)
		term := func() any {
			if (tr == nil) {
				return xaAirMkTerm(
					xaAirTermOp(t0),
					xaAirSroaSubstOps(xaAirTermArgs(t0), tbl, nil),
					xaAirTermSrc(t0),
					xaAirTermAttrs(t0),
				)
			} else {
				return alTail(tr)
			}
		}()
		return xaAirSroaCloRw(
			blocks,
			alWrap((b + 1)),
			nb,
			reps,
			treps,
			drop,
			alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				bname,
				xaAirSroaRwParams(xaAirBlkParams(blk), 0, alGet(drop, bname), nil, tbl, nil),
				xaAirListToVec(reverse(func() any { if ((!(tr == nil)) && (!(alHead(tr) == nil))) { return alCons(alHead(tr), ri) }; return ri }())),
				term,
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Devirtualized blocks of closure root `rn` under analysis `an`: every site calls `tgt` with `caps` directly (tail sites
// as a direct tailcall when `spec`), alias parameters dropped, plus the extra dropped parameters `drop0`.
func xaAirSroaCloApply(blocks any, an any, rn any, tgt any, caps any, spec any, drop0 any) any {
	sites := alGet(nth(4, an), rn)
	nb := alLen(blocks)
	tr := xaAirSroaCloTreps(
		sites,
		blocks,
		tgt,
		caps,
		spec,
		xaAirSroaDefnames(blocks, 0, nb, map[any]any{}),
		map[any]any{},
		map[any]any{},
	)
	return xaAirSroaCloRw(
		blocks,
		0,
		nb,
		xaAirSroaCloReps(sites, blocks, tgt, caps, map[any]any{}),
		alHead(tr),
		xaAirSroaCloDrop(mapKeys(nth(2, an)), nth(1, an), nth(2, an), rn, drop0),
		nil,
	)
}

// True when no block of `blocks` ends in a direct or unknown tail call.
func xaAirSroaNoTailP(blocks any, b int64, nb int64) any {
	if (b >= nb) {
		return true
	} else if alTruthy(func() any {
		op := alStr(xaAirTermOp(xaAirBlkTerm(alVecRef(blocks, b))))
		return (alEqual(op, "tailcall") || alEqual(op, "tailcall.u") || alEqual(op, "tailcall.clo"))
	}()) {
		return nil
	} else {
		return xaAirSroaNoTailP(blocks, alWrap((b + 1)), nb)
	}
}

// True when a site list holds a tail site.
func xaAirSroaHasTailP(sites any) any {
	if (sites == nil) {
		return nil
	} else if alEq(alTail(alHead(sites)), alSym("tail")) {
		return true
	} else {
		return xaAirSroaHasTailP(alTail(sites))
	}
}

// Specialization `name` of higher-order function `h` for a closure passed as its parameter `idx`: the parameter becomes
// leading capture parameters and every call of it a direct call of `tgt`. Nil when `h` uses the closure otherwise.
func xaAirSroaHofSpec(h any, idx any, tgt any, nparams any, ncaps any, name any, fm any) any {
	blocks := xaAirFnBlocks(h)
	nb := alLen(blocks)
	e := alVecRef(blocks, 0)
	p := nth(idx, xaAirBlkParams(e))
	v := func() any { if (p == nil) { return nil }; return xaAirVParamName(p) }()
	roots := func() any { if (v == nil) { return map[any]any{} }; return alPut(map[any]any{}, v, []any{tgt, nparams, nil}) }()
	an := func() any { if ((v == nil) || (!alTruthy(xaAirSroaLamOkP(h)))) { return nil }; return xaAirSroaCloAnalyze(h, roots, fm) }()
	sites := func() any { if (an == nil) { return nil }; return alGet(nth(4, an), v) }()
	if ((an == nil) ||
		alHas(nth(3, an), v) ||
		(sites == nil) ||
		(!(xaAirSroaCloHofSite(sites) == nil))) {
		return nil
	} else {
		pre := xaAirSroaCapParams(
			ncaps,
			0,
			xaAirSroaDefnames(blocks, 0, nb, map[any]any{}),
			map[any]any{},
			nil,
		)
		bs := xaAirSroaCloApply(
			blocks,
			an,
			v,
			tgt,
			xaAirSroaParamVars(pre, nil),
			true,
			alPut(map[any]any{}, xaAirBlkName(e), []any{idx}),
		)
		bs2 := xaAirSroaEnvRebuild(bs, 0, nb, map[any]any{}, pre, nil)
		return xaAirOptRebuildFn(
			xaAirMkFn(
				name,
				xaAppendFast(pre, xaAirSroaDropNth(xaAirFnParams(h), idx, nil)),
				xaAirFnRets(h),
				xaAirFnEffects(h),
				xaAirFnCaps(h),
				bs2,
				map[any]any{},
				nil,
				map[any]any{},
				xaAirFnAttrs(h),
			),
			bs2,
		)
	}
}

// True when an operand list names one of the functions of `pend` by symbol.
func xaAirSroaNamesPendP(ops any, pend any) any {
	if (ops == nil) {
		return nil
	} else if (alEq(xaAirVOpTag(alHead(ops)), alSym("imm-sym")) && alHas(pend, alStr(nth(1, alHead(ops))))) {
		return true
	} else {
		return xaAirSroaNamesPendP(alTail(ops), pend)
	}
}

// True when some instruction of `insts` names a function of `pend`.
func xaAirSroaInstsPendP(insts any, i int64, n int64, pend any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirSroaNamesPendP(xaAirInstArgs(alVecRef(insts, i)), pend)) {
		return true
	} else {
		return xaAirSroaInstsPendP(insts, alWrap((i + 1)), n, pend)
	}
}

// True when some block still refers to a function of `pend` (an unpacked lambda the inliner did not splice).
func xaAirSroaRefsPendP(blocks any, b int64, nb int64, pend any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := alVecRef(blocks, b)
		return alOr(
			xaAirSroaInstsPendP(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk)), pend),
			func() any {
				return alOr(
					xaAirSroaNamesPendP(xaAirTermArgs(xaAirBlkTerm(blk)), pend),
					func() any {
						return xaAirSroaRefsPendP(blocks, alWrap((b + 1)), nb, pend)
					},
				)
			},
		)
	}
}

// Instructions of one block without the unused `h.clo.new` of the devirtualized closures `names`.
func xaAirSroaDeadCloInsts(insts any, i int64, n int64, names any, uses any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(insts, i)
		d0 := xaAirSroaDst1(ins)
		dead := ((!(d0 == nil)) &&
			alHas(names, d0) &&
			alEqual(alStr(xaAirInstOp(ins)), "h.clo.new") &&
			(!(alHas(uses, d0))))
		return xaAirSroaDeadCloInsts(
			insts,
			alWrap((i + 1)),
			n,
			names,
			uses,
			func() any { if alTruthy(dead) { return acc }; return alCons(ins, acc) }(),
		)
	}
}

// Blocks without the unused allocations of the devirtualized closures.
func xaAirSroaDeadCloBlks(blocks any, b int64, nb int64, names any, uses any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		return xaAirSroaDeadCloBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			names,
			uses,
			alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				xaAirSroaDeadCloInsts(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk)), names, uses, nil),
				xaAirBlkTerm(blk),
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Devirtualizes the higher-order site `site` of closure `rn` (unpacked lambda `ename`): the callee is specialized for
// the closure and inlined. Returns the new function, or nil when specialization or inlining fails.
func xaAirSroaCloHof(fn any, an any, rn any, site any, ename any, fm any, dk any, pend any) any {
	info := alGet(nth(0, an), rn)
	hname := nth(1, alTail(site))
	pos := nth(2, alTail(site))
	sname := xaAirSroaCloName(hname, fm, pend, 0)
	hc := xaAirSroaHofSpec(
		alGet(fm, hname),
		alWrap((pos - 1)),
		ename,
		nth(1, info),
		xaListLen(nth(2, info)),
		sname,
		fm,
	)
	if ((hc == nil) || (!(alTruthy(xaAirOptHInlineCalleeOkP(hc, xaAirSroaCloKinds(dk)))))) {
		return nil
	} else {
		blocks := xaAirFnBlocks(fn)
		ins := xaAirSroaInstAt(blocks, alHead(site))
		call := xaAirSroaCloCall(
			ins,
			sname,
			nth(2, info),
			xaAirSroaDropNth(alTail(xaAirInstArgs(ins)), alWrap((pos - 1)), nil),
		)
		bs := xaAirSroaCloRw(
			blocks,
			0,
			alLen(blocks),
			alPut(map[any]any{}, alHead(site), call),
			map[any]any{},
			map[any]any{},
			nil,
		)
		fn2 := xaAirOptHInlineFn(xaAirOptRebuildFn(fn, bs), alPut(map[any]any{}, sname, hc), map[any]any{})
		b2 := xaAirFnBlocks(fn2)
		if alTruthy(xaAirSroaRefsPendP(b2, 0, alLen(b2), alPut(map[any]any{}, sname, true))) {
			return nil
		} else {
			return fn2
		}
	}
}

// One devirtualization step for closure `rn`: its unpacked lambda `ef` replaces either one higher-order site
// (specialized and inlined) or every direct site. Returns the new function, or nil when the step is not possible.
func xaAirSroaCloStep(fn any, an any, rn any, ef any, fm any, dk any, pend any) any {
	sites := alGet(nth(4, an), rn)
	hs := xaAirSroaCloHofSite(sites)
	ename := xaAirFnName(ef)
	eb := xaAirFnBlocks(ef)
	if (!(alTruthy(xaAirOptHInlineCalleeOkP(ef, xaAirSroaCloKinds(dk))))) {
		return nil
	} else if (alTruthy(xaAirSroaHasTailP(sites)) && (!(alTruthy(xaAirSroaNoTailP(eb, 0, alLen(eb)))))) {
		return nil
	} else if (!(hs == nil)) {
		return xaAirSroaCloHof(fn, an, rn, hs, ename, fm, dk, pend)
	} else {
		return xaAirOptRebuildFn(
			fn,
			xaAirSroaCloApply(
				xaAirFnBlocks(fn),
				an,
				rn,
				ename,
				nth(2, alGet(nth(0, an), rn)),
				nil,
				map[any]any{},
			),
		)
	}
}

// Devirtualizes the local closures of `fn` one step at a time (bounded by `fuel`; closures in `skip` failed). Returns
// `(fn pend names)`: the unpacked lambdas still to inline and the devirtualized closure names.
func xaAirSroaCloIter(fn any, fm any, dk any, pend any, names any, skip any, fuel int64) any {
	blocks := xaAirFnBlocks(fn)
	roots := xaAirSroaDelAll(mapKeys(skip), xaAirSroaCloRoots(blocks, 0, alLen(blocks), fm, map[any]any{}))
	an := func() any { if (alLen(roots) == 0) { return nil }; return xaAirSroaCloAnalyze(fn, roots, fm) }()
	rn := func() any { if (an == nil) { return nil }; return xaAirSroaCloPick(mapKeys(roots), an) }()
	if ((rn == nil) || (fuel <= 0)) {
		return []any{fn, pend, names}
	} else {
		info := alGet(roots, rn)
		ename := xaAirSroaCloName(nth(0, info), fm, pend, 0)
		ef := xaAirSroaEnvFn(alGet(fm, nth(0, info)), xaListLen(nth(2, info)), ename)
		fn2 := func() any { if (ef == nil) { return nil }; return xaAirSroaCloStep(fn, an, rn, ef, fm, dk, pend) }()
		if (fn2 == nil) {
			return xaAirSroaCloIter(fn, fm, dk, pend, names, alPut(skip, rn, true), alWrap((fuel - 1)))
		} else {
			return xaAirSroaCloIter(
				fn2,
				fm,
				dk,
				alPut(pend, ename, ef),
				alPut(names, rn, true),
				skip,
				alWrap((fuel - 1)),
			)
		}
	}
}

// Devirtualizes the escape-free local closures of one `-O2` (`loop-opt`) function: every unpacked lambda is inlined and
// the dead closure allocations dropped, or `fn` is returned unchanged when any unpacked call would remain.
func xaAirSroaCloFn(fn any, fm any, dk any) any {
	if (!(alTruthy(xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt")))) {
		return fn
	} else {
		blocks := xaAirFnBlocks(fn)
		roots := xaAirSroaCloRoots(blocks, 0, alLen(blocks), fm, map[any]any{})
		if (alLen(roots) == 0) {
			return fn
		} else {
			r := xaAirSroaCloIter(fn, fm, dk, map[any]any{}, map[any]any{}, map[any]any{}, 8)
			if (alLen(nth(1, r)) == 0) {
				return fn
			} else {
				fn2 := xaAirOptHInlineFn(nth(0, r), nth(1, r), map[any]any{})
				b2 := xaAirFnBlocks(fn2)
				nb := alLen(b2)
				if alTruthy(xaAirSroaRefsPendP(b2, 0, nb, nth(1, r))) {
					return fn
				} else {
					return xaAirOptRebuildFn(
						fn2,
						xaAirSroaDeadCloBlks(b2, 0, nb, nth(2, r), xaAirOptCountUsesBlks(b2, 0, nb, map[any]any{}), nil),
					)
				}
			}
		}
	}
}

// Applies `xa-air-sroa-clo-fn` across `fs`, preserving the list identity `orig` when nothing changes.
func xaAirSroaCloFnsLoop(fs any, orig any, fm any, dk any, acc any, chg any) any {
	if (fs == nil) {
		if alTruthy(chg) {
			return reverse(acc)
		} else {
			return orig
		}
	} else {
		nf := xaAirSroaCloFn(alHead(fs), fm, dk)
		return xaAirSroaCloFnsLoop(
			alTail(fs),
			orig,
			fm,
			dk,
			alCons(nf, acc),
			alOr(chg, func() any { return (!(alEq(nf, alHead(fs)))) }),
		)
	}
}

// Module entry of closure devirtualization, run before the AIR-H inliner: escape-free local closures of `-O2` functions
// become direct inlined calls of their lambdas (captures passed as values), and their allocations disappear.
func xaAirSroaCloFns(fns any, dk any) any {
	return xaAirSroaCloFnsLoop(
		fns,
		fns,
		xaAirSroaFnMap(fns, map[any]any{}),
		func() any { if (dk == nil) { return map[any]any{} }; return dk }(),
		nil,
		nil,
	)
}

// Repeats SROA rounds (bounded by `fuel`) so a record that only escaped into another record's fields (`Point` inside
// `Rect`) is replaced once its container is gone. Guard tails become extensible once this invocation versions a
// function that had none, so no other pass can have retargeted their failure edges.
func xaAirSroaFnLoop(fn any, fuel int64, tailsOk any) any {
	if (fuel <= 0) {
		return fn
	} else {
		r := xaAirSroaRound(fn, tailsOk)
		if alEq(r, fn) {
			return fn
		} else {
			return xaAirSroaFnLoop(
				r,
				alWrap((fuel - 1)),
				alOr(
					tailsOk,
					func() any {
						return alAnd((!alTruthy(xaAirSroaHasVgP(fn))), func() any { return xaAirSroaHasVgP(r) })
					},
				),
			)
		}
	}
}

// True when some block of `fn` is a loop-version guard block (`sroa_vg*`).
func xaAirSroaHasVgP(fn any) any {
	bi := xaAirSroaBlkidx(xaAirFnBlocks(fn), 0, alLen(xaAirFnBlocks(fn)), map[any]any{})
	return xaAirSroaVgNameInP(mapKeys(bi))
}

// True when some name of `ns` starts with `sroa_vg`.
func xaAirSroaVgNameInP(ns any) any {
	if (ns == nil) {
		return nil
	} else if ((alLen(alHead(ns)) > 7) && alEqual(alSub(alHead(ns), 0, 7), "sroa_vg")) {
		return true
	} else {
		return xaAirSroaVgNameInP(alTail(ns))
	}
}

// Public per-function entry without module data kinds: scalar-replaces non-escaping fresh records of `-O2`
// (`loop-opt`) functions and forwards their `f64` boxes (`xa-air-opt-sroa-fn-dk`), returning other functions unchanged.
func xaAirOptSroaFn(fn any) any {
	return xaAirOptSroaFnDk(fn, nil)
}

// Data-kind table for a multi-block inline candidate. An `-O2` (`loop-opt`) user callee is marked `rt-ok`, admitting
// the boxing and checked-read slow paths of its inlined struct reads (`xa-air-opt-sroa-inl-rt-p`). It is also marked
// `trap-ok`, so the AIR-H inliner clones its `trap` exits as the x86-64 M4b inliner does, when those exits are all
// `cold` (typed-parameter unboxing), the callee returns a record it allocates (a constructor or wrapper whose record
// SROA can then replace in the caller), or it is tiny (at most 40 instructions: a guarded struct consumer such as a
// point sum). Larger callees with error exits stay out of line, so hot callers keep their inline budget. Generated
// struct accessors and updaters (`__xa_sv` first parameter) keep their out-of-line cold error path, and runtime
// routines (no `loop-opt`) keep the stricter rule.
func xaAirOptSroaInlKinds(fn any, dataKinds any) any {
	p0 := alHead(xaAirFnParams(fn))
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if ((!(alTruthy(xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt")))) ||
		(pairp(p0) && alEqual(alStr(xaAirVParamName(p0)), "__xa_sv"))) {
		return dataKinds
	} else if (alTruthy(xaAirSroaTrapsColdP(blocks, 0, nb)) ||
		alTruthy(xaAirSroaReturnsFreshP(blocks, 0, nb)) ||
		(xaAirSroaNInsts(blocks, 0, nb, 0) <= 40)) {
		return alPut(alPut(dataKinds, alSym("rt-ok"), true), alSym("trap-ok"), true)
	} else {
		return alPut(dataKinds, alSym("rt-ok"), true)
	}
}

// Total instruction count of a block vector.
func xaAirSroaNInsts(blocks any, b any, nb any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		return xaAirSroaNInsts(
			blocks,
			alWrap((b + 1)),
			nb,
			alWrap((acc + alLen(xaAirBlkInsts(alVecRef(blocks, b))))),
		)
	}
}

// True when every block ending in `trap` is marked `cold`.
func xaAirSroaTrapsColdP(blocks any, b any, nb any) any {
	if (b >= nb) {
		return true
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		if ((!(term == nil)) &&
			alEqual(alStr(xaAirTermOp(term)), "trap") &&
			(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold"))))) {
			return nil
		} else {
			return xaAirSroaTrapsColdP(blocks, alWrap((b + 1)), nb)
		}
	}
}

// True when some block returns a record it allocates itself (`l.tag`, `h.vec.new` or `h.cons` result).
func xaAirSroaReturnsFreshP(blocks any, b any, nb any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		v := func() any { if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "ret")) { return xaAirSroaVname(alHead(xaAirTermArgs(term))) }; return nil }()
		insts := xaAirBlkInsts(blk)
		if ((!(v == nil)) && alTruthy(xaAirSroaDefinedFreshP(insts, 0, alLen(insts), v))) {
			return true
		} else {
			return xaAirSroaReturnsFreshP(blocks, alWrap((b + 1)), nb)
		}
	}
}

// True when `insts` define `v` by a fresh-record instruction.
func xaAirSroaDefinedFreshP(insts any, i any, n any, v any) any {
	if (i >= n) {
		return nil
	} else if alEqual(xaAirSroaDst1(alVecRef(insts, i)), v) {
		op := alStr(xaAirInstOp(alVecRef(insts, i)))
		return (alEqual(op, "l.tag") || alEqual(op, "h.vec.new") || alEqual(op, "h.cons"))
	} else {
		return xaAirSroaDefinedFreshP(insts, alWrap((i + 1)), n, v)
	}
}

// Runtime routines an AIR-H inline candidate may call: the leaf FFI whitelist, plus, for an `-O2` callee (`rt-ok`),
// the scalar boxing/unboxing and checked-read slow paths of typed struct constructors and accessors.
func xaAirOptSroaInlRtP(rtName any, dataKinds any) any {
	return alOr(
		xaAirOptHInlineLeafRtP(rtName),
		func() any {
			return ((!(alGet(dataKinds, alSym("rt-ok")) == nil)) &&
				(alEqual(rtName, "rt_val_to_raw_i64") ||
					alEqual(rtName, "rt_i64_to_val") ||
					alEqual(rtName, "rt_b_vec_ref") ||
					alEqual(rtName, "rt_b_f64") ||
					alEqual(rtName, "rt_b_f64_add") ||
					alEqual(rtName, "rt_b_f64_sub") ||
					alEqual(rtName, "rt_b_f64_mul") ||
					alEqual(rtName, "rt_b_f64_div") ||
					alEqual(rtName, "rt_b_f64_lt") ||
					alEqual(rtName, "rt_b_f64_gt") ||
					alEqual(rtName, "rt_b_f64_eq") ||
					alEqual(rtName, "rt_b_f64_sqrt") ||
					alEqual(rtName, "rt_b_f64_to_int") ||
					alEqual(rtName, "rt_b_f64_to_bits") ||
					alEqual(rtName, "rt_b_bits_to_f64") ||
					alEqual(rtName, "rt_b_f64_vec_ref") ||
					alEqual(rtName, "rt_b_f32_vec_ref") ||
					alEqual(rtName, "rt_b_i64_vec_ref") ||
					alEqual(rtName, "rt_b_i32_vec_ref") ||
					alEqual(rtName, "rt_b_u8_vec_ref")))
		},
	)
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
// `(bx ub al fs bps uop ra)`, `fs` also holding each join or loop parameter every edge feeds a proven `f64`
// (xa-air-opt-edge-fed-params). Returns `fn` itself when nothing changes.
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
	subst := xaAirSroaBxFlatten(mapKeys(subst0), subst0, map[any]any{})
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

// Per-function `-O2` entry with the module data kinds `dk` (or nil): SROA rounds, then f64 box forwarding, on
// `loop-opt` functions; other functions (the runtime, `-O1` code) are returned unchanged.
func xaAirOptSroaFnDk(fn any, dk any) any {
	if alTruthy(xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt")) {
		return xaAirSroaBxFn(xaAirSroaFnLoop(fn, 6, nil), dk)
	} else {
		return fn
	}
}

// Optimizes an isolated function (after `-O2` SROA and f64 box forwarding with the module data kinds `dk`, the
// H-to-L data-kind table its caller lowers with).
func xaAirOptHFnDk(fn any, dk any) any {
	return xaAirOptHFnWithLiterals(xaAirOptSroaFnDk(fn, dk), nil)
}

// Self-test fixture functions, part 1: a raw struct read through a join, its cold slow path and its header check (all
// replaced), the same struct returned (kept), the same struct in a function without `loop-opt` (untouched), and a
// `vec` kind test on a raw struct (true, as H-to-L lowers it).
func xaAirSroaStSrcA() any {
	alloc := alCat("      (= (s val) (h.const (sym __struct_pt)))\n      (= (p ptr) (l.alloc (i 32) (i 8344)))\n", "      (l.store (type val) p (i 8) s)\n      (l.store (type i64) p (i 16) a)\n", "      (l.store (type i64) p (i 24) b)\n      (= (r val) (l.tag p (i 5)))\n")
	reads := alCat("    (block j ((q val))\n      (= (k b1) (h.is (kind raw-i64-struct) q))\n      (br k ok slow))\n", "    (block ok ()\n      (= (q2 val) (h.refine q (fact (kind raw-i64-struct))))\n", "      (= (h i64) (l.load (type i64) q2 (i -5)))\n      (= (sz i64) (l.shr h (i 8)))\n", "      (= (big b1) (l.uge sz (i 32)))\n      (br big rd slow))\n", "    (block rd ()\n      (= (x i64) (l.load (type i64) q2 (i 11)))\n", "      (= (y i64) (l.load (type i64) q2 (i 19)))\n      (= (z i64) (l.add x y))\n", "      (= (zv val) (l.fix.word z))\n      (ret zv))\n", "    (block slow ()\n      (= (one val) (h.const (i 1)))\n", "      (= (e val) (call.rt (sym rt_b_vec_ref) q one))\n      (ret e)))\n")
	return alCat("  (func sroa_raw ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n", "    (block entry ((a i64) (b i64))\n", alloc, "      (jump j r))\n", reads, "  (func sroa_noattr ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((a i64) (b i64))\n", alloc, "      (jump j r))\n", reads, "  (func sroa_ret ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n", "    (block entry ((a i64) (b i64))\n", alloc, "      (ret r)))\n", "  (func sroa_vecp ((a i64) (b i64) (y val) (n val)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div) loop-opt)\n", "    (block entry ((a i64) (b i64) (y val) (n val))\n", alloc, "      (= (kv b1) (h.is (kind vec) r))\n      (br kv yes no))\n", "    (block yes ()\n      (ret y))\n    (block no ()\n      (ret n)))\n")
}

// Self-test fixture functions, part 2: a pair forwarded through a block parameter (replaced), two pairs merged at a join
// (kept), a pair compared by identity (kept), and a tuple read by constant index and length (replaced).
func xaAirSroaStSrcB() any {
	return alCat("  (func sroa_pair ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n", "    (block entry ((a val) (b val))\n      (= (c val) (h.cons a b))\n      (jump j c))\n", "    (block j ((d val))\n      (= (x val) (h.cdr d))\n      (ret x)))\n", "  (func sroa_merge ((a val) (b val) (f b1)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n", "    (block entry ((a val) (b val) (f b1))\n      (br f l r))\n", "    (block l ()\n      (= (c1 val) (h.cons a b))\n      (jump j c1))\n", "    (block r ()\n      (= (c2 val) (h.cons b a))\n      (jump j c2))\n", "    (block j ((d val))\n      (= (x val) (h.car d))\n      (ret x)))\n", "  (func sroa_eq ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n", "    (block entry ((a val) (b val))\n      (= (c val) (h.cons a b))\n      (= (e b1) (h.eq c c))\n", "      (br e y n))\n    (block y ()\n      (= (x val) (h.car c))\n      (ret x))\n", "    (block n ()\n      (ret b)))\n", "  (func sroa_vec ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n", "    (block entry ((a val) (b val))\n      (= (s val) (h.const (sym __struct_gp)))\n", "      (= (v val) (h.vec.new s a b))\n      (= (n val) (h.vec.len v))\n      (= (k val) (h.const (i 3)))\n", "      (= (ok b1) (h.fx.eq n k))\n      (br ok rd bad))\n", "    (block rd ()\n      (= (i2 val) (h.const (i 2)))\n      (= (x val) (h.vec.ref v i2))\n      (ret x))\n", "    (block bad ()\n      (ret v)))\n")
}

// Self-test fixture functions, part 3: a pair passed as an `h.case` target argument (kept: the nested block reference
// is an escape) and a raw struct holding a non-fixnum 64-bit literal compared by `l.eq` (replaced, never folded).
func xaAirSroaStSrcC() any {
	return alCat("  (func sroa_case ((a val) (b val) (x val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n", "    (block entry ((a val) (b val) (x val))\n      (= (c val) (h.cons a b))\n", "      (h.case x (((i 1) (t1 c))) (default (t1 c)))\n      (jump (t1 c)))\n", "    (block t1 ((p val))\n      (= (y val) (h.car p))\n      (ret y)))\n", "  (func sroa_big ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n", "    (block entry ((a i64) (b i64))\n      (= (s val) (h.const (sym __struct_pt)))\n", "      (= (p ptr) (l.alloc (i 32) (i 8344)))\n      (l.store (type val) p (i 8) s)\n", "      (l.store (type i64) p (i 16) (i 4611686018427387904))\n      (l.store (type i64) p (i 24) b)\n", "      (= (r val) (l.tag p (i 5)))\n      (= (x i64) (l.load (type i64) r (i 11)))\n", "      (= (e b1) (l.eq x (i 4611686018427387904)))\n      (br e y n))\n", "    (block y ()\n      (= (av val) (l.fix.word a))\n      (ret av))\n", "    (block n ()\n      (= (bv val) (l.fix.word b))\n      (ret bv))))\n")
}

// Self-test fixture text allocating a raw `pt` struct `r<sfx>` from `x<sfx>` and `y<sfx>`.
func xaAirSroaStPt(sfx any) any {
	return alCat("      (= (s", sfx, " val) (h.const (sym __struct_pt)))\n      (= (p", sfx, " ptr) (l.alloc (i 32) (i 8344)))\n", "      (l.store (type val) p", sfx, " (i 8) s", sfx, ")\n      (l.store (type i64) p", sfx, " (i 16) x", sfx, ")\n", "      (l.store (type i64) p", sfx, " (i 24) y", sfx, ")\n      (= (r", sfx, " val) (l.tag p", sfx, " (i 5)))\n")
}

// Self-test fixture functions, part 4: loop-carried phi groups. A raw `pt` struct and a pair accumulator (replaced), the
// pair returned at loop exit (kept), two struct shapes merged around the loop (kept) and an unknown entry struct
// (loop-versioned: only the original copy behind the failed guard allocates).
func xaAirSroaStSrcD() any {
	pt := xaAirSroaStPt("1")
	pt0 := xaAirSroaStPt("0")
	hd := alCat("    (block hd ((q val) (k i64))\n      (= (kq b1) (h.is (kind raw-i64-struct) q))\n      (br kq ok slow))\n", "    (block ok ()\n      (= (q2 val) (h.refine q (fact (kind raw-i64-struct))))\n", "      (= (x i64) (l.load (type i64) q2 (i 11)))\n      (= (y i64) (l.load (type i64) q2 (i 19)))\n", "      (= (c b1) (l.lt k n))\n      (br c bd ex))\n", "    (block slow ()\n      (= (one val) (h.const (i 1)))\n", "      (= (e val) (call.rt (sym rt_b_vec_ref) q one))\n      (ret e))\n", "    (block ex ()\n      (= (z i64) (l.add x y))\n      (= (zv val) (l.fix.word z))\n      (ret zv))\n", "    (block bd ()\n      (= (x1 i64) (l.add x (i 1)))\n      (= (y1 i64) (l.add y k))\n")
	attrs := "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
	consHd := alCat("    (block hd ((p val) (k i64))\n      (= (x val) (h.car p))\n      (= (y val) (h.cdr p))\n", "      (= (z b1) (l.eq k (i 0)))\n      (br z ex bd))\n", "    (block bd ()\n      (= (c1 val) (h.cons y x))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump hd c1 k1))\n")
	return alCat("  (func phi_pt ((a i64) (n i64)) -> (val)\n", attrs, "    (block entry ((a i64) (n i64))\n", "      (= (x0 i64) (l.add a (i 0)))\n      (= (y0 i64) (l.add a (i 1)))\n", pt0, "      (jump hd r0 (i 0)))\n", hd, pt, "      (= (k1 i64) (l.add k (i 1)))\n      (jump hd r1 k1)))\n", "  (func phi_mixed ((a i64) (n i64)) -> (val)\n", attrs, "    (block entry ((a i64) (n i64))\n", "      (= (x0 i64) (l.add a (i 0)))\n      (= (y0 i64) (l.add a (i 1)))\n", pt0, "      (jump hd r0 (i 0)))\n", hd, "      (= (p2 ptr) (l.alloc (i 24) (i 6296)))\n      (l.store (type val) p2 (i 8) s0)\n", "      (l.store (type i64) p2 (i 16) y1)\n      (= (r2 val) (l.tag p2 (i 5)))\n", "      (= (k1 i64) (l.add k (i 1)))\n      (jump hd r2 k1)))\n", "  (func phi_ver ((q0 val) (n i64)) -> (val)\n", attrs, "    (block entry ((q0 val) (n i64))\n      (jump hd q0 (i 0)))\n", hd, pt, "      (= (k1 i64) (l.add k (i 1)))\n      (jump hd r1 k1)))\n", "  (func phi_cons ((a val) (b val) (n i64)) -> (val)\n", attrs, "    (block entry ((a val) (b val) (n i64))\n", "      (= (c val) (h.cons a b))\n      (jump hd c n))\n", consHd, "    (block ex ()\n      (ret x)))\n", "  (func phi_esc ((a val) (b val) (n i64)) -> (val)\n", attrs, "    (block entry ((a val) (b val) (n i64))\n", "      (= (c val) (h.cons a b))\n      (jump hd c n))\n", consHd, "    (block ex ()\n      (ret p)))\n")
}

// Self-test fixture functions, part 5: local closures. Called through `rt_b_funcall`, through `call.clo` in a loop, by a
// tail call and through a known higher-order function (all devirtualized and inlined), returned or stored (kept), and
// in a function without `loop-opt` (untouched).
func xaAirSroaStSrcE() any {
	attrs := "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
	return alCat("  (func clo_lam ((x val)) -> (val)\n    (attrs (effects read trap))\n    (block entry ((x val))\n", "      (= (s val) (l.clo.self))\n      (= (cp val) (l.load (type val) s (i 36)))\n", "      (= (y val) (h.fx.add x cp))\n      (ret y)))\n", "  (func clo_ap ((f val) (x val)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((f val) (x val))\n      (= (r val) (call.rt (sym rt_b_funcall) f x))\n      (ret r)))\n", "  (func clo_fc ((a val) (k val)) -> (val)\n", attrs, "    (block entry ((a val) (k val))\n", "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call.rt (sym rt_b_funcall) c a))\n      (ret r)))\n", "  (func clo_noattr ((a val) (k val)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((a val) (k val))\n", "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call.rt (sym rt_b_funcall) c a))\n      (ret r)))\n", "  (func clo_loop ((a val) (k val) (n i64)) -> (val)\n", attrs, "    (block entry ((a val) (k val) (n i64))\n", "      (jump hd a (i 0)))\n    (block hd ((acc val) (i i64))\n      (= (z b1) (l.lt i n))\n      (br z bd ex))\n", "    (block bd ()\n      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call.clo c acc) (attr pure t))\n", "      (= (i1 i64) (l.add i (i 1)))\n      (jump hd r i1))\n    (block ex ()\n      (ret acc)))\n", "  (func clo_tail ((a val) (k val)) -> (val)\n", attrs, "    (block entry ((a val) (k val))\n", "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (tailcall.clo c a (attr pure t))))\n", "  (func clo_hof ((a val) (k val)) -> (val)\n", attrs, "    (block entry ((a val) (k val))\n", "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call (sym clo_ap) c a))\n      (ret r)))\n", "  (func clo_esc ((a val) (k val)) -> (val)\n", attrs, "    (block entry ((a val) (k val))\n", "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call.rt (sym rt_b_funcall) c a))\n      (ret c)))\n", "  (func clo_st ((a val) (k val)) -> (val)\n", attrs, "    (block entry ((a val) (k val))\n", "      (= (c val) (h.clo.new (sym clo_lam) k))\n      (= (r val) (call.clo c a) (attr pure t))\n      (= (p val) (h.cons r c))\n", "      (ret p)))\n")
}

// Number of instructions with opcode `op` over all blocks of a function.
func xaAirSroaStCount(blocks any, b any, nb any, op any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirSroaStCount(
			blocks,
			alWrap((b + 1)),
			nb,
			op,
			xaAirSroaStCountInsts(insts, 0, alLen(insts), op, acc),
		)
	}
}

// Instruction walk of `xa-air-sroa-st-count`.
func xaAirSroaStCountInsts(insts any, i any, n any, op any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirSroaStCountInsts(
			insts,
			alWrap((i + 1)),
			n,
			op,
			func() any { if alEqual(alStr(xaAirInstOp(alVecRef(insts, i))), op) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Count of opcode `op` in function `fname` of module `m` (-1 when the function is missing).
func xaAirSroaStN(m any, fname any, op any) any {
	fn := xaAirOptLicmStFindFn(m, fname)
	if (fn == nil) {
		return -1
	} else {
		bs := xaAirFnBlocks(fn)
		return xaAirSroaStCount(bs, 0, alLen(bs), op, 0)
	}
}

// True when function `fname` of module `m` has a block named `bname`.
func xaAirSroaStBlkP(m any, fname any, bname any) any {
	fn := xaAirOptLicmStFindFn(m, fname)
	return ((!(fn == nil)) &&
		alHas(xaAirSroaBlkidx(xaAirFnBlocks(fn), 0, alLen(xaAirFnBlocks(fn)), map[any]any{}), bname))
}

// Applies `xa-air-opt-sroa-fn` to every function of a module.
func xaAirSroaStMap(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirSroaStMap(alTail(fns), alCons(xaAirOptSroaFn(alHead(fns)), acc))
	}
}

// Runs the SROA self-test: replaced fixtures lose their allocations and dead slow paths, escaping ones keep them, a
// function without `loop-opt` is untouched, and the rewritten module passes the AIR verifier; the box-forwarding checks
// (`xa-air-sroa-bx-selftest`) run first. Returns nil on success or the failing check names.
func xaAirSroaSelftest() any {
	pr := xaAirParseStr(alCat("(air-module st_sroa\n", alCat(xaAirSroaStSrcA(), alCat(xaAirSroaStSrcB(), alCat(xaAirSroaStSrcD(), alCat(xaAirSroaStSrcE(), xaAirSroaStSrcC()))))))
	if alTruthy(xaAirErrP(pr)) {
		return []any{alCat("sroa-parse: ", alStr(alTail(pr)))}
	} else {
		m0 := alTail(pr)
		fns := xaAirSroaStMap(xaAirSroaCloFns(xaAirModFuncs(m0), map[any]any{}), nil)
		m := xaAirMkMod(xaAirModName(m0), xaAirModData(m0), fns, xaAirModAttrs(m0))
		v0 := xaAirVerifyMod(m0)
		v1 := xaAirVerifyMod(m)
		return xaAirOptLicmStFails(
			[]any{
				xaAirOptLicmStCheck((!(alHead(v0) == nil)), "sroa-fixture-verify"),
				xaAirOptLicmStCheck((!(alHead(v1) == nil)), "sroa-out-verify"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "sroa_raw", "l.alloc") == 0), "sroa-raw-alloc-gone"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "sroa_raw", "l.store") == 0), "sroa-raw-stores-gone"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "sroa_raw", "call.rt") == 0), "sroa-raw-slow-path-gone"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "sroa_raw", "l.load") == 0), "sroa-raw-loads-gone"),
				xaAirOptLicmStCheck(
					alEq(xaAirOptLicmStFindFn(m, "sroa_noattr"), xaAirOptLicmStFindFn(m0, "sroa_noattr")),
					"sroa-no-attr-untouched",
				),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "sroa_ret", "l.alloc") == 1), "sroa-returned-kept"),
				xaAirOptLicmStCheck(
					alAnd(
						(xaAirSroaStN(m, "sroa_vecp", "l.alloc") == 0),
						func() any {
							return alAnd(
								xaAirSroaStBlkP(m, "sroa_vecp", "yes"),
								func() any {
									return (!(alTruthy(xaAirSroaStBlkP(m, "sroa_vecp", "no"))))
								},
							)
						},
					),
					"sroa-raw-struct-is-vec",
				),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "sroa_pair", "h.cons") == 0), "sroa-pair-param-replaced"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "sroa_merge", "h.cons") == 2), "sroa-merged-pairs-kept"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "sroa_eq", "h.cons") == 1), "sroa-identity-kept"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "sroa_vec", "h.vec.new") == 0), "sroa-tuple-replaced"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "sroa_case", "h.cons") == 1), "sroa-hcase-arg-kept"),
				xaAirOptLicmStCheck(
					alAnd(
						(xaAirSroaStN(m, "sroa_big", "l.alloc") == 0),
						func() any {
							return alAnd(
								(xaAirSroaStN(m, "sroa_big", "l.eq") == 1),
								func() any {
									return alAnd(
										xaAirSroaStBlkP(m, "sroa_big", "y"),
										func() any {
											return xaAirSroaStBlkP(m, "sroa_big", "n")
										},
									)
								},
							)
						},
					),
					"sroa-big-imm-not-folded",
				),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(m, "phi_pt", "l.alloc") == 0) && (xaAirSroaStN(m, "phi_pt", "call.rt") == 0)),
					"sroa-phi-pt-loop-replaced",
				),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "phi_cons", "h.cons") == 0), "sroa-phi-cons-loop-replaced"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "phi_esc", "h.cons") == 2), "sroa-phi-escaping-kept"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "phi_mixed", "l.alloc") == 2), "sroa-phi-mixed-shape-kept"),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(m, "phi_ver", "l.alloc") == 1) && (xaAirSroaStN(m, "phi_ver", "h.is") == 2)),
					"sroa-phi-entry-versioned",
				),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(m, "clo_fc", "h.clo.new") == 0) &&
						(xaAirSroaStN(m, "clo_fc", "call.rt") == 0) &&
						(xaAirSroaStN(m, "clo_fc", "h.fx.add") == 1)),
					"sroa-clo-funcall-devirt",
				),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(m, "clo_loop", "h.clo.new") == 0) &&
						(xaAirSroaStN(m, "clo_loop", "call.clo") == 0)),
					"sroa-clo-loop-devirt",
				),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(m, "clo_tail", "h.clo.new") == 0) &&
						(xaAirSroaStN(m, "clo_tail", "h.fx.add") == 1)),
					"sroa-clo-tail-devirt",
				),
				xaAirOptLicmStCheck(
					((xaAirSroaStN(m, "clo_hof", "h.clo.new") == 0) && (xaAirSroaStN(m, "clo_hof", "call") == 0)),
					"sroa-clo-hof-devirt",
				),
				xaAirOptLicmStCheck(
					(xaAirSroaStN(m, "clo_noattr", "h.clo.new") == 1),
					"sroa-clo-no-attr-untouched",
				),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "clo_esc", "h.clo.new") == 1), "sroa-clo-returned-kept"),
				xaAirOptLicmStCheck((xaAirSroaStN(m, "clo_st", "h.clo.new") == 1), "sroa-clo-stored-kept"),
			},
			reverse(xaAirSroaBxSelftest()),
		)
	}
}

