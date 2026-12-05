// [Alien pure view (go) | 48 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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

// Pack a major.minor.patch Apple version tuple into LC_BUILD_VERSION u32 format.
func xaMachoPackVer(major any, minor any, patch any) any {
	return (alWrap(alShl((major & 65535), 16)) | (alWrap(alShl((minor & 255), 8)) | (patch & 255)))
}

// Align a non-negative byte offset up to a power-of-two boundary.
func xaMachoAlignUp(n any, align any) any {
	rem := (n & alWrap((align - 1)))
	if (rem == 0) {
		return n
	} else {
		return alWrap((n + alWrap((align - rem))))
	}
}

// Map an Apple OS string ("darwin", "ios", "ios-sim") to its Mach-O LC_BUILD_VERSION platform id.
func xaMachoPlatformId(os any) any {
	if alEqual(os, "darwin") {
		return 1
	} else if alEqual(os, "ios") {
		return 2
	} else if alEqual(os, "ios-sim") {
		return 7
	} else {
		panic(alCat("xa-obj-macho-emit: unsupported Apple OS: ", alStr(os)))
	}
}

// Return the default LC_BUILD_VERSION minos value for an Apple OS (14.0.0 macOS, 17.0.0 iOS/iOS-sim).
func xaMachoDefaultMinos(os any) any {
	if alEqual(os, "darwin") {
		return xaMachoPackVer(14, 0, 0)
	} else {
		return xaMachoPackVer(17, 0, 0)
	}
}

// Map an ObjBundle section symbol (text, data, bss) to its 1-based Mach-O section ordinal.
func xaMachoSecOrd(sec any) any {
	if alEq(sec, alSym("text")) {
		return 1
	} else if alEq(sec, alSym("data")) {
		return 2
	} else if alEq(sec, alSym("bss")) {
		return 3
	} else {
		panic(alCat("xa-obj-macho-emit: invalid section: ", alStr(sec)))
	}
}

// Return the segment-relative virtual address base of a 1-based Mach-O section ordinal.
func xaMachoSecBase(ord any, dataAddr any, bssAddr any) any {
	if (ord == 1) {
		return 0
	} else if (ord == 2) {
		return dataAddr
	} else if (ord == 3) {
		return bssAddr
	} else {
		panic(alCat("xa-obj-macho-emit: invalid section ordinal: ", alStr(ord)))
	}
}

// Push a single unsigned byte onto a reversed byte accumulator.
func xaMachoPushU8(v any, acc any) any {
	return alCons((v & 255), acc)
}

// Push a 16-bit little-endian integer onto a reversed byte accumulator.
func xaMachoPushU16(v any, acc any) any {
	return alCons((alShr(v, 8) & 255), alCons((v & 255), acc))
}

// Push a 32-bit little-endian integer onto a reversed byte accumulator.
func xaMachoPushU32(v any, acc any) any {
	return alCons((alShr(v, 24) & 255), alCons((alShr(v, 16) & 255), alCons((alShr(v, 8) & 255), alCons((v & 255), acc))))
}

// Push a 64-bit little-endian integer onto a reversed byte accumulator (handles negative values via two's complement).
func xaMachoPushU64(v any, acc any) any {
	lo := (v & 4294967295)
	hi := (alShr(v, 32) & 4294967295)
	return xaMachoPushU32(hi, xaMachoPushU32(lo, acc))
}

// Push `cnt` zero bytes onto a reversed byte accumulator.
func xaMachoPushZeros(cnt any, acc any) any {
	if (cnt <= 0) {
		return acc
	} else {
		return xaMachoPushZeros(alWrap((cnt - 1)), alCons(0, acc))
	}
}

// Push ASCII characters of string `s` onto a reversed byte accumulator starting at index `i`.
func xaMachoPushStrLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaMachoPushStrLoop(s, alWrap((i + 1)), n, alCons((alAt(s, i) & 255), acc))
	}
}

// Push a fixed-width NUL-padded ASCII field (e.g. 16-byte segname/sectname) onto a reversed byte accumulator.
func xaMachoPushFixedStr(s any, width any, acc any) any {
	n := alLen(s)
	take := func() any { if (n > width) { return width }; return n }()
	a1 := xaMachoPushStrLoop(s, 0, take, acc)
	return xaMachoPushZeros(alWrap((width - take)), a1)
}

// Convert a vector of byte integers into a plain list of byte integers.
func xaMachoVecToListLoop(v any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaMachoVecToListLoop(v, alWrap((i + 1)), n, alCons((alVecRef(v, i) & 255), acc))
	}
}

// Convert a byte string into a plain list of byte integers.
func xaMachoStrToListLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaMachoStrToListLoop(s, alWrap((i + 1)), n, alCons((alAt(s, i) & 255), acc))
	}
}

