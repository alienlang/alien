// [Alien pure view (go) | 167 fns, 0 structs | 1 effectful]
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
func alApply(fn any, args any) any { _ = args; return fn }
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Construct a unified relocatable object bundle consumed by ELF64 and Mach-O emitters.
func xaObjMkBundle(arch any, os any, objFmt any, libP any, libPfx any, minos any, sdk any, textBytes any, dataBytes any, bssSize any, textRelocs any, dataRelocs any, localDefs any, globalDefs any, extSyms any) any {
	return []any{
		arch,
		os,
		objFmt,
		libP,
		libPfx,
		minos,
		sdk,
		textBytes,
		dataBytes,
		bssSize,
		textRelocs,
		dataRelocs,
		localDefs,
		globalDefs,
		extSyms,
	}
}

// Accessors for ObjBundle fields (arch..ext-syms).
func xaObjBArch(b any) any {
	return nth(0, b)
}

// Return the OS name string ("linux", "darwin", "ios", "ios-sim") of an ObjBundle.
func xaObjBOs(b any) any {
	return nth(1, b)
}

// Return the object format string ("elf64" or "macho64") of an ObjBundle.
func xaObjBFmt(b any) any {
	return nth(2, b)
}

// Return non-nil when the ObjBundle targets library mode (--lib).
func xaObjBLibP(b any) any {
	return nth(3, b)
}

// Return the --lib-prefix string for lifecycle symbol exports.
func xaObjBLibPfx(b any) any {
	return nth(4, b)
}

// Return the packed Apple minos version (major<<16 | minor<<8 | patch) or 0.
func xaObjBMinos(b any) any {
	return nth(5, b)
}

// Return the packed Apple sdk version (major<<16 | minor<<8 | patch) or 0.
func xaObjBSdk(b any) any {
	return nth(6, b)
}

// Return the raw .text byte list/vector of an ObjBundle.
func xaObjBText(b any) any {
	return nth(7, b)
}

// Return the raw .data byte list/vector of an ObjBundle.
func xaObjBData(b any) any {
	return nth(8, b)
}

// Return the .bss byte size of an ObjBundle.
func xaObjBBss(b any) any {
	return nth(9, b)
}

// Return the list of text-section relocation descriptors.
func xaObjBTrelocs(b any) any {
	return nth(10, b)
}

// Return the list of data-section 64-bit pointer relocation descriptors.
func xaObjBDrelocs(b any) any {
	return nth(11, b)
}

// Return the list of local symbol definitions (required for every internal reloc target).
func xaObjBLocals(b any) any {
	return nth(12, b)
}

// Return the list of global exported symbol definitions (unprefixed logical C names).
func xaObjBGlobals(b any) any {
	return nth(13, b)
}

// Return the deduplicated list of external undefined C symbol names (unprefixed).
func xaObjBExts(b any) any {
	return nth(14, b)
}

// Construct one .text relocation record: (off kind sym-kind sym-name addend next-off).
func xaObjMkTreloc(off any, kind any, symKind any, symName any, addend any, nextOff any) any {
	return []any{off, kind, symKind, symName, addend, nextOff}
}

// Return the byte offset inside .text of a text relocation record.
func xaObjTrOff(r any) any {
	return alHead(r)
}

// Return the relocation kind symbol (x64-plt32, x64-pc32, a64-call26, a64-adrp, etc.).
func xaObjTrKind(r any) any {
	return alHead(alTail(r))
}

// Return the target section/binding symbol (ext, text, data, bss).
func xaObjTrSkind(r any) any {
	return alHead(alTail(alTail(r)))
}

// Return the logical target symbol name string.
func xaObjTrSname(r any) any {
	return alHead(alTail(alTail(alTail(r))))
}

// Return the signed byte addend of a text relocation record.
func xaObjTrAddend(r any) any {
	return alHead(alTail(alTail(alTail(alTail(r)))))
}

// Return the byte offset of the instruction immediately following this relocation.
func xaObjTrNextoff(r any) any {
	return alHead(alTail(alTail(alTail(alTail(alTail(r))))))
}

// Construct one .data 64-bit pointer relocation record: (off sym-kind sym-name addend).
func xaObjMkDreloc(off any, symKind any, symName any, addend any) any {
	return []any{off, symKind, symName, addend}
}

// Return the byte offset inside .data of a data relocation record.
func xaObjDrOff(r any) any {
	return alHead(r)
}

// Return the target section/binding symbol (ext, text, data, bss).
func xaObjDrSkind(r any) any {
	return alHead(alTail(r))
}

// Return the logical target symbol name string.
func xaObjDrSname(r any) any {
	return alHead(alTail(alTail(r)))
}

// Return the signed byte addend of a data relocation record.
func xaObjDrAddend(r any) any {
	return alHead(alTail(alTail(alTail(r))))
}

// Construct one symbol definition record: (name sec off size kind).
func xaObjMkSym(name any, sec any, off any, size any, kind any) any {
	return []any{name, sec, off, size, kind}
}

// Return the symbol name string of a symbol definition record.
func xaObjSymName(s any) any {
	return alHead(s)
}

// Return the section symbol (text, data, bss) of a symbol definition record.
func xaObjSymSec(s any) any {
	return alHead(alTail(s))
}

// Return the section-relative byte offset of a symbol definition record.
func xaObjSymOff(s any) any {
	return alHead(alTail(alTail(s)))
}

// Return the byte size of a symbol definition record.
func xaObjSymSize(s any) any {
	return alHead(alTail(alTail(alTail(s))))
}

// Return the symbol kind (func or obj) of a symbol definition record.
func xaObjSymKind(s any) any {
	return alHead(alTail(alTail(alTail(alTail(s)))))
}

// Map a relocation target label to its object-file symbol name: numeric AIR block labels (catch-return handlers,
// jump-table arms) become local `.Lxa_blk_<n>` symbols, string labels keep their name.
func xaObjLblName(lbl any) any {
	if stringp(lbl) {
		return lbl
	} else {
		return alCat(".Lxa_blk_", alStr(lbl))
	}
}

// Return the section offset recorded for lbl in a label map whose values are offsets or (offset . extra) pairs.
func xaObjLblOff(m any, lbl any) any {
	info := alGet(m, lbl)
	if pairp(info) {
		return alHead(info)
	} else {
		return info
	}
}

// Add one local def for numeric block label nm (text if text-m holds it, else data) unless seen already.
func xaObjNumLblDef(nm any, textM any, dataM any, seen any, defs any) any {
	if alHas(seen, nm) {
		return defs
	} else if alHas(textM, nm) {
		return alCons(xaObjMkSym(xaObjLblName(nm), alSym("text"), xaObjLblOff(textM, nm), 0, alSym("func")), defs)
	} else if alHas(dataM, nm) {
		return alCons(xaObjMkSym(xaObjLblName(nm), alSym("data"), xaObjLblOff(dataM, nm), 0, alSym("obj")), defs)
	} else {
		panic(alCat("xa-obj: relocation against undefined block label ", alStr(nm)))
	}
}

// Rename numeric block-label targets of text relocations to `.Lxa_blk_<n>`, collecting one local def per label.
// Returns (renamed-relocs new-defs seen).
func xaObjMapNumTrelocs(rels any, textM any, dataM any, seen any, defs any, acc any) any {
	if (rels == nil) {
		return []any{reverse(acc), defs, seen}
	} else {
		r := alHead(rels)
		nm := xaObjTrSname(r)
		if stringp(nm) {
			return xaObjMapNumTrelocs(alTail(rels), textM, dataM, seen, defs, alCons(r, acc))
		} else {
			return xaObjMapNumTrelocs(
				alTail(rels),
				textM,
				dataM,
				alPut(seen, nm, true),
				xaObjNumLblDef(nm, textM, dataM, seen, defs),
				alCons(xaObjMkTreloc(
					xaObjTrOff(r),
					xaObjTrKind(r),
					xaObjTrSkind(r),
					xaObjLblName(nm),
					xaObjTrAddend(r),
					xaObjTrNextoff(r),
				), acc),
			)
		}
	}
}

// Data-relocation twin of xa-obj-map-num-trelocs. Returns (renamed-relocs new-defs seen).
func xaObjMapNumDrelocs(rels any, textM any, dataM any, seen any, defs any, acc any) any {
	if (rels == nil) {
		return []any{reverse(acc), defs, seen}
	} else {
		r := alHead(rels)
		nm := xaObjDrSname(r)
		if stringp(nm) {
			return xaObjMapNumDrelocs(alTail(rels), textM, dataM, seen, defs, alCons(r, acc))
		} else {
			return xaObjMapNumDrelocs(
				alTail(rels),
				textM,
				dataM,
				alPut(seen, nm, true),
				xaObjNumLblDef(nm, textM, dataM, seen, defs),
				alCons(xaObjMkDreloc(xaObjDrOff(r), xaObjDrSkind(r), xaObjLblName(nm), xaObjDrAddend(r)), acc),
			)
		}
	}
}

// Emit little-endian unsigned 16-bit integer bytes onto reversed byte accumulator.
func xaObjElfPushU16(v any, acc any) any {
	return alCons((alShr(v, 8) & 255), alCons((v & 255), acc))
}

// Emit little-endian unsigned 32-bit integer bytes onto reversed byte accumulator.
func xaObjElfPushU32(v any, acc any) any {
	__th_1 := acc
	__th_2 := alCons((v & 255), __th_1)
	__th_3 := alCons((alShr(v, 8) & 255), __th_2)
	__th_4 := alCons((alShr(v, 16) & 255), __th_3)
	return alCons((alShr(v, 24) & 255), __th_4)
}

// Emit little-endian 64-bit integer (signed or unsigned, including negative addends) onto reversed byte accumulator.
func xaObjElfPushU64(v any, acc any) any {
	if ((v >= 0) && (v <= 1152921504606846975)) {
		lo := (v & 4294967295)
		hi := alShr(v, 32)
		return xaObjElfPushU32(hi, xaObjElfPushU32(lo, acc))
	} else {
		u := func() any { if (v < 0) { return (v + alBigInt("18446744073709551616")) }; return v }()
		lo := alMod(u, 4294967296)
		hi := alMod(alDiv((u - lo), 4294967296), 4294967296)
		return xaObjElfPushU32(hi, xaObjElfPushU32(lo, acc))
	}
}

// Push string bytes with a trailing NUL byte onto reversed byte accumulator.
func xaObjElfPushCstr(s any, acc any) any {
	return alCons(0, xaObjUnpackStr(s, 0, alLen(s), acc))
}

// Close a reversed block of small byte strings into one string pushed onto the reversed done list (no-op when empty).
func xaObjElfCloseBlk(blk any, done any) any {
	if (blk == nil) {
		return done
	} else {
		return alCons(bytesConcat(reverse(blk)), done)
	}
}

// Join a reversed list of finished chunk strings into one flat string ("" when empty).
func xaObjElfJoinDone(done any) any {
	if (done == nil) {
		return ""
	} else {
		return bytesConcat(reverse(done))
	}
}

// Encode a 64-bit signed or unsigned integer as an 8-byte little-endian string.
func xaObjElfU64Str(v any) any {
	if ((v >= -1152921504606846976) && (v <= 1152921504606846975)) {
		return bytesU64(v)
	} else {
		r := alMod(v, alBigInt("18446744073709551616"))
		return bytesU64(func() any { if (r < 0) { return (r + alBigInt("18446744073709551616")) }; return r }())
	}
}

// Stream a byte-integer list into a flat string in bounded 4 KiB blocks (avoids per-byte cons OOM on large objects).
func xaObjElfBlistStrLoop(bs any, blk any, nblk any, done any) any {
	if (bs == nil) {
		return xaObjElfJoinDone(xaObjElfCloseBlk(blk, done))
	} else if (nblk >= 1024) {
		return xaObjElfBlistStrLoop(bs, nil, 0, xaObjElfCloseBlk(blk, done))
	} else if ((!(alTail(bs) == nil)) &&
		(!(alTail(alTail(bs)) == nil)) &&
		(!(alTail(alTail(alTail(bs))) == nil))) {
		w := ((alHead(bs) & 255) | (alWrap(alShl((alHead(alTail(bs)) & 255), 8)) | (alWrap(alShl((alHead(alTail(alTail(bs))) & 255), 16)) | alWrap(alShl((alHead(alTail(alTail(alTail(bs)))) & 255), 24)))))
		return xaObjElfBlistStrLoop(
			alTail(alTail(alTail(alTail(bs)))),
			alCons(bytesU32(w), blk),
			alWrap((nblk + 1)),
			done,
		)
	} else {
		return xaObjElfBlistStrLoop(
			alTail(bs),
			alCons(bytesByte((alHead(bs) & 255)), blk),
			alWrap((nblk + 1)),
			done,
		)
	}
}

// Stream a byte-integer vector directly into a flat string in bounded 4 KiB blocks without building a byte list.
func xaObjElfVecStrLoop(v any, i any, n any, blk any, nblk any, done any) any {
	if (i >= n) {
		return xaObjElfJoinDone(xaObjElfCloseBlk(blk, done))
	} else if (nblk >= 1024) {
		return xaObjElfVecStrLoop(v, i, n, nil, 0, xaObjElfCloseBlk(blk, done))
	} else if (alWrap((i + 4)) <= n) {
		w := ((alVecRef(v, i) & 255) | (alWrap(alShl((alVecRef(v, alWrap((i + 1))) & 255), 8)) | (alWrap(alShl((alVecRef(v, alWrap((i + 2))) & 255), 16)) | alWrap(alShl((alVecRef(v, alWrap((i + 3))) & 255), 24)))))
		return xaObjElfVecStrLoop(v, alWrap((i + 4)), n, alCons(bytesU32(w), blk), alWrap((nblk + 1)), done)
	} else {
		return xaObjElfVecStrLoop(
			v,
			alWrap((i + 1)),
			n,
			alCons(bytesByte((alVecRef(v, i) & 255)), blk),
			alWrap((nblk + 1)),
			done,
		)
	}
}

// Normalize a section payload (nil, binary string, byte list, or byte vec) into one flat byte string.
func xaObjElfPayloadStr(p any) any {
	if (p == nil) {
		return ""
	} else if stringp(p) {
		return p
	} else if pairp(p) {
		return xaObjElfBlistStrLoop(p, nil, 0, nil)
	} else if vecp(p) {
		return xaObjElfVecStrLoop(p, 0, alLen(p), nil, 0, nil)
	} else {
		panic("xa-obj-elf-emit: section payload must be byte list, string, or vec")
	}
}

// Repeat a 16-byte zero block `k` times onto reversed chunk list `acc` and join with a trailing `rem`-byte slice.
// local
func xaObjElfZerosRep(z16 any, k any, rem any, acc any) any {
	if (k <= 0) {
		return bytesConcat(func() any { if (rem > 0) { return alCons(alSub(z16, 0, rem), acc) }; return acc }())
	} else {
		return xaObjElfZerosRep(z16, alWrap((k - 1)), rem, alCons(z16, acc))
	}
}

// Return a flat string of n zero bytes (used for small ELF section alignment pads).
func xaObjElfZerosStr(n any) any {
	if (n <= 0) {
		return ""
	} else {
		z16 := bytesConcat([]any{bytesU64(0), bytesU64(0)})
		if (n <= 16) {
			return alSub(z16, 0, n)
		} else {
			return xaObjElfZerosRep(z16, alShr(n, 4), (n & 15), nil)
		}
	}
}

// Push a byte list in forward order onto reversed byte accumulator (retained for COFF/small-buffer callers).
func xaObjElfPushBytesList(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaObjElfPushBytesList(alTail(xs), alCons((alHead(xs) & 255), acc))
	}
}

// Return the byte length of a section payload (list, string, or vec).
func xaObjElfPayloadLen(p any) any {
	if (p == nil) {
		return 0
	} else if pairp(p) {
		return xaListLen(p)
	} else if stringp(p) {
		return alLen(p)
	} else if vecp(p) {
		return alLen(p)
	} else {
		panic("xa-obj-elf-emit: section payload must be byte list, string, or vec")
	}
}

// Round n up to a multiple of align (power of two).
func xaObjElfAlign(n any, align any) any {
	mask := alWrap((align - 1))
	return (alWrap((n + mask)) & alWrap((0 - align)))
}

// Map logical section symbol (text, data, bss, rodata) to its ELF64 section header index (1, 2, 3, 4).
func xaObjElfSecShndx(sec any) any {
	if (alEq(sec, alSym("text")) || alEqual(sec, "text")) {
		return 1
	} else if (alEq(sec, alSym("data")) || alEqual(sec, "data")) {
		return 2
	} else if (alEq(sec, alSym("bss")) || alEqual(sec, "bss")) {
		return 3
	} else if (alEq(sec, alSym("rodata")) || alEqual(sec, "rodata")) {
		return 4
	} else {
		panic(alCat("xa-obj-elf-emit: invalid section ", alStr(sec)))
	}
}

// Map symbol kind (func, obj, notype) to ELF64 STT_* constant.
func xaObjElfSymType(kind any) any {
	if (alEq(kind, alSym("func")) || alEqual(kind, "func")) {
		return 2
	} else if (alEq(kind, alSym("obj")) || alEqual(kind, "obj")) {
		return 1
	} else {
		return 0
	}
}

// Merge two ascending string lists using xa-str-cmp, dropping duplicates.
// local
func xaObjElfMergeStrs(a any, b any, acc any) any {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else {
		c := xaStrCmp(alHead(a), alHead(b))
		if (c < 0) {
			return xaObjElfMergeStrs(alTail(a), b, alCons(alHead(a), acc))
		} else if (c > 0) {
			return xaObjElfMergeStrs(a, alTail(b), alCons(alHead(b), acc))
		} else {
			return xaObjElfMergeStrs(alTail(a), alTail(b), alCons(alHead(a), acc))
		}
	}
}

