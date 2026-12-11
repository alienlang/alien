// [Alien pure view (go) | 48 fns, 0 structs | 2 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Return byte length of a raw section payload (list of byte ints or binary string).
func xaObjCoffPayloadLen(payload any) any {
	if stringp(payload) {
		return alLen(payload)
	} else {
		return xaListLen(payload)
	}
}

// Record a little-endian 32-bit inline relocation patch into byte patch-map m at offset off.
func xaObjCoffPatchU32(m any, off any, val any) any {
	u := func() any { if (val < 0) { return (val + 4294967296) }; return val }()
	m0 := alPut(m, off, (u & 255))
	m1 := alPut(m0, alWrap((off + 1)), (alShr(u, 8) & 255))
	m2 := alPut(m1, alWrap((off + 2)), (alShr(u, 16) & 255))
	return alPut(m2, alWrap((off + 3)), (alShr(u, 24) & 255))
}

// Record a little-endian 64-bit inline relocation patch into byte patch-map m at offset off.
func xaObjCoffPatchU64(m any, off any, val any) any {
	u := func() any { if (val < 0) { return (val + alBigInt("18446744073709551616")) }; return val }()
	lo := alMod(u, 4294967296)
	hi := alMod(alDiv((u - lo), 4294967296), 4294967296)
	m1 := xaObjCoffPatchU32(m, off, lo)
	return xaObjCoffPatchU32(m1, alWrap((off + 4)), hi)
}

// Stream list-of-ints payload onto reversed byte accumulator, applying inline patches from patch-m.
func xaObjCoffPushListPatched(xs any, i any, patchM any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		b := func() any { if alHas(patchM, i) { return alGet(patchM, i) }; return (alHead(xs) & 255) }()
		return xaObjCoffPushListPatched(alTail(xs), alWrap((i + 1)), patchM, alCons(b, acc))
	}
}

// Stream binary string payload onto reversed byte accumulator, applying inline patches from patch-m.
func xaObjCoffPushStrPatched(s any, i any, n any, patchM any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		b := func() any { if alHas(patchM, i) { return alGet(patchM, i) }; return alAt(s, i) }()
		return xaObjCoffPushStrPatched(s, alWrap((i + 1)), n, patchM, alCons(b, acc))
	}
}

// Stream section payload (list or string) onto reversed byte accumulator with inline reloc patches applied.
func xaObjCoffPushPayloadPatched(payload any, patchM any, acc any) any {
	if stringp(payload) {
		return xaObjCoffPushStrPatched(payload, 0, alLen(payload), patchM, acc)
	} else {
		return xaObjCoffPushListPatched(payload, 0, patchM, acc)
	}
}

// Push an 8-byte NUL-padded ASCII section or short symbol name onto reversed byte accumulator.
func xaObjCoffPushName8(s any, acc any) any {
	n := alLen(s)
	k := func() any { if (n > 8) { return 8 }; return n }()
	a1 := xaObjElfPushStrLoop(s, 0, k, acc)
	return xaObjElfPushZeros(alWrap((8 - k)), a1)
}

// Intern symbol name into COFF string table if len > 8, returning (inline-p off str-rev str-off).
func xaObjCoffInternStr(name any, strRev any, strOff any) any {
	if (alLen(name) <= 8) {
		return []any{true, 0, strRev, strOff}
	} else {
		n := alLen(name)
		s1 := alCons(0, xaObjElfPushStrLoop(name, 0, n, strRev))
		return []any{nil, strOff, s1, alWrap((strOff + alWrap((n + 1))))}
	}
}

// Push one 18-byte COFF symbol table entry onto reversed byte accumulator.
func xaObjCoffPushSym(name any, val any, secNum any, symType any, sclass any, naux any, strRev any, strOff any, acc any) any {
	ir := xaObjCoffInternStr(name, strRev, strOff)
	inlineP := nth(0, ir)
	soff := nth(1, ir)
	nstrRev := nth(2, ir)
	nstrOff := nth(3, ir)
	a1 := func() any { if alTruthy(inlineP) { return xaObjCoffPushName8(name, acc) }; return xaObjElfPushU32(soff, xaObjElfPushU32(0, acc)) }()
	a2 := xaObjElfPushU32(val, a1)
	a3 := xaObjElfPushU16((secNum & 65535), a2)
	a4 := xaObjElfPushU16(symType, a3)
	a5 := alCons((naux & 255), alCons((sclass & 255), a4))
	return []any{a5, nstrRev, nstrOff}
}

// Push one 18-byte COFF Auxiliary Section Definition record (IMAGE_AUX_SYMBOL_SECTION).
func xaObjCoffPushAuxSec(secLen any, nrelocs any, secNum any, acc any) any {
	nr16 := func() any { if (nrelocs >= 65535) { return 65535 }; return nrelocs }()
	__th_1 := acc
	__th_2 := xaObjElfPushU32(secLen, __th_1)
	__th_3 := xaObjElfPushU16(nr16, __th_2)
	__th_4 := xaObjElfPushU16(0, __th_3)
	__th_5 := xaObjElfPushU32(0, __th_4)
	__th_6 := xaObjElfPushU16(secNum, __th_5)
	return xaObjElfPushZeros(4, __th_6)
}

// Push one 10-byte COFF relocation entry (VirtualAddress:u32, SymbolTableIndex:u32, Type:u16).
func xaObjCoffPushReloc(vaddr any, symIdx any, rtype any, acc any) any {
	return xaObjElfPushU16(rtype, xaObjElfPushU32(symIdx, xaObjElfPushU32(vaddr, acc)))
}

// Push a 20-byte COFF File Header (IMAGE_FILE_MACHINE_AMD64 = 0x8664, TimeDateStamp = 0).
func xaObjCoffPushFhdr(nsec any, symOff any, nsyms any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjElfPushU16(34404, __th_1)
	__th_3 := xaObjElfPushU16(nsec, __th_2)
	__th_4 := xaObjElfPushU32(0, __th_3)
	__th_5 := xaObjElfPushU32(symOff, __th_4)
	__th_6 := xaObjElfPushU32(nsyms, __th_5)
	__th_7 := xaObjElfPushU16(0, __th_6)
	return xaObjElfPushU16(0, __th_7)
}

