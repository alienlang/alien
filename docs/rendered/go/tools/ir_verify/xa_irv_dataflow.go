// [Alien pure view (go) | 124 fns, 0 structs | 0 effectful]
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alMapFold[A any, K comparable, V any](fn func(A, K, V) A, init A, m map[K]V) A {
	acc := init
	for k, v := range m {
		acc = fn(acc, k, v)
	}
	return acc
}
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
func alValues(xs ...any) []any { return xs }
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}

// Resolve a memory-access base register to its entry_rsp-relative offset (`i64`), `'raw` (unframed rbp or
// unknown stack offset), or `nil` when the register is not known to be rbp/rsp-derived (R2-03).
func xavFpBaseEa(base int64, rsp int64, framed bool, fpm XaiFpMap) any {
	if (base == 4) {
		return rsp
	} else if (base == 5) {
		if alTruthy(framed) {
			return -8
		} else {
			return alSym("raw")
		}
	} else if (alLen(fpm) == 0) {
		return nil
	} else {
		return alMapGetOr(fpm, base, nil)
	}
}

// 16-bit mask of the GPRs holding a frame address: rsp and rbp (this frame's or, unframed, the caller's) always, plus
// every register `fpm` tracks as rbp/rsp-derived (keys 0..15; keys 16..31 carry catch-record provenance instead).
func xavFpMask(fpm XaiFpMap) int64 {
	if alTruthy(xavFpmBareP(fpm)) {
		return 48
	} else {
		return xavFpMaskLoop(fpm, 0, 48)
	}
}

// Accumulate into `acc` the bit of every register from `r` up to 15 that `fpm` tracks as frame-derived.
func xavFpMaskLoop(fpm XaiFpMap, r int64, acc int64) int64 {
	if (r >= 16) {
		return acc
	} else {
		return xavFpMaskLoop(
			fpm,
			alWrap((r + 1)),
			func() any { if alHas(fpm, r) { return (acc | xavBitm(r)) }; return acc }(),
		)
	}
}

// Delete a single register `r`'s frame (`r`) and TC (`r+16`) provenance from `fpm` in O(1) without looping.
func xavFpmDelReg(fpm XaiFpMap, r int64) XaiFpMap {
	if alTruthy(xavFpmBareP(fpm)) {
		return fpm
	} else {
		f1 := func() any { if alHas(fpm, r) { return alDel(fpm, r) }; return fpm }()
		if alHas(f1, alWrap((r + 16))) {
			return alNarrow[XaiFpMap](alDel(f1, alWrap((r + 16))))
		} else {
			return f1
		}
	}
}

// Delete every register whose bit is set in `mask` from `fpm`, both its frame provenance (key r) and its
// catch-record provenance (key r + 16), terminating as soon as `mask` or `fpm` becomes empty.
func xavFpmDelMaskLoop(fpm XaiFpMap, mask int64, r int64) XaiFpMap {
	if ((mask == 0) || (r >= 16) || (alLen(fpm) == 0)) {
		return fpm
	} else if ((mask & 1) == 0) {
		return xavFpmDelMaskLoop(fpm, alShr(mask, 1), alWrap((r + 1)))
	} else {
		f1 := func() any { if alHas(fpm, r) { return alDel(fpm, r) }; return fpm }()
		f2 := func() any { if alHas(f1, alWrap((r + 16))) { return alDel(f1, alWrap((r + 16))) }; return f1 }()
		return xavFpmDelMaskLoop(f2, alShr(mask, 1), alWrap((r + 1)))
	}
}

// Clear every GPR in bitmask `mask` (bits 0..15) from the rbp/rsp-derived pointer map `fpm`. When bit 16 (`65536`) is
// set (vector scratch helpers that return their `rdi` buffer pointer in `rax`), copy `fpm[7]` onto `fpm[0]`.
func xavFpmDelMask(fpm XaiFpMap, mask int64) XaiFpMap {
	if ((mask == 0) || alTruthy(xavFpmBareP(fpm))) {
		return fpm
	} else {
		retRdiFp := (!((mask & 65536) == 0))
		be := func() any { if alTruthy(retRdiFp) { return alMapGetOr(fpm, 7, nil) }; return nil }()
		f1 := xavFpmDelMaskLoop(fpm, (mask & 65535), 0)
		if (alTruthy(retRdiFp) && (!(be == nil))) {
			return alNarrow[XaiFpMap](alPut(f1, 0, be))
		} else {
			return f1
		}
	}
}

// Mark every GPR in `mask` from `r` on, rsp and rbp excepted, as a frame address of unknown offset ('raw), dropping
// any catch-record provenance it carried.
func xavFpmTaintMask(fpm XaiFpMap, mask int64, r int64) XaiFpMap {
	if (r >= 16) {
		return fpm
	} else if (((mask & xavBitm(r)) == 0) || (r == 4) || (r == 5)) {
		return xavFpmTaintMask(fpm, mask, alWrap((r + 1)))
	} else {
		return xavFpmTaintMask(
			alPut(func() any { if alHas(fpm, alWrap((r + 16))) { return alDel(fpm, alWrap((r + 16))) }; return fpm }(), r, alSym("raw")),
			mask,
			alWrap((r + 1)),
		)
	}
}

// Thread-context (TC) provenance of register `r` (key r + 16), tracked like its frame provenance (key r): a pair
// `(kind . off)` for a pointer `off` bytes past a tracked base, 'raw for a TC-derived pointer of unknown base or
// offset, or nil. Kinds: 'tcb (the TC base, gs:[0]), 'ctop (the innermost catch record, gs:[208]), 'cslot (the free
// record slot h.catch.enter fills: gs:[208] + 32 or gs:[0] + 8704) and 'cprev (the previous record, `[ctop+0]`).
func xavFpmTcProv(fpm XaiFpMap, r int64) any {
	if alTruthy(xavFpmBareP(fpm)) {
		return nil
	} else {
		return alMapGetOr(fpm, alWrap((r + 16)), nil)
	}
}

// Exact catch-record kind of register `r`: the kind of a TC pointer at offset 0 from its base, else nil ('raw and
// offset pointers included). Only an exact 'cslot base may receive rbp and rsp (xav-amir-escape-allowed-p), and only an
// exact 'cslot or 'cprev value may become gs:[208] (xav-amir-implicit-mem-err).
func xavFpmTcKind(fpm XaiFpMap, r int64) any {
	if alTruthy(xavFpmBareP(fpm)) {
		return nil
	} else {
		p := alMapGetOr(fpm, alWrap((r + 16)), nil)
		if (pairp(p) && alEqual(alTail(p), 0)) {
			return alHead(p)
		} else {
			return nil
		}
	}
}

// Canonical TC provenance: an offset that left the bounded range (see xav-fpm-add-off) makes the pointer 'raw (the
// free catch slot is made canonical by xav-tc-canon-fpm, which needs the state's catch-chain facts).
func xavTcCanon(p any) any {
	if (pairp(p) && (!numberp(alTail(p)))) {
		return alSym("raw")
	} else {
		return p
	}
}

// TC provenance `p` that `lea`/`add`/`sub` computed in state `fpm`, with the free catch-record slot made canonical:
// `ctop + 32` is the free 'cslot only on a path where the chain is proven non-empty (key 32 'cnonempty, set on the
// non-zero edge of a gs:[208] test by xav-amir-cnonempty-blk): with gs:[208] == 0 it would be address 0x20, a NULL-page
// record that the depth check `cmp slot, tcb + 63392; jae` passes, so otherwise it stays a TC pointer of unknown
// offset; and `tcb + 8704`, the first catch-record slot, is the free 'cslot only while the chain is proven empty (key 32
// 'cempty, the zero edge, xav-amir-cempty-blk); otherwise it stays a catch-stack pointer that can neither be written
// through nor become gs:[208].
func xavTcCanonFpm(fpm XaiFpMap, p any) any {
	cf := alMapGetOr(fpm, 32, nil)
	if (!pairp(p)) {
		return p
	} else if (alEq(alHead(p), alSym("ctop")) && alEqual(alTail(p), 32)) {
		if alEq(cf, alSym("cnonempty")) {
			return alCons(alSym("cslot"), 0)
		} else {
			return alSym("raw")
		}
	} else if (alEq(cf, alSym("cempty")) && alEq(alHead(p), alSym("tcb")) && alEqual(alTail(p), 8704)) {
		return alCons(alSym("cslot"), 0)
	} else {
		return p
	}
}

// Drop the catch-chain facts of `fpm` where gs:[208] may change (calls, unwinds, gs: stores), since each describes the
// current chain top or its free slot: the emptiness proof (key 32, 'cempty or 'cnonempty), the fill state of the free
// record (key 33, xav-amir-cslot-fill-step) and the proof that the free slot lies inside the catch-record stack (key 34
// 'cbound, xav-amir-cbound-blk). The catch stack of the records this function installed (key 35, xav-amir-cstack-step)
// is kept: every verified function leaves gs:[208] as it found it.
func xavFpmDropCatchFacts(fpm XaiFpMap) XaiFpMap {
	f1 := func() any { if alHas(fpm, 32) { return alDel(fpm, 32) }; return fpm }()
	f2 := func() any { if alHas(f1, 33) { return alDel(f1, 33) }; return f1 }()
	if alHas(f2, 34) {
		return alNarrow[XaiFpMap](alDel(f2, 34))
	} else {
		return f2
	}
}

// Move TC provenance `p` by the immediate `imm` (`lea`, `add`, `sub`): nil stays nil, and 'raw, an unbounded immediate
// or an overflowing offset give 'raw, so no arithmetic launders a TC pointer.
func xavTcProvAdd(p any, imm any) any {
	if (p == nil) {
		return nil
	} else if pairp(p) {
		return xavTcCanon(alCons(alHead(p), xavFpmAddOff(alTail(p), imm)))
	} else {
		return alSym("raw")
	}
}

// Join two TC provenances (`cmovcc`, CFG merges): equal values survive and any disagreement, a TC pointer on one side
// only included, widens to 'raw.
func xavTcJoin(a any, b any) any {
	if ((a == nil) && (b == nil)) {
		return nil
	} else if alEqual(a, b) {
		return a
	} else {
		return alSym("raw")
	}
}

// True when some GPR of bitmask `mask`, from `r` up, carries TC provenance (keys 16..31 of `fpm`).
func xavTcAnyP(fpm XaiFpMap, mask int64, r int64) bool {
	if ((r >= 16) || (alShr(mask, r) == 0) || alTruthy(xavFpmBareP(fpm))) {
		return nil
	} else if ((!((mask & xavBit(r)) == 0)) && alHas(fpm, alWrap((r + 16)))) {
		return true
	} else {
		return xavTcAnyP(fpm, mask, alWrap((r + 1)))
	}
}

// Mark every GPR in `mask` from `r` on, rsp and rbp excepted, as a TC pointer of unknown base and offset ('raw).
func xavFpmTcTaintMask(fpm XaiFpMap, mask int64, r int64) XaiFpMap {
	if (r >= 16) {
		return fpm
	} else if (((mask & xavBit(r)) == 0) || (r == 4) || (r == 5)) {
		return xavFpmTcTaintMask(fpm, mask, alWrap((r + 1)))
	} else {
		return xavFpmTcTaintMask(alPut(fpm, alWrap((r + 16)), alSym("raw")), mask, alWrap((r + 1)))
	}
}

// True when `[off, off+w)` overlaps either catch-record stack: the primary one at `[8704..63392)` that h.catch.enter
// fills and the overflow records the runtime's closure call barrier places at `[66624..69632)`; both hold prev links
// (TC pointers) and saved rbp/rsp words.
// local
func xavTcCatchStackOverlapP(off int64, w int64) bool {
	end := alWrap((off + w))
	return (((off < 63392) && (end > 8704)) || ((off < 69632) && (end > 66624)))
}

// Allowlist of the thread-context bytes a load may read as plain data: `[off, off+w)` lies inside one word that never
// holds a stack address, a TC pointer or a pointer to runtime memory holding either (docs/internals.md lists the
// audit of the whole 128 KiB TC block): nursery-start gs:[16] (a GC heap address), nursery-size gs:[32], extra-argc
// gs:[200], mv-count gs:[216], the GC-scanned value slots mv-roots gs:[232..264), root-stash gs:[65480] and the reader
// cache gs:[69744..69800), the sandbox mode and fuel gs:[320..336), extra-args gs:[512..8704), arena-base/depth
// gs:[65488..65504) and the FFI heap pointer and limit gs:[70016..70032). Every other byte (the TC base, the catch
// chain and both catch-record stacks, the arena stack with its saved rbp and catch-top words, the xa-try / sandbox
// unwind record, stack limits, JIT root-range pointers, the FFI frame chain, the ACR words at 122880.. and everything
// outside the block) fails closed: its load is a frame address and a TC pointer of unknown offset.
func xavTcCleanP(off int64, w int64) bool {
	end := alWrap((off + w))
	return (((off >= 16) && (end <= 24)) ||
		((off >= 32) && (end <= 40)) ||
		((off >= 40) && (end <= 48)) ||
		((off >= 56) && (end <= 64)) ||
		((off >= 200) && (end <= 208)) ||
		((off >= 216) && (end <= 224)) ||
		((off >= 232) && (end <= 264)) ||
		((off >= 320) && (end <= 336)) ||
		((off >= 512) && (end <= 8704)) ||
		((off >= 65480) && (end <= 65504)) ||
		((off >= 69744) && (end <= 69800)) ||
		((off >= 70016) && (end <= 70032)))
}

// Taint mask of loading `[disp, disp + w)` through TC provenance `p`: bit 1 when the bytes may hold a TC pointer, bit
// 2 when they may hold a stack address. Through the TC base both bits are set unless the bytes are plain data
// (xav-tc-clean-p, the allowlist); through a catch record (ctop/cslot/cprev, 32 bytes) bit 1 marks the prev link and
// bit 2 the saved rbp/rsp; an unknown base, offset or displacement and bytes outside the record set both; 0 when `p`
// is nil.
func xavTcLoadTaint(p any, disp any, w int64) int64 {
	if (p == nil) {
		return 0
	} else if ((!pairp(p)) ||
		(!numberp(alTail(p))) ||
		(!(numberp(disp) && (disp >= -1000000000) && (disp <= 1000000000)))) {
		return 3
	} else {
		e := alWrap((alTail(p) + disp))
		end := alWrap((e + w))
		if alEq(alHead(p), alSym("tcb")) {
			if alTruthy(xavTcCleanP(e, w)) {
				return 0
			} else {
				return 3
			}
		} else if ((e < 0) || (end > 32)) {
			return 3
		} else {
			return (func() any { if (e < 8) { return 1 }; return 0 }() | func() any { if ((e < 24) && (end > 8)) { return 2 }; return 0 }())
		}
	}
}

// True when loading `[base+disp .. +w)` may read a saved `rbp`/`rsp` word or another stack address through a TC-derived
// base (xav-tc-load-taint bit 2): the loaded word is then a frame address of unknown offset.
// local
func xavFpmTcStackLoadP(fpm XaiFpMap, base int64, disp any, w int64) bool {
	return (!((xavTcLoadTaint(xavFpmTcProv(fpm, base), disp, w) & 2) == 0))
}

// True when loading `[base+disp .. +w)` may read a TC pointer through a TC-derived base (xav-tc-load-taint bit 1).
// local
func xavFpmTcPtrLoadP(fpm XaiFpMap, base int64, disp any, w int64) bool {
	return (!((xavTcLoadTaint(xavFpmTcProv(fpm, base), disp, w) & 1) == 0))
}

// Apply the load taint of `[base+disp .. +w)` (xav-tc-load-taint) to destination `d` of `f0`: a stack address makes it
// a frame address of unknown offset, a TC pointer a TC pointer of unknown offset.
// local
func xavFpmLoadDst(f0 XaiFpMap, fpm XaiFpMap, d int64, base int64, disp any, w int64) XaiFpMap {
	tm := xavTcLoadTaint(xavFpmTcProv(fpm, base), disp, w)
	f1 := func() any { if ((tm & 2) == 0) { return f0 }; return alPut(f0, d, alSym("raw")) }()
	if ((tm & 1) == 0) {
		return f1
	} else {
		return alNarrow[XaiFpMap](alPut(f1, alWrap((d + 16)), alSym("raw")))
	}
}

// TC provenance of a `gs:[off]` load of `w` bytes: the TC base gs:[0] and the catch chain gs:[208] read exactly, nil for
// plain data (xav-tc-clean-p), and 'raw for every other read (partial or unaligned reads of gs:[0] / gs:[208] included).
func xavTcGsLoadProv(off any, w int64) any {
	if (!(numberp(off) && (off >= -1000000000) && (off <= 1000000000))) {
		return alSym("raw")
	} else if ((off == 0) && (w == 8)) {
		return alCons(alSym("tcb"), 0)
	} else if ((off == 208) && (w == 8)) {
		return alCons(alSym("ctop"), 0)
	} else if alTruthy(xavTcCleanP(off, w)) {
		return nil
	} else {
		return alSym("raw")
	}
}

// True when a `gs:[off]` load of `w` bytes may read a stack address, so its destination becomes a frame address of
// unknown offset: every read but the exact TC base, the exact catch chain and plain data (xav-tc-clean-p).
func xavTcGsStackLoadP(off any, w int64) bool {
	if (!(numberp(off) && (off >= -1000000000) && (off <= 1000000000))) {
		return true
	} else if ((w == 8) && ((off == 0) || (off == 208))) {
		return nil
	} else {
		return (!(alTruthy(xavTcCleanP(off, w))))
	}
}