// Normalize raw section bytes (list of ints, vector of ints, or string) into a list of byte integers.
func xaMachoNormBytesList(bs any) any {
	if (bs == nil) {
		return nil
	} else if stringp(bs) {
		return xaMachoStrToListLoop(bs, 0, alLen(bs), nil)
	} else if vecp(bs) {
		return xaMachoVecToListLoop(bs, 0, alLen(bs), nil)
	} else if pairp(bs) {
		return bs
	} else {
		panic("xa-obj-macho-emit: section bytes must be list, vec, or string")
	}
}

// Close a reversed block of small byte strings into one string pushed onto the reversed done list (no-op when empty).
func xaMachoCloseBlk(blk any, done any) any {
	if (blk == nil) {
		return done
	} else {
		return alCons(bytesConcat(reverse(blk)), done)
	}
}

// Join a reversed list of finished chunk strings into one flat string ("" when empty).
func xaMachoJoinDone(done any) any {
	if (done == nil) {
		return ""
	} else {
		return bytesConcat(reverse(done))
	}
}

// Convert a byte-integer list into a flat string, packing 4 bytes per chunk and closing a 4 KiB block every 1024 chunks
// so the transient garbage stays bounded and only flat strings stay live (avoids OOM on multi-MB sections).
func xaMachoBlistStrLoop(bs any, blk any, nblk any, done any) any {
	if (bs == nil) {
		return xaMachoJoinDone(xaMachoCloseBlk(blk, done))
	} else if (nblk >= 1024) {
		return xaMachoBlistStrLoop(bs, nil, 0, xaMachoCloseBlk(blk, done))
	} else if ((!(alTail(bs) == nil)) &&
		(!(alTail(alTail(bs)) == nil)) &&
		(!(alTail(alTail(alTail(bs))) == nil))) {
		w := ((alHead(bs) & 255) | (alWrap(alShl((alHead(alTail(bs)) & 255), 8)) | (alWrap(alShl((alHead(alTail(alTail(bs))) & 255), 16)) | alWrap(alShl((alHead(alTail(alTail(alTail(bs)))) & 255), 24)))))
		return xaMachoBlistStrLoop(
			alTail(alTail(alTail(alTail(bs)))),
			alCons(bytesU32(w), blk),
			alWrap((nblk + 1)),
			done,
		)
	} else {
		return xaMachoBlistStrLoop(
			alTail(bs),
			alCons(bytesByte((alHead(bs) & 255)), blk),
			alWrap((nblk + 1)),
			done,
		)
	}
}

// Convert raw section bytes (list of ints, vector of ints, or string) into a flat string.
func xaMachoBytesStr(bs any) any {
	if (bs == nil) {
		return ""
	} else if stringp(bs) {
		return bs
	} else if vecp(bs) {
		return xaMachoBlistStrLoop(xaMachoVecToListLoop(bs, 0, alLen(bs), nil), nil, 0, nil)
	} else if pairp(bs) {
		return xaMachoBlistStrLoop(bs, nil, 0, nil)
	} else {
		panic("xa-obj-macho-emit: section bytes must be list, vec, or string")
	}
}

// Return a string of n zero bytes (n is a small alignment pad).
func xaMachoZerosStr(n any) any {
	return xaMachoBlistStrLoop(xaMachoPushZeros(n, nil), nil, 0, nil)
}

// Return the 8-byte little-endian encoding of a 64-bit value (two's complement for negative addends).
func xaMachoU64Str(v any) any {
	return bytesConcat([]any{bytesU32((v & 4294967295)), bytesU32((alShr(v, 32) & 4294967295))})
}

