// [Alien pure view (go) | 72 fns, 0 structs | 5 effectful]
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

// Unsigned little-endian integer of `n` bytes at `off`.
func xaDwoRd(b any, off any, n any) any {
	return xaDwoRdLoop(b, off, alWrap((n - 1)), 0)
}

// Accumulate bytes from the most significant one down.
func xaDwoRdLoop(b any, off any, k any, acc any) any {
	if (k < 0) {
		return acc
	} else {
		return xaDwoRdLoop(b, off, alWrap((k - 1)), alWrap((alWrap((acc * 256)) + alAt(b, alWrap((off + k))))))
	}
}

// NUL-terminated string of `b` at `off`.
func xaDwoCstrAt(b any, off any) any {
	e := stringFind(b, bytesByte(0), off)
	return alSub(b, off, func() any { if (e < 0) { return alLen(b) }; return e }())
}

// Section header `i` as `#(name type flags addr off size link info align entsize)` (name is the shstrtab offset).
func xaDwoShdr(b any, shoff any, i any) any {
	h := alWrap((shoff + alWrap((i * 64))))
	return []any{
		xaDwoRd(b, h, 4),
		xaDwoRd(b, alWrap((h + 4)), 4),
		xaDwoRd(b, alWrap((h + 8)), 8),
		xaDwoRd(b, alWrap((h + 16)), 8),
		xaDwoRd(b, alWrap((h + 24)), 8),
		xaDwoRd(b, alWrap((h + 32)), 8),
		xaDwoRd(b, alWrap((h + 40)), 4),
		xaDwoRd(b, alWrap((h + 44)), 4),
		xaDwoRd(b, alWrap((h + 48)), 8),
		xaDwoRd(b, alWrap((h + 56)), 8),
	}
}

// All section headers of the object, in index order.
func xaDwoShdrs(b any, shoff any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaDwoShdrs(b, shoff, alWrap((i + 1)), n, alCons(xaDwoShdr(b, shoff, i), acc))
	}
}

// Contents of a section header record ("" for SHT_NOBITS).
func xaDwoSecData(b any, h any) any {
	if (alAt(h, 1) == 8) {
		return ""
	} else {
		return alSub(b, alAt(h, 4), alWrap((alAt(h, 4) + alAt(h, 5))))
	}
}

// Names of the sections, resolved through `.shstrtab`.
func xaDwoSecNames(b any, hs any, stroff any, acc any) any {
	if (hs == nil) {
		return reverse(acc)
	} else {
		return xaDwoSecNames(
			b,
			alTail(hs),
			stroff,
			alCons(xaDwoCstrAt(b, alWrap((stroff + alAt(alHead(hs), 0)))), acc),
		)
	}
}

// True when the object has exactly the ten-section layout the Alien object writer emits for x86-64 (EM_X86_64) and
// AArch64 (EM_AARCH64).
func xaDwoLayoutOkP(b any, names any) any {
	return alAnd(
		(alLen(b) >= 64),
		func() any {
			return alAnd(
				stringEqAt(b, 0, alCat(bytesByte(127), "ELF")),
				func() any {
					return ((xaDwoRd(b, 16, 2) == 1) &&
						((xaDwoRd(b, 18, 2) == 62) || (xaDwoRd(b, 18, 2) == 183)) &&
						alEqual(names, []any{
							"",
							".text",
							".data",
							".bss",
							".rela.text",
							".rela.data",
							".symtab",
							".strtab",
							".shstrtab",
							".note.GNU-stack",
						}))
				},
			)
		},
	)
}

// Symbols of `.symtab` as `#(name info other shndx value size)` records, in index order.
func xaDwoSyms(st any, strs any, off any, acc any) any {
	if (alWrap((off + 24)) > alLen(st)) {
		return reverse(acc)
	} else {
		return xaDwoSyms(
			st,
			strs,
			alWrap((off + 24)),
			alCons([]any{
				xaDwoCstrAt(strs, xaDwoRd(st, off, 4)),
				alAt(st, alWrap((off + 4))),
				alAt(st, alWrap((off + 5))),
				xaDwoRd(st, alWrap((off + 6)), 2),
				xaDwoRd(st, alWrap((off + 8)), 8),
				xaDwoRd(st, alWrap((off + 16)), 8),
			}, acc),
		)
	}
}

// Address -> labels map of the `.text` function symbols (jump-table landing and dot labels excluded).
func xaDwoCodeLabels(syms any, m any) any {
	if (syms == nil) {
		return m
	} else {
		s := alHead(syms)
		return xaDwoCodeLabels(
			alTail(syms),
			func() any { if (((alAt(s, 1) & 15) == 2) && (alAt(s, 3) == 1) && alTruthy(xaDwFnLabelP(alAt(s, 0)))) { return alPut(m, alAt(s, 4), alCons(alAt(s, 0), alGet(m, alAt(s, 4)))) }; return m }(),
		)
	}
}

// fid -> source name map from the `xen_<fid>` name strings in `.data`.
func xaDwoFidNames(syms any, data any, m any) any {
	if (syms == nil) {
		return m
	} else {
		s := alHead(syms)
		fid := func() any { if ((alAt(s, 3) == 2) && alTruthy(xaDwPrefixP(alAt(s, 0), "xen_"))) { return xaDwDigits(alAt(s, 0), 4) }; return nil }()
		return xaDwoFidNames(
			alTail(syms),
			data,
			func() any { if (alTruthy(fid) && (alAt(s, 4) < alLen(data))) { return alPut(m, fid, xaDwoCstrAt(data, alAt(s, 4))) }; return m }(),
		)
	}
}

// Names of all symbols, for the lambda-owner scan.
func xaDwoSymNames(syms any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xaDwoSymNames(alTail(syms), alCons(alAt(alHead(syms), 0), acc))
	}
}

// Collect section-relative (logical type 10, target `'loc`) relocs for abbrev-5 formal parameter DIEs from `pos`.
// local
func xaDwoParamRels(ps any, pos any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		p := alHead(ps)
		nlen := alLen(alHead(p))
		locOff := alTail(p)
		if (locOff == nil) {
			return xaDwoParamRels(alTail(ps), alWrap((pos + alWrap((nlen + 6)))), acc)
		} else {
			return xaDwoParamRels(
				alTail(ps),
				alWrap((pos + alWrap((nlen + 10)))),
				alCons([]any{alWrap((pos + alWrap((nlen + 6)))), 10, alSym("loc"), locOff}, acc),
			)
		}
	}
}

// Subprogram DIEs of the records from DIE offset `pos` with optional parameter map `pm` and base type offset `ty`:
// returns `(bytes-list . relocs)` with a `.text` relocation on every low_pc and `.debug_loc` relocs on parameters.
func xaDwoDiesPm(fs any, pm any, ty any, pos any, parts any, rel any) any {
	if (fs == nil) {
		return alCons(reverse(parts), rel)
	} else {
		f := alHead(fs)
		ps := func() any { if (alTruthy(pm) && (alAt(f, 5) > 0)) { return alGet(pm, alAt(f, 0)) }; return nil }()
		die := func() any { if (ps == nil) { return xaDwSubprogramDie(f) }; return xaDwSubprogramDieParams(f, ps, ty) }()
		lp := alWrap((alWrap((2 + alLen(alAt(f, 2)))) + func() any { if (alAt(f, 5) > 0) { return alWrap((alLen(xaDwUleb(alAt(f, 4))) + alLen(xaDwUleb(alAt(f, 5))))) }; return 0 }()))
		rel1 := alCons([]any{alWrap((pos + lp)), 1, alSym("text"), alAt(f, 0)}, rel)
		rel2 := func() any { if (ps == nil) { return rel1 }; return xaDwoParamRels(ps, alWrap((pos + alWrap((lp + 12)))), rel1) }()
		return xaDwoDiesPm(alTail(fs), pm, ty, alWrap((pos + alLen(die))), alCons(die, parts), rel2)
	}
}

// Subprogram DIEs of the records from DIE offset `pos` without parameter children: `(bytes-list . relocs)`.
func xaDwoDies(fs any, pos any, parts any, rel any) any {
	return xaDwoDiesPm(fs, nil, 0, pos, parts, rel)
}