// Add a bounded integer displacement `imm` to a tracked stack-pointer offset `base-ea`, yielding `'raw` on overflow or unknown base.
func xavFpmAddOff(baseEa any, imm any) any {
	if (numberp(baseEa) &&
		numberp(imm) &&
		(baseEa >= -1000000000) &&
		(baseEa <= 1000000000) &&
		(imm >= -1000000000) &&
		(imm <= 1000000000)) {
		return alWrap((baseEa + imm))
	} else {
		return alSym("raw")
	}
}

// Advance the frame- and TC-provenance map across one non-call instruction, so no arithmetic launders a frame address
// or a thread-context pointer. Exact transfers: mov copies both provenances, lea and add/sub of an immediate move both
// offsets (`ctop + 32`, and `tcb + 8704` on a proven-empty chain, become the free 'cslot: xav-tc-canon-fpm), cmov
// joins, and lea-sib with a tracked base or index is 'raw. gs:[0] / gs:[208] loads start 'tcb / 'ctop, `[ctop+0]` is
// 'cprev, and a load that may read a stack address or a TC pointer (xav-tc-load-taint, xav-tc-gs-load-prov) gives a
// 'raw value of that kind; `lock cmpxchg` (74) keeps a tracked `rax` 'raw since a matching memory word leaves `rax`
// intact. Any other instruction that reads a tracked GPR as data (xor/sub/or/and/adc/sbb on either operand, imul,
// shifts, partial moves, conversions, ...) makes every GPR it writes 'raw of the same kind. Zeroing idioms define
// nothing, and neither do general loads whose base is untracked (docs/internals.md, Test-Coverage Gaps).
func xavStepFpmCore(ins []any, rsp int64, framed bool, fpm XaiFpMap, rmask int64, wmask int64) XaiFpMap {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 9, 59:
		return fpm
	case 1:
		d := xavI1(ins)
		s := xavI2(ins)
		if ((d == 4) || (d == 5)) {
			return xavFpmDelMask(fpm, wmask)
		} else {
			src := xavFpBaseEa(s, rsp, framed, fpm)
			tp := xavFpmTcProv(fpm, s)
			f0 := xavFpmDelReg(fpm, d)
			f1 := func() any { if (src == nil) { return f0 }; return alPut(f0, d, src) }()
			if (tp == nil) {
				return f1
			} else {
				return alNarrow[XaiFpMap](alPut(f1, alWrap((d + 16)), tp))
			}
		}
	case 14:
		d := xavI1(ins)
		base := xavI2(ins)
		disp := xavI3(ins)
		if ((d == 4) || (d == 5)) {
			return xavFpmDelMask(fpm, wmask)
		} else {
			be := xavFpBaseEa(base, rsp, framed, fpm)
			tp := xavTcCanonFpm(fpm, xavTcProvAdd(xavFpmTcProv(fpm, base), disp))
			f0 := xavFpmDelReg(fpm, d)
			f1 := func() any { if (be == nil) { return f0 }; return alPut(f0, d, xavFpmAddOff(be, disp)) }()
			if (tp == nil) {
				return f1
			} else {
				return alNarrow[XaiFpMap](alPut(f1, alWrap((d + 16)), tp))
			}
		}
	case 11, 12:
		d := xavI1(ins)
		imm := xavI2(ins)
		delta := func() any {
			if (op == 11) {
				return imm
			} else if (numberp(imm) && (imm >= -1000000000) && (imm <= 1000000000)) {
				return alWrap((0 - imm))
			} else {
				return alSym("raw")
			}
		}()
		if ((d == 4) || (d == 5)) {
			return xavFpmDelMask(fpm, wmask)
		} else {
			tp := xavTcCanonFpm(fpm, xavTcProvAdd(xavFpmTcProv(fpm, d), delta))
			f0 := xavFpmDelReg(fpm, d)
			f1 := func() any { if alHas(fpm, d) { return alPut(f0, d, xavFpmAddOff(alGet(fpm, d), delta)) }; return f0 }()
			if (tp == nil) {
				return f1
			} else {
				return alNarrow[XaiFpMap](alPut(f1, alWrap((d + 16)), tp))
			}
		}
	case 76:
		d := xavI2(ins)
		s := xavI3(ins)
		if ((d == 4) || (d == 5)) {
			return xavFpmDelMask(fpm, wmask)
		} else {
			da := func() any { if alHas(fpm, d) { return alGet(fpm, d) }; return nil }()
			sa := xavFpBaseEa(s, rsp, framed, fpm)
			tp := xavTcJoin(xavFpmTcProv(fpm, d), xavFpmTcProv(fpm, s))
			f0 := xavFpmDelReg(fpm, d)
			f1 := func() any {
				if ((da == nil) && (sa == nil)) {
					return f0
				} else if alEqual(da, sa) {
					return alPut(f0, d, da)
				} else {
					return alPut(f0, d, alSym("raw"))
				}
			}()
			if (tp == nil) {
				return f1
			} else {
				return alNarrow[XaiFpMap](alPut(f1, alWrap((d + 16)), tp))
			}
		}
	case 148:
		d := xavI1(ins)
		if ((d == 4) || (d == 5)) {
			return xavFpmDelMask(fpm, wmask)
		} else {
			f0 := xavFpmDelReg(fpm, d)
			f1 := func() any {
				if ((!(xavFpBaseEa(xavI2(ins), rsp, framed, fpm) == nil)) ||
					(!(xavFpBaseEa(xavI3(ins), rsp, framed, fpm) == nil))) {
					return alPut(f0, d, alSym("raw"))
				} else {
					return f0
				}
			}()
			if ((!(xavFpmTcProv(fpm, xavI2(ins)) == nil)) || (!(xavFpmTcProv(fpm, xavI3(ins)) == nil))) {
				return alNarrow[XaiFpMap](alPut(f1, alWrap((d + 16)), alSym("raw")))
			} else {
				return f1
			}
		}
	case 70:
		d := xavI1(ins)
		off := xavI2(ins)
		f0 := xavFpmDelReg(fpm, xavI1(ins))
		if ((d == 4) || (d == 5)) {
			return f0
		} else {
			f1 := func() any { if alTruthy(xavTcGsStackLoadP(off, 8)) { return alPut(f0, d, alSym("raw")) }; return f0 }()
			tp := xavTcGsLoadProv(off, 8)
			if (tp == nil) {
				return f1
			} else {
				return alNarrow[XaiFpMap](alPut(f1, alWrap((d + 16)), tp))
			}
		}
	case 2:
		d := xavI1(ins)
		base := xavI2(ins)
		disp := xavI3(ins)
		f0 := xavFpmDelReg(fpm, xavI1(ins))
		if ((d == 4) || (d == 5)) {
			return f0
		} else if (alEq(xavFpmTcKind(fpm, base), alSym("ctop")) && alEqual(disp, 0)) {
			return alNarrow[XaiFpMap](alPut(f0, alWrap((d + 16)), alCons(alSym("cprev"), 0)))
		} else {
			return xavFpmLoadDst(f0, fpm, d, base, disp, 8)
		}
	case 38, 135, 143:
		d := xavI1(ins)
		w := func() any {
			__xar_case_k_2 := op
			switch __xar_case_k_2 {
			case 38:
				return 1
			case 143:
				return 2
			default:
				return 4
			}
		}()
		f0 := xavFpmDelReg(fpm, xavI1(ins))
		if ((d == 4) || (d == 5)) {
			return f0
		} else {
			return xavFpmLoadDst(f0, fpm, d, xavI2(ins), xavI3(ins), w)
		}
	case 40, 42, 44, 187, 120:
		d := xavI1(ins)
		f0 := xavFpmDelReg(fpm, xavI1(ins))
		if ((d == 4) ||
			(d == 5) ||
			((xavFpmTcProv(fpm, xavI2(ins)) == nil) && (xavFpmTcProv(fpm, xavI3(ins)) == nil))) {
			return f0
		} else {
			return alNarrow[XaiFpMap](alPut(alPut(f0, d, alSym("raw")), alWrap((d + 16)), alSym("raw")))
		}
	case 72, 73:
		d := xavI3(ins)
		f0 := xavFpmDelReg(fpm, xavI3(ins))
		if ((d == 4) || (d == 5)) {
			return f0
		} else {
			return xavFpmLoadDst(f0, fpm, d, xavI1(ins), xavI2(ins), 8)
		}
	case 74:
		f0 := xavFpmDelReg(fpm, 0)
		tm := xavTcLoadTaint(xavFpmTcProv(fpm, xavI1(ins)), xavI2(ins), 8)
		f1 := func() any { if (alHas(fpm, 0) || (!((tm & 2) == 0))) { return alPut(f0, 0, alSym("raw")) }; return f0 }()
		if (alHas(fpm, 16) || (!((tm & 1) == 0))) {
			return alNarrow[XaiFpMap](alPut(f1, 16, alSym("raw")))
		} else {
			return f1
		}
	case 4, 15, 16, 80, 93:
		return xavFpmDelReg(fpm, xavI1(ins))
	default:
		if (wmask == 0) {
			return fpm
		} else {
			zeroP := (((op == 24) || (op == 27) || (op == 163)) && alEqual(xavI1(ins), xavI2(ins)))
			f0 := func() any { if ((!alTruthy(zeroP)) && (!((rmask & xavFpMask(fpm)) == 0))) { return xavFpmTaintMask(fpm, wmask, 0) }; return xavFpmDelMask(fpm, wmask) }()
			if ((!alTruthy(zeroP)) && alTruthy(xavTcAnyP(fpm, rmask, 0))) {
				return xavFpmTcTaintMask(f0, wmask, 0)
			} else {
				return f0
			}
		}
	}
}

// Advance `fpm` across `ins` (xav-step-fpm-core), first forgetting what the catch chain held (xav-fpm-catch-changed)
// at an instruction that may change gs:[208]: a call, a syscall or a gs: store overlapping it.
func xavStepFpm(ins []any, rsp int64, framed bool, fpm XaiFpMap, rmask int64, wmask int64) XaiFpMap {
	op := alHead(ins)
	return xavStepFpmCore(
		ins,
		rsp,
		framed,
		func() any {
			if ((op == 9) ||
				(op == 59) ||
				(op == 53) ||
				(((op == 71) || (op == 150)) &&
					alTruthy(func() any {
						off := nth(1, ins)
						return ((!numberp(off)) || ((off < 216) && (off > 200)))
					}()))) {
				return xavFpmCatchChanged(fpm)
			} else {
				return fpm
			}
		}(),
		rmask,
		wmask,
	)
}

// State `fpm` after gs:[208] may have changed: the proven-empty catch chain marker (key 32) is dropped and a register
// still holding a pointer relative to the old chain top ('ctop, 'cslot or 'cprev, any offset) becomes a TC pointer of
// unknown offset, so no stale record pointer proves the chain empty, fills a record or becomes gs:[208] again.
func xavFpmCatchChanged(fpm XaiFpMap) XaiFpMap {
	if alTruthy(xavFpmBareP(fpm)) {
		return fpm
	} else {
		return xavFpmCatchChangedLoop(xavFpmDropCatchFacts(fpm), 0)
	}
}

// Turn the catch-record provenance ('ctop, 'cslot, 'cprev) of every register from `r` up to 15 into 'raw.
func xavFpmCatchChangedLoop(fpm XaiFpMap, r int64) XaiFpMap {
	if (r >= 16) {
		return fpm
	} else {
		p := alMapGetOr(fpm, alWrap((r + 16)), nil)
		return xavFpmCatchChangedLoop(
			func() any { if (pairp(p) && (!(alEq(alHead(p), alSym("tcb"))))) { return alPut(fpm, alWrap((r + 16)), alSym("raw")) }; return fpm }(),
			alWrap((r + 1)),
		)
	}
}

// Allocated but unwritten stack bytes of a function (fpm key 40, xav-amir-us-step): an ascending list of disjoint,
// non-adjacent entry_rsp-relative byte ranges `(lo . hi)`, nil when empty, so equal sets are `equal` lists.
func xavFpmUs(fpm XaiFpMap) any {
	if (alLen(fpm) == 0) {
		return nil
	} else {
		return alMapGetOr(fpm, 40, nil)
	}
}

// `fpm` with its uninitialized stack byte set (key 40) replaced by `u`; the key is absent when `u` is empty.
func xavFpmUsPut(fpm XaiFpMap, u any) XaiFpMap {
	if (!(u == nil)) {
		return alNarrow[XaiFpMap](alPut(fpm, 40, u))
	} else if alHas(fpm, 40) {
		return alNarrow[XaiFpMap](alDel(fpm, 40))
	} else {
		return fpm
	}
}

// True when `fpm` holds at most the unwritten stack byte set (key 40) and nursery headroom state (key 41), which no
// provenance, label, catch or no-heap-regs rule reads, so the empty-fpm fast paths of the MIR step stay exact.
func xavFpmBareP(fpm XaiFpMap) bool {
	n := alLen(fpm)
	return ((n == 0) ||
		(n == alWrap((func() any { if alHas(fpm, 40) { return 1 }; return 0 }() + func() any { if alHas(fpm, 41) { return 1 }; return 0 }()))))
}

// Nursery headroom state (fpm key 41): `(list hp-rem alloc-grant rdi-k hp-cand hp-pre)` or nil when all empty.
func xavFpmHp(fpm XaiFpMap) any {
	if (alLen(fpm) == 0) {
		return nil
	} else {
		return alMapGetOr(fpm, 41, nil)
	}
}

// `fpm` with its nursery headroom state (key 41) replaced by `hp`; key 41 is omitted when empty.
func xavFpmHpPut(fpm XaiFpMap, hp any) XaiFpMap {
	if ((hp == nil) ||
		((nth(0, hp) == 0) &&
			(nth(1, hp) == 0) &&
			(nth(2, hp) == 0) &&
			(nth(3, hp) == 0) &&
			(nth(4, hp) == nil))) {
		if alHas(fpm, 41) {
			return alNarrow[XaiFpMap](alDel(fpm, 41))
		} else {
			return fpm
		}
	} else {
		return alNarrow[XaiFpMap](alPut(fpm, 41, hp))
	}
}

// Look up register `r` in ascending `hp-pre` alist `pre`, returning its non-negative byte delta above `r12` or -1.
// local
func xavHpPreGet(pre any, r int64) int64 {
	if (pre == nil) {
		return -1
	} else if (alHead(alHead(pre)) == r) {
		return alTail(alHead(pre))
	} else if (alHead(alHead(pre)) > r) {
		return -1
	} else {
		return xavHpPreGet(alTail(pre), r)
	}
}

// Insert or replace `(r . d)` in ascending `hp-pre` alist `pre`.
// local
func xavHpPrePut(pre any, r int64, d int64, acc any) any {
	if (pre == nil) {
		return xavUsRevapp(acc, []any{alCons(r, d)})
	} else if (alHead(alHead(pre)) == r) {
		return xavUsRevapp(acc, alCons(alCons(r, d), alTail(pre)))
	} else if (alHead(alHead(pre)) > r) {
		return xavUsRevapp(acc, alCons(alCons(r, d), pre))
	} else {
		return xavHpPrePut(alTail(pre), r, d, alCons(alHead(pre), acc))
	}
}

// Remove every register in `wmask` from ascending `hp-pre` alist `pre`.
// local
func xavHpPreDelMask(pre any, wmask int64, acc any) any {
	if (pre == nil) {
		return xavUsRevapp(acc, nil)
	} else if (!((wmask & xavBit(alHead(alHead(pre)))) == 0)) {
		return xavHpPreDelMask(alTail(pre), wmask, acc)
	} else {
		return xavHpPreDelMask(alTail(pre), wmask, alCons(alHead(pre), acc))
	}
}

// Intersect two ascending `hp-pre` alists keeping only entries with identical `(reg . delta)`.
// local
func xavHpPreInter(a any, b any, acc any) any {
	if ((a == nil) || (b == nil)) {
		return xavUsRevapp(acc, nil)
	} else if (alHead(alHead(a)) < alHead(alHead(b))) {
		return xavHpPreInter(alTail(a), b, acc)
	} else if (alHead(alHead(a)) > alHead(alHead(b))) {
		return xavHpPreInter(a, alTail(b), acc)
	} else if (alTail(alHead(a)) == alTail(alHead(b))) {
		return xavHpPreInter(alTail(a), alTail(b), alCons(alHead(a), acc))
	} else {
		return xavHpPreInter(alTail(a), alTail(b), acc)
	}
}

// Monotone CFG join of two nursery headroom states `(hp-rem alloc-grant rdi-k hp-cand hp-pre)`.
func xavHpJoin(a any, b any) any {
	if ((a == nil) || (b == nil)) {
		return nil
	} else if alEqual(a, b) {
		return a
	} else {
		r1 := nth(0, a)
		r2 := nth(0, b)
		g1 := nth(1, a)
		g2 := nth(1, b)
		k1 := nth(2, a)
		k2 := nth(2, b)
		rem := func() any { if (r1 < r2) { return r1 }; return r2 }()
		g := func() any { if (g1 < g2) { return g1 }; return g2 }()
		rk := func() any { if (k1 == k2) { return k1 }; return 0 }()
		hc := (nth(3, a) & nth(3, b))
		pre := xavHpPreInter(nth(4, a), nth(4, b), nil)
		if ((rem == 0) && (g == 0) && (rk == 0) && (hc == 0) && (pre == nil)) {
			return nil
		} else {
			return []any{rem, g, rk, hc, pre}
		}
	}
}