// Convert __data bytes into a flat string, writing each ascending (off . addend) relocation patch as an 8-byte
// little-endian addend over the original bytes. Overlapping data relocations fail closed.
func xaMachoDataStrLoop(bs any, idx any, pats any, blk any, nblk any, done any) any {
	if ((!(pats == nil)) && (alHead(alHead(pats)) < idx)) {
		panic(alCat("xa-obj-macho-emit: overlapping .data relocations at offset ", alStr(alHead(alHead(pats)))))
	} else if (bs == nil) {
		return xaMachoJoinDone(xaMachoCloseBlk(blk, done))
	} else if (nblk >= 1024) {
		return xaMachoDataStrLoop(bs, idx, pats, nil, 0, xaMachoCloseBlk(blk, done))
	} else if ((!(pats == nil)) && (alHead(alHead(pats)) == idx)) {
		return xaMachoDataStrLoop(
			xaMachoListDrop(bs, 8),
			alWrap((idx + 8)),
			alTail(pats),
			alCons(xaMachoU64Str(alTail(alHead(pats))), blk),
			alWrap((nblk + 1)),
			done,
		)
	} else if (((pats == nil) || (alHead(alHead(pats)) >= alWrap((idx + 4)))) &&
		(!(alTail(bs) == nil)) &&
		(!(alTail(alTail(bs)) == nil)) &&
		(!(alTail(alTail(alTail(bs))) == nil))) {
		w := ((alHead(bs) & 255) | (alWrap(alShl((alHead(alTail(bs)) & 255), 8)) | (alWrap(alShl((alHead(alTail(alTail(bs))) & 255), 16)) | alWrap(alShl((alHead(alTail(alTail(alTail(bs)))) & 255), 24)))))
		return xaMachoDataStrLoop(
			alTail(alTail(alTail(alTail(bs)))),
			alWrap((idx + 4)),
			pats,
			alCons(bytesU32(w), blk),
			alWrap((nblk + 1)),
			done,
		)
	} else {
		return xaMachoDataStrLoop(
			alTail(bs),
			alWrap((idx + 1)),
			pats,
			alCons(bytesByte((alHead(bs) & 255)), blk),
			alWrap((nblk + 1)),
			done,
		)
	}
}

// Drop the first n elements of a list (fewer when the list is shorter).
func xaMachoListDrop(xs any, n any) any {
	if ((xs == nil) || (n <= 0)) {
		return xs
	} else {
		return xaMachoListDrop(alTail(xs), alWrap((n - 1)))
	}
}

// Deduplicate and sort a list of strings in ascending lexicographic order (insertion/merge helper).
func xaMachoDedupStrsLoop(xs any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		s := alHead(xs)
		if alHas(seen, s) {
			return xaMachoDedupStrsLoop(alTail(xs), seen, acc)
		} else {
			return xaMachoDedupStrsLoop(alTail(xs), alPut(seen, s, true), alCons(s, acc))
		}
	}
}

