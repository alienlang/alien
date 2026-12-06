// [Alien pure view (go) | 10 fns, 0 structs | 1 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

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

// The 32-bit word at offset `i` of `s`.
func xaDwaWord(s any, i any) any {
	return (alAt(s, i) | (alWrap(alShl(alAt(s, alWrap((i + 1))), 8)) | (alWrap(alShl(alAt(s, alWrap((i + 2))), 16)) | alWrap(alShl(alAt(s, alWrap((i + 3))), 24)))))
}

// Sign-extend the low `n` bits of `v`.
func xaDwaSext(v any, n any) any {
	m := alWrap(alShl(1, alWrap((n - 1))))
	if ((v & m) == 0) {
		return v
	} else {
		return alWrap((v - alWrap(alShl(m, 1))))
	}
}

// Branch record of kind `k` whose `n`-bit word offset field starts at bit `lo` of `w`.
func xaDwaBranch(w any, k any, lo any, n any) any {
	return xaDwcPk(
		4,
		k,
		alWrap((alWrap((4 * xaDwaSext((alShr(w, lo) & alWrap((alWrap(alShl(1, n)) - 1))), n))) - 4)),
	)
}

// Amount of an `add`/`sub` (immediate) word: imm12, shifted left 12 when bit 22 is set.
func xaDwaAddsubImm(w any) any {
	imm := (alShr(w, 10) & 4095)
	if ((w & 4194304) == 0) {
		return imm
	} else {
		return alWrap(alShl(imm, 12))
	}
}

// Classify a branch, exception or system word, or nil when it is none of them.
func xaDwaClsBranch(w any) any {
	if ((w & 4227858432) == 335544320) {
		return xaDwaBranch(w, 9, 0, 26)
	} else if ((w & 4227858432) == 2483027968) {
		return xaDwaBranch(w, 18, 0, 26)
	} else if ((w & 4278190096) == 1409286144) {
		return xaDwaBranch(w, 10, 5, 19)
	} else if ((w & 2113929216) == 872415232) {
		return xaDwaBranch(w, 10, 5, 19)
	} else if ((w & 2113929216) == 905969664) {
		return xaDwaBranch(w, 10, 5, 14)
	} else if ((w & 4294966303) == 3592355840) {
		return xaDwcPk(4, 11, 0)
	} else if ((w & 4294966303) == 3594452992) {
		return xaDwcPk(4, 18, xaDwcNoTarget())
	} else if ((w & 4294966303) == 3596550144) {
		return xaDwcPk(4, 8, 0)
	} else if ((w & 4292870175) == 3558866944) {
		return xaDwcPk(4, 12, 0)
	} else if (alShr(w, 16) == 0) {
		return xaDwcPk(4, 12, 0)
	} else {
		return nil
	}
}

// Classify an `add`/`sub` (immediate) or logical (immediate) word that may name sp: the tracked frame forms, any
// other write to sp (kind 13) or to x29 (kind 14), or nil.
func xaDwaClsImm(w any) any {
	rd := (w & 31)
	if (w == 2432697341) {
		return xaDwcPk(4, 5, 0)
	} else if (w == 2432697279) {
		return xaDwcPk(4, 6, 0)
	} else if ((w & 4286579711) == 3506439167) {
		return xaDwcPk(4, 3, xaDwaAddsubImm(w))
	} else if ((w & 4286579711) == 2432697343) {
		return xaDwcPk(4, 4, xaDwaAddsubImm(w))
	} else if (((w & 520093696) == 285212672) && ((w & 536870912) == 0) && (rd == 31)) {
		return xaDwcPk(4, 13, 0)
	} else if (((w & 528482304) == 301989888) && (!((w & 1610612736) == 1610612736)) && (rd == 31)) {
		return xaDwcPk(4, 13, 0)
	} else if (((w & 469762048) == 268435456) && (rd == 29)) {
		return xaDwcPk(4, 14, 0)
	} else {
		return nil
	}
}