// True when an unsaved write to nursery pointer `r12` is aligned, positive, and backed by proven `r13` headroom
// (`hp-rem` for `add r12, 8k`, `alloc-grant` for `lea r12, [rax + 8k]` after `rt_alloc`, or `hp-cand` for `mov r12, r`).
func xavAmirHpR12OkP(ins []any, fpm XaiFpMap, r12b int64) bool {
	op := alHead(ins)
	hp := xavFpmHp(fpm)
	rem := func() any { if (hp == nil) { return 0 }; return nth(0, hp) }()
	grant := func() any { if (hp == nil) { return 0 }; return nth(1, hp) }()
	hc := func() any { if (hp == nil) { return 0 }; return nth(3, hp) }()
	if ((op == 11) && (xavI1(ins) == 12)) {
		step := xavI2(ins)
		return (alTruthy(fixnump(step)) && (step > 0) && ((step & 7) == 0) && (step <= rem))
	} else if ((op == 14) && (xavI1(ins) == 12)) {
		base := xavI2(ins)
		step := xavI3(ins)
		return (alTruthy(fixnump(step)) &&
			(step > 0) &&
			((step & 7) == 0) &&
			(((base == 0) && (grant > 0) && (step <= grant)) || ((base == 12) && (step <= rem))))
	} else if ((op == 1) && (xavI1(ins) == 12)) {
		src := xavI2(ins)
		return (alTruthy(fixnump(src)) &&
			(src >= 0) &&
			(src < 16) &&
			(!((r12b & xavBit(src)) == 0)) &&
			(!((hc & xavBit(src)) == 0)))
	} else {
		return nil
	}
}

// Step nursery headroom `fpm[41]` across one non-call x86-64 instruction `ins`, reading old state from `fpm` and writing onto `fpm-out`.
func xavAmirHpStep(ins []any, op int64, wmask int64, r12BorrowedP bool, fpm XaiFpMap, fpmOut XaiFpMap) XaiFpMap {
	if alTruthy(r12BorrowedP) {
		return xavFpmHpPut(fpmOut, nil)
	} else {
		hp := xavFpmHp(fpm)
		rem := func() any { if (hp == nil) { return 0 }; return nth(0, hp) }()
		grant := func() any { if (hp == nil) { return 0 }; return nth(1, hp) }()
		rk := func() any { if (hp == nil) { return 0 }; return nth(2, hp) }()
		hc := func() any { if (hp == nil) { return 0 }; return nth(3, hp) }()
		pre := func() any { if (hp == nil) { return nil }; return nth(4, hp) }()
		rk1 := func() any {
			if ((op == 4) && (xavI1(ins) == 7)) {
				k := xavI2(ins)
				if (alTruthy(fixnump(k)) && (k > 0) && ((k & 7) == 0)) {
					return k
				} else {
					return 0
				}
			} else if (!((wmask & 128) == 0)) {
				return 0
			} else {
				return rk
			}
		}()
		if (!((wmask & 8192) == 0)) {
			return xavFpmHpPut(fpmOut, []any{0, 0, rk1, 0, nil})
		} else if (!((wmask & 4096) == 0)) {
			rem1 := func() any {
				if ((op == 11) && (xavI1(ins) == 12) && alTruthy(fixnump(xavI2(ins))) && (rem >= xavI2(ins))) {
					return alWrap((rem - xavI2(ins)))
				} else if ((op == 14) &&
					(xavI1(ins) == 12) &&
					(xavI2(ins) == 0) &&
					alTruthy(fixnump(xavI3(ins))) &&
					(grant >= xavI3(ins))) {
					return alWrap((grant - xavI3(ins)))
				} else if ((op == 14) &&
					(xavI1(ins) == 12) &&
					(xavI2(ins) == 12) &&
					alTruthy(fixnump(xavI3(ins))) &&
					(rem >= xavI3(ins))) {
					return alWrap((rem - xavI3(ins)))
				} else {
					return 0
				}
			}()
			return xavFpmHpPut(fpmOut, []any{rem1, 0, rk1, 0, nil})
		} else {
			grant1 := func() any { if ((wmask & 1) == 0) { return grant }; return 0 }()
			hc1 := (hc & ((wmask ^ 65535) & 65535))
			pre0 := func() any { if (pre == nil) { return nil }; return xavHpPreDelMask(pre, wmask, nil) }()
			pre1 := func() any {
				if ((op == 14) &&
					(!(xavI1(ins) == 12)) &&
					alTruthy(fixnump(xavI3(ins))) &&
					(xavI3(ins) > 0) &&
					((xavI3(ins) & 7) == 0)) {
					b := xavI2(ins)
					if (b == 12) {
						return xavHpPrePut(pre0, xavI1(ins), xavI3(ins), nil)
					} else if (xavHpPreGet(pre, b) >= 0) {
						return xavHpPrePut(pre0, xavI1(ins), alWrap((xavHpPreGet(pre, b) + xavI3(ins))), nil)
					} else {
						return pre0
					}
				} else if ((op == 11) &&
					(!(xavI1(ins) == 12)) &&
					alTruthy(fixnump(xavI2(ins))) &&
					(xavI2(ins) > 0) &&
					((xavI2(ins) & 7) == 0) &&
					(xavHpPreGet(pre, xavI1(ins)) >= 0)) {
					return xavHpPrePut(pre0, xavI1(ins), alWrap((xavHpPreGet(pre, xavI1(ins)) + xavI2(ins))), nil)
				} else if ((op == 1) && (!(xavI1(ins) == 12))) {
					s := xavI2(ins)
					if (s == 12) {
						return xavHpPrePut(pre0, xavI1(ins), 0, nil)
					} else if (xavHpPreGet(pre, s) >= 0) {
						return xavHpPrePut(pre0, xavI1(ins), xavHpPreGet(pre, s), nil)
					} else {
						return pre0
					}
				} else {
					return pre0
				}
			}()
			return xavFpmHpPut(fpmOut, []any{rem, grant1, rk1, hc1, pre1})
		}
	}
}

// Step nursery headroom `fpm[41]` across a call to `tgt`: `rt_alloc` grants `alloc-grant = rdi-k` when `0 < rdi-k <= 32768`
// (requests > 32768 B route to old-gen via `rt_w2s_large_old_p` and leave `r12` unchanged); any other call clears.
func xavAmirHpStepCall(tgt any, fpmIn XaiFpMap, fpmOut XaiFpMap) XaiFpMap {
	if alEqual(tgt, "rt_alloc") {
		hp := xavFpmHp(fpmIn)
		rk := func() any { if (hp == nil) { return 0 }; return nth(2, hp) }()
		return xavFpmHpPut(
			fpmOut,
			func() any { if ((rk > 0) && (rk <= 32768)) { return []any{0, rk, 0, 0, nil} }; return nil }(),
		)
	} else {
		return xavFpmHpPut(fpmOut, nil)
	}
}

// Target block, checked register, and headroom byte count `(values blk reg delta)` proven `reg <= r13` by a `cmp` + `jcc`
// ending block `[s, e)` when `hp-pre` maps `reg -> delta > 0`, else `(values -1 -1 0)`.
func xavAmirHpProveEdge(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64, fpm XaiFpMap) (int64, int64, int64) {
	hp := xavFpmHp(fpm)
	if ((hp == nil) || (nth(4, hp) == nil) || (alWrap((e - s)) < 2)) {
		return -1, -1, 0
	} else {
		ins1 := alAt(imap, alWrap((e - 2)))
		ins0 := alAt(imap, alWrap((e - 1)))
		op1 := alHead(ins1)
		op0 := alHead(ins0)
		if (!((op1 == 22) && ((op0 == 5) || (op0 == 6)))) {
			return -1, -1, 0
		} else {
			r1 := xavI1(ins1)
			r2 := xavI2(ins1)
			cc := xavI1(ins0)
			tgt := xavI2(ins0)
			tk := xavLblKey(tgt)
			tb := func() any { if alHas(l2b, tk) { return alGet(l2b, tk) }; return -1 }()
			pre := nth(4, hp)
			if (r2 == 13) {
				d := xavHpPreGet(pre, r1)
				if (d <= 0) {
					return -1, -1, 0
				} else if (alEqual(cc, "a") && (alTruthy(xavTrapLabelP(tgt)) || ((tb >= 0) && (!(tb == fallBlk))))) {
					return fallBlk, r1, d
				} else if (alEqual(cc, "be") && (tb >= 0) && (!(tb == fallBlk))) {
					return tb, r1, d
				} else {
					return -1, -1, 0
				}
			} else if (r1 == 13) {
				d := xavHpPreGet(pre, r2)
				if (d <= 0) {
					return -1, -1, 0
				} else if (alEqual(cc, "b") && (alTruthy(xavTrapLabelP(tgt)) || ((tb >= 0) && (!(tb == fallBlk))))) {
					return fallBlk, r2, d
				} else if (alEqual(cc, "ae") && (tb >= 0) && (!(tb == fallBlk))) {
					return tb, r2, d
				} else {
					return -1, -1, 0
				}
			} else {
				return -1, -1, 0
			}
		}
	}
}

// Lift `hp-rem` and set `hp-cand` bit for `reg` inside `fpm[41]` on edges entering `hp-blk`.
func xavAmirMarkHpEdges(edges XaiEdgeList, hpBlk int64, hpReg int64, hpD int64, acc XaiEdgeList) XaiEdgeList {
	if (edges == nil) {
		return reverse(acc)
	} else {
		ed := alHead(edges)
		st := alTail(ed)
		if (!(alHead(ed) == hpBlk)) {
			return xavAmirMarkHpEdges(alTail(edges), hpBlk, hpReg, hpD, alCons(ed, acc))
		} else {
			fpm := alAt(st, 10)
			hp := xavFpmHp(fpm)
			rem := func() any { if (hp == nil) { return 0 }; return nth(0, hp) }()
			grant := func() any { if (hp == nil) { return 0 }; return nth(1, hp) }()
			rk := func() any { if (hp == nil) { return 0 }; return nth(2, hp) }()
			hc := func() any { if (hp == nil) { return 0 }; return nth(3, hp) }()
			pre := func() any { if (hp == nil) { return nil }; return nth(4, hp) }()
			rem1 := func() any { if (hpD > rem) { return hpD }; return rem }()
			hc1 := (hc | xavBit(hpReg))
			nfpm := xavFpmHpPut(fpm, []any{rem1, grant, rk, hc1, pre})
			nst := xavAmirStCfiOf(
				xavAmirMkSt(
					alAt(st, 0),
					alAt(st, 1),
					alAt(st, 2),
					alAt(st, 3),
					alAt(st, 4),
					alAt(st, 5),
					alAt(st, 6),
					alAt(st, 7),
					alAt(st, 8),
					alAt(st, 9),
					nfpm,
					alAt(st, 11),
					alAt(st, 12),
					alAt(st, 13),
				),
				st,
			)
			return xavAmirMarkHpEdges(alTail(edges), hpBlk, hpReg, hpD, alCons(alCons(alHead(ed), nst), acc))
		}
	}
}

// The reversed range list `acc` prepended onto `tail`.
// local
func xavUsRevapp(acc any, tail any) any {
	if (acc == nil) {
		return tail
	} else {
		return xavUsRevapp(alTail(acc), alCons(alHead(acc), tail))
	}
}

// Byte range set `u` with `[a, b)` added, overlapping and adjacent ranges coalesced; `acc` holds the kept ranges
// below `a`, reversed.
func xavUsAdd(u any, a int64, b int64, acc any) any {
	if (a >= b) {
		return xavUsRevapp(acc, u)
	} else if (u == nil) {
		return xavUsRevapp(acc, []any{alCons(a, b)})
	} else if (alTail(alHead(u)) < a) {
		return xavUsAdd(alTail(u), a, b, alCons(alHead(u), acc))
	} else if (b < alHead(alHead(u))) {
		return xavUsRevapp(acc, alCons(alCons(a, b), u))
	} else {
		return xavUsAdd(
			alTail(u),
			func() any { if (alHead(alHead(u)) < a) { return alHead(alHead(u)) }; return a }(),
			func() any { if (alTail(alHead(u)) > b) { return alTail(alHead(u)) }; return b }(),
			acc,
		)
	}
}

// Byte range set `u` with `[a, b)` removed; `acc` holds the kept ranges below `a`, reversed.
func xavUsSub(u any, a int64, b int64, acc any) any {
	if ((u == nil) || (a >= b)) {
		return xavUsRevapp(acc, u)
	} else if (alTail(alHead(u)) <= a) {
		return xavUsSub(alTail(u), a, b, alCons(alHead(u), acc))
	} else if (b <= alHead(alHead(u))) {
		return xavUsRevapp(acc, u)
	} else {
		lo := alHead(alHead(u))
		hi := alTail(alHead(u))
		acc1 := func() any { if (lo < a) { return alCons(alCons(lo, a), acc) }; return acc }()
		if (b < hi) {
			return xavUsRevapp(acc1, alCons(alCons(b, hi), alTail(u)))
		} else {
			return xavUsSub(alTail(u), a, b, acc1)
		}
	}
}

// Byte range set `u` without `[a, b)`, `u` itself (no allocation) when the two do not meet.
func xavUsCut(u any, a int64, b int64) any {
	if alTruthy(xavUsHitP(u, a, b)) {
		return xavUsSub(u, a, b, nil)
	} else {
		return u
	}
}

// True when byte range set `u` meets the non-empty byte range `[a, b)`.
func xavUsHitP(u any, a int64, b int64) bool {
	return (xavUsFirstHit(u, a, b) >= 0)
}

// Offset from `a` of the first byte of `[a, b)` in byte range set `u`, or -1 when none is.
func xavUsFirstHit(u any, a int64, b int64) int64 {
	if ((u == nil) || (a >= b) || (b <= alHead(alHead(u)))) {
		return -1
	} else if (a < alTail(alHead(u))) {
		if (alHead(alHead(u)) > a) {
			return alWrap((alHead(alHead(u)) - a))
		} else {
			return 0
		}
	} else {
		return xavUsFirstHit(alTail(u), a, b)
	}
}

// Byte range set `u` without its bytes below `r`: the bytes an rsp increase to `r` frees.
func xavUsDropBelow(u any, r int64) any {
	if (u == nil) {
		return nil
	} else if (alTail(alHead(u)) <= r) {
		return xavUsDropBelow(alTail(u), r)
	} else if (alHead(alHead(u)) < r) {
		return alCons(alCons(r, alTail(alHead(u))), alTail(u))
	} else {
		return u
	}
}

// Union of byte range sets `u` and `v`, the CFG join of fpm key 40: a byte left unwritten on some path stays so.
func xavUsUnion(u any, v any) any {
	if (v == nil) {
		return u
	} else if ((u == nil) || alEqual(u, v)) {
		return v
	} else {
		return xavUsUnionLoop(u, v)
	}
}

// Loop of xav-us-union adding the ranges of `v` one by one.
// local
func xavUsUnionLoop(u any, v any) any {
	if (v == nil) {
		return u
	} else {
		return xavUsUnionLoop(xavUsAdd(u, alHead(alHead(v)), alTail(alHead(v)), nil), alTail(v))
	}
}

// Update left-side keys of `a` against `b` for CFG `fpm` join, returning `a` pointer-identical when unchanged.
// local
func xavFpmMergeLeft(ks XaiIntList, a XaiFpMap, b XaiFpMap) XaiFpMap {
	if (ks == nil) {
		return a
	} else {
		k := alHead(ks)
		va := alGet(a, k)
		a1 := func() any {
			if ((k == 36) || (k == 37) || (k == 39)) {
				m := (va | alMapGetOr(b, k, 0))
				if (m == va) {
					return a
				} else if (m == 0) {
					return alDel(a, k)
				} else {
					return alPut(a, k, m)
				}
			} else if (k == 40) {
				m := xavUsUnion(va, alMapGetOr(b, k, nil))
				if alEqual(m, va) {
					return a
				} else {
					return alPut(a, k, m)
				}
			} else if (k == 41) {
				m := xavHpJoin(va, alMapGetOr(b, k, nil))
				if (m == nil) {
					return alDel(a, k)
				} else if alEqual(m, va) {
					return a
				} else {
					return alPut(a, k, m)
				}
			} else if (alHas(b, k) && alEqual(va, alGet(b, k))) {
				return a
			} else if (k >= 32) {
				return alDel(a, k)
			} else if alEq(va, alSym("raw")) {
				return a
			} else {
				return alPut(a, k, alSym("raw"))
			}
		}()
		return xavFpmMergeLeft(alTail(ks), a1, b)
	}
}

// Add right-only keys of `b` (absent from original `orig-a`) into `acc` for CFG `fpm` join.
// local
func xavFpmMergeRight(ks XaiIntList, origA XaiFpMap, b XaiFpMap, acc XaiFpMap) XaiFpMap {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if alHas(origA, k) {
			return xavFpmMergeRight(alTail(ks), origA, b, acc)
		} else {
			acc1 := func() any {
				if ((k == 36) || (k == 37) || (k == 39)) {
					vb := alGet(b, k)
					if (vb == 0) {
						return acc
					} else {
						return alPut(acc, k, vb)
					}
				} else if (k == 40) {
					return alPut(acc, k, alGet(b, k))
				} else if (k >= 32) {
					return acc
				} else {
					return alPut(acc, k, alSym("raw"))
				}
			}()
			return xavFpmMergeRight(alTail(ks), origA, b, acc1)
		}
	}
}