// Merge two sorted string lists in ascending order.
func xaMachoMergeStrs(a any, b any, acc any) any {
	if (a == nil) {
		return xaAppendFast(reverse(acc), b)
	} else if (b == nil) {
		return xaAppendFast(reverse(acc), a)
	} else if (xaStrCmp(alHead(a), alHead(b)) <= 0) {
		return xaMachoMergeStrs(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaMachoMergeStrs(a, alTail(b), alCons(alHead(b), acc))
	}
}

// Pairwise bottom-up merge pass over a list of sorted string runs.
func xaMachoMergeStrRuns(runs any, acc any) any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaMachoMergeStrRuns(
			alTail(alTail(runs)),
			alCons(xaMachoMergeStrs(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Wrap each element in a singleton run for bottom-up merge sort.
func xaMachoWrapRuns(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaMachoWrapRuns(alTail(xs), alCons([]any{alHead(xs)}, acc))
	}
}

// Bottom-up merge-sort driver for string runs.
func xaMachoSortStrRuns(runs any) any {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaMachoSortStrRuns(xaMachoMergeStrRuns(runs, nil))
	}
}

// Sort and deduplicate a list of symbol name strings deterministically.
func xaMachoSortDedupStrs(xs any) any {
	return xaMachoSortStrRuns(xaMachoWrapRuns(xaMachoDedupStrsLoop(xs, map[any]any{}, nil), nil))
}

// Compare two Mach-O relocation pairs (addr . word1) for strict descending r_address order.
// When addresses match, preserve original relative order (so ADDEND precedes PAGE21/PAGEOFF12).
func xaMachoMergeRelocs(a any, b any, acc any) any {
	if (a == nil) {
		return xaAppendFast(reverse(acc), b)
	} else if (b == nil) {
		return xaAppendFast(reverse(acc), a)
	} else if (alHead(alHead(a)) >= alHead(alHead(b))) {
		return xaMachoMergeRelocs(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaMachoMergeRelocs(a, alTail(b), alCons(alHead(b), acc))
	}
}

// Pairwise bottom-up merge pass over sorted relocation runs.
func xaMachoMergeRelocRuns(runs any, acc any) any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaMachoMergeRelocRuns(
			alTail(alTail(runs)),
			alCons(xaMachoMergeRelocs(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Bottom-up merge-sort driver for relocation runs.
func xaMachoSortRelocRuns(runs any) any {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaMachoSortRelocRuns(xaMachoMergeRelocRuns(runs, nil))
	}
}

// Sort relocation entries (list of (r_address . r_word1)) in descending r_address order,
// preserving ADDEND-before-target ordering at identical r_address.
func xaMachoSortRelocsDesc(rels any) any {
	return xaMachoSortRelocRuns(xaMachoWrapRuns(rels, nil))
}

// Return the byte size of the Mach-O section identified by ordinal (1=.text, 2=.data, 3=.bss).
func xaMachoSecSize(ord any, secSzs any) any {
	if (ord == 1) {
		return nth(0, secSzs)
	} else if (ord == 2) {
		return nth(1, secSzs)
	} else {
		return nth(2, secSzs)
	}
}

// Build local N_SECT symbol entries and a name -> (sym-idx sec-ord off) lookup map from ObjBundle.local-defs.
func xaMachoBuildLocals(locals any, idx any, dataAddr any, bssAddr any, secSzs any, locMap any, symsAcc any) any {
	if (locals == nil) {
		return []any{idx, locMap, reverse(symsAcc)}
	} else {
		d := alHead(locals)
		nm := xaObjSymName(d)
		sec := xaObjSymSec(d)
		off := xaObjSymOff(d)
		ord := xaMachoSecOrd(sec)
		secSz := xaMachoSecSize(ord, secSzs)
		val := alWrap((xaMachoSecBase(ord, dataAddr, bssAddr) + off))
		mname := alCat("l_xa_", alStr(idx))
		if ((off < 0) || (off > secSz)) {
			panic(alCat("xa-obj-macho-emit: local symbol offset out of bounds: ", alStr(nm)))
		} else if alHas(locMap, nm) {
			panic(alCat("xa-obj-macho-emit: duplicate local symbol: ", alStr(nm)))
		} else {
			return xaMachoBuildLocals(
				alTail(locals),
				alWrap((idx + 1)),
				dataAddr,
				bssAddr,
				secSzs,
				alPut(locMap, nm, []any{idx, ord, off}),
				alCons([]any{mname, 14, ord, val}, symsAcc),
			)
		}
	}
}

// Build external defined N_SECT|N_EXT symbol entries (with leading '_') and reject duplicate global symbols.
func xaMachoBuildGlobals(globals any, idx any, dataAddr any, bssAddr any, secSzs any, globSeen any, symsAcc any) any {
	if (globals == nil) {
		return []any{idx, globSeen, reverse(symsAcc)}
	} else {
		d := alHead(globals)
		nm := xaObjSymName(d)
		sec := xaObjSymSec(d)
		off := xaObjSymOff(d)
		ord := xaMachoSecOrd(sec)
		secSz := xaMachoSecSize(ord, secSzs)
		val := alWrap((xaMachoSecBase(ord, dataAddr, bssAddr) + off))
		mname := alCat("_", nm)
		if ((off < 0) || (off > secSz)) {
			panic(alCat("xa-obj-macho-emit: global symbol offset out of bounds: ", alStr(nm)))
		} else if alHas(globSeen, nm) {
			panic(alCat("xa-obj-macho-emit: duplicate global symbol: ", alStr(nm)))
		} else {
			return xaMachoBuildGlobals(
				alTail(globals),
				alWrap((idx + 1)),
				dataAddr,
				bssAddr,
				secSzs,
				alPut(globSeen, nm, idx),
				alCons([]any{mname, 15, ord, val}, symsAcc),
			)
		}
	}
}

// Build undefined external N_UNDF|N_EXT symbol entries (with leading '_') and name -> sym-idx map.
func xaMachoBuildExts(exts any, idx any, globSeen any, extMap any, symsAcc any) any {
	if (exts == nil) {
		return []any{idx, extMap, reverse(symsAcc)}
	} else {
		nm := alHead(exts)
		mname := alCat("_", nm)
		if alHas(globSeen, nm) {
			panic(alCat("xa-obj-macho-emit: external symbol collides with defined global: ", alStr(nm)))
		} else {
			return xaMachoBuildExts(
				alTail(exts),
				alWrap((idx + 1)),
				globSeen,
				alPut(extMap, nm, idx),
				alCons([]any{mname, 1, 0, 0}, symsAcc),
			)
		}
	}
}

// Pack the second 32-bit word of a Mach-O relocation_info entry.
func xaMachoRelocWord1(symnum any, pcrel any, rlen any, ext any, rtype any) any {
	return ((symnum & 16777215) | (alWrap(alShl((pcrel & 1), 24)) | (alWrap(alShl((rlen & 3), 25)) | (alWrap(alShl((ext & 1), 27)) | alWrap(alShl((rtype & 15), 28))))))
}

// Validate that a signed addend fits in ARM64_RELOC_ADDEND's 24-bit signed field [-8388608, 8388607].
func xaMachoChkAddend24(addend any, symName any) any {
	if ((addend >= -8388608) && (addend <= 8388607)) {
		return (addend & 16777215)
	} else {
		panic(alCat("xa-obj-macho-emit: ARM64_RELOC_ADDEND out of 24-bit signed range (", alStr(addend), ") for symbol ", alStr(symName)))
	}
}

// Resolve a relocation target (sym-kind, sym-name) to (sym-idx . base-off), failing closed if missing.
func xaMachoResolveTarget(skind any, sname any, locMap any, extMap any) any {
	if alEq(skind, alSym("ext")) {
		eidx := alGet(extMap, sname)
		if (eidx == nil) {
			panic(alCat("xa-obj-macho-emit: missing external symbol in ext-syms: ", alStr(sname)))
		} else {
			return alCons(eidx, 0)
		}
	} else if (alEq(skind, alSym("text")) || alEq(skind, alSym("data")) || alEq(skind, alSym("bss"))) {
		linfo := alGet(locMap, sname)
		if (linfo == nil) {
			panic(alCat("xa-obj-macho-emit: internal reloc target missing from local-defs: ", alStr(sname)))
		} else {
			wantOrd := xaMachoSecOrd(skind)
			if (!(nth(1, linfo) == wantOrd)) {
				panic(alCat("xa-obj-macho-emit: local symbol section mismatch for ", alStr(sname)))
			} else {
				return alCons(nth(0, linfo), nth(2, linfo))
			}
		}
	} else {
		panic(alCat("xa-obj-macho-emit: invalid relocation sym-kind: ", alStr(skind)))
	}
}

// Encode all .text relocations into Mach-O relocation_info pairs, validating ranges and alignments.
func xaMachoEncodeTrelocs(trelocs any, textSz any, locMap any, extMap any, acc any) any {
	if (trelocs == nil) {
		return xaMachoSortRelocsDesc(reverse(acc))
	} else {
		r := alHead(trelocs)
		off := xaObjTrOff(r)
		kind := xaObjTrKind(r)
		skind := xaObjTrSkind(r)
		sname := xaObjTrSname(r)
		addend := xaObjTrAddend(r)
		if ((off < 0) || ((off + 4) > textSz) || (!((off & 3) == 0))) {
			panic(alCat("xa-obj-macho-emit: invalid .text reloc offset ", alStr(off), " for ", alStr(sname)))
		} else {
			tgt := xaMachoResolveTarget(skind, sname, locMap, extMap)
			sidx := alHead(tgt)
			baseOff := alTail(tgt)
			if (alEq(kind, alSym("a64-call26")) || alEq(kind, alSym("a64-jump26"))) {
				if (!(addend == 0)) {
					panic(alCat("xa-obj-macho-emit: non-zero addend on branch26 for ", alStr(sname)))
				} else {
					w1 := xaMachoRelocWord1(sidx, 1, 2, 1, 2)
					return xaMachoEncodeTrelocs(alTail(trelocs), textSz, locMap, extMap, alCons(alCons(off, w1), acc))
				}
			} else if alEq(kind, alSym("a64-adrp")) {
				wPg := xaMachoRelocWord1(sidx, 1, 2, 1, 3)
				acc1 := func() any {
					if (addend == 0) {
						return acc
					} else {
						a24 := xaMachoChkAddend24(addend, sname)
						return alCons(alCons(off, xaMachoRelocWord1(a24, 0, 2, 0, 10)), acc)
					}
				}()
				return xaMachoEncodeTrelocs(alTail(trelocs), textSz, locMap, extMap, alCons(alCons(off, wPg), acc1))
			} else if (alEq(kind, alSym("a64-add-lo12")) ||
				alEq(kind, alSym("a64-ldst64-lo12")) ||
				alEq(kind, alSym("a64-ldst32-lo12")) ||
				alEq(kind, alSym("a64-ldst16-lo12")) ||
				alEq(kind, alSym("a64-ldst8-lo12"))) {
				effOff := (baseOff + addend)
				_al := func() any {
					if alEq(kind, alSym("a64-ldst64-lo12")) {
						if ((effOff & 7) == 0) {
							return true
						} else {
							panic(alCat("xa-obj-macho-emit: unaligned ldst64-lo12 for ", alStr(sname)))
						}
					} else if alEq(kind, alSym("a64-ldst32-lo12")) {
						if ((effOff & 3) == 0) {
							return true
						} else {
							panic(alCat("xa-obj-macho-emit: unaligned ldst32-lo12 for ", alStr(sname)))
						}
					} else if alEq(kind, alSym("a64-ldst16-lo12")) {
						if ((effOff & 1) == 0) {
							return true
						} else {
							panic(alCat("xa-obj-macho-emit: unaligned ldst16-lo12 for ", alStr(sname)))
						}
					} else {
						return true
					}
				}()
				wLo := xaMachoRelocWord1(sidx, 0, 2, 1, 4)
				acc1 := func() any {
					if (addend == 0) {
						return acc
					} else {
						a24 := xaMachoChkAddend24(addend, sname)
						return alCons(alCons(off, xaMachoRelocWord1(a24, 0, 2, 0, 10)), acc)
					}
				}()
				return xaMachoEncodeTrelocs(alTail(trelocs), textSz, locMap, extMap, alCons(alCons(off, wLo), acc1))
			} else {
				panic(alCat("xa-obj-macho-emit: unsupported AArch64 text reloc kind: ", alStr(kind)))
			}
		}
	}
}

// Encode all .data 64-bit pointer relocations into ARM64_RELOC_UNSIGNED pairs and collect (off . addend) patches;
// returns (ascending-patches . descending-relocs).
func xaMachoEncodeDrelocs(drelocs any, dataSz any, locMap any, extMap any, pm any, acc any) any {
	if (drelocs == nil) {
		return alCons(reverse(xaMachoSortRelocsDesc(reverse(pm))), xaMachoSortRelocsDesc(reverse(acc)))
	} else {
		r := alHead(drelocs)
		off := xaObjDrOff(r)
		skind := xaObjDrSkind(r)
		sname := xaObjDrSname(r)
		addend := xaObjDrAddend(r)
		if ((off < 0) || ((off + 8) > dataSz)) {
			panic(alCat("xa-obj-macho-emit: invalid .data reloc offset ", alStr(off), " for ", alStr(sname)))
		} else {
			tgt := xaMachoResolveTarget(skind, sname, locMap, extMap)
			sidx := alHead(tgt)
			pm1 := alCons(alCons(off, addend), pm)
			w1 := xaMachoRelocWord1(sidx, 0, 3, 1, 0)
			return xaMachoEncodeDrelocs(alTail(drelocs), dataSz, locMap, extMap, pm1, alCons(alCons(off, w1), acc))
		}
	}
}

// Build the NUL-terminated string table and assign n_strx offsets to each symbol record (name n_type n_sect n_value).
// str-acc is a reversed list of chunk strings; returns (size flat-string nlists).
func xaMachoBuildStrtab(syms any, curOff any, strAcc any, nlistAcc any) any {
	if (syms == nil) {
		pad := alWrap((xaMachoAlignUp(curOff, 8) - curOff))
		strAcc2 := alCons(xaMachoZerosStr(pad), strAcc)
		return []any{alWrap((curOff + pad)), bytesConcat(reverse(strAcc2)), reverse(nlistAcc)}
	} else {
		s := alHead(syms)
		nm := nth(0, s)
		nty := nth(1, s)
		nsec := nth(2, s)
		nval := nth(3, s)
		slen := alWrap((alLen(nm) + 1))
		strAcc1 := alCons(bytesByte(0), alCons(nm, strAcc))
		return xaMachoBuildStrtab(
			alTail(syms),
			alWrap((curOff + slen)),
			strAcc1,
			alCons([]any{curOff, nty, nsec, nval}, nlistAcc),
		)
	}
}

// Push an 80-byte Mach-O section_64 header onto the reversed byte accumulator.
func xaMachoPushSect64(sectname any, segname any, addr any, sz any, off any, align any, reloff any, nreloc any, flags any, acc any) any {
	__th_1 := acc
	__th_2 := xaMachoPushFixedStr(sectname, 16, __th_1)
	__th_3 := xaMachoPushFixedStr(segname, 16, __th_2)
	__th_4 := xaMachoPushU64(addr, __th_3)
	__th_5 := xaMachoPushU64(sz, __th_4)
	__th_6 := xaMachoPushU32(off, __th_5)
	__th_7 := xaMachoPushU32(align, __th_6)
	__th_8 := xaMachoPushU32(reloff, __th_7)
	__th_9 := xaMachoPushU32(nreloc, __th_8)
	__th_10 := xaMachoPushU32(flags, __th_9)
	__th_11 := xaMachoPushU32(0, __th_10)
	__th_12 := xaMachoPushU32(0, __th_11)
	return xaMachoPushU32(0, __th_12)
}

// Encode Mach-O relocation_info (r_address . r_word1) pairs as a flat string in bounded 512-entry blocks.
func xaMachoRelocsStrLoop(rels any, blk any, nblk any, done any) any {
	if (rels == nil) {
		return xaMachoJoinDone(xaMachoCloseBlk(blk, done))
	} else if (nblk >= 512) {
		return xaMachoRelocsStrLoop(rels, nil, 0, xaMachoCloseBlk(blk, done))
	} else {
		r := alHead(rels)
		return xaMachoRelocsStrLoop(
			alTail(rels),
			alCons(bytesU32((alTail(r) & 4294967295)), alCons(bytesU32((alHead(r) & 4294967295)), blk)),
			alWrap((nblk + 1)),
			done,
		)
	}
}

// Encode nlist_64 records (n_strx n_type n_sect n_value) as a flat string in bounded 512-entry blocks.
func xaMachoNlistsStrLoop(nlists any, blk any, nblk any, done any) any {
	if (nlists == nil) {
		return xaMachoJoinDone(xaMachoCloseBlk(blk, done))
	} else if (nblk >= 512) {
		return xaMachoNlistsStrLoop(nlists, nil, 0, xaMachoCloseBlk(blk, done))
	} else {
		nl := alHead(nlists)
		return xaMachoNlistsStrLoop(
			alTail(nlists),
			alCons(xaMachoU64Str(nth(3, nl)), alCons(bytesByte(0), alCons(bytesByte(0), alCons(bytesByte((nth(2, nl) & 255)), alCons(bytesByte((nth(1, nl) & 255)), alCons(bytesU32((nth(0, nl) & 4294967295)), blk)))))),
			alWrap((nblk + 1)),
			done,
		)
	}
}

// Emit a standard Mach-O 64-bit ARM64 relocatable object (MH_OBJECT) from an ObjBundle as one flat byte string
// (sections are packed into bounded string blocks, never one cons cell per output byte).
func xaObjMachoEmit(bundle any) any {
	arch := xaObjBArch(bundle)
	os := xaObjBOs(bundle)
	_chkArch := func() any { if alEqual(arch, "aarch64") { return true }; return func() any { panic(alCat("xa-obj-macho-emit: unsupported arch: ", alStr(arch))) }() }()
	plat := xaMachoPlatformId(os)
	minos0 := xaObjBMinos(bundle)
	minos := func() any { if (numberp(minos0) && (minos0 > 0)) { return minos0 }; return xaMachoDefaultMinos(os) }()
	sdk0 := xaObjBSdk(bundle)
	sdk := func() any { if (numberp(sdk0) && (sdk0 > 0)) { return sdk0 }; return 0 }()
	textStr := xaMachoBytesStr(xaObjBText(bundle))
	dataBs := xaMachoNormBytesList(xaObjBData(bundle))
	textSz := alLen(textStr)
	dataSz := xaListLen(dataBs)
	bssSz := func() any {
		b := xaObjBBss(bundle)
		if (numberp(b) && (b > 0)) {
			return b
		} else {
			return 0
		}
	}()
	fileoff := 480
	dataAddr := xaMachoAlignUp(textSz, 16)
	textPad := alWrap((dataAddr - textSz))
	dataOff := alWrap((fileoff + dataAddr))
	bssAddr := xaMachoAlignUp(alWrap((dataAddr + dataSz)), 16)
	vmsize := alWrap((bssAddr + bssSz))
	filesize := alWrap((alWrap((dataOff + dataSz)) - fileoff))
	secSzs := []any{textSz, dataSz, bssSz}
	locRes := xaMachoBuildLocals(xaObjBLocals(bundle), 0, dataAddr, bssAddr, secSzs, map[any]any{}, nil)
	nLoc := nth(0, locRes)
	locMap := nth(1, locRes)
	locSyms := nth(2, locRes)
	globRes := xaMachoBuildGlobals(xaObjBGlobals(bundle), nLoc, dataAddr, bssAddr, secSzs, map[any]any{}, nil)
	afterGlob := nth(0, globRes)
	globSeen := nth(1, globRes)
	nExtdef := alWrap((afterGlob - nLoc))
	globSyms := nth(2, globRes)
	extsSorted := xaMachoSortDedupStrs(xaObjBExts(bundle))
	extRes := xaMachoBuildExts(extsSorted, afterGlob, globSeen, map[any]any{}, nil)
	nsyms := nth(0, extRes)
	extMap := nth(1, extRes)
	extSyms := nth(2, extRes)
	nUndef := alWrap((nsyms - afterGlob))
	allSyms := xaAppendFast(locSyms, xaAppendFast(globSyms, extSyms))
	trelEnc := xaMachoEncodeTrelocs(xaObjBTrelocs(bundle), textSz, locMap, extMap, nil)
	drelRes := xaMachoEncodeDrelocs(xaObjBDrelocs(bundle), dataSz, locMap, extMap, map[any]any{}, nil)
	dataPats := alHead(drelRes)
	drelEnc := alTail(drelRes)
	nTrel := xaListLen(trelEnc)
	nDrel := xaListLen(drelEnc)
	afterData := alWrap((dataOff + dataSz))
	relBase := xaMachoAlignUp(afterData, 8)
	relPad := alWrap((relBase - afterData))
	trelOff := func() any { if (nTrel > 0) { return relBase }; return 0 }()
	drelBase := alWrap((relBase + alWrap((nTrel * 8))))
	drelOff := func() any { if (nDrel > 0) { return drelBase }; return 0 }()
	symOff := xaMachoAlignUp(alWrap((drelBase + alWrap((nDrel * 8)))), 8)
	strOff := alWrap((symOff + alWrap((nsyms * 16))))
	stRes := xaMachoBuildStrtab(allSyms, 1, []any{bytesByte(0)}, nil)
	strSz := nth(0, stRes)
	strBytes := nth(1, stRes)
	nlists := nth(2, stRes)
	a0 := func() any {
		__th_1 := nil
		__th_2 := xaMachoPushU32(4277009103, __th_1)
		__th_3 := xaMachoPushU32(16777228, __th_2)
		__th_4 := xaMachoPushU32(0, __th_3)
		__th_5 := xaMachoPushU32(1, __th_4)
		__th_6 := xaMachoPushU32(4, __th_5)
		__th_7 := xaMachoPushU32(440, __th_6)
		__th_8 := xaMachoPushU32(0, __th_7)
		return xaMachoPushU32(0, __th_8)
	}()
	a1 := func() any {
		__th_1 := a0
		__th_2 := xaMachoPushU32(25, __th_1)
		__th_3 := xaMachoPushU32(312, __th_2)
		__th_4 := xaMachoPushFixedStr("", 16, __th_3)
		__th_5 := xaMachoPushU64(0, __th_4)
		__th_6 := xaMachoPushU64(vmsize, __th_5)
		__th_7 := xaMachoPushU64(fileoff, __th_6)
		__th_8 := xaMachoPushU64(filesize, __th_7)
		__th_9 := xaMachoPushU32(7, __th_8)
		__th_10 := xaMachoPushU32(7, __th_9)
		__th_11 := xaMachoPushU32(3, __th_10)
		return xaMachoPushU32(0, __th_11)
	}()
	a2 := func() any {
		__th_1 := a1
		__th_2 := xaMachoPushSect64("__text", "__TEXT", 0, textSz, fileoff, 4, trelOff, nTrel, 2147484672, __th_1)
		__th_3 := xaMachoPushSect64("__data", "__DATA", dataAddr, dataSz, dataOff, 4, drelOff, nDrel, 0, __th_2)
		return xaMachoPushSect64("__bss", "__DATA", bssAddr, bssSz, 0, 4, 0, 0, 1, __th_3)
	}()
	a3 := func() any {
		__th_1 := a2
		__th_2 := xaMachoPushU32(50, __th_1)
		__th_3 := xaMachoPushU32(24, __th_2)
		__th_4 := xaMachoPushU32(plat, __th_3)
		__th_5 := xaMachoPushU32(minos, __th_4)
		__th_6 := xaMachoPushU32(sdk, __th_5)
		return xaMachoPushU32(0, __th_6)
	}()
	a4 := func() any {
		__th_1 := a3
		__th_2 := xaMachoPushU32(2, __th_1)
		__th_3 := xaMachoPushU32(24, __th_2)
		__th_4 := xaMachoPushU32(symOff, __th_3)
		__th_5 := xaMachoPushU32(nsyms, __th_4)
		__th_6 := xaMachoPushU32(strOff, __th_5)
		return xaMachoPushU32(strSz, __th_6)
	}()
	a5 := func() any {
		__th_1 := a4
		__th_2 := xaMachoPushU32(11, __th_1)
		__th_3 := xaMachoPushU32(80, __th_2)
		__th_4 := xaMachoPushU32(0, __th_3)
		__th_5 := xaMachoPushU32(nLoc, __th_4)
		__th_6 := xaMachoPushU32(nLoc, __th_5)
		__th_7 := xaMachoPushU32(nExtdef, __th_6)
		__th_8 := xaMachoPushU32(afterGlob, __th_7)
		__th_9 := xaMachoPushU32(nUndef, __th_8)
		return xaMachoPushZeros(48, __th_9)
	}()
	hdrStr := xaMachoBlistStrLoop(reverse(xaMachoPushZeros(8, a5)), nil, 0, nil)
	return bytesConcat(
		[]any{
			hdrStr,
			textStr,
			xaMachoZerosStr(textPad),
			xaMachoDataStrLoop(dataBs, 0, dataPats, nil, 0, nil),
			xaMachoZerosStr(relPad),
			xaMachoRelocsStrLoop(trelEnc, nil, 0, nil),
			xaMachoRelocsStrLoop(drelEnc, nil, 0, nil),
			xaMachoNlistsStrLoop(nlists, nil, 0, nil),
			strBytes,
		},
	)
}