// Push a 40-byte COFF Section Header, setting IMAGE_SCN_LNK_NRELOC_OVFL when nrelocs >= 65535.
func xaObjCoffPushShdr(name any, rawSz any, rawPtr any, relPtr any, nrelocs any, chars any, acc any) any {
	ovflP := (nrelocs >= 65535)
	nr16 := func() any { if alTruthy(ovflP) { return 65535 }; return nrelocs }()
	ch := func() any { if alTruthy(ovflP) { return (chars + 16777216) }; return chars }()
	__th_1 := acc
	__th_2 := xaObjCoffPushName8(name, __th_1)
	__th_3 := xaObjElfPushU32(0, __th_2)
	__th_4 := xaObjElfPushU32(0, __th_3)
	__th_5 := xaObjElfPushU32(rawSz, __th_4)
	__th_6 := xaObjElfPushU32(rawPtr, __th_5)
	__th_7 := xaObjElfPushU32(relPtr, __th_6)
	__th_8 := xaObjElfPushU32(0, __th_7)
	__th_9 := xaObjElfPushU16(nr16, __th_8)
	__th_10 := xaObjElfPushU16(0, __th_9)
	return xaObjElfPushU32(ch, __th_10)
}

// Return true if ops-asc has any push-nonvol or alloc after a set-fpreg (making FrameRegister unsafe).
func xaObjCoffHasPostFpRspP(ops any, seenFp any) any {
	if (ops == nil) {
		return nil
	} else {
		kind := nth(0, alHead(ops))
		if alEq(kind, alSym("set-fpreg")) {
			return xaObjCoffHasPostFpRspP(alTail(ops), true)
		} else if (alTruthy(seenFp) && (alEq(kind, alSym("push-nonvol")) || alEq(kind, alSym("alloc")))) {
			return true
		} else {
			return xaObjCoffHasPostFpRspP(alTail(ops), seenFp)
		}
	}
}

// Extract (frame-reg . frame-off) from ops-asc if set-fpreg is unambiguous, else (0 . 0).
func xaObjCoffPickFpregLoop(ops any) any {
	if (ops == nil) {
		return alCons(0, 0)
	} else {
		op := alHead(ops)
		if alEq(nth(0, op), alSym("set-fpreg")) {
			return alCons(nth(2, op), nth(3, op))
		} else {
			return xaObjCoffPickFpregLoop(alTail(ops))
		}
	}
}

// Determine (frame-reg . frame-off) for a function's UNWIND_INFO header.
func xaObjCoffPickFpreg(opsAsc any) any {
	if alTruthy(xaObjCoffHasPostFpRspP(opsAsc, nil)) {
		return alCons(0, 0)
	} else {
		return xaObjCoffPickFpregLoop(opsAsc)
	}
}

// Encode one prologue op into reversed 16-bit UNWIND_CODE slot list (in execution-order slots, to be reversed).
func xaObjCoffEncodeUop(op any, useFpP any, slotsRev any) any {
	kind := nth(0, op)
	off := (nth(1, op) & 255)
	if alEq(kind, alSym("push-nonvol")) {
		reg := (nth(2, op) & 15)
		return alCons((off | alWrap(alShl((0 | alWrap(alShl(reg, 4))), 8))), slotsRev)
	} else if alEq(kind, alSym("set-fpreg")) {
		if alTruthy(useFpP) {
			return alCons((off | alWrap(alShl(3, 8))), slotsRev)
		} else {
			return slotsRev
		}
	} else if alEq(kind, alSym("alloc")) {
		sz := nth(2, op)
		if ((sz >= 8) && (sz <= 128) && ((sz & 7) == 0)) {
			info := alWrap((alShr(sz, 3) - 1))
			return alCons((off | alWrap(alShl((2 | alWrap(alShl(info, 4))), 8))), slotsRev)
		} else if ((sz > 128) && (sz <= 524280) && ((sz & 7) == 0)) {
			s0 := (off | alWrap(alShl(1, 8)))
			s1 := alShr(sz, 3)
			return alCons(s1, alCons(s0, slotsRev))
		} else {
			s0 := (off | alWrap(alShl((1 | alWrap(alShl(1, 4))), 8)))
			s1 := (sz & 65535)
			s2 := (alShr(sz, 16) & 65535)
			return alCons(s2, alCons(s1, alCons(s0, slotsRev)))
		}
	} else if alEq(kind, alSym("save-xmm128")) {
		xmm := (nth(2, op) & 15)
		disp := nth(3, op)
		scaled := alShr(disp, 4)
		if (scaled <= 65535) {
			s0 := (off | alWrap(alShl((8 | alWrap(alShl(xmm, 4))), 8)))
			return alCons(scaled, alCons(s0, slotsRev))
		} else {
			s0 := (off | alWrap(alShl((9 | alWrap(alShl(xmm, 4))), 8)))
			s1 := (disp & 65535)
			s2 := (alShr(disp, 16) & 65535)
			return alCons(s2, alCons(s1, alCons(s0, slotsRev)))
		}
	} else {
		return slotsRev
	}
}

// Encode descending-offset prologue ops into forward list of 16-bit UNWIND_CODE slots.
func xaObjCoffEncodeUopsLoop(opsDesc any, useFpP any, slotsRev any) any {
	if (opsDesc == nil) {
		return reverse(slotsRev)
	} else {
		return xaObjCoffEncodeUopsLoop(
			alTail(opsDesc),
			useFpP,
			xaObjCoffEncodeUop(alHead(opsDesc), useFpP, slotsRev),
		)
	}
}

// Push a list of 16-bit UNWIND_CODE slots onto reversed byte accumulator.
func xaObjCoffPushU16List(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaObjCoffPushU16List(alTail(xs), xaObjElfPushU16(alHead(xs), acc))
	}
}

// True when every prologue op of `ops` sits at an offset inside the prolog `[0, pro-sz]` (an UNWIND_CODE offset byte).
func xaObjCoffUopOffsOkP(ops any, proSz any) any {
	if (ops == nil) {
		return true
	} else if alTruthy(func() any {
		o := nth(1, alHead(ops))
		return (numberp(o) && (o >= 0) && (o <= proSz))
	}()) {
		return xaObjCoffUopOffsOkP(alTail(ops), proSz)
	} else {
		return nil
	}
}