// One compile unit at `.debug_info` offset `base` with optional parameter map `pm`: `(bytes . relocs)`.
func xaDwoCuInfoPm(fs any, name any, compDir any, rangesOff any, lineOff any, base any, pm any) any {
	pre := xaDwJoin(
		[]any{
			xaDwU8(1),
			xaDwCstr(xaDwProducer()),
			xaDwU16(xaDwLang()),
			xaDwCstr(name),
			xaDwCstr(compDir),
		},
	)
	lowpc := alWrap((alWrap((base + 11)) + alLen(pre)))
	cu := xaDwJoin([]any{pre, xaDwU64(0), xaDwU32(rangesOff), xaDwU32(lineOff)})
	hasPm := ((!(pm == nil)) && (!(mapKeys(pm) == nil)))
	ty := alWrap((11 + alLen(cu)))
	bt := func() any { if alTruthy(hasPm) { return xaDwBaseTypeDie() }; return "" }()
	dies := xaDwoDiesPm(
		fs,
		func() any { if alTruthy(hasPm) { return pm }; return nil }(),
		ty,
		alWrap((alWrap((base + 11)) + alWrap((alLen(cu) + alLen(bt))))),
		nil,
		nil,
	)
	body := xaDwJoin(alCons(cu, func() any { if alTruthy(hasPm) { return alCons(bt, append(alHead(dies), []any{xaDwU8(0)})) }; return append(alHead(dies), []any{xaDwU8(0)}) }()))
	hdr := xaDwJoin([]any{xaDwU16(4), xaDwU32(0), xaDwU8(8)})
	return alCons(xaDwJoin([]any{xaDwU32(alWrap((alLen(hdr) + alLen(body)))), hdr, body}), append(
		[]any{
			[]any{alWrap((base + 6)), 10, alSym("abbrev"), 0},
			[]any{lowpc, 1, alSym("text"), 0},
			[]any{alWrap((lowpc + 8)), 10, alSym("ranges"), rangesOff},
			[]any{alWrap((lowpc + 12)), 10, alSym("line"), lineOff},
		},
		alTail(dies),
	))
}

// One compile unit at `.debug_info` offset `base` without parameter DIEs: `(bytes . relocs)`.
func xaDwoCuInfo(fs any, name any, compDir any, rangesOff any, lineOff any, base any) any {
	return xaDwoCuInfoPm(fs, name, compDir, rangesOff, lineOff, base, nil)
}

// Line-program rows with relocations: like `xa-dw-line-rows`, tracking the byte position `pos` so every sequence
// start's address operand gets a `.text` relocation. Returns `(reversed-parts . relocs)`.
func xaDwoLineRows(fs any, st any, pos any, acc any, rel any) any {
	if ((fs == nil) && (st == nil)) {
		return alCons(acc, rel)
	} else if ((fs == nil) ||
		(alAt(alHead(fs), 5) == 0) ||
		(pairp(st) && (!(nth(3, st) == alAt(alHead(fs), 0))))) {
		if (st == nil) {
			return xaDwoLineRows(alTail(fs), nil, pos, acc, rel)
		} else {
			c := xaDwLineClose(st)
			return xaDwoLineRows(fs, nil, alWrap((pos + alLen(c))), alCons(c, acc), rel)
		}
	} else {
		f := alHead(fs)
		row := xaDwLineRow(f, st)
		return xaDwoLineRows(
			alTail(fs),
			[]any{alAt(f, 0), alAt(f, 4), alAt(f, 5), alAt(f, 1)},
			alWrap((pos + alLen(row))),
			alCons(row, acc),
			func() any { if (st == nil) { return alCons([]any{alWrap((pos + 3)), 1, alSym("text"), alAt(f, 0)}, rel) }; return rel }(),
		)
	}
}

// One line program at `.debug_line` offset `base` (the `xa-dw-line` layout): `(bytes . relocs)`.
func xaDwoLine(fs any, paths any, base any) any {
	fixed := xaDwcBytes(reverse([]any{1, 1, 1, 251, 14, 13, 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1, 0}))
	hrest := alCat(fixed, xaDwLineFiles(paths, nil))
	rows := xaDwoLineRows(fs, nil, alWrap((alWrap((base + 10)) + alLen(hrest))), nil, nil)
	prog := xaDwJoin(reverse(alHead(rows)))
	afterLen := xaDwJoin([]any{xaDwU16(4), xaDwU32(alLen(hrest)), hrest, prog})
	return alCons(alCat(xaDwU32(alLen(afterLen)), afterLen), alTail(rows))
}

// One `.debug_aranges` set at offset `base` for the CU at `.debug_info` offset `cu-off`: `(bytes . relocs)`.
func xaDwoAranges(runs any, cuOff any, base any) any {
	return alCons(xaDwAranges(runs, cuOff), alCons([]any{alWrap((base + 6)), 10, alSym("info"), cuOff}, xaDwoArangesRel(runs, alWrap((base + 16)), nil)))
}

// `.text` relocations of the aranges tuple addresses from offset `pos`.
func xaDwoArangesRel(runs any, pos any, acc any) any {
	if (runs == nil) {
		return acc
	} else {
		return xaDwoArangesRel(
			alTail(runs),
			alWrap((pos + 16)),
			alCons([]any{pos, 1, alSym("text"), alHead(alHead(runs))}, acc),
		)
	}
}

// Relocations of `.debug_frame` from the builder's `(field-offset . code-offset)` list: each FDE's CIE pointer
// (into `.debug_frame`) and initial location (into `.text`).
func xaDwoFrameRel(locs any, acc any) any {
	if (locs == nil) {
		return acc
	} else {
		l := alHead(locs)
		return xaDwoFrameRel(
			alTail(locs),
			alCons([]any{alWrap((alHead(l) - 4)), 10, alSym("frame"), 0}, alCons([]any{alHead(l), 1, alSym("text"), alTail(l)}, acc)),
		)
	}
}

// The DWARF sections of the program CU (`ufs`, `usrcs`, `comp-dir`) and the runtime CU (`rfs`, `rsrcs`,
// `rt-comp-dir`) with their relocations: `#(info info-rel line line-rel ranges aranges aranges-rel)`.
// Byte-string half of a `(bytes . relocs)` pair, narrowed for XAO1 unit compilation.
func xaDwoBytes(p any) any {
	s := alHead(p)
	if stringp(s) {
		return s
	} else {
		return ""
	}
}

func xaDwoDebugSections(ufs any, usrcs any, rfs any, rsrcs any, compDir any, rtCompDir any) any {
	l1 := xaDwoLine(ufs, usrcs, 0)
	l1b := xaDwoBytes(l1)
	l2 := xaDwoLine(rfs, rsrcs, alLen(l1b))
	uRuns := xaDwoRelRuns(ufs)
	rRuns := xaDwoRelRuns(rfs)
	rg1 := xaDwRanges(uRuns, nil)
	i1 := xaDwoCuInfo(
		ufs,
		func() any { if (usrcs == nil) { return "<unknown>" }; return alHead(usrcs) }(),
		compDir,
		0,
		0,
		0,
	)
	i1b := xaDwoBytes(i1)
	i2 := xaDwoCuInfo(rfs, "<alien-runtime>", rtCompDir, alLen(rg1), alLen(l1b), alLen(i1b))
	a1 := xaDwoAranges(xaDwRuns(ufs, 0, nil, nil), 0, 0)
	a1b := xaDwoBytes(a1)
	a2 := xaDwoAranges(xaDwRuns(rfs, 0, nil, nil), alLen(i1b), alLen(a1b))
	return []any{
		xaDwoZero(alCat(i1b, xaDwoBytes(i2)), append(alTail(i1), alTail(i2))),
		append(alTail(i1), alTail(i2)),
		xaDwoZero(alCat(l1b, xaDwoBytes(l2)), append(alTail(l1), alTail(l2))),
		append(alTail(l1), alTail(l2)),
		alCat(rg1, xaDwRanges(rRuns, nil)),
		xaDwoZero(alCat(a1b, xaDwoBytes(a2)), append(alTail(a1), alTail(a2))),
		append(alTail(a1), alTail(a2)),
	}
}

// Bytes of `s` with every relocated field zeroed (8 bytes for R_X86_64_64, 4 for R_X86_64_32): the value lives in
// the RELA addend only, as assemblers write it, so linkers that add the field's contents to the addend agree with
// those that do not.
func xaDwoZero(s any, rels any) any {
	m := xaDwoFieldMap(rels, map[any]any{})
	return xaDwoZeroLoop(s, xaDwcIsort(mapKeys(m)), m, 0, nil)
}

// Offset -> field size map of relocations.
func xaDwoFieldMap(rels any, m any) any {
	if (rels == nil) {
		return m
	} else {
		return xaDwoFieldMap(
			alTail(rels),
			alPut(m, nth(0, alHead(rels)), func() any { if (nth(1, alHead(rels)) == 1) { return 8 }; return 4 }()),
		)
	}
}