// Merge two `fp-map` instances monotonically across a CFG join, returning `a` pointer-identical when `a` subsumes `b`.
func xavFpmMerge(a XaiFpMap, b XaiFpMap) XaiFpMap {
	if alEq(a, b) {
		return a
	} else if ((alLen(a) == 0) && (alLen(b) == 0)) {
		return a
	} else if (alLen(a) == 0) {
		return xavFpmMergeRight(mapKeys(b), a, b, a)
	} else if (alLen(b) == 0) {
		return xavFpmMergeLeft(mapKeys(a), a, b)
	} else {
		return xavFpmMergeRight(mapKeys(b), a, b, xavFpmMergeLeft(mapKeys(a), a, b))
	}
}

// Compare two `fp-map` instances entry-by-entry without generic HAMT NaN scans.
// local
func xavFpmEqLoop(ks XaiIntList, a XaiFpMap, b XaiFpMap) bool {
	if (ks == nil) {
		return true
	} else if alTruthy(func() any {
		k := alHead(ks)
		return alAnd(
			alHas(b, k),
			func() any {
				return func() any {
					va := alGet(a, k)
					vb := alGet(b, k)
					return (alEq(va, vb) || alEqual(va, vb))
				}()
			},
		)
	}()) {
		return xavFpmEqLoop(alTail(ks), a, b)
	} else {
		return nil
	}
}

// Fast pointer-first equality for `fp-map` instances.
func xavFpmEqP(a XaiFpMap, b XaiFpMap) bool {
	if alEq(a, b) {
		return true
	} else if (!(alLen(a) == alLen(b))) {
		return nil
	} else if (alLen(a) == 0) {
		return true
	} else {
		return xavFpmEqLoop(mapKeys(a), a, b)
	}
}

// Test whether a bit is set in the abstract state's frame/provenance flags word.
func xavFlagP(flags int64, bit int64) bool {
	return (!((flags & bit) == 0))
}

// Set a bit in the abstract state's frame/provenance flags word.
func xavFlagSet(flags int64, bit int64) int64 {
	return (flags | bit)
}

// Clear bit(s) in the frame/provenance flags word (bits 0..12; bits 16.. carry the running-count HI, kept).
func xavFlagClr(flags int64, bit int64) int64 {
	return (flags & (bit ^ -1))
}

// Extract the 2-bit value-kind tag (uninit/tagged/raw/any) for a GPR from the packed 32-bit word.
func xavVkGet(vk int64, r int64) int64 {
	return (alShr(vk, alWrap(alShl(r, 1))) & 3)
}

// Update a single GPR's 2-bit value-kind tag inside the packed 32-bit value-kind word.
func xavVkSet(vk int64, r int64, v int64) int64 {
	sh := alWrap(alShl(r, 1))
	clr := ((alWrap(alShl(3, sh)) ^ 4294967295) & 4294967295)
	return ((vk & clr) | alWrap(alShl((v & 3), sh)))
}

// Lattice total order: tagged(1) < any(3) < uninit(0) < raw(2)
func xavVkRank(v int64) int64 {
	__xar_case_k := v
	switch __xar_case_k {
	case 1:
		return 0
	case 3:
		return 1
	case 0:
		return 2
	default:
		return 3
	}
}

// Join two single-register value kinds using the conservative safety lattice (tagged < any < uninit < raw).
func xavVkJoin1(a int64, b int64) int64 {
	if (a == b) {
		return a
	} else if (xavVkRank(a) >= xavVkRank(b)) {
		return a
	} else {
		return b
	}
}

// Pointwise join of 16 two-bit value kinds. The inverted low bit is the high rank bit;
// the original high bit is the low rank bit. Select the right lane only when its rank is larger.
func xavVkJoin(v1 int64, v2 int64) int64 {
	diff := (v1 ^ v2)
	hiDiff := (diff & 1431655765)
	rightHiWins := (v1 & hiDiff)
	rightLoWins := (alShr(v2, 1) & alShr(diff, 1))
	right := (rightHiWins | (rightLoWins & (1431655765 ^ hiDiff)))
	lanes := (right | alWrap(alShl(right, 1)))
	return (v1 ^ (lanes & diff))
}

// Return (values gpr-reads gpr-writes xmm-reads xmm-writes) bitmasks for instruction
func xavInstRwMasks(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 5, 6, 7, 8, 20, 21, 46, 47, 48, 49, 50, 51, 191, 75, 105, 186:
		return alValues(0, 0, 0, 0)
	case 1:
		return alValues(xavBitm(xavI2(ins)), xavBitm(xavI1(ins)), 0, 0)
	case 2, 14, 38, 135:
		return alValues(xavBitm(xavI2(ins)), xavBitm(xavI1(ins)), 0, 0)
	case 3, 39, 136:
		return alValues((xavBitm(xavI1(ins)) | xavBitm(xavI3(ins))), 0, 0, 0)
	case 142:
		return alValues(xavBitm(xavI1(ins)), 0, 0, 0)
	case 4, 15, 16, 70:
		return alValues(0, xavBitm(xavI1(ins)), 0, 0)
	case 9:
		return alValues(0, 0, 0, 0)
	case 10, 13:
		return alValues(xavBitm(xavI1(ins)), 0, 0, 0)
	case 11, 12, 31, 32, 33, 34, 35, 36, 61, 62, 137, 138, 207, 183:
		b := xavBitm(xavI1(ins))
		return alValues(b, b, 0, 0)
	case 17, 71:
		return alValues(xavBitm(xavI2(ins)), 0, 0, 0)
	case 18:
		return alValues(xavBitm(xavI1(ins)), 0, 0, 0)
	case 19:
		return alValues(0, xavBitm(xavI1(ins)), 0, 0)
	case 22, 28:
		return alValues((xavBitm(xavI1(ins)) | xavBitm(xavI2(ins))), 0, 0, 0)
	case 24, 27, 163:
		d := xavI1(ins)
		s := xavI2(ins)
		if (d == s) {
			return alValues(0, xavBitm(d), 0, 0)
		} else {
			return alValues((xavBitm(d) | xavBitm(s)), xavBitm(d), 0, 0)
		}
	case 23, 25, 26, 29, 30, 37:
		d := xavI1(ins)
		s := xavI2(ins)
		return alValues((xavBitm(d) | xavBitm(s)), xavBitm(d), 0, 0)
	case 40, 42, 44, 187, 120:
		return alValues((xavBitm(xavI2(ins)) | xavBitm(xavI3(ins))), xavBitm(xavI1(ins)), 0, 0)
	case 41, 43, 45, 188, 190:
		return alValues((xavBitm(xavI1(ins)) | (xavBitm(xavI2(ins)) | xavBitm(xavI3(ins)))), 0, 0, 0)
	case 52:
		return alValues(1, 4, 0, 0)
	case 53:
		return alValues(1, 2051, 0, 0)
	case 54, 55:
		return alValues(194, 194, 0, 0)
	case 243, 244:
		return alValues(131, 130, 0, 0)
	case 56, 69, 189:
		return alValues(xavBitm(xavI2(ins)), xavBitm(xavI1(ins)), 0, 0)
	case 78, 139:
		return alValues((xavBitm(xavI1(ins)) | xavBitm(xavI2(ins))), xavBitm(xavI1(ins)), 0, 0)
	case 57, 58, 67:
		return alValues((xavBitm(xavI1(ins)) | 2), xavBitm(xavI1(ins)), 0, 0)
	case 59, 60:
		return alValues(xavBitm(xavI1(ins)), 0, 0, 0)
	case 63, 64:
		return alValues((1 | xavBitm(xavI1(ins))), 5, 0, 0)
	case 65, 66, 238:
		return alValues((5 | xavBitm(xavI1(ins))), 5, 0, 0)
	case 68:
		return alValues(0, 5, 0, 0)
	case 72, 73:
		return alValues((xavBitm(xavI1(ins)) | xavBitm(xavI3(ins))), xavBitm(xavI3(ins)), 0, 0)
	case 74:
		return alValues((1 | (xavBitm(xavI1(ins)) | xavBitm(xavI3(ins)))), 1, 0, 0)
	case 76:
		d := xavI2(ins)
		s := xavI3(ins)
		return alValues((xavBitm(d) | xavBitm(s)), xavBitm(d), 0, 0)
	case 77:
		return alValues(xavBitm(xavI2(ins)), xavBitm(xavI1(ins)), 0, 0)
	case 79, 92:
		return alValues(xavBitm(xavI2(ins)), 0, 0, xavBitm(xavI1(ins)))
	case 80, 84, 93, 132:
		return alValues(0, xavBitm(xavI1(ins)), xavBitm(xavI2(ins)), 0)
	case 81, 95, 97, 106, 111, 114, 121, 126, 127, 134:
		return alValues(xavBitm(xavI2(ins)), 0, 0, xavBitm(xavI1(ins)))
	case 196, 197, 210:
		return alValues((xavBitm(xavI2(ins)) | xavBitm(xavI3(ins))), 0, 0, xavBitm(xavI1(ins)))
	case 211:
		return alValues((xavBitm(xavI1(ins)) | xavBitm(xavI2(ins))), 0, xavBitm(xavI3(ins)), 0)
	case 180:
		return alValues(0, 0, 0, xavBitm(xavI1(ins)))
	case 82, 83, 85, 86, 87, 88, 89, 99, 100, 101, 102, 118, 119, 153, 154, 156, 157, 159, 160, 179, 181, 184, 185, 192, 193, 194, 195, 198, 199, 200, 201, 202, 203, 204, 205, 206, 208, 239, 240, 241, 242:
		d := xavI1(ins)
		s := xavI2(ins)
		return alValues(0, 0, (xavBitm(d) | xavBitm(s)), xavBitm(d))
	case 90, 94, 116, 117, 133, 152, 155, 209:
		return alValues(0, 0, xavBitm(xavI2(ins)), xavBitm(xavI1(ins)))
	case 158:
		d := xavI1(ins)
		s := xavI2(ins)
		return alValues(0, 0, (1 | (xavBitm(d) | xavBitm(s))), xavBitm(d))
	case 91:
		return alValues(0, 0, (xavBitm(xavI1(ins)) | xavBitm(xavI2(ins))), 0)
	case 96, 98, 107, 115, 122, 128, 151:
		return alValues(xavBitm(xavI1(ins)), 0, xavBitm(xavI3(ins)), 0)
	case 103:
		return alValues(3, 15, 0, 0)
	case 104:
		return alValues(2, 5, 0, 0)
	case 227, 228, 229:
		return alValues(4, 1, 0, 0)
	case 230, 231, 232:
		return alValues(5, 0, 0, 0)
	case 233:
		return alValues(2, 5, 0, 0)
	case 234:
		return alValues(7, 0, 0, 0)
	case 235, 236:
		return alValues(0, xavBitm(xavI1(ins)), 0, 0)
	case 237:
		return alValues(0, 0, 0, 0)
	case 108, 109, 123, 124, 129, 130, 131, 212, 213:
		return alValues(0, 0, (xavBitm(xavI2(ins)) | xavBitm(xavI3(ins))), xavBitm(xavI1(ins)))
	case 110, 125, 161, 162, 215, 216:
		return alValues(0, 0, (xavBitm(xavI1(ins)) | (xavBitm(xavI2(ins)) | xavBitm(xavI3(ins)))), xavBitm(xavI1(ins)))
	case 112:
		return alValues(0, 0, xavBitm(xavI2(ins)), xavBitm(xavI1(ins)))
	case 113:
		d := xavI1(ins)
		s1 := xavI2(ins)
		s2 := xavI3(ins)
		if (s1 == s2) {
			return alValues(0, 0, 0, xavBitm(d))
		} else {
			return alValues(0, 0, (xavBitm(s1) | xavBitm(s2)), xavBitm(d))
		}
	case 164, 165, 166, 167, 173, 214, 225, 226:
		return alValues(0, 0, xavBitm(xavI2(ins)), xavBitm(xavI1(ins)))
	case 168:
		d := xavI1(ins)
		s := xavI2(ins)
		if (d == s) {
			return alValues(0, 0, 0, xavBitm(d))
		} else {
			return alValues(0, 0, (xavBitm(d) | xavBitm(s)), xavBitm(d))
		}
	case 220:
		return alValues(0, 0, xavBitm(xavI1(ins)), xavBitm(xavI1(ins)))
	case 169, 170, 217, 218, 219, 221, 222, 223, 224:
		d := xavI1(ins)
		s := xavI2(ins)
		return alValues(0, 0, (xavBitm(d) | xavBitm(s)), xavBitm(d))
	case 171:
		return alValues(xavBitm(xavI2(ins)), 0, 0, xavBitm(xavI1(ins)))
	case 172, 174:
		return alValues(0, 0, (xavBitm(xavI2(ins)) | xavBitm(xavI3(ins))), xavBitm(xavI1(ins)))
	case 175, 176:
		return alValues(0, 0, (xavBitm(xavI1(ins)) | (xavBitm(xavI2(ins)) | xavBitm(xavI3(ins)))), xavBitm(xavI1(ins)))
	case 177:
		return alValues(0, xavBitm(xavI1(ins)), 0, 0)
	case 178:
		return alValues(xavBitm(xavI1(ins)), 0, 0, 0)
	default:
		return alValues(0, 0, 0, 0)
	}
}

// Find first set bit index in 16-bit mask (for diagnostic reporting)
func xavFirstBitLoop(mask int64, i int64) int64 {
	if (i >= 16) {
		return -1
	} else if (!((mask & alWrap(alShl(1, i))) == 0)) {
		return i
	} else {
		return xavFirstBitLoop(mask, alWrap((i + 1)))
	}
}

// Check whether [rbp + off] is inside the GC-scanned local slot window [-8*(nslots+1), -40]
func xavIsGcSlotP(framed bool, nslots int64, off int64) bool {
	return (alTruthy(framed) &&
		(nslots > 3) &&
		(off <= -40) &&
		(off >= alWrap((-8 * alWrap((nslots + 1))))))
}

// Floor-align signed byte offset to 8-byte slot boundary via two's-complement bitmask
func xavAlignDown8(x int64) int64 {
	return (x & -8)
}

// Taint every 8-byte GC slot in [gc-lo, -40] overlapping half-open byte range [lo, hi), keeping `'clob` and `'adr`.
func xavTaintGcLoop(slot int64, endSlot int64, rslots XaiRslotsMap) XaiRslotsMap {
	if (slot > endSlot) {
		return rslots
	} else {
		return xavTaintGcLoop(
			alWrap((slot + 8)),
			endSlot,
			func() any {
				tg := xavRsGet(rslots, slot)
				if (alEq(tg, alSym("clob")) || alEq(tg, alSym("adr"))) {
					return rslots
				} else {
					return xavRsPut(rslots, slot, true)
				}
			}(),
		)
	}
}

// Taint 8-byte stack slots overlapped by a raw/partial/unaligned store over [lo, hi): fully covered slots become raw (t),
// while a partially covered 'uninit or 'adr slot keeps its tag so unwritten bytes stay unreadable and address bytes keep
// provenance, and a call-clobbered dead spill ('clob) always stays 'clob.
func xavTaintStoreLoop(slot int64, endSlot int64, lo int64, hi int64, rslots XaiRslotsMap) XaiRslotsMap {
	if (slot > endSlot) {
		return rslots
	} else {
		return xavTaintStoreLoop(
			alWrap((slot + 8)),
			endSlot,
			lo,
			hi,
			func() any {
				tag := xavRsGet(rslots, slot)
				if (alEq(tag, alSym("clob")) ||
					(((slot < lo) || (alWrap((slot + 8)) > hi)) &&
						(alEq(tag, alSym("uninit")) || alEq(tag, alSym("adr"))))) {
					return rslots
				} else {
					return xavRsPut(rslots, slot, true)
				}
			}(),
		)
	}
}

// Clip a stack store span [lo, hi) below the frame header (-32) and apply coverage-aware raw tainting at any depth: a
// raw store far below the GC window still taints its slot, so a later 8-byte reload of it is raw, never "any".
func xavTaintStoreRange(lo int64, hi int64, rslots XaiRslotsMap) XaiRslotsMap {
	ahi := func() any { if (hi < -32) { return hi }; return -32 }()
	if (lo >= ahi) {
		return rslots
	} else {
		return xavTaintStoreLoop(xavAlignDown8(lo), xavAlignDown8(alWrap((ahi - 1))), lo, hi, rslots)
	}
}

// Mark the 8-byte stack slots at rbp offsets from OFF down to END (step 8) 'uninit (unknown contents); `'clob` dead
// spills and `'adr` address spills always keep their tag across slot reuse, and with KEEP-RAW plain raw slots stay raw.
func xavUninitRangeLoop(off any, end any, rslots any, keepRaw any) any {
	if (off < end) {
		return rslots
	} else {
		return xavUninitRangeLoop(
			alWrap((off - 8)),
			end,
			func() any {
				tag := xavRsGet(rslots, off)
				if (alEq(tag, alSym("clob")) || alEq(tag, alSym("adr")) || (alTruthy(keepRaw) && alEq(tag, true))) {
					return rslots
				} else {
					return xavRsPut(rslots, off, alSym("uninit"))
				}
			}(),
			keepRaw,
		)
	}
}