// Classify a load/store word: the frame-record pair forms, any load into x29 (kind 14), any write-back to sp
// (kind 13), or nil (plain).
func xaDwaClsLdst(w any) any {
	rt := (w & 31)
	rn := (alShr(w, 5) & 31)
	rt2 := (alShr(w, 10) & 31)
	pair := ((w & 973078528) == 671088640)
	load := (!((w & 4194304) == 0))
	if ((w & 4290805759) == 2843769853) {
		return xaDwcPk(4, 19, alWrap((-8 * xaDwaSext((alShr(w, 15) & 127), 7))))
	} else if ((w & 4290805759) == 2831186941) {
		return xaDwcPk(4, 20, alWrap((8 * xaDwaSext((alShr(w, 15) & 127), 7))))
	} else if (alTruthy(pair) && alTruthy(load) && ((rt == 29) || (rt2 == 29))) {
		return xaDwcPk(4, 14, 0)
	} else if ((!alTruthy(pair)) && alTruthy(load) && (rt == 29) && ((w & 1006632960) == 939524096)) {
		return xaDwcPk(4, 14, 0)
	} else if ((rn == 31) && alTruthy(pair) && (!((w & 25165824) == 16777216)) && (!((w & 25165824) == 0))) {
		return xaDwcPk(4, 13, 0)
	} else if ((rn == 31) &&
		(!alTruthy(pair)) &&
		((w & 1006632960) == 939524096) &&
		((w & 16777216) == 0) &&
		((w & 2097152) == 0) &&
		((w & 1024) == 1024)) {
		return xaDwcPk(4, 13, 0)
	} else {
		return nil
	}
}

// Decode the AArch64 instruction at offset `i` of `s` into a packed record (0 when it runs past `end`).
func xaDwaDecode(s any, i any, end any) any {
	if (alWrap((i + 4)) > end) {
		return 0
	} else {
		w := xaDwaWord(s, i)
		op0 := (alShr(w, 25) & 15)
		if ((op0 & 14) == 10) {
			b := xaDwaClsBranch(w)
			if (b == nil) {
				return xaDwcPk(4, 0, 0)
			} else {
				return b
			}
		} else if ((op0 & 14) == 8) {
			b := xaDwaClsImm(w)
			if (b == nil) {
				return xaDwcPk(4, 0, 0)
			} else {
				return b
			}
		} else if ((op0 & 5) == 4) {
			b := xaDwaClsLdst(w)
			if (b == nil) {
				return xaDwcPk(4, 0, 0)
			} else {
				return b
			}
		} else if (((op0 & 7) == 5) && ((w & 31) == 29)) {
			return xaDwcPk(4, 14, 0)
		} else {
			if (alShr(w, 16) == 0) {
				return xaDwcPk(4, 12, 0)
			} else {
				return xaDwcPk(4, 0, 0)
			}
		}
	}
}

// Final link of every AArch64 static ELF: an ordinary build gets `xa-be-a64-link-runtime-packed` unchanged; a module
// flagged `:dbg` gets `#(xa-dwarf-capture parts funs)` instead, the linker parts having the x86-64 finisher's shape.
func xaDwarfA64Link(cmod any, codeChunks any, rtData any, udata any, jitNoteP any) any {
	if (xaCmodXcmdbg(cmod) == nil) {
		return xaBeA64LinkRuntimePacked(codeChunks, rtData, udata, jitNoteP)
	} else {
		return []any{
			alSym("xa-dwarf-capture"),
			xaBeA64LinkRuntimeParts(codeChunks, rtData, udata, jitNoteP),
			xaCmodXcmfuns(cmod),
		}
	}
}

// `-g` twin of `xa-compile-air-a64-to-elf-full-prof`: compiles exactly as it does with the module flagged `:dbg`, then
// appends DWARF 4 debug info, AArch64 CFI and a symbol table to the unchanged image (`dbg` as for
// `xa-compile-air-m4b-elf-dbg`). Returns the finished ELF as one byte string.
// !caps: (!jit !io !fs-ro !try)
func xaCompileAirA64ElfDbg(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any, dbg any) any {
	cmod0 := xaBeA64CmodWithLse(
		xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, true),
		xaBeA64CliLseP(),
	)
	cap_2 := xaBeA64BuildElfFromCmod(xaCmodUpd(cmod0, _dbg, true), prof)
	if (vecp(cap_2) && alEq(alAt(cap_2, 0), alSym("xa-dwarf-capture"))) {
		return xaDwarfElfFromCapture(cap_2, dbg, true)
	} else {
		panic("-g: internal error: the AArch64 pipeline dropped the debug-info request")
	}
}