// Fail closed unless the Win64 unwind entries describe ascending, disjoint, non-empty `.text` ranges whose prolog
// (size, op offsets and UNWIND_CODE count) fits the one-byte UNWIND_INFO fields; returns t. A corrupt entry would
// otherwise make the OS unwinder misread every frame of that function.
func xaObjCoffCheckUnwind(entries any, prevEnd any, textSz any) any {
	if (entries == nil) {
		return true
	} else {
		e := alHead(entries)
		st := nth(1, e)
		en := nth(2, e)
		pro := nth(3, e)
		ops := nth(4, e)
		nm := alStr(nth(0, e))
		if (!(numberp(st) && numberp(en) && (st >= prevEnd) && (st < en) && (en <= textSz))) {
			panic(alCat("xa-obj-coff-emit: Win64 unwind range out of order or out of .text bounds: ", nm))
		} else if (!(numberp(pro) &&
			(pro >= 0) &&
			(pro <= 255) &&
			(pro <= alWrap((en - st))) &&
			alTruthy(xaObjCoffUopOffsOkP(ops, pro)))) {
			panic(alCat("xa-obj-coff-emit: Win64 unwind prolog exceeds UNWIND_INFO limits: ", nm))
		} else if (xaListLen(xaObjCoffEncodeUopsLoop(reverse(ops), true, nil)) > 255) {
			panic(alCat("xa-obj-coff-emit: Win64 unwind code count exceeds 255: ", nm))
		} else {
			return xaObjCoffCheckUnwind(alTail(entries), en, textSz)
		}
	}
}

// Build .xdata bytes, .pdata bytes, and .pdata relocations from Win64 unwind entries.
// Section symbol indices: .text = 0, .xdata = 8.
func xaObjCoffBuildUnwindLoop(entries any, xrev any, xoff any, prev any, poff any, prelRev any) any {
	if (entries == nil) {
		return []any{reverse(xrev), xoff, reverse(prev), poff, reverse(prelRev)}
	} else {
		ent := alHead(entries)
		fnStart := nth(1, ent)
		fnEnd := nth(2, ent)
		proSz := nth(3, ent)
		opsAsc := nth(4, ent)
		fpPr := xaObjCoffPickFpreg(opsAsc)
		freg := alHead(fpPr)
		foff := alTail(fpPr)
		useFpP := (!(freg == 0))
		slots := xaObjCoffEncodeUopsLoop(reverse(opsAsc), useFpP, nil)
		ncodes := xaListLen(slots)
		oddP := ((ncodes & 1) == 1)
		uinfoSz := alWrap((4 + alWrap((func() any { if alTruthy(oddP) { return alWrap((ncodes + 1)) }; return ncodes }() * 2))))
		x1 := func() any {
			__th_1 := xrev
			__th_2 := alCons(1, __th_1)
			__th_3 := alCons((proSz & 255), __th_2)
			__th_4 := alCons((ncodes & 255), __th_3)
			__th_5 := alCons(((freg & 15) | alWrap(alShl((foff & 15), 4))), __th_4)
			return xaObjCoffPushU16List(slots, __th_5)
		}()
		x2 := func() any { if alTruthy(oddP) { return xaObjElfPushU16(0, x1) }; return x1 }()
		p1 := func() any {
			__th_1 := prev
			__th_2 := xaObjElfPushU32(fnStart, __th_1)
			__th_3 := xaObjElfPushU32(fnEnd, __th_2)
			return xaObjElfPushU32(xoff, __th_3)
		}()
		__th_1 := prelRev
		__th_2 := alCons([]any{poff, 0, 3}, __th_1)
		__th_3 := alCons([]any{alWrap((poff + 4)), 0, 3}, __th_2)
		__th_4 := alCons([]any{alWrap((poff + 8)), 8, 3}, __th_3)
		return xaObjCoffBuildUnwindLoop(
			alTail(entries),
			x2,
			alWrap((xoff + uinfoSz)),
			p1,
			alWrap((poff + 12)),
			__th_4,
		)
	}
}

// Map logical section symbol (text/data/bss) to COFF section number (1=.text, 3=.data, 4=.bss).
func xaObjCoffSecNum(sec any) any {
	if (alEq(sec, alSym("text")) || alEqual(sec, "text")) {
		return 1
	} else if (alEq(sec, alSym("data")) || alEqual(sec, "data")) {
		return 3
	} else if (alEq(sec, alSym("bss")) || alEqual(sec, "bss")) {
		return 4
	} else {
		return 1
	}
}

// Map logical section symbol (text/data/bss) to its COFF section symbol table index (0, 4, 6).
func xaObjCoffSecSymIdx(sec any) any {
	if (alEq(sec, alSym("text")) || alEqual(sec, "text")) {
		return 0
	} else if (alEq(sec, alSym("data")) || alEqual(sec, "data")) {
		return 4
	} else if (alEq(sec, alSym("bss")) || alEqual(sec, "bss")) {
		return 6
	} else {
		panic(alCat("xa-obj-coff-emit: unknown section kind: ", alStr(sec)))
	}
}

// Build a map of symbol-name -> t from global symbol definition records.
func xaObjCoffGlobalSet(gdefs any, m any) any {
	if (gdefs == nil) {
		return m
	} else {
		return xaObjCoffGlobalSet(alTail(gdefs), alPut(m, xaObjSymName(alHead(gdefs)), true))
	}
}

// Index local symbol definitions (name -> (sec-sym-idx . offset)) for resolving internal relocations.
func xaObjCoffIndexLocals(locals any, m any) any {
	if (locals == nil) {
		return m
	} else {
		s := alHead(locals)
		nm := xaObjSymName(s)
		sidx := xaObjCoffSecSymIdx(xaObjSymSec(s))
		off := xaObjSymOff(s)
		return xaObjCoffIndexLocals(alTail(locals), alPut(m, nm, alCons(sidx, off)))
	}
}

// Filter local non-dot symbols that are not already in gset.
func xaObjCoffFilterLocals(locals any, gset any, acc any) any {
	if (locals == nil) {
		return reverse(acc)
	} else {
		s := alHead(locals)
		nm := xaObjSymName(s)
		if (alTruthy(xaObjDotLblP(nm)) || alHas(gset, nm)) {
			return xaObjCoffFilterLocals(alTail(locals), gset, acc)
		} else {
			return xaObjCoffFilterLocals(alTail(locals), gset, alCons(s, acc))
		}
	}
}

// Emit symbol table entries for a list of defined symbols (locals or globals).
func xaObjCoffEmitDefSyms(syms any, sclass any, idx any, strRev any, strOff any, acc any) any {
	if (syms == nil) {
		return []any{idx, strRev, strOff, acc}
	} else {
		s := alHead(syms)
		nm := xaObjSymName(s)
		secn := xaObjCoffSecNum(xaObjSymSec(s))
		off := xaObjSymOff(s)
		kind := xaObjSymKind(s)
		sty := func() any { if (alEq(kind, alSym("func")) || alEqual(kind, "func")) { return 32 }; return 0 }()
		r := xaObjCoffPushSym(nm, off, secn, sty, sclass, 0, strRev, strOff, acc)
		return xaObjCoffEmitDefSyms(alTail(syms), sclass, alWrap((idx + 1)), nth(1, r), nth(2, r), nth(0, r))
	}
}