// Value kind of an 8-byte load from the frame slot at rbp offset ROFF (tracked when 8-aligned and <= TOP): 'nfx is a
// tagged pointer (1) and a raw tag is raw (2). An 'uninit GC slot of the counted window (GC-P: never written, or not
// scanned by the last GC) holds garbage, never a root, so it is raw (2); an 'uninit spill slot outside the window keeps
// "any" (3), as the allocator spills only non-pointer values there (a fixnum may live across a GC call unscanned).
// Other tracked slots are "any" (3) unless GC-P marks a scanned root (1). Above TOP, the frame header words (GC count
// word [rbp-8], saved rbp [rbp+0], return address [rbp+8]) are raw machine words (2) and only the caller's stack
// arguments ([rbp+16] and up) are "any" (3). A misaligned load splices the bytes of two slots: raw (2).
func xavFrameLoadKind(roff int64, top int64, rslots XaiRslotsMap, gcP bool) int64 {
	if (!((roff & 7) == 0)) {
		return 2
	} else if (roff > top) {
		if ((roff >= -8) && (roff < 16)) {
			return 2
		} else {
			return 3
		}
	} else {
		rtag := xavRsGet(rslots, roff)
		if (alEq(rtag, alSym("nfx")) || alEq(rtag, alSym("nfx-nil")) || alEq(rtag, alSym("fx"))) {
			return 1
		} else if alEq(rtag, alSym("uninit")) {
			if alTruthy(gcP) {
				return 2
			} else {
				return 3
			}
		} else if (!(rtag == nil)) {
			return 2
		} else if alTruthy(gcP) {
			return 1
		} else {
			return 3
		}
	}
}

// Running GC slot counts: bits 16.. of the frame flags word hold HI, the largest count any path into this point may
// have in [rbp-8], while nslots holds the smallest (xav-state-merge keeps both).
func xavHi(flags any) any {
	return alShr(flags, 16)
}

// Replace HI in a frame flags word.
func xavHiSet(flags any, h any) any {
	return ((flags & 65535) | alWrap(alShl(h, 16)))
}

// Access width of a SIB vector move (210 / 211): 32 bytes for the ymm kinds 2 / 3, else 16.
func xavVsibWidth(ins []any) int64 {
	k := nth(6, ins)
	if (alTruthy(fixnump(k)) && (k >= 2)) {
		return 32
	} else {
		return 16
	}
}

// Classify memory access via [base+disp] or SIB, returning (values mkind base disp width):
//   mkind: 0=none, 1=int-load, 2=flt-load, 3=int-store8 (mov-mr), 4=partial/atomic-store,
//          5=flt/simd-store, 6=sib-load, 7=sib-store
func xavMemAccessInfo(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 2:
		return alValues(1, xavI2(ins), xavI3(ins), 8)
	case 135:
		return alValues(1, xavI2(ins), xavI3(ins), 4)
	case 136:
		return alValues(4, xavI1(ins), xavI2(ins), 4)
	case 38:
		return alValues(1, xavI2(ins), xavI3(ins), 1)
	case 81:
		return alValues(2, xavI2(ins), xavI3(ins), 16)
	case 95:
		return alValues(2, xavI2(ins), xavI3(ins), 8)
	case 97:
		return alValues(2, xavI2(ins), xavI3(ins), 16)
	case 106:
		return alValues(2, xavI2(ins), xavI3(ins), 32)
	case 111:
		return alValues(2, xavI2(ins), xavI3(ins), 8)
	case 114:
		return alValues(2, xavI2(ins), xavI3(ins), 4)
	case 121:
		return alValues(2, xavI2(ins), xavI3(ins), 32)
	case 134:
		return alValues(2, xavI2(ins), xavI3(ins), 16)
	case 171:
		return alValues(2, xavI2(ins), xavI3(ins), 16)
	case 126:
		return alValues(2, xavI2(ins), xavI3(ins), 4)
	case 127:
		return alValues(2, xavI2(ins), xavI3(ins), 32)
	case 3:
		return alValues(3, xavI1(ins), xavI2(ins), 8)
	case 142:
		return alValues(3, xavI1(ins), xavI2(ins), 8)
	case 39:
		return alValues(4, xavI1(ins), xavI2(ins), 1)
	case 72, 73, 74:
		return alValues(4, xavI1(ins), xavI2(ins), 8)
	case 96:
		return alValues(5, xavI1(ins), xavI2(ins), 8)
	case 98:
		return alValues(5, xavI1(ins), xavI2(ins), 16)
	case 151:
		return alValues(5, xavI1(ins), xavI2(ins), 16)
	case 107:
		return alValues(5, xavI1(ins), xavI2(ins), 32)
	case 115:
		return alValues(5, xavI1(ins), xavI2(ins), 4)
	case 122:
		return alValues(5, xavI1(ins), xavI2(ins), 32)
	case 128:
		return alValues(5, xavI1(ins), xavI2(ins), 32)
	case 40:
		return alValues(6, xavI2(ins), 0, 1)
	case 42:
		return alValues(6, xavI2(ins), 0, 4)
	case 44:
		return alValues(6, xavI2(ins), 0, 8)
	case 187:
		return alValues(6, xavI2(ins), 0, 8)
	case 196:
		return alValues(6, xavI2(ins), 0, 8)
	case 197:
		return alValues(6, xavI2(ins), 0, 4)
	case 210:
		return alValues(6, xavI2(ins), 0, xavVsibWidth(ins))
	case 120:
		return alValues(6, xavI2(ins), 0, 4)
	case 41:
		return alValues(7, xavI1(ins), 0, 1)
	case 43:
		return alValues(7, xavI1(ins), 0, 4)
	case 45:
		return alValues(7, xavI1(ins), 0, 8)
	case 188:
		return alValues(7, xavI1(ins), 0, 8)
	case 190:
		return alValues(7, xavI1(ins), 0, 8)
	case 211:
		return alValues(7, xavI1(ins), 0, xavVsibWidth(ins))
	default:
		return alValues(0, 0, 0, 0)
	}
}

// Static .rodata object labels that may be tagged immediately after (15 dst lbl) via (11 dst tag), each only by its
// own tag and classified by its exact namespace (xav-amir-user-ns-p, never a namespace spelled inside a user function
// name such as `xclo:foo_xstr_1`). Excludes all defined .text code labels (code-lbls), function entries and the
// runtime code routines named like static closures (rt_clo_name, rt_clo_name_in_table) so raw code pointers cannot be
// laundered!
func xavStaticDataTagP(lbl any, tag int64, codeLbls XaiStrSet) bool {
	if ((!stringp(lbl)) ||
		((!(codeLbls == nil)) && alHas(codeLbls, xavLblKey(lbl))) ||
		alTruthy(xavAmirUserNsP(lbl, "xfn_")) ||
		alTruthy(xavAmirUserNsP(lbl, "xfn:")) ||
		alEqual(lbl, "rt_clo_name") ||
		alEqual(lbl, "rt_clo_name_in_table")) {
		return nil
	} else {
		__xar_case_k := tag
		switch __xar_case_k {
		case 2:
			return (alTruthy(xavAmirUserNsP(lbl, "xstr_")) || alTruthy(xavAmirUserNsP(lbl, "xbx_db_")))
		case 4:
			return (alTruthy(xavAmirUserNsP(lbl, "xclo_")) ||
				alTruthy(xavAmirUserNsP(lbl, "xclo:")) ||
				alTruthy(xavStrStartsWithP(lbl, "rt_clo_")))
		case 5:
			return (alTruthy(xavAmirUserNsP(lbl, "xbx_df64_")) || alTruthy(xavAmirUserNsP(lbl, "xbx_dtv_")))
		default:
			return nil
		}
	}
}

// Known non-fixnum mov-rrip data labels (symbols, empty string, bigints, quoted constants; not xg_* globals), by exact
// namespace (xav-amir-user-ns-p), so neither `xfn:foo_xsym_1` nor `alien_foo_xq_1` (code) counts as a value slot.
func xavRripNonfxLblP(lbl any) any {
	return alAnd(
		stringp(lbl),
		func() any {
			return alOr(
				alEqual(lbl, "rt_val_t"),
				func() any {
					return alOr(
						alEqual(lbl, "rt_val_empty_str"),
						func() any {
							return alOr(
								xavAmirUserNsP(lbl, "xsym_"),
								func() any {
									return alOr(xavAmirUserNsP(lbl, "xbig_"), func() any { return xavAmirUserNsP(lbl, "xq_") })
								},
							)
						},
					)
				},
			)
		},
	)
}

// Runtime helpers known to return non-fixnum tagged pointers (never fixnums)
func xavRtNonfxRetP(tgt any) any {
	return (stringp(tgt) &&
		(alEqual(tgt, "rt_b_cons") ||
			alEqual(tgt, "rt_alloc_clo") ||
			alEqual(tgt, "rt_make_clo") ||
			alEqual(tgt, "rt_b_vec") ||
			alEqual(tgt, "rt_b_cat") ||
			alEqual(tgt, "rt_b_str") ||
			alEqual(tgt, "rt_b_list") ||
			alEqual(tgt, "rt_b_map") ||
			alEqual(tgt, "rt_b_f64_box")))
}

// Update reg-vkind, raw-slots, and non-fixnum mask (nfx) for a non-call instruction.
// raw (2) is STICKY through arithmetic/bitwise/shift/lea/mul ops so raw cannot be laundered to any (3)!
// Non-fixnum tagged values (nil=7, heap/static pointers) are tracked in nfx so tag-forging ALU ops yield raw (2)!
func xavUpdateVkind(ins []any, prevIns any, prevVk int64, prevNfx int64, rsp int64, framed bool, nslots int64, vk int64, rslots XaiRslotsMap, r10Alloc bool, nfx int64, codeLbls XaiStrSet, fpm XaiFpMap) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 38, 40, 42, 56, 69, 78, 189, 80, 84, 93, 120, 132, 135, 137, 138, 207, 139, 183, 235, 236:
		d := xavI1(ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	case 53, 227, 228, 229:
		return alValues(xavVkSet(vk, 0, 2), rslots, xavNfxClr(nfx, 0))
	case 35, 36:
		dst := xavI1(ins)
		cnt := xavI2(ins)
		isPow2Mod := ((op == 35) &&
			(!(prevIns == nil)) &&
			(alHead(prevIns) == 34) &&
			(xavI1(prevIns) == dst) &&
			(xavI2(prevIns) == cnt) &&
			(xavVkGet(prevVk, dst) == 1) &&
			(!(alTruthy(xavNfxP(prevNfx, dst)))))
		if (cnt == 0) {
			return alValues(vk, rslots, nfx)
		} else if alTruthy(isPow2Mod) {
			return alValues(xavVkSet(vk, dst, 1), rslots, xavNfxClr(nfx, dst))
		} else {
			return alValues(xavVkSet(vk, dst, 2), rslots, xavNfxClr(nfx, dst))
		}
	case 58, 67:
		d := xavI1(ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	case 34:
		dst := xavI1(ins)
		cnt := (xavI2(ins) & 63)
		cur := xavVkGet(vk, dst)
		k := func() any {
			if (cnt == 0) {
				return cur
			} else if (cnt >= 3) {
				return 1
			} else if ((cur == 2) || alTruthy(xavNfxP(nfx, dst))) {
				return 2
			} else if (cur == 1) {
				return 1
			} else {
				return 3
			}
		}()
		nnfx := func() any { if (cnt == 0) { return nfx }; return xavNfxClr(nfx, dst) }()
		return alValues(xavVkSet(vk, dst, k), rslots, nnfx)
	case 52:
		return alValues(xavVkSet(vk, 2, 2), rslots, xavNfxClr(nfx, 2))
	case 65, 66, 68, 233, 238:
		return alValues(xavVkSet(xavVkSet(vk, 0, 2), 2, 2), rslots, xavNfxClr(xavNfxClr(nfx, 0), 2))
	case 77:
		dst := xavI1(ins)
		src := xavI2(ins)
		imm := xavI3(ins)
		sk := xavVkGet(vk, src)
		k := func() any {
			if ((imm & 7) == 0) {
				return 1
			} else if ((sk == 2) || alTruthy(xavNfxP(nfx, src))) {
				return 2
			} else if (sk == 1) {
				return 1
			} else {
				return 3
			}
		}()
		return alValues(xavVkSet(vk, dst, k), rslots, xavNfxClr(nfx, dst))
	case 4:
		dst := xavI1(ins)
		imm := xavI2(ins)
		isNil := alEqual(imm, 7)
		k := func() any { if (alTruthy(isNil) || alEqual(alMod(imm, 8), 0)) { return 1 }; return 2 }()
		return alValues(xavVkSet(vk, dst, k), rslots, xavNfxPut(nfx, dst, isNil))
	case 16:
		dst := xavI1(ins)
		lbl := xavI2(ins)
		return alValues(xavVkSet(vk, dst, 1), rslots, xavNfxPut(nfx, dst, xavRripNonfxLblP(lbl)))
	case 15:
		dst := xavI1(ins)
		return alValues(xavVkSet(vk, dst, 2), rslots, xavNfxClr(nfx, dst))
	case 14:
		dst := xavI1(ins)
		base := xavI2(ins)
		disp := xavI3(ins)
		lo := (disp & 7)
		bk := xavVkGet(vk, base)
		bnfx := xavNfxP(nfx, base)
		isStaticTag := alAnd(
			(!(prevIns == nil)),
			func() any {
				return alAnd(
					(alHead(prevIns) == 15),
					func() any {
						return alAnd(
							(xavI1(prevIns) == base),
							func() any {
								return xavStaticDataTagP(xavI2(prevIns), disp, codeLbls)
							},
						)
					},
				)
			},
		)
		isPtrTag := alOr(
			isStaticTag,
			func() any {
				return alOr(
					((base == 12) && (!(lo == 0))),
					func() any {
						return alAnd((base == 10), func() any { return alAnd((!(lo == 0)), func() any { return r10Alloc }) })
					},
				)
			},
		)
		k := func() any {
			if alTruthy(isPtrTag) {
				return 1
			} else if ((base == 12) && (lo == 0)) {
				return 2
			} else if (bk == 2) {
				return 2
			} else if (!(lo == 0)) {
				return 2
			} else if (alTruthy(bnfx) && (!(disp == 0))) {
				return 2
			} else if (bk == 1) {
				return 1
			} else {
				return 3
			}
		}()
		dnfx := alOr(
			isPtrTag,
			func() any {
				return alAnd(bnfx, func() any { return ((disp == 0) && (!(k == 2))) })
			},
		)
		return alValues(xavVkSet(vk, dst, k), rslots, xavNfxPut(nfx, dst, dnfx))
	case 1:
		d := xavI1(ins)
		s := xavI2(ins)
		return alValues(xavVkSet(vk, d, xavVkGet(vk, s)), rslots, xavNfxPut(nfx, d, xavNfxP(nfx, s)))
	case 2:
		dst := xavI1(ins)
		base := xavI2(ins)
		off := xavI3(ins)
		be := xavFpBaseEa(base, rsp, framed, fpm)
		if alEq(be, alSym("raw")) {
			return alValues(xavVkSet(vk, dst, 2), rslots, xavNfxClr(nfx, dst))
		} else if (alTruthy(framed) && numberp(be)) {
			roff := alWrap((alWrap((be + off)) + 8))
			return alValues(xavVkSet(vk, dst, xavFrameLoadKind(roff, -40, rslots, xavIsGcSlotP(framed, nslots, roff))), rslots, xavNfxPut(
				nfx,
				dst,
				alAnd(
					((roff & 7) == 0),
					func() any {
						return func() any {
							rt := xavRsGet(rslots, roff)
							return (alEq(rt, alSym("nfx")) || alEq(rt, alSym("nfx-nil")))
						}()
					},
				),
			))
		} else if numberp(be) {
			return alValues(xavVkSet(vk, dst, 2), rslots, xavNfxClr(nfx, dst))
		} else {
			return alValues(xavVkSet(vk, dst, 3), rslots, xavNfxClr(nfx, dst))
		}
	default:
		return xavUpdateVkindMem(
			ins,
			prevIns,
			prevVk,
			prevNfx,
			rsp,
			framed,
			nslots,
			vk,
			rslots,
			r10Alloc,
			nfx,
			codeLbls,
			fpm,
		)
	}
}

