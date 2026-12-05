// [Alien pure view (go) | 78 fns, 0 structs | 1 effectful]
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer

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
	return nth(0, r)
}

// Return the relocation kind symbol (x64-plt32, x64-pc32, a64-call26, a64-adrp, etc.).
func xaObjTrKind(r any) any {
	return nth(1, r)
}

// Return the target section/binding symbol (ext, text, data, bss).
func xaObjTrSkind(r any) any {
	return nth(2, r)
}

// Return the logical target symbol name string.
func xaObjTrSname(r any) any {
	return nth(3, r)
}

// Return the signed byte addend of a text relocation record.
func xaObjTrAddend(r any) any {
	return nth(4, r)
}

// Return the byte offset of the instruction immediately following this relocation.
func xaObjTrNextoff(r any) any {
	return nth(5, r)
}

// Construct one .data 64-bit pointer relocation record: (off sym-kind sym-name addend).
func xaObjMkDreloc(off any, symKind any, symName any, addend any) any {
	return []any{off, symKind, symName, addend}
}

// Return the byte offset inside .data of a data relocation record.
func xaObjDrOff(r any) any {
	return nth(0, r)
}

// Return the target section/binding symbol (ext, text, data, bss).
func xaObjDrSkind(r any) any {
	return nth(1, r)
}

// Return the logical target symbol name string.
func xaObjDrSname(r any) any {
	return nth(2, r)
}

// Return the signed byte addend of a data relocation record.
func xaObjDrAddend(r any) any {
	return nth(3, r)
}

// Construct one symbol definition record: (name sec off size kind).
func xaObjMkSym(name any, sec any, off any, size any, kind any) any {
	return []any{name, sec, off, size, kind}
}

// Return the symbol name string of a symbol definition record.
func xaObjSymName(s any) any {
	return nth(0, s)
}

// Return the section symbol (text, data, bss) of a symbol definition record.
func xaObjSymSec(s any) any {
	return nth(1, s)
}

// Return the section-relative byte offset of a symbol definition record.
func xaObjSymOff(s any) any {
	return nth(2, s)
}

// Return the byte size of a symbol definition record.
func xaObjSymSize(s any) any {
	return nth(3, s)
}

// Return the symbol kind (func or obj) of a symbol definition record.
func xaObjSymKind(s any) any {
	return nth(4, s)
}

// Return the optional human-readable display name of a symbol definition record, falling back to its internal name.
func xaObjSymDisplayName(s any) any {
	if (xaListLen(s) >= 6) {
		return nth(5, s)
	} else {
		return nth(0, s)
	}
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

// Emit n zero bytes onto reversed byte accumulator.
func xaObjElfPushZeros(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaObjElfPushZeros(alWrap((n - 1)), alCons(0, acc))
	}
}

// Push ASCII/raw bytes of string s onto reversed byte accumulator, optionally followed by a NUL terminator.
func xaObjElfPushStrLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaObjElfPushStrLoop(s, alWrap((i + 1)), n, alCons(alAt(s, i), acc))
	}
}

// Push string bytes with a trailing NUL byte onto reversed byte accumulator.
func xaObjElfPushCstr(s any, acc any) any {
	return alCons(0, xaObjElfPushStrLoop(s, 0, alLen(s), acc))
}

// Push a byte list in forward order onto reversed byte accumulator.
func xaObjElfPushBytesList(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaObjElfPushBytesList(alTail(xs), alCons((alHead(xs) & 255), acc))
	}
}