// Emit symbol table entries for external undefined symbols and populate ext-idx-m (name -> sym-idx).
func xaObjCoffEmitExtSyms(exts any, idx any, extM any, strRev any, strOff any, acc any) any {
	if (exts == nil) {
		return []any{idx, extM, strRev, strOff, acc}
	} else {
		nm := alHead(exts)
		if alHas(extM, nm) {
			return xaObjCoffEmitExtSyms(alTail(exts), idx, extM, strRev, strOff, acc)
		} else {
			r := xaObjCoffPushSym(nm, 0, 0, 0, 2, 0, strRev, strOff, acc)
			return xaObjCoffEmitExtSyms(
				alTail(exts),
				alWrap((idx + 1)),
				alPut(extM, nm, idx),
				nth(1, r),
				nth(2, r),
				nth(0, r),
			)
		}
	}
}

// Resolve .text relocations into (relocs . patch-map) for inline COFF REL32* patching.
func xaObjCoffProcTrelocs(trelocs any, textSz any, localM any, extM any, patchM any, acc any) any {
	if (trelocs == nil) {
		return alCons(reverse(acc), patchM)
	} else {
		r := alHead(trelocs)
		off := xaObjTrOff(r)
		skind := xaObjTrSkind(r)
		sname := xaObjTrSname(r)
		addend := xaObjTrAddend(r)
		nextoff := xaObjTrNextoff(r)
		delta := func() any { if (nextoff > off) { return alWrap((nextoff - off)) }; return 4 }()
		trailing := alWrap((delta - 4))
		if ((off < 0) || ((off + 4) > textSz)) {
			panic(alCat("xa-obj-coff-emit: .text reloc offset out of bounds: ", alStr(off)))
		} else if ((trailing < 0) || (trailing > 5)) {
			panic(alCat("xa-obj-coff-emit: unsupported COFF REL32 trailing byte count: ", alStr(trailing)))
		} else {
			rtype := alWrap((4 + trailing))
			if (alEq(skind, alSym("ext")) || alEqual(skind, "ext")) {
				sidx := alGet(extM, sname)
				if (sidx == nil) {
					panic(alCat("xa-obj-coff-emit: undefined external symbol: ", sname))
				} else {
					pm1 := func() any { if (!(addend == 0)) { return xaObjCoffPatchU32(patchM, off, addend) }; return patchM }()
					return xaObjCoffProcTrelocs(
						alTail(trelocs),
						textSz,
						localM,
						extM,
						pm1,
						alCons([]any{off, sidx, rtype}, acc),
					)
				}
			} else {
				hit := alGet(localM, sname)
				if (hit == nil) {
					panic(alCat("xa-obj-coff-emit: undefined local symbol: ", sname))
				} else {
					sidx := alHead(hit)
					inl := (alTail(hit) + addend)
					pm1 := xaObjCoffPatchU32(patchM, off, inl)
					return xaObjCoffProcTrelocs(
						alTail(trelocs),
						textSz,
						localM,
						extM,
						pm1,
						alCons([]any{off, sidx, rtype}, acc),
					)
				}
			}
		}
	}
}

// Resolve .data 64-bit relocations into (relocs . patch-map) for inline COFF ADDR64 patching.
func xaObjCoffProcDrelocs(drelocs any, dataSz any, localM any, extM any, patchM any, acc any) any {
	if (drelocs == nil) {
		return alCons(reverse(acc), patchM)
	} else {
		r := alHead(drelocs)
		off := xaObjDrOff(r)
		skind := xaObjDrSkind(r)
		sname := xaObjDrSname(r)
		addend := xaObjDrAddend(r)
		if ((off < 0) || ((off + 8) > dataSz)) {
			panic(alCat("xa-obj-coff-emit: .data reloc offset out of bounds: ", alStr(off)))
		} else if (alEq(skind, alSym("ext")) || alEqual(skind, "ext")) {
			sidx := alGet(extM, sname)
			if (sidx == nil) {
				panic(alCat("xa-obj-coff-emit: undefined external .data symbol: ", sname))
			} else {
				pm1 := xaObjCoffPatchU64(patchM, off, addend)
				return xaObjCoffProcDrelocs(
					alTail(drelocs),
					dataSz,
					localM,
					extM,
					pm1,
					alCons([]any{off, sidx, 1}, acc),
				)
			}
		} else {
			hit := alGet(localM, sname)
			if (hit == nil) {
				panic(alCat("xa-obj-coff-emit: undefined local .data symbol: ", sname))
			} else {
				sidx := alHead(hit)
				inl := (alTail(hit) + addend)
				pm1 := xaObjCoffPatchU64(patchM, off, inl)
				return xaObjCoffProcDrelocs(
					alTail(drelocs),
					dataSz,
					localM,
					extM,
					pm1,
					alCons([]any{off, sidx, 1}, acc),
				)
			}
		}
	}
}

// Emit a COFF relocation table (prepending NRELOC_OVFL sentinel when count >= 65535).
func xaObjCoffPushRelocsLoop(rels any, acc any) any {
	if (rels == nil) {
		return acc
	} else {
		r := alHead(rels)
		return xaObjCoffPushRelocsLoop(alTail(rels), xaObjCoffPushReloc(nth(0, r), nth(1, r), nth(2, r), acc))
	}
}

// Emit a full COFF section relocation table with NRELOC_OVFL support.
func xaObjCoffPushRelocTbl(rels any, nrels any, acc any) any {
	a1 := func() any { if (nrels >= 65535) { return xaObjCoffPushReloc(alWrap((nrels + 1)), 0, 0, acc) }; return acc }()
	return xaObjCoffPushRelocsLoop(rels, a1)
}

// Return total byte size of a COFF relocation table (including optional NRELOC_OVFL sentinel).
func xaObjCoffRelocTblSz(nrels any) any {
	if (nrels == 0) {
		return 0
	} else {
		return alWrap((func() any { if (nrels >= 65535) { return alWrap((nrels + 1)) }; return nrels }() * 10))
	}
}