// Copy `s` from `pos`, replacing the field at each ascending offset of `offs` with zeros.
func xaDwoZeroLoop(s any, offs any, m any, pos any, acc any) any {
	if (offs == nil) {
		return xaDwJoin(reverse(alCons(alSub(s, pos, alLen(s)), acc)))
	} else {
		o := alHead(offs)
		return xaDwoZeroLoop(
			s,
			alTail(offs),
			m,
			alWrap((o + alGet(m, o))),
			alCons(xaDwZeros(alGet(m, o)), alCons(alSub(s, pos, o), acc)),
		)
	}
}

// Range-list runs of the records: absolute `.text` offsets, which are relative to the CU base (`.text` + 0).
func xaDwoRelRuns(fs any) any {
	return xaDwRuns(fs, 0, nil, nil)
}

// New index of the object's symbol `i`.
func xaDwoSymIndex(i any) any {
	if (i < 1) {
		return i
	} else if (i < 4) {
		return alWrap((i + 1))
	} else {
		return alWrap((i + 6))
	}
}

// Symbol index of a relocation target key.
func xaDwoTargetSym(k any) any {
	if alEq(k, alSym("text")) {
		return 2
	} else if alEq(k, alSym("abbrev")) {
		return 5
	} else if alEq(k, alSym("info")) {
		return 6
	} else if alEq(k, alSym("line")) {
		return 7
	} else if alEq(k, alSym("ranges")) {
		return 8
	} else {
		return 9
	}
}

// `.rela` bytes of relocations `(offset type target addend)`, type 1 (64-bit absolute) or 10 (32-bit absolute)
// written as R_X86_64_64 / R_X86_64_32, or R_AARCH64_ABS64 (257) / R_AARCH64_ABS32 (258) when `a64`.
func xaDwoRela(rels any, acc any, a64 any) any {
	if (rels == nil) {
		return xaDwJoin(reverse(acc))
	} else {
		r := alHead(rels)
		ty := func() any { if alTruthy(a64) { return func() any { if (nth(1, r) == 1) { return 257 }; return 258 }() }; return nth(1, r) }()
		return xaDwoRela(
			alTail(rels),
			alCons(xaDwJoin([]any{xaDwU64(nth(0, r)), xaDwU32(ty), xaDwU32(xaDwoTargetSym(nth(2, r))), xaDwU64(nth(3, r))}), acc),
			a64,
		)
	}
}

// Existing `.rela` bytes with every symbol index renumbered by `xa-dwo-sym-index`.
func xaDwoShiftRela(r any, off any, acc any) any {
	if (alWrap((off + 24)) > alLen(r)) {
		return xaDwJoin(reverse(acc))
	} else {
		sym := xaDwoRd(r, alWrap((off + 12)), 4)
		return xaDwoShiftRela(
			r,
			alWrap((off + 24)),
			alCons(xaDwJoin(
				[]any{
					alSub(r, off, alWrap((off + 12))),
					xaDwU32(xaDwoSymIndex(sym)),
					alSub(r, alWrap((off + 16)), alWrap((off + 24))),
				},
			), acc),
		)
	}
}