// Continues xav-update-vkind for stores (mov-mr, mov-mi64, partial, lock RMW, float/SIMD) and immediate/register ALU ops.
// local
func xavUpdateVkindMem(ins []any, prevIns any, prevVk int64, prevNfx int64, rsp int64, framed bool, nslots int64, vk int64, rslots XaiRslotsMap, r10Alloc bool, nfx int64, codeLbls XaiStrSet, fpm XaiFpMap) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 3:
		base := nth(1, ins)
		off := nth(2, ins)
		src := nth(3, ins)
		be := xavFpBaseEa(base, rsp, framed, fpm)
		if (alTruthy(framed) && numberp(be)) {
			roff := alWrap((alWrap((be + off)) + 8))
			if (((roff & 7) == 0) && (roff <= -40)) {
				sk := xavVkGet(vk, src)
				if ((sk == 2) || (sk == 0)) {
					return alValues(vk, xavRsPut(rslots, roff, true), nfx)
				} else if alTruthy(xavNfxP(nfx, src)) {
					return alValues(vk, xavRsPut(rslots, roff, alSym("nfx")), nfx)
				} else {
					return alValues(vk, xavRsDel(rslots, roff), nfx)
				}
			} else {
				return alValues(vk, xavTaintStoreRange(roff, alWrap((roff + 8)), rslots), nfx)
			}
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 142:
		base := nth(1, ins)
		off := nth(2, ins)
		imm := nth(3, ins)
		be := xavFpBaseEa(base, rsp, framed, fpm)
		if (alTruthy(framed) && numberp(be)) {
			roff := alWrap((alWrap((be + off)) + 8))
			if (((roff & 7) == 0) && (roff <= -40)) {
				return alValues(vk, func() any {
					if alEqual(imm, 7) {
						return xavRsPut(rslots, roff, alSym("nfx"))
					} else if ((imm & 7) == 0) {
						return xavRsDel(rslots, roff)
					} else {
						return xavRsPut(rslots, roff, true)
					}
				}(), nfx)
			} else {
				return alValues(vk, xavTaintStoreRange(roff, alWrap((roff + 8)), rslots), nfx)
			}
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 39, 136:
		base := nth(1, ins)
		off := nth(2, ins)
		width := func() any { if (op == 136) { return 4 }; return 1 }()
		be := xavFpBaseEa(base, rsp, framed, fpm)
		if (alTruthy(framed) && numberp(be)) {
			roff := alWrap((alWrap((be + off)) + 8))
			return alValues(vk, xavTaintStoreRange(roff, alWrap((roff + width)), rslots), nfx)
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 72, 73, 74:
		base := nth(1, ins)
		off := nth(2, ins)
		d := func() any { if (op == 74) { return 0 }; return nth(3, ins) }()
		be := xavFpBaseEa(base, rsp, framed, fpm)
		fp := alAnd(framed, func() any { return numberp(be) })
		roff := func() any { if alTruthy(fp) { return alWrap((alWrap((be + off)) + 8)) }; return 0 }()
		lk := func() any {
			if alEq(be, alSym("raw")) {
				return 2
			} else if alTruthy(fp) {
				return xavFrameLoadKind(roff, -40, rslots, xavIsGcSlotP(framed, nslots, roff))
			} else if numberp(be) {
				return 2
			} else {
				return 3
			}
		}()
		dk := func() any { if (op == 74) { return xavVkJoin1(lk, xavVkGet(vk, 0)) }; return lk }()
		ln := alAnd(
			fp,
			func() any {
				return alAnd(
					((roff & 7) == 0),
					func() any {
						return func() any {
							rt := xavRsGet(rslots, roff)
							return (alEq(rt, alSym("nfx")) || alEq(rt, alSym("nfx-nil")))
						}()
					},
				)
			},
		)
		dnfx := func() any { if (op == 74) { return alOr(ln, func() any { return xavNfxP(nfx, 0) }) }; return ln }()
		nrslots := func() any { if alTruthy(fp) { return xavTaintStoreRange(roff, alWrap((roff + 8)), rslots) }; return rslots }()
		return alValues(xavVkSet(vk, d, dk), nrslots, xavNfxPut(nfx, d, dnfx))
	case 96, 98, 107, 115, 122, 128, 151:
		base := nth(1, ins)
		off := nth(2, ins)
		width := func() any {
			__xar_case_k_2 := op
			switch __xar_case_k_2 {
			case 115:
				return 4
			case 96:
				return 8
			case 98, 151:
				return 16
			default:
				return 32
			}
		}()
		be := xavFpBaseEa(base, rsp, framed, fpm)
		if (alTruthy(framed) && numberp(be)) {
			roff := alWrap((alWrap((be + off)) + 8))
			return alValues(vk, xavTaintStoreRange(roff, alWrap((roff + width)), rslots), nfx)
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 11, 12, 32, 33:
		dst := nth(1, ins)
		imm := nth(2, ins)
		cur := xavVkGet(vk, dst)
		dnfx := xavNfxP(nfx, dst)
		isStaticTag := alAnd(
			(op == 11),
			func() any {
				return alAnd(
					(!(prevIns == nil)),
					func() any {
						return alAnd(
							(alHead(prevIns) == 15),
							func() any {
								return alAnd(
									(nth(1, prevIns) == dst),
									func() any {
										return xavStaticDataTagP(nth(2, prevIns), imm, codeLbls)
									},
								)
							},
						)
					},
				)
			},
		)
		isAllocTag := alAnd(
			(op == 11),
			func() any {
				return alAnd(
					(dst == 10),
					func() any {
						return alAnd(r10Alloc, func() any { return ((imm >= 1) && (imm <= 6)) })
					},
				)
			},
		)
		k := func() any {
			if (alTruthy(isStaticTag) || alTruthy(isAllocTag)) {
				return 1
			} else if (cur == 2) {
				return 2
			} else if (!((imm & 7) == 0)) {
				return 2
			} else if (alTruthy(dnfx) && (!(alEqual(imm, 0)))) {
				return 2
			} else {
				return cur
			}
		}()
		nnfx := func() any {
			if (alTruthy(isStaticTag) || alTruthy(isAllocTag)) {
				return xavNfxSet(nfx, dst)
			} else if (alTruthy(dnfx) && alEqual(imm, 0) && (!(k == 2))) {
				return nfx
			} else {
				return xavNfxClr(nfx, dst)
			}
		}()
		return alValues(xavVkSet(vk, dst, k), rslots, nnfx)
	case 31:
		dst := nth(1, ins)
		imm := nth(2, ins)
		k := func() any { if ((imm & 7) == 0) { return 1 }; return 2 }()
		return alValues(xavVkSet(vk, dst, k), rslots, xavNfxClr(nfx, dst))
	case 24, 27:
		d := nth(1, ins)
		s := nth(2, ins)
		if (d == s) {
			return alValues(xavVkSet(vk, d, 1), rslots, xavNfxClr(nfx, d))
		} else {
			dk := xavVkGet(vk, d)
			sk := xavVkGet(vk, s)
			return alValues(xavVkSet(
				vk,
				d,
				func() any {
					if ((dk == 2) || (sk == 2) || alTruthy(xavNfxP(nfx, d)) || alTruthy(xavNfxP(nfx, s))) {
						return 2
					} else if ((dk == 1) && (sk == 1)) {
						return 1
					} else {
						return 3
					}
				}(),
			), rslots, xavNfxClr(nfx, d))
		}
	case 163:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, func() any { if (d == nth(2, ins)) { return 1 }; return 2 }()), rslots, xavNfxClr(nfx, d))
	case 23, 25, 26:
		d := nth(1, ins)
		s := nth(2, ins)
		dk := xavVkGet(vk, d)
		sk := xavVkGet(vk, s)
		return alValues(xavVkSet(
			vk,
			d,
			func() any {
				if ((dk == 2) || (sk == 2) || alTruthy(xavNfxP(nfx, d)) || alTruthy(xavNfxP(nfx, s))) {
					return 2
				} else if ((dk == 1) && (sk == 1)) {
					return 1
				} else {
					return 3
				}
			}(),
		), rslots, xavNfxClr(nfx, d))
	case 29, 30:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	default:
		return xavUpdateVkindAlu(
			ins,
			prevIns,
			prevVk,
			prevNfx,
			rsp,
			framed,
			nslots,
			vk,
			rslots,
			r10Alloc,
			nfx,
			codeLbls,
			fpm,
		)
	}
}