// Emit a complete PE/COFF AMD64 .obj byte list from an already-pruned x86-64 ObjBundle and optional DWARF 4 section
// list `dsecs`. Keeps `.text`, `.rdata`, `.data`, `.bss`, `.xdata`, and `.pdata` section bytes identical whether
// `dsecs` is nil or not.
// local
func xaObjCoffEmitWithDsecs(bundle any, dsecs any) any {
	textPayload := xaObjBText(bundle)
	textSz := xaObjCoffPayloadLen(textPayload)
	dataPayload := xaObjBData(bundle)
	dataSz := xaObjCoffPayloadLen(dataPayload)
	bssSz := xaObjBBss(bundle)
	trelocsIn := xaObjBTrelocs(bundle)
	drelocsIn := xaObjBDrelocs(bundle)
	localsIn := xaObjBLocals(bundle)
	globalsIn := xaObjBGlobals(bundle)
	extsIn := xaObjBExts(bundle)
	unwIn := func() any { if (xaListLen(bundle) > 15) { return nth(15, bundle) }; return nil }()
	_ = xaObjCoffCheckUnwind(unwIn, 0, textSz)
	unwRes := xaObjCoffBuildUnwindLoop(unwIn, nil, 0, nil, 0, nil)
	xdataBytes := nth(0, unwRes)
	xdataSz := nth(1, unwRes)
	pdataBytes := nth(2, unwRes)
	pdataSz := nth(3, unwRes)
	prelocs := nth(4, unwRes)
	npRels := xaListLen(prelocs)
	ndw := xaListLen(dsecs)
	nsec := alWrap((6 + ndw))
	gset := xaObjCoffGlobalSet(globalsIn, map[any]any{})
	localM := xaObjCoffIndexLocals(localsIn, map[any]any{})
	flocals := xaObjCoffFilterLocals(localsIn, gset, nil)
	ntRels := xaListLen(trelocsIn)
	ndRels := xaListLen(drelocsIn)
	sr0 := xaObjCoffPushSym(".text", 0, 1, 0, 3, 1, nil, 4, nil)
	sa0 := xaObjCoffPushAuxSec(textSz, ntRels, 1, nth(0, sr0))
	sr1 := xaObjCoffPushSym(".rdata", 0, 2, 0, 3, 1, nth(1, sr0), nth(2, sr0), sa0)
	sa1 := xaObjCoffPushAuxSec(0, 0, 2, nth(0, sr1))
	sr2 := xaObjCoffPushSym(".data", 0, 3, 0, 3, 1, nth(1, sr1), nth(2, sr1), sa1)
	sa2 := xaObjCoffPushAuxSec(dataSz, ndRels, 3, nth(0, sr2))
	sr3 := xaObjCoffPushSym(".bss", 0, 4, 0, 3, 1, nth(1, sr2), nth(2, sr2), sa2)
	sa3 := xaObjCoffPushAuxSec(bssSz, 0, 4, nth(0, sr3))
	sr4 := xaObjCoffPushSym(".xdata", 0, 5, 0, 3, 1, nth(1, sr3), nth(2, sr3), sa3)
	sa4 := xaObjCoffPushAuxSec(xdataSz, 0, 5, nth(0, sr4))
	sr5 := xaObjCoffPushSym(".pdata", 0, 6, 0, 3, 1, nth(1, sr4), nth(2, sr4), sa4)
	sa5 := xaObjCoffPushAuxSec(pdataSz, npRels, 6, nth(0, sr5))
	sdw := xaObjCoffPushDwSyms(dsecs, 7, nth(1, sr5), nth(2, sr5), sa5, nil)
	dwShnames := nth(3, sdw)
	srf := xaObjCoffPushSym("@feat.00", 0, -1, 0, 3, 0, nth(0, sdw), nth(1, sdw), nth(2, sdw))
	sl := xaObjCoffEmitDefSyms(
		flocals,
		3,
		alWrap((13 + alWrap((2 * ndw)))),
		nth(1, srf),
		nth(2, srf),
		nth(0, srf),
	)
	sg := xaObjCoffEmitDefSyms(globalsIn, 2, nth(0, sl), nth(1, sl), nth(2, sl), nth(3, sl))
	se := xaObjCoffEmitExtSyms(extsIn, nth(0, sg), map[any]any{}, nth(1, sg), nth(2, sg), nth(3, sg))
	nsyms := nth(0, se)
	extM := nth(1, se)
	strRev := nth(2, se)
	strSz := nth(3, se)
	symBytes := reverse(nth(4, se))
	trPair := xaObjCoffProcTrelocs(trelocsIn, textSz, localM, extM, map[any]any{}, nil)
	trelocs := alHead(trPair)
	tpatchM := alTail(trPair)
	drPair := xaObjCoffProcDrelocs(drelocsIn, dataSz, localM, extM, map[any]any{}, nil)
	drelocs := alHead(drPair)
	dpatchM := alTail(drPair)
	hdrEnd := alWrap((20 + alWrap((nsec * 40))))
	textPtr := func() any { if (textSz > 0) { return hdrEnd }; return 0 }()
	afterText := alWrap((hdrEnd + textSz))
	trelPtr := func() any { if (ntRels > 0) { return afterText }; return 0 }()
	afterTrel := alWrap((afterText + xaObjCoffRelocTblSz(ntRels)))
	dataOff := xaObjElfAlign(afterTrel, 4)
	padData := alWrap((dataOff - afterTrel))
	dataPtr := func() any { if (dataSz > 0) { return dataOff }; return 0 }()
	afterData := alWrap((dataOff + dataSz))
	drelPtr := func() any { if (ndRels > 0) { return afterData }; return 0 }()
	afterDrel := alWrap((afterData + xaObjCoffRelocTblSz(ndRels)))
	xdataOff := xaObjElfAlign(afterDrel, 4)
	padXdata := alWrap((xdataOff - afterDrel))
	xdataPtr := func() any { if (xdataSz > 0) { return xdataOff }; return 0 }()
	afterXdata := alWrap((xdataOff + xdataSz))
	pdataOff := xaObjElfAlign(afterXdata, 4)
	padPdata := alWrap((pdataOff - afterXdata))
	pdataPtr := func() any { if (pdataSz > 0) { return pdataOff }; return 0 }()
	afterPdata := alWrap((pdataOff + pdataSz))
	prelPtr := func() any { if (npRels > 0) { return afterPdata }; return 0 }()
	afterPrel := alWrap((afterPdata + xaObjCoffRelocTblSz(npRels)))
	dwLayRes := xaObjCoffLayoutDw(dsecs, afterPrel, nil)
	symPtr := alHead(dwLayRes)
	dwLays := alTail(dwLayRes)
	outRev := func() any {
		__th_1 := nil
		__th_2 := xaObjCoffPushFhdr(nsec, symPtr, nsyms, __th_1)
		__th_3 := xaObjCoffPushShdr(".text", textSz, textPtr, trelPtr, ntRels, 1615855648, __th_2)
		__th_4 := xaObjCoffPushShdr(".rdata", 0, 0, 0, 0, 1077936192, __th_3)
		__th_5 := xaObjCoffPushShdr(".data", dataSz, dataPtr, drelPtr, ndRels, 3226468416, __th_4)
		__th_6 := xaObjCoffPushShdr(".bss", bssSz, 0, 0, 0, 3226468480, __th_5)
		__th_7 := xaObjCoffPushShdr(".xdata", xdataSz, xdataPtr, 0, 0, 1076887616, __th_6)
		__th_8 := xaObjCoffPushShdr(".pdata", pdataSz, pdataPtr, prelPtr, npRels, 1076887616, __th_7)
		__th_9 := xaObjCoffPushDwShdrs(dwShnames, dwLays, __th_8)
		__th_10 := xaObjCoffPushPayloadPatched(textPayload, tpatchM, __th_9)
		__th_11 := xaObjCoffPushRelocTbl(trelocs, ntRels, __th_10)
		__th_12 := xaObjElfPushZeros(padData, __th_11)
		__th_13 := xaObjCoffPushPayloadPatched(dataPayload, dpatchM, __th_12)
		__th_14 := xaObjCoffPushRelocTbl(drelocs, ndRels, __th_13)
		__th_15 := xaObjElfPushZeros(padXdata, __th_14)
		__th_16 := xaObjElfPushBytesList(xdataBytes, __th_15)
		__th_17 := xaObjElfPushZeros(padPdata, __th_16)
		__th_18 := xaObjElfPushBytesList(pdataBytes, __th_17)
		__th_19 := xaObjCoffPushRelocTbl(prelocs, npRels, __th_18)
		__th_20 := xaObjCoffPushDwBodies(dsecs, dwLays, __th_19)
		__th_21 := xaObjElfPushBytesList(symBytes, __th_20)
		__th_22 := xaObjElfPushU32(strSz, __th_21)
		return xaObjElfPushBytesList(reverse(strRev), __th_22)
	}()
	return reverse(outRev)
}