// Source name for a local `xfn_*` function symbol (nil to keep the name): the record at its address when that
// record is user code.
func xaDwoNewName(s any, recs any) any {
	if (((alAt(s, 1) & 15) == 2) &&
		(alShr(alAt(s, 1), 4) == 0) &&
		alTruthy(xaDwPrefixP(alAt(s, 0), "xfn"))) {
		f := alGet(recs, alAt(s, 4))
		if (alTruthy(f) && alTruthy(alAt(f, 3))) {
			return alAt(f, 2)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// New `.symtab` and `.strtab`: the null symbol, an STT_FILE symbol named `file`, the three section symbols, the
// five debug section symbols, then the object's other symbols (local `xfn_*` functions renamed). Names are
// appended to the original `.strtab`.
func xaDwoSymtab(st any, strs any, syms any, recs any, file any) any {
	sec := func(shndx any) any {
		return xaDwJoin([]any{xaDwU32(0), xaDwU8(3), xaDwU8(0), xaDwU16(shndx), xaDwU64(0), xaDwU64(0)})
	}
	fsym := xaDwJoin([]any{xaDwU32(alLen(strs)), xaDwU8(4), xaDwU8(0), xaDwU16(65521), xaDwU64(0), xaDwU64(0)})
	head := xaDwJoin([]any{alSub(st, 0, 24), fsym, alSub(st, 24, 96), sec(10), sec(11), sec(13), sec(15), sec(18)})
	spos := alWrap((alWrap((alLen(strs) + alLen(file))) + 1))
	rest := xaDwoSymtabRest(st, alTail(alTail(alTail(alTail(syms)))), 96, recs, spos, nil, nil)
	return alCons(alCat(head, alHead(rest)), xaDwJoin([]any{strs, xaDwCstr(file), alTail(rest)}))
}

// Copy symbol entries from offset `off`, renaming user functions with names appended at `.strtab` offset `spos`.
func xaDwoSymtabRest(st any, syms any, off any, recs any, spos any, parts any, names any) any {
	if (syms == nil) {
		return alCons(xaDwJoin(reverse(parts)), xaDwJoin(reverse(names)))
	} else {
		nn := xaDwoNewName(alHead(syms), recs)
		ent := alSub(st, off, alWrap((off + 24)))
		if (nn == nil) {
			return xaDwoSymtabRest(st, alTail(syms), alWrap((off + 24)), recs, spos, alCons(ent, parts), names)
		} else {
			return xaDwoSymtabRest(
				st,
				alTail(syms),
				alWrap((off + 24)),
				recs,
				alWrap((alWrap((spos + alLen(nn))) + 1)),
				alCons(alCat(xaDwU32(spos), alSub(ent, 4, 24)), parts),
				alCons(xaDwCstr(nn), names),
			)
		}
	}
}

// Address -> record map of the function records.
func xaDwoRecMap(fs any, m any) any {
	if (fs == nil) {
		return m
	} else {
		return xaDwoRecMap(alTail(fs), alPut(m, alAt(alHead(fs), 0), alHead(fs)))
	}
}

// The original section `h` (named `nm`) as a section record carrying data `d` (nil for SHT_NOBITS).
func xaDwoKeep(h any, nm any, d any) any {
	return xaDwSec(
		nm,
		alAt(h, 1),
		alAt(h, 2),
		alAt(h, 3),
		0,
		alAt(h, 5),
		alAt(h, 6),
		alAt(h, 7),
		alAt(h, 8),
		alAt(h, 9),
		d,
	)
}

// Section records of the rewritten object (`.shstrtab` data filled in by `xa-dwo-assemble`).
func xaDwoSections(b any, hs any, names any, dw any, frames any, frel any, symtab any, a64 any) any {
	h := func(i any) any {
		return nth(i, hs)
	}
	d := func(i any) any {
		return xaDwoSecData(b, nth(i, hs))
	}
	return []any{
		xaDwSec("", 0, 0, 0, 0, 0, 0, 0, 0, 0, nil),
		xaDwoKeep(h(1), ".text", d(1)),
		xaDwoKeep(h(2), ".data", d(2)),
		xaDwoKeep(h(3), ".bss", nil),
		xaDwoKeep(h(4), ".rela.text", xaDwoShiftRela(d(4), 0, nil)),
		xaDwoKeep(h(5), ".rela.data", xaDwoShiftRela(d(5), 0, nil)),
		xaDwSec(".symtab", 2, 0, 0, 0, 0, 7, alWrap((alAt(h(6), 7) + 6)), 8, 24, alHead(symtab)),
		xaDwSec(".strtab", 3, 0, 0, 0, 0, 0, 0, 1, 0, alTail(symtab)),
		xaDwSec(".shstrtab", 3, 0, 0, 0, 0, 0, 0, 1, 0, ""),
		xaDwoKeep(h(9), ".note.GNU-stack", ""),
		xaDwSec(".debug_abbrev", 1, 0, 0, 0, 0, 0, 0, 1, 0, xaDwAbbrev()),
		xaDwSec(".debug_info", 1, 0, 0, 0, 0, 0, 0, 1, 0, alAt(dw, 0)),
		xaDwSec(".rela.debug_info", 4, 64, 0, 0, 0, 6, 11, 8, 24, xaDwoRela(alAt(dw, 1), nil, a64)),
		xaDwSec(".debug_line", 1, 0, 0, 0, 0, 0, 0, 1, 0, alAt(dw, 2)),
		xaDwSec(".rela.debug_line", 4, 64, 0, 0, 0, 6, 13, 8, 24, xaDwoRela(alAt(dw, 3), nil, a64)),
		xaDwSec(".debug_ranges", 1, 0, 0, 0, 0, 0, 0, 1, 0, alAt(dw, 4)),
		xaDwSec(".debug_aranges", 1, 0, 0, 0, 0, 0, 0, 1, 0, alAt(dw, 5)),
		xaDwSec(".rela.debug_aranges", 4, 64, 0, 0, 0, 6, 16, 8, 24, xaDwoRela(alAt(dw, 6), nil, a64)),
		xaDwSec(".debug_frame", 1, 0, 0, 0, 0, 0, 0, 8, 0, frames),
		xaDwSec(".rela.debug_frame", 4, 64, 0, 0, 0, 6, 18, 8, 24, xaDwoRela(frel, nil, a64)),
	}
}

// Lay the sections out after the original ELF header `ehdr`, put `.bss` right after `.data`, append the section
// header table and point the header at it.
func xaDwoAssemble(ehdr any, secs0 any) any {
	names := xaDwShstrtab(secs0, 0, nil, nil)
	secs1 := xaDwoSetNth(secs0, 8, xaDwSetData(nth(8, secs0), alHead(names)), 0, nil)
	pl := xaDwPlace(secs1, 64, nil, nil)
	data := nth(2, alTail(pl))
	bss := nth(3, alTail(pl))
	secs2 := xaDwoSetNth(
		alTail(pl),
		3,
		xaDwSec(
			alAt(bss, 0),
			alAt(bss, 1),
			alAt(bss, 2),
			alAt(bss, 3),
			alWrap((alAt(data, 4) + alAt(data, 5))),
			alAt(bss, 5),
			alAt(bss, 6),
			alAt(bss, 7),
			alAt(bss, 8),
			alAt(bss, 9),
			nil,
		),
		0,
		nil,
	)
	endpos := alWrap((64 + alLen(alHead(pl))))
	pad := xaDwPad(endpos, 8)
	shoff := alWrap((endpos + alLen(pad)))
	return xaDwJoin(
		[]any{
			xaDwPatchEhdrN(ehdr, shoff, alLen(secs2), 8),
			alHead(pl),
			pad,
			xaDwShdrs(secs2, alTail(names), nil),
		},
	)
}

// List `xs` with element `n` replaced by `v`.
func xaDwoSetNth(xs any, n any, v any, i any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaDwoSetNth(
			alTail(xs),
			n,
			v,
			alWrap((i + 1)),
			alCons(func() any { if (i == n) { return v }; return alHead(xs) }(), acc),
		)
	}
}

// ELF header bytes with e_shoff, e_shnum and e_shstrndx replaced (e_shentsize kept).
func xaDwPatchEhdrN(h any, shoff any, shnum any, shstrndx any) any {
	return xaDwJoin([]any{alSub(h, 0, 40), xaDwU64(shoff), alSub(h, 48, 60), xaDwU16(shnum), xaDwU16(shstrndx)})
}

// Add DWARF debug info, CFI and source-named symbols to the x86-64/AArch64 ELF object or Apple Mach-O 64 object `b`.
// Dispatches automatically on the object magic bytes (`0xFEEDFACF` Mach-O 64 vs `0x7F "ELF"` ELF64); `dbg` is the
// source description of `xa-dwarf-elf-from-capture`.
// !caps: (!fs-ro !try)
func xaDwarfObjAdd(b any, dbg any) any {
	if ((alLen(b) >= 32) && (xaDwoRd(b, 0, 4) == 4277009103)) {
		return xaDwarfObjMachoAdd(b, dbg, nil)
	} else {
		shoff := xaDwoRd(b, 40, 8)
		hs := xaDwoShdrs(b, shoff, 0, xaDwoRd(b, 60, 2), nil)
		names := xaDwoSecNames(b, hs, alAt(nth(xaDwoRd(b, 62, 2), hs), 4), nil)
		if (!(alTruthy(xaDwoLayoutOkP(b, names)))) {
			panic("-g: debug info supports the x86-64/AArch64 ELF and Apple Mach-O 64 objects of the Alien object writer only")
		} else {
			return xaDwoAddChecked(b, hs, dbg, (xaDwoRd(b, 18, 2) == 183))
		}
	}
}

// `xa-dwarf-obj-add` once the layout is known (`a64` for an AArch64 object): function model, CFI, DWARF, symbol
// table and the rewritten object.
// !caps: (!fs-ro !try)
func xaDwoAddChecked(b any, hs any, dbg any, a64 any) any {
	text := xaDwoSecData(b, nth(1, hs))
	data := xaDwoSecData(b, nth(2, hs))
	st := xaDwoSecData(b, nth(6, hs))
	strs := xaDwoSecData(b, nth(7, hs))
	syms := xaDwoSyms(st, strs, 0, nil)
	lmap := xaDwoCodeLabels(syms, map[any]any{})
	usrcs := nth(1, dbg)
	rsrcs := nth(2, dbg)
	sc := xaDwScanSources(usrcs)
	ctx := []any{
		lmap,
		xaDwoFidNames(syms, data, map[any]any{}),
		xaDwLamOwners(xaDwoSymNames(syms, nil), map[any]any{}),
		alAt(sc, 0),
		alAt(sc, 1),
		xaDwScanRtSources(rsrcs, 1, map[any]any{}, a64),
		alWrap((alLen(rsrcs) + 1)),
	}
	fs := xaDwFillLines(xaDwFnRecords(xaDwcIsort(mapKeys(lmap)), alLen(text), ctx, nil), alAt(sc, 2))
	fr := xaDwcDebugFrame(text, 0, xaDwCfiFuncs(fs, 0, nil), a64)
	frel := xaDwoFrameRel(alAt(fr, 3), nil)
	disp := xaDwDisplay(dbg)
	dw := xaDwoDebugSections(
		xaDwFilterUser(fs, true, nil),
		alAt(disp, 1),
		xaDwFilterUser(fs, nil, nil),
		append(alAt(disp, 3), []any{"<alien-runtime>"}),
		alAt(disp, 0),
		alAt(disp, 2),
	)
	return xaDwoAssemble(
		alSub(b, 0, 64),
		xaDwoSections(
			b,
			hs,
			nil,
			dw,
			xaDwoZero(alAt(fr, 0), frel),
			frel,
			xaDwoSymtab(
				st,
				strs,
				syms,
				xaDwoRecMap(fs, map[any]any{}),
				func() any { if (alAt(disp, 1) == nil) { return "<unknown>" }; return alHead(alAt(disp, 1)) }(),
			),
			a64,
		),
	)
}

// True when `b` has the exact 4-command, 3-section ARM64 `MH_OBJECT` layout of `xa-obj-macho-emit`.
func xaDwoMLayoutOkP(b any) any {
	return ((alLen(b) >= 480) &&
		(xaDwoRd(b, 0, 4) == 4277009103) &&
		(xaDwoRd(b, 4, 4) == 16777228) &&
		(xaDwoRd(b, 12, 4) == 1) &&
		(xaDwoRd(b, 16, 4) == 4) &&
		(xaDwoRd(b, 20, 4) == 440) &&
		(xaDwoRd(b, 32, 4) == 25) &&
		(xaDwoRd(b, 36, 4) == 312) &&
		(xaDwoRd(b, 96, 4) == 3) &&
		(xaDwoRd(b, 344, 4) == 50) &&
		(xaDwoRd(b, 368, 4) == 2) &&
		(xaDwoRd(b, 392, 4) == 11))
}

// Parse `n` `nlist_64` records starting at `off` in `b`, resolving names through `strtab`, into a list of
// `#(name n_type n_sect n_desc n_value)` records.
func xaDwoMNlists(b any, off any, i any, n any, strtab any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		p := alWrap((off + alWrap((i * 16))))
		strx := xaDwoRd(b, p, 4)
		nm := func() any { if (strx < alLen(strtab)) { return xaDwoCstrAt(strtab, strx) }; return "" }()
		return xaDwoMNlists(
			b,
			off,
			alWrap((i + 1)),
			n,
			strtab,
			alCons([]any{
				nm,
				alAt(b, alWrap((p + 4))),
				alAt(b, alWrap((p + 5))),
				xaDwoRd(b, alWrap((p + 6)), 2),
				xaDwoRd(b, alWrap((p + 8)), 8),
			}, acc),
		)
	}
}

// Pack `r_word1` of a section-relative `ARM64_RELOC_UNSIGNED` (type 0, length 3 = 8-byte, extern = 0, pcrel = 0)
// targeting 1-based section ordinal `sect-ord` (1 = `__TEXT,__text`), matching `llvm-mc`.
func xaDwoMRel1(sectOrd any) any {
	return ((sectOrd & 16777215) | 100663296)
}

// Build `lmap` (`offset -> label-list`), `fidn` (`fid -> source-name`) and `all-names` from ObjBundle `locals`/`globals`.
func xaDwoMBundleSyms(defs any, data any, lmap any, fidn any, names any) any {
	if (defs == nil) {
		return []any{lmap, fidn, names}
	} else {
		d := alHead(defs)
		nm := xaObjSymName(d)
		sec := xaObjSymSec(d)
		off := xaObjSymOff(d)
		lmap1 := func() any { if (alEq(sec, alSym("text")) && alTruthy(xaDwFnLabelP(nm))) { return alPut(lmap, off, alCons(nm, alGet(lmap, off))) }; return lmap }()
		fid := func() any { if (alEq(sec, alSym("data")) && alTruthy(xaDwPrefixP(nm, "xen_"))) { return xaDwDigits(nm, 4) }; return nil }()
		fidn1 := func() any { if (alTruthy(fid) && (off < alLen(data))) { return alPut(fidn, fid, xaDwoCstrAt(data, off)) }; return fidn }()
		return xaDwoMBundleSyms(alTail(defs), data, lmap1, fidn1, alCons(nm, names))
	}
}

// Build fallback `lmap` from Mach-O `LC_SYMTAB` `__text` symbols when called without ObjBundle metadata.
func xaDwoMSymtabLmap(syms any, m any) any {
	if (syms == nil) {
		return m
	} else {
		s := alHead(syms)
		nm0 := alAt(s, 0)
		nty := alAt(s, 1)
		nm := func() any { if (((nty & 1) == 1) && (alLen(nm0) > 1) && (alAt(nm0, 0) == 95)) { return alSub(nm0, 1, alLen(nm0)) }; return nm0 }()
		return xaDwoMSymtabLmap(
			alTail(syms),
			func() any { if ((alAt(s, 2) == 1) && ((nty & 14) == 14) && alTruthy(xaDwFnLabelP(nm))) { return alPut(m, alAt(s, 4), alCons(nm, alGet(m, alAt(s, 4)))) }; return m }(),
		)
	}
}

// Mach-O subprogram DIEs from offset `pos`: `(bytes-list . relocs)` with section-relative `ARM64_RELOC_UNSIGNED`
// (`rel1`) and `__text`-relative `DW_AT_low_pc` in place (so `llvm-dwarfdump`, `dsymutil` and `objdump` agree).
func xaDwoMDies(fs any, pos any, rel1 any, parts any, rel any) any {
	if (fs == nil) {
		return alCons(reverse(parts), rel)
	} else {
		f := alHead(fs)
		die := xaDwSubprogramDie(f)
		lp := alWrap((alWrap((2 + alLen(alAt(f, 2)))) + func() any { if (alAt(f, 5) > 0) { return alWrap((alLen(xaDwUleb(alAt(f, 4))) + alLen(xaDwUleb(alAt(f, 5))))) }; return 0 }()))
		return xaDwoMDies(
			alTail(fs),
			alWrap((pos + alLen(die))),
			rel1,
			alCons(die, parts),
			alCons(alCons(alWrap((pos + lp)), rel1), rel),
		)
	}
}

// One Mach-O compile unit at `__debug_info` offset `base`: `(bytes . relocs)`. Cross-section offsets are in-place;
// CU `DW_AT_low_pc` is unrelocated 0 (base 0 for `__debug_ranges`).
func xaDwoMCuInfo(fs any, name any, compDir any, rangesOff any, lineOff any, base any, rel1 any) any {
	cu := xaDwJoin(
		[]any{
			xaDwU8(1),
			xaDwCstr(xaDwProducer()),
			xaDwU16(xaDwLang()),
			xaDwCstr(name),
			xaDwCstr(compDir),
			xaDwU64(0),
			xaDwU32(rangesOff),
			xaDwU32(lineOff),
		},
	)
	dies := xaDwoMDies(fs, alWrap((alWrap((base + 11)) + alLen(cu))), rel1, nil, nil)
	body := xaDwJoin(alCons(cu, append(alHead(dies), []any{xaDwU8(0)})))
	hdr := xaDwJoin([]any{xaDwU16(4), xaDwU32(0), xaDwU8(8)})
	return alCons(xaDwJoin([]any{xaDwU32(alWrap((alLen(hdr) + alLen(body)))), hdr, body}), alTail(dies))
}

// Mach-O line-program rows with section-relative `ARM64_RELOC_UNSIGNED` (`rel1`) and in-place `__text` offsets.
func xaDwoMLineRows(fs any, st any, pos any, rel1 any, acc any, rel any) any {
	if ((fs == nil) && (st == nil)) {
		return alCons(acc, rel)
	} else if ((fs == nil) ||
		(alAt(alHead(fs), 5) == 0) ||
		(pairp(st) && (!(nth(3, st) == alAt(alHead(fs), 0))))) {
		if (st == nil) {
			return xaDwoMLineRows(alTail(fs), nil, pos, rel1, acc, rel)
		} else {
			c := xaDwLineClose(st)
			return xaDwoMLineRows(fs, nil, alWrap((pos + alLen(c))), rel1, alCons(c, acc), rel)
		}
	} else {
		f := alHead(fs)
		row := xaDwLineRow(f, st)
		return xaDwoMLineRows(
			alTail(fs),
			[]any{alAt(f, 0), alAt(f, 4), alAt(f, 5), alAt(f, 1)},
			alWrap((pos + alLen(row))),
			rel1,
			alCons(row, acc),
			func() any { if (st == nil) { return alCons(alCons(alWrap((pos + 3)), rel1), rel) }; return rel }(),
		)
	}
}

// One Mach-O line program at `__debug_line` offset `base`: `(bytes . relocs)`.
func xaDwoMLine(fs any, paths any, base any, rel1 any) any {
	fixed := xaDwcBytes(reverse([]any{1, 1, 1, 251, 14, 13, 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1, 0}))
	hrest := alCat(fixed, xaDwLineFiles(paths, nil))
	rows := xaDwoMLineRows(fs, nil, alWrap((alWrap((base + 10)) + alLen(hrest))), rel1, nil, nil)
	prog := xaDwJoin(reverse(alHead(rows)))
	afterLen := xaDwJoin([]any{xaDwU16(4), xaDwU32(alLen(hrest)), hrest, prog})
	return alCons(alCat(xaDwU32(alLen(afterLen)), afterLen), alTail(rows))
}

// One Mach-O `__debug_ranges` list from offset `pos`: `(bytes . relocs)`, with `ARM64_RELOC_UNSIGNED` on every entry.
func xaDwoMRanges(runs any, pos any, rel1 any, acc any, rel any) any {
	if (runs == nil) {
		return alCons(xaDwJoin(reverse(alCons(xaDwU64(0), alCons(xaDwU64(0), acc)))), rel)
	} else {
		r := alHead(runs)
		return xaDwoMRanges(
			alTail(runs),
			alWrap((pos + 16)),
			rel1,
			alCons(xaDwU64(alTail(r)), alCons(xaDwU64(alHead(r)), acc)),
			alCons(alCons(alWrap((pos + 8)), rel1), alCons(alCons(pos, rel1), rel)),
		)
	}
}

// One Mach-O `__debug_aranges` set at offset `base` for CU at `cu-off`: `(bytes . relocs)`.
func xaDwoMAranges(runs any, cuOff any, base any, rel1 any) any {
	tr := xaDwoMArangesTuples(runs, alWrap((base + 16)), rel1, nil, nil)
	body := xaDwJoin(
		[]any{
			xaDwU16(2),
			xaDwU32(cuOff),
			xaDwU8(8),
			xaDwU8(0),
			xaDwU32(0),
			alHead(tr),
			xaDwU64(0),
			xaDwU64(0),
		},
	)
	return alCons(alCat(xaDwU32(alLen(body)), body), alTail(tr))
}

// Mach-O aranges `(addr, len)` tuple bytes and `ARM64_RELOC_UNSIGNED` relocations from offset `pos`.
func xaDwoMArangesTuples(runs any, pos any, rel1 any, acc any, rel any) any {
	if (runs == nil) {
		return alCons(xaDwJoin(reverse(acc)), rel)
	} else {
		r := alHead(runs)
		return xaDwoMArangesTuples(
			alTail(runs),
			alWrap((pos + 16)),
			rel1,
			alCons(alCat(xaDwU64(alHead(r)), xaDwU64(alWrap((alTail(r) - alHead(r))))), acc),
			alCons(alCons(pos, rel1), rel),
		)
	}
}

// Collect Mach-O `ARM64_RELOC_UNSIGNED` relocation pairs for FDE initial locations (addresses already in place).
func xaDwoMFrameRels(locs any, rel1 any, acc any) any {
	if (locs == nil) {
		return acc
	} else {
		return xaDwoMFrameRels(alTail(locs), rel1, alCons(alCons(alHead(alHead(locs)), rel1), acc))
	}
}

// Build all Mach-O `__DWARF` sections and their `ARM64_RELOC_UNSIGNED` relocation lists:
// `#(info info-rel line line-rel ranges ranges-rel aranges aranges-rel)`.
func xaDwoMDebugSections(ufs any, usrcs any, rfs any, rsrcs any, compDir any, rtCompDir any, rel1 any) any {
	l1 := xaDwoMLine(ufs, usrcs, 0, rel1)
	l1b := xaDwoBytes(l1)
	l2 := xaDwoMLine(rfs, rsrcs, alLen(l1b), rel1)
	uRuns := xaDwRuns(ufs, 0, nil, nil)
	rRuns := xaDwRuns(rfs, 0, nil, nil)
	rg1 := xaDwoMRanges(uRuns, 0, rel1, nil, nil)
	rg1b := xaDwoBytes(rg1)
	rg2 := xaDwoMRanges(rRuns, alLen(rg1b), rel1, nil, nil)
	i1 := xaDwoMCuInfo(
		ufs,
		func() any { if (usrcs == nil) { return "<unknown>" }; return alHead(usrcs) }(),
		compDir,
		0,
		0,
		0,
		rel1,
	)
	i1b := xaDwoBytes(i1)
	i2 := xaDwoMCuInfo(rfs, "<alien-runtime>", rtCompDir, alLen(rg1b), alLen(l1b), alLen(i1b), rel1)
	a1 := xaDwoMAranges(uRuns, 0, 0, rel1)
	a1b := xaDwoBytes(a1)
	a2 := xaDwoMAranges(rRuns, alLen(i1b), alLen(a1b), rel1)
	return []any{
		alCat(i1b, xaDwoBytes(i2)),
		append(alTail(i1), alTail(i2)),
		alCat(l1b, xaDwoBytes(l2)),
		append(alTail(l1), alTail(l2)),
		alCat(rg1b, xaDwoBytes(rg2)),
		append(alTail(rg1), alTail(rg2)),
		alCat(a1b, xaDwoBytes(a2)),
		append(alTail(a1), alTail(a2)),
	}
}

// Collect the set of all existing symbol names in parsed `syms` to prevent rename collisions.
func xaDwoMSymNameSet(syms any, m any) any {
	if (syms == nil) {
		return m
	} else {
		return xaDwoMSymNameSet(alTail(syms), alPut(m, alAt(alHead(syms), 0), true))
	}
}

// Map local symbol index -> `"_<source-name>"` for local `xfn_*` user functions, skipping any candidate name that
// collides with an existing symbol (such as `_main`, `export-c` globals, libc undefs, or an earlier rename).
func xaDwoMRenameMap(locals any, syms any, nAnc any, i any, recs any, used any, m any) any {
	if ((locals == nil) || (syms == nil)) {
		return m
	} else {
		d := alHead(locals)
		s := alHead(syms)
		nm := xaObjSymName(d)
		off := xaObjSymOff(d)
		f := func() any {
			if (alEq(xaObjSymSec(d), alSym("text")) &&
				(alAt(s, 2) == 1) &&
				(alAt(s, 4) == off) &&
				alTruthy(xaDwPrefixP(nm, "xfn"))) {
				return alGet(recs, off)
			} else {
				return nil
			}
		}()
		cand := func() any { if (alTruthy(f) && alEq(alAt(f, 3), true)) { return alCat("_", alAt(f, 2)) }; return nil }()
		ok := ((!(cand == nil)) && (!(alHas(used, cand))))
		return xaDwoMRenameMap(
			alTail(locals),
			alTail(syms),
			nAnc,
			alWrap((i + 1)),
			recs,
			func() any { if alTruthy(ok) { return alPut(used, cand, true) }; return used }(),
			func() any { if alTruthy(ok) { return alPut(m, alWrap((nAnc + i)), cand) }; return m }(),
		)
	}
}

// Shift `n_value` of every defined `__DATA,__bss` (`n_sect == 3`, `N_SECT`, non-STAB) symbol by `delta`.
func xaDwoMShiftBssSyms(symList any, delta any, acc any) any {
	if (delta == 0) {
		return symList
	} else if (symList == nil) {
		return reverse(acc)
	} else {
		s := alHead(symList)
		nty := nth(1, s)
		nsec := nth(2, s)
		inBss := (((nty & 224) == 0) && ((nty & 14) == 14) && (nsec == 3))
		return xaDwoMShiftBssSyms(
			alTail(symList),
			delta,
			alCons(func() any { if alTruthy(inBss) { return []any{nth(0, s), nty, nsec, nth(3, s), alWrap((nth(4, s) + delta))} }; return s }(), acc),
		)
	}
}

// Drop the first `k` elements of list `xs`.
func xaDwoMDrop(xs any, k any) any {
	if ((k <= 0) || (xs == nil)) {
		return xs
	} else {
		return xaDwoMDrop(alTail(xs), alWrap((k - 1)))
	}
}

// Convert parsed `#(name n_type n_sect n_desc n_value)` records to `(name n_type n_sect n_desc n_value)` for
// `xa-macho-build-strtab`, applying local symbol renames from `rmap` without changing any index.
func xaDwoMSymsToList(syms any, i any, rmap any, acc any) any {
	if (syms == nil) {
		return reverse(acc)
	} else {
		s := alHead(syms)
		rn := alGet(rmap, i)
		nm := func() any { if (rn == nil) { return alAt(s, 0) }; return rn }()
		return xaDwoMSymsToList(
			alTail(syms),
			alWrap((i + 1)),
			rmap,
			alCons([]any{nm, alAt(s, 1), alAt(s, 2), alAt(s, 3), alAt(s, 4)}, acc),
		)
	}
}

// Sort and serialize a Mach-O relocation list `(r_address . r_word1)` into `(count . flat-bytes)`.
func xaDwoMEncRel(rels any) any {
	sorted := xaMachoSortRelocsDesc(rels)
	return alCons(xaListLen(sorted), xaMachoRelocsStrLoop(sorted, nil, 0, nil))
}

// Emit the 960-byte Mach-O 64 header and load commands (`LC_SEGMENT_64` with 9 sections, `LC_BUILD_VERSION`,
// `LC_SYMTAB`, `LC_DYSYMTAB`, 8-byte pad).
func xaDwoMHeader(mhFlags any, lcBver any, lcDysym any, vmsize any, filesize any, sects any, symOff any, nsyms any, strOff any, strSz any) any {
	a0 := func() any {
		__th_1 := nil
		__th_2 := xaMachoPushU32(4277009103, __th_1)
		__th_3 := xaMachoPushU32(16777228, __th_2)
		__th_4 := xaMachoPushU32(0, __th_3)
		__th_5 := xaMachoPushU32(1, __th_4)
		__th_6 := xaMachoPushU32(4, __th_5)
		__th_7 := xaMachoPushU32(920, __th_6)
		__th_8 := xaMachoPushU32(mhFlags, __th_7)
		return xaMachoPushU32(0, __th_8)
	}()
	a1 := func() any {
		__th_1 := a0
		__th_2 := xaMachoPushU32(25, __th_1)
		__th_3 := xaMachoPushU32(792, __th_2)
		__th_4 := xaMachoPushFixedStr("", 16, __th_3)
		__th_5 := xaMachoPushU64(0, __th_4)
		__th_6 := xaMachoPushU64(vmsize, __th_5)
		__th_7 := xaMachoPushU64(960, __th_6)
		__th_8 := xaMachoPushU64(filesize, __th_7)
		__th_9 := xaMachoPushU32(7, __th_8)
		__th_10 := xaMachoPushU32(7, __th_9)
		__th_11 := xaMachoPushU32(9, __th_10)
		return xaMachoPushU32(0, __th_11)
	}()
	a2 := xaDwoMPushSects(sects, a1)
	head := xaMachoBlistStrLoop(reverse(a2), nil, 0, nil)
	symcmd := xaMachoBlistStrLoop(
		reverse(
			func() any {
				__th_1 := nil
				__th_2 := xaMachoPushU32(2, __th_1)
				__th_3 := xaMachoPushU32(24, __th_2)
				__th_4 := xaMachoPushU32(symOff, __th_3)
				__th_5 := xaMachoPushU32(nsyms, __th_4)
				__th_6 := xaMachoPushU32(strOff, __th_5)
				return xaMachoPushU32(strSz, __th_6)
			}(),
		),
		nil,
		0,
		nil,
	)
	return bytesConcat([]any{head, lcBver, symcmd, lcDysym, xaDwZeros(8)})
}

// Push a list of 9 section descriptors `#(sect seg addr sz off align reloff nreloc flags)` onto byte accumulator `acc`.
func xaDwoMPushSects(sects any, acc any) any {
	if (sects == nil) {
		return acc
	} else {
		s := alHead(sects)
		return xaDwoMPushSects(
			alTail(sects),
			xaMachoPushSect64(
				alAt(s, 0),
				alAt(s, 1),
				alAt(s, 2),
				alAt(s, 3),
				alAt(s, 4),
				alAt(s, 5),
				alAt(s, 6),
				alAt(s, 7),
				alAt(s, 8),
				acc,
			),
		)
	}
}

// Assemble the rewritten Mach-O 64 object with untouched `__text`/`__data` bytes, 6 `__DWARF` sections, relocations,
// renamed `LC_SYMTAB` and `strtab`. `orig` carries `#(mh-flags lc-bver lc-dysym text data bss-addr bss-sz text-pad
// data-addr trel-n trel-bytes drel-n drel-bytes)` and `dw` carries the 6 DWARF blobs + 5 encoded reloc pairs.
func xaDwoMAssemble(orig any, dw any, symList any) any {
	text := alAt(orig, 3)
	data := alAt(orig, 4)
	textSz := alLen(text)
	dataSz := alLen(data)
	dataAddr := alAt(orig, 8)
	textPad := alAt(orig, 7)
	dataOff := alWrap((960 + dataAddr))
	bssAddr := alAt(orig, 5)
	bssSz := alAt(orig, 6)
	ab := alAt(dw, 0)
	inf := alAt(dw, 1)
	ln := alAt(dw, 2)
	rg := alAt(dw, 3)
	ar := alAt(dw, 4)
	fr := alAt(dw, 5)
	afterData := alWrap((dataOff + dataSz))
	d0Off := xaMachoAlignUp(afterData, 8)
	d0Pad := alWrap((d0Off - afterData))
	d0Addr := alWrap((d0Off - 960))
	abOff := d0Off
	abAddr := d0Addr
	inOff := alWrap((abOff + alLen(ab)))
	inAddr := alWrap((abAddr + alLen(ab)))
	lnOff := alWrap((inOff + alLen(inf)))
	lnAddr := alWrap((inAddr + alLen(inf)))
	rgOff := alWrap((lnOff + alLen(ln)))
	rgAddr := alWrap((lnAddr + alLen(ln)))
	arOff := alWrap((rgOff + alLen(rg)))
	arAddr := alWrap((rgAddr + alLen(rg)))
	arEndOff := alWrap((arOff + alLen(ar)))
	arEndAddr := alWrap((arAddr + alLen(ar)))
	frOff := xaMachoAlignUp(arEndOff, 8)
	frPad := alWrap((frOff - arEndOff))
	frAddr := xaMachoAlignUp(arEndAddr, 8)
	frEndOff := alWrap((frOff + alLen(fr)))
	newBssAddr := xaMachoAlignUp(alWrap((frAddr + alLen(fr))), 16)
	vmsize := alWrap((newBssAddr + bssSz))
	filesize := alWrap((frEndOff - 960))
	rel0 := xaMachoAlignUp(frEndOff, 8)
	rel0Pad := alWrap((rel0 - frEndOff))
	tn := alAt(orig, 9)
	tb := alAt(orig, 10)
	dn := alAt(orig, 11)
	db := alAt(orig, 12)
	inR := alAt(dw, 6)
	lnR := alAt(dw, 7)
	rgR := alAt(dw, 8)
	arR := alAt(dw, 9)
	frR := alAt(dw, 10)
	trelOff := func() any { if (tn > 0) { return rel0 }; return 0 }()
	p1 := alWrap((rel0 + alLen(tb)))
	drelOff := func() any { if (dn > 0) { return p1 }; return 0 }()
	p2 := alWrap((p1 + alLen(db)))
	irelOff := func() any { if (alHead(inR) > 0) { return p2 }; return 0 }()
	p3 := alWrap((p2 + alLen(alTail(inR))))
	lrelOff := func() any { if (alHead(lnR) > 0) { return p3 }; return 0 }()
	p4 := alWrap((p3 + alLen(alTail(lnR))))
	rgrelOff := func() any { if (alHead(rgR) > 0) { return p4 }; return 0 }()
	p5 := alWrap((p4 + alLen(alTail(rgR))))
	arelOff := func() any { if (alHead(arR) > 0) { return p5 }; return 0 }()
	p6 := alWrap((p5 + alLen(alTail(arR))))
	frelOff := func() any { if (alHead(frR) > 0) { return p6 }; return 0 }()
	p7 := alWrap((p6 + alLen(alTail(frR))))
	symOff := xaMachoAlignUp(p7, 8)
	symPad := alWrap((symOff - p7))
	symList2 := xaDwoMShiftBssSyms(symList, alWrap((newBssAddr - bssAddr)), nil)
	nsyms := xaListLen(symList2)
	strOff := alWrap((symOff + alWrap((nsyms * 16))))
	stRes := xaMachoBuildStrtab(symList2, 1, []any{bytesByte(0)}, nil)
	sects := []any{
		[]any{"__text", "__TEXT", 0, textSz, 960, 4, trelOff, tn, 2147484672},
		[]any{"__data", "__DATA", dataAddr, dataSz, dataOff, 4, drelOff, dn, 0},
		[]any{"__bss", "__DATA", newBssAddr, bssSz, 0, 4, 0, 0, 1},
		[]any{"__debug_abbrev", "__DWARF", abAddr, alLen(ab), abOff, 0, 0, 0, 33554432},
		[]any{"__debug_info", "__DWARF", inAddr, alLen(inf), inOff, 0, irelOff, alHead(inR), 33554432},
		[]any{"__debug_line", "__DWARF", lnAddr, alLen(ln), lnOff, 0, lrelOff, alHead(lnR), 33554432},
		[]any{"__debug_ranges", "__DWARF", rgAddr, alLen(rg), rgOff, 0, rgrelOff, alHead(rgR), 33554432},
		[]any{"__debug_aranges", "__DWARF", arAddr, alLen(ar), arOff, 0, arelOff, alHead(arR), 33554432},
		[]any{"__debug_frame", "__DWARF", frAddr, alLen(fr), frOff, 3, frelOff, alHead(frR), 33554432},
	}
	hdr := xaDwoMHeader(
		alAt(orig, 0),
		alAt(orig, 1),
		alAt(orig, 2),
		vmsize,
		filesize,
		sects,
		symOff,
		nsyms,
		strOff,
		nth(0, stRes),
	)
	return bytesConcat(
		[]any{
			hdr,
			text,
			xaDwZeros(textPad),
			data,
			xaDwZeros(d0Pad),
			ab,
			inf,
			ln,
			rg,
			ar,
			xaDwZeros(frPad),
			fr,
			xaDwZeros(rel0Pad),
			tb,
			db,
			alTail(inR),
			alTail(lnR),
			alTail(rgR),
			alTail(arR),
			alTail(frR),
			xaDwZeros(symPad),
			xaMachoNlistsStrLoop(nth(2, stRes), nil, 0, nil),
			nth(1, stRes),
		},
	)
}

// Add Apple `__DWARF` 4 sections, AArch64 CFI (including callee-saved x19..x28) and `ARM64_RELOC_UNSIGNED`
// relocations to the Mach-O 64 `MH_OBJECT` byte string `b`. `sym-info` is `(locals . globals)` from the ObjBundle
// (enabling source-named DIEs, lines and local `xfn_*` symbol renaming) or nil for standalone Mach-O `.o` post-pass.
// !caps: (!fs-ro !try)
func xaDwarfObjMachoAdd(b any, dbg any, symInfo any) any {
	if (!alTruthy(xaDwoMLayoutOkP(b))) {
		panic("-g: debug info supports the ARM64 Mach-O 64 objects of the Alien object writer only")
	} else {
		textSz := xaDwoRd(b, 144, 8)
		textOff := xaDwoRd(b, 152, 4)
		trelOff := xaDwoRd(b, 160, 4)
		nTrel := xaDwoRd(b, 164, 4)
		dataAddr := xaDwoRd(b, 216, 8)
		dataSz := xaDwoRd(b, 224, 8)
		dataOff := xaDwoRd(b, 232, 4)
		drelOff := xaDwoRd(b, 240, 4)
		nDrel := xaDwoRd(b, 244, 4)
		bssAddr := xaDwoRd(b, 296, 8)
		bssSz := xaDwoRd(b, 304, 8)
		symOff := xaDwoRd(b, 376, 4)
		nsyms := xaDwoRd(b, 380, 4)
		strOff := xaDwoRd(b, 384, 4)
		strSz := xaDwoRd(b, 388, 4)
		nLoc := xaDwoRd(b, 404, 4)
		text := alSub(b, textOff, alWrap((textOff + textSz)))
		data := alSub(b, dataOff, alWrap((dataOff + dataSz)))
		strtab := alSub(b, strOff, alWrap((strOff + strSz)))
		syms := xaDwoMNlists(b, symOff, 0, nsyms, strtab, nil)
		rel1 := xaDwoMRel1(1)
		bs := func() any {
			if pairp(symInfo) {
				return xaDwoMBundleSyms(
					append(alHead(symInfo), alTail(symInfo)),
					data,
					map[any]any{},
					map[any]any{},
					nil,
				)
			} else {
				return []any{xaDwoMSymtabLmap(syms, map[any]any{}), map[any]any{}, nil}
			}
		}()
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
			xaDwScanRtSources(rsrcs, 1, map[any]any{}, true),
			alWrap((alLen(rsrcs) + 1)),
		}
		fs := xaDwFillLines(xaDwFnRecords(xaDwcIsort(mapKeys(lmap)), textSz, ctx, nil), alAt(sc, 2))
		fr0 := xaDwcDebugFrame(text, 0, xaDwCfiFuncs(fs, 0, nil), true)
		frels := xaDwoMFrameRels(alAt(fr0, 3), rel1, nil)
		disp := xaDwDisplay(dbg)
		dw0 := xaDwoMDebugSections(
			xaDwFilterUser(fs, true, nil),
			alAt(disp, 1),
			xaDwFilterUser(fs, nil, nil),
			append(alAt(disp, 3), []any{"<alien-runtime>"}),
			alAt(disp, 0),
			alAt(disp, 2),
			rel1,
		)
		nAnc := func() any { if pairp(symInfo) { return alWrap((nLoc - xaListLen(alHead(symInfo)))) }; return -1 }()
		rmap := func() any {
			if (pairp(symInfo) && (nAnc >= 0)) {
				return xaDwoMRenameMap(
					alHead(symInfo),
					xaDwoMDrop(syms, nAnc),
					nAnc,
					0,
					xaDwoRecMap(fs, map[any]any{}),
					xaDwoMSymNameSet(syms, map[any]any{}),
					map[any]any{},
				)
			} else {
				return map[any]any{}
			}
		}()
		symList := xaDwoMSymsToList(syms, 0, rmap, nil)
		orig := []any{
			xaDwoRd(b, 24, 4),
			alSub(b, 344, 368),
			alSub(b, 392, 472),
			text,
			data,
			bssAddr,
			bssSz,
			alWrap((dataAddr - textSz)),
			dataAddr,
			nTrel,
			func() any { if (nTrel > 0) { return alSub(b, trelOff, alWrap((trelOff + alWrap((nTrel * 8))))) }; return "" }(),
			nDrel,
			func() any { if (nDrel > 0) { return alSub(b, drelOff, alWrap((drelOff + alWrap((nDrel * 8))))) }; return "" }(),
		}
		dw := []any{
			xaDwAbbrev(),
			alAt(dw0, 0),
			alAt(dw0, 2),
			alAt(dw0, 4),
			alAt(dw0, 6),
			alAt(fr0, 0),
			xaDwoMEncRel(alAt(dw0, 1)),
			xaDwoMEncRel(alAt(dw0, 3)),
			xaDwoMEncRel(alAt(dw0, 5)),
			xaDwoMEncRel(alAt(dw0, 7)),
			xaDwoMEncRel(frels),
		}
		return xaDwoMAssemble(orig, dw, symList)
	}
}