// Finishes xav-update-vkind for imul-rr, neg/not, SIB lea, pop, gs: loads, cmov, mul and cpuid/xgetbv; others keep state.
// local
func xavUpdateVkindAlu(ins []any, prevIns any, prevVk int64, prevNfx int64, rsp int64, framed bool, nslots int64, vk int64, rslots XaiRslotsMap, r10Alloc bool, nfx int64, codeLbls XaiStrSet, fpm XaiFpMap) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 37:
		d := nth(1, ins)
		s := nth(2, ins)
		dk := xavVkGet(vk, d)
		sk := xavVkGet(vk, s)
		isFxMul := alAnd(
			(!(prevIns == nil)),
			func() any {
				return alAnd(
					(alHead(prevIns) == 36),
					func() any {
						return alAnd(
							(nth(2, prevIns) == 3),
							func() any {
								return alOr(
									alAnd(
										(nth(1, prevIns) == d),
										func() any {
											return func() any {
												pk := xavVkGet(prevVk, d)
												return (((pk == 1) || (pk == 3)) &&
													(!(alTruthy(xavNfxP(prevNfx, d)))) &&
													((sk == 1) || (sk == 3)) &&
													(!(alTruthy(xavNfxP(nfx, s)))))
											}()
										},
									),
									func() any {
										return alAnd(
											(nth(1, prevIns) == s),
											func() any {
												return func() any {
													pk := xavVkGet(prevVk, s)
													return (((pk == 1) || (pk == 3)) &&
														(!(alTruthy(xavNfxP(prevNfx, s)))) &&
														((dk == 1) || (dk == 3)) &&
														(!(alTruthy(xavNfxP(nfx, d)))))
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
		return alValues(xavVkSet(
			vk,
			d,
			func() any {
				if alTruthy(isFxMul) {
					return 1
				} else if alTruthy(xavImmMovP(prevIns, s, d)) {
					return xavImulImmKind(nth(2, prevIns))
				} else if alTruthy(xavImmMovP(prevIns, d, s)) {
					return xavImulImmKind(nth(2, prevIns))
				} else if ((dk == 2) || (sk == 2) || alTruthy(xavNfxP(nfx, d)) || alTruthy(xavNfxP(nfx, s))) {
					return 2
				} else if ((dk == 1) && (sk == 1)) {
					return 1
				} else {
					return 3
				}
			}(),
		), rslots, xavNfxClr(nfx, d))
	case 57, 61:
		d := nth(1, ins)
		dk := xavVkGet(vk, d)
		k := func() any {
			if ((dk == 2) || alTruthy(xavNfxP(nfx, d))) {
				return 2
			} else if (dk == 1) {
				return 1
			} else {
				return 3
			}
		}()
		return alValues(xavVkSet(vk, d, k), rslots, xavNfxClr(nfx, d))
	case 62:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	case 44, 187:
		d := nth(1, ins)
		be := xavFpBaseEa(nth(2, ins), rsp, framed, fpm)
		return alValues(xavVkSet(vk, d, func() any { if (!(be == nil)) { return 2 }; return 3 }()), rslots, xavNfxClr(nfx, d))
	case 19:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, func() any { if ((d == 5) || (!alTruthy(framed))) { return 2 }; return 3 }()), rslots, xavNfxClr(nfx, d))
	case 70:
		dst := nth(1, ins)
		off := nth(2, ins)
		return alValues(xavVkSet(
			vk,
			dst,
			func() any {
				if (!alTruthy(xavTcValueOffP(off))) {
					return 2
				} else if ((off >= 232) && (off <= 256)) {
					return 1
				} else {
					return 3
				}
			}(),
		), rslots, xavNfxClr(nfx, dst))
	case 76:
		d := nth(2, ins)
		s := nth(3, ins)
		return alValues(xavVkSet(vk, d, xavVkJoin1(xavVkGet(vk, d), xavVkGet(vk, s))), rslots, xavNfxPut(nfx, d, alOr(xavNfxP(nfx, d), func() any { return xavNfxP(nfx, s) })))
	case 63, 64:
		r := nth(1, ins)
		k := func() any {
			if ((xavVkGet(vk, 0) == 2) ||
				(xavVkGet(vk, r) == 2) ||
				alTruthy(xavNfxP(nfx, 0)) ||
				alTruthy(xavNfxP(nfx, r))) {
				return 2
			} else {
				return 3
			}
		}()
		return alValues(xavVkSet(xavVkSet(vk, 0, k), 2, k), rslots, xavNfxClr(xavNfxClr(nfx, 0), 2))
	case 104:
		return alValues(xavVkSet(xavVkSet(vk, 0, 2), 2, 2), rslots, xavNfxClr(xavNfxClr(nfx, 0), 2))
	case 103:
		return alValues(xavVkSet(xavVkSet(xavVkSet(xavVkSet(vk, 0, 2), 1, 2), 2, 2), 3, 2), rslots, (nfx & 65520))
	default:
		return alValues(vk, rslots, nfx)
	}
}

// True when the previous instruction loaded the integer constant multiplier into register r (`mov r, imm`) and the
// other imul operand is a different register, so `imul` multiplies by a known immediate like imul-rri (77).
func xavImmMovP(prevIns any, r int64, other int64) bool {
	return ((!(prevIns == nil)) &&
		(alHead(prevIns) == 4) &&
		(nth(1, prevIns) == r) &&
		(!(r == other)) &&
		numberp(nth(2, prevIns)))
}

// Value kind of an integer-constant product (`mov r, imm; imul`): imm % 8 == 0 always produces low 3 bits == 0
// (valid tagged fixnum; `mod` handles 64-bit BigInts without crashing). An odd immediate can forge tags on any
// non-fixnum operand (including tagged heap pointers and 'any' values), so it stays raw (2) unless AIR MIR's
// `aux.fx` already proved the other operand is a fixnum.
func xavImulImmKind(imm any) int64 {
	if alEqual(alMod(imm, 8), 0) {
		return 1
	} else {
		return 2
	}
}

// Return a conservative 16-bit superset of all GPRs written by `ins`, failing closed (65535) on calls or unknown ops.
func xavGprWriteSuperset(ins []any) int64 {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 9, 59:
		return 65535
	case 18, 20:
		return 16
	case 19:
		return (xavBitm(xavI1(ins)) | 16)
	case 0, 3, 5, 6, 7, 8, 10, 13, 17, 21, 22, 28, 39, 41, 43, 45, 188, 190, 46, 47, 48, 49, 50, 51, 191, 60, 71, 75, 79, 81, 82, 83, 85, 86, 87, 88, 89, 90, 91, 92, 94, 95, 96, 97, 98, 99, 100, 101, 102, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 133, 134, 136, 142, 144, 150, 151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 178, 179, 180, 181, 184, 185, 186, 192, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 203, 204, 205, 206, 208, 209, 210, 211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226, 230, 231, 232, 234, 237, 239, 240, 241, 242:
		return 0
	default:
		_, wm, _, _ := xavAmirRwMasks(ins)
		if (wm == 0) {
			return 65535
		} else {
			return wm
		}
	}
}

// Assign fresh distinct value IDs to every GPR bit set in `wmask`, returning `(values new-vids new-nid)`.
func xavVidKillMask(vids XaiIntIntMap, wmask int64, r int64, nid int64) any {
	if ((wmask == 0) || (r >= 16)) {
		return alValues(vids, nid)
	} else if ((wmask & 1) == 0) {
		return xavVidKillMask(vids, alShr(wmask, 1), alWrap((r + 1)), nid)
	} else {
		return xavVidKillMask(alPut(vids, r, nid), alShr(wmask, 1), alWrap((r + 1)), alWrap((nid + 1)))
	}
}

// Forward-simulate intra-block register copy equivalence over `[idx, limit)` where equal IDs guarantee bit-identical 64-bit GPR contents.
func xavVidSimLoop(imap XaiInstVec, idx int64, limit int64, vids XaiIntIntMap, nid int64) XaiIntIntMap {
	if (idx >= limit) {
		return vids
	} else {
		ins := alAt(imap, idx)
		op := alHead(ins)
		if (op == 1) {
			d := xavI1(ins)
			s := xavI2(ins)
			return xavVidSimLoop(
				imap,
				alWrap((idx + 1)),
				limit,
				func() any { if (d == s) { return vids }; return alPut(vids, d, alMapGetOr(vids, s, s)) }(),
				nid,
			)
		} else if (alLen(vids) == 0) {
			return xavVidSimLoop(imap, alWrap((idx + 1)), limit, vids, nid)
		} else {
			wm := xavGprWriteSuperset(ins)
			if (wm == 0) {
				return xavVidSimLoop(imap, alWrap((idx + 1)), limit, vids, nid)
			} else if (wm == 65535) {
				return xavVidSimLoop(imap, alWrap((idx + 1)), limit, map[any]any{}, 16)
			} else {
				v2, nid2 := xavVidKillMask(vids, wm, 0, nid)
				return xavVidSimLoop(imap, alWrap((idx + 1)), limit, v2, nid2)
			}
		}
	}
}

// Collect the 16-bit mask of all GPRs whose simulated value ID equals `v1` or `v2`.
func xavVidMatchMaskLoop(vids XaiIntIntMap, v1 int64, v2 int64, r int64, acc int64) int64 {
	if (r >= 16) {
		return acc
	} else {
		vr := alMapGetOr(vids, r, r)
		return xavVidMatchMaskLoop(
			vids,
			v1,
			v2,
			alWrap((r + 1)),
			func() any { if ((vr == v1) || (vr == v2)) { return (acc | xavBit(r)) }; return acc }(),
		)
	}
}

// Copy-equivalence partitions: a list of 16 class representatives (the lowest-numbered GPR holding the same 64-bit
// value), so `(0 1 ... 15)` means no two registers are known equal.
func xavEqIdentity() []any {
	return []any{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15}
}

// Seed vid map for a partition (each register mapped to its representative, singletons left implicit); nil is identity.
func xavEqToVids(eq0 any, r int64, m XaiIntIntMap) XaiIntIntMap {
	if (!pairp(eq0)) {
		return m
	} else if (alHead(eq0) == r) {
		return xavEqToVids(alTail(eq0), alWrap((r + 1)), m)
	} else {
		return xavEqToVids(alTail(eq0), alWrap((r + 1)), alPut(m, r, alHead(eq0)))
	}
}

// Canonical partition of a simulated vid map: each register maps to the lowest register sharing its vid (`first`
// remembers the first register seen per vid), in one pass.
func xavEqCanon(vids XaiIntIntMap, r int64, first XaiIntIntMap, acc []any) []any {
	if (r >= 16) {
		return reverse(acc)
	} else {
		id := alMapGetOr(vids, r, r)
		f := alGet(first, id)
		if (f == nil) {
			return xavEqCanon(vids, alWrap((r + 1)), alPut(first, id, r), alCons(r, acc))
		} else {
			return xavEqCanon(vids, alWrap((r + 1)), first, alCons(f, acc))
		}
	}
}

// One-pass meet of two partitions keyed by the representative pair `16 * a + b`: registers stay equal only when equal
// in both.
func xavEqMeetLoop(a []any, b []any, r int64, first XaiIntIntMap, acc []any) []any {
	if ((a == nil) || (b == nil)) {
		return reverse(acc)
	} else {
		k := alWrap((alWrap((alHead(a) * 16)) + alHead(b)))
		f := alGet(first, k)
		if (f == nil) {
			return xavEqMeetLoop(alTail(a), alTail(b), alWrap((r + 1)), alPut(first, k, r), alCons(r, acc))
		} else {
			return xavEqMeetLoop(alTail(a), alTail(b), alWrap((r + 1)), first, alCons(f, acc))
		}
	}
}

// Meet (intersection) of two copy partitions at a CFG join.
func xavEqMeet(a []any, b []any) []any {
	if alEqual(a, b) {
		return a
	} else {
		return xavEqMeetLoop(a, b, 0, map[any]any{}, nil)
	}
}

// Fixnum-test implications: an alist of `(f . w)` sorted by `f`, each meaning register `f` nonzero proves register `w`
// a fixnum (the flag a `(1 t w) (31 t 7) (140 "e" f) (141 f)` test leaves for a later `test f, f` branch).
func xavImplKill(impl []any, wm int64, acc []any) []any {
	if (impl == nil) {
		return reverse(acc)
	} else if ((!((wm & xavBit(alHead(alHead(impl)))) == 0)) || (!((wm & xavBit(alTail(alHead(impl)))) == 0))) {
		return xavImplKill(alTail(impl), wm, acc)
	} else {
		return xavImplKill(alTail(impl), wm, alCons(alHead(impl), acc))
	}
}

// Insert implication `(f . w)` into a sorted alist that holds no entry for `f`.
func xavImplAdd(impl []any, f int64, w int64, acc []any) []any {
	if ((impl == nil) || (alHead(alHead(impl)) > f)) {
		return xavAppendFast(reverse(acc), alCons(alCons(f, w), impl))
	} else {
		return xavImplAdd(alTail(impl), f, w, alCons(alHead(impl), acc))
	}
}

// Witness register an implication alist records for flag `f`, or -1.
func xavImplGet(impl []any, f int64) int64 {
	if (impl == nil) {
		return -1
	} else if (alHead(alHead(impl)) == f) {
		return alTail(alHead(impl))
	} else {
		return xavImplGet(alTail(impl), f)
	}
}

// Meet of sorted implication alists at a CFG join: keep the entries both paths carry.
func xavImplMeet(a []any, b []any, acc []any) []any {
	if ((a == nil) || (b == nil)) {
		return reverse(acc)
	} else if (alHead(alHead(a)) < alHead(alHead(b))) {
		return xavImplMeet(alTail(a), b, acc)
	} else if (alHead(alHead(a)) > alHead(alHead(b))) {
		return xavImplMeet(a, alTail(b), acc)
	} else if (alTail(alHead(a)) == alTail(alHead(b))) {
		return xavImplMeet(alTail(a), alTail(b), alCons(alHead(a), acc))
	} else {
		return xavImplMeet(alTail(a), alTail(b), acc)
	}
}

// Witness `w` when the `(141 f)` at `idx` completes `(1 t w) (31 t 7) (140 "e" f) (141 f)` inside the block range that
// starts at `lo` (so f = 1 exactly when `w & 7 == 0`), else -1. `w` must survive the test (w != t, w != f).
func xavImplIdiomW(imap XaiInstVec, lo int64, idx int64, f int64) int64 {
	if (alWrap((idx - 3)) < lo) {
		return -1
	} else {
		i1 := alAt(imap, alWrap((idx - 1)))
		i2 := alAt(imap, alWrap((idx - 2)))
		i3 := alAt(imap, alWrap((idx - 3)))
		if ((alHead(i1) == 140) &&
			alEqual(nth(1, i1), "e") &&
			alEqual(nth(2, i1), f) &&
			(alHead(i2) == 31) &&
			alEqual(nth(2, i2), 7) &&
			(alHead(i3) == 1) &&
			alEqual(nth(1, i3), nth(1, i2)) &&
			numberp(nth(2, i3)) &&
			(!(alEqual(nth(2, i3), nth(1, i2)))) &&
			(!(alEqual(nth(2, i3), f)))) {
			return nth(2, i3)
		} else {
			return -1
		}
	}
}

// True when x86-64 MIR opcode `op` never writes to stack or heap memory (fail-closed allowlist for must frame-slot equality).
// local
func xavSlotEqPureOpP(op int64) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 1, 2, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 21, 22, 23, 24, 25, 26, 27, 28, 29, 31, 34, 35, 36, 38, 40, 42, 44, 52, 56, 60, 63, 69, 70, 75, 76, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 97, 99, 100, 101, 102, 114, 116, 117, 118, 119, 120, 135, 139, 140, 141, 143, 145, 148, 152, 153, 154, 155, 156, 157, 163, 168, 169, 170, 179, 180, 181, 184, 185, 187, 192, 193, 195, 199, 200, 201, 202, 203, 204, 205, 206:
		return true
	default:
		return nil
	}
}

// Clear GPR bitmask `wm` from every tracked rbp-slot equality in `slots`, resetting to empty if rbp (bit 5) is written.
// local
func xavSlotEqKillMask(slots XaiIntIntMap, wm int64) XaiIntIntMap {
	if (alLen(slots) == 0) {
		return slots
	} else if (!((wm & 32) == 0)) {
		return map[any]any{}
	} else {
		keep := ((wm ^ 65535) & 65535)
		return alMapFold(func(acc XaiIntIntMap, k int64, rm int64) XaiIntIntMap {
			nrm := (rm & keep)
			if (nrm == rm) {
				return acc
			} else if (nrm == 0) {
				return alNarrow[XaiIntIntMap](alDel(acc, k))
			} else {
				return alNarrow[XaiIntIntMap](alPut(acc, k, nrm))
			}
		}, slots, slots)
	}
}

// Update tracked rbp-slot equalities across `mov d, s` (resetting if `d` is rbp).
// local
func xavSlotEqCopy(slots XaiIntIntMap, d int64, s int64) XaiIntIntMap {
	if (d == 5) {
		return map[any]any{}
	} else if ((d == s) || (alLen(slots) == 0)) {
		return slots
	} else {
		db := xavBitm(d)
		sb := xavBitm(s)
		ndb := ((xavBitm(d) ^ 65535) & 65535)
		return alMapFold(func(acc XaiIntIntMap, k int64, rm int64) XaiIntIntMap {
			nrm := func() any { if (!((rm & sb) == 0)) { return (rm | db) }; return (rm & ndb) }()
			if (nrm == rm) {
				return acc
			} else if (nrm == 0) {
				return alNarrow[XaiIntIntMap](alDel(acc, k))
			} else {
				return alNarrow[XaiIntIntMap](alPut(acc, k, nrm))
			}
		}, slots, slots)
	}
}

// Advance tracked rbp-slot equalities across one instruction `ins` with pre-step copy `vids` (fail-closed on any store
// other than an exact aligned `[rbp+disp]` qword store or any non-pure opcode).
// local
func xavSlotEqStep(ins []any, vids XaiIntIntMap, slots XaiIntIntMap) XaiIntIntMap {
	op := alHead(ins)
	if (op == 1) {
		return xavSlotEqCopy(slots, xavI1(ins), xavI2(ins))
	} else if (op == 3) {
		b := xavI1(ins)
		disp := xavI2(ins)
		r := xavI3(ins)
		if (alEqual(b, 5) &&
			numberp(disp) &&
			(disp <= -16) &&
			((disp & 7) == 0) &&
			alTruthy(fixnump(r)) &&
			(r >= 0) &&
			(r < 16) &&
			(!(r == 4)) &&
			(!(r == 5))) {
			vr := alMapGetOr(vids, r, r)
			rm := (xavVidMatchMaskLoop(vids, vr, vr, 0, 0) & 65487)
			if (rm == 0) {
				return alNarrow[XaiIntIntMap](alDel(slots, disp))
			} else {
				return alNarrow[XaiIntIntMap](alPut(slots, disp, rm))
			}
		} else {
			return map[any]any{}
		}
	} else if (op == 2) {
		d := xavI1(ins)
		b := xavI2(ins)
		disp := xavI3(ins)
		if alEqual(d, 5) {
			return map[any]any{}
		} else {
			s1 := xavSlotEqKillMask(slots, xavBitm(d))
			if (alEqual(b, 5) &&
				numberp(disp) &&
				(disp <= -16) &&
				((disp & 7) == 0) &&
				alTruthy(fixnump(d)) &&
				(d >= 0) &&
				(d < 16) &&
				(!(d == 4))) {
				return alNarrow[XaiIntIntMap](alPut(s1, disp, (alMapGetOr(s1, disp, 0) | xavBitm(d))))
			} else {
				return s1
			}
		}
	} else if alTruthy(xavSlotEqPureOpP(op)) {
		wm := xavGprWriteSuperset(ins)
		if (wm == 0) {
			return slots
		} else if (wm == 65535) {
			return map[any]any{}
		} else {
			return xavSlotEqKillMask(slots, wm)
		}
	} else {
		return map[any]any{}
	}
}

// Meet (intersection) of two rbp-slot equality maps at a CFG join.
// local
func xavSlotEqMeet(a XaiIntIntMap, b XaiIntIntMap) XaiIntIntMap {
	if ((alLen(a) == 0) || (alLen(b) == 0)) {
		return map[any]any{}
	} else if alEq(a, b) {
		return a
	} else {
		return alMapFold(func(acc XaiIntIntMap, k int64, rm int64) XaiIntIntMap {
			nrm := (rm & alMapGetOr(b, k, 0))
			if (nrm == 0) {
				return acc
			} else {
				return alNarrow[XaiIntIntMap](alPut(acc, k, nrm))
			}
		}, map[any]any{}, a)
	}
}

// Collect rbp slot offsets in `slots` whose equal-GPR bitmask intersects `mask`.
func xavSlotEqMatchList(slots XaiIntIntMap, mask int64) XaiIntList {
	if ((mask == 0) || (alLen(slots) == 0)) {
		return nil
	} else {
		return alMapFold(func(acc XaiIntList, k int64, rm int64) XaiIntList {
			if ((rm & mask) == 0) {
				return acc
			} else {
				return alCons(k, acc)
			}
		}, nil, slots)
	}
}

// Forward-simulate copy vids, implications, and rbp-slot equalities together over `[idx, limit)` of the block range
// starting at `lo` (copies as in xav-vid-sim-loop; every write, by the fail-closed xav-gpr-write-superset, kills the
// implications it touches before a completed fixnum test adds one), returning `(values vids impl slots)`.
func xavEqiSimLoop(imap XaiInstVec, lo int64, idx int64, limit int64, vids XaiIntIntMap, nid int64, impl []any, slots XaiIntIntMap) (any, any, any) {
	if (idx >= limit) {
		return vids, impl, slots
	} else {
		ins := alAt(imap, idx)
		op := alHead(ins)
		slots2 := xavSlotEqStep(ins, vids, slots)
		if (op == 1) {
			d := xavI1(ins)
			s := xavI2(ins)
			return xavEqiSimLoop(
				imap,
				lo,
				alWrap((idx + 1)),
				limit,
				func() any { if (d == s) { return vids }; return alPut(vids, d, alMapGetOr(vids, s, s)) }(),
				nid,
				func() any { if (impl == nil) { return impl }; return xavImplKill(impl, xavBitm(d), nil) }(),
				slots2,
			)
		} else if ((alLen(vids) == 0) && (impl == nil) && (!(op == 141))) {
			return xavEqiSimLoop(imap, lo, alWrap((idx + 1)), limit, vids, nid, nil, slots2)
		} else {
			wm := xavGprWriteSuperset(ins)
			if (wm == 0) {
				return xavEqiSimLoop(imap, lo, alWrap((idx + 1)), limit, vids, nid, impl, slots2)
			} else if (wm == 65535) {
				return xavEqiSimLoop(imap, lo, alWrap((idx + 1)), limit, map[any]any{}, 16, nil, slots2)
			} else {
				v2, nid2 := func() any { if (alLen(vids) == 0) { return alValues(vids, nid) }; return xavVidKillMask(vids, wm, 0, nid) }()
				k := func() any { if (impl == nil) { return impl }; return xavImplKill(impl, wm, nil) }()
				w := func() any { if ((op == 141) && numberp(xavI1(ins))) { return xavImplIdiomW(imap, lo, idx, xavI1(ins)) }; return -1 }()
				return xavEqiSimLoop(
					imap,
					lo,
					alWrap((idx + 1)),
					limit,
					v2,
					nid2,
					func() any { if (w < 0) { return k }; return xavImplAdd(k, xavI1(ins), w, nil) }(),
					slots2,
				)
			}
		}
	}
}

// Forward-simulate `(vids, slots)` over `[s, limit)` from block-entry `(eq0, slots0)` for closure-guard matching.
func xavSlotEqSim(imap XaiInstVec, s int64, limit int64, eq0 any, slots0 XaiIntIntMap) (any, any) {
	vids, _, slots := xavEqiSimLoop(imap, s, s, limit, xavEqToVids(eq0, 0, map[any]any{}), 16, nil, slots0)
	return vids, slots
}

// Entry facts of the must pre-pass: the identity copy partition, no implications, and no rbp-slot equalities.
func xavEqiIdentity() []any {
	return []any{xavEqIdentity(), nil, map[any]any{}}
}

// Meet of pre-pass facts `(partition impl slots)` at a CFG join.
func xavEqiMeet(a []any, b []any) []any {
	if alEqual(a, b) {
		return a
	} else {
		return []any{
			xavEqMeet(nth(0, a), nth(0, b)),
			xavImplMeet(nth(1, a), nth(1, b), nil),
			xavSlotEqMeet(nth(2, a), nth(2, b)),
		}
	}
}

// Exit facts of block `[s, e)` entered with pre-pass facts `st`.
func xavEqiTransfer(imap XaiInstVec, s int64, e int64, st []any) []any {
	vids, impl, slots := xavEqiSimLoop(
	imap,
	s,
	s,
	e,
	xavEqToVids(nth(0, st), 0, map[any]any{}),
	16,
	nth(1, st),
	nth(2, st),
)
	return []any{
		func() any { if (alLen(vids) == 0) { return xavEqIdentity() }; return xavEqCanon(vids, 0, map[any]any{}, nil) }(),
		impl,
		slots,
	}
}

// Edge on which the flag tested by a block-ending `(28 f f) (5|6 cc tgt)` is nonzero ("e": the fall-through, "ne": a
// local target), as `(values blk mask)` with the bit of the witness that the implications reaching the test prove a
// fixnum there; `(values -1 0)` when the block has no such test or no implication covers `f`.
func xavImplGuardEdge(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64, impl0 any) (any, any) {
	i0 := alWrap((e - 1))
	if ((!pairp(impl0)) || (alWrap((i0 - 1)) < s)) {
		return -1, 0
	} else {
		ins0 := alAt(imap, i0)
		ins1 := alAt(imap, alWrap((i0 - 1)))
		if (!(((alHead(ins0) == 5) || (alHead(ins0) == 6)) &&
			(alHead(ins1) == 28) &&
			numberp(nth(1, ins1)) &&
			alEqual(nth(1, ins1), nth(2, ins1)))) {
			return -1, 0
		} else {
			f := nth(1, ins1)
			cc := nth(1, ins0)
			tgt := nth(2, ins0)
			tk := xavLblKey(tgt)
			blk := func() any {
				if alEqual(cc, "e") {
					if (alTruthy(xavTrapLabelP(tgt)) || (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk)))) {
						return fallBlk
					} else {
						return -1
					}
				} else if alEqual(cc, "ne") {
					if (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk))) {
						return alGet(l2b, tk)
					} else {
						return -1
					}
				} else {
					return -1
				}
			}()
			if (blk < 0) {
				return -1, 0
			} else {
				_, impl, _ := xavEqiSimLoop(imap, s, s, alWrap((i0 - 1)), map[any]any{}, 16, impl0, map[any]any{})
				w := xavImplGet(impl, f)
				if (w < 0) {
					return -1, 0
				} else {
					return blk, xavBit(w)
				}
			}
		}
	}
}

// Blocks entered through lea-rip-taken local labels (catch handlers and any other address-taken target): their
// entry facts stay identity because such edges carry no register copies or tests the pre-pass can see.
func xavEqAddrBlks(imap XaiInstVec, i int64, n int64, l2b XaiStrIntMap, acc XaiIntSet) XaiIntSet {
	if (i >= n) {
		return acc
	} else {
		ins := alAt(imap, i)
		return xavEqAddrBlks(
			imap,
			alWrap((i + 1)),
			n,
			l2b,
			func() any { if ((alHead(ins) == 15) && alHas(l2b, xavLblKey(nth(2, ins)))) { return alPut(acc, alGet(l2b, xavLblKey(nth(2, ins))), true) }; return acc }(),
		)
	}
}