// Emit a complete PE/COFF AMD64 .obj byte list from an x86-64 ObjBundle (with optional 16th unwind field).
func xaObjCoffEmit(bundle0 any) any {
	return xaObjCoffEmitWithDsecs(xaObjPruneBssBundle(bundle0), nil)
}

// Win64-safe `xa_qs_chk` / `xa_qs_slow` / `xa_qs_fix` routines (forward IR): pure user-space x86-64 with
// `lock cmpxchg` + `pause` spinwait, zero `gs:` TLS accesses, zero Linux syscalls, preserving RFLAGS and every
// register. Both `xa_qs_chk` and `xa_qs_slow` open with `push rbp; mov rbp, rsp` (which leaves RFLAGS untouched)
// so the SEH unwind collector emits exact `SET_FPREG` + `PUSH_NONVOL` records; `xa_qs_fix` is a frameless leaf.
func xaObjCoffQsRoutinesIr() any {
	pushfq := bytesByte(156)
	popfq := bytesByte(157)
	a0 := xaAsm(
		nil,
		label("xa_qs_chk"),
		push(5),
		movRr(5, 4),
		ascii(pushfq),
		push(0),
		movRrip(0, "xa_qs_state"),
		testRr(0, 0),
		jcc("e", ".Lxa_qs_call_slow"),
		label(".Lxa_qs_ret"),
		pop(0),
		ascii(popfq),
		pop(5),
		ret(),
		label(".Lxa_qs_call_slow"),
		call("xa_qs_slow"),
		jmp(".Lxa_qs_ret"),
		label("xa_qs_slow"),
		push(5),
		movRr(5, 4),
		push(3),
		push(6),
		push(7),
		push(1),
		push(2),
		push(8),
		push(9),
		push(10),
		push(11),
		leaRip(3, "xa_qs_state"),
		label(".Lxa_qs_retry"),
		movRm(0, 3, 0),
		testRr(0, 0),
		jcc("ne", ".Lxa_qs_out"),
		movRi(0, 0),
		movRi(1, 1),
		lockCmpxchgMr(3, 8, 1),
		jcc("ne", ".Lxa_qs_spin"),
		movRm(0, 3, 0),
		testRr(0, 0),
		jcc("ne", ".Lxa_qs_unlock"),
		call("xa_qs_fix"),
		movRi(0, 1),
		movMr(3, 0, 0),
		label(".Lxa_qs_unlock"),
		movRi(0, 0),
		movMr(3, 8, 0),
		jmp(".Lxa_qs_out"),
		label(".Lxa_qs_spin"),
		pause(),
		jmp(".Lxa_qs_retry"),
		label(".Lxa_qs_out"),
		pop(11),
		pop(10),
		pop(9),
		pop(8),
		pop(2),
		pop(1),
		pop(7),
		pop(6),
		pop(3),
		pop(5),
		ret(),
	)
	return xaQsFixIr(a0)
}

// Emit Win64 `xa_init_program` plus lazy 8B/cell global-DAG static quote data (`xqp_all`, `.bss` `xa_qs_cells`)
// and `xa_qs_chk`/`xa_qs_slow`/`xa_qs_fix`, returning `(modf init-ir qs-data)` (zero overhead when no static quotes).
func xaObjCoffInitProgramIrQs(cmod any, topFn any, tcR15P any) any {
	qmod0 := alCons(nil, alCons(nil, alTail(alTail(cmod))))
	sq := func() any { if alTruthy(xaCmodSandboxP(qmod0)) { return nil }; return xaQsStaticQuos(reverse(xaCmodXcmquos(qmod0)), nil) }()
	if (sq == nil) {
		ipr := xaObjX64InitProgramIrOpts(cmod, topFn, tcR15P)
		return []any{alHead(ipr), alTail(ipr), nil}
	} else {
		st0 := []any{qmod0, map[any]any{}, nil, 0, map[any]any{}, nil, 0, map[any]any{}, map[any]any{}, nil, 0}
		ir := xaQsImagesLoop(sq, nil, st0)
		st1 := alAt(ir, 1)
		qmod1 := alAt(st1, 0)
		ncells := alAt(st1, 10)
		eager := xaQsEagerQuos(reverse(xaCmodXcmquos(qmod1)), xaQsQidSet(sq, map[any]any{}), nil)
		ipr := xaObjX64InitProgramIrFor(qmod1, eager, topFn, tcR15P)
		packed := bytesConcat(reverse(alAt(st1, 9)))
		qsd := xaQsData(alAt(ir, 0), alAt(st1, 5), reverse(alAt(st1, 2)), packed, ncells, qmod1)
		return []any{alHead(ipr), xaAppendFast(alTail(ipr), xaObjCoffQsRoutinesIr()), qsd}
	}
}