// Build the `-g` source description list from parsed `xa-compile-air-obj-cli` options, or nil when `-g` is off.
func xaDwarfObjCliDbg(opts any) any {
	if (alGet(opts, "debug-comp-dir") == nil) {
		return nil
	} else {
		return []any{
			alGet(opts, "debug-comp-dir"),
			reverse(alGet(opts, "debug-src")),
			reverse(alGet(opts, "debug-rt")),
			reverse(alGet(opts, "debug-map")),
			alGet(opts, "debug-rt-root"),
		}
	}
}

// True for an Apple Mach-O 64 target triple supported by `-g`.
func xaDwoAppleTargetP(tgt any) any {
	return (alEqual(tgt, "aarch64-apple-darwin") ||
		alEqual(tgt, "aarch64-apple-ios") ||
		alEqual(tgt, "aarch64-apple-ios-sim"))
}

// Options of `xa-compile-air-obj-cli` beyond its own table: the `-g` source description (`--debug-comp-dir <dir>`,
// repeated `--debug-src <path>`, `--debug-rt <path>` and `--debug-map OLD=NEW`, and `--debug-rt-root <dir>`);
// anything else is the unknown-option error.
func xaDwarfObjCliOpt(a any, rest any, opts any) any {
	if (rest == nil) {
		panic(alCat("xa-compile-air-obj-cli: unknown option: ", alStr(a)))
	} else if alEqual(a, "--debug-comp-dir") {
		return xaObjCliParse(alTail(rest), alPut(opts, "debug-comp-dir", alHead(rest)))
	} else if alEqual(a, "--debug-src") {
		return xaObjCliParse(
			alTail(rest),
			alPut(opts, "debug-src", alCons(alHead(rest), alGet(opts, "debug-src"))),
		)
	} else if alEqual(a, "--debug-rt") {
		return xaObjCliParse(
			alTail(rest),
			alPut(opts, "debug-rt", alCons(alHead(rest), alGet(opts, "debug-rt"))),
		)
	} else if alEqual(a, "--debug-rt-root") {
		return xaObjCliParse(alTail(rest), alPut(opts, "debug-rt-root", alHead(rest)))
	} else if alEqual(a, "--debug-map") {
		eqp := stringFind(alHead(rest), "=", 0)
		if (eqp <= 0) {
			panic(alCat("xa-compile-air-obj-cli: --debug-map expects OLD=NEW, got: ", alHead(rest)))
		} else {
			return xaObjCliParse(
				alTail(rest),
				alPut(opts, "debug-map", alCons(alCons(alSub(alHead(rest), 0, eqp), alSub(alHead(rest), alWrap((eqp + 1)), alLen(alHead(rest)))), alGet(opts, "debug-map"))),
			)
		}
	} else {
		panic(alCat("xa-compile-air-obj-cli: unknown option: ", alStr(a)))
	}
}

// Rewrite object file `path` in place with DWARF debug info using `xa-dwarf-obj-add` (auto-detecting ELF64 or
// Mach-O 64 by magic bytes). Returns 0.
// !caps: (!fs !try)
func xaDwarfObjAddFile(path any, dbg any) any {
	writeFile(path, xaDwarfObjAdd(readFile(path), dbg))
	return 0
}

// After `xa-compile-air-obj-cli` wrote `out-obj`: with a `-g` source description, rewrite the object with debug
// info (x86-64/AArch64 Linux ELF and Apple Silicon Mach-O 64; Apple objects are already enriched in `xa-obj-finish-a64`).
// !caps: (!fs !try)
func xaDwarfObjCliPost(opts any, outObj any) any {
	tgt := alGet(opts, "target")
	if (alGet(opts, "debug-comp-dir") == nil) {
		return 0
	} else if alTruthy(xaDwoAppleTargetP(tgt)) {
		return 0
	} else if (!(alEqual(tgt, "x86-64-linux") || alEqual(tgt, "aarch64-linux"))) {
		panic(alCat("-g: debug info is not supported for --target ", alStr(tgt), " yet"))
	} else {
		return xaDwarfObjAddFile(outObj, xaDwarfObjCliDbg(opts))
	}
}