// One pairwise merge pass over a list of ascending string runs.
// local
func xaObjElfMergeStrRuns(runs any, acc any) any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaObjElfMergeStrRuns(
			alTail(alTail(runs)),
			alCons(xaObjElfMergeStrs(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Bottom-up O(N log N) merge sort of a string run list down to one ascending duplicate-free run.
// local
func xaObjElfSortStrRuns(runs any) any {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaObjElfSortStrRuns(xaObjElfMergeStrRuns(runs, nil))
	}
}

// Deduplicate and sort external symbol name strings deterministically in O(N log N) time.
func xaObjElfSortUniqueStrs(xs any, acc any) any {
	s := xaObjElfSortStrRuns(xaObjElfSingletons(xs, nil))
	if (acc == nil) {
		return s
	} else {
		return xaObjElfMergeStrs(s, acc, nil)
	}
}

// Scan bytes [i..n) of string `s` to verify no embedded NUL byte appears in an object symbol name.
// local
func xaObjSymNoNulLoop(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if (alAt(s, i) == 0) {
		return nil
	} else {
		return xaObjSymNoNulLoop(s, alWrap((i + 1)), n)
	}
}

// Return true when `nm` is a non-empty string free of embedded NUL bytes (valid for ELF/COFF/Mach-O string tables).
func xaObjSymNameValidP(nm any) any {
	return alAnd(
		stringp(nm),
		func() any {
			return alAnd((alLen(nm) > 0), func() any { return xaObjSymNoNulLoop(nm, 0, alLen(nm)) })
		},
	)
}

// Verify no external symbol collides with a defined global symbol or carries an invalid name.
func xaObjElfCheckExts(exts any, gseen any) any {
	if (exts == nil) {
		return true
	} else if (xaObjSymNameValidP(alHead(exts)) == nil) {
		panic("xa-obj-elf-emit: external symbol name must be non-empty and contain no NUL bytes")
	} else if alHas(gseen, alHead(exts)) {
		panic(alCat("xa-obj-elf-emit: external symbol collides with global definition: ", alHead(exts)))
	} else {
		return xaObjElfCheckExts(alTail(exts), gseen)
	}
}

// Encode one 24-byte Elf64_Rela entry onto reversed byte accumulator.
func xaObjElfPushRela(rOff any, symIdx any, rType any, rAddend any, acc any) any {
	rInfo := ((symIdx * 4294967296) + rType)
	__th_1 := acc
	__th_2 := xaObjElfPushU64(rOff, __th_1)
	__th_3 := xaObjElfPushU64(rInfo, __th_2)
	return xaObjElfPushU64(rAddend, __th_3)
}

// Fail-closed check that addend fits within small PIC signed 32-bit range (±2 GiB).
func xaObjElfChkPicAddend(a any, ctx any) any {
	if ((a < -2147483648) || (a > 2147483647)) {
		panic(alCat("xa-obj-elf-emit: small-PIC addend overflow in ", alCat(ctx, alCat(": ", alStr(a)))))
	} else {
		return a
	}
}

// Resolve an internal relocation target symbol against local-defs, verifying existence and section match.
func xaObjElfResolveLocal(skind any, sname any, localM any) any {
	ldef := alGet(localM, sname)
	if (ldef == nil) {
		panic(alCat("xa-obj-elf-emit: unresolved internal reloc symbol: ", sname))
	} else {
		lsec := xaObjSymSec(ldef)
		if (!(xaObjElfSecShndx(lsec) == xaObjElfSecShndx(skind))) {
			panic(alCat("xa-obj-elf-emit: section mismatch for symbol ", alCat(sname, alCat(": expected ", alCat(alStr(skind), alCat(", got ", alStr(lsec)))))))
		} else {
			return alCons(xaObjElfSecShndx(skind), xaObjSymOff(ldef))
		}
	}
}

// Resolve an external relocation symbol against the undefined symbol index map.
func xaObjElfResolveExt(sname any, extIdxM any) any {
	idx := alGet(extIdxM, sname)
	if (idx == nil) {
		panic(alCat("xa-obj-elf-emit: unresolved external symbol: ", sname))
	} else {
		return idx
	}
}

// Validate and resolve one x86-64 .text relocation record into (off sym-idx r-type r-addend).
func xaObjElfDecodeX64Treloc(r any, textSz any, localM any, extIdxM any) any {
	off := xaObjTrOff(r)
	kind := xaObjTrKind(r)
	skind := xaObjTrSkind(r)
	sname := xaObjTrSname(r)
	addend := xaObjTrAddend(r)
	nextoff := xaObjTrNextoff(r)
	delta := func() any { if (nextoff > off) { return alWrap((nextoff - off)) }; return 4 }()
	if ((off < 0) || ((off + 4) > textSz)) {
		panic(alCat("xa-obj-elf-emit: x86-64 text reloc offset out of bounds: ", alStr(off)))
	} else if (alEq(kind, alSym("x64-plt32")) || alEqual(kind, "x64-plt32")) {
		if (alEq(skind, alSym("ext")) || alEqual(skind, "ext")) {
			sidx := xaObjElfResolveExt(sname, extIdxM)
			ra := alWrap((addend - delta))
			xaObjElfChkPicAddend(ra, sname)
			return []any{off, sidx, 4, ra}
		} else {
			lr := xaObjElfResolveLocal(skind, sname, localM)
			ra := alWrap(((alTail(lr) + addend) - delta))
			xaObjElfChkPicAddend(ra, sname)
			return []any{off, alHead(lr), 4, ra}
		}
	} else if (alEq(kind, alSym("x64-pc32")) || alEqual(kind, "x64-pc32")) {
		if (alEq(skind, alSym("ext")) || alEqual(skind, "ext")) {
			sidx := xaObjElfResolveExt(sname, extIdxM)
			ra := alWrap((addend - delta))
			xaObjElfChkPicAddend(ra, sname)
			return []any{off, sidx, 2, ra}
		} else {
			lr := xaObjElfResolveLocal(skind, sname, localM)
			ra := alWrap(((alTail(lr) + addend) - delta))
			xaObjElfChkPicAddend(ra, sname)
			return []any{off, alHead(lr), 2, ra}
		}
	} else {
		panic(alCat("xa-obj-elf-emit: unsupported x86-64 text reloc kind: ", alStr(kind)))
	}
}

// Encode one x86-64 .text relocation record onto reversed .rela.text byte accumulator.
func xaObjElfEmitX64Treloc(r any, textSz any, localM any, extIdxM any, acc any) any {
	d := xaObjElfDecodeX64Treloc(r, textSz, localM, extIdxM)
	return xaObjElfPushRela(nth(0, d), nth(1, d), nth(2, d), nth(3, d), acc)
}

// Encode the 64-byte Elf64_Ehdr for ET_REL onto reversed byte accumulator.
func xaObjElfPushEhdr(eMachine any, shoff any, shnum any, shstrndx any, acc any) any {
	__th_1 := acc
	__th_2 := alCons(127, __th_1)
	__th_3 := alCons(69, __th_2)
	__th_4 := alCons(76, __th_3)
	__th_5 := alCons(70, __th_4)
	__th_6 := alCons(2, __th_5)
	__th_7 := alCons(1, __th_6)
	__th_8 := alCons(1, __th_7)
	__th_9 := alCons(0, __th_8)
	__th_10 := xaGcdZeros(8, __th_9)
	__th_11 := xaObjElfPushU16(1, __th_10)
	__th_12 := xaObjElfPushU16(eMachine, __th_11)
	__th_13 := xaObjElfPushU32(1, __th_12)
	__th_14 := xaObjElfPushU64(0, __th_13)
	__th_15 := xaObjElfPushU64(0, __th_14)
	__th_16 := xaObjElfPushU64(shoff, __th_15)
	__th_17 := xaObjElfPushU32(0, __th_16)
	__th_18 := xaObjElfPushU16(64, __th_17)
	__th_19 := xaObjElfPushU16(0, __th_18)
	__th_20 := xaObjElfPushU16(0, __th_19)
	__th_21 := xaObjElfPushU16(64, __th_20)
	__th_22 := xaObjElfPushU16(shnum, __th_21)
	return xaObjElfPushU16(shstrndx, __th_22)
}

// Encode one 64-byte Elf64_Shdr entry onto reversed byte accumulator.
func xaObjElfPushShdr(shName any, shType any, shFlags any, shAddr any, shOff any, shSize any, shLink any, shInfo any, shAlign any, shEntsz any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjElfPushU32(shName, __th_1)
	__th_3 := xaObjElfPushU32(shType, __th_2)
	__th_4 := xaObjElfPushU64(shFlags, __th_3)
	__th_5 := xaObjElfPushU64(shAddr, __th_4)
	__th_6 := xaObjElfPushU64(shOff, __th_5)
	__th_7 := xaObjElfPushU64(shSize, __th_6)
	__th_8 := xaObjElfPushU32(shLink, __th_7)
	__th_9 := xaObjElfPushU32(shInfo, __th_8)
	__th_10 := xaObjElfPushU64(shAlign, __th_9)
	return xaObjElfPushU64(shEntsz, __th_10)
}

// Return true if symbol name nm is a private assembler label (.L*) that should be omitted from .symtab
// (keeping .Lxa_blk_* catch-return block symbols visible).
func xaObjElfPrivateLblP(nm any) any {
	return ((alLen(nm) >= 2) &&
		(alAt(nm, 0) == 46) &&
		(alAt(nm, 1) == 76) &&
		(!((alLen(nm) >= 9) && alEqual(alSub(nm, 0, 9), ".Lxa_blk_"))))
}

// Merge two ascending integer lists, dropping duplicates.
func xaObjElfMergeInts(a any, b any, acc any) any {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if (alHead(a) < alHead(b)) {
		return xaObjElfMergeInts(alTail(a), b, alCons(alHead(a), acc))
	} else if (alHead(a) > alHead(b)) {
		return xaObjElfMergeInts(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xaObjElfMergeInts(alTail(a), alTail(b), alCons(alHead(a), acc))
	}
}

// One pairwise merge pass over a list of ascending runs.
func xaObjElfMergeRuns(runs any, acc any) any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaObjElfMergeRuns(
			alTail(alTail(runs)),
			alCons(xaObjElfMergeInts(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Bottom-up merge sort of a run list down to one ascending run.
func xaObjElfSortRuns(runs any) any {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaObjElfSortRuns(xaObjElfMergeRuns(runs, nil))
	}
}

// Ascending, duplicate-free copy of the integer list `xs` (singleton runs merged bottom-up).
func xaObjElfSortInts(xs any) any {
	return xaObjElfSortRuns(xaObjElfSingletons(xs, nil))
}

// The singleton runs `((x) ...)` of list `xs`.
func xaObjElfSingletons(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaObjElfSingletons(alTail(xs), alCons([]any{alHead(xs)}, acc))
	}
}

// Map each offset of ascending list `starts` to the next one, the last to `end`.
func xaObjElfNextMap(starts any, end any, m any) any {
	if (starts == nil) {
		return m
	} else if (alTail(starts) == nil) {
		return alPut(m, alHead(starts), end)
	} else {
		return xaObjElfNextMap(alTail(starts), end, alPut(m, alHead(starts), alHead(alTail(starts))))
	}
}

// True when a symbol/reloc section tag denotes `.bss`.
// local
func xaObjBssSecP(sec any) any {
	return (alEq(sec, alSym("bss")) || alEqual(sec, "bss"))
}

// True when `nm` is one of the standalone 16-byte-aligned runtime or static-quote `.bss` buffers moved by `xa-rt-bss-split`.
// local
func xaObjRtBssPrunableP(nm any) any {
	return (stringp(nm) &&
		(alEqual(nm, "rt_actor_buckets") ||
			alEqual(nm, "rt_pool_l0_inline_job") ||
			alEqual(nm, "rt_pool_l1_inline_job") ||
			alEqual(nm, "rt_peer_buckets") ||
			alEqual(nm, "rt_conn_pend") ||
			alEqual(nm, "rt_hs_slots") ||
			alEqual(nm, "rt_unix_fd_tab") ||
			alEqual(nm, "rt_shm_tab") ||
			alEqual(nm, "rt_proc_tab") ||
			alEqual(nm, "rt_mmap_tab") ||
			alEqual(nm, "rt_uring_tab") ||
			alEqual(nm, "rt_pal_futex_table") ||
			alEqual(nm, "rt_lib_init_errbuf") ||
			alEqual(nm, "rt_lib_pool_thr") ||
			alEqual(nm, "rt_slab_pool") ||
			alEqual(nm, "xa_qs_cells")))
}

// Mark every target symbol referenced by `.text` relocations regardless of `skind` so no backend tagging quirk drops a `.bss` target.
// local
func xaObjBssTrelocRefs(trelocs any, m any) any {
	if (trelocs == nil) {
		return m
	} else {
		nm := xaObjTrSname(alHead(trelocs))
		return xaObjBssTrelocRefs(
			alTail(trelocs),
			func() any { if stringp(nm) { return alPut(m, nm, true) }; return m }(),
		)
	}
}

// Mark every target symbol referenced by `.data` relocations regardless of `skind` so no backend tagging quirk drops a `.bss` target.
// local
func xaObjBssDrelocRefs(drelocs any, m any) any {
	if (drelocs == nil) {
		return m
	} else {
		nm := xaObjDrSname(alHead(drelocs))
		return xaObjBssDrelocRefs(
			alTail(drelocs),
			func() any { if stringp(nm) { return alPut(m, nm, true) }; return m }(),
		)
	}
}

// True when any global symbol definition resides in `.bss`.
// local
func xaObjHasBssGlobalP(gdefs any) any {
	if (gdefs == nil) {
		return nil
	} else if alTruthy(xaObjBssSecP(xaObjSymSec(alHead(gdefs)))) {
		return true
	} else {
		return xaObjHasBssGlobalP(alTail(gdefs))
	}
}

// Drop the first `n` elements of list `xs`.
func xaObjBssDrop(xs any, n any) any {
	if ((n <= 0) || (xs == nil)) {
		return xs
	} else {
		return xaObjBssDrop(alTail(xs), alWrap((n - 1)))
	}
}

// Partition local-defs into `(non-bss base-sym bss-syms)`, or `nil` if any non-base `.bss` symbol is not prunable.
// local
func xaObjSplitBssLocals(locals any, nonBss any, baseSym any, bssSyms any) any {
	if (locals == nil) {
		return []any{reverse(nonBss), baseSym, bssSyms}
	} else {
		s := alHead(locals)
		if (!alTruthy(xaObjBssSecP(xaObjSymSec(s)))) {
			return xaObjSplitBssLocals(alTail(locals), alCons(s, nonBss), baseSym, bssSyms)
		} else {
			nm := xaObjSymName(s)
			if (alEqual(nm, "xa_bss_base") && (xaObjSymOff(s) == 0) && (xaObjSymSize(s) == 0)) {
				return xaObjSplitBssLocals(alTail(locals), nonBss, s, bssSyms)
			} else if alTruthy(xaObjRtBssPrunableP(nm)) {
				return xaObjSplitBssLocals(alTail(locals), nonBss, baseSym, alCons(s, bssSyms))
			} else {
				return nil
			}
		}
	}
}

// Tail-recursively insert `.bss` symbol `sym` into offset-ascending list `sorted`.
// local
func xaObjBssInsert(sym any, sorted any, revPfx any) any {
	if ((sorted == nil) || (xaObjSymOff(sym) <= xaObjSymOff(alHead(sorted)))) {
		return xaRevPrepend(revPfx, alCons(sym, sorted))
	} else {
		return xaObjBssInsert(sym, alTail(sorted), alCons(alHead(sorted), revPfx))
	}
}

// Sort prunable `.bss` symbols in ascending section-offset order.
// local
func xaObjBssSort(syms any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xaObjBssSort(alTail(syms), xaObjBssInsert(alHead(syms), acc, nil))
	}
}

// Compact contiguous 16-byte-aligned runtime `.bss` symbols, dropping unreferenced tables; returns `(new-bss-sz . kept)` or `nil`.
// local
func xaObjCompactBssSyms(sorted any, bssSz any, refM any, prevEnd any, newOff any, acc any) any {
	if (sorted == nil) {
		if (prevEnd == bssSz) {
			return alCons(newOff, reverse(acc))
		} else {
			return nil
		}
	} else {
		s := alHead(sorted)
		off := xaObjSymOff(s)
		nextOff := func() any { if pairp(alTail(sorted)) { return xaObjSymOff(alHead(alTail(sorted))) }; return bssSz }()
		span := alWrap((nextOff - off))
		origSz := xaObjSymSize(s)
		if ((!(off == prevEnd)) || (span <= 0) || (!((span & 15) == 0)) || (origSz < 0) || (origSz > span)) {
			return nil
		} else if alHas(refM, xaObjSymName(s)) {
			s1 := xaAppendFast([]any{nth(0, s), nth(1, s), newOff, origSz, nth(4, s)}, xaObjBssDrop(s, 5))
			return xaObjCompactBssSyms(
				alTail(sorted),
				bssSz,
				refM,
				nextOff,
				alWrap((newOff + span)),
				alCons(s1, acc),
			)
		} else {
			return xaObjCompactBssSyms(alTail(sorted), bssSz, refM, nextOff, newOff, acc)
		}
	}
}

// Prune unreferenced standalone runtime `.bss` buffers from a `--lib` ObjBundle before ELF64, Mach-O, or PE/COFF
// emission (other objects keep the full runtime `.bss`). Fails closed (returning `bundle` unchanged) if `xa_bss_base`
// is referenced, any global lies in `.bss`, or any non-runtime `.bss` layout is present.
func xaObjPruneBssBundle(bundle any) any {
	bssSz := xaObjBBss(bundle)
	trelocs := xaObjBTrelocs(bundle)
	drelocs := xaObjBDrelocs(bundle)
	localDefs := xaObjBLocals(bundle)
	globalDefs := xaObjBGlobals(bundle)
	if ((!alTruthy(xaObjBLibP(bundle))) ||
		(!numberp(bssSz)) ||
		(bssSz <= 0) ||
		alTruthy(xaObjHasBssGlobalP(globalDefs))) {
		return bundle
	} else {
		refM := xaObjBssDrelocRefs(drelocs, xaObjBssTrelocRefs(trelocs, map[any]any{}))
		if alHas(refM, "xa_bss_base") {
			return bundle
		} else {
			sp := xaObjSplitBssLocals(localDefs, nil, nil, nil)
			if ((sp == nil) || (nth(2, sp) == nil)) {
				return bundle
			} else {
				res := xaObjCompactBssSyms(xaObjBssSort(nth(2, sp), nil), bssSz, refM, 0, 0, nil)
				if ((res == nil) || (alHead(res) == bssSz)) {
					return bundle
				} else {
					baseSym := nth(1, sp)
					bssDefs := func() any { if (baseSym == nil) { return alTail(res) }; return alCons(baseSym, alTail(res)) }()
					newLocals := xaAppendFast(nth(0, sp), bssDefs)
					tail := xaObjBssDrop(bundle, 15)
					return xaAppendFast(
						xaObjMkBundle(
							xaObjBArch(bundle),
							xaObjBOs(bundle),
							xaObjBFmt(bundle),
							xaObjBLibP(bundle),
							xaObjBLibPfx(bundle),
							xaObjBMinos(bundle),
							xaObjBSdk(bundle),
							xaObjBText(bundle),
							xaObjBData(bundle),
							alHead(res),
							trelocs,
							drelocs,
							newLocals,
							globalDefs,
							xaObjBExts(bundle),
						),
						tail,
					)
				}
			}
		}
	}
}

// Pad `xs` to length `n` with `nil` and set field `n` to `v`.
// local
func xaObjSetField(xs any, n any, v any, i any, acc any) any {
	if (i == n) {
		return xaRevPrepend(acc, alCons(v, func() any { if pairp(xs) { return alTail(xs) }; return nil }()))
	} else if (xs == nil) {
		return xaObjSetField(nil, n, v, alWrap((i + 1)), alCons(nil, acc))
	} else {
		return xaObjSetField(alTail(xs), n, v, alWrap((i + 1)), alCons(alHead(xs), acc))
	}
}

// Mark a compiler-lowered ObjBundle (field 18 = `'ro-split-ok`) as obeying Alien's whole-bundle `.data` layout contract.
func xaObjMarkRoOk(b any) any {
	return xaObjSetField(b, 18, alSym("ro-split-ok"), 0, nil)
}

// Sum exact x86-64 `.data` payload bytes up to an explicit label/align terminator (op 0/50/51); unknown opcodes fail closed to 0.
// local
func xaObjX64DataPayloadSz(insts any, acc any) any {
	if (insts == nil) {
		return acc
	} else if (!pairp(alHead(insts))) {
		return 0
	} else {
		ins := alHead(insts)
		__xar_case_k := alHead(ins)
		switch __xar_case_k {
		case 0, 50, 51:
			return acc
		case 46, 47:
			return xaObjX64DataPayloadSz(alTail(insts), alWrap((acc + 8)))
		case 48:
			return xaObjX64DataPayloadSz(alTail(insts), alWrap((acc + alLen(nth(1, ins)))))
		case 49:
			n := nth(1, ins)
			if (numberp(n) && (!f64p(n)) && (n >= 0)) {
				return xaObjX64DataPayloadSz(alTail(insts), alWrap((acc + n)))
			} else {
				return 0
			}
		default:
			return 0
		}
	}
}

// Emit `(nm 'data off sz 'obj)` for alias group `grp` (dot labels keep size 0).
// local
func xaObjX64FlushDgrp(grp any, psz any, acc any) any {
	if (grp == nil) {
		return acc
	} else {
		nm := alHead(alHead(grp))
		off := alTail(alHead(grp))
		return xaObjX64FlushDgrp(
			alTail(grp),
			psz,
			alCons([]any{
				nm,
				alSym("data"),
				off,
				func() any { if alTruthy(xaObjDotLblP(nm)) { return 0 }; return psz }(),
				alSym("obj"),
			}, acc),
		)
	}
}

// Derive exact x86-64 `.data` symbol definitions and producer-emitted payload extents directly from normalized `ndata`.
func xaObjX64DataDefs(insts any, dataM any, grp any, acc any) any {
	if (insts == nil) {
		return reverse(func() any { if (grp == nil) { return acc }; return xaObjX64FlushDgrp(reverse(grp), 0, acc) }())
	} else {
		ins := alHead(insts)
		if (pairp(ins) && (alHead(ins) == 0)) {
			nm := nth(1, ins)
			if (!stringp(nm)) {
				return xaObjX64DataDefs(alTail(insts), dataM, grp, acc)
			} else {
				off := alGet(dataM, nm)
				if (!numberp(off)) {
					panic(alCat("undef ", nm))
				} else {
					return xaObjX64DataDefs(alTail(insts), dataM, alCons(alCons(nm, off), grp), acc)
				}
			}
		} else if (grp == nil) {
			return xaObjX64DataDefs(alTail(insts), dataM, nil, acc)
		} else {
			return xaObjX64DataDefs(
				alTail(insts),
				dataM,
				nil,
				xaObjX64FlushDgrp(reverse(grp), xaObjX64DataPayloadSz(insts, 0), acc),
			)
		}
	}
}

// Strict allowlist of proven-immutable AIR-RT `(data name "raw" byte-list)` constant tables (mutable/unlisted fail closed to `.data`).
func xaAirRawDataRoP(nm any) any {
	return (stringp(nm) &&
		(alEqual(nm, "rt_d_aes_rcon") ||
			alEqual(nm, "rt_d_bit32") ||
			alEqual(nm, "rt_d_blake2b_iv") ||
			alEqual(nm, "rt_d_byte_strs") ||
			alEqual(nm, "rt_d_crc32c_s8") ||
			alEqual(nm, "rt_d_empty_map_raw") ||
			alEqual(nm, "rt_d_f64_pow10") ||
			alEqual(nm, "rt_d_hmac_consts") ||
			alEqual(nm, "rt_d_keccak_rc") ||
			alEqual(nm, "rt_d_lut_delim") ||
			alEqual(nm, "rt_d_lut_ws") ||
			alEqual(nm, "rt_d_mask8_idx") ||
			alEqual(nm, "rt_d_mldsa_zeta") ||
			alEqual(nm, "rt_d_mlkem_zeta") ||
			alEqual(nm, "rt_d_pow10_16") ||
			alEqual(nm, "rt_d_pq_mul_zeta") ||
			alEqual(nm, "rt_d_pq_ntt_aux") ||
			alEqual(nm, "rt_d_ryu_binv") ||
			alEqual(nm, "rt_d_ryu_bsp") ||
			alEqual(nm, "rt_d_ryu_cinv") ||
			alEqual(nm, "rt_d_ryu_csp") ||
			alEqual(nm, "rt_d_ryu_p5") ||
			alEqual(nm, "rt_d_ryu_pow10_u64") ||
			alEqual(nm, "rt_d_sha1_iv") ||
			alEqual(nm, "rt_d_sha384_iv") ||
			alEqual(nm, "rt_d_sha512_iv") ||
			alEqual(nm, "rt_d_sha512_k") ||
			alEqual(nm, "rt_d_sha_h0") ||
			alEqual(nm, "rt_d_sha_k") ||
			alEqual(nm, "rt_d_sha_k64") ||
			alEqual(nm, "rt_d_simd_atom_k") ||
			alEqual(nm, "rt_d_simd_delim") ||
			alEqual(nm, "rt_d_simd_hmask") ||
			alEqual(nm, "rt_d_simd_html") ||
			alEqual(nm, "rt_d_simd_ws") ||
			alEqual(nm, "rt_d_w1f_crc32_ieee_s8") ||
			alEqual(nm, "rt_d_w1f_crc32_ieee_t0") ||
			alEqual(nm, "rt_d_w1f_crc32c_tab") ||
			alEqual(nm, "rt_d_w1n_i100_strs") ||
			alEqual(nm, "rt_d_w1n_p5div") ||
			alEqual(nm, "rt_d_w1n_ryu_hot_inv") ||
			alEqual(nm, "rt_d_w1n_ryu_hot_pos") ||
			alEqual(nm, "rt_d_w1r5_qrecip") ||
			alEqual(nm, "rt_d_w1s_pl_delim") ||
			alEqual(nm, "rt_d_w2p_lc256") ||
			alEqual(nm, "rt_d_w2p_mask8") ||
			alEqual(nm, "rt_d_w2p_nsec_lbl_c") ||
			alEqual(nm, "rt_d_w2p_nsec_lbl_s") ||
			alEqual(nm, "rt_d_w2p_nsec_magic") ||
			alEqual(nm, "acr_d_down_error") ||
			alEqual(nm, "acr_d_down_normal") ||
			alEqual(nm, "acr_d_node_lbl_c") ||
			alEqual(nm, "acr_d_node_lbl_s") ||
			alEqual(nm, "acr_d_node_magic") ||
			alEqual(nm, "acr_d_probe_bytes")))
}

// True when a symbol/reloc section tag denotes `.rodata`.
func xaObjRodataSecP(sec any) any {
	return (alEq(sec, alSym("rodata")) || alEqual(sec, "rodata"))
}

// Strict read-only symbol classifier: 0 (mutable/unlisted), 1 (1B), 2 (preserve align), 8 (8B), or 16 (16B).
// local
func xaObjRoSymCls(nm any) any {
	if (!stringp(nm)) {
		return 0
	} else {
		n := alLen(nm)
		if (((n >= 6) &&
				(alTruthy(stringEqAt(nm, 0, "xsymp_")) ||
					alTruthy(stringEqAt(nm, 0, "xsymn_")) ||
					alTruthy(stringEqAt(nm, 0, "xbign_")) ||
					alTruthy(stringEqAt(nm, 0, "rt_js_")))) ||
			((n >= 4) && alTruthy(stringEqAt(nm, 0, "xen_"))) ||
			((n >= 7) && alTruthy(stringEqAt(nm, 0, "m4b_fl_"))) ||
			((n >= 8) &&
				(alTruthy(stringEqAt(nm, 0, "m4b_str_")) ||
					alTruthy(stringEqAt(nm, 0, "m4b_env_")) ||
					alTruthy(stringEqAt(nm, 0, "a64_str_")))) ||
			((n >= 9) && alTruthy(stringEqAt(nm, 0, "m4b_cstr_")))) {
			return 1
		} else if (((n >= 10) && alTruthy(stringEqAt(nm, 0, "m4b_shani_"))) ||
			(alEqual(nm, "a64_sha256_k64") ||
				alEqual(nm, "Lr5pf_shuf") ||
				alEqual(nm, "Lr5v_lpf_consts") ||
				alEqual(nm, "Lr5vf_fl16") ||
				alEqual(nm, "Lr5v_ntu_tab"))) {
			return 16
		} else if (((n >= 5) && alTruthy(stringEqAt(nm, 0, "xstr_"))) ||
			((n >= 8) &&
				(alTruthy(stringEqAt(nm, 0, "xbx_dfk_")) ||
					alTruthy(stringEqAt(nm, 0, "xba_dfk_")) ||
					alTruthy(stringEqAt(nm, 0, "m4b_msg_")))) ||
			((n >= 9) &&
				(alTruthy(stringEqAt(nm, 0, "xbx_df64_")) ||
					alTruthy(stringEqAt(nm, 0, "xba_df64_")) ||
					alTruthy(stringEqAt(nm, 0, "xbx_vb16_")))) ||
			((n >= 10) && alTruthy(stringEqAt(nm, 0, "a64_d_msg_"))) ||
			alEqual(nm, "rt_str_empty")) {
			return 8
		} else if ((n >= 7) && (alTruthy(stringEqAt(nm, 0, "xbx_dr_")) || alTruthy(stringEqAt(nm, 0, "xba_dr_")))) {
			return 2
		} else {
			return 0
		}
	}
}

// Maximum required alignment across all alias symbols sharing a `.rodata` span at `orig-off`.
// local
func xaObjRoSpanAlign(nms any, origOff any, cur any) any {
	if (nms == nil) {
		return cur
	} else {
		oa := func() any {
			if ((origOff & 15) == 0) {
				return 16
			} else if ((origOff & 7) == 0) {
				return 8
			} else if ((origOff & 3) == 0) {
				return 4
			} else if ((origOff & 1) == 0) {
				return 2
			} else {
				return 1
			}
		}()
		c := xaObjRoSymCls(alHead(nms))
		a := func() any {
			if (c == 1) {
				return 1
			} else if (c == 16) {
				return 16
			} else if (c == 8) {
				if (oa > 8) {
					return oa
				} else {
					return 8
				}
			} else {
				return oa
			}
		}()
		return xaObjRoSpanAlign(alTail(nms), origOff, func() any { if (a > cur) { return a }; return cur }())
	}
}

// Scan local-defs for `'data` offset groups `off -> (non-ro-p . names)`, `sym-off-m`, max declared end `sz-end-m`, and `end-p`.
// local
func xaObjRoScanLocals(defs any, dataSz any, offM any, symOffM any, szEndM any, offs any, anyRo any, endP any) any {
	if (defs == nil) {
		if alTruthy(anyRo) {
			return []any{offM, symOffM, szEndM, offs, endP}
		} else {
			return nil
		}
	} else {
		d := alHead(defs)
		nm := xaObjSymName(d)
		sec := xaObjSymSec(d)
		off := xaObjSymOff(d)
		sz := xaObjSymSize(d)
		if alTruthy(xaObjRodataSecP(sec)) {
			return nil
		} else if (!(alEq(sec, alSym("data")) || alEqual(sec, "data"))) {
			return xaObjRoScanLocals(alTail(defs), dataSz, offM, symOffM, szEndM, offs, anyRo, endP)
		} else if ((!stringp(nm)) ||
			(!numberp(off)) ||
			f64p(off) ||
			(!numberp(sz)) ||
			f64p(sz) ||
			(off < 0) ||
			(off > dataSz) ||
			(sz < 0) ||
			((off + sz) > dataSz)) {
			return nil
		} else if (alHas(symOffM, nm) && (!(alGet(symOffM, nm) == off))) {
			return nil
		} else if (off == dataSz) {
			return xaObjRoScanLocals(
				alTail(defs),
				dataSz,
				offM,
				alPut(symOffM, nm, off),
				szEndM,
				offs,
				anyRo,
				true,
			)
		} else {
			roP := ((xaObjRoSymCls(nm) > 0) && (sz > 0))
			prev := alGet(offM, off)
			nonRo := alOr(
				(!alTruthy(roP)),
				func() any {
					return alAnd(pairp(prev), func() any { return alHead(prev) })
				},
			)
			nms := alCons(nm, func() any { if pairp(prev) { return alTail(prev) }; return nil }())
			offs1 := func() any { if pairp(prev) { return offs }; return alCons(off, offs) }()
			pe := alGet(szEndM, off)
			ee := func() any { if (sz > 0) { return alWrap((off + sz)) }; return 0 }()
			se1 := func() any { if ((ee > 0) && ((pe == nil) || (ee > pe))) { return alPut(szEndM, off, ee) }; return szEndM }()
			return xaObjRoScanLocals(
				alTail(defs),
				dataSz,
				alPut(offM, off, alCons(nonRo, nms)),
				alPut(symOffM, nm, off),
				se1,
				offs1,
				alOr(anyRo, func() any { return roP }),
				endP,
			)
		}
	}
}

// Pin `'data` global-defs and index global names into `rng-m` for boundary-range pinning.
// local
func xaObjRoScanGlobals(gdefs any, dataSz any, offM any, offs any, endP any, rngM any) any {
	if (gdefs == nil) {
		return []any{offM, offs, endP, rngM}
	} else {
		d := alHead(gdefs)
		nm := xaObjSymName(d)
		sec := xaObjSymSec(d)
		off := xaObjSymOff(d)
		sz := xaObjSymSize(d)
		if alTruthy(xaObjRodataSecP(sec)) {
			return nil
		} else if (!(alEq(sec, alSym("data")) || alEqual(sec, "data"))) {
			return xaObjRoScanGlobals(alTail(gdefs), dataSz, offM, offs, endP, rngM)
		} else if ((!stringp(nm)) ||
			(!numberp(off)) ||
			f64p(off) ||
			(!numberp(sz)) ||
			f64p(sz) ||
			(off < 0) ||
			(off > dataSz) ||
			(sz < 0) ||
			((off + sz) > dataSz)) {
			return nil
		} else if (alHas(rngM, nm) && (!(alGet(rngM, nm) == off))) {
			return nil
		} else if (off == dataSz) {
			return xaObjRoScanGlobals(alTail(gdefs), dataSz, offM, offs, true, alPut(rngM, nm, off))
		} else {
			prev := alGet(offM, off)
			nms := func() any { if pairp(prev) { return alTail(prev) }; return nil }()
			return xaObjRoScanGlobals(
				alTail(gdefs),
				dataSz,
				alPut(offM, off, alCons(true, nms)),
				func() any { if pairp(prev) { return offs }; return alCons(off, offs) }(),
				endP,
				alPut(rngM, nm, off),
			)
		}
	}
}

// Build contiguous spans `#(off nxt ro-ok names)` over `[0, data-sz)` requiring certified `de > off`; unlabeled `[de, nxt)` stays in `.data`.
// local
func xaObjRoBuildSpans(offs any, dataSz any, offM any, szEndM any, endM any, acc any) any {
	if (offs == nil) {
		return alCons(reverse(acc), endM)
	} else {
		off := alHead(offs)
		nxt := func() any { if pairp(alTail(offs)) { return alHead(alTail(offs)) }; return dataSz }()
		grp := alGet(offM, off)
		ro0 := (pairp(grp) && (!alTruthy(alHead(grp))) && pairp(alTail(grp)))
		nms := func() any { if pairp(grp) { return alTail(grp) }; return nil }()
		de := func() any { if alTruthy(ro0) { return alGet(szEndM, off) }; return nil }()
		hasExt := (numberp(de) && (de > off))
		if (alTruthy(ro0) && alTruthy(hasExt) && (de < nxt)) {
			return xaObjRoBuildSpans(
				alTail(offs),
				dataSz,
				offM,
				szEndM,
				alPut(alPut(endM, off, de), de, nxt),
				alCons([]any{de, nxt, nil, nil}, alCons([]any{off, de, true, nms}, acc)),
			)
		} else {
			return xaObjRoBuildSpans(
				alTail(offs),
				dataSz,
				offM,
				szEndM,
				alPut(endM, off, nxt),
				alCons([]any{off, nxt, alAnd(ro0, func() any { return hasExt }), nms}, acc),
			)
		}
	}
}

// Collect sorted ascending `.data` reloc site offsets with bounds check, or `'bad`.
// local
func xaObjRoDrelOffs(drelocs any, dataSz any, acc any) any {
	if (drelocs == nil) {
		return xaObjElfSortInts(acc)
	} else {
		off := xaObjDrOff(alHead(drelocs))
		if ((!numberp(off)) || f64p(off) || (off < 0) || ((off + 8) > dataSz)) {
			return alSym("bad")
		} else {
			return xaObjRoDrelOffs(alTail(drelocs), dataSz, alCons(off, acc))
		}
	}
}

// Collect pinned `[off, off + sz)` intervals for `'data` symbols spanning past `nxt`.
// local
func xaObjRoPinSyms(defs any, endM any, dataSz any, pins any) any {
	if (defs == nil) {
		return pins
	} else {
		d := alHead(defs)
		sec := xaObjSymSec(d)
		if (!(alEq(sec, alSym("data")) || alEqual(sec, "data"))) {
			return xaObjRoPinSyms(alTail(defs), endM, dataSz, pins)
		} else {
			off := xaObjSymOff(d)
			sz := xaObjSymSize(d)
			nxt := func() any { if (off < dataSz) { return alGet(endM, off) }; return dataSz }()
			return xaObjRoPinSyms(
				alTail(defs),
				endM,
				dataSz,
				func() any { if ((sz > 0) && (alWrap((off + sz)) > nxt)) { return alCons(alCons(off, alWrap((off + sz))), pins) }; return pins }(),
			)
		}
	}
}

// Pin `[start, end)` for one strict `(s1 s2 e1 e2)` boundary marker pair in `rng-m`; fails closed on unmatched side.
// local
func xaObjRoPinOne(s1 any, s2 any, e1 any, e2 any, rngM any, pins any) any {
	if alEq(pins, alSym("bad")) {
		return alSym("bad")
	} else {
		hs1 := alHas(rngM, s1)
		hs2 := (stringp(s2) && alHas(rngM, s2))
		hs := alOr(hs1, func() any { return hs2 })
		he1 := alHas(rngM, e1)
		he2 := (stringp(e2) && alHas(rngM, e2))
		he := alOr(he1, func() any { return he2 })
		if ((!alTruthy(hs)) && (!alTruthy(he))) {
			return pins
		} else if ((!alTruthy(hs)) || (!alTruthy(he))) {
			return alSym("bad")
		} else {
			os1 := func() any { if alTruthy(hs1) { return alGet(rngM, s1) }; return nil }()
			os2 := func() any { if alTruthy(hs2) { return alGet(rngM, s2) }; return nil }()
			so := func() any {
				if (alTruthy(hs1) && alTruthy(hs2)) {
					if (os1 < os2) {
						return os1
					} else {
						return os2
					}
				} else if alTruthy(hs1) {
					return os1
				} else {
					return os2
				}
			}()
			oe1 := func() any { if alTruthy(he1) { return alGet(rngM, e1) }; return nil }()
			oe2 := func() any { if alTruthy(he2) { return alGet(rngM, e2) }; return nil }()
			eo := func() any {
				if (alTruthy(he1) && alTruthy(he2)) {
					if (oe1 > oe2) {
						return oe1
					} else {
						return oe2
					}
				} else if alTruthy(he1) {
					return oe1
				} else {
					return oe2
				}
			}()
			if (so > eo) {
				return alSym("bad")
			} else if (so < eo) {
				return alCons(alCons(so, eo), pins)
			} else {
				return pins
			}
		}
	}
}

// Byte access width for a `.text` reloc (`+w` load, `-w` store, `1` addr-only, `0` unknown/fail-closed).
// local
func xaObjRoTrelW(r any, ts any) any {
	rk := xaObjTrKind(r)
	off := xaObjTrOff(r)
	d := func() any {
		if (alEq(rk, alSym("x64-pc32")) || alEqual(rk, "x64-pc32")) {
			return 0
		} else if (alEq(rk, alSym("a64-adrp")) ||
			alEqual(rk, "a64-adrp") ||
			alEq(rk, alSym("a64-add-lo12")) ||
			alEqual(rk, "a64-add-lo12")) {
			return 1
		} else if (alEq(rk, alSym("a64-ldst128-lo12")) || alEqual(rk, "a64-ldst128-lo12")) {
			return 16
		} else if (alEq(rk, alSym("a64-ldst64-lo12")) || alEqual(rk, "a64-ldst64-lo12")) {
			return 8
		} else if (alEq(rk, alSym("a64-ldst32-lo12")) || alEqual(rk, "a64-ldst32-lo12")) {
			return 4
		} else if (alEq(rk, alSym("a64-ldst16-lo12")) || alEqual(rk, "a64-ldst16-lo12")) {
			return 2
		} else if (alEq(rk, alSym("a64-ldst8-lo12")) || alEqual(rk, "a64-ldst8-lo12")) {
			return 9
		} else {
			return -1
		}
	}()
	if (d < 0) {
		return 0
	} else if (d == 0) {
		if ((!stringp(ts)) || (!numberp(off)) || f64p(off) || (off < 3) || (alWrap((off + 4)) > alLen(ts))) {
			return 0
		} else {
			b1 := alAt(ts, alWrap((off - 1)))
			b2 := alAt(ts, alWrap((off - 2)))
			b3 := alAt(ts, alWrap((off - 3)))
			if (!((b1 & 199) == 5)) {
				return 0
			} else if ((b2 == 141) && ((b3 == 72) || (b3 == 76))) {
				return 1
			} else if ((b2 == 139) && ((b3 == 72) || (b3 == 76))) {
				return 8
			} else if ((b2 == 137) && ((b3 == 72) || (b3 == 76))) {
				return -8
			} else if ((b2 == 111) &&
				(b3 == 15) &&
				(off >= 4) &&
				((alAt(ts, alWrap((off - 4))) == 243) ||
					((off >= 5) && (alAt(ts, alWrap((off - 4))) == 68) && (alAt(ts, alWrap((off - 5))) == 243)))) {
				return 16
			} else {
				return 0
			}
		}
	} else if (d == 1) {
		return 1
	} else {
		w := func() any { if (d == 9) { return 1 }; return d }()
		if ((!stringp(ts)) ||
			(!numberp(off)) ||
			f64p(off) ||
			(off < 0) ||
			(!((off & 3) == 0)) ||
			(alWrap((off + 4)) > alLen(ts))) {
			return 0
		} else {
			b2 := alAt(ts, alWrap((off + 2)))
			b3 := alAt(ts, alWrap((off + 3)))
			opc := alShr(b2, 6)
			if ((w == 16) && (b3 == 61)) {
				if (opc == 3) {
					return 16
				} else if (opc == 2) {
					return -16
				} else {
					return 0
				}
			} else if ((w == 8) && ((b3 == 249) || (b3 == 253))) {
				if (opc == 0) {
					return -8
				} else if (opc == 1) {
					return 8
				} else {
					return 0
				}
			} else if ((w == 4) && ((b3 == 185) || (b3 == 189))) {
				if (opc == 0) {
					return -4
				} else if ((opc == 1) || ((b3 == 185) && (opc == 2))) {
					return 4
				} else {
					return 0
				}
			} else if ((w == 2) && ((b3 == 121) || (b3 == 125))) {
				if (opc == 0) {
					return -2
				} else if ((opc == 1) || ((b3 == 121) && (opc >= 2))) {
					return 2
				} else {
					return 0
				}
			} else if ((w == 1) && ((b3 == 57) || (b3 == 61))) {
				if (opc == 0) {
					return -1
				} else if ((opc == 1) || ((b3 == 57) && (opc >= 2))) {
					return 1
				} else {
					return 0
				}
			} else {
				return 0
			}
		}
	}
}

// Collect out-of-span/write `'data` reloc pins (checking full load/store access width) and mark mod-16 offsets in `mod16-m`.
// local
func xaObjRoPinRels(rels any, isTrel any, ts any, symOffM any, endM any, dataSz any, pins any, mod16M any) any {
	if (rels == nil) {
		return alCons(pins, mod16M)
	} else {
		r := alHead(rels)
		skind := func() any { if alTruthy(isTrel) { return xaObjTrSkind(r) }; return xaObjDrSkind(r) }()
		if (!(alEq(skind, alSym("data")) || alEqual(skind, "data"))) {
			return xaObjRoPinRels(alTail(rels), isTrel, ts, symOffM, endM, dataSz, pins, mod16M)
		} else {
			sname := func() any { if alTruthy(isTrel) { return xaObjTrSname(r) }; return xaObjDrSname(r) }()
			add := func() any { if alTruthy(isTrel) { return xaObjTrAddend(r) }; return xaObjDrAddend(r) }()
			soff := alGet(symOffM, sname)
			rawW := func() any { if alTruthy(isTrel) { return xaObjRoTrelW(r, ts) }; return 1 }()
			if ((soff == nil) ||
				(rawW == 0) ||
				(!numberp(add)) ||
				f64p(add) ||
				(add < -2147483648) ||
				(add > 2147483647)) {
				return alSym("bad")
			} else {
				send := func() any { if (soff < dataSz) { return alGet(endM, soff) }; return dataSz }()
				slen := alWrap((send - soff))
				wrP := (rawW < 0)
				accW := func() any { if alTruthy(wrP) { return alWrap((0 - rawW)) }; return rawW }()
				m1 := func() any { if ((!(add == 0)) || ((!alTruthy(wrP)) && (accW > 1))) { return alPut(mod16M, soff, true) }; return mod16M }()
				if ((!alTruthy(wrP)) &&
					(((add == 0) && (accW == 1)) || ((add >= 0) && (alWrap((add + accW)) <= slen)))) {
					return xaObjRoPinRels(alTail(rels), isTrel, ts, symOffM, endM, dataSz, pins, m1)
				} else {
					tgt := alWrap((soff + add))
					lo0 := func() any { if (tgt < soff) { return tgt }; return soff }()
					lo := func() any { if (lo0 < 0) { return 0 }; return lo0 }()
					hi0 := alWrap((tgt + accW))
					hi1 := func() any { if (hi0 > send) { return hi0 }; return send }()
					hi := func() any { if (hi1 > dataSz) { return dataSz }; return hi1 }()
					return xaObjRoPinRels(
						alTail(rels),
						isTrel,
						ts,
						symOffM,
						endM,
						dataSz,
						func() any { if (lo < hi) { return alCons(alCons(lo, hi), pins) }; return pins }(),
						m1,
					)
				}
			}
		}
	}
}

// Merge two ascending `(lo . hi)` pin interval lists.
// local
func xaObjRoMergePins(a any, b any, acc any) any {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if (alHead(alHead(a)) <= alHead(alHead(b))) {
		return xaObjRoMergePins(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaObjRoMergePins(a, alTail(b), alCons(alHead(b), acc))
	}
}

// Pairwise merge pass over sorted `(lo . hi)` pin interval runs.
// local
func xaObjRoMergePinRuns(runs any, acc any) any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaObjRoMergePinRuns(
			alTail(alTail(runs)),
			alCons(xaObjRoMergePins(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Bottom-up O(P log P) merge sort of `(lo . hi)` pin intervals ascending by `lo`.
// local
func xaObjRoSortPins(runs any) any {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaObjRoSortPins(xaObjRoMergePinRuns(runs, nil))
	}
}

// True when `nms` contains any `xsymp_` (or `xsymn_` when `pfx-only` is nil) packed symbol-table label.
// local
func xaObjRoSymrunNmsP(nms any, pfxOnly any) any {
	if (nms == nil) {
		return nil
	} else if (stringp(alHead(nms)) &&
		(alLen(alHead(nms)) >= 6) &&
		alTruthy(stringEqAt(alHead(nms), 0, "xsymp_"))) {
		return true
	} else if ((!alTruthy(pfxOnly)) &&
		stringp(alHead(nms)) &&
		(alLen(alHead(nms)) >= 6) &&
		alTruthy(stringEqAt(alHead(nms), 0, "xsymn_"))) {
		return true
	} else {
		return xaObjRoSymrunNmsP(alTail(nms), pfxOnly)
	}
}

// Find `[lo, hi)` bounding the packed `xsymp_*..xsymn_*` run when `xsymp_` is present (`nil` otherwise).
// local
func xaObjRoSymrunBounds(spans any, hasP any, lo any, hi any) any {
	if (spans == nil) {
		if (alTruthy(hasP) && (lo >= 0) && (lo < hi)) {
			return alCons(lo, hi)
		} else {
			return nil
		}
	} else {
		sp := alHead(spans)
		off := alAt(sp, 0)
		nxt := alAt(sp, 1)
		nms := alAt(sp, 3)
		isP := xaObjRoSymrunNmsP(nms, true)
		isS := alOr(isP, func() any { return xaObjRoSymrunNmsP(nms, nil) })
		return xaObjRoSymrunBounds(
			alTail(spans),
			alOr(hasP, func() any { return isP }),
			func() any { if (alTruthy(isS) && ((lo < 0) || (off < lo))) { return off }; return lo }(),
			func() any { if (alTruthy(isS) && (nxt > hi)) { return nxt }; return hi }(),
		)
	}
}

// True when every span intersecting `[lo, hi)` moves atomically to `.rodata` with 0 inter-span alignment padding.
// local
func xaObjRoSymrunOkP(spans any, lo any, hi any, droffs any, pins any, pinHi any, mod16M any, firstP any) any {
	if (spans == nil) {
		return true
	} else {
		sp := alHead(spans)
		off := alAt(sp, 0)
		nxt := alAt(sp, 1)
		ro0 := alAt(sp, 2)
		nms := alAt(sp, 3)
		dr1 := xaObjRoAdvDroffs(droffs, off)
		ap := xaObjRoAdvPins(pins, nxt, pinHi)
		pins1 := alHead(ap)
		pinHi1 := alTail(ap)
		if (nxt <= lo) {
			return xaObjRoSymrunOkP(alTail(spans), lo, hi, dr1, pins1, pinHi1, mod16M, firstP)
		} else if (off >= hi) {
			return true
		} else if (alTruthy(ro0) &&
			(!(pairp(dr1) && (alHead(dr1) < nxt))) &&
			(!(pinHi1 > off)) &&
			(alTruthy(firstP) || ((!(alHas(mod16M, off))) && (xaObjRoSpanAlign(nms, off, 1) == 1)))) {
			return xaObjRoSymrunOkP(alTail(spans), lo, hi, dr1, pins1, pinHi1, mod16M, nil)
		} else {
			return nil
		}
	}
}

// Advance sorted ascending `(lo . hi)` pin intervals with `lo < nxt`, updating running `pin-hi`.
// local
func xaObjRoAdvPins(pins any, nxt any, pinHi any) any {
	if (pairp(pins) && (alHead(alHead(pins)) < nxt)) {
		hi := alTail(alHead(pins))
		return xaObjRoAdvPins(alTail(pins), nxt, func() any { if (hi > pinHi) { return hi }; return pinHi }())
	} else {
		return alCons(pins, pinHi)
	}
}

// Advance sorted ascending `.data` relocation site offsets past entries ending at or before `off`.
// local
func xaObjRoAdvDroffs(droffs any, off any) any {
	if (pairp(droffs) && (alWrap((alHead(droffs) + 8)) <= off)) {
		return xaObjRoAdvDroffs(alTail(droffs), off)
	} else {
		return droffs
	}
}

// Partition spans into `.rodata` and `.data` chunks in one O(N + R + P) sweep with mod-16 congruence & required alignment.
// local
func xaObjRoPartition(spans any, dataStr any, droffs any, pins any, pinHi any, mod16M any, roPos any, daPos any, roCh any, daCh any, movedM any, keptM any, keptIvs any, endP any, dataSz any) any {
	if (spans == nil) {
		endPad := func() any { if alTruthy(endP) { return (alWrap((alWrap(((dataSz & 15) - (daPos & 15))) + 16)) & 15) }; return 0 }()
		daCh1 := func() any { if (endPad > 0) { return alCons(xaObjElfZerosStr(endPad), daCh) }; return daCh }()
		return []any{
			func() any { if (roCh == nil) { return "" }; return bytesConcat(reverse(roCh)) }(),
			func() any { if (daCh1 == nil) { return "" }; return bytesConcat(reverse(daCh1)) }(),
			alWrap((daPos + endPad)),
			movedM,
			keptM,
			alApply(vec, reverse(keptIvs)),
		}
	} else {
		sp := alHead(spans)
		off := alAt(sp, 0)
		nxt := alAt(sp, 1)
		ro0 := alAt(sp, 2)
		nms := alAt(sp, 3)
		dr1 := xaObjRoAdvDroffs(droffs, off)
		ap := xaObjRoAdvPins(pins, nxt, pinHi)
		pins1 := alHead(ap)
		pinHi1 := alTail(ap)
		slen := alWrap((nxt - off))
		slice := alSub(dataStr, off, nxt)
		moveP := alAnd(ro0, func() any { return ((!(pairp(dr1) && (alHead(dr1) < nxt))) && (!(pinHi1 > off))) })
		if alTruthy(moveP) {
			roAl := func() any { if alHas(mod16M, off) { return alWrap((roPos + (alWrap((alWrap(((off & 15) - (roPos & 15))) + 16)) & 15))) }; return xaObjElfAlign(roPos, xaObjRoSpanAlign(nms, off, 1)) }()
			pad := alWrap((roAl - roPos))
			ch1 := func() any { if (pad > 0) { return alCons(slice, alCons(xaObjElfZerosStr(pad), roCh)) }; return alCons(slice, roCh) }()
			return xaObjRoPartition(
				alTail(spans),
				dataStr,
				dr1,
				pins1,
				pinHi1,
				mod16M,
				alWrap((roAl + slen)),
				daPos,
				ch1,
				daCh,
				alPut(movedM, off, roAl),
				keptM,
				keptIvs,
				endP,
				dataSz,
			)
		} else {
			pad := (alWrap((alWrap(((off & 15) - (daPos & 15))) + 16)) & 15)
			daAl := alWrap((daPos + pad))
			ch1 := func() any { if (pad > 0) { return alCons(slice, alCons(xaObjElfZerosStr(pad), daCh)) }; return alCons(slice, daCh) }()
			return xaObjRoPartition(
				alTail(spans),
				dataStr,
				dr1,
				pins1,
				pinHi1,
				mod16M,
				roPos,
				alWrap((daAl + slen)),
				roCh,
				ch1,
				movedM,
				alPut(keptM, off, daAl),
				alCons([]any{off, nxt, daAl}, keptIvs),
				endP,
				dataSz,
			)
		}
	}
}

// Rewrite `'data` symbol definitions to `'rodata` or remapped `'data` offsets and collect moved symbol names.
// local
func xaObjRoRemapSyms(defs any, dataSz any, daSz any, movedM any, keptM any, roSet any, acc any) any {
	if (defs == nil) {
		return alCons(reverse(acc), roSet)
	} else {
		d := alHead(defs)
		sec := xaObjSymSec(d)
		if (!(alEq(sec, alSym("data")) || alEqual(sec, "data"))) {
			return xaObjRoRemapSyms(alTail(defs), dataSz, daSz, movedM, keptM, roSet, alCons(d, acc))
		} else {
			nm := xaObjSymName(d)
			off := xaObjSymOff(d)
			sz := xaObjSymSize(d)
			tail := xaObjBssDrop(d, 4)
			if (off == dataSz) {
				return xaObjRoRemapSyms(
					alTail(defs),
					dataSz,
					daSz,
					movedM,
					keptM,
					roSet,
					alCons(alCons(nm, alCons(alSym("data"), alCons(daSz, alCons(0, tail)))), acc),
				)
			} else if alHas(movedM, off) {
				return xaObjRoRemapSyms(
					alTail(defs),
					dataSz,
					daSz,
					movedM,
					keptM,
					alPut(roSet, nm, true),
					alCons(alCons(nm, alCons(alSym("rodata"), alCons(alGet(movedM, off), alCons(sz, tail)))), acc),
				)
			} else {
				return xaObjRoRemapSyms(
					alTail(defs),
					dataSz,
					daSz,
					movedM,
					keptM,
					roSet,
					alCons(alCons(nm, alCons(alSym("data"), alCons(alGet(keptM, off), alCons(sz, tail)))), acc),
				)
			}
		}
	}
}

// Rewrite `.text` relocation section kinds from `'data` -> `'rodata` for moved targets.
// local
func xaObjRoRemapTrels(trels any, roSet any, acc any) any {
	if (trels == nil) {
		return reverse(acc)
	} else {
		r := alHead(trels)
		skind := xaObjTrSkind(r)
		sname := xaObjTrSname(r)
		return xaObjRoRemapTrels(
			alTail(trels),
			roSet,
			alCons(func() any {
				if ((alEq(skind, alSym("data")) || alEqual(skind, "data")) && alHas(roSet, sname)) {
					return xaObjMkTreloc(
						xaObjTrOff(r),
						xaObjTrKind(r),
						alSym("rodata"),
						sname,
						xaObjTrAddend(r),
						xaObjTrNextoff(r),
					)
				} else {
					return r
				}
			}(), acc),
		)
	}
}

// Binary search `kept-ivs` (`#(orig-off orig-nxt new-da-off)`) for the kept `.data` span containing `off`.
// local
func xaObjRoFindIv(ivs any, off any, lo any, hi any) any {
	if (lo > hi) {
		panic(alCat("ro-split: unmapped drel ", alStr(off)))
	} else {
		mid := alShr(alWrap((lo + hi)), 1)
		iv := alAt(ivs, mid)
		if (off < alAt(iv, 0)) {
			return xaObjRoFindIv(ivs, off, lo, alWrap((mid - 1)))
		} else if (off >= alAt(iv, 1)) {
			return xaObjRoFindIv(ivs, off, alWrap((mid + 1)), hi)
		} else {
			return iv
		}
	}
}

// Remap `.data` relocation site offsets into compacted `.data` and update moved target `skind` to `'rodata`.
// local
func xaObjRoRemapDrels(drels any, keptIvs any, nIvs any, roSet any, acc any) any {
	if (drels == nil) {
		return reverse(acc)
	} else {
		r := alHead(drels)
		off := xaObjDrOff(r)
		iv := xaObjRoFindIv(keptIvs, off, 0, alWrap((nIvs - 1)))
		noff := alWrap((alAt(iv, 2) + alWrap((off - alAt(iv, 0)))))
		skind := xaObjDrSkind(r)
		sname := xaObjDrSname(r)
		nskind := func() any { if ((alEq(skind, alSym("data")) || alEqual(skind, "data")) && alHas(roSet, sname)) { return alSym("rodata") }; return skind }()
		return xaObjRoRemapDrels(
			alTail(drels),
			keptIvs,
			nIvs,
			roSet,
			alCons(xaObjMkDreloc(noff, nskind, sname, xaObjDrAddend(r)), acc),
		)
	}
}

// Partition provably immutable, relocation-free static data into `(rodata-str . new-bundle)` for ELF64/Mach-O64/PE-COFF
// in O(N log N + D log K + P log P); one-shot pass requiring whole-bundle `'ro-split-ok` (field 18) from trusted lowering.
func xaObjSplitRodataBundle(bundle any) any {
	dataStr := xaObjElfPayloadStr(xaObjBData(bundle))
	dataSz := alLen(dataStr)
	if ((dataSz <= 0) || (!((xaListLen(bundle) > 18) && alEq(nth(18, bundle), alSym("ro-split-ok"))))) {
		return alCons("", bundle)
	} else {
		locals := xaObjBLocals(bundle)
		globals := xaObjBGlobals(bundle)
		trelocs := xaObjBTrelocs(bundle)
		drelocs := xaObjBDrelocs(bundle)
		sc := xaObjRoScanLocals(locals, dataSz, map[any]any{}, map[any]any{}, map[any]any{}, nil, nil, nil)
		if (sc == nil) {
			return alCons("", bundle)
		} else {
			gc := xaObjRoScanGlobals(globals, dataSz, nth(0, sc), nth(3, sc), nth(4, sc), nth(1, sc))
			if (gc == nil) {
				return alCons("", bundle)
			} else {
				offs0 := xaObjElfSortInts(nth(1, gc))
				offs := func() any { if (pairp(offs0) && (alHead(offs0) > 0)) { return alCons(0, offs0) }; return offs0 }()
				spRes := xaObjRoBuildSpans(offs, dataSz, nth(0, gc), nth(2, sc), map[any]any{}, nil)
				spans := alHead(spRes)
				endM := alTail(spRes)
				droffs := xaObjRoDrelOffs(drelocs, dataSz, nil)
				symOffM := nth(1, sc)
				p0 := func() any {
					if alEq(droffs, alSym("bad")) {
						return alSym("bad")
					} else {
						rm := nth(3, gc)
						ps := xaObjRoPinSyms(globals, endM, dataSz, xaObjRoPinSyms(locals, endM, dataSz, nil))
						__th_1 := ps
						__th_2 := xaObjRoPinOne(
							"rt_static_roots_start",
							"a64_static_roots_start",
							"rt_static_roots_end",
							nil,
							rm,
							__th_1,
						)
						__th_3 := xaObjRoPinOne("xa_user_globals_start", nil, "xa_user_globals_end", nil, rm, __th_2)
						__th_4 := xaObjRoPinOne("xa_const_globals_start", nil, "xa_const_globals_end", nil, rm, __th_3)
						__th_5 := xaObjRoPinOne("xa_mut_globals_start", nil, "xa_mut_globals_end", nil, rm, __th_4)
						return xaObjRoPinOne("rt_cli_argc", nil, "rt_peer_lock", "rt_semi_size", rm, __th_5)
					}
				}()
				textStr := func() any { if (trelocs == nil) { return "" }; return xaObjElfPayloadStr(xaObjBText(bundle)) }()
				r1 := func() any { if alEq(p0, alSym("bad")) { return alSym("bad") }; return xaObjRoPinRels(trelocs, true, textStr, symOffM, endM, dataSz, p0, map[any]any{}) }()
				r2 := func() any { if alEq(r1, alSym("bad")) { return alSym("bad") }; return xaObjRoPinRels(drelocs, nil, "", symOffM, endM, dataSz, alHead(r1), alTail(r1)) }()
				if alEq(r2, alSym("bad")) {
					return alCons("", bundle)
				} else {
					pins0 := xaObjRoSortPins(xaObjElfSingletons(alHead(r2), nil))
					sr := xaObjRoSymrunBounds(spans, nil, -1, 0)
					pins := func() any {
						if (pairp(sr) &&
							(!(alTruthy(xaObjRoSymrunOkP(spans, alHead(sr), alTail(sr), droffs, pins0, 0, alTail(r2), true))))) {
							return xaObjRoSortPins(xaObjElfSingletons(alCons(sr, alHead(r2)), nil))
						} else {
							return pins0
						}
					}()
					pr := xaObjRoPartition(
						spans,
						dataStr,
						droffs,
						pins,
						0,
						alTail(r2),
						0,
						0,
						nil,
						nil,
						map[any]any{},
						map[any]any{},
						nil,
						nth(2, gc),
						dataSz,
					)
					roStr := nth(0, pr)
					daStr := nth(1, pr)
					if (alLen(roStr) == 0) {
						return alCons("", bundle)
					} else {
						daSz := nth(2, pr)
						movedM := nth(3, pr)
						keptM := nth(4, pr)
						keptIvs := nth(5, pr)
						lr := xaObjRoRemapSyms(locals, dataSz, daSz, movedM, keptM, map[any]any{}, nil)
						gr := xaObjRoRemapSyms(globals, dataSz, daSz, movedM, keptM, alTail(lr), nil)
						roSet := alTail(gr)
						trels1 := xaObjRoRemapTrels(trelocs, roSet, nil)
						drels1 := func() any { if (drelocs == nil) { return nil }; return xaObjRoRemapDrels(drelocs, keptIvs, alLen(keptIvs), roSet, nil) }()
						tail0 := xaObjBssDrop(bundle, 15)
						nb := xaAppendFast(
							xaObjMkBundle(
								xaObjBArch(bundle),
								xaObjBOs(bundle),
								xaObjBFmt(bundle),
								xaObjBLibP(bundle),
								xaObjBLibPfx(bundle),
								xaObjBMinos(bundle),
								xaObjBSdk(bundle),
								xaObjBText(bundle),
								daStr,
								xaObjBBss(bundle),
								trels1,
								drels1,
								alHead(lr),
								alHead(gr),
								xaObjBExts(bundle),
							),
							func() any { if pairp(tail0) { return alCons(alHead(tail0), func() any { if pairp(alTail(tail0)) { return alCons(alHead(alTail(tail0)), func() any { if pairp(alTail(alTail(tail0))) { return []any{alHead(alTail(alTail(tail0)))} }; return nil }()) }; return nil }()) }; return nil }(),
						)
						return alCons(roStr, nb)
					}
				}
			}
		}
	}
}

// Build `.shstrtab` bytes and section-name offset table for executable section `text-sec-name` (default `".text"`).
// local
func xaObjElfBuildShstr(textSecName any, roP any, leafP any) any {
	rtName := alCat(".rela", textSecName)
	oText := 1
	oData := alWrap((oText + alWrap((alLen(textSecName) + 1))))
	oBss := alWrap((oData + 6))
	oRt := alWrap((oBss + 5))
	oRd := alWrap((oRt + alWrap((alLen(rtName) + 1))))
	oSym := alWrap((oRd + 11))
	oStr := alWrap((oSym + 8))
	oShstr := alWrap((oStr + 8))
	oGnu := alWrap((oShstr + 10))
	oRo := alWrap((oGnu + 16))
	oLeaf := func() any { if alTruthy(roP) { return alWrap((oRo + 8)) }; return oRo }()
	r0 := func() any {
		__th_1 := []any{0}
		__th_2 := xaObjElfPushCstr(textSecName, __th_1)
		__th_3 := xaObjElfPushCstr(".data", __th_2)
		__th_4 := xaObjElfPushCstr(".bss", __th_3)
		__th_5 := xaObjElfPushCstr(rtName, __th_4)
		__th_6 := xaObjElfPushCstr(".rela.data", __th_5)
		__th_7 := xaObjElfPushCstr(".symtab", __th_6)
		__th_8 := xaObjElfPushCstr(".strtab", __th_7)
		__th_9 := xaObjElfPushCstr(".shstrtab", __th_8)
		return xaObjElfPushCstr(".note.GNU-stack", __th_9)
	}()
	r1 := func() any { if alTruthy(roP) { return xaObjElfPushCstr(".rodata", r0) }; return r0 }()
	r2 := func() any { if alTruthy(leafP) { return xaObjElfPushCstr(".note.alien.leaf", r1) }; return r1 }()
	shstrStr := xaObjElfBlistStrLoop(reverse(r2), nil, 0, nil)
	return []any{shstrStr, oText, oData, oBss, oRt, oRd, oSym, oStr, oShstr, oGnu, oLeaf, oRo}
}

// Extract optional tail metadata slot `(text-sec-name text-align explicit-sizes-map)` from `bundle`, defaulting to `(".text" 64 nil)`.
// local
func xaObjElfTailMeta(bundle any) any {
	tail := xaObjBssDrop(bundle, 15)
	m := func() any { if (pairp(tail) && pairp(alHead(tail))) { return alHead(tail) }; return nil }()
	sec := func() any { if (pairp(m) && stringp(nth(0, m)) && (alLen(nth(0, m)) > 0)) { return nth(0, m) }; return ".text" }()
	al := func() any { if (pairp(m) && pairp(alTail(m)) && numberp(nth(1, m)) && (nth(1, m) > 0)) { return nth(1, m) }; return 64 }()
	szm := func() any { if (pairp(m) && pairp(alTail(m)) && pairp(alTail(alTail(m)))) { return nth(2, m) }; return nil }()
	return []any{sec, al, szm}
}

// Map ELF64 section index (1, 2, 3, 4) back to its logical section name for mismatch diagnostics.
// local
func xaObjElfShndxName(shndx any) any {
	if (shndx == 1) {
		return "text"
	} else if (shndx == 2) {
		return "data"
	} else if (shndx == 3) {
		return "bss"
	} else if (shndx == 4) {
		return "rodata"
	} else {
		return alStr(shndx)
	}
}

// Single-pass local symbol indexer: validates bounds, stores `name -> (shndx . off)` in `m`, and collects code-entry func offsets.
// local
func xaObjElfIndexLocalsFast(defs any, textSz any, dataSz any, bssSz any, roSz any, m any, foffs any) any {
	if (defs == nil) {
		return alCons(m, foffs)
	} else {
		d := alHead(defs)
		nm := alHead(d)
		r1 := alTail(d)
		sec := alHead(r1)
		r2 := alTail(r1)
		off := alHead(r2)
		r3 := alTail(r2)
		sz := alHead(r3)
		kind := alHead(alTail(r3))
		shndx := xaObjElfSecShndx(sec)
		lim := func() any {
			if (shndx == 1) {
				return textSz
			} else if (shndx == 2) {
				return dataSz
			} else if (shndx == 3) {
				return bssSz
			} else {
				return roSz
			}
		}()
		if (xaObjSymNameValidP(nm) == nil) {
			panic("xa-obj-elf-emit: local symbol name must be non-empty and contain no NUL bytes")
		} else if ((shndx == 4) && (roSz <= 0)) {
			panic(alCat("xa-obj-elf-emit: rodata symbol without .rodata payload: ", nm))
		} else if ((off < 0) || (off > lim) || (sz < 0) || ((off + sz) > lim)) {
			panic(alCat("xa-obj-elf-emit: local symbol out of section bounds: ", nm))
		} else {
			foffs1 := func() any { if ((shndx == 1) && (xaObjElfSymType(kind) == 2) && (!((alLen(nm) >= 1) && (alAt(nm, 0) == 46)))) { return alCons(off, foffs) }; return foffs }()
			return xaObjElfIndexLocalsFast(
				alTail(defs),
				textSz,
				dataSz,
				bssSz,
				roSz,
				alPut(m, nm, alCons(shndx, off)),
				foffs1,
			)
		}
	}
}

// Single-pass global symbol validator: checks duplicates/bounds and collects code-entry func offsets into `foffs`.
// local
func xaObjElfCheckGlobalsFast(defs any, textSz any, dataSz any, bssSz any, roSz any, seen any, foffs any) any {
	if (defs == nil) {
		return alCons(seen, foffs)
	} else {
		d := alHead(defs)
		nm := alHead(d)
		r1 := alTail(d)
		sec := alHead(r1)
		r2 := alTail(r1)
		off := alHead(r2)
		r3 := alTail(r2)
		sz := alHead(r3)
		kind := alHead(alTail(r3))
		shndx := xaObjElfSecShndx(sec)
		lim := func() any {
			if (shndx == 1) {
				return textSz
			} else if (shndx == 2) {
				return dataSz
			} else if (shndx == 3) {
				return bssSz
			} else {
				return roSz
			}
		}()
		if (xaObjSymNameValidP(nm) == nil) {
			panic("xa-obj-elf-emit: global symbol name must be non-empty and contain no NUL bytes")
		} else if alHas(seen, nm) {
			panic(alCat("xa-obj-elf-emit: duplicate global symbol: ", nm))
		} else if ((shndx == 4) && (roSz <= 0)) {
			panic(alCat("xa-obj-elf-emit: rodata global symbol without .rodata payload: ", nm))
		} else if ((off < 0) || (off > lim) || (sz < 0) || ((off + sz) > lim)) {
			panic(alCat("xa-obj-elf-emit: global symbol out of section bounds: ", nm))
		} else {
			foffs1 := func() any { if ((shndx == 1) && (xaObjElfSymType(kind) == 2) && (!((alLen(nm) >= 1) && (alAt(nm, 0) == 46)))) { return alCons(off, foffs) }; return foffs }()
			return xaObjElfCheckGlobalsFast(
				alTail(defs),
				textSz,
				dataSz,
				bssSz,
				roSz,
				alPut(seen, nm, true),
				foffs1,
			)
		}
	}
}

// Fused single-pass defined-symbol emitter: optionally filters locals, sizes zero-size entry funcs (honoring explicit-sz-m),
// interns names into `.strtab`, and packs 24-byte `Elf64_Sym` chunks without intermediate list or state-tuple allocations.
// local
func xaObjElfEmitSymsFast(defs any, bind any, gseen any, nxt any, explicitSzM any, filterP any, om any, strOff any, sblk any, sn any, sdone any, yblk any, yn any, ydone any, cnt any, nul any) any {
	if (defs == nil) {
		return []any{cnt, om, strOff, sblk, sn, sdone, yblk, yn, ydone}
	} else {
		d := alHead(defs)
		nm := alHead(d)
		if (alTruthy(filterP) && (alHas(gseen, nm) || alTruthy(xaObjElfPrivateLblP(nm)))) {
			return xaObjElfEmitSymsFast(
				alTail(defs),
				bind,
				gseen,
				nxt,
				explicitSzM,
				filterP,
				om,
				strOff,
				sblk,
				sn,
				sdone,
				yblk,
				yn,
				ydone,
				cnt,
				nul,
			)
		} else {
			r1 := alTail(d)
			shndx := xaObjElfSecShndx(alHead(r1))
			r2 := alTail(r1)
			off := alHead(r2)
			r3 := alTail(r2)
			sz0 := alHead(r3)
			r4 := alTail(r3)
			stt := xaObjElfSymType(alHead(r4))
			dnm := func() any { if ((bind == 0) && pairp(alTail(r4))) { return alHead(alTail(r4)) }; return nm }()
			ex := func() any { if ((!(explicitSzM == nil)) && alHas(explicitSzM, nm)) { return alGet(explicitSzM, nm) }; return nil }()
			nx := func() any {
				if ((ex == nil) &&
					alEqual(sz0, 0) &&
					(stt == 2) &&
					(shndx == 1) &&
					stringp(nm) &&
					(!((alLen(nm) >= 1) && (alAt(nm, 0) == 46)))) {
					return alGet(nxt, off)
				} else {
					return nil
				}
			}()
			sz := func() any {
				if numberp(ex) {
					return ex
				} else if (numberp(nx) && (nx > off)) {
					return (nx - off)
				} else {
					return sz0
				}
			}()
			hit := alGet(om, dnm)
			stName := func() any { if (hit == nil) { return strOff }; return hit }()
			om1 := func() any { if (hit == nil) { return alPut(om, dnm, strOff) }; return om }()
			strOff1 := func() any { if (hit == nil) { return alWrap((strOff + alWrap((alLen(dnm) + 1)))) }; return strOff }()
			sflush := ((hit == nil) && (sn >= 1024))
			sdone1 := func() any { if alTruthy(sflush) { return xaObjElfCloseBlk(sblk, sdone) }; return sdone }()
			sblk0 := func() any { if alTruthy(sflush) { return nil }; return sblk }()
			sblk1 := func() any { if (hit == nil) { return alCons(nul, alCons(dnm, sblk0)) }; return sblk }()
			sn1 := func() any { if (hit == nil) { return alWrap((func() any { if alTruthy(sflush) { return 0 }; return sn }() + 2)) }; return sn }()
			yflush := (yn >= 512)
			ydone1 := func() any { if alTruthy(yflush) { return xaObjElfCloseBlk(yblk, ydone) }; return ydone }()
			yblk0 := func() any { if alTruthy(yflush) { return nil }; return yblk }()
			w1 := ((alWrap(alShl(bind, 4)) | stt) | alWrap(alShl(shndx, 16)))
			yblk1 := alCons(bytesU64(sz), alCons(bytesU64(off), alCons(bytesU32(w1), alCons(bytesU32(stName), yblk0))))
			return xaObjElfEmitSymsFast(
				alTail(defs),
				bind,
				gseen,
				nxt,
				explicitSzM,
				filterP,
				om1,
				strOff1,
				sblk1,
				sn1,
				sdone1,
				yblk1,
				alWrap((func() any { if alTruthy(yflush) { return 0 }; return yn }() + 1)),
				ydone1,
				alWrap((cnt + 1)),
				nul,
			)
		}
	}
}

// Fused single-pass external undefined symbol emitter: indexes `ext-idx-m`, interns names, and packs `Elf64_Sym` chunks.
// local
func xaObjElfEmitExtsFast(exts any, idx any, extIdxM any, om any, strOff any, sblk any, sn any, sdone any, yblk any, yn any, ydone any, nul any) any {
	if (exts == nil) {
		return []any{
			extIdxM,
			xaObjElfJoinDone(xaObjElfCloseBlk(yblk, ydone)),
			xaObjElfJoinDone(xaObjElfCloseBlk(sblk, sdone)),
			strOff,
		}
	} else {
		nm := alHead(exts)
		hit := alGet(om, nm)
		stName := func() any { if (hit == nil) { return strOff }; return hit }()
		om1 := func() any { if (hit == nil) { return alPut(om, nm, strOff) }; return om }()
		strOff1 := func() any { if (hit == nil) { return alWrap((strOff + alWrap((alLen(nm) + 1)))) }; return strOff }()
		sflush := ((hit == nil) && (sn >= 1024))
		sdone1 := func() any { if alTruthy(sflush) { return xaObjElfCloseBlk(sblk, sdone) }; return sdone }()
		sblk0 := func() any { if alTruthy(sflush) { return nil }; return sblk }()
		sblk1 := func() any { if (hit == nil) { return alCons(nul, alCons(nm, sblk0)) }; return sblk }()
		sn1 := func() any { if (hit == nil) { return alWrap((func() any { if alTruthy(sflush) { return 0 }; return sn }() + 2)) }; return sn }()
		yflush := (yn >= 512)
		ydone1 := func() any { if alTruthy(yflush) { return xaObjElfCloseBlk(yblk, ydone) }; return ydone }()
		yblk0 := func() any { if alTruthy(yflush) { return nil }; return yblk }()
		z8 := bytesU64(0)
		yblk1 := alCons(z8, alCons(z8, alCons(bytesU32(16), alCons(bytesU32(stName), yblk0))))
		return xaObjElfEmitExtsFast(
			alTail(exts),
			alWrap((idx + 1)),
			alPut(extIdxM, nm, idx),
			om1,
			strOff1,
			sblk1,
			sn1,
			sdone1,
			yblk1,
			alWrap((func() any { if alTruthy(yflush) { return 0 }; return yn }() + 1)),
			ydone1,
			nul,
		)
	}
}

// Resolve an internal relocation against the compact `name -> (shndx . off)` map with exact section validation.
// local
func xaObjElfResolveLocalFast(skind any, sname any, localM any) any {
	lr := alGet(localM, sname)
	if (lr == nil) {
		panic(alCat("xa-obj-elf-emit: unresolved internal reloc symbol: ", sname))
	} else {
		want := xaObjElfSecShndx(skind)
		if (!(alHead(lr) == want)) {
			panic(alCat("xa-obj-elf-emit: section mismatch for symbol ", alCat(sname, alCat(": expected ", alCat(alStr(skind), alCat(", got ", xaObjElfShndxName(alHead(lr))))))))
		} else {
			return lr
		}
	}
}

// Fused zero-tuple x86-64 `.rela.text` emitter writing directly to bounded 512-entry blocks.
// local
func xaObjElfEmitX64TrelocsFast(trelocs any, textSz any, localM any, extIdxM any, blk any, nblk any, done any) any {
	if (trelocs == nil) {
		return xaObjElfJoinDone(xaObjElfCloseBlk(blk, done))
	} else {
		r := alHead(trelocs)
		off := alHead(r)
		r1 := alTail(r)
		kind := alHead(r1)
		r2 := alTail(r1)
		skind := alHead(r2)
		r3 := alTail(r2)
		sname := alHead(r3)
		r4 := alTail(r3)
		addend := alHead(r4)
		nextoff := alHead(alTail(r4))
		delta := func() any { if (nextoff > off) { return alWrap((nextoff - off)) }; return 4 }()
		if ((off < 0) || ((off + 4) > textSz)) {
			panic(alCat("xa-obj-elf-emit: x86-64 text reloc offset out of bounds: ", alStr(off)))
		} else {
			rtype := func() any {
				if (alEq(kind, alSym("x64-plt32")) || alEqual(kind, "x64-plt32")) {
					return 4
				} else if (alEq(kind, alSym("x64-pc32")) || alEqual(kind, "x64-pc32")) {
					return 2
				} else {
					panic(alCat("xa-obj-elf-emit: unsupported x86-64 text reloc kind: ", alStr(kind)))
				}
			}()
			isExt := (alEq(skind, alSym("ext")) || alEqual(skind, "ext"))
			lr := func() any { if alTruthy(isExt) { return nil }; return xaObjElfResolveLocalFast(skind, sname, localM) }()
			sidx := func() any { if alTruthy(isExt) { return xaObjElfResolveExt(sname, extIdxM) }; return alHead(lr) }()
			ra := func() any { if alTruthy(isExt) { return (addend - delta) }; return ((alTail(lr) + addend) - delta) }()
			_chk := xaObjElfChkPicAddend(ra, sname)
			flush := (nblk >= 512)
			done1 := func() any { if alTruthy(flush) { return xaObjElfCloseBlk(blk, done) }; return done }()
			blk0 := func() any { if alTruthy(flush) { return nil }; return blk }()
			blk1 := alCons(bytesU64(ra), alCons(bytesU32(sidx), alCons(bytesU32(rtype), alCons(bytesU64(off), blk0))))
			return xaObjElfEmitX64TrelocsFast(
				alTail(trelocs),
				textSz,
				localM,
				extIdxM,
				blk1,
				alWrap((func() any { if alTruthy(flush) { return 0 }; return nblk }() + 1)),
				done1,
			)
		}
	}
}

// Map an AArch64 relocation kind to `(rtype . allow-ext-p)`, failing closed on unsupported kinds.
// local
func xaObjElfA64KindInfo(kind any) any {
	if (alEq(kind, alSym("a64-call26")) || alEqual(kind, "a64-call26")) {
		return alCons(283, true)
	} else if (alEq(kind, alSym("a64-jump26")) || alEqual(kind, "a64-jump26")) {
		return alCons(282, true)
	} else if (alEq(kind, alSym("a64-adrp")) || alEqual(kind, "a64-adrp")) {
		return alCons(275, nil)
	} else if (alEq(kind, alSym("a64-add-lo12")) || alEqual(kind, "a64-add-lo12")) {
		return alCons(277, nil)
	} else if (alEq(kind, alSym("a64-ldst64-lo12")) || alEqual(kind, "a64-ldst64-lo12")) {
		return alCons(286, nil)
	} else if (alEq(kind, alSym("a64-ldst32-lo12")) || alEqual(kind, "a64-ldst32-lo12")) {
		return alCons(285, nil)
	} else if (alEq(kind, alSym("a64-ldst16-lo12")) || alEqual(kind, "a64-ldst16-lo12")) {
		return alCons(284, nil)
	} else if (alEq(kind, alSym("a64-ldst8-lo12")) || alEqual(kind, "a64-ldst8-lo12")) {
		return alCons(278, nil)
	} else {
		panic(alCat("xa-obj-elf-emit: unsupported AArch64 text reloc kind: ", alStr(kind)))
	}
}

// Fused zero-tuple AArch64 `.rela.text` emitter writing directly to bounded 512-entry blocks.
// local
func xaObjElfEmitA64TrelocsFast(trelocs any, textSz any, localM any, extIdxM any, blk any, nblk any, done any) any {
	if (trelocs == nil) {
		return xaObjElfJoinDone(xaObjElfCloseBlk(blk, done))
	} else {
		r := alHead(trelocs)
		off := alHead(r)
		r1 := alTail(r)
		kind := alHead(r1)
		r2 := alTail(r1)
		skind := alHead(r2)
		r3 := alTail(r2)
		sname := alHead(r3)
		addend := alHead(alTail(r3))
		if ((off < 0) || ((off + 4) > textSz) || (!((off & 3) == 0))) {
			panic(alCat("xa-obj-elf-emit: AArch64 text reloc offset invalid/unaligned: ", alStr(off)))
		} else {
			ki := xaObjElfA64KindInfo(kind)
			rtype := alHead(ki)
			isExt := alAnd(alTail(ki), func() any { return (alEq(skind, alSym("ext")) || alEqual(skind, "ext")) })
			lr := func() any { if alTruthy(isExt) { return nil }; return xaObjElfResolveLocalFast(skind, sname, localM) }()
			sidx := func() any { if alTruthy(isExt) { return xaObjElfResolveExt(sname, extIdxM) }; return alHead(lr) }()
			ra := func() any { if alTruthy(isExt) { return addend }; return (alTail(lr) + addend) }()
			_align := func() any {
				if ((rtype == 286) && (!((ra & 7) == 0))) {
					panic(alCat("xa-obj-elf-emit: misaligned 8B target for a64-ldst64-lo12: ", sname))
				} else if ((rtype == 285) && (!((ra & 3) == 0))) {
					panic(alCat("xa-obj-elf-emit: misaligned 4B target for a64-ldst32-lo12: ", sname))
				} else if ((rtype == 284) && (!((ra & 1) == 0))) {
					panic(alCat("xa-obj-elf-emit: misaligned 2B target for a64-ldst16-lo12: ", sname))
				} else {
					return nil
				}
			}()
			_chk := xaObjElfChkPicAddend(ra, sname)
			flush := (nblk >= 512)
			done1 := func() any { if alTruthy(flush) { return xaObjElfCloseBlk(blk, done) }; return done }()
			blk0 := func() any { if alTruthy(flush) { return nil }; return blk }()
			blk1 := alCons(bytesU64(ra), alCons(bytesU32(sidx), alCons(bytesU32(rtype), alCons(bytesU64(off), blk0))))
			return xaObjElfEmitA64TrelocsFast(
				alTail(trelocs),
				textSz,
				localM,
				extIdxM,
				blk1,
				alWrap((func() any { if alTruthy(flush) { return 0 }; return nblk }() + 1)),
				done1,
			)
		}
	}
}

// Fused zero-tuple `.rela.data` emitter writing directly to bounded 512-entry blocks.
// local
func xaObjElfEmitDrelocsFast(drelocs any, rtypeS any, dataSz any, localM any, extIdxM any, blk any, nblk any, done any) any {
	if (drelocs == nil) {
		return xaObjElfJoinDone(xaObjElfCloseBlk(blk, done))
	} else {
		r := alHead(drelocs)
		off := alHead(r)
		r1 := alTail(r)
		skind := alHead(r1)
		r2 := alTail(r1)
		sname := alHead(r2)
		addend := alHead(alTail(r2))
		if ((off < 0) || ((off + 8) > dataSz)) {
			panic(alCat("xa-obj-elf-emit: data reloc offset out of bounds: ", alStr(off)))
		} else {
			isExt := (alEq(skind, alSym("ext")) || alEqual(skind, "ext"))
			lr := func() any { if alTruthy(isExt) { return nil }; return xaObjElfResolveLocalFast(skind, sname, localM) }()
			sidx := func() any { if alTruthy(isExt) { return xaObjElfResolveExt(sname, extIdxM) }; return alHead(lr) }()
			ra := func() any { if alTruthy(isExt) { return addend }; return (alTail(lr) + addend) }()
			flush := (nblk >= 512)
			done1 := func() any { if alTruthy(flush) { return xaObjElfCloseBlk(blk, done) }; return done }()
			blk0 := func() any { if alTruthy(flush) { return nil }; return blk }()
			blk1 := alCons(xaObjElfU64Str(ra), alCons(bytesU32(sidx), alCons(rtypeS, alCons(bytesU64(off), blk0))))
			return xaObjElfEmitDrelocsFast(
				alTail(drelocs),
				rtypeS,
				dataSz,
				localM,
				extIdxM,
				blk1,
				alWrap((func() any { if alTruthy(flush) { return 0 }; return nblk }() + 1)),
				done1,
			)
		}
	}
}

// Emit a standard ELF64 relocatable object (ET_REL) as one flat byte string from an ObjBundle (x86-64 or AArch64).
// Sections, relocations, symbols, and strings stream into bounded string blocks to avoid per-byte cons OOM on large objects.
func xaObjElfEmit(bundle0 any) any {
	rsp := xaObjSplitRodataBundle(xaObjPruneBssBundle(bundle0))
	roStr := alHead(rsp)
	roSz := alLen(roStr)
	hasRo := (roSz > 0)
	roD := func() any { if alTruthy(hasRo) { return 1 }; return 0 }()
	bundle := alTail(rsp)
	tmeta := xaObjElfTailMeta(bundle)
	textSecName := nth(0, tmeta)
	textAlign := nth(1, tmeta)
	explicitSzM := nth(2, tmeta)
	arch := xaObjBArch(bundle)
	textP := xaObjBText(bundle)
	dataP := xaObjBData(bundle)
	bssSz := xaObjBBss(bundle)
	trelocs := xaObjBTrelocs(bundle)
	drelocs := xaObjBDrelocs(bundle)
	localDefs := xaObjBLocals(bundle)
	globalDefs := xaObjBGlobals(bundle)
	rawExts := xaObjBExts(bundle)
	isX64 := alEqual(arch, "x86-64")
	isA64 := alEqual(arch, "aarch64")
	eMachine := func() any {
		if alTruthy(isX64) {
			return 62
		} else if alTruthy(isA64) {
			return 183
		} else {
			panic(alCat("xa-obj-elf-emit: unsupported arch ", alStr(arch)))
		}
	}()
	textStr := xaObjElfPayloadStr(textP)
	dataStr := xaObjElfPayloadStr(dataP)
	textSz := alLen(textStr)
	dataSz := alLen(dataStr)
	_ = func() any {
		if ((bssSz < 0) ||
			(textSz > 2147483647) ||
			(dataSz > 2147483647) ||
			(roSz > 2147483647) ||
			(bssSz > 2147483647)) {
			panic("xa-obj-elf-emit: section size exceeds small-PIC 2 GiB limit")
		} else {
			return true
		}
	}()
	extSyms := xaObjElfSortUniqueStrs(rawExts, nil)
	gpair := xaObjElfCheckGlobalsFast(globalDefs, textSz, dataSz, bssSz, roSz, map[any]any{}, nil)
	gseen := alHead(gpair)
	lpair := xaObjElfIndexLocalsFast(localDefs, textSz, dataSz, bssSz, roSz, map[any]any{}, alTail(gpair))
	localM := alHead(lpair)
	_ = xaObjElfCheckExts(extSyms, gseen)
	nxt := xaObjElfNextMap(xaObjElfSortInts(alTail(lpair)), textSz, map[any]any{})
	nul := bytesByte(0)
	z8 := bytesU64(0)
	z4 := bytesU32(0)
	sym0Base := []any{
		z8,
		z8,
		bytesU32(196611),
		z4,
		z8,
		z8,
		bytesU32(131075),
		z4,
		z8,
		z8,
		bytesU32(65539),
		z4,
		z8,
		z8,
		z4,
		z4,
	}
	sym0Blk := func() any { if alTruthy(hasRo) { return alCons(z8, alCons(z8, alCons(bytesU32(262147), alCons(z4, sym0Base)))) }; return sym0Base }()
	headN := alWrap((4 + roD))
	locR := xaObjElfEmitSymsFast(
		localDefs,
		0,
		gseen,
		nxt,
		explicitSzM,
		true,
		map[any]any{},
		1,
		[]any{nul},
		1,
		nil,
		sym0Blk,
		headN,
		nil,
		0,
		nul,
	)
	firstGlobal := alWrap((headN + alHead(locR)))
	globR := xaObjElfEmitSymsFast(
		globalDefs,
		1,
		gseen,
		nxt,
		explicitSzM,
		nil,
		nth(1, locR),
		nth(2, locR),
		nth(3, locR),
		nth(4, locR),
		nth(5, locR),
		nth(6, locR),
		nth(7, locR),
		nth(8, locR),
		0,
		nul,
	)
	extStart := alWrap((firstGlobal + alHead(globR)))
	extR := xaObjElfEmitExtsFast(
		extSyms,
		extStart,
		map[any]any{},
		nth(1, globR),
		nth(2, globR),
		nth(3, globR),
		nth(4, globR),
		nth(5, globR),
		nth(6, globR),
		nth(7, globR),
		nth(8, globR),
		nul,
	)
	extIdxM := alHead(extR)
	symStr := alHead(alTail(extR))
	strStr := alHead(alTail(alTail(extR)))
	strSz := alHead(alTail(alTail(alTail(extR))))
	symSz := alLen(symStr)
	rtStr := func() any { if alTruthy(isX64) { return xaObjElfEmitX64TrelocsFast(trelocs, textSz, localM, extIdxM, nil, 0, nil) }; return xaObjElfEmitA64TrelocsFast(trelocs, textSz, localM, extIdxM, nil, 0, nil) }()
	rdStr := xaObjElfEmitDrelocsFast(
		drelocs,
		bytesU32(func() any { if alTruthy(isX64) { return 1 }; return 257 }()),
		dataSz,
		localM,
		extIdxM,
		nil,
		0,
		nil,
	)
	rtSz := alLen(rtStr)
	rdSz := alLen(rdStr)
	leafNote := func() any {
		m := xaObjBLeafMeta(bundle)
		if (m == nil) {
			return nil
		} else {
			return xaObjLeafElfNote(m)
		}
	}()
	shs := xaObjElfBuildShstr(textSecName, hasRo, (!(leafNote == nil)))
	shstrStr := nth(0, shs)
	shstrSz := alLen(shstrStr)
	_uchk := func() any { if ((firstGlobal > 4294967295) || (extStart > 4294967295) || (strSz > 4294967295)) { return func() any { panic("xa-obj-elf-emit: symbol/string table exceeds 32-bit ELF limit") }() }; return true }()
	_achk := func() any { if (numberp(textAlign) && (textAlign > 0) && ((textAlign & alWrap((textAlign - 1))) == 0)) { return true }; return func() any { panic(alCat("xa-obj-elf-emit: text section alignment must be a positive power of two: ", alStr(textAlign))) }() }()
	textOff := xaObjElfAlign(64, textAlign)
	padEhdr := alWrap((textOff - 64))
	dataOff := xaObjElfAlign(alWrap((textOff + textSz)), 16)
	padText := alWrap((dataOff - alWrap((textOff + textSz))))
	afterData := alWrap((dataOff + dataSz))
	roOff := func() any { if alTruthy(hasRo) { return xaObjElfAlign(afterData, 16) }; return afterData }()
	padRo := alWrap((roOff - afterData))
	afterRo := alWrap((roOff + roSz))
	bssOff := xaObjElfAlign(afterRo, 16)
	rtOff := xaObjElfAlign(afterRo, 8)
	padRt := alWrap((rtOff - afterRo))
	rdOff := alWrap((rtOff + rtSz))
	symOff := alWrap((rdOff + rdSz))
	strOff := alWrap((symOff + symSz))
	shstrOff := alWrap((strOff + strSz))
	gnustackOff := alWrap((shstrOff + shstrSz))
	leafOff := xaObjElfAlign(gnustackOff, 4)
	leafEnd := func() any { if (leafNote == nil) { return gnustackOff }; return alWrap((leafOff + alLen(leafNote))) }()
	shdrOff := xaObjElfAlign(leafEnd, 8)
	padShdr := alWrap((shdrOff - leafEnd))
	shSym := alWrap((6 + roD))
	shStr := alWrap((7 + roD))
	shShstr := alWrap((8 + roD))
	shnum := alWrap((alWrap((10 + roD)) + func() any { if (leafNote == nil) { return 0 }; return 1 }()))
	ehdrStr := xaObjElfBlistStrLoop(
		reverse(xaObjElfPushEhdr(eMachine, shdrOff, shnum, shShstr, nil)),
		nil,
		0,
		nil,
	)
	sh0 := func() any {
		__th_1 := nil
		__th_2 := xaObjElfPushShdr(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, __th_1)
		__th_3 := xaObjElfPushShdr(nth(1, shs), 1, 6, 0, textOff, textSz, 0, 0, textAlign, 0, __th_2)
		__th_4 := xaObjElfPushShdr(nth(2, shs), 1, 3, 0, dataOff, dataSz, 0, 0, 16, 0, __th_3)
		return xaObjElfPushShdr(nth(3, shs), 8, 3, 0, bssOff, bssSz, 0, 0, 16, 0, __th_4)
	}()
	sh1 := func() any { if alTruthy(hasRo) { return xaObjElfPushShdr(nth(11, shs), 1, 2, 0, roOff, roSz, 0, 0, 16, 0, sh0) }; return sh0 }()
	shdrRev := func() any {
		__th_1 := sh1
		__th_2 := xaObjElfPushShdr(nth(4, shs), 4, 64, 0, rtOff, rtSz, shSym, 1, 8, 24, __th_1)
		__th_3 := xaObjElfPushShdr(nth(5, shs), 4, 64, 0, rdOff, rdSz, shSym, 2, 8, 24, __th_2)
		__th_4 := xaObjElfPushShdr(nth(6, shs), 2, 0, 0, symOff, symSz, shStr, firstGlobal, 8, 24, __th_3)
		__th_5 := xaObjElfPushShdr(nth(7, shs), 3, 0, 0, strOff, strSz, 0, 0, 1, 0, __th_4)
		__th_6 := xaObjElfPushShdr(nth(8, shs), 3, 0, 0, shstrOff, shstrSz, 0, 0, 1, 0, __th_5)
		__th_7 := xaObjElfPushShdr(nth(9, shs), 1, 0, 0, gnustackOff, 0, 0, 0, 1, 0, __th_6)
		return xaBeLeafElfNoteShdr(leafNote, nth(10, shs), leafOff, __th_7)
	}()
	shdrStr := xaObjElfBlistStrLoop(reverse(shdrRev), nil, 0, nil)
	return bytesConcat(
		[]any{
			ehdrStr,
			xaObjElfZerosStr(padEhdr),
			textStr,
			xaObjElfZerosStr(padText),
			dataStr,
			xaObjElfZerosStr(padRo),
			roStr,
			xaObjElfZerosStr(padRt),
			rtStr,
			rdStr,
			symStr,
			strStr,
			shstrStr,
			func() any { if (leafNote == nil) { return "" }; return xaObjElfZerosStr(alWrap((leafOff - gnustackOff))) }(),
			func() any { if (leafNote == nil) { return "" }; return leafNote }(),
			xaObjElfZerosStr(padShdr),
			shdrStr,
		},
	)
}

// Convert a list of byte integers (0..255) into a list of 1-byte strings for bytes-concat.
func xaObjBytesToStrs(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaObjBytesToStrs(alTail(xs), alCons(bytesByte(alHead(xs)), acc))
	}
}

// Write a raw object binary string (or byte list, streamed in bounded 4 KiB blocks) directly to disk at path.
// !caps: !fs-rw
func xaObjWriteFile(path any, byteList any) any {
	bin := func() any { if stringp(byteList) { return byteList }; return xaObjElfBlistStrLoop(byteList, nil, 0, nil) }()
	return writeFile(path, bin)
}

// Report whether GPR `r` is a SysV callee-saved register allowed in a framed prologue save list (excluding rbp/rsp).
// local
func xaFfiCstrCsaveRegP(r any) any {
	return alAnd(numberp(r), func() any { return xaBeX64LeafInP(r, []any{3, 12, 13, 14, 15}) })
}

// Report whether GPR `r` is volatile or saved by the function's own prologue.
// local
func xaFfiCstrRegOkP(r any, allowed any) any {
	return alAnd(
		numberp(r),
		func() any {
			return alOr(xaBeX64LeafRegOkP(r), func() any { return xaBeX64LeafInP(r, allowed) })
		},
	)
}

// Parse optional counted/NHR frame prologue right after entry label & stripped stack guard.
// Returns `(list framed-p saved-pairs pro-ir rest)` or `'fail`.
// local
func xaFfiCstrParseProPush(xs any, slotOff any, saved any, pro any) any {
	if (pairp(xs) &&
		pairp(alHead(xs)) &&
		alEqual(alHead(alHead(xs)), 18) &&
		alTruthy(xaFfiCstrCsaveRegP(nth(1, alHead(xs))))) {
		return xaFfiCstrParseProPush(
			alTail(xs),
			alWrap((slotOff - 8)),
			alCons(alCons(nth(1, alHead(xs)), slotOff), saved),
			alCons(alHead(xs), pro),
		)
	} else if (pairp(xs) &&
		pairp(alHead(xs)) &&
		alEqual(alHead(alHead(xs)), 20) &&
		numberp(nth(1, alHead(xs)))) {
		return xaFfiCstrParseProPush(alTail(xs), alWrap((slotOff - 8)), saved, alCons(alHead(xs), pro))
	} else {
		return []any{xs, saved, pro}
	}
}

// Parse optional `sub rsp, imm` and raw callee-saved saves `mov [rbp + neg], reg` at end of prologue.
// local
func xaFfiCstrParseProRaw(xs any, saved any, pro any) any {
	if (pairp(xs) &&
		pairp(alHead(xs)) &&
		alEqual(alHead(alHead(xs)), 3) &&
		alEqual(nth(1, alHead(xs)), 5) &&
		numberp(nth(2, alHead(xs))) &&
		(nth(2, alHead(xs)) < 0) &&
		alTruthy(xaFfiCstrCsaveRegP(nth(3, alHead(xs))))) {
		return xaFfiCstrParseProRaw(
			alTail(xs),
			alCons(alCons(nth(3, alHead(xs)), nth(2, alHead(xs))), saved),
			alCons(alHead(xs), pro),
		)
	} else if (pairp(xs) &&
		pairp(alHead(xs)) &&
		alEqual(alHead(alHead(xs)), 142) &&
		alEqual(nth(1, alHead(xs)), 5) &&
		numberp(nth(2, alHead(xs))) &&
		(nth(2, alHead(xs)) < 0)) {
		return xaFfiCstrParseProRaw(alTail(xs), saved, alCons(alHead(xs), pro))
	} else {
		return []any{xs, saved, pro}
	}
}

// Parse optional standard Alien frame prologue from `xs`; returns `(list framed-p saved-pairs pro-ir rest)` or `'fail`.
// local
func xaFfiCstrParsePrologue(xs any) any {
	if (!(pairp(xs) && alEqual(alHead(xs), []any{18, 5}))) {
		return []any{nil, nil, nil, xs}
	} else if (!(pairp(alTail(xs)) &&
		alEqual(nth(1, xs), []any{1, 5, 4}) &&
		pairp(alTail(alTail(xs))) &&
		pairp(nth(2, xs)) &&
		alEqual(alHead(nth(2, xs)), 20))) {
		return alSym("fail")
	} else {
		p0 := []any{nth(2, xs), nth(1, xs), nth(0, xs)}
		p1 := xaFfiCstrParseProPush(alTail(alTail(alTail(xs))), -16, nil, p0)
		r1 := nth(0, p1)
		hasSub := (pairp(r1) &&
			pairp(alHead(r1)) &&
			alEqual(alHead(alHead(r1)), 12) &&
			alEqual(nth(1, alHead(r1)), 4) &&
			numberp(nth(2, alHead(r1))) &&
			(nth(2, alHead(r1)) > 0) &&
			(nth(2, alHead(r1)) <= 2048))
		r2 := func() any { if alTruthy(hasSub) { return alTail(r1) }; return r1 }()
		pro2 := func() any { if alTruthy(hasSub) { return alCons(alHead(r1), nth(2, p1)) }; return nth(2, p1) }()
		p2 := xaFfiCstrParseProRaw(r2, nth(1, p1), pro2)
		return []any{true, reverse(nth(1, p2)), reverse(nth(2, p2)), nth(0, p2)}
	}
}

// Extract just the register numbers from `saved-pairs` `((reg . off) ...)`.
func xaFfiCstrSavedRegs(pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		return xaFfiCstrSavedRegs(alTail(pairs), alCons(alHead(alHead(pairs)), acc))
	}
}

// Check whether a non-entry MIR block unconditionally executes a cold bailout `call`/`jmp` before any other exit.
// local
func xaFfiCstrMirBailBlkP(xs any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaBeX64LeafStackChkP(xs)) {
		return xaFfiCstrMirBailBlkP(alTail(alTail(alTail(xs))))
	} else if (!pairp(alHead(xs))) {
		return nil
	} else {
		op := alHead(alHead(xs))
		if (alEqual(op, 9) || alEqual(op, 7)) {
			return xaFfiCstrRtBailP(nth(1, alHead(xs)))
		} else if (alEqual(op, 5) || alEqual(op, 6) || alEqual(op, 8) || alEqual(op, 21)) {
			return nil
		} else {
			return xaFfiCstrMirBailBlkP(alTail(xs))
		}
	}
}

// Map MIR call/tail-jump target `tgt` to either a whitelisted `rt_lib_cstr_*` helper or a cloned user label in `cl-map`.
// local
func xaFfiCstrMapCallee(tgt any, clMap any) any {
	rt := xaFfiCstrRtMap(tgt)
	if (!(rt == nil)) {
		return rt
	} else {
		return alGet(clMap, tgt)
	}
}

// Report whether flags in `live` are dead starting at `xs` (supporting frame/string loads and calls).
// local
func xaFfiCstrFlagsDeadP(xs any, live any, tails any, seen any) any {
	if (live == nil) {
		return true
	} else if ((xs == nil) || (!pairp(alHead(xs)))) {
		return nil
	} else if (alEqual(alHead(alHead(xs)), 21) || alEqual(alHead(alHead(xs)), 9)) {
		return true
	} else if alEqual(alHead(alHead(xs)), 0) {
		if alHas(seen, nth(1, alHead(xs))) {
			return nil
		} else {
			return xaFfiCstrFlagsDeadP(alTail(xs), live, tails, alPut(seen, nth(1, alHead(xs)), true))
		}
	} else if alTruthy(xaBeX64LeafInP(alHead(alHead(xs)), []any{7, 8})) {
		tg := nth(1, alHead(xs))
		if alHas(seen, tg) {
			return nil
		} else if alHas(tails, tg) {
			return xaFfiCstrFlagsDeadP(alGet(tails, tg), live, tails, alPut(seen, tg, true))
		} else {
			return true
		}
	} else if alTruthy(xaBeX64LeafFlagsUseP(alHead(xs))) {
		return nil
	} else if alTruthy(xaBeX64LeafInP(alHead(alHead(xs)), []any{2, 3, 15, 18, 19, 20, 38, 40, 142})) {
		return xaFfiCstrFlagsDeadP(alTail(xs), live, tails, seen)
	} else if alTruthy(xaBeX64LeafInP(
		alHead(alHead(xs)),
		[]any{
			1,
			4,
			10,
			11,
			12,
			13,
			14,
			16,
			22,
			23,
			24,
			25,
			26,
			27,
			28,
			31,
			32,
			33,
			34,
			35,
			36,
			37,
			51,
			191,
			267,
			56,
			57,
			58,
			61,
			62,
			67,
			69,
			77,
			78,
			79,
			80,
			83,
			86,
			87,
			88,
			89,
			90,
			91,
			92,
			94,
			152,
			168,
			184,
			185,
			189,
			195,
			137,
			183,
			138,
			207,
			139,
			141,
			145,
			148,
			163,
		},
	)) {
		return xaFfiCstrFlagsDeadP(
			alTail(xs),
			xaBeX64LeafMinus(live, xaBeX64LeafFlagsDef(alHead(xs)), nil),
			tails,
			seen,
		)
	} else {
		return nil
	}
}

// Report whether MIR instruction `ins` may read GPR `r` (supporting memory loads/stores, calls, and frame ops).
// local
func xaFfiCstrReadsRegP(ins any, r any) any {
	op := alHead(ins)
	if alTruthy(xaBeX64LeafInP(
		op,
		[]any{
			0,
			4,
			5,
			6,
			7,
			8,
			15,
			16,
			19,
			20,
			21,
			51,
			80,
			83,
			86,
			87,
			88,
			89,
			90,
			91,
			94,
			152,
			168,
			184,
			185,
			191,
			267,
			195,
		},
	)) {
		return nil
	} else if alEqual(op, 9) {
		return xaBeX64LeafRegOkP(r)
	} else if (alEqual(op, 2) || alEqual(op, 38)) {
		return alEqual(nth(2, ins), r)
	} else if alEqual(op, 3) {
		return (alEqual(nth(1, ins), r) || alEqual(nth(3, ins), r))
	} else if (alEqual(op, 142) || alEqual(op, 18)) {
		return alEqual(nth(1, ins), r)
	} else if alEqual(op, 40) {
		return (alEqual(nth(2, ins), r) || alEqual(nth(3, ins), r))
	} else {
		return xaBeX64LeafReadsRegP(ins, r)
	}
}

// Report whether MIR instruction `ins` may write GPR `r`.
// local
func xaFfiCstrWritesRegP(ins any, r any) any {
	op := alHead(ins)
	if alTruthy(xaBeX64LeafInP(
		op,
		[]any{
			0,
			3,
			5,
			6,
			7,
			8,
			10,
			13,
			18,
			20,
			21,
			22,
			28,
			51,
			79,
			83,
			86,
			87,
			88,
			89,
			90,
			91,
			92,
			94,
			142,
			152,
			168,
			184,
			185,
			191,
			267,
			195,
		},
	)) {
		return nil
	} else if alEqual(op, 9) {
		return xaBeX64LeafRegOkP(r)
	} else if alTruthy(xaBeX64LeafInP(op, []any{76, 140, 145})) {
		return alEqual(nth(2, ins), r)
	} else if alTruthy(xaBeX64LeafInP(
		op,
		[]any{
			1,
			2,
			4,
			11,
			12,
			14,
			15,
			16,
			19,
			23,
			24,
			25,
			26,
			27,
			29,
			30,
			31,
			32,
			33,
			34,
			35,
			36,
			37,
			38,
			40,
			56,
			57,
			58,
			61,
			62,
			67,
			69,
			77,
			78,
			80,
			137,
			138,
			139,
			141,
			148,
			163,
			183,
			189,
			207,
		},
	)) {
		return alEqual(nth(1, ins), r)
	} else {
		return true
	}
}

// Report whether MIR instruction `ins` unconditionally overwrites GPR `r` without reading `r`.
// local
func xaFfiCstrDefsRegP(ins any, r any) any {
	op := alHead(ins)
	if alEqual(op, 9) {
		return alAnd(
			xaBeX64LeafRegOkP(r),
			func() any {
				return ((!(alEqual(r, 7))) &&
					(!(alEqual(r, 6))) &&
					(!(alEqual(r, 2))) &&
					(!(alEqual(r, 1))) &&
					(!(alEqual(r, 8))) &&
					(!(alEqual(r, 9))))
			},
		)
	} else if (alEqual(op, 15) || alEqual(op, 70)) {
		return alEqual(nth(1, ins), r)
	} else if (alEqual(op, 2) || alEqual(op, 38)) {
		return (alEqual(nth(1, ins), r) && (!(alEqual(nth(2, ins), r))))
	} else if alEqual(op, 40) {
		return (alEqual(nth(1, ins), r) && (!(alEqual(nth(2, ins), r))) && (!(alEqual(nth(3, ins), r))))
	} else {
		return xaBeX64LeafPureDefP(ins, r)
	}
}

// Worklist check proving GPR `r` is dead on every path in `wl` (fails closed at end-of-stream).
// local
func xaFfiCstrRegDeadWl(wl any, r any, tails any, seen any) any {
	if (wl == nil) {
		return true
	} else {
		xs := alHead(wl)
		rest := alTail(wl)
		if ((xs == nil) || (!pairp(alHead(xs)))) {
			return nil
		} else if ((alEqual(r, 0) || alEqual(r, 10) || alEqual(r, 11)) && alTruthy(xaFfiCstrMirBailBlkP(xs))) {
			return xaFfiCstrRegDeadWl(rest, r, tails, seen)
		} else if alEqual(alHead(alHead(xs)), 21) {
			if alEqual(r, 0) {
				return nil
			} else {
				return xaFfiCstrRegDeadWl(rest, r, tails, seen)
			}
		} else if alEqual(alHead(alHead(xs)), 9) {
			if (alEqual(r, 10) || alEqual(r, 11) || alEqual(r, 0)) {
				return xaFfiCstrRegDeadWl(rest, r, tails, seen)
			} else {
				return nil
			}
		} else if alEqual(alHead(alHead(xs)), 0) {
			l := nth(1, alHead(xs))
			if alHas(seen, l) {
				return xaFfiCstrRegDeadWl(rest, r, tails, seen)
			} else {
				return xaFfiCstrRegDeadWl(alCons(alTail(xs), rest), r, tails, alPut(seen, l, true))
			}
		} else if alTruthy(xaBeX64LeafInP(alHead(alHead(xs)), []any{7, 8})) {
			tg := nth(1, alHead(xs))
			if alHas(seen, tg) {
				return xaFfiCstrRegDeadWl(rest, r, tails, seen)
			} else if alHas(tails, tg) {
				return xaFfiCstrRegDeadWl(alCons(alGet(tails, tg), rest), r, tails, alPut(seen, tg, true))
			} else if (alEqual(r, 0) || alEqual(r, 10) || alEqual(r, 11)) {
				return xaFfiCstrRegDeadWl(rest, r, tails, seen)
			} else {
				return nil
			}
		} else if alTruthy(xaBeX64LeafInP(alHead(alHead(xs)), []any{5, 6})) {
			tg := nth(2, alHead(xs))
			wl1 := alCons(alTail(xs), rest)
			if alHas(seen, tg) {
				return xaFfiCstrRegDeadWl(wl1, r, tails, seen)
			} else if alHas(tails, tg) {
				return xaFfiCstrRegDeadWl(alCons(alGet(tails, tg), wl1), r, tails, alPut(seen, tg, true))
			} else {
				return nil
			}
		} else if alTruthy(xaFfiCstrReadsRegP(alHead(xs), r)) {
			return nil
		} else if alTruthy(xaFfiCstrDefsRegP(alHead(xs), r)) {
			return xaFfiCstrRegDeadWl(rest, r, tails, seen)
		} else {
			return xaFfiCstrRegDeadWl(alCons(alTail(xs), rest), r, tails, seen)
		}
	}
}

// Prune redundant tag-2 checks (`lea tmp, [reg - 2]; test tmp, 7; jne trap`) at entry for proven `c-str` arg regs.
// local
func xaFfiCstrStripTag2(xs any, cregs any, tails any, acc any) any {
	if ((cregs == nil) || (xs == nil) || (!pairp(alHead(xs)))) {
		return xaRevPrepend(acc, xs)
	} else if (pairp(alTail(xs)) &&
		pairp(alTail(alTail(xs))) &&
		pairp(nth(1, xs)) &&
		pairp(nth(2, xs)) &&
		alEqual(alHead(alHead(xs)), 14) &&
		alTruthy(xaBeX64LeafInP(nth(2, alHead(xs)), cregs)) &&
		alEqual(nth(3, alHead(xs)), -2) &&
		alEqual(alHead(nth(1, xs)), 13) &&
		alEqual(nth(1, nth(1, xs)), nth(1, alHead(xs))) &&
		alEqual(nth(2, nth(1, xs)), 7) &&
		alTruthy(xaBeX64LeafInP(alHead(nth(2, xs)), []any{5, 6})) &&
		alEqual(nth(1, nth(2, xs)), "ne")) {
		tmp := nth(1, alHead(xs))
		rest := alTail(alTail(alTail(xs)))
		if ((!(alTruthy(xaBeX64LeafInP(tmp, cregs)))) &&
			alTruthy(xaFfiCstrFlagsDeadP(rest, xaBeX64LeafAllFlags(), tails, map[any]any{})) &&
			alTruthy(xaFfiCstrRegDeadWl([]any{rest}, tmp, tails, map[any]any{}))) {
			return xaFfiCstrStripTag2(rest, cregs, tails, acc)
		} else {
			return xaRevPrepend(acc, xs)
		}
	} else if alEqual(alHead(alHead(xs)), 1) {
		dst := nth(1, alHead(xs))
		src := nth(2, alHead(xs))
		cr1 := xaBeX64LeafDropReg(dst, cregs, nil)
		cr2 := func() any { if alTruthy(xaBeX64LeafInP(src, cregs)) { return alCons(dst, cr1) }; return cr1 }()
		return xaFfiCstrStripTag2(alTail(xs), cr2, tails, alCons(alHead(xs), acc))
	} else {
		return xaRevPrepend(acc, xs)
	}
}

// Check whether a single reachable non-bailout block permits dropping an empty `rbp` frame (no rbp spills, tail calls only).
// local
func xaFfiCstrEfInstsOkP(xs any, clMap any) any {
	if (xs == nil) {
		return true
	} else {
		ins := alHead(xs)
		rest := alTail(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		if (alEqual(op, 9) &&
			(!(xaFfiCstrMapCallee(nth(1, ins), clMap) == nil)) &&
			pairp(rest) &&
			alEqual(alHead(rest), []any{1, 4, 5}) &&
			pairp(alTail(rest)) &&
			alEqual(nth(1, rest), []any{19, 5}) &&
			pairp(alTail(alTail(rest))) &&
			alEqual(nth(2, rest), []any{21})) {
			return true
		} else if alEqual(op, 9) {
			return nil
		} else if (alEqual(ins, []any{1, 4, 5}) && pairp(rest) && alEqual(alHead(rest), []any{19, 5})) {
			return true
		} else if ((alEqual(op, 2) && alEqual(nth(2, ins), 5)) ||
			((alEqual(op, 3) || alEqual(op, 142)) && alEqual(nth(1, ins), 5))) {
			return nil
		} else {
			return xaFfiCstrEfInstsOkP(rest, clMap)
		}
	}
}

// Check whether all reachable non-bailout blocks of a zero-callee-save framed function allow empty-frame elimination.
// local
func xaFfiCstrEmptyFrameOkP(blks any, seen any, bailBm any, clMap any) any {
	if (blks == nil) {
		return true
	} else if ((alGet(seen, alHead(alHead(blks))) == nil) || alTruthy(alGet(bailBm, alHead(alHead(blks))))) {
		return xaFfiCstrEmptyFrameOkP(alTail(blks), seen, bailBm, clMap)
	} else if alTruthy(xaFfiCstrEfInstsOkP(alTail(alHead(blks)), clMap)) {
		return xaFfiCstrEmptyFrameOkP(alTail(blks), seen, bailBm, clMap)
	} else {
		return nil
	}
}

// Split entry instructions into `(pre . post)` where `pre` ends at the last straight-line `(2 dst r 6)` before any branch/38/40/write-r.
// local
func xaFfiCstrHoistSplit(xs any, r any, cur any, lastPre any, lastPost any) any {
	if (xs == nil) {
		return alCons(lastPre, lastPost)
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		if ((!numberp(op)) ||
			alTruthy(xaBeX64LeafInP(op, []any{5, 6, 7, 8, 9, 21, 38, 40})) ||
			alTruthy(xaFfiCstrWritesRegP(ins, r))) {
			return alCons(lastPre, lastPost)
		} else if (alEqual(op, 2) && alEqual(nth(2, ins), r) && alEqual(nth(3, ins), 6)) {
			cur1 := alCons(ins, cur)
			return xaFfiCstrHoistSplit(alTail(xs), r, cur1, reverse(cur1), alTail(xs))
		} else {
			return xaFfiCstrHoistSplit(alTail(xs), r, alCons(ins, cur), lastPre, lastPost)
		}
	}
}

// Check whether instructions `xs` use `r` strictly as `base` of `38`/`40` (`disp >= 14`, never written, no calls/ext-tails).
// Returns `(cons ok-p saw-byte-ld-p)`.
// local
func xaFfiCstrHoistTailOk(xs any, r any, lm any, saw any) any {
	if (xs == nil) {
		return alCons(true, saw)
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		if alEqual(op, 9) {
			return alCons(nil, nil)
		} else if ((alEqual(op, 7) || alEqual(op, 8)) && (!(alHas(lm, nth(1, ins))))) {
			return alCons(nil, nil)
		} else if alTruthy(xaFfiCstrWritesRegP(ins, r)) {
			return alCons(nil, nil)
		} else if (alEqual(op, 38) && alEqual(nth(2, ins), r)) {
			if (numberp(nth(3, ins)) && (nth(3, ins) >= 14)) {
				return xaFfiCstrHoistTailOk(alTail(xs), r, lm, true)
			} else {
				return alCons(nil, nil)
			}
		} else if (alEqual(op, 40) && alEqual(nth(2, ins), r)) {
			disp := func() any { if pairp(alTail(alTail(alTail(alTail(ins))))) { return nth(4, ins) }; return 0 }()
			if ((!(alEqual(nth(3, ins), r))) && numberp(disp) && (disp >= 14)) {
				return xaFfiCstrHoistTailOk(alTail(xs), r, lm, true)
			} else {
				return alCons(nil, nil)
			}
		} else if alTruthy(xaFfiCstrReadsRegP(ins, r)) {
			return alCons(nil, nil)
		} else {
			return xaFfiCstrHoistTailOk(alTail(xs), r, lm, saw)
		}
	}
}

// Verify `r` satisfies loop-invariant `c_ptr` hoisting across `post` and every other reachable non-bailout block.
// local
func xaFfiCstrHoistBlksOk(blks any, seen any, bailBm any, entry any, r any, lm any, saw any) any {
	if (blks == nil) {
		return saw
	} else if alTruthy(func() any {
		lbl := alHead(alHead(blks))
		return alOr(
			alEqual(lbl, entry),
			func() any {
				return alOr((alGet(seen, lbl) == nil), func() any { return alGet(bailBm, lbl) })
			},
		)
	}()) {
		return xaFfiCstrHoistBlksOk(alTail(blks), seen, bailBm, entry, r, lm, saw)
	} else {
		hr := xaFfiCstrHoistTailOk(alTail(alHead(blks)), r, lm, saw)
		if (!alTruthy(alHead(hr))) {
			return nil
		} else {
			return xaFfiCstrHoistBlksOk(alTail(blks), seen, bailBm, entry, r, lm, alTail(hr))
		}
	}
}

// Find the first arg GPR in `regs` eligible for `mov r, [r + 14]` entry hoisting; returns `(r pre post)` or nil.
// local
func xaFfiCstrFindHoist(regs any, entryXs any, blks any, seen any, bailBm any, entry any, lm any) any {
	if (regs == nil) {
		return nil
	} else {
		r := alHead(regs)
		sp := xaFfiCstrHoistSplit(entryXs, r, nil, nil, entryXs)
		pr := xaFfiCstrHoistTailOk(alTail(sp), r, lm, nil)
		if (alTruthy(alHead(pr)) &&
			alTruthy(xaFfiCstrHoistBlksOk(blks, seen, bailBm, entry, r, lm, alTail(pr)))) {
			return []any{r, alHead(sp), alTail(sp)}
		} else {
			return xaFfiCstrFindHoist(alTail(regs), entryXs, blks, seen, bailBm, entry, lm)
		}
	}
}

// Check one register-only scalar ALU/compare/shift/cmov/setcc instruction against `allowed` GPRs.
// local
func xaFfiCstrAluOkP(ins any, allowed any) any {
	op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
	if (!numberp(op)) {
		return nil
	} else if ((op == 51) || (op == 191) || (op == 267)) {
		return true
	} else if alTruthy(xaBeX64LeafInP(
		op,
		[]any{1, 14, 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 77, 78, 189, 139, 163},
	)) {
		return alAnd(
			xaFfiCstrRegOkP(nth(1, ins), allowed),
			func() any {
				return xaFfiCstrRegOkP(nth(2, ins), allowed)
			},
		)
	} else if alTruthy(xaBeX64LeafInP(
		op,
		[]any{4, 10, 11, 12, 13, 31, 32, 33, 34, 35, 36, 57, 58, 61, 62, 67, 137, 183, 138, 207, 141},
	)) {
		return xaFfiCstrRegOkP(nth(1, ins), allowed)
	} else if (op == 148) {
		return alAnd(
			xaFfiCstrRegOkP(nth(1, ins), allowed),
			func() any {
				return alAnd(
					xaFfiCstrRegOkP(nth(2, ins), allowed),
					func() any {
						return xaFfiCstrRegOkP(nth(3, ins), allowed)
					},
				)
			},
		)
	} else if (op == 76) {
		return alAnd(
			xaFfiCstrRegOkP(nth(2, ins), allowed),
			func() any {
				return xaFfiCstrRegOkP(nth(3, ins), allowed)
			},
		)
	} else if (op == 140) {
		return xaFfiCstrRegOkP(nth(2, ins), allowed)
	} else if (op == 145) {
		return alAnd(
			xaBeX64LeafInP(nth(1, ins), []any{8, 16, 32}),
			func() any {
				return alAnd(
					xaFfiCstrRegOkP(nth(2, ins), allowed),
					func() any {
						return xaFfiCstrRegOkP(nth(3, ins), allowed)
					},
				)
			},
		)
	} else if (op == 16) {
		return alAnd(
			xaFfiCstrRegOkP(nth(1, ins), allowed),
			func() any {
				return alEqual(nth(2, ins), "rt_val_t")
			},
		)
	} else if (op == 15) {
		return alAnd(
			xaFfiCstrRegOkP(nth(1, ins), allowed),
			func() any {
				return alAnd(
					stringp(nth(2, ins)),
					func() any {
						return alOr(
							alAnd((alLen(nth(2, ins)) >= 5), func() any { return stringEqAt(nth(2, ins), 0, "xstr_") }),
							func() any {
								return alAnd((alLen(nth(2, ins)) >= 7), func() any { return stringEqAt(nth(2, ins), 0, "xbx_db_") })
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

// Scan one non-bailout MIR block for reachable successor labels; external tail-jumps and cold bail tails are allowed.
// local
func xaFfiCstrMirSuccs(xs any, lm any, clMap any, acc any) any {
	if (xs == nil) {
		return alCons(acc, true)
	} else if alTruthy(xaFfiCstrMirBailBlkP(xs)) {
		return alCons(acc, nil)
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		if alEqual(op, 21) {
			return alCons(acc, nil)
		} else if (alEqual(op, 7) || alEqual(op, 8)) {
			tg := nth(1, ins)
			if alHas(lm, tg) {
				return alCons(alCons(tg, acc), nil)
			} else if (!(xaFfiCstrMapCallee(tg, clMap) == nil)) {
				return alCons(acc, nil)
			} else {
				return alSym("fail")
			}
		} else if (alEqual(op, 5) || alEqual(op, 6)) {
			if alHas(lm, nth(2, ins)) {
				return xaFfiCstrMirSuccs(alTail(xs), lm, clMap, alCons(nth(2, ins), acc))
			} else {
				return alSym("fail")
			}
		} else {
			return xaFfiCstrMirSuccs(alTail(xs), lm, clMap, acc)
		}
	}
}

// Reachability walk over MIR blocks, treating bailout blocks as terminal leaves.
// local
func xaFfiCstrMirReach(wl any, bm any, nxt any, lm any, clMap any, bailBm any, seen any) any {
	if (wl == nil) {
		return seen
	} else if alTruthy(alGet(seen, alHead(wl))) {
		return xaFfiCstrMirReach(alTail(wl), bm, nxt, lm, clMap, bailBm, seen)
	} else if alTruthy(alGet(bailBm, alHead(wl))) {
		return xaFfiCstrMirReach(alTail(wl), bm, nxt, lm, clMap, bailBm, alPut(seen, alHead(wl), true))
	} else {
		sr := xaFfiCstrMirSuccs(alGet(bm, alHead(wl)), lm, clMap, nil)
		if alEq(sr, alSym("fail")) {
			return alSym("fail")
		} else if (alTruthy(alTail(sr)) && (!(alHas(nxt, alHead(wl))))) {
			return alSym("fail")
		} else {
			return xaFfiCstrMirReach(
				xaRevPrepend(
					alHead(sr),
					func() any { if alTruthy(alTail(sr)) { return alCons(alGet(nxt, alHead(wl)), alTail(wl)) }; return alTail(wl) }(),
				),
				bm,
				nxt,
				lm,
				clMap,
				bailBm,
				alPut(seen, alHead(wl), true),
			)
		}
	}
}

// Check whether a non-entry MIR block unconditionally jumps to a label already marked in `bm` (after optional cold stack-chk/frame setup).
// local
func xaFfiCstrMirJmpBailP(xs any, bm any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaBeX64LeafStackChkP(xs)) {
		return xaFfiCstrMirJmpBailP(alTail(alTail(alTail(xs))), bm)
	} else if (!pairp(alHead(xs))) {
		return nil
	} else {
		op := alHead(alHead(xs))
		if (alEqual(op, 7) || alEqual(op, 8)) {
			return (!(alGet(bm, nth(1, alHead(xs))) == nil))
		} else if (alEqual(op, 5) || alEqual(op, 6) || alEqual(op, 9) || alEqual(op, 21)) {
			return nil
		} else {
			return xaFfiCstrMirJmpBailP(alTail(xs), bm)
		}
	}
}

// Mark every non-entry MIR block that unconditionally executes or jumps to a cold bailout block (2-pass).
// local
func xaFfiCstrMarkBailBlksPass2(blks any, entry any, bm any) any {
	if (blks == nil) {
		return bm
	} else {
		b := alHead(blks)
		lbl := alHead(b)
		return xaFfiCstrMarkBailBlksPass2(
			alTail(blks),
			entry,
			func() any {
				if ((!(alEqual(lbl, entry))) &&
					(!(alTruthy(alGet(bm, lbl)))) &&
					alTruthy(xaFfiCstrMirJmpBailP(alTail(b), bm))) {
					return alPut(bm, lbl, true)
				} else {
					return bm
				}
			}(),
		)
	}
}

// Mark every non-entry MIR block that unconditionally calls/jumps to a bailout routine.
// local
func xaFfiCstrMarkBailBlks(blks any, entry any, bm any) any {
	return xaFfiCstrMarkBailBlksPass2(blks, entry, xaFfiCstrMarkBailBlksP1(blks, entry, bm))
}

// local
func xaFfiCstrMarkBailBlksP1(blks any, entry any, bm any) any {
	if (blks == nil) {
		return bm
	} else {
		b := alHead(blks)
		lbl := alHead(b)
		return xaFfiCstrMarkBailBlksP1(
			alTail(blks),
			entry,
			func() any { if ((!(alEqual(lbl, entry))) && alTruthy(xaFfiCstrMirBailBlkP(alTail(b)))) { return alPut(bm, lbl, true) }; return bm }(),
		)
	}
}

// Emit rewritten byte load (`movzx-rm8` when `idx` is nil, `movzx-rx8` when `idx` is a GPR) onto reversed `acc`.
// local
func xaFfiCstrEmitByteLd(dst any, base any, idx any, disp any, onlyBor any, hreg any, pfx any, cnt any, rest any, tails any, acc any) any {
	nd := alWrap((disp - 14))
	if (numberp(hreg) && alEqual(base, hreg)) {
		ld := func() any {
			if (idx == nil) {
				return []any{38, dst, base, nd}
			} else if (nd == 0) {
				return []any{40, dst, base, idx}
			} else {
				return []any{40, dst, base, idx, nd}
			}
		}()
		return alCons(cnt, alCons(ld, acc))
	} else {
		ld := func() any {
			if (idx == nil) {
				return []any{38, dst, 11, nd}
			} else if (nd == 0) {
				return []any{40, dst, 11, idx}
			} else {
				return []any{40, dst, 11, idx, nd}
			}
		}()
		r11Ok := alOr(
			alEqual(dst, 11),
			func() any {
				return xaFfiCstrRegDeadWl([]any{rest}, 11, tails, map[any]any{})
			},
		)
		if (!alTruthy(r11Ok)) {
			return alSym("fail")
		} else if alEq(onlyBor, true) {
			return alCons(alWrap((cnt + 1)), alCons(ld, alCons([]any{2, 11, base, 14}, acc)))
		} else if (!(alTruthy(xaFfiCstrFlagsDeadP(rest, xaBeX64LeafAllFlags(), tails, map[any]any{})))) {
			return alSym("fail")
		} else {
			lDn := alCat(pfx, alCat("bd_", alStr(cnt)))
			return alCons(alWrap((cnt + 1)), xaRevPrepend(
				[]any{
					[]any{2, 11, base, -2},
					[]any{28, 11, 11},
					[]any{2, 11, base, 14},
					[]any{5, "s", lDn},
					[]any{14, 11, base, 14},
					[]any{0, lDn},
					ld,
				},
				acc,
			))
		}
	}
}

// Emit one reachable non-bailout MIR block's verified/rewritten instructions onto reversed `acc`.
// `cfg` is `(lm cl-map allowed framed-p drop-frame only-bor hreg l-bail pfx tails nxt)`. Returns `(acc cnt ub)` or `'fail`.
// local
func xaFfiCstrEmitInsts(xs any, fall any, cfg any, cnt any, ub any, dead any, acc any) any {
	if (xs == nil) {
		return []any{acc, cnt, ub}
	} else {
		lm := nth(0, cfg)
		clMap := nth(1, cfg)
		allowed := nth(2, cfg)
		framedP := nth(3, cfg)
		dropFr := nth(4, cfg)
		onlyBor := nth(5, cfg)
		hreg := nth(6, cfg)
		lBail := nth(7, cfg)
		pfx := nth(8, cfg)
		tails := nth(9, cfg)
		ins := alHead(xs)
		rest := alTail(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		if alTruthy(dead) {
			return xaFfiCstrEmitInsts(
				rest,
				fall,
				cfg,
				cnt,
				ub,
				true,
				func() any { if (alEqual(ins, []any{51}) || alEqual(ins, []any{191}) || alEqual(ins, []any{267})) { return alCons(ins, acc) }; return acc }(),
			)
		} else if alTruthy(xaFfiCstrMirBailBlkP(xs)) {
			return []any{alCons([]any{7, lBail}, acc), cnt, true}
		} else if (alTruthy(dropFr) &&
			alEqual(op, 9) &&
			pairp(rest) &&
			alEqual(alHead(rest), []any{1, 4, 5}) &&
			pairp(alTail(rest)) &&
			alEqual(nth(1, rest), []any{19, 5}) &&
			pairp(alTail(alTail(rest))) &&
			alEqual(nth(2, rest), []any{21})) {
			mp := xaFfiCstrMapCallee(nth(1, ins), clMap)
			if (mp == nil) {
				return alSym("fail")
			} else {
				return xaFfiCstrEmitInsts(
					alTail(alTail(alTail(rest))),
					fall,
					cfg,
					cnt,
					ub,
					true,
					alCons([]any{7, mp}, acc),
				)
			}
		} else if (alTruthy(framedP) &&
			alEqual(ins, []any{1, 4, 5}) &&
			pairp(rest) &&
			alEqual(alHead(rest), []any{19, 5}) &&
			pairp(alTail(rest))) {
			ex := nth(1, rest)
			eop := func() any { if pairp(ex) { return alHead(ex) }; return nil }()
			acc1 := func() any { if alTruthy(dropFr) { return acc }; return alCons([]any{19, 5}, alCons([]any{1, 4, 5}, acc)) }()
			if alEqual(eop, 21) {
				return xaFfiCstrEmitInsts(alTail(alTail(rest)), fall, cfg, cnt, ub, true, alCons(ex, acc1))
			} else if alEqual(eop, 7) {
				mp := xaFfiCstrMapCallee(nth(1, ex), clMap)
				if (mp == nil) {
					return alSym("fail")
				} else {
					return xaFfiCstrEmitInsts(alTail(alTail(rest)), fall, cfg, cnt, ub, true, alCons([]any{7, mp}, acc1))
				}
			} else {
				return alSym("fail")
			}
		} else if ((!alTruthy(framedP)) && alEqual(op, 21)) {
			return xaFfiCstrEmitInsts(rest, fall, cfg, cnt, ub, true, alCons(ins, acc))
		} else if (alEqual(op, 7) || alEqual(op, 8)) {
			tg := nth(1, ins)
			if alHas(lm, tg) {
				return xaFfiCstrEmitInsts(rest, fall, cfg, cnt, ub, true, alCons([]any{7, alGet(lm, tg)}, acc))
			} else if ((!alTruthy(framedP)) && (!(xaFfiCstrMapCallee(tg, clMap) == nil))) {
				return xaFfiCstrEmitInsts(
					rest,
					fall,
					cfg,
					cnt,
					ub,
					true,
					alCons([]any{7, xaFfiCstrMapCallee(tg, clMap)}, acc),
				)
			} else {
				return alSym("fail")
			}
		} else if (alEqual(op, 5) || alEqual(op, 6)) {
			if (stringp(nth(1, ins)) && alHas(lm, nth(2, ins))) {
				return xaFfiCstrEmitInsts(
					rest,
					fall,
					cfg,
					cnt,
					ub,
					nil,
					alCons([]any{5, nth(1, ins), alGet(lm, nth(2, ins))}, acc),
				)
			} else {
				return alSym("fail")
			}
		} else if (alTruthy(framedP) && (!alTruthy(dropFr)) && alEqual(op, 9)) {
			mp := xaFfiCstrMapCallee(nth(1, ins), clMap)
			if (mp == nil) {
				return alSym("fail")
			} else {
				return xaFfiCstrEmitInsts(
					rest,
					fall,
					cfg,
					cnt,
					true,
					nil,
					alCons([]any{5, "e", lBail}, alCons([]any{10, 0, 15}, alCons([]any{9, mp}, acc))),
				)
			}
		} else if alEqual(op, 2) {
			d := nth(1, ins)
			b := nth(2, ins)
			disp := nth(3, ins)
			if (alTruthy(xaFfiCstrRegOkP(d, allowed)) &&
				numberp(disp) &&
				((alTruthy(framedP) && (!alTruthy(dropFr)) && alEqual(b, 5) && (disp < 0)) ||
					(alTruthy(xaFfiCstrRegOkP(b, allowed)) &&
						(alEqual(disp, 6) || (alEqual(d, b) && alEqual(b, hreg) && alEqual(disp, 14)))))) {
				return xaFfiCstrEmitInsts(rest, fall, cfg, cnt, ub, nil, alCons(ins, acc))
			} else {
				return alSym("fail")
			}
		} else if alEqual(op, 3) {
			if (alTruthy(framedP) &&
				(!alTruthy(dropFr)) &&
				alEqual(nth(1, ins), 5) &&
				numberp(nth(2, ins)) &&
				(nth(2, ins) < 0) &&
				alTruthy(xaFfiCstrRegOkP(nth(3, ins), allowed))) {
				return xaFfiCstrEmitInsts(rest, fall, cfg, cnt, ub, nil, alCons(ins, acc))
			} else {
				return alSym("fail")
			}
		} else if alEqual(op, 142) {
			if (alTruthy(framedP) &&
				(!alTruthy(dropFr)) &&
				alEqual(nth(1, ins), 5) &&
				numberp(nth(2, ins)) &&
				(nth(2, ins) < 0) &&
				numberp(nth(3, ins))) {
				return xaFfiCstrEmitInsts(rest, fall, cfg, cnt, ub, nil, alCons(ins, acc))
			} else {
				return alSym("fail")
			}
		} else if (alEqual(op, 70) &&
			alEqual(nth(2, ins), 320) &&
			alTruthy(xaFfiCstrRegOkP(nth(1, ins), allowed))) {
			return xaFfiCstrEmitInsts(rest, fall, cfg, cnt, ub, nil, alCons([]any{4, nth(1, ins), 3}, acc))
		} else if alEqual(op, 38) {
			d := nth(1, ins)
			b := nth(2, ins)
			disp := nth(3, ins)
			if (alEq(onlyBor, alSym("raw")) &&
				alTruthy(xaFfiCstrRegOkP(d, allowed)) &&
				alTruthy(xaFfiCstrRegOkP(b, allowed)) &&
				numberp(disp) &&
				(alEqual(disp, 0) || (disp >= 14))) {
				return xaFfiCstrEmitInsts(rest, fall, cfg, cnt, ub, nil, alCons(ins, acc))
			} else if ((!(alEq(onlyBor, alSym("raw")))) &&
				alTruthy(xaFfiCstrRegOkP(d, allowed)) &&
				alTruthy(xaFfiCstrRegOkP(b, allowed)) &&
				(!(alEqual(b, 11))) &&
				numberp(disp) &&
				(disp >= 14)) {
				br := xaFfiCstrEmitByteLd(
					d,
					b,
					nil,
					disp,
					onlyBor,
					hreg,
					pfx,
					cnt,
					xaAppendFast(rest, fall),
					tails,
					acc,
				)
				if alEq(br, alSym("fail")) {
					return alSym("fail")
				} else {
					return xaFfiCstrEmitInsts(rest, fall, cfg, alHead(br), ub, nil, alTail(br))
				}
			} else {
				return alSym("fail")
			}
		} else if alEqual(op, 40) {
			d := nth(1, ins)
			b := nth(2, ins)
			ix := nth(3, ins)
			disp := func() any { if pairp(alTail(alTail(alTail(alTail(ins))))) { return nth(4, ins) }; return 0 }()
			if (alEq(onlyBor, alSym("raw")) &&
				alTruthy(xaFfiCstrRegOkP(d, allowed)) &&
				alTruthy(xaFfiCstrRegOkP(b, allowed)) &&
				alTruthy(xaFfiCstrRegOkP(ix, allowed)) &&
				numberp(disp) &&
				(alEqual(disp, 0) || (disp >= 14))) {
				return xaFfiCstrEmitInsts(rest, fall, cfg, cnt, ub, nil, alCons(ins, acc))
			} else if ((!(alEq(onlyBor, alSym("raw")))) &&
				alTruthy(xaFfiCstrRegOkP(d, allowed)) &&
				alTruthy(xaFfiCstrRegOkP(b, allowed)) &&
				alTruthy(xaFfiCstrRegOkP(ix, allowed)) &&
				(!(alEqual(b, 11))) &&
				(!(alEqual(ix, 11))) &&
				numberp(disp) &&
				(disp >= 14)) {
				br := xaFfiCstrEmitByteLd(
					d,
					b,
					ix,
					disp,
					onlyBor,
					hreg,
					pfx,
					cnt,
					xaAppendFast(rest, fall),
					tails,
					acc,
				)
				if alEq(br, alSym("fail")) {
					return alSym("fail")
				} else {
					return xaFfiCstrEmitInsts(rest, fall, cfg, alHead(br), ub, nil, alTail(br))
				}
			} else {
				return alSym("fail")
			}
		} else if alTruthy(xaFfiCstrAluOkP(ins, allowed)) {
			return xaFfiCstrEmitInsts(rest, fall, cfg, cnt, ub, nil, alCons(ins, acc))
		} else {
			return alSym("fail")
		}
	}
}

// Emit all reachable blocks of one cloned MIR function onto reversed `acc`, replacing bailout blocks with `jmp l-bail`.
// local
func xaFfiCstrEmitBlks(blks any, seen any, bailBm any, cfg any, proIr any, entry any, cnt any, ub any, acc any) any {
	if (blks == nil) {
		return []any{acc, ub}
	} else if (alGet(seen, alHead(alHead(blks))) == nil) {
		return xaFfiCstrEmitBlks(alTail(blks), seen, bailBm, cfg, proIr, entry, cnt, ub, acc)
	} else {
		b := alHead(blks)
		lbl := alHead(b)
		lm := nth(0, cfg)
		lBail := nth(7, cfg)
		tails := nth(9, cfg)
		nxt := nth(10, cfg)
		fall := func() any { if alHas(nxt, lbl) { return alCons([]any{0, alGet(nxt, lbl)}, alGet(tails, alGet(nxt, lbl))) }; return nil }()
		acc0 := alCons([]any{0, alGet(lm, lbl)}, acc)
		acc1 := func() any { if alEqual(lbl, entry) { return xaRevPrepend(proIr, acc0) }; return acc0 }()
		if alTruthy(alGet(bailBm, lbl)) {
			return xaFfiCstrEmitBlks(
				alTail(blks),
				seen,
				bailBm,
				cfg,
				proIr,
				entry,
				cnt,
				true,
				alCons([]any{7, lBail}, acc1),
			)
		} else {
			r := xaFfiCstrEmitInsts(alTail(b), fall, cfg, cnt, ub, nil, acc1)
			if alEq(r, alSym("fail")) {
				return alSym("fail")
			} else {
				return xaFfiCstrEmitBlks(
					alTail(blks),
					seen,
					bailBm,
					cfg,
					proIr,
					entry,
					nth(1, r),
					nth(2, r),
					nth(0, r),
				)
			}
		}
	}
}

// Append callee-saved restores `(mov r, [rbp + off])` onto reversed `acc`.
// local
func xaFfiCstrRestoreCsaves(pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		return xaFfiCstrRestoreCsaves(
			alTail(pairs),
			alCons([]any{2, alHead(alHead(pairs)), 5, alTail(alHead(pairs))}, acc),
		)
	}
}

// Verify and clone one x86-64 MIR function for the zero-copy `c-str` leaf closure; returns IR list or nil.
func xaFfiCstrCloneOne(hlbl any, uIr any, clMap any, onlyBor any, cregs any, lCl any, pfx any) any {
	ir := xaNormInsts(uIr)
	body0 := func() any { if (pairp(ir) && alEqual(alHead(ir), []any{0, hlbl})) { return xaBeX64LeafStripGs224(xaBeX64LeafStripDbg(alTail(ir), nil), nil) }; return alSym("fail") }()
	lm := func() any { if alEq(body0, alSym("fail")) { return alSym("fail") }; return xaBeX64LeafLabelMap(body0, hlbl, pfx, map[any]any{}, map[any]any{}) }()
	sd := alAnd((!(alEq(lm, alSym("fail")))), func() any { return xaBeX64LeafStackChkP(body0) })
	body1 := func() any {
		if alEq(lm, alSym("fail")) {
			return alSym("fail")
		} else if alTruthy(sd) {
			return alTail(alTail(alTail(body0)))
		} else {
			return body0
		}
	}()
	tails0 := func() any { if alEq(body1, alSym("fail")) { return nil }; return xaBeX64LeafLabelTails(body1, map[any]any{}) }()
	sgOk := alOr(
		(!alTruthy(sd)),
		func() any {
			return alAnd(
				xaFfiCstrFlagsDeadP(body1, xaBeX64LeafAllFlags(), tails0, map[any]any{}),
				func() any {
					return xaFfiCstrRegDeadWl([]any{body1}, 11, tails0, map[any]any{})
				},
			)
		},
	)
	pro := func() any { if (alEq(body1, alSym("fail")) || (!alTruthy(sgOk)) || alTruthy(xaBeX64LeafRefsP(body1, hlbl))) { return alSym("fail") }; return xaFfiCstrParsePrologue(body1) }()
	if alEq(pro, alSym("fail")) {
		return nil
	} else {
		framedP := nth(0, pro)
		saved := nth(1, pro)
		proIr0 := nth(2, pro)
		rest0 := nth(3, pro)
		tails1 := xaBeX64LeafLabelTails(rest0, map[any]any{})
		rest := func() any { if (cregs == nil) { return rest0 }; return xaFfiCstrStripTag2(rest0, cregs, tails1, nil) }()
		allowed := xaFfiCstrSavedRegs(saved, nil)
		blks0 := xaBeX64LeafSplit(rest, hlbl, nil, nil)
		bm0 := xaBeX64LeafBlkMap(blks0, map[any]any{})
		nxt0 := xaBeX64LeafNextMap(blks0, map[any]any{})
		bailBm := xaFfiCstrMarkBailBlks(blks0, hlbl, map[any]any{})
		seen := xaFfiCstrMirReach([]any{hlbl}, bm0, nxt0, lm, clMap, bailBm, map[any]any{})
		dropFr := alAnd(
			framedP,
			func() any {
				return alAnd(
					(saved == nil),
					func() any {
						return alAnd(
							(!(alEq(seen, alSym("fail")))),
							func() any {
								return xaFfiCstrEmptyFrameOkP(blks0, seen, bailBm, clMap)
							},
						)
					},
				)
			},
		)
		proIr := func() any { if alTruthy(dropFr) { return nil }; return proIr0 }()
		hoist := func() any {
			if (alEq(onlyBor, true) && (!(alEq(seen, alSym("fail"))))) {
				return xaFfiCstrFindHoist(
					[]any{7, 6, 2, 1, 8, 9},
					alTail(alHead(blks0)),
					blks0,
					seen,
					bailBm,
					hlbl,
					lm,
				)
			} else {
				return nil
			}
		}()
		hreg := func() any { if (hoist == nil) { return nil }; return nth(0, hoist) }()
		blks := func() any { if (hoist == nil) { return blks0 }; return alCons(alCons(hlbl, xaAppendFast(nth(1, hoist), alCons([]any{2, hreg, hreg, 14}, nth(2, hoist)))), alTail(blks0)) }()
		lBail := alCat(pfx, "bail")
		tails := xaBeX64LeafLabelTails(rest, map[any]any{})
		cfg := []any{
			alPut(lm, hlbl, lCl),
			clMap,
			allowed,
			framedP,
			dropFr,
			onlyBor,
			hreg,
			lBail,
			pfx,
			tails,
			nxt0,
		}
		er := func() any { if alEq(seen, alSym("fail")) { return alSym("fail") }; return xaFfiCstrEmitBlks(blks, seen, bailBm, cfg, proIr, hlbl, 0, nil, nil) }()
		if alEq(er, alSym("fail")) {
			return nil
		} else {
			racc0 := nth(0, er)
			ub := nth(1, er)
			racc := func() any {
				if (!alTruthy(ub)) {
					return racc0
				} else {
					b0 := alCons([]any{4, 0, 15}, alCons([]any{0, lBail}, racc0))
					if (alTruthy(framedP) && (!alTruthy(dropFr))) {
						return alCons([]any{21}, alCons([]any{19, 5}, alCons([]any{1, 4, 5}, xaFfiCstrRestoreCsaves(saved, b0))))
					} else {
						return alCons([]any{21}, b0)
					}
				}
			}()
			if alTruthy(xaBeX64LeafEndsP(racc)) {
				return reverse(racc)
			} else {
				return nil
			}
		}
	}
}