// Convert a section payload (binary string or list of byte ints) to a binary string.
// local
func xaObjCoffAsStr(payload any) any {
	if stringp(payload) {
		return payload
	} else {
		return xaDwcBytes(reverse(payload))
	}
}

// Map logical DWARF relocation target symbol to its COFF section symbol table index (sections 7..14 = syms 12..26).
// local
func xaObjCoffDwTargetSym(k any) any {
	if alEq(k, alSym("text")) {
		return 0
	} else if alEq(k, alSym("abbrev")) {
		return 12
	} else if alEq(k, alSym("info")) {
		return 14
	} else if alEq(k, alSym("line")) {
		return 16
	} else if alEq(k, alSym("ranges")) {
		return 18
	} else if alEq(k, alSym("frame")) {
		return 22
	} else if alEq(k, alSym("loc")) {
		return 24
	} else if alEq(k, alSym("str")) {
		return 26
	} else {
		panic(alCat("xa-obj-coff-emit-dbg: unknown DWARF reloc target: ", alStr(k)))
	}
}

// Convert DWARF relocs `(off ty tgt addend)` into `(coff-rels . patch-map)` using ADDR64 (1) and SECREL (11),
// failing closed if a relocation type is unknown or its patched bytes fall outside `[0, sec-sz]`.
// local
func xaObjCoffProcDwRels(rels any, secSz any, patchM any, acc any) any {
	if (rels == nil) {
		return alCons(reverse(acc), patchM)
	} else {
		r := alHead(rels)
		off := nth(0, r)
		ty := nth(1, r)
		sidx := xaObjCoffDwTargetSym(nth(2, r))
		add := nth(3, r)
		w := func() any {
			if (ty == 1) {
				return 8
			} else if (ty == 10) {
				return 4
			} else {
				panic(alCat("xa-obj-coff-emit-dbg: unsupported DWARF reloc type: ", alStr(ty)))
			}
		}()
		_bchk := func() any { if (numberp(off) && (off >= 0) && (off <= alWrap((secSz - w)))) { return true }; return func() any { panic(alCat("xa-obj-coff-emit-dbg: DWARF reloc offset out of bounds: ", alStr(off))) }() }()
		rtype := func() any { if (ty == 1) { return 1 }; return 11 }()
		pm1 := func() any { if (ty == 1) { return xaObjCoffPatchU64(patchM, off, add) }; return xaObjCoffPatchU32(patchM, off, add) }()
		return xaObjCoffProcDwRels(alTail(rels), secSz, pm1, alCons([]any{off, sidx, rtype}, acc))
	}
}

// Public entry point for validating and lowering DWARF relocations `(off ty tgt addend)` against section size `sec-sz`.
func xaObjCoffDwRelsCheck(rels any, secSz any) any {
	return xaObjCoffProcDwRels(rels, secSz, map[any]any{}, nil)
}

// Build all 8 DWARF 4 section records for Win64 COFF from assembled `.text`/`.data`, ObjBundle symbols, `-g` spec
// and optional `extra` (`#(xdbg-tbl dctx funs ftypes)` for locals, statement lines, inlined frames and structs).
// Returns a list of 8 records `(name payload patch-map relocs align-chars)` for `.debug_abbrev`..`.debug_str`.
// local
// !caps: (!fs-ro !try)
func xaObjCoffBuildDwarf(textS any, dataS any, locals any, globals any, dbg any, extra any) any {
	bs := xaDwoMBundleSyms(append(locals, globals), dataS, map[any]any{}, map[any]any{}, nil)
	lmap := alAt(bs, 0)
	usrcs := nth(1, dbg)
	rsrcs := nth(2, dbg)
	sc := xaDwScanSources(usrcs)
	ctx := []any{
		lmap,
		alAt(bs, 1),
		xaDwLamOwners(alAt(bs, 2), map[any]any{}),
		alAt(sc, 0),
		alAt(sc, 1),
		xaDwScanRtSources(rsrcs, 1, map[any]any{}, nil),
		alWrap((alLen(rsrcs) + 1)),
	}
	fs := xaDwFillLines(xaDwFnRecords(xaDwcIsort(mapKeys(lmap)), alLen(textS), ctx, nil), alAt(sc, 2))
	ufs := xaDwFilterUser(fs, true, nil)
	rfs := xaDwFilterUser(fs, nil, nil)
	disp := xaDwDisplay(dbg)
	ex := xaDwoBuildExtra(ufs, textS, sc, extra, nil, nil, xaDwScanStructs(usrcs))
	uss := alHead(ex)
	uext := alTail(ex)
	locS := func() any { if vecp(uext) { return alAt(uext, 4) }; return "" }()
	l1 := xaDwoLine(ufs, alAt(disp, 1), uss, 0)
	l1b := xaDwoBytes(l1)
	l2 := xaDwoLine(rfs, append(alAt(disp, 3), []any{"<alien-runtime>"}), nil, alLen(l1b))
	lineS := alCat(l1b, xaDwoBytes(l2))
	rg1 := xaDwRanges(xaDwoRelRuns(ufs), nil)
	rgS := alCat(rg1, xaDwRanges(xaDwoRelRuns(rfs), nil))
	i1 := xaDwoCuInfo(
		ufs,
		func() any { if (alAt(disp, 1) == nil) { return "<unknown>" }; return alHead(alAt(disp, 1)) }(),
		alAt(disp, 0),
		0,
		0,
		0,
		uext,
		xaDwStrtabNew(),
	)
	i1b := alAt(i1, 0)
	i2 := xaDwoCuInfo(
		rfs,
		"<alien-runtime>",
		alAt(disp, 2),
		alLen(rg1),
		alLen(l1b),
		alLen(i1b),
		nil,
		alAt(i1, 1),
	)
	infoS := alCat(i1b, alAt(i2, 0))
	strS := xaDwStrtabBytes(alAt(i2, 1))
	a1 := xaDwoAranges(xaDwRuns(ufs, 0, nil, nil), 0, 0)
	a1b := xaDwoBytes(a1)
	a2 := xaDwoAranges(xaDwRuns(rfs, 0, nil, nil), alLen(i1b), alLen(a1b))
	arS := alCat(a1b, xaDwoBytes(a2))
	fr := xaDwcDebugFrame(textS, 0, xaDwCfiFuncs(fs, 0, nil), nil)
	frS := alAt(fr, 0)
	ir := xaObjCoffProcDwRels(append(alAt(i1, 2), alAt(i2, 2)), alLen(infoS), map[any]any{}, nil)
	lr := xaObjCoffProcDwRels(append(alTail(l1), alTail(l2)), alLen(lineS), map[any]any{}, nil)
	ar := xaObjCoffProcDwRels(append(alTail(a1), alTail(a2)), alLen(arS), map[any]any{}, nil)
	frr := xaObjCoffProcDwRels(xaDwoFrameRel(alAt(fr, 3), nil), alLen(frS), map[any]any{}, nil)
	c1 := 1108344896
	c8 := 1111490624
	return []any{
		[]any{".debug_abbrev", xaDwAbbrev(), map[any]any{}, nil, c1},
		[]any{".debug_info", infoS, alTail(ir), alHead(ir), c1},
		[]any{".debug_line", lineS, alTail(lr), alHead(lr), c1},
		[]any{".debug_ranges", rgS, map[any]any{}, nil, c1},
		[]any{".debug_aranges", arS, alTail(ar), alHead(ar), c1},
		[]any{".debug_frame", frS, alTail(frr), alHead(frr), c8},
		[]any{".debug_loc", locS, map[any]any{}, nil, c1},
		[]any{".debug_str", strS, map[any]any{}, nil, c1},
	}
}