// Normalize raw section payload (list of byte ints, binary string, or vec) into a reversed byte accumulator.
func xaObjElfPushVecLoop(v any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaObjElfPushVecLoop(v, alWrap((i + 1)), n, alCons((alVecRef(v, i) & 255), acc))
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

// Append a section payload (list, string, or vec) onto reversed byte accumulator.
func xaObjElfPushPayload(p any, acc any) any {
	if (p == nil) {
		return acc
	} else if pairp(p) {
		return xaObjElfPushBytesList(p, acc)
	} else if stringp(p) {
		return xaObjElfPushStrLoop(p, 0, alLen(p), acc)
	} else if vecp(p) {
		return xaObjElfPushVecLoop(p, 0, alLen(p), acc)
	} else {
		panic("xa-obj-elf-emit: unsupported section payload")
	}
}

// Round n up to a multiple of align (power of two).
func xaObjElfAlign(n any, align any) any {
	mask := alWrap((align - 1))
	return (alWrap((n + mask)) & alWrap((0 - align)))
}

// Map logical section symbol (text, data, bss) to its ELF64 section header index (1, 2, 3).
func xaObjElfSecShndx(sec any) any {
	if (alEq(sec, alSym("text")) || alEqual(sec, "text")) {
		return 1
	} else if (alEq(sec, alSym("data")) || alEqual(sec, "data")) {
		return 2
	} else if (alEq(sec, alSym("bss")) || alEqual(sec, "bss")) {
		return 3
	} else {
		panic(alCat("xa-obj-elf-emit: invalid section ", alStr(sec)))
	}
}

// Return byte size of section sec from (text-sz data-sz bss-sz).
func xaObjElfSecSize(sec any, textSz any, dataSz any, bssSz any) any {
	if (alEq(sec, alSym("text")) || alEqual(sec, "text")) {
		return textSz
	} else if (alEq(sec, alSym("data")) || alEqual(sec, "data")) {
		return dataSz
	} else if (alEq(sec, alSym("bss")) || alEqual(sec, "bss")) {
		return bssSz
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

// Insert string into sorted unique list using xa-str-cmp.
func xaObjElfInsertSorted(s any, xs any, acc any) any {
	if (xs == nil) {
		return xaRevPrepend(acc, []any{s})
	} else if alEqual(s, alHead(xs)) {
		return xaRevPrepend(acc, xs)
	} else if (xaStrCmp(s, alHead(xs)) < 0) {
		return xaRevPrepend(acc, alCons(s, xs))
	} else {
		return xaObjElfInsertSorted(s, alTail(xs), alCons(alHead(xs), acc))
	}
}

// Deduplicate and sort external symbol name strings deterministically.
func xaObjElfSortUniqueStrs(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaObjElfSortUniqueStrs(alTail(xs), xaObjElfInsertSorted(alHead(xs), acc, nil))
	}
}

// Build a lookup map of local-defs (name -> sym-rec) and validate section bounds.
func xaObjElfIndexLocals(defs any, textSz any, dataSz any, bssSz any, m any) any {
	if (defs == nil) {
		return m
	} else {
		d := alHead(defs)
		nm := xaObjSymName(d)
		sec := xaObjSymSec(d)
		off := xaObjSymOff(d)
		sz := xaObjSymSize(d)
		lim := xaObjElfSecSize(sec, textSz, dataSz, bssSz)
		if ((off < 0) || (off > lim) || (sz < 0) || ((off + sz) > lim)) {
			panic(alCat("xa-obj-elf-emit: local symbol out of section bounds: ", nm))
		} else {
			return xaObjElfIndexLocals(alTail(defs), textSz, dataSz, bssSz, alPut(m, nm, d))
		}
	}
}

// Validate global-defs for duplicates and section bounds, returning a set map of global names.
func xaObjElfCheckGlobals(defs any, textSz any, dataSz any, bssSz any, seen any) any {
	if (defs == nil) {
		return seen
	} else {
		d := alHead(defs)
		nm := xaObjSymName(d)
		sec := xaObjSymSec(d)
		off := xaObjSymOff(d)
		sz := xaObjSymSize(d)
		lim := xaObjElfSecSize(sec, textSz, dataSz, bssSz)
		if alHas(seen, nm) {
			panic(alCat("xa-obj-elf-emit: duplicate global symbol: ", nm))
		} else if ((off < 0) || (off > lim) || (sz < 0) || ((off + sz) > lim)) {
			panic(alCat("xa-obj-elf-emit: global symbol out of section bounds: ", nm))
		} else {
			return xaObjElfCheckGlobals(alTail(defs), textSz, dataSz, bssSz, alPut(seen, nm, true))
		}
	}
}

// Verify no external symbol collides with a defined global symbol.
func xaObjElfCheckExts(exts any, gseen any) any {
	if (exts == nil) {
		return true
	} else if alHas(gseen, alHead(exts)) {
		panic(alCat("xa-obj-elf-emit: external symbol collides with global definition: ", alHead(exts)))
	} else {
		return xaObjElfCheckExts(alTail(exts), gseen)
	}
}

// Intern a symbol name into the .strtab builder state (off-map . (next-off . rev-bytes)).
func xaObjElfStrtabAdd(s any, st any) any {
	om := alHead(st)
	hit := alGet(om, s)
	if (!(hit == nil)) {
		return alCons(hit, st)
	} else {
		rest := alTail(st)
		off := alHead(rest)
		rbytes := alTail(rest)
		nbytes := xaObjElfPushCstr(s, rbytes)
		noff := alWrap((off + alWrap((alLen(s) + 1))))
		return alCons(off, alCons(alPut(om, s, off), alCons(noff, nbytes)))
	}
}

// Encode one 24-byte Elf64_Sym entry onto reversed byte accumulator.
func xaObjElfPushSym(stName any, stInfo any, stOther any, stShndx any, stValue any, stSize any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjElfPushU32(stName, __th_1)
	__th_3 := alCons((stInfo & 255), __th_2)
	__th_4 := alCons((stOther & 255), __th_3)
	__th_5 := xaObjElfPushU16(stShndx, __th_4)
	__th_6 := xaObjElfPushU64(stValue, __th_5)
	return xaObjElfPushU64(stSize, __th_6)
}

// Append local or global defined symbols to .symtab and .strtab, returning (rev-sym-bytes . strtab-st).
func xaObjElfEmitDefSyms(defs any, bind any, symAcc any, strSt any) any {
	if (defs == nil) {
		return alCons(symAcc, strSt)
	} else {
		d := alHead(defs)
		nm := func() any { if (bind == 0) { return xaObjSymDisplayName(d) }; return xaObjSymName(d) }()
		shndx := xaObjElfSecShndx(xaObjSymSec(d))
		off := xaObjSymOff(d)
		sz := xaObjSymSize(d)
		stt := xaObjElfSymType(xaObjSymKind(d))
		info := (alWrap(alShl(bind, 4)) | stt)
		sr := xaObjElfStrtabAdd(nm, strSt)
		nsym := xaObjElfPushSym(alHead(sr), info, 0, shndx, off, sz, symAcc)
		return xaObjElfEmitDefSyms(alTail(defs), bind, nsym, alTail(sr))
	}
}

// Append undefined external symbols to .symtab and .strtab, recording name -> symtab index.
func xaObjElfEmitExtSyms(exts any, idx any, extIdxM any, symAcc any, strSt any) any {
	if (exts == nil) {
		return []any{extIdxM, symAcc, strSt}
	} else {
		nm := alHead(exts)
		sr := xaObjElfStrtabAdd(nm, strSt)
		nsym := xaObjElfPushSym(alHead(sr), 16, 0, 0, 0, 0, symAcc)
		return xaObjElfEmitExtSyms(alTail(exts), alWrap((idx + 1)), alPut(extIdxM, nm, idx), nsym, alTail(sr))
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

// Encode one x86-64 .text relocation record onto reversed .rela.text byte accumulator.
func xaObjElfEmitX64Treloc(r any, textSz any, localM any, extIdxM any, acc any) any {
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
			return xaObjElfPushRela(off, sidx, 4, ra, acc)
		} else {
			lr := xaObjElfResolveLocal(skind, sname, localM)
			ra := alWrap(((alTail(lr) + addend) - delta))
			xaObjElfChkPicAddend(ra, sname)
			return xaObjElfPushRela(off, alHead(lr), 4, ra, acc)
		}
	} else if (alEq(kind, alSym("x64-pc32")) || alEqual(kind, "x64-pc32")) {
		if (alEq(skind, alSym("ext")) || alEqual(skind, "ext")) {
			sidx := xaObjElfResolveExt(sname, extIdxM)
			ra := alWrap((addend - delta))
			xaObjElfChkPicAddend(ra, sname)
			return xaObjElfPushRela(off, sidx, 2, ra, acc)
		} else {
			lr := xaObjElfResolveLocal(skind, sname, localM)
			ra := alWrap(((alTail(lr) + addend) - delta))
			xaObjElfChkPicAddend(ra, sname)
			return xaObjElfPushRela(off, alHead(lr), 2, ra, acc)
		}
	} else {
		panic(alCat("xa-obj-elf-emit: unsupported x86-64 text reloc kind: ", alStr(kind)))
	}
}

// Encode one AArch64 .text relocation record onto reversed .rela.text byte accumulator.
func xaObjElfEmitA64Treloc(r any, textSz any, localM any, extIdxM any, acc any) any {
	off := xaObjTrOff(r)
	kind := xaObjTrKind(r)
	skind := xaObjTrSkind(r)
	sname := xaObjTrSname(r)
	addend := xaObjTrAddend(r)
	if ((off < 0) || ((off + 4) > textSz) || (!((off & 3) == 0))) {
		panic(alCat("xa-obj-elf-emit: AArch64 text reloc offset invalid/unaligned: ", alStr(off)))
	} else if (alEq(kind, alSym("a64-call26")) ||
		alEqual(kind, "a64-call26") ||
		alEq(kind, alSym("a64-jump26")) ||
		alEqual(kind, "a64-jump26")) {
		rtype := func() any { if (alEq(kind, alSym("a64-call26")) || alEqual(kind, "a64-call26")) { return 283 }; return 282 }()
		sidx := func() any { if (alEq(skind, alSym("ext")) || alEqual(skind, "ext")) { return xaObjElfResolveExt(sname, extIdxM) }; return alHead(xaObjElfResolveLocal(skind, sname, localM)) }()
		ra := func() any { if (alEq(skind, alSym("ext")) || alEqual(skind, "ext")) { return addend }; return (alTail(xaObjElfResolveLocal(skind, sname, localM)) + addend) }()
		xaObjElfChkPicAddend(ra, sname)
		return xaObjElfPushRela(off, sidx, rtype, ra, acc)
	} else if (alEq(kind, alSym("a64-adrp")) ||
		alEqual(kind, "a64-adrp") ||
		alEq(kind, alSym("a64-add-lo12")) ||
		alEqual(kind, "a64-add-lo12") ||
		alEq(kind, alSym("a64-ldst64-lo12")) ||
		alEqual(kind, "a64-ldst64-lo12") ||
		alEq(kind, alSym("a64-ldst32-lo12")) ||
		alEqual(kind, "a64-ldst32-lo12") ||
		alEq(kind, alSym("a64-ldst16-lo12")) ||
		alEqual(kind, "a64-ldst16-lo12") ||
		alEq(kind, alSym("a64-ldst8-lo12")) ||
		alEqual(kind, "a64-ldst8-lo12")) {
		lr := xaObjElfResolveLocal(skind, sname, localM)
		sidx := alHead(lr)
		ra := (alTail(lr) + addend)
		rtype := func() any {
			if (alEq(kind, alSym("a64-adrp")) || alEqual(kind, "a64-adrp")) {
				return 275
			} else if (alEq(kind, alSym("a64-add-lo12")) || alEqual(kind, "a64-add-lo12")) {
				return 277
			} else if (alEq(kind, alSym("a64-ldst64-lo12")) || alEqual(kind, "a64-ldst64-lo12")) {
				if (!((ra & 7) == 0)) {
					panic(alCat("xa-obj-elf-emit: misaligned 8B target for a64-ldst64-lo12: ", sname))
				} else {
					return 286
				}
			} else if (alEq(kind, alSym("a64-ldst32-lo12")) || alEqual(kind, "a64-ldst32-lo12")) {
				if (!((ra & 3) == 0)) {
					panic(alCat("xa-obj-elf-emit: misaligned 4B target for a64-ldst32-lo12: ", sname))
				} else {
					return 285
				}
			} else if (alEq(kind, alSym("a64-ldst16-lo12")) || alEqual(kind, "a64-ldst16-lo12")) {
				if (!((ra & 1) == 0)) {
					panic(alCat("xa-obj-elf-emit: misaligned 2B target for a64-ldst16-lo12: ", sname))
				} else {
					return 284
				}
			} else {
				return 278
			}
		}()
		xaObjElfChkPicAddend(ra, sname)
		return xaObjElfPushRela(off, sidx, rtype, ra, acc)
	} else {
		panic(alCat("xa-obj-elf-emit: unsupported AArch64 text reloc kind: ", alStr(kind)))
	}
}

// Encode all .text relocations into reversed .rela.text byte list.
func xaObjElfEmitTrelocs(trelocs any, isX64 any, textSz any, localM any, extIdxM any, acc any) any {
	if (trelocs == nil) {
		return acc
	} else {
		nacc := func() any { if alTruthy(isX64) { return xaObjElfEmitX64Treloc(alHead(trelocs), textSz, localM, extIdxM, acc) }; return xaObjElfEmitA64Treloc(alHead(trelocs), textSz, localM, extIdxM, acc) }()
		return xaObjElfEmitTrelocs(alTail(trelocs), isX64, textSz, localM, extIdxM, nacc)
	}
}

// Encode all .data 64-bit pointer relocations into reversed .rela.data byte list.
func xaObjElfEmitDrelocs(drelocs any, rtype any, dataSz any, localM any, extIdxM any, acc any) any {
	if (drelocs == nil) {
		return acc
	} else {
		r := alHead(drelocs)
		off := xaObjDrOff(r)
		skind := xaObjDrSkind(r)
		sname := xaObjDrSname(r)
		addend := xaObjDrAddend(r)
		if ((off < 0) || ((off + 8) > dataSz)) {
			panic(alCat("xa-obj-elf-emit: data reloc offset out of bounds: ", alStr(off)))
		} else {
			nacc := func() any {
				if (alEq(skind, alSym("ext")) || alEqual(skind, "ext")) {
					return xaObjElfPushRela(off, xaObjElfResolveExt(sname, extIdxM), rtype, addend, acc)
				} else {
					lr := xaObjElfResolveLocal(skind, sname, localM)
					return xaObjElfPushRela(off, alHead(lr), rtype, (alTail(lr) + addend), acc)
				}
			}()
			return xaObjElfEmitDrelocs(alTail(drelocs), rtype, dataSz, localM, extIdxM, nacc)
		}
	}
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
	__th_10 := xaObjElfPushZeros(8, __th_9)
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

// Filter out local-defs whose internal names are already exported in global-defs, plus private .L* labels,
// so .symtab has no duplicate LOCAL+GLOBAL entries or trampoline label bloat.
func xaObjElfFilterLocals(defs any, gseen any, acc any) any {
	if (defs == nil) {
		return reverse(acc)
	} else {
		d := alHead(defs)
		nm := xaObjSymName(d)
		return xaObjElfFilterLocals(
			alTail(defs),
			gseen,
			func() any { if (alHas(gseen, nm) || alTruthy(xaObjElfPrivateLblP(nm))) { return acc }; return alCons(d, acc) }(),
		)
	}
}

// Emit a standard ELF64 relocatable object (ET_REL) byte list from an ObjBundle (x86-64 or AArch64).
func xaObjElfEmit(bundle any) any {
	arch := xaObjBArch(bundle)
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
	textP := xaObjBText(bundle)
	dataP := xaObjBData(bundle)
	textSz := xaObjElfPayloadLen(textP)
	dataSz := xaObjElfPayloadLen(dataP)
	bssSz := xaObjBBss(bundle)
	_ = func() any { if ((bssSz < 0) || (textSz > 2147483647) || (dataSz > 2147483647) || (bssSz > 2147483647)) { return func() any { panic("xa-obj-elf-emit: section size exceeds small-PIC 2 GiB limit") }() }; return true }()
	localDefs := xaObjBLocals(bundle)
	globalDefs := xaObjBGlobals(bundle)
	extSyms := xaObjElfSortUniqueStrs(xaObjBExts(bundle), nil)
	localM := xaObjElfIndexLocals(localDefs, textSz, dataSz, bssSz, map[any]any{})
	gseen := xaObjElfCheckGlobals(globalDefs, textSz, dataSz, bssSz, map[any]any{})
	_ = xaObjElfCheckExts(extSyms, gseen)
	emitLocals := xaObjElfFilterLocals(localDefs, gseen, nil)
	strSt0 := alCons(map[any]any{}, alCons(1, []any{0}))
	sym0 := func() any {
		__th_1 := nil
		__th_2 := xaObjElfPushSym(0, 0, 0, 0, 0, 0, __th_1)
		__th_3 := xaObjElfPushSym(0, 3, 0, 1, 0, 0, __th_2)
		__th_4 := xaObjElfPushSym(0, 3, 0, 2, 0, 0, __th_3)
		return xaObjElfPushSym(0, 3, 0, 3, 0, 0, __th_4)
	}()
	locR := xaObjElfEmitDefSyms(emitLocals, 0, sym0, strSt0)
	firstGlobal := alWrap((4 + xaListLen(emitLocals)))
	globR := xaObjElfEmitDefSyms(globalDefs, 1, alHead(locR), alTail(locR))
	extStart := alWrap((firstGlobal + xaListLen(globalDefs)))
	extR := xaObjElfEmitExtSyms(extSyms, extStart, map[any]any{}, alHead(globR), alTail(globR))
	extIdxM := nth(0, extR)
	symBytes := reverse(nth(1, extR))
	strStFinal := nth(2, extR)
	strSz := alHead(alTail(strStFinal))
	strBytes := reverse(alTail(alTail(strStFinal)))
	symSz := xaListLen(symBytes)
	rtBytes := reverse(xaObjElfEmitTrelocs(xaObjBTrelocs(bundle), isX64, textSz, localM, extIdxM, nil))
	rdBytes := reverse(
		xaObjElfEmitDrelocs(
			xaObjBDrelocs(bundle),
			func() any { if alTruthy(isX64) { return 1 }; return 257 }(),
			dataSz,
			localM,
			extIdxM,
			nil,
		),
	)
	rtSz := xaListLen(rtBytes)
	rdSz := xaListLen(rdBytes)
	shstrRev := func() any {
		__th_1 := []any{0}
		__th_2 := xaObjElfPushCstr(".text", __th_1)
		__th_3 := xaObjElfPushCstr(".data", __th_2)
		__th_4 := xaObjElfPushCstr(".bss", __th_3)
		__th_5 := xaObjElfPushCstr(".rela.text", __th_4)
		__th_6 := xaObjElfPushCstr(".rela.data", __th_5)
		__th_7 := xaObjElfPushCstr(".symtab", __th_6)
		__th_8 := xaObjElfPushCstr(".strtab", __th_7)
		__th_9 := xaObjElfPushCstr(".shstrtab", __th_8)
		return xaObjElfPushCstr(".note.GNU-stack", __th_9)
	}()
	shstrBytes := reverse(shstrRev)
	shstrSz := xaListLen(shstrBytes)
	textOff := 64
	dataOff := xaObjElfAlign(alWrap((textOff + textSz)), 16)
	padText := alWrap((dataOff - alWrap((textOff + textSz))))
	afterData := alWrap((dataOff + dataSz))
	bssOff := xaObjElfAlign(afterData, 16)
	rtOff := xaObjElfAlign(afterData, 8)
	padRt := alWrap((rtOff - afterData))
	rdOff := alWrap((rtOff + rtSz))
	symOff := alWrap((rdOff + rdSz))
	strOff := alWrap((symOff + symSz))
	shstrOff := alWrap((strOff + strSz))
	gnustackOff := alWrap((shstrOff + shstrSz))
	shdrOff := xaObjElfAlign(gnustackOff, 8)
	padShdr := alWrap((shdrOff - gnustackOff))
	outRev := func() any {
		__th_1 := nil
		__th_2 := xaObjElfPushEhdr(eMachine, shdrOff, 10, 8, __th_1)
		__th_3 := xaObjElfPushPayload(textP, __th_2)
		__th_4 := xaObjElfPushZeros(padText, __th_3)
		__th_5 := xaObjElfPushPayload(dataP, __th_4)
		__th_6 := xaObjElfPushZeros(padRt, __th_5)
		__th_7 := xaObjElfPushBytesList(rtBytes, __th_6)
		__th_8 := xaObjElfPushBytesList(rdBytes, __th_7)
		__th_9 := xaObjElfPushBytesList(symBytes, __th_8)
		__th_10 := xaObjElfPushBytesList(strBytes, __th_9)
		__th_11 := xaObjElfPushBytesList(shstrBytes, __th_10)
		__th_12 := xaObjElfPushZeros(padShdr, __th_11)
		__th_13 := xaObjElfPushShdr(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, __th_12)
		__th_14 := xaObjElfPushShdr(1, 1, 6, 0, textOff, textSz, 0, 0, 16, 0, __th_13)
		__th_15 := xaObjElfPushShdr(7, 1, 3, 0, dataOff, dataSz, 0, 0, 16, 0, __th_14)
		__th_16 := xaObjElfPushShdr(13, 8, 3, 0, bssOff, bssSz, 0, 0, 16, 0, __th_15)
		__th_17 := xaObjElfPushShdr(18, 4, 64, 0, rtOff, rtSz, 6, 1, 8, 24, __th_16)
		__th_18 := xaObjElfPushShdr(29, 4, 64, 0, rdOff, rdSz, 6, 2, 8, 24, __th_17)
		__th_19 := xaObjElfPushShdr(40, 2, 0, 0, symOff, symSz, 7, firstGlobal, 8, 24, __th_18)
		__th_20 := xaObjElfPushShdr(48, 3, 0, 0, strOff, strSz, 0, 0, 1, 0, __th_19)
		__th_21 := xaObjElfPushShdr(56, 3, 0, 0, shstrOff, shstrSz, 0, 0, 1, 0, __th_20)
		return xaObjElfPushShdr(66, 1, 0, 0, gnustackOff, 0, 0, 0, 1, 0, __th_21)
	}()
	return reverse(outRev)
}

// Convert a list of byte integers (0..255) into a list of 1-byte strings for bytes-concat.
func xaObjBytesToStrs(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaObjBytesToStrs(alTail(xs), alCons(bytesByte(alHead(xs)), acc))
	}
}

// Write a raw object byte list (or binary string) directly to disk at path.
// !caps: !fs-rw
func xaObjWriteFile(path any, byteList any) any {
	bin := func() any { if stringp(byteList) { return byteList }; return bytesConcat(xaObjBytesToStrs(byteList, nil)) }()
	return writeFile(path, bin)
}

