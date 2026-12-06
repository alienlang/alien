// [Alien pure view (go) | 101 fns, 0 structs | 0 effectful]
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
		ok := ((rn == nil) ||
			(!(alHas(good, rn))) ||
			((!(pn == nil)) && alHas(nth(4, ctx), pn) && alEqual(alGet(nth(1, ctx), pn), rn)))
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
	if (alTruthy(alTail(dr)) && (fuel > 0) && (alLen(alHead(dr)) > 0)) {
		return xaAirSroaSolve(ctx, alHead(dr), alWrap((fuel - 1)))
	} else {
		return []any{
			func() any { if alTruthy(alTail(dr)) { return map[any]any{} }; return good }(),
			cs,
			reach,
			nth(1, cr),
		}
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

// Substitutes operands, dropping the arguments of removed parameters inside block references.
func xaAirSroaSubstOps(ops any, subst any, drop any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		return xaAirSroaSubstOps(
			alTail(ops),
			subst,
			drop,
			alCons(func() any {
				if alEq(tag, alSym("var")) {
					return xaAirSroaResolve(op, subst, 64)
				} else if alEq(tag, alSym("blk-ref")) {
					return xaAirSroaSubstBlkRef(op, subst, drop)
				} else if (alEq(tag, alSym("sw-arm")) && alEq(xaAirVOpTag(nth(2, op)), alSym("blk-ref"))) {
					return []any{alSym("sw-arm"), nth(1, op), xaAirSroaSubstBlkRef(nth(2, op), subst, drop)}
				} else {
					return op
				}
			}(), acc),
		)
	}
}

// Block reference with the arguments of its target's removed parameters dropped and the rest substituted.
func xaAirSroaSubstBlkRef(op any, subst any, drop any) any {
	return []any{
		alSym("blk-ref"),
		nth(1, op),
		xaAirSroaDropArgs(nth(2, op), 0, alGet(drop, nth(1, op)), subst, nil),
	}
}

// Block-reference argument list without the dropped indices, the rest substituted.
func xaAirSroaDropArgs(args any, j any, dj any, subst any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else if alTruthy(xaAirSroaIntInP(j, dj)) {
		return xaAirSroaDropArgs(alTail(args), alWrap((j + 1)), dj, subst, acc)
	} else {
		return xaAirSroaDropArgs(
			alTail(args),
			alWrap((j + 1)),
			dj,
			subst,
			alCons(xaAirSroaResolve(alHead(args), subst, 64), acc),
		)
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
					xaAirSroaSubstOps(xaAirInstArgs(ins), subst, nth(3, tbl), nil),
					xaAirSroaFacts(xaAirInstFacts(ins), subst, nth(2, tbl), nil),
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				), acc),
			)
		}
	}
}

// Block parameters without the dropped indices, the `len-of` facts of the rest renamed like instruction facts.
func xaAirSroaRwParams(ps any, j any, dj any, tbl any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if alTruthy(xaAirSroaIntInP(j, dj)) {
		return xaAirSroaRwParams(alTail(ps), alWrap((j + 1)), dj, tbl, acc)
	} else {
		p := alHead(ps)
		return xaAirSroaRwParams(
			alTail(ps),
			alWrap((j + 1)),
			dj,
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
				xaAirSroaSubstOps(xaAirTermArgs(term), nth(1, tbl), nth(3, tbl), nil),
				xaAirTermSrc(term),
				xaAirTermAttrs(term),
			)
			nblk := xaAirMkBlk(
				xaAirBlkId(blk),
				bname,
				xaAirSroaRwParams(xaAirBlkParams(blk), 0, alGet(nth(3, tbl), bname), tbl, nil),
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

// One SROA round over a function: discovery, aliasing, the escape fixed point and the rewrite. Returns `fn` itself when
// no root survives.
func xaAirSroaRound(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	disc := xaAirSroaDiscover(blocks, nb)
	names := nth(1, disc)
	if (names == nil) {
		return fn
	} else {
		cfg := xaAirSroaCfgLoop(blocks, 0, nb, map[any]any{}, map[any]any{})
		af := xaAirSroaAliasFix(
			blocks,
			alHead(cfg),
			alTail(cfg),
			nth(2, disc),
			xaAirSroaSeedAlias(names, map[any]any{}),
			map[any]any{},
			8,
		)
		blkidx := xaAirSroaBlkidx(blocks, 0, nb, map[any]any{})
		ctx := []any{nth(0, disc), alHead(af), blocks, blkidx, alTail(af), names}
		sv := xaAirSroaSolve(ctx, xaAirSroaAllGood(names, map[any]any{}), alWrap((xaListLen(names) + 1)))
		good := nth(0, sv)
		if (alLen(good) == 0) {
			return fn
		} else {
			t0 := xaAirSroaPlan(
				names,
				ctx,
				good,
				nth(3, sv),
				[]any{map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}},
			)
			dd := xaAirSroaPlanAliases(mapKeys(alHead(af)), ctx, good, map[any]any{}, map[any]any{})
			tbl := []any{nth(0, t0), nth(1, t0), alHead(dd), alTail(dd)}
			return xaAirOptRebuildFn(
				fn,
				xaAirSroaRwBlocks(blocks, 0, nb, nth(2, sv), nth(2, nth(1, sv)), tbl, nil),
			)
		}
	}
}

// Repeats SROA rounds (bounded by `fuel`) so a record that only escaped into another record's fields (`Point` inside
// `Rect`) is replaced once its container is gone.
func xaAirSroaFnLoop(fn any, fuel int64) any {
	if (fuel <= 0) {
		return fn
	} else {
		r := xaAirSroaRound(fn)
		if alEq(r, fn) {
			return fn
		} else {
			return xaAirSroaFnLoop(r, alWrap((fuel - 1)))
		}
	}
}

// Public per-function entry: scalar-replaces non-escaping fresh records of `-O2` (`loop-opt`) functions, returning
// other functions (the runtime, `-O1` code) unchanged.
func xaAirOptSroaFn(fn any) any {
	if alTruthy(xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt")) {
		return xaAirSroaFnLoop(fn, 4)
	} else {
		return fn
	}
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
					alEqual(rtName, "rt_b_vec_ref")))
		},
	)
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
// function without `loop-opt` is untouched, and the rewritten module passes the AIR verifier. Returns nil on success or
// the failing check names.
func xaAirSroaSelftest() any {
	pr := xaAirParseStr(alCat("(air-module st_sroa\n", alCat(xaAirSroaStSrcA(), alCat(xaAirSroaStSrcB(), xaAirSroaStSrcC()))))
	if alTruthy(xaAirErrP(pr)) {
		return []any{alCat("sroa-parse: ", alStr(alTail(pr)))}
	} else {
		m0 := alTail(pr)
		fns := xaAirSroaStMap(xaAirModFuncs(m0), nil)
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
			},
			nil,
		)
	}
}