// Emit COFF section + aux symbol entries for DWARF sections `dsecs` from section number `secn`, returning
// `(str-rev str-off acc shdr-names)` with inline names for <= 8 bytes or `"/<str-table-offset>"` for > 8 bytes.
// local
func xaObjCoffPushDwSyms(dsecs any, secn any, strRev any, strOff any, acc any, namesRev any) any {
	if (dsecs == nil) {
		return []any{strRev, strOff, acc, reverse(namesRev)}
	} else {
		ds := alHead(dsecs)
		nm := nth(0, ds)
		sz := alLen(nth(1, ds))
		nr := xaListLen(nth(3, ds))
		shname := func() any { if (alLen(nm) <= 8) { return nm }; return alCat("/", alStr(strOff)) }()
		_nchk := func() any { if (alLen(shname) <= 8) { return true }; return func() any { panic(alCat("xa-obj-coff-emit-dbg: COFF /offset section name exceeds 8 bytes: ", shname)) }() }()
		sr := xaObjCoffPushSym(nm, 0, secn, 0, 3, 1, strRev, strOff, acc)
		sa := xaObjCoffPushAuxSec(sz, nr, secn, nth(0, sr))
		return xaObjCoffPushDwSyms(
			alTail(dsecs),
			alWrap((secn + 1)),
			nth(1, sr),
			nth(2, sr),
			sa,
			alCons(shname, namesRev),
		)
	}
}

// Compute `(file-off raw-ptr rel-ptr nrels pad)` layout tuples for DWARF sections `dsecs` starting at `pos`.
// local
func xaObjCoffLayoutDw(dsecs any, pos any, acc any) any {
	if (dsecs == nil) {
		return alCons(pos, reverse(acc))
	} else {
		ds := alHead(dsecs)
		sz := alLen(nth(1, ds))
		nr := xaListLen(nth(3, ds))
		al := func() any { if (nth(4, ds) == 1111490624) { return 8 }; return 4 }()
		off := xaObjElfAlign(pos, al)
		pad := alWrap((off - pos))
		rptr := func() any { if (sz > 0) { return off }; return 0 }()
		afterD := alWrap((off + sz))
		relPtr := func() any { if (nr > 0) { return afterD }; return 0 }()
		relSz := xaObjCoffRelocTblSz(nr)
		return xaObjCoffLayoutDw(
			alTail(dsecs),
			alWrap((afterD + relSz)),
			alCons([]any{sz, rptr, relPtr, nr, pad, nth(4, ds)}, acc),
		)
	}
}

// Push 40-byte COFF section headers for DWARF sections using their `/offset` string-table names.
// local
func xaObjCoffPushDwShdrs(names any, lays any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		l := alHead(lays)
		return xaObjCoffPushDwShdrs(
			alTail(names),
			alTail(lays),
			xaObjCoffPushShdr(alHead(names), nth(0, l), nth(1, l), nth(2, l), nth(3, l), nth(5, l), acc),
		)
	}
}

// Push raw payloads (with inline reloc patches) and relocation tables for DWARF sections `dsecs`.
// local
func xaObjCoffPushDwBodies(dsecs any, lays any, acc any) any {
	if (dsecs == nil) {
		return acc
	} else {
		ds := alHead(dsecs)
		l := alHead(lays)
		__th_1 := acc
		__th_2 := xaObjElfPushZeros(nth(4, l), __th_1)
		__th_3 := xaObjCoffPushPayloadPatched(nth(1, ds), nth(2, ds), __th_2)
		__th_4 := xaObjCoffPushRelocTbl(nth(3, ds), nth(3, l), __th_3)
		return xaObjCoffPushDwBodies(alTail(dsecs), alTail(lays), __th_4)
	}
}

// Emit a PE/COFF AMD64 .obj byte list with DWARF 4 debug sections (`.debug_abbrev`..`.debug_str`) and 0-byte
// `.text`/`.data`/`.bss`/`.xdata`/`.pdata` section drift vs `xa-obj-coff-emit`.
// !caps: (!fs-ro !try)
func xaObjCoffEmitDbg(bundle0 any, dbg any, extra any) any {
	bundle := xaObjPruneBssBundle(bundle0)
	dsecs := xaObjCoffBuildDwarf(
		xaObjCoffAsStr(xaObjBText(bundle)),
		xaObjCoffAsStr(xaObjBData(bundle)),
		xaObjBLocals(bundle),
		xaObjBGlobals(bundle),
		dbg,
		extra,
	)
	return xaObjCoffEmitWithDsecs(bundle, dsecs)
}