// True when the function holds a fixnum tag test (`(13 r 7)` or `(31 r 7)`), the only shapes whose guard edges read
// the pre-pass facts; other functions skip the pre-pass.
func xavEqHasFxTestP(imap XaiInstVec, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else {
		ins := alAt(imap, i)
		if (((alHead(ins) == 13) || (alHead(ins) == 31)) && alEqual(nth(2, ins), 7)) {
			return true
		} else {
			return xavEqHasFxTestP(imap, alWrap((i + 1)), n)
		}
	}
}

// Propagate block exit facts `out` to successors, meeting at joins and pinning address-taken blocks to identity.
func xavEqProp(succs XaiIntList, out []any, addr XaiIntSet, inM map[any]any, wl XaiIntList) (any, any) {
	if (succs == nil) {
		return inM, wl
	} else {
		sb := alHead(succs)
		old := alGet(inM, sb)
		new_2 := func() any {
			if alHas(addr, sb) {
				return xavEqiIdentity()
			} else if (old == nil) {
				return out
			} else {
				return xavEqiMeet(old, out)
			}
		}()
		if alEqual(new_2, old) {
			return xavEqProp(alTail(succs), out, addr, inM, wl)
		} else {
			return xavEqProp(alTail(succs), out, addr, alPut(inM, sb, new_2), alCons(sb, wl))
		}
	}
}

// Worklist for the must pre-pass; on a step-budget overrun it returns an empty map (every block identity).
func xavEqWl(wl XaiIntList, nb int64, bmap XaiBlkVec, imap XaiInstVec, llist []any, l2b XaiStrIntMap, fnName string, hasJtblMeta bool, jtblMap XaiJtblMap, addr XaiIntSet, inM map[any]any, steps int64) any {
	if (wl == nil) {
		return inM
	} else if (steps <= 0) {
		return map[any]any{}
	} else {
		b := alHead(wl)
		br := alAt(bmap, b)
		out := xavEqiTransfer(imap, alHead(br), alTail(br), alGet(inM, b))
		succs, _, err, _ := xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap)
		if (!(err == nil)) {
			return xavEqWl(
				alTail(wl),
				nb,
				bmap,
				imap,
				llist,
				l2b,
				fnName,
				hasJtblMeta,
				jtblMap,
				addr,
				inM,
				alWrap((steps - 1)),
			)
		} else {
			in2, wl2 := xavEqProp(succs, out, addr, inM, alTail(wl))
			return xavEqWl(
				wl2,
				nb,
				bmap,
				imap,
				llist,
				l2b,
				fnName,
				hasJtblMeta,
				jtblMap,
				addr,
				in2,
				alWrap((steps - 1)),
			)
		}
	}
}

// Seed the pre-pass with identity facts at every block in `bs` (the address-taken roots).
func xavEqSeedRoots(bs XaiIntList, inM map[any]any) map[any]any {
	if (bs == nil) {
		return inM
	} else {
		return xavEqSeedRoots(alTail(bs), alPut(inM, alHead(bs), xavEqiIdentity()))
	}
}

// Must pre-pass for one MIR function: block -> `(partition . implications)`, the GPRs proven bit-identical and the
// fixnum-test flags valid on every path into the block (meet = intersection). The entry and every address-taken block
// (catch handlers, entered by unwinding rather than by a CFG edge) are roots with identity facts, so a handler's
// successors meet the handler path too. Only fixnum-guard edges consume the result.
func xavAmirCopyEq(n int64, nb int64, bmap XaiBlkVec, imap XaiInstVec, llist []any, l2b XaiStrIntMap, fnName string, hasJtblMeta bool, jtblMap XaiJtblMap) map[any]any {
	if (!(alTruthy(xavEqHasFxTestP(imap, 0, n)))) {
		return map[any]any{}
	} else {
		addr := xavEqAddrBlks(imap, 0, n, l2b, map[any]any{})
		roots := mapKeys(addr)
		return xavEqWl(
			alCons(0, roots),
			nb,
			bmap,
			imap,
			llist,
			l2b,
			fnName,
			hasJtblMeta,
			jtblMap,
			addr,
			xavEqSeedRoots(roots, alPut(map[any]any{}, 0, xavEqiIdentity())),
			alWrap((1000 + alWrap((64 * nb)))),
		)
	}
}

// rbp offset of the frame slot that a fixnum guard tests right after reloading or spilling it, `(2 tr 5 off) (13 tr 7)
// (5|6 ..)` or `(3 5 off tr) (13 tr 7) (5|6 ..)` ending block `[s, e)`: on the guard's ZF=1 edge that slot holds the
// same proven fixnum as `tr` (applied only to a slot holding a tagged value, so raw or uninitialized words stay raw).
// Nil otherwise.
func xavFxGuardSlot(imap XaiInstVec, s int64, e int64) any {
	i0 := alWrap((e - 1))
	if (alWrap((i0 - 2)) < s) {
		return nil
	} else {
		ins1 := alAt(imap, alWrap((i0 - 1)))
		ins2 := alAt(imap, alWrap((i0 - 2)))
		op2 := alHead(ins2)
		tr := func() any { if ((alHead(ins1) == 13) && (nth(2, ins1) == 7)) { return nth(1, ins1) }; return -1 }()
		off := func() any {
			if ((tr < 0) || (tr == 5)) {
				return nil
			} else if ((op2 == 2) && (nth(1, ins2) == tr) && (nth(2, ins2) == 5)) {
				return nth(3, ins2)
			} else if ((op2 == 3) && (nth(1, ins2) == 5) && (nth(3, ins2) == tr)) {
				return nth(2, ins2)
			} else {
				return nil
			}
		}()
		if (numberp(off) && ((off & 7) == 0) && (off <= -16)) {
			return off
		} else {
			return nil
		}
	}
}

// Identify a fixnum tag-guard exit on basic block `[s, e)` proving `(reg & 7) == 0` along a single outgoing edge.
// Handles `(5|6 "ne"|"e" tgt)` preceded by `[or tr r2] (13 tr 7)` or `[or tmp r2] (31 tmp 7) (28 tmp tmp | 10 tmp 0)`.
// Returns `(values fx-blk fx-mask)` where `fx-blk` is the ZF=1 successor block ID (`-1` if none); `eq0` seeds the copy
// simulation with the registers proven equal at block entry (xav-amir-copy-eq), so copies made in predecessors count.
func xavFxGuardEdge(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64, eq0 any) (any, any) {
	i0 := alWrap((e - 1))
	if (i0 < alWrap((s + 1))) {
		return -1, 0
	} else {
		ins0 := alAt(imap, i0)
		op0 := alHead(ins0)
		fxBlk := func() any {
			if (!((op0 == 5) || (op0 == 6))) {
				return -1
			} else {
				cc := nth(1, ins0)
				tgt := nth(2, ins0)
				if alEqual(cc, "ne") {
					if (alTruthy(xavTrapLabelP(tgt)) ||
						alTruthy(func() any {
							tk := xavLblKey(tgt)
							return (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk)))
						}())) {
						return fallBlk
					} else {
						return -1
					}
				} else if alEqual(cc, "e") {
					tk := xavLblKey(tgt)
					if (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk))) {
						return alGet(l2b, tk)
					} else {
						return -1
					}
				} else {
					return -1
				}
			}
		}()
		if (fxBlk < 0) {
			return -1, 0
		} else {
			ins1 := alAt(imap, alWrap((i0 - 1)))
			if ((alHead(ins1) == 13) && (nth(2, ins1) == 7)) {
				tr := nth(1, ins1)
				if ((alWrap((i0 - 2)) >= s) &&
					alTruthy(func() any {
						ins2 := alAt(imap, alWrap((i0 - 2)))
						return ((alHead(ins2) == 25) && (nth(1, ins2) == tr))
					}())) {
					ins2 := alAt(imap, alWrap((i0 - 2)))
					r2 := nth(2, ins2)
					vids := xavVidSimLoop(imap, s, alWrap((i0 - 2)), xavEqToVids(eq0, 0, map[any]any{}), 16)
					v1 := alMapGetOr(vids, tr, tr)
					v2 := alMapGetOr(vids, r2, r2)
					return fxBlk, xavVidMatchMaskLoop(vids, v1, v2, 0, 0)
				} else {
					vids := xavVidSimLoop(imap, s, alWrap((i0 - 1)), xavEqToVids(eq0, 0, map[any]any{}), 16)
					v1 := alMapGetOr(vids, tr, tr)
					return fxBlk, xavVidMatchMaskLoop(vids, v1, v1, 0, 0)
				}
			} else if ((i0 >= alWrap((s + 2))) &&
				(((alHead(ins1) == 28) && (nth(1, ins1) == nth(2, ins1))) ||
					((alHead(ins1) == 10) && (nth(2, ins1) == 0))) &&
				alTruthy(func() any {
					ins2 := alAt(imap, alWrap((i0 - 2)))
					return ((alHead(ins2) == 31) && (nth(1, ins2) == nth(1, ins1)) && (nth(2, ins2) == 7))
				}())) {
				tmp := nth(1, alAt(imap, alWrap((i0 - 2))))
				if ((alWrap((i0 - 3)) >= s) &&
					alTruthy(func() any {
						ins3 := alAt(imap, alWrap((i0 - 3)))
						return ((alHead(ins3) == 25) && (nth(1, ins3) == tmp))
					}())) {
					ins3 := alAt(imap, alWrap((i0 - 3)))
					r2 := nth(2, ins3)
					vids := xavVidSimLoop(imap, s, alWrap((i0 - 3)), xavEqToVids(eq0, 0, map[any]any{}), 16)
					v1 := alMapGetOr(vids, tmp, tmp)
					v2 := alMapGetOr(vids, r2, r2)
					return fxBlk, xavVidMatchMaskLoop(vids, v1, v2, 0, 0)
				} else {
					vids := xavVidSimLoop(imap, s, alWrap((i0 - 2)), xavEqToVids(eq0, 0, map[any]any{}), 16)
					v1 := alMapGetOr(vids, tmp, tmp)
					return fxBlk, xavVidMatchMaskLoop(vids, v1, v1, 0, 0)
				}
			} else {
				return -1, 0
			}
		}
	}
}

// Zero-equality guard shape ending at the jcc `i0` of a block starting at `s`: `(values r pol copies-p)` with the
// guarded register `r` (-1 for no shape), the jcc polarity `pol` of its ZF=1-like edge ("e": the jcc target, "ne": the
// fallthrough) and whether registers proven equal to `r` share the proof. `(28 r r)` and `(10 r imm)` prove r == 0 or
// r == imm on ZF=1; `(31 r imm)` (`and r, imm`, always REX.W) leaves the written r == 0 on ZF=1, but that says nothing
// about the value r held before, so its copies do not share the proof (`copies-p` nil); `(140 cc r) (141 r)` (setcc
// and its zero extension, no flag write between them and the jcc) leave r = 0 exactly where cc is false: the
// fallthrough of a jcc on cc itself, or the target of one on its e/ne negation.
// local
func xavZeroGuardShape(imap XaiInstVec, s int64, i0 int64) (int64, string, bool) {
	cc0 := nth(1, alAt(imap, i0))
	ins1 := alAt(imap, alWrap((i0 - 1)))
	op1 := alHead(ins1)
	if ((op1 == 28) && numberp(nth(1, ins1)) && alEqual(nth(1, ins1), nth(2, ins1))) {
		return nth(1, ins1), cc0, true
	} else if ((op1 == 10) &&
		numberp(nth(1, ins1)) &&
		numberp(nth(2, ins1)) &&
		(!(f64p(nth(2, ins1)))) &&
		alTruthy(xavI32OkP(nth(2, ins1))) &&
		((nth(2, ins1) & 7) == 0)) {
		return nth(1, ins1), cc0, true
	} else if ((op1 == 31) &&
		numberp(nth(1, ins1)) &&
		numberp(nth(2, ins1)) &&
		(!(f64p(nth(2, ins1)))) &&
		alTruthy(xavI32OkP(nth(2, ins1)))) {
		return nth(1, ins1), cc0, nil
	} else if ((op1 == 141) && numberp(nth(1, ins1)) && (alWrap((i0 - 2)) >= s)) {
		ins2 := alAt(imap, alWrap((i0 - 2)))
		r := nth(1, ins1)
		if (!((alHead(ins2) == 140) && stringp(nth(1, ins2)) && alEqual(nth(2, ins2), r))) {
			return -1, "", nil
		} else if alEqual(cc0, nth(1, ins2)) {
			return r, "ne", nil
		} else if ((alEqual(cc0, "e") && alEqual(nth(1, ins2), "ne")) ||
			(alEqual(cc0, "ne") && alEqual(nth(1, ins2), "e"))) {
			return r, "e", nil
		} else {
			return -1, "", nil
		}
	} else {
		return -1, "", nil
	}
}

// Identify a 64-bit fixnum-constant equality branch ending block `[s, e)` (xav-zero-guard-shape: `(28 r r)` proving
// `r == 0`, `(10 r imm)` with `(imm & 7) == 0` proving `r == sign_ext(imm32)`, `(31 r imm)` leaving the written
// `r == 0`, or a zero-extended setcc proving `r == 0`), followed by `(5|6 "e"|"ne" tgt)`. On that successor edge
// (`z-blk`), `r` (and, for the `test` / `cmp` shapes only, every register proven equal to `r` via `eq0` and intra-block
// copies; an `and` rewrites `r`, so a copy of its old value proves nothing) holds a valid tagged fixnum, returning
// `(values z-blk mask)` (still subject to `xav-fx-vk-mask` R2-03 filtering).
func xavZeroGuardEdge(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64, eq0 any) (any, any) {
	i0 := alWrap((e - 1))
	if ((i0 < alWrap((s + 1))) || (!((alHead(alAt(imap, i0)) == 5) || (alHead(alAt(imap, i0)) == 6)))) {
		return -1, 0
	} else {
		r, cc, copiesP := xavZeroGuardShape(imap, s, i0)
		if ((r < 0) || (r >= 16)) {
			return -1, 0
		} else {
			tgt := nth(2, alAt(imap, i0))
			tk := xavLblKey(tgt)
			zBlk := func() any {
				if alEqual(cc, "ne") {
					if (alTruthy(xavTrapLabelP(tgt)) || (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk)))) {
						return fallBlk
					} else {
						return -1
					}
				} else if alEqual(cc, "e") {
					if (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk))) {
						return alGet(l2b, tk)
					} else {
						return -1
					}
				} else {
					return -1
				}
			}()
			if (zBlk < 0) {
				return -1, 0
			} else if (!alTruthy(copiesP)) {
				return zBlk, xavBitm(r)
			} else {
				vids := xavVidSimLoop(imap, s, alWrap((i0 - 1)), xavEqToVids(eq0, 0, map[any]any{}), 16)
				v1 := alMapGetOr(vids, r, r)
				return zBlk, xavVidMatchMaskLoop(vids, v1, v1, 0, 0)
			}
		}
	}
}

// Identify a 64-bit signed immediate comparison `(10 r imm) (5|6 cc tgt)` ending block `[s, e)` whose proven
// comparison strictly excludes `nil` (7) on one outgoing edge, returning `(values nn-blk r)` (`-1 -1` if none).
func xavNonnilGuardEdge(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64) (int64, int64) {
	i0 := alWrap((e - 1))
	if ((i0 < alWrap((s + 1))) || (!((alHead(alAt(imap, i0)) == 5) || (alHead(alAt(imap, i0)) == 6)))) {
		return -1, -1
	} else {
		ins0 := alAt(imap, i0)
		ins1 := alAt(imap, alWrap((i0 - 1)))
		cc := nth(1, ins0)
		tgt := nth(2, ins0)
		r := func() any {
			if ((alHead(ins1) == 10) &&
				numberp(nth(1, ins1)) &&
				numberp(nth(2, ins1)) &&
				(!(f64p(nth(2, ins1)))) &&
				alTruthy(xavI32OkP(nth(2, ins1)))) {
				return nth(1, ins1)
			} else {
				return -1
			}
		}()
		if ((r < 0) || (r >= 16)) {
			return -1, -1
		} else {
			imm := nth(2, ins1)
			tk := xavLblKey(tgt)
			tBlk := func() any { if (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk))) { return alGet(l2b, tk) }; return -1 }()
			fBlk := func() any { if (alTruthy(xavTrapLabelP(tgt)) || (tBlk >= 0)) { return fallBlk }; return -1 }()
			nnBlk := func() any {
				if alEqual(cc, "e") {
					if (imm == 7) {
						return fBlk
					} else {
						return tBlk
					}
				} else if alEqual(cc, "ne") {
					if (imm == 7) {
						return tBlk
					} else {
						return fBlk
					}
				} else if alEqual(cc, "l") {
					if (imm > 7) {
						return fBlk
					} else {
						return tBlk
					}
				} else if alEqual(cc, "le") {
					if (imm >= 7) {
						return fBlk
					} else {
						return tBlk
					}
				} else if alEqual(cc, "g") {
					if (imm >= 7) {
						return tBlk
					} else {
						return fBlk
					}
				} else if alEqual(cc, "ge") {
					if (imm > 7) {
						return tBlk
					} else {
						return fBlk
					}
				} else {
					return -1
				}
			}()
			if (nnBlk < 0) {
				return -1, -1
			} else {
				return nnBlk, r
			}
		}
	}
}

