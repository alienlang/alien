// [Alien pure view (go) | 214 fns, 0 structs | 21 effectful]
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

// Smallest cons-cell count shipped as a global-DAG static image; 16 packs medium quoted lists off the startup heap.
func xaQsMinCells() any {
	return 16
}

// Whether the global static quote DAG totals 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves.
func xaQsPrefaultP(ncells any) any {
	return (ncells >= 65536)
}

// Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
// numbers, strings, symbols); -1 at the first vector or map literal or other value.
func xaQsCellsLoop(stk any, n any) any {
	if (stk == nil) {
		return n
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (x == nil) {
			return xaQsCellsLoop(rem, n)
		} else if pairp(x) {
			if alTruthy(xaQsMarkerP(alHead(x))) {
				return -1
			} else {
				return xaQsCellsLoop(alCons(alHead(x), alCons(alTail(x), rem)), alWrap((n + 1)))
			}
		} else if (numberp(x) || f64p(x) || stringp(x) || symbolp(x)) {
			return xaQsCellsLoop(rem, n)
		} else {
			return -1
		}
	}
}

// True when quoted datum `qv` ships as a lazily unpacked static image: an encodable pair of at least
// `xa-qs-min-cells` cells.
func xaQsStaticP(qv any) any {
	return (pairp(qv) && (xaQsCellsLoop([]any{qv}, 0) >= xaQsMinCells()))
}

// Static quote slot labels added to the quote list `qs` in front of the pre-compile list `old`.
func xaQsNewLbls(qs any, old any, mod any, acc any) any {
	if ((qs == nil) || alEq(qs, old)) {
		return acc
	} else {
		ent := alHead(qs)
		return xaQsNewLbls(
			alTail(qs),
			old,
			mod,
			func() any { if alTruthy(xaQsStaticP(alTail(ent))) { return alCons(xaObjSym("xq_", alHead(ent), mod), acc) }; return acc }(),
		)
	}
}

// True when slot label `s` appears in `lbls`.
func xaQsLblInP(s any, lbls any) any {
	if (lbls == nil) {
		return nil
	} else if alEqual(s, alHead(lbls)) {
		return true
	} else {
		return xaQsLblInP(s, alTail(lbls))
	}
}

// True when an instruction's operand list `ops` references any static quote slot in `lbls`.
func xaQsInsHasP(ops any, lbls any) any {
	if (!pairp(ops)) {
		return nil
	} else if (stringp(alHead(ops)) && alTruthy(xaQsLblInP(alHead(ops), lbls))) {
		return true
	} else {
		return xaQsInsHasP(alTail(ops), lbls)
	}
}

// Rewrite one function's final IR so every instruction touching a static quote slot first runs `call xa_qs_chk`,
// which leaves the flags and all registers intact.
func xaQsRewriteIr(ir any, lbls any, acc any) any {
	if (ir == nil) {
		return reverse(acc)
	} else {
		ins := alHead(ir)
		hit := alAnd(pairp(ins), func() any { return xaQsInsHasP(alTail(ins), lbls) })
		return xaQsRewriteIr(
			alTail(ir),
			lbls,
			alCons(ins, func() any { if alTruthy(hit) { return alCons([]any{9, "xa_qs_chk"}, acc) }; return acc }()),
		)
	}
}

// Resolve non-pair, non-nil, non-small-fixnum atom `x` to `(list lbl tag qmod1 wide-m1 wide-rev1 nwide1)` for `xa-qs-hc-u`.
// local
func xaQsAtomInfo(x any, qmod any, wideM any, wideRev any, nwide any) any {
	if f64p(x) {
		pr := xaCmodAddQuote(x, qmod)
		return []any{xaObjSym("xq_", alHead(pr), alTail(pr)), 2, alTail(pr), wideM, wideRev, nwide}
	} else if numberp(x) {
		if alTruthy(xaFixnumFits(x)) {
			hit := alGet(wideM, x)
			if (!(hit == nil)) {
				return []any{hit, 2, qmod, wideM, wideRev, nwide}
			} else {
				lbl := xaObjSym("xqw_", nwide, qmod)
				return []any{
					lbl,
					2,
					qmod,
					alPut(wideM, x, lbl),
					alCons(alCons(lbl, (x * 8)), wideRev),
					alWrap((nwide + 1)),
				}
			}
		} else {
			pr := xaCmodInternBig(alStr(x), qmod)
			return []any{xaObjSym("xbig_", alHead(pr), alTail(pr)), 2, alTail(pr), wideM, wideRev, nwide}
		}
	} else if stringp(x) {
		if (alLen(x) == 0) {
			return []any{"rt_val_empty_str", 2, qmod, wideM, wideRev, nwide}
		} else {
			pr := xaCmodInternStr(x, qmod)
			return []any{xaObjSym("xstr_", alHead(pr), alTail(pr)), 4, alTail(pr), wideM, wideRev, nwide}
		}
	} else {
		low := stringDowncase(alStr(x))
		if alEqual(low, "t") {
			return []any{"rt_val_t", 2, qmod, wideM, wideRev, nwide}
		} else {
			pr := xaCmodInternSym(low, qmod)
			return []any{xaObjSym("xsym_", alHead(pr), alTail(pr)), 2, alTail(pr), wideM, wideRev, nwide}
		}
	}
}

// Little-endian 8-byte image word for wide fixnum `w` (may exceed fixnum range, split into two 32-bit halves).
func xaQsWordBytes(w any) any {
	if ((w >= -1152921504606846976) && (w <= 1152921504606846975)) {
		return bytesU64(w)
	} else {
		lo := alMod(w, 4294967296)
		hi := alMod(alDiv((w - lo), 4294967296), 4294967296)
		return bytesConcat([]any{bytesU32(lo), bytesU32(hi)})
	}
}

// Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
// local
func xaQsPushCell(carW any, cdrW any, acc any) any {
	if (cdrW < 268435456) {
		return alCons(bytesU64((carW | alWrap(alShl(cdrW, 32)))), acc)
	} else {
		return alCons(bytesU32(cdrW), alCons(bytesU32(carW), acc))
	}
}

// Fused in-place `!map`/`!vec` bottom-up DAG hash-conser for static quotes using unique `(vec)` sentinel `mark`
// (collision-free since `xa-qs-static-p` rejects vectors), eliminating per-pair vector/HAMT copies and tag conses.
// local
// !unique: srcM: !map, hcF: !map, hcS: !map, misc: !vec
func xaQsHcU(sq any, rootsRev any, qid any, stk any, wStk any, mark any, srcM map[any]any, hcF map[any]any, hcS map[any]any, misc []any, bytesRev any, ncells int64) any {
	if (stk == nil) {
		roots1 := alCons(alCons(qid, alShr(alHead(wStk), 3)), rootsRev)
		if (sq == nil) {
			return []any{
				reverse(roots1),
				[]any{
					alAt(misc, 0),
					srcM,
					alAt(misc, 1),
					alAt(misc, 2),
					alAt(misc, 3),
					alAt(misc, 4),
					alAt(misc, 5),
					hcF,
					hcS,
					bytesRev,
					ncells,
				},
			}
		} else {
			ent := alHead(sq)
			return xaQsHcU(
				alTail(sq),
				roots1,
				alHead(ent),
				[]any{alTail(ent)},
				nil,
				mark,
				srcM,
				hcF,
				hcS,
				misc,
				bytesRev,
				ncells,
			)
		}
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		if alEq(top, mark) {
			cdrW := alHead(wStk)
			w1 := alTail(wStk)
			carW := alHead(w1)
			w2 := alTail(w1)
			fastP := ((carW < 1073741824) && (cdrW < 1073741824))
			k := func() any { if alTruthy(fastP) { return (alWrap(alShl(carW, 30)) | cdrW) }; return ((carW * 4294967296) + cdrW) }()
			hit := func() any { if alTruthy(fastP) { return alGet(hcF, k) }; return alGet(hcS, k) }()
			if (!(hit == nil)) {
				return xaQsHcU(
					sq,
					rootsRev,
					qid,
					rem,
					alCons((alWrap(alShl(hit, 3)) | 1), w2),
					mark,
					srcM,
					hcF,
					hcS,
					misc,
					bytesRev,
					ncells,
				)
			} else {
				_chk := func() any { if (ncells >= 536870912) { return func() any { panic("xa-qs-intern-pair: DAG cell index overflow") }() }; return nil }()
				return xaQsHcU(
					sq,
					rootsRev,
					qid,
					rem,
					alCons((alWrap(alShl(ncells, 3)) | 1), w2),
					mark,
					srcM,
					func() any { if alTruthy(fastP) { return alPut(hcF, k, ncells) }; return hcF }(),
					func() any { if alTruthy(fastP) { return hcS }; return alPut(hcS, k, ncells) }(),
					misc,
					xaQsPushCell(carW, cdrW, bytesRev),
					alWrap((ncells + 1)),
				)
			}
		} else if pairp(top) {
			return xaQsHcU(
				sq,
				rootsRev,
				qid,
				alCons(alHead(top), alCons(alTail(top), alCons(mark, rem))),
				wStk,
				mark,
				srcM,
				hcF,
				hcS,
				misc,
				bytesRev,
				ncells,
			)
		} else if (top == nil) {
			return xaQsHcU(sq, rootsRev, qid, rem, alCons(7, wStk), mark, srcM, hcF, hcS, misc, bytesRev, ncells)
		} else if (numberp(top) && (!f64p(top)) && (top >= -268435456) && (top <= 268435455)) {
			w0 := alWrap((top * 8))
			return xaQsHcU(
				sq,
				rootsRev,
				qid,
				rem,
				alCons(func() any { if (w0 < 0) { return (w0 + 4294967296) }; return w0 }(), wStk),
				mark,
				srcM,
				hcF,
				hcS,
				misc,
				bytesRev,
				ncells,
			)
		} else {
			info := xaQsAtomInfo(top, alAt(misc, 0), alAt(misc, 3), alAt(misc, 4), alAt(misc, 5))
			lbl := nth(0, info)
			tag := nth(1, info)
			var m1 []any = vecSet(
				vecSet(vecSet(vecSet(misc, 0, nth(2, info)), 3, nth(3, info)), 4, nth(4, info)),
				5,
				nth(5, info),
			) // !unique
			hit := alGet(srcM, lbl)
			if (!(hit == nil)) {
				return xaQsHcU(
					sq,
					rootsRev,
					qid,
					rem,
					alCons((alWrap(alShl(hit, 3)) | tag), wStk),
					mark,
					srcM,
					hcF,
					hcS,
					m1,
					bytesRev,
					ncells,
				)
			} else {
				idx := alAt(m1, 2)
				_chk := func() any { if (idx >= 536870912) { return func() any { panic("xa-qs-src-word: source table index overflow") }() }; return nil }()
				var m2 []any = vecSet(vecSet(m1, 1, alCons(lbl, alAt(m1, 1))), 2, alWrap((idx + 1))) // !unique
				return xaQsHcU(
					sq,
					rootsRev,
					qid,
					rem,
					alCons((alWrap(alShl(idx, 3)) | tag), wStk),
					mark,
					alPut(srcM, lbl, idx),
					hcF,
					hcS,
					m2,
					bytesRev,
					ncells,
				)
			}
		}
	}
}

// Hash-cons every static quote of `sq` (`(qid . datum)` entries) into one shared DAG; returns `#(roots-fwd st)`.
func xaQsImagesLoop(sq any, rootsRev any, st any) any {
	if (sq == nil) {
		return []any{reverse(rootsRev), st}
	} else {
		ent := alHead(sq)
		s1 := alAt(st, 1)
		s7 := alAt(st, 7)
		s8 := alAt(st, 8)
		var srcM map[any]any = func() any { if (alLen(s1) == 0) { return map[any]any{} }; return xaAirCopyToUmap(mapKeys(s1), s1, map[any]any{}) }() // !unique
		var hcF map[any]any = func() any { if (alLen(s7) == 0) { return map[any]any{} }; return xaAirCopyToUmap(mapKeys(s7), s7, map[any]any{}) }() // !unique
		var hcS map[any]any = func() any { if (alLen(s8) == 0) { return map[any]any{} }; return xaAirCopyToUmap(mapKeys(s8), s8, map[any]any{}) }() // !unique
		var misc []any = []any{alAt(st, 0), alAt(st, 2), alAt(st, 3), alAt(st, 4), alAt(st, 5), alAt(st, 6)} // !unique
		return xaQsHcU(
			alTail(sq),
			rootsRev,
			alHead(ent),
			[]any{alTail(ent)},
			nil,
			[]any{},
			srcM,
			hcF,
			hcS,
			misc,
			alAt(st, 9),
			alAt(st, 10),
		)
	}
}

// Static quote entries of the emission-ordered quote list `rquos`, kept in order.
func xaQsStaticQuos(rquos any, acc any) any {
	if (rquos == nil) {
		return reverse(acc)
	} else if alTruthy(xaQsStaticP(alTail(alHead(rquos)))) {
		return xaQsStaticQuos(alTail(rquos), alCons(alHead(rquos), acc))
	} else {
		return xaQsStaticQuos(alTail(rquos), acc)
	}
}

// Build a map of static quote IDs for O(1) filtering in `xa-qs-eager-quos`.
func xaQsQidSet(sq any, m any) any {
	if (sq == nil) {
		return m
	} else {
		return xaQsQidSet(alTail(sq), alPut(m, alHead(alHead(sq)), true))
	}
}

// The emission-ordered quote list `rquos` without the static entries in `sq-m`: the quotes `xa_init_program` builds.
func xaQsEagerQuos(rquos any, sqM any, acc any) any {
	if (rquos == nil) {
		return reverse(acc)
	} else if alHas(sqM, alHead(alHead(rquos))) {
		return xaQsEagerQuos(alTail(rquos), sqM, acc)
	} else {
		return xaQsEagerQuos(alTail(rquos), sqM, alCons(alHead(rquos), acc))
	}
}

// Prepend wide-fixnum 8-byte data slots onto reversed data accumulator `acc`.
// local
func xaQsWideItems(ws any, acc any) any {
	if (ws == nil) {
		return acc
	} else {
		w := alHead(ws)
		return xaQsWideItems(
			alTail(ws),
			alCons([]any{48, xaQsWordBytes(alTail(w))}, alCons([]any{0, alHead(w)}, acc)),
		)
	}
}

// Prepend `(root-byte-off+1, &xq_<qid>)` pairs for each static quote onto reversed data accumulator `acc`.
// local
func xaQsRootItems(roots any, mod any, acc any) any {
	if (roots == nil) {
		return acc
	} else {
		r := alHead(roots)
		return xaQsRootItems(
			alTail(roots),
			mod,
			alCons([]any{47, xaObjSym("xq_", alHead(r), mod)}, alCons([]any{46, alWrap((alWrap((alTail(r) * 24)) + 1))}, acc)),
		)
	}
}

// Prepend the source table entries (labels in index order) onto `acc`.
func xaQsSrcItems(lbls any, acc any) any {
	if (lbls == nil) {
		return acc
	} else {
		return xaQsSrcItems(alTail(lbls), alCons([]any{47, alHead(lbls)}, acc))
	}
}

// User-data records for the compact global DAG (`xa_qs_state`, wide fixnums, `xa_qs_src`, `xa_qs_roots`, `xqp_all`)
// followed by the 16-aligned `.bss` target buffer `xa_qs_cells` (moved to NOBITS by `xa-rt-bss-split`).
func xaQsData(roots any, wideRev any, srcs any, packedBytes any, ncells any, mod any) any {
	bssBytes := (alWrap((alWrap((ncells * 24)) + 15)) & -16)
	return reverse(
		func() any {
			__th_1 := []any{
				[]any{46, bssBytes},
				[]any{46, xaListLen(roots)},
				[]any{46, ncells},
				[]any{46, 0},
				[]any{46, 0},
				[]any{46, 0},
				[]any{0, "xa_qs_state"},
				[]any{50},
			}
			__th_2 := xaQsWideItems(reverse(wideRev), __th_1)
			__th_3 := alCons([]any{0, "xa_qs_src"}, __th_2)
			__th_4 := xaQsSrcItems(srcs, __th_3)
			__th_5 := alCons([]any{0, "xa_qs_roots"}, __th_4)
			__th_6 := xaQsRootItems(roots, mod, __th_5)
			__th_7 := alCons([]any{0, "xqp_all"}, __th_6)
			__th_8 := alCons([]any{48, packedBytes}, __th_7)
			__th_9 := alCons([]any{51}, __th_8)
			__th_10 := alCons([]any{0, "xa_qs_cells"}, __th_9)
			return alCons([]any{49, bssBytes}, __th_10)
		}(),
	)
}

// Append one field unpack of `xa_qs_fix`: load u32 `[rdi+src-off]`, decode tag 1 (DAG cell), 2 (source slot),
// 4 (static string), or sign-extended small fixnum / nil (7), and store the 64-bit value at `[rdx+dst-off]`.
func xaQsFixFieldIr(srcOff any, dstOff any, sfx any, acc any) any {
	la := alCat(".Lxa_qs_fa", sfx)
	lb := alCat(".Lxa_qs_fb", sfx)
	lc := alCat(".Lxa_qs_fc", sfx)
	le := alCat(".Lxa_qs_fe", sfx)
	return xaAsm(
		acc,
		movRm32(0, 7, srcOff),
		movRr(9, 0),
		andRi(9, 7),
		cmpRi(9, 1),
		jcc("ne", la),
		shrRi(0, 3),
		imulRri(0, 0, 24),
		addRr(0, 6),
		addRi(0, 1),
		jmp(le),
		label(la),
		cmpRi(9, 2),
		jcc("ne", lb),
		shrRi(0, 3),
		movRx64(0, 8, 0),
		movRm(0, 0, 0),
		jmp(le),
		label(lb),
		cmpRi(9, 4),
		jcc("ne", lc),
		shrRi(0, 3),
		movRx64(0, 8, 0),
		addRi(0, 2),
		jmp(le),
		label(lc),
		shlRi(0, 32),
		sarRi(0, 32),
		label(le),
		movMr(2, dstOff, 0),
	)
}

// Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` returns immediately when `[xa_qs_state]` is set;
// otherwise it takes the spin lock at `[xa_qs_state+8]`, optionally kicks `rt_w2s_qs_pf_kick` on `xa_qs_cells`,
// runs `xa_qs_fix` to unpack `xqp_all` into `.bss` `xa_qs_cells` and populate all `xq_*` root slots, publishes the
// flag and unlocks while preserving flags and every register.
func xaQsRoutinesIr() any {
	pushfq := bytesByte(156)
	popfq := bytesByte(157)
	a0 := xaAsm(
		nil,
		label("xa_qs_chk"),
		ascii(pushfq),
		push(0),
		movRrip(0, "xa_qs_state"),
		testRr(0, 0),
		jcc("e", ".Lxa_qs_slow"),
		pop(0),
		ascii(popfq),
		ret(),
		label(".Lxa_qs_slow"),
		push(3),
		push(1),
		push(2),
		push(6),
		push(7),
		push(8),
		push(9),
		push(10),
		push(11),
		leaRip(3, "xa_qs_state"),
		movRm(0, 3, 16),
		cmpRi(0, 1),
		jcc("ne", ".Lxa_qs_retry"),
		movRgs(0, 224),
		push(0),
		movRr(3, 4),
		andRi(4, -16),
		leaRip(7, "xa_qs_state"),
		addRi(7, 16),
		leaRip(6, "xa_qs_cells"),
		movRm(2, 7, 24),
		addRr(2, 6),
		call("rt_w2s_qs_pf_kick"),
		movRr(4, 3),
		pop(0),
		movGsr(224, 0),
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
		pop(7),
		pop(6),
		pop(2),
		pop(1),
		pop(3),
		pop(0),
		ascii(popfq),
		ret(),
	)
	return xaQsFixIr(a0)
}

// Append leaf `xa_qs_fix` IR onto reversed accumulator `a0` and return the combined forward IR list.
// Unpacks `xqp_all` into `.bss` `xa_qs_cells` and populates `xa_qs_roots` without touching `rsp`/`rbp`/XMM.
func xaQsFixIr(a0 any) any {
	a1 := xaAsm(
		a0,
		label("xa_qs_fix"),
		leaRip(6, "xa_qs_cells"),
		movRr(2, 6),
		leaRip(7, "xqp_all"),
		movRm(1, 3, 24),
		leaRip(8, "xa_qs_src"),
		movRi(11, 6152),
		label(".Lxa_qs_cell"),
		testRr(1, 1),
		jcc("e", ".Lxa_qs_roots"),
		movMr(2, 0, 11),
	)
	a2 := xaQsFixFieldIr(4, 16, "d", xaQsFixFieldIr(0, 8, "a", a1))
	return reverse(
		xaAsm(
			a2,
			addRi(7, 8),
			addRi(2, 24),
			subRi(1, 1),
			jmp(".Lxa_qs_cell"),
			label(".Lxa_qs_roots"),
			leaRip(7, "xa_qs_roots"),
			movRm(1, 3, 32),
			label(".Lxa_qs_rloop"),
			testRr(1, 1),
			jcc("e", ".Lxa_qs_done"),
			movRm(0, 7, 0),
			addRr(0, 6),
			movRm(9, 7, 8),
			movMr(9, 0, 0),
			addRi(7, 16),
			subRi(1, 1),
			jmp(".Lxa_qs_rloop"),
			label(".Lxa_qs_done"),
			ret(),
		),
	)
}

// Startup IR run first in `xa_init_program` when the global DAG has 64Ki+ cells: it calls `rt_w2s_qs_prefault`
// over the `.bss` cell buffer `[xa_qs_cells, xa_qs_cells + bss_bytes)`.
func xaQsPrefaultIr() any {
	return reverse(
		xaAsm(
			nil,
			leaRip(7, "xa_qs_state"),
			addRi(7, 16),
			leaRip(6, "xa_qs_cells"),
			movRm(2, 7, 24),
			addRr(2, 6),
			call("rt_w2s_qs_prefault"),
		),
	)
}

// `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
// (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are hash-consed into one compact global
// DAG unpacked lazily into `.bss` `xa_qs_cells`, while small quotes stay in `xa_init_program`.
func xaAirM4bCompileInitProgramQs(cmod any, topFn any, sst any) any {
	qmod0 := xaCmodUpd(cmod, _code, nil, _cold, nil)
	sq := xaQsStaticQuos(reverse(xaCmodXcmquos(qmod0)), nil)
	if (sq == nil) {
		return alCons(xaAirM4bInitProgramCore(qmod0, reverse(xaCmodXcmquos(qmod0)), topFn, sst, nil), nil)
	} else {
		st0 := []any{qmod0, map[any]any{}, nil, 0, map[any]any{}, nil, 0, map[any]any{}, map[any]any{}, nil, 0}
		ir := xaQsImagesLoop(sq, nil, st0)
		st1 := alAt(ir, 1)
		qmod1 := alAt(st1, 0)
		ncells := alAt(st1, 10)
		preIr := func() any { if alTruthy(xaQsPrefaultP(ncells)) { return xaQsPrefaultIr() }; return nil }()
		eager := xaQsEagerQuos(reverse(xaCmodXcmquos(qmod1)), xaQsQidSet(sq, map[any]any{}), nil)
		ipr := xaAirM4bInitProgramCore(qmod1, eager, topFn, sst, preIr)
		sst2 := xaStreamAddIr(xaQsRoutinesIr(), 4194304, alTail(ipr))
		packed := bytesConcat(reverse(alAt(st1, 9)))
		return alCons(alCons(alHead(ipr), sst2), xaQsData(alAt(ir, 0), alAt(st1, 5), reverse(alAt(st1, 2)), packed, ncells, qmod1))
	}
}

// Build pooled AOT data, then append the separately laid-out static quote images when present.
func xaAirM4bUserDataQs(mod any, qsd any) any {
	data := xaBuildUserDataPooled(mod)
	if (qsd == nil) {
		return data
	} else {
		return xaAppendFast(data, qsd)
	}
}

// Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
func xaAirM4bCompileInitProgram(cmod any, topFn any, sst any) any {
	qmod0 := xaCmodUpd(cmod, _code, nil, _cold, nil)
	return xaAirM4bInitProgramCore(qmod0, reverse(xaCmodXcmquos(qmod0)), topFn, sst, nil)
}

// Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
// IR `pre-ir` runs right after the prologue, before symbol interning.
func xaAirM4bInitProgramCore(qmod0 any, rquos any, topFn any, sst any, preIr any) any {
	initregs := []any{3, 14, 15}
	ctx0 := makeXaFnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, initregs, 0, nil)
	if (xaListLen(rquos) >= 16) {
		pi := xaInitPreinternQuotes(rquos, 0, 0, 0, nil, qmod0)
		maxs := nth(0, pi)
		totw := nth(1, pi)
		wquos := nth(2, pi)
		smod2 := nth(3, pi)
		nslots0 := (3 + maxs)
		nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
		objpfx := xaCmodXcmobjpfx(smod2)
		pbuf0 := xaAsm(nil, label("xa_init_program"))
		pbuf1 := xaRtProWith(nslots, 0, pbuf0)
		pbuf2 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, xaRevPrepend(preIr, pbuf1))
		pbuf3 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, pbuf2)
		sst1 := xaStreamAddIr(xaPeepholeForMod(reverse(pbuf3), smod2), 4194304, sst)
		sst2 := xaInitStreamParQuotes(wquos, rquos, totw, 0, xaCmodO2P(smod2), smod2, 4194304, sst1)
		fbuf := xaAsm(nil, call("rt_freeze_const_globals"))
		topcode := func() any { if (xaCmodXcmtops(smod2) == nil) { return nil }; return xaAsm(nil, call(alCat("xfn_", topFn))) }()
		tpr := xaEmitInitTopcode(topcode, true, smod2, fbuf)
		smod2b := alTail(tpr)
		tbuf := xaRtEpiOnto(alHead(tpr))
		sst3 := xaStreamAddIr(xaPeepholeForMod(reverse(tbuf), smod2b), 4194304, sst2)
		smod3 := xaCmodUpd(smod2b, _code, nil)
		return alCons(smod3, sst3)
	} else {
		rq := xaInitQuotesLoop(rquos, ctx0, qmod0)
		ctx2 := alHead(rq)
		qmod1 := alTail(rq)
		quocode := reverse(xaCmodXcmcode(qmod1))
		smod2 := xaCmodUpd(qmod1, _code, nil)
		objpfx := xaCmodXcmobjpfx(smod2)
		nslots0 := (3 + xaFnctxXfcmaxslot(ctx2))
		nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
		buf := xaAsm(nil, label("xa_init_program"))
		buf_2 := xaRtProWith(nslots, 0, buf)
		buf_3 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, xaRevPrepend(preIr, buf_2))
		buf_4 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3)
		buf_5 := xaRevPrepend(quocode, buf_4)
		buf_6 := xaAsm(buf_5, call("rt_freeze_const_globals"))
		topcode := func() any { if (xaCmodXcmtops(smod2) == nil) { return nil }; return xaAsm(nil, call(alCat("xfn_", topFn))) }()
		tpr := xaEmitInitTopcode(topcode, true, smod2, buf_6)
		smod2b := alTail(tpr)
		buf_7 := xaRtEpiOnto(alHead(tpr))
		opt := xaPeepholeForMod(reverse(buf_7), smod2b)
		sst2 := xaStreamAddIr(opt, 4194304, sst)
		smod3 := xaCmodUpd(smod2b, _code, nil)
		return alCons(smod3, sst2)
	}
}

// Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
func xaAirM4bBcloTargetFns(refs any, tbl any, acc any) any {
	if (refs == nil) {
		return acc
	} else {
		hit := xaSbGet(alHead(refs), tbl)
		if (hit == nil) {
			return xaAirM4bBcloTargetFns(alTail(refs), tbl, acc)
		} else {
			return xaAirM4bBcloTargetFns(alTail(refs), tbl, alCons(nth(0, alTail(hit)), acc))
		}
	}
}

// Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
func xaAirM4bMergeBclosLoop(xs any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		if (xaSbGet(x, seen) == nil) {
			return xaAirM4bMergeBclosLoop(alTail(xs), xaSbPut(x, true, seen), alCons(x, acc))
		} else {
			return xaAirM4bMergeBclosLoop(alTail(xs), seen, acc)
		}
	}
}

// Merge two builtin-closure reference lists without duplicates.
func xaAirM4bMergeBclos(a any, b any) any {
	return xaAirM4bMergeBclosLoop(xaAppendFast(a, b), map[any]any{}, nil)
}

// Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program.
func xaAirM4bStaticRtRoots() any {
	return []any{
		"rt_gc_run",
		"rt_intern_buf",
		"rt_err_notfn",
		"rt_err_arity",
		"rt_err_arity_clo",
		"rt_err_type",
		"rt_err_i64_val",
		"rt_err_catch_depth",
		"rt_fatal_str",
		"rt_b_vec",
		"rt_arena_unwind_to",
		"rt_arena_unwind_to_depth",
		"rt_sigaction_ign_pipe",
		"rt_init_main_stk",
		"rt_w1s_init_heap",
		"rt_freeze_const_globals",
		"rt_find_export",
		"rt_write_cstr",
		"rt_write_all",
		"rt_w1s_str_from_cstr",
		"rt_b_cons",
		"rt_b_reverse",
		"rt_prim_oob",
		"rt_sb_stack_err",
		"rt_alloc",
		"rt_alloc_slow",
		"rt_rem_slot",
		"rt_cli_env_telemetry",
		"rt_print_profile",
	}
}

// Minimal startup roots for compact shaken static ELFs (`dd-p` adds `m4b_parse_cli_dashdash` deps when `cli-args` is live).
func xaAirM4bStaticRtRootsCompact(ddP any) any {
	base := []any{
		"rt_intern_buf",
		"rt_freeze_const_globals",
		"rt_sigaction_ign_pipe",
		"rt_init_main_stk",
		"rt_w1s_init_heap",
		"rt_find_export",
		"rt_write_cstr",
		"rt_write_all",
		"rt_cli_env_telemetry",
		"rt_print_profile",
		"rt_fatal_str",
		"rt_call_clo",
	}
	if alTruthy(ddP) {
		return alCons("rt_w1s_str_from_cstr", alCons("rt_b_cons", base))
	} else {
		return base
	}
}

// Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling.
func xaAirM4bGenericCliRoots() any {
	return []any{
		"rt_cstr_to_num",
		"rt_b_parse_lisp",
		"rt_cli_args_list",
		"rt_apply_list",
		"rt_w1s_str_from_cstr",
		"rt_b_cons",
		"rt_b_reverse",
		"rt_cli_file_arg",
		"rt_cli_aln_file_arg",
		"rt_cli_aln_manifest",
		"rt_cli_validate_flags",
		"rt_cli_run_repl",
		"rt_cli_run_comp_daemon",
		"rt_cli_emit_result",
	}
}

// Check every exported function in `names` against `funs`: mode `'zero` requires arity == 0, `'repl` checks arity == 2 or -1.
// local
func xaAirM4bExportsArityLoop(names any, cmod any, funs any, mode any) any {
	if (names == nil) {
		return alEq(mode, alSym("zero"))
	} else {
		nm := alHead(names)
		if (!(alTruthy(xaAirM4bExportP(cmod, nm)))) {
			return xaAirM4bExportsArityLoop(alTail(names), cmod, funs, mode)
		} else {
			rec := xaSbGetVal(nm, funs)
			ar := func() any { if pairp(rec) { return nth(1, rec) }; return -1 }()
			if alEq(mode, alSym("zero")) {
				if (numberp(ar) && (ar == 0)) {
					return xaAirM4bExportsArityLoop(alTail(names), cmod, funs, mode)
				} else {
					return nil
				}
			} else if (numberp(ar) && ((ar == 2) || (ar == -1))) {
				return true
			} else {
				return xaAirM4bExportsArityLoop(alTail(names), cmod, funs, mode)
			}
		}
	}
}

// True when every exported function in `cmod` has fixed arity 0 (so CLI argument flags cannot invoke any export).
func xaAirM4bExportsAllZeroP(cmod any) any {
	return alAnd(
		(!(cmod == nil)),
		func() any {
			return xaAirM4bExportsArityLoop(xaCmodXcmfunord(cmod), cmod, xaCmodXcmfuns(cmod), alSym("zero"))
		},
	)
}

// True when at least one exported function in `cmod` can serve as a 2-arg `--repl-step` handler (arity 2 or variadic).
func xaAirM4bExportsHasReplStepP(cmod any) any {
	return alAnd(
		(!(cmod == nil)),
		func() any {
			return xaAirM4bExportsArityLoop(xaCmodXcmfunord(cmod), cmod, xaCmodXcmfuns(cmod), alSym("repl"))
		},
	)
}

// Compute the shaken x86-64 trampoline bitmask from `cli-main-p`, kept runtime set `rt-kept`, `u-refs`, and `bclo-refs0`.
func xaAirM4bTrampMaskFromKept(cliMainP any, rtKept any, uRefs any, bcloRefs0 any) any {
	m0 := func() any { if alTruthy(cliMainP) { return 1 }; return 0 }()
	m1 := func() any { if alTruthy(xaSbHasP("rt_gc_run", rtKept)) { return (m0 | 2) }; return m0 }()
	tryP := alOr(
		xaSbHasP("rt_b_xa_try", rtKept),
		func() any {
			return alOr(
				xaAirRtRefsUseTryP(uRefs),
				func() any {
					return alOr(
						xaSbHasP("rt_w2p_try_fresh_arena", rtKept),
						func() any {
							return xaSbHasP("rt_w2p_exec_future_inline_try", rtKept)
						},
					)
				},
			)
		},
	)
	catchP := alAnd(
		(!alTruthy(tryP)),
		func() any {
			return alOr(
				xaSbHasP("rt_catch_barrier", rtKept),
				func() any {
					return alOr(
						xaSbHasP("rt_unwind_return", rtKept),
						func() any {
							return alOr(
								xaSbHasP("rt_bad_ret", rtKept),
								func() any {
									return alOr(
										xaSbHasP("rt_w2p_call_clo_barrier", rtKept),
										func() any {
											return alOr(
												xaAirRtInListP("rt_catch_barrier", uRefs),
												func() any {
													return xaAirRtInListP("rt_unwind_return", uRefs)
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
	m2 := func() any {
		if alTruthy(tryP) {
			return (m1 | 4)
		} else if alTruthy(catchP) {
			return (m1 | 1024)
		} else {
			return m1
		}
	}()
	m3 := func() any {
		if (alTruthy(xaSbHasP("rt_clone_thread", rtKept)) ||
			alTruthy(xaSbHasP("rt_pal_spawn_thread", rtKept)) ||
			alTruthy(xaSbHasP("rt_pal_thread_spawn", rtKept))) {
			return (m2 | 8)
		} else {
			return m2
		}
	}()
	m4 := func() any {
		if (alTruthy(xaSbHasP("rt_tail_guard", rtKept)) ||
			alTruthy(xaSbHasP("rt_tail_guard_chk", rtKept)) ||
			alTruthy(xaAirRtInListP("rt_tail_guard", uRefs))) {
			return (m3 | 32)
		} else {
			return m3
		}
	}()
	m5 := func() any {
		if (alTruthy(xaSbHasP("rt_call_clo_vec", rtKept)) ||
			alTruthy(xaSbHasP("rt_b_apply", rtKept)) ||
			alTruthy(xaSbHasP("rt_w1s_apply", rtKept)) ||
			alTruthy(xaSbHasP("rt_apply_list", rtKept)) ||
			alTruthy(xaSbHasP("rt_apply_list_plain", rtKept)) ||
			alTruthy(xaSbHasP("rt_w2p_task_vec_entry", rtKept)) ||
			alTruthy(xaSbHasP("rt_call_clo_task_vec", rtKept))) {
			return (m4 | 64)
		} else {
			return m4
		}
	}()
	m6 := func() any {
		if (alTruthy(xaSbHasP("rt_b_cli_args", rtKept)) ||
			alTruthy(xaAirRtInListP("rt_b_cli_args", uRefs)) ||
			alTruthy(xaAirRtInListP("rt_clo_cli_args", bcloRefs0))) {
			return (m5 | 128)
		} else {
			return m5
		}
	}()
	sbljP := alOr(
		tryP,
		func() any {
			return alOr(
				xaSbHasP("rt_fatal_str", rtKept),
				func() any {
					return alOr(
						xaSbHasP("rt_b_error", rtKept),
						func() any {
							return alOr(
								xaSbHasP("rt_w2s_error_uncaught", rtKept),
								func() any {
									return alOr(
										xaSbHasP("rt_sb_longjmp", rtKept),
										func() any {
											return alOr(
												xaSbHasP("rt_jit_invoke_tramp", rtKept),
												func() any {
													return xaSbHasP("rt_w2p_actor_catch", rtKept)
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
	m7 := func() any { if alTruthy(sbljP) { return (m6 | 256) }; return m6 }()
	if (alTruthy(xaSbHasP("rt_crc32c_raw", rtKept)) || alTruthy(xaSbHasP("rt_crc32c_hw", rtKept))) {
		return (m7 | 512)
	} else {
		return m7
	}
}

// Prove the startup lookup for export name `nm` succeeds using the exact export rules of `xa-build-user-data`.
func xaAirM4bExportP(cmod any, nm any) any {
	return alAnd(
		xaSbHasP(nm, xaCmodXcmfuns(cmod)),
		func() any {
			return alAnd(
				xaStrInListP(nm, xaCmodXcmfunord(cmod)),
				func() any {
					return func() any {
						exps := xaCmodXcmexports(cmod)
						if (exps == nil) {
							return (xaSbGetVal(nm, xaCmodXcmlocals(cmod)) == nil)
						} else {
							return xaStrInListP(nm, exps)
						}
					}()
				},
			)
		},
	)
}

// Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence.
func xaAirM4bMainExportP(cmod any) any {
	return xaAirM4bExportP(cmod, "xa-cli-main")
}

// True when `cmod` exports both `--compile-daemon` hooks (`xa-daemon-prefix` and `xa-daemon-compile`).
func xaAirM4bDaemonExportP(cmod any) any {
	return alAnd(
		xaAirM4bExportP(cmod, "xa-daemon-prefix"),
		func() any {
			return xaAirM4bExportP(cmod, "xa-daemon-compile")
		},
	)
}

// Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
func xaAirM4bExtraRootsOpts(cmod any, bcloRefs any, bcloTbl any, usesJitP any) any {
	base := xaAirM4bStaticRtRoots()
	r0a := func() any { if alTruthy(xaAirM4bMainExportP(cmod)) { return base }; return xaRevPrepend(xaAirM4bGenericCliRoots(), base) }()
	r0 := func() any { if alTruthy(usesJitP) { return alCons("rt_sandbox_worker_main", alCons("rt_w2s_jit_cli_exec", alCons("rt_w2s_jit_cli_cleanup", r0a))) }; return r0a }()
	__th_1 := func() any { if (xaCmodXcmbigord(cmod) == nil) { return r0 }; return alCons("rt_cstr_to_num", r0) }()
	__th_2 := xaAirRtScanQuosRoots(xaCmodXcmquos(cmod), nil, __th_1)
	return xaAirM4bBcloTargetFns(bcloRefs, bcloTbl, __th_2)
}

// True when the shaken runtime retains any SHA-256 routine that calls `rt_sha256_blocks_shani`.
// local
func xaRtShaniNeededP(rtNames any) any {
	return xaAirM4bRtShaniNeededP(rtNames)
}

// Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
// `rt-names` is the name -> t membership map of the kept runtime routines.
func xaAirM4bNonjitStubsIr(rtNames any) any {
	a0 := nil
	a1 := func() any { if (xaSbHasP("rt_sandbox_worker_main", rtNames) == nil) { return xaAsm(a0, label("rt_sandbox_worker_main"), movRi(7, 1), movRi(0, 231), syscall()) }; return a0 }()
	a2 := func() any {
		if (!(alTruthy(xaSbHasP("rt_w2s_jit_cli_exec", rtNames)) ||
			alTruthy(xaSbHasP("rt_aot_jit_cli_exec", rtNames)))) {
			return xaAsm(a1, label("rt_w2s_jit_cli_exec"), movRi(7, 1), movRi(0, 231), syscall())
		} else {
			return a1
		}
	}()
	a3 := func() any { if (xaSbHasP("rt_w2s_jit_cli_cleanup", rtNames) == nil) { return xaAsm(a2, label("rt_w2s_jit_cli_cleanup"), ret()) }; return a2 }()
	base := reverse(xaAirM4bStandaloneJitStubs(xaAirRtStandaloneJitAlts(), rtNames, a3))
	withShani := func() any { if alTruthy(xaRtShaniNeededP(rtNames)) { return xaAppendFast(base, reverse(xaAirM4bTrampShaniOnlyIr(nil))) }; return base }()
	withAead := func() any { if alTruthy(xaRtAeadNeededP(rtNames)) { return xaAppendFast(withShani, xaRtAeadX64Ir()) }; return withShani }()
	withEcc := func() any { if alTruthy(xaRtEccNeededP(rtNames)) { return xaAppendFast(withAead, xaRtEccX64Ir()) }; return withAead }()
	withModexp := func() any { if alTruthy(xaRtModexpNeededP(rtNames)) { return xaAppendFast(withEcc, xaRtModexpX64Ir()) }; return withEcc }()
	if alTruthy(xaRtFfiBmi2NeededP(rtNames)) {
		return xaAppendFast(withModexp, xaRtFfiBmi2X64Ir())
	} else {
		return withModexp
	}
}

// Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
func xaAirM4bJitErrI64Stubs(i any, acc any) any {
	if (i > 15) {
		return acc
	} else {
		return xaAirM4bJitErrI64Stubs(
			(i + 1),
			xaAsm(acc, label(alCat("rt_err_i64_r", alStr(i))), jmp("rt_err_not_num")),
		)
	}
}

// Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) and AEAD + ECC HW leaves for M4b.
func xaAirM4bJitCompatIr() any {
	return xaAppendFast(
		reverse(
			xaAirM4bJitErrI64Stubs(
				0,
				xaAsm(
					nil,
					label("rt_bytes_notstr"),
					jmp("rt_err_not_str"),
					label("rt_f64_xmm0_to_int"),
					movqRx(1, 0),
					shrRi(1, 52),
					andRi(1, 2047),
					cmpRi(1, 2047),
					jcc("e", "rt_err_type"),
					cvttsd2siRx(7, 0),
					movRi(1, 1),
					shlRi(1, 63),
					cmpRr(7, 1),
					jcc("ne", "rt_i64_to_val"),
					movqRx(1, 0),
					movRi(2, 50144),
					shlRi(2, 48),
					cmpRr(1, 2),
					jcc("ne", "rt_err_type"),
					jmp("rt_i64_to_val"),
				),
			),
		),
		xaAppendFast(
			reverse(xaAirM4bTrampShaniOnlyIr(nil)),
			xaAppendFast(
				xaRtAeadX64Ir(),
				xaAppendFast(xaRtEccX64Ir(), xaAppendFast(xaRtModexpX64Ir(), xaRtFfiBmi2X64Ir())),
			),
		),
	)
}

// Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
func xaAirM4bDedupRefsLoop(xs any, seen any, acc any) any {
	if (xs == nil) {
		return alCons(seen, acc)
	} else {
		x := alHead(xs)
		if (stringp(x) && (xaSbGet(x, seen) == nil)) {
			return xaAirM4bDedupRefsLoop(alTail(xs), xaSbPut(x, true, seen), alCons(x, acc))
		} else {
			return xaAirM4bDedupRefsLoop(alTail(xs), seen, acc)
		}
	}
}

// Scan newly prepended prefix `[cur .. stop)` of a bclo accumulator for full-runtime references in O(delta).
// local
func xaAirM4bAnyFullRtUntilP(cur any, stop any) any {
	if ((cur == nil) || alEq(cur, stop)) {
		return nil
	} else if alTruthy(xaAirM4bFullRuntimeRefP(alHead(cur))) {
		return true
	} else {
		return xaAirM4bAnyFullRtUntilP(alTail(cur), stop)
	}
}

// Lower one fused worker chunk `hfuncs` through H-opt -> H2L -> L-opt -> optional `--profile` fid tag,
// collecting runtime-shaker refs, builtin-closure refs, and JIT usage while returning `(list lfuncs jit bseen bacc rt-acc)`.
// local
func xaAirM4bParFusedLowerLoop(hfuncs any, dataKinds any, bcloTbl any, jitP any, bcloSeen any, bcloAcc any, rtSeen any, rtAcc any, pctx any, kdCtx any, acc any) any {
	if (hfuncs == nil) {
		return []any{reverse(acc), jitP, bcloSeen, bcloAcc, rtAcc}
	} else {
		it := alHead(hfuncs)
		afn3 := func() any { if alEq(alHead(it), alSym("ptw-l")) { return xaAirOptLFnPost(xaAirOptKdApplyOne(alTail(it), kdCtx)) }; return xaAirOptLFn(xaAirOptKdApplyOne(xaAirH2lFnWithData(xaAirOptHFnDk(it, dataKinds), dataKinds), kdCtx)) }()
		afn4 := func() any { if (pctx == nil) { return afn3 }; return xaAirAttachProfFidOne(afn3, alHead(pctx), alTail(pctx)) }()
		blks := xaAirFnBlocks(afn3)
		nb := xaAirVNblks(blks)
		fnRefs := func() any { if alTruthy(jitP) { return nil }; return xaAirRtShakeScanBlks(blks, 0, nb, nil) }()
		br := func() any { if alTruthy(jitP) { return alCons(bcloSeen, bcloAcc) }; return xaAirRtCollectBlksBclos(blks, 0, nb, bcloTbl, bcloSeen, bcloAcc) }()
		nbSeen := alHead(br)
		nbAcc := alTail(br)
		jit1 := alOr(
			jitP,
			func() any {
				return alOr(
					xaAirRtJitFnNameP(xaAirFnName(afn3)),
					func() any {
						return alOr(
							xaAirM4bAnyFullRuntimeRefP(fnRefs),
							func() any {
								return xaAirM4bAnyFullRtUntilP(nbAcc, bcloAcc)
							},
						)
					},
				)
			},
		)
		rr := func() any { if alTruthy(jit1) { return alCons(rtSeen, rtAcc) }; return xaAirM4bDedupRefsLoop(fnRefs, rtSeen, rtAcc) }()
		return xaAirM4bParFusedLowerLoop(
			alTail(hfuncs),
			dataKinds,
			bcloTbl,
			jit1,
			nbSeen,
			nbAcc,
			alHead(rr),
			alTail(rr),
			pctx,
			kdCtx,
			alCons(afn4, acc),
		)
	}
}

// Compile and stream already-lowered chunk `lfuncs` with chunk-wide GC and no-heap-regs facts.
// local
func xaAirM4bParFusedBeLoop(lfuncs any, fnLblMap any, dataMap any, mod any, sst any, sdefs any, target any, nogcFns any, nhrCtx any) any {
	if (lfuncs == nil) {
		return []any{mod, sst, sdefs}
	} else {
		res := xaBeX64CompileFnWithFactsNhr(
			alHead(lfuncs),
			fnLblMap,
			dataMap,
			mod,
			nil,
			nil,
			target,
			nil,
			nogcFns,
			nhrCtx,
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newMod := nth(1, payload)
			opt0 := xaPeepholeO2(irList)
			qsl := xaQsNewLbls(xaCmodXcmquos(newMod), xaCmodXcmquos(mod), newMod, nil)
			opt := func() any { if (qsl == nil) { return opt0 }; return xaQsRewriteIr(opt0, qsl, nil) }()
			streamed := xaParStreamFn(opt, sst, sdefs)
			nsst := alHead(streamed)
			nsdefs := alTail(streamed)
			return xaAirM4bParFusedBeLoop(
				alTail(lfuncs),
				fnLblMap,
				dataMap,
				xaParResetCode(newMod),
				nsst,
				nsdefs,
				target,
				nogcFns,
				nhrCtx,
			)
		}
	}
}

// Streaming 1-pass fused M4b worker loop for large chunks (>32 fns): drops each AIR-L function immediately after
// codegen so nursery/GC pressure stays O(1), while still unlocking local no-heap-regs via a hoisted target descriptor.
// local
func xaAirM4bParFusedStreamLoop(hfuncs any, dataKinds any, fnLblMap any, dataMap any, bcloTbl any, mod any, sst any, sdefs any, target any, nhrCtx any, jitP any, bcloSeen any, bcloAcc any, rtSeen any, rtAcc any, pctx any, kdCtx any) any {
	if (hfuncs == nil) {
		return []any{mod, sst, sdefs, jitP, bcloSeen, bcloAcc, rtAcc}
	} else {
		it := alHead(hfuncs)
		afn3 := func() any { if alEq(alHead(it), alSym("ptw-l")) { return xaAirOptLFnPost(xaAirOptKdApplyOne(alTail(it), kdCtx)) }; return xaAirOptLFn(xaAirOptKdApplyOne(xaAirH2lFnWithData(xaAirOptHFnDk(it, dataKinds), dataKinds), kdCtx)) }()
		afn4 := func() any { if (pctx == nil) { return afn3 }; return xaAirAttachProfFidOne(afn3, alHead(pctx), alTail(pctx)) }()
		blks := xaAirFnBlocks(afn3)
		nb := xaAirVNblks(blks)
		fnRefs := func() any { if alTruthy(jitP) { return nil }; return xaAirRtShakeScanBlks(blks, 0, nb, nil) }()
		br := func() any { if alTruthy(jitP) { return alCons(bcloSeen, bcloAcc) }; return xaAirRtCollectBlksBclos(blks, 0, nb, bcloTbl, bcloSeen, bcloAcc) }()
		nbSeen := alHead(br)
		nbAcc := alTail(br)
		jit1 := alOr(
			jitP,
			func() any {
				return alOr(
					xaAirRtJitFnNameP(xaAirFnName(afn3)),
					func() any {
						return alOr(
							xaAirM4bAnyFullRuntimeRefP(fnRefs),
							func() any {
								return xaAirM4bAnyFullRtUntilP(nbAcc, bcloAcc)
							},
						)
					},
				)
			},
		)
		rr := func() any { if alTruthy(jit1) { return alCons(rtSeen, rtAcc) }; return xaAirM4bDedupRefsLoop(fnRefs, rtSeen, rtAcc) }()
		res := xaBeX64CompileFnWithFactsNhr(afn4, fnLblMap, dataMap, mod, nil, nil, target, nil, nil, nhrCtx)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newMod := nth(1, payload)
			opt0 := xaPeepholeO2(irList)
			qsl := xaQsNewLbls(xaCmodXcmquos(newMod), xaCmodXcmquos(mod), newMod, nil)
			opt := func() any { if (qsl == nil) { return opt0 }; return xaQsRewriteIr(opt0, qsl, nil) }()
			streamed := xaParStreamFn(opt, sst, sdefs)
			nsst := alHead(streamed)
			nsdefs := alTail(streamed)
			return xaAirM4bParFusedStreamLoop(
				alTail(hfuncs),
				dataKinds,
				fnLblMap,
				dataMap,
				bcloTbl,
				xaParResetCode(newMod),
				nsst,
				nsdefs,
				target,
				nhrCtx,
				jit1,
				nbSeen,
				nbAcc,
				alHead(rr),
				alTail(rr),
				pctx,
				kdCtx,
			)
		}
	}
}

// Fused M4b worker inner loop: uses 2-pass chunk-wide nogc/no-heap-regs GFP for small chunks (<=32 fns) and
// 1-pass zero-retention streaming with hoisted local no-heap-regs for large chunks.
func xaAirM4bParFusedChunkLoop(hfuncs any, dataKinds any, fnLblMap any, dataMap any, bcloTbl any, mod any, sst any, sdefs any, target any, jitP any, bcloSeen any, bcloAcc any, rtSeen any, rtAcc any, pctx any, kdCtx any) any {
	if (xaListLen(hfuncs) > 32) {
		return xaAirM4bParFusedStreamLoop(
			hfuncs,
			dataKinds,
			fnLblMap,
			dataMap,
			bcloTbl,
			mod,
			sst,
			sdefs,
			target,
			alCons(alSym("local"), xaAirRaTargetX64ForNhr(target)),
			jitP,
			bcloSeen,
			bcloAcc,
			rtSeen,
			rtAcc,
			pctx,
			kdCtx,
		)
	} else {
		lr := xaAirM4bParFusedLowerLoop(
			hfuncs,
			dataKinds,
			bcloTbl,
			jitP,
			bcloSeen,
			bcloAcc,
			rtSeen,
			rtAcc,
			pctx,
			kdCtx,
			nil,
		)
		lfuncs := nth(0, lr)
		nogcFns := xaBeX64ComputeNogcFns(lfuncs)
		nhrCtx := xaBeX64MkNhrCtx(lfuncs, target)
		br := xaAirM4bParFusedBeLoop(lfuncs, fnLblMap, dataMap, mod, sst, sdefs, target, nogcFns, nhrCtx)
		return []any{nth(0, br), nth(1, br), nth(2, br), nth(1, lr), nth(2, lr), nth(3, lr), nth(4, lr)}
	}
}

// Whether source-level instrumentation requires preserving M4b calls as written.
func xaAirM4bNoInlineP(cmod any, prof any) any {
	return alOr(
		prof,
		func() any {
			return alOr(xaCmodTraceFn(cmod), func() any { return xaCmodContractsP(cmod) })
		},
	)
}

// Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel.
func xaAirM4bInlineCandidates(names any, funs any, counts any, utbl any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		name := alHead(names)
		count := xaO2CcGet(name, counts)
		rec := xaSbGetVal(name, funs)
		body := nth(3, rec)
		uniq := alTail(xaUqUtblGet(name, utbl))
		cost := func() any {
			if ((count > 0) &&
				(count <= 3) &&
				(nth(1, rec) <= 6) &&
				pairp(body) &&
				(alTail(body) == nil) &&
				(uniq == nil)) {
				return xaO2InlineAstLoop(body, name, funs, 0, 0, 0)
			} else {
				return nil
			}
		}()
		return xaAirM4bInlineCandidates(
			alTail(names),
			funs,
			counts,
			utbl,
			func() any { if (alTruthy(cost) && (nth(1, cost) == 0) && ((count == 1) || (alHead(cost) <= 35))) { return alPut(acc, name, count) }; return acc }(),
		)
	}
}

// Thin inlinee screen over every definition the private screen did not pick: called at least once, non-recursive, at
// most 8 parameters, none unique, and a single-form body of at most 16 AST nodes (accessor-style getters and the thin
// wrappers a module exports over its private kernels). Maps a private name to 0 and any other name to -1; the lowered
// body must still fit the thin AIR budget (`xa-air-m4b-thin-fits-p`).
// local
func xaAirM4bInlineThinCands(names any, funs any, counts any, utbl any, privs any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		name := alHead(names)
		rec := xaSbGetVal(name, funs)
		body := nth(3, rec)
		cost := func() any {
			if ((!(alHas(acc, name))) &&
				(xaO2CcGet(name, counts) > 0) &&
				numberp(nth(1, rec)) &&
				(nth(1, rec) <= 8) &&
				pairp(body) &&
				(alTail(body) == nil) &&
				(alTail(xaUqUtblGet(name, utbl)) == nil)) {
				return xaO2InlineAstLoop(body, name, funs, 0, 0, 0)
			} else {
				return nil
			}
		}()
		return xaAirM4bInlineThinCands(
			alTail(names),
			funs,
			counts,
			utbl,
			privs,
			func() any {
				if (alTruthy(cost) &&
					(nth(1, cost) == 0) &&
					(alHead(cost) <= func() any { if alTruthy(xaSbHasP(name, privs)) { return 28 }; return 16 }())) {
					return alPut(acc, name, func() any { if alTruthy(xaSbHasP(name, privs)) { return 0 }; return -1 }())
				} else {
					return acc
				}
			}(),
		)
	}
}

// Reuse the -O2 inliner's call-site cost estimate for private callees (count >= 1) and add the thin screen's entries
// (0 for private, -1 for exported names). Dead-definition removal separately proves there are no references.
func xaAirM4bInlinePlan(cmod any) any {
	locals := xaCmodXcmlocals(cmod)
	names := xaCmodXcmfunord(cmod)
	exports := xaBuildNameSet(xaCmodXcmexports(cmod), nil)
	private := xaAirM4bInlinePrivate(names, locals, exports, nil)
	funs := xaCmodXcmfuns(cmod)
	utbl := xaCmodUtbl(cmod)
	counts := xaO2CcDefuns(names, funs, xaO2CcScan(xaCmodXcmtops(cmod), "", funs, map[any]any{}))
	return xaAirM4bInlineThinCands(
		names,
		funs,
		counts,
		utbl,
		xaBuildNameSet(private, nil),
		func() any { if (private == nil) { return map[any]any{} }; return xaAirM4bInlineCandidates(private, funs, counts, utbl, map[any]any{}) }(),
	)
}

// Collect only private definitions which are not named in an explicit export list.
func xaAirM4bInlinePrivate(names any, locals any, exports any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		name := alHead(names)
		return xaAirM4bInlinePrivate(
			alTail(names),
			locals,
			exports,
			func() any { if (alTruthy(xaSbGetVal(name, locals)) && (!(alTruthy(xaSbHasP(name, exports))))) { return alCons(name, acc) }; return acc }(),
		)
	}
}

// Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
func xaAirM4bInlineSafeInsts(insts any, i any, n any, vt any, kinds any) any {
	if (i >= n) {
		return true
	} else {
		ins := alAt(insts, i)
		op := xaAirInstOp(ins)
		return alAnd(
			(!(alEqual(op, "h.catch.enter") ||
				alEqual(op, "h.catch.exit") ||
				alEqual(op, "h.arena.enter") ||
				alEqual(op, "h.arena.exit") ||
				alEqual(op, "h.clo.new") ||
				alEqual(op, "h.case") ||
				alEqual(op, "call.clo") ||
				alEqual(op, "h.mv.call") ||
				(alEqual(op, "call.rt") && alTruthy(xaAirVFbipRtP(xaAirVCalleeName(xaAirInstArgs(ins))))))),
			func() any {
				return alAnd(
					(!alTruthy(xaAirVIsConsumingP(ins))),
					func() any {
						return alAnd(
							(!(alTruthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))),
							func() any {
								return alAnd(
									(!(alTruthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), vt)))),
									func() any {
										return alAnd(
											xaAirM4bInlineDataOkP(xaAirInstArgs(ins), kinds),
											func() any {
												return xaAirM4bInlineSafeInsts(insts, alWrap((i + 1)), n, vt, kinds)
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

// `xa-air-opt-h-inline-data-ok-p` that also admits a boxed `f64` literal (immutable shared data, as the single M4b data
// list makes every label module-wide), so an `f64` kernel comparing against `0.0` stays inlinable.
// local
func xaAirM4bInlineDataOkP(args any, kinds any) any {
	if (args == nil) {
		return true
	} else if (alEq(xaAirVOpTag(alHead(args)), alSym("imm-data")) &&
		alEqual(alGet(kinds, alStr(xaAirVOpArg1(alHead(args)))), "f64")) {
		return xaAirM4bInlineDataOkP(alTail(args), kinds)
	} else if alTruthy(xaAirOptHInlineDataOkP([]any{alHead(args)}, kinds)) {
		return xaAirM4bInlineDataOkP(alTail(args), kinds)
	} else {
		return nil
	}
}

// Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
func xaAirM4bInlineReturningBlock(blk any, sigs any, nrets any, rets any, used any, next any) any {
	term := xaAirBlkTerm(blk)
	args := xaAirTermArgs(term)
	op := xaAirTermOp(term)
	sig := func() any { if alEqual(op, "tailcall") { return xaSbGetVal(xaAirVCalleeName(args), sigs) }; return nil }()
	tret := func() any { if (alTruthy(sig) && (xaListLen(sig) > 5) && pairp(nth(5, sig))) { return alTail(nth(5, sig)) }; return "val" }()
	if (!alTruthy(xaAirVTailcallOpP(op))) {
		return alCons(blk, next)
	} else if (alTruthy(sig) &&
		(xaAirTermAttrs(term) == nil) &&
		(nth(1, sig) == nrets) &&
		(((nrets == 1) && alEqual(tret, alHead(rets))) || ((nrets > 1) && alTruthy(nth(4, sig))))) {
		fr := xaAirM4bInlineResults(rets, used, next, nil)
		dsts := alHead(fr)
		c := xaAirMkInst(
			dsts,
			"call",
			args,
			xaAirM4bInlineCallFacts(sig, nrets, tret),
			xaAirTermSrc(term),
			func() any { if (nrets > 1) { return []any{[]any{"mv-exact", true}} }; return nil }(),
		)
		insts := xaAirBlkInsts(blk)
		ni := xaAirListToVec(reverse(alCons(c, xaAirOptVecToRevList(insts, 0, alLen(insts), nil))))
		ret := xaAirMkTerm("ret", xaAirM4bInlineResultOps(dsts, nil), xaAirTermSrc(term), nil)
		return alCons(xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), ni, ret, xaAirBlkAttrs(blk)), alTail(fr))
	} else {
		return nil
	}
}

// The fact a normalized single-value `val` tail call's result carries: the one its target's single return guard proves
// (as `xa-air-l-emit-call1` gives every direct call), so a join of an inlined chain keeps the result's `f64` kind.
// local
func xaAirM4bInlineCallFacts(sig any, nrets any, tret any) any {
	rg := func() any { if ((nrets == 1) && alEqual(tret, "val")) { return nth(3, sig) }; return nil }()
	f := func() any { if (pairp(rg) && (alTail(rg) == nil)) { return xaAirLRetguardFact(alHead(rg)) }; return nil }()
	if (f == nil) {
		return nil
	} else {
		return []any{f}
	}
}

// Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
func xaAirM4bInlineResults(rets any, used any, next any, acc any) any {
	if (rets == nil) {
		return alCons(reverse(acc), next)
	} else {
		fr := xaAirOptFreshVar("inlret", next, used)
		return xaAirM4bInlineResults(
			alTail(rets),
			used,
			alTail(fr),
			alCons([]any{alHead(fr), alHead(rets)}, acc),
		)
	}
}

// Project SSA variables from a fixed-width result list.
func xaAirM4bInlineResultOps(dsts any, acc any) any {
	if (dsts == nil) {
		return reverse(acc)
	} else {
		return xaAirM4bInlineResultOps(alTail(dsts), alCons([]any{alSym("var"), alHead(alHead(dsts))}, acc))
	}
}

// Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
func xaAirM4bInlineCalleeBlocks(blocks any, i any, n any, vt any, kinds any, sigs any, nrets any, rets any, next any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		blk := alAt(blocks, i)
		ins := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		op := xaAirTermOp(term)
		if ((!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) &&
			alTruthy(xaAirOptHInlineParamsOkP(xaAirBlkParams(blk), vt)) &&
			alTruthy(xaAirM4bInlineSafeInsts(ins, 0, alLen(ins), vt, kinds)) &&
			alTruthy(func() any {
				if alEqual(op, "ret") {
					return ((xaAirTermAttrs(term) == nil) && (xaListLen(xaAirTermArgs(term)) == nrets))
				} else {
					return alOr(
						alEqual(op, "jump"),
						func() any {
							return alOr(
								alEqual(op, "br"),
								func() any {
									return alOr(
										alEqual(op, "switch"),
										func() any {
											return alOr(alEqual(op, "trap"), func() any { return xaAirVTailcallOpP(op) })
										},
									)
								},
							)
						},
					)
				}
			}())) {
			r := xaAirM4bInlineReturningBlock(blk, sigs, nrets, rets, vt, next)
			if alTruthy(r) {
				return xaAirM4bInlineCalleeBlocks(
					blocks,
					alWrap((i + 1)),
					n,
					vt,
					kinds,
					sigs,
					nrets,
					rets,
					alTail(r),
					alCons(alHead(r), acc),
				)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks. A callee
// must also pass xa-air-m4b-inline-capfree-p (`fmap` maps names to functions), so a clone never moves a capability.
func xaAirM4bInlineAirCandidates(fns any, plan any, sigs any, kinds any, fmap any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		fn := alHead(fns)
		name := xaAirFnName(fn)
		sig := func() any { if alHas(plan, name) { return xaSbGetVal(name, sigs) }; return nil }()
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		rets := xaAirFnRets(fn)
		nrets := func() any { if alTruthy(sig) { return nth(1, sig) }; return 0 }()
		new_2 := func() any {
			if (alTruthy(sig) &&
				(nrets > 0) &&
				(xaListLen(rets) == nrets) &&
				((nrets == 1) || alTruthy(nth(4, sig))) &&
				(nb <= 16) &&
				(xaAirFnCaps(fn) == 0) &&
				(!alTruthy(xaAirOptHInlineFnForbiddenAttrP(fn))) &&
				alTruthy(xaAirOptHInlineAcyclicP(blocks, xaAirFnBlkidx(fn))) &&
				alTruthy(xaAirM4bInlineCapfreeP(fn, fmap))) {
				return xaAirM4bInlineCalleeBlocks(blocks, 0, nb, xaAirFnValtbl(fn), kinds, sigs, nrets, rets, 0, nil)
			} else {
				return nil
			}
		}()
		return xaAirM4bInlineAirCandidates(
			alTail(fns),
			plan,
			sigs,
			kinds,
			fmap,
			func() any { if alTruthy(new_2) { return alPut(acc, name, xaAirOptRebuildFn(fn, xaAirListToVec(new_2))) }; return acc }(),
		)
	}
}

// True when `fn` is pure under an empty capability grant: the AIR verifier's capability walk (xa-air-v-caps-eff-blks,
// zero caps, unprivileged) finds no `(cap ...)` / `(caps ...)` attribute, privileged op, unproven-pure dynamic call or
// call of a function holding a capability (`fmap` maps names to functions). Inlining such a body into any caller,
// under any `--caps` grant, adds no capability use to it.
// local
func xaAirM4bInlineCapfreeP(fn any, fmap any) any {
	bs := xaAirFnBlocks(fn)
	return (alTail(xaAirVCapsEffBlks(bs, 0, alLen(bs), nil, 0, fmap, xaAirFnName(fn), 0, nil)) == nil)
}

// The inline plan `acc` with the raw worker of each dual-entry function among `names` (the xa-air-l-dual-target of its
// signature in `sigs`) given its wrapper's plan entry: every direct call of the function enters the worker, so the
// inliner takes the worker there, and a call site it skips still passes `f64` arguments unboxed.
// local
func xaAirM4bInlinePlanDuals(names any, sigs any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		w := xaAirLDualTarget(xaSbGetVal(alHead(names), sigs))
		return xaAirM4bInlinePlanDuals(
			alTail(names),
			sigs,
			func() any { if stringp(w) { return alPut(acc, w, alGet(acc, alHead(names))) }; return acc }(),
		)
	}
}

// Thin AIR budget: a normalized private `def-` inlinee of at most 20 instructions over at most 10 blocks (or an
// exported cross-module thin callee of at most 8 instructions over at most 8 blocks).
// local
func xaAirM4bThinFitsP(fn any, privP any) any {
	blocks := xaAirFnBlocks(fn)
	return ((alLen(blocks) <= func() any { if alTruthy(privP) { return 10 }; return 8 }()) &&
		(xaAirOptHInlineCountInstsBlks(blocks, 0, alLen(blocks), 0) <= func() any { if alTruthy(privP) { return 20 }; return 8 }()))
}

// Split the normalized candidates `cands` (names `names`): thin ones join the thin set and inline under the per-caller
// thin cap, other ones stay only when the private screen picked them (plan count >= 1). Returns `(cands . thin)`.
// local
func xaAirM4bInlineThinSplit(names any, cands any, plan any, acc any, thin any) any {
	if (names == nil) {
		return alCons(acc, thin)
	} else {
		nm := alHead(names)
		fn := alGet(cands, nm)
		pv := alGet(plan, nm)
		tp := xaAirM4bThinFitsP(fn, (numberp(pv) && (pv >= 0)))
		return xaAirM4bInlineThinSplit(
			alTail(names),
			cands,
			plan,
			func() any { if (alTruthy(tp) || (numberp(pv) && (pv > 0))) { return alPut(acc, nm, fn) }; return acc }(),
			func() any { if alTruthy(tp) { return alPut(thin, nm, true) }; return thin }(),
		)
	}
}

// The entries of map `m` whose names `keep` holds.
// local
func xaAirM4bInlineSubMap(names any, m any, keep any, acc any) any {
	if (names == nil) {
		return acc
	} else if alHas(keep, alHead(names)) {
		return xaAirM4bInlineSubMap(alTail(names), m, keep, alPut(acc, alHead(names), alGet(m, alHead(names))))
	} else {
		return xaAirM4bInlineSubMap(alTail(names), m, keep, acc)
	}
}

// Collapse thin-to-thin chains once, keeping an expanded body within the private (28/14) or exported (16/12) cap.
// local
func xaAirM4bInlineThinChain(names any, cands any, thin any, tcands any, plan any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		nm := alHead(names)
		fn := alGet(cands, nm)
		pv := alGet(plan, nm)
		privP := (numberp(pv) && (pv >= 0))
		nf := func() any { if alHas(thin, nm) { return alHead(xaAirM4bInlineAirFns([]any{fn}, tcands, thin, nil)) }; return fn }()
		nbs := xaAirFnBlocks(nf)
		return xaAirM4bInlineThinChain(
			alTail(names),
			cands,
			thin,
			tcands,
			plan,
			alPut(acc, nm, func() any {
				if ((!(alEq(nf, fn))) &&
					(alLen(nbs) <= func() any { if alTruthy(privP) { return 14 }; return 12 }()) &&
					(xaAirOptHInlineCountInstsBlks(nbs, 0, alLen(nbs), 0) <= func() any { if alTruthy(privP) { return 28 }; return 16 }())) {
					return nf
				} else {
					return fn
				}
			}()),
		)
	}
}

// Final candidate set for one compile: the private picks plus thin callees with their thin chains collapsed.
// Returns `(cands . thin)`.
// local
func xaAirM4bInlineFinalCands(cands0 any, plan any) any {
	ct := xaAirM4bInlineThinSplit(mapKeys(cands0), cands0, plan, map[any]any{}, map[any]any{})
	cands := alHead(ct)
	thin := alTail(ct)
	if (alLen(thin) == 0) {
		return ct
	} else {
		return alCons(xaAirM4bInlineThinChain(
			mapKeys(cands),
			cands,
			thin,
			xaAirM4bInlineSubMap(mapKeys(cands), cands, thin, map[any]any{}),
			plan,
			map[any]any{},
		), thin)
	}
}

// Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
func xaAirM4bInlineCallCandidate(ins any, caller any, candidates any) any {
	args := xaAirInstArgs(ins)
	name := func() any { if alEqual(xaAirInstOp(ins), "call") { return xaAirVCalleeName(args) }; return nil }()
	cand := func() any { if (alTruthy(name) && (!(alEqual(name, xaAirFnName(caller))))) { return alGet(candidates, name) }; return nil }()
	attrs := xaAirInstAttrs(ins)
	dsts := xaAirInstDsts(ins)
	vt := xaAirFnValtbl(caller)
	if (alTruthy(cand) &&
		((attrs == nil) || alEqual(attrs, []any{[]any{"mv-exact", true}})) &&
		(!(alTruthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))) &&
		(!(alTruthy(xaAirOptHInlineDstsUniqueP(dsts, vt)))) &&
		alTruthy(xaAirOptHInlineDstsMatchP(dsts, xaAirFnRets(cand))) &&
		alTruthy(xaAirOptHInlineArgsMatchP(alTail(args), xaAirFnParams(cand), vt))) {
		return cand
	} else {
		return nil
	}
}

// Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
// `ctx` is `(vt cnt used-bnames b-cnt out n-private thin n-thin cold)`: at most 3 private and 16 thin sites per caller,
// and no thin site in a cold block (`cold` marks the original block being scanned), where inlining buys nothing.
func xaAirM4bInlineBlock(ins any, i any, n any, curName any, params any, attrs any, term any, caller any, candidates any, acc any, ctx any) any {
	if (i >= n) {
		return []any{
			alCons(xaAirMkBlk(0, curName, params, xaAirListToVec(reverse(acc)), term, attrs), nth(4, ctx)),
			nth(0, ctx),
			nth(1, ctx),
			nth(2, ctx),
			nth(3, ctx),
			nth(5, ctx),
			nth(7, ctx),
		}
	} else {
		site := alAt(ins, i)
		cand0 := xaAirM4bInlineCallCandidate(site, caller, candidates)
		thinP := alAnd(cand0, func() any { return alHas(nth(6, ctx), xaAirFnName(cand0)) })
		cand := func() any {
			if (cand0 == nil) {
				return nil
			} else if alTruthy(thinP) {
				if ((nth(7, ctx) < 16) && (!(alTruthy(nth(8, ctx))))) {
					return cand0
				} else {
					return nil
				}
			} else if (nth(5, ctx) < 3) {
				return cand0
			} else {
				return nil
			}
		}()
		if (cand == nil) {
			return xaAirM4bInlineBlock(
				ins,
				alWrap((i + 1)),
				n,
				curName,
				params,
				attrs,
				term,
				caller,
				candidates,
				alCons(site, acc),
				ctx,
			)
		} else {
			blocks := xaAirFnBlocks(cand)
			src := xaAirInstSrc(site)
			abn := xaAirOptHInlineAllocBnames(blocks, 0, alLen(blocks), nth(2, ctx), nth(3, ctx), map[any]any{})
			bmap := nth(2, abn)
			post := xaAirOptFreshVar("inljoin", nth(1, abn), nth(0, abn))
			entry := alGet(bmap, xaAirBlkName(alAt(blocks, 0)))
			args := alTail(xaAirInstArgs(site))
			bp := xaAirOptHInlineBindParams(
				xaAirFnParams(cand),
				args,
				src,
				nth(0, ctx),
				xaAirFnValtbl(caller),
				nth(1, ctx),
				map[any]any{},
				acc,
				0,
			)
			jmp := xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), entry, nil}}, src, nil)
			pre := xaAirMkBlk(0, curName, params, xaAirListToVec(reverse(nth(4, bp))), jmp, attrs)
			crpo := alHead(xaAirOptBlksRpo(blocks, xaAirFnBlkidx(cand)))
			cl := xaAirOptHInlineCloneBlksRpo(
				crpo,
				blocks,
				bmap,
				alHead(post),
				xaDwsInlCtx(src, xaAirFnName(cand), alHead(post)),
				nth(0, bp),
				nth(1, bp),
				nth(2, bp),
				nth(3, bp),
				0,
				map[any]any{},
			)
			out := xaAirM4bInlineClones(nth(5, cl), 0, nth(4, cl), alCons(pre, nth(4, ctx)))
			postParams := xaAirM4bInlinePostParams(xaAirInstDsts(site), xaAirInstFacts(site), nil)
			next := []any{
				nth(0, cl),
				nth(2, cl),
				alPut(nth(0, abn), alHead(post), true),
				alTail(post),
				out,
				func() any { if alTruthy(thinP) { return nth(5, ctx) }; return alWrap((nth(5, ctx) + 1)) }(),
				nth(6, ctx),
				func() any { if alTruthy(thinP) { return alWrap((nth(7, ctx) + 1)) }; return nth(7, ctx) }(),
				nth(8, ctx),
			}
			return xaAirM4bInlineBlock(
				ins,
				alWrap((i + 1)),
				n,
				alHead(post),
				postParams,
				nil,
				term,
				caller,
				candidates,
				nil,
				next,
			)
		}
	}
}

// Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
func xaAirM4bInlineClones(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirM4bInlineClones(blks, alWrap((i + 1)), n, alCons(alGet(blks, i), acc))
	}
}

// Bind the original call result names, including all MV slots, on the continuation block.
func xaAirM4bInlinePostParams(dsts any, facts any, acc any) any {
	if (dsts == nil) {
		return reverse(acc)
	} else {
		d := alHead(dsts)
		return xaAirM4bInlinePostParams(
			alTail(dsts),
			facts,
			alCons([]any{xaAirVDstName(d), xaAirVDstType(d), facts}, acc),
		)
	}
}

// Walk only original blocks and preserve the original function when no call was changed.
func xaAirM4bInlineBlocks(blocks any, i any, n any, caller any, candidates any, ctx any) any {
	if (i >= n) {
		if ((nth(5, ctx) == 0) && (nth(7, ctx) == 0)) {
			return caller
		} else {
			return xaAirOptRebuildFn(caller, xaAirListToVec(reverse(nth(4, ctx))))
		}
	} else {
		blk := alAt(blocks, i)
		ins := xaAirBlkInsts(blk)
		r := xaAirM4bInlineBlock(
			ins,
			0,
			alLen(ins),
			xaAirBlkName(blk),
			xaAirBlkParams(blk),
			xaAirBlkAttrs(blk),
			xaAirBlkTerm(blk),
			caller,
			candidates,
			nil,
			ctx,
		)
		return xaAirM4bInlineBlocks(
			blocks,
			alWrap((i + 1)),
			n,
			caller,
			candidates,
			[]any{
				nth(1, r),
				nth(2, r),
				nth(3, r),
				nth(4, r),
				nth(0, r),
				nth(5, r),
				nth(6, ctx),
				nth(6, r),
				alAnd(
					(alWrap((i + 1)) < n),
					func() any {
						return xaAirVHasAttrP(xaAirBlkAttrs(alAt(blocks, alWrap((i + 1)))), "cold")
					},
				),
			},
		)
	}
}

// Rewrite one caller with a small per-function expansion budget (`thin` names thin callees) and jump merging,
// skipping callers with zero matching `call` sites before allocating block-name maps.
func xaAirM4bInlineAirOne(fn any, candidates any, thin any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if ((nb <= 0) ||
		(!(alTruthy(xaAirOptHInlineHasSiteP(blocks, 0, nb, candidates, xaAirFnName(fn)))))) {
		return fn
	} else {
		nf := xaAirM4bInlineBlocks(
			blocks,
			0,
			nb,
			fn,
			candidates,
			[]any{
				xaAirFnValtbl(fn),
				0,
				xaAirOptHInlineSeedBnames(blocks, 0, nb, map[any]any{}),
				0,
				nil,
				0,
				thin,
				0,
				xaAirVHasAttrP(xaAirBlkAttrs(alAt(blocks, 0)), "cold"),
			},
		)
		if alEq(nf, fn) {
			return fn
		} else {
			return xaAirM4bMergeJumps(nf)
		}
	}
}

// Rewrite callers with a small per-function expansion budget (`thin` names the thin callees), retaining original
// exported definitions.
func xaAirM4bInlineAirFns(fns any, candidates any, thin any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirM4bInlineAirFns(
			alTail(fns),
			candidates,
			thin,
			alCons(xaAirM4bInlineAirOne(alHead(fns), candidates, thin), acc),
		)
	}
}

// Count each terminator edge into a block (`blk-ref`, also inside `sw-arm`) in `cnt`.
// local
func xaAirM4bMjCount(ops any, cnt any) any {
	if (ops == nil) {
		return cnt
	} else if (pairp(alHead(ops)) && alEq(alHead(alHead(ops)), alSym("blk-ref"))) {
		o := alGet(cnt, nth(1, alHead(ops)))
		return xaAirM4bMjCount(
			alTail(ops),
			alPut(cnt, nth(1, alHead(ops)), func() any { if (o == nil) { return 1 }; return alWrap((o + 1)) }()),
		)
	} else if (pairp(alHead(ops)) && alEq(alHead(alHead(ops)), alSym("sw-arm"))) {
		return xaAirM4bMjCount(alCons(nth(2, alHead(ops)), alTail(ops)), cnt)
	} else {
		return xaAirM4bMjCount(alTail(ops), cnt)
	}
}

// True when an instruction of `insts` from `i` on opens or closes a catch or arena region or names a block (`h.case`).
// local
func xaAirM4bMjRegionP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		op := alStr(xaAirInstOp(alVecRef(insts, i)))
		return (alEqual(op, "h.catch.enter") ||
			alEqual(op, "h.catch.exit") ||
			alEqual(op, "h.arena.enter") ||
			alEqual(op, "h.arena.exit") ||
			alEqual(op, "h.case"))
	}()) {
		return true
	} else {
		return xaAirM4bMjRegionP(insts, alWrap((i + 1)), n)
	}
}

// True when no instruction of `insts` from `i` on is pinned (`h.refine` or a flag-4 op): the AIR verifier keeps those
// in the leading prefix of their own block, justified by its entry edge.
// local
func xaAirM4bMjUnpinnedP(insts any, i any, n any) any {
	if (i >= n) {
		return true
	} else if alTruthy(func() any {
		op := xaAirInstOp(alVecRef(insts, i))
		info := xaAirOpInfo(op)
		return ((info == nil) || alEqual(alStr(op), "h.refine") || (!((xaAirVOpFlags(info) & 4) == 0)))
	}()) {
		return nil
	} else {
		return xaAirM4bMjUnpinnedP(insts, alWrap((i + 1)), n)
	}
}

// Predecessor-edge count of every block name, and whether some instruction opens a region or names a block (such a
// function is left alone). Returns `(cnt . region)`.
// local
func xaAirM4bMjScan(blocks any, b any, nb any, cnt any, region any) any {
	if (b >= nb) {
		return alCons(cnt, region)
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		insts := xaAirBlkInsts(blk)
		return xaAirM4bMjScan(
			blocks,
			alWrap((b + 1)),
			nb,
			func() any { if (term == nil) { return cnt }; return xaAirM4bMjCount(xaAirTermArgs(term), cnt) }(),
			alOr(region, func() any { return xaAirM4bMjRegionP(insts, 0, alLen(insts)) }),
		)
	}
}

// True when every fact of `pfs` (a block parameter's facts) is `equal` to one of `afs` (its argument's facts).
// local
func xaAirM4bMjFactsInP(pfs any, afs any) any {
	if (pfs == nil) {
		return true
	} else if alTruthy(xaAirM4bMjMemP(alHead(pfs), afs)) {
		return xaAirM4bMjFactsInP(alTail(pfs), afs)
	} else {
		return nil
	}
}

// True when `x` is `equal` to an element of `xs`.
// local
func xaAirM4bMjMemP(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return xaAirM4bMjMemP(x, alTail(xs))
	}
}

// Facts value `nm` is known to carry: its value-table facts, plus the kind an `h.check` defining it proves (the check
// traps otherwise), which AIR-H facts only record later.
// local
func xaAirM4bMjArgFacts(nm any, vt any, blocks any) any {
	ve := xaAirVValEntry(nm, vt)
	fs := nth(2, ve)
	ins := func() any { if (pairp(ve) && alEqual(nth(5, ve), "h.check") && numberp(nth(3, ve)) && numberp(nth(4, ve))) { return alVecRef(xaAirBlkInsts(alVecRef(blocks, nth(3, ve))), nth(4, ve)) }; return nil }()
	a0 := func() any { if (ins == nil) { return nil }; return alHead(xaAirInstArgs(ins)) }()
	k := func() any { if (pairp(a0) && alEq(xaAirVOpTag(a0), alSym("imm-kind"))) { return alStr(xaAirVOpArg1(a0)) }; return nil }()
	if (k == nil) {
		return fs
	} else if alEqual(k, "fix") {
		return alCons("fix", fs)
	} else {
		return alCons([]any{"kind", k}, fs)
	}
}

// Bind the parameters `ps` of a block being absorbed to its edge arguments `args` (resolved through the substitution
// built so far) in `subst`; nil when an argument is not a variable or is not known (`xa-air-m4b-mj-arg-facts`) to carry
// a fact its parameter carries, so no fact is ever lost.
// local
func xaAirM4bMjBind(ps any, args any, vt any, blocks any, subst any) any {
	a := func() any { if pairp(args) { return xaAirOptSubstResolve(alHead(args), subst, 0) }; return nil }()
	if ((ps == nil) && (args == nil)) {
		return subst
	} else if ((ps == nil) || (args == nil)) {
		return nil
	} else if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
		return nil
	} else if (!(alTruthy(xaAirM4bMjFactsInP(nth(2, alHead(ps)), xaAirM4bMjArgFacts(xaAirVOpArg1(a), vt, blocks))))) {
		return nil
	} else {
		return xaAirM4bMjBind(alTail(ps), alTail(args), vt, blocks, alPut(subst, nth(0, alHead(ps)), a))
	}
}

// Index of the block that terminator `term` of block `self` may absorb: the target of an unconditional `jump` that no
// other edge enters, holding no pinned instruction, and neither the entry, a handler nor a loop header; else nil.
// local
func xaAirM4bMjTarget(term any, self any, entry any, blocks any, blkidx any, cnt any, absorbed any) any {
	targs := func() any { if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "jump")) { return xaAirTermArgs(term) }; return nil }()
	r := func() any {
		if (pairp(targs) &&
			(alTail(targs) == nil) &&
			pairp(alHead(targs)) &&
			alEq(alHead(alHead(targs)), alSym("blk-ref"))) {
			return alHead(targs)
		} else {
			return nil
		}
	}()
	nm := func() any { if (r == nil) { return nil }; return nth(1, r) }()
	ci := func() any { if (nm == nil) { return nil }; return alGet(blkidx, nm) }()
	c := func() any { if (ci == nil) { return nil }; return alVecRef(blocks, ci) }()
	if ((!(c == nil)) &&
		(!(alEqual(nm, self))) &&
		(!(alEqual(nm, entry))) &&
		alEqual(alGet(cnt, nm), 1) &&
		(!(alHas(absorbed, ci))) &&
		(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(c), "handler")))) &&
		(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(c), "loop-header")))) &&
		alTruthy(xaAirM4bMjUnpinnedP(xaAirBlkInsts(c), 0, alLen(xaAirBlkInsts(c))))) {
		return ci
	} else {
		return nil
	}
}

// Absorb the chain of single-entry jump targets that follows block `self` (reversed instructions `insts-rev`, current
// terminator `term`), at most `fuel` blocks. Returns `(insts-rev term absorbed subst)`.
// local
func xaAirM4bMjChain(self any, instsRev any, term any, blocks any, blkidx any, entry any, cnt any, vt any, absorbed any, subst any, fuel any) any {
	ci := func() any { if (fuel <= 0) { return nil }; return xaAirM4bMjTarget(term, self, entry, blocks, blkidx, cnt, absorbed) }()
	c := func() any { if (ci == nil) { return nil }; return alVecRef(blocks, ci) }()
	s2 := func() any { if (c == nil) { return nil }; return xaAirM4bMjBind(xaAirBlkParams(c), nth(2, alHead(xaAirTermArgs(term))), vt, blocks, subst) }()
	if (s2 == nil) {
		return []any{instsRev, term, absorbed, subst}
	} else {
		return xaAirM4bMjChain(
			self,
			xaAirOptVecToRevList(xaAirBlkInsts(c), 0, alLen(xaAirBlkInsts(c)), instsRev),
			xaAirBlkTerm(c),
			blocks,
			blkidx,
			entry,
			cnt,
			vt,
			alPut(absorbed, ci, true),
			s2,
			alWrap((fuel - 1)),
		)
	}
}

// Visit the blocks of `rpo` in order, each absorbing its chain (absorbed blocks are skipped; a block's only
// predecessor precedes it in RPO). Returns `(rewritten-map absorbed subst)`.
// local
func xaAirM4bMjLoop(rpo any, blocks any, blkidx any, entry any, cnt any, vt any, out any, absorbed any, subst any) any {
	if (rpo == nil) {
		return []any{out, absorbed, subst}
	} else if alHas(absorbed, alHead(rpo)) {
		return xaAirM4bMjLoop(alTail(rpo), blocks, blkidx, entry, cnt, vt, out, absorbed, subst)
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		r := xaAirM4bMjChain(
			xaAirBlkName(blk),
			xaAirOptVecToRevList(insts, 0, alLen(insts), nil),
			xaAirBlkTerm(blk),
			blocks,
			blkidx,
			entry,
			cnt,
			vt,
			absorbed,
			subst,
			64,
		)
		return xaAirM4bMjLoop(
			alTail(rpo),
			blocks,
			blkidx,
			entry,
			cnt,
			vt,
			func() any {
				if alEq(nth(1, r), xaAirBlkTerm(blk)) {
					return out
				} else {
					return alPut(out, b, xaAirMkBlk(
						b,
						xaAirBlkName(blk),
						xaAirBlkParams(blk),
						xaAirListToVec(reverse(nth(0, r))),
						nth(1, r),
						xaAirBlkAttrs(blk),
					))
				}
			}(),
			nth(2, r),
			nth(3, r),
		)
	}
}

// Blocks `b`..`nb`-1 with the rewritten ones of `out`, dropping the absorbed ones.
// local
func xaAirM4bMjKeep(blocks any, b any, nb any, out any, absorbed any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else if alHas(absorbed, b) {
		return xaAirM4bMjKeep(blocks, alWrap((b + 1)), nb, out, absorbed, acc)
	} else {
		return xaAirM4bMjKeep(
			blocks,
			alWrap((b + 1)),
			nb,
			out,
			absorbed,
			alCons(func() any {
				o := alGet(out, b)
				if (o == nil) {
					return alVecRef(blocks, b)
				} else {
					return o
				}
			}(), acc),
		)
	}
}

// In a function the M4b inliner rewrote, merge every block that a single unconditional `jump` enters into the block
// ending in that jump, binding its parameters to the edge arguments. Inlining splits the caller around each clone; this
// removes the split, the clone's entry-to-body hand-off and a single-return continuation, so the f64 join analysis
// (`xa-air-h2l-fp-select`) sees no single-entry parameter that would keep an inlined helper's float boxed. A function
// with a catch, arena or `h.case` region is left unchanged.
// local
func xaAirM4bMergeJumps(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	blkidx := xaAirFnBlkidx(fn)
	sc := xaAirM4bMjScan(blocks, 0, nb, map[any]any{}, nil)
	r := func() any {
		if alTruthy(alTail(sc)) {
			return []any{nil, map[any]any{}, nil}
		} else {
			return xaAirM4bMjLoop(
				alHead(xaAirOptBlksRpo(blocks, blkidx)),
				blocks,
				blkidx,
				xaAirBlkName(alVecRef(blocks, 0)),
				alHead(sc),
				xaAirFnValtbl(fn),
				map[any]any{},
				map[any]any{},
				map[any]any{},
			)
		}
	}()
	if (alLen(nth(1, r)) == 0) {
		return fn
	} else {
		kept := xaAirM4bMjKeep(blocks, 0, nb, nth(0, r), nth(1, r), nil)
		return xaAirOptRebuildFn(fn, xaAirOptApplySubstBlks(kept, 0, alLen(kept), nth(2, r), nil))
	}
}

// Direct-spine AST node weight walker skipping atoms and single-tail pushes, capping at `lim`.
// local
func xaAirExprWeightWalk(x any, stk any, w int64, lim int64) int64 {
	if (w >= lim) {
		return w
	} else if pairp(x) {
		hd := alHead(x)
		tl := alTail(x)
		if alEq(hd, alSym("quote")) {
			w2 := alWrap((w + 2))
			if ((w2 >= lim) || (stk == nil)) {
				return w2
			} else {
				return xaAirExprWeightWalk(alHead(stk), alTail(stk), w2, lim)
			}
		} else if pairp(hd) {
			return xaAirExprWeightWalk(
				hd,
				func() any { if pairp(tl) { return alCons(tl, stk) }; return stk }(),
				alWrap((w + 1)),
				lim,
			)
		} else if pairp(tl) {
			return xaAirExprWeightWalk(tl, stk, alWrap((w + 1)), lim)
		} else if (stk == nil) {
			return alWrap((w + 1))
		} else {
			return xaAirExprWeightWalk(alHead(stk), alTail(stk), alWrap((w + 1)), lim)
		}
	} else if (stk == nil) {
		return w
	} else {
		return xaAirExprWeightWalk(alHead(stk), alTail(stk), w, lim)
	}
}

// Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`.
func xaAirExprWeightLoop(stk any, w any, lim any) any {
	if ((stk == nil) || (w >= lim)) {
		return w
	} else {
		return xaAirExprWeightWalk(alHead(stk), alTail(stk), w, lim)
	}
}

// Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`.
func xaAirDefWeight(d any) any {
	return xaAirExprWeightLoop([]any{nth(4, d)}, 1, 2500)
}

// Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks.
func xaAirHfnBlksWeight(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirHfnBlksWeight(
			blks,
			alWrap((i + 1)),
			n,
			alWrap((acc + alWrap((2 + alLen(xaAirBlkInsts(alAt(blks, i))))))),
		)
	}
}

// Compute total AIR instruction weight for an already-lowered AIR-H function (or `'ptw-l` pre-lowered entry).
func xaAirHfnWeight(afn any) any {
	blks := xaAirFnBlocks(func() any { if alEq(alHead(afn), alSym("ptw-l")) { return alTail(afn) }; return afn }())
	return xaAirHfnBlksWeight(blks, 0, alLen(blks), 1)
}

// Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding.
func xaAirM4bCountFnsInsts(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		return xaAirM4bCountFnsInsts(alTail(fns), alWrap((acc + xaAirHfnWeight(alHead(fns)))))
	}
}

// Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight.
func xaAirWmergeDesc(a any, b any, acc any) any {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if (alHead(alHead(a)) >= alHead(alHead(b))) {
		return xaAirWmergeDesc(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaAirWmergeDesc(a, alTail(b), alCons(alHead(b), acc))
	}
}

// Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort.
func xaAirWmergePassDesc(runs any, acc any) any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaAirWmergePassDesc(
			alTail(alTail(runs)),
			alCons(xaAirWmergeDesc(alHead(runs), nth(1, runs), nil), acc),
		)
	}
}

// Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort.
func xaAirWrunsDesc(xs any, curRev any, runs any) any {
	if (xs == nil) {
		return reverse(func() any { if (curRev == nil) { return runs }; return alCons(reverse(curRev), runs) }())
	} else if ((curRev == nil) || (alHead(alHead(curRev)) >= alHead(alHead(xs)))) {
		return xaAirWrunsDesc(alTail(xs), alCons(alHead(xs), curRev), runs)
	} else {
		return xaAirWrunsDesc(alTail(xs), []any{alHead(xs)}, alCons(reverse(curRev), runs))
	}
}

// Repeatedly merge descending run lists until a single globally sorted list remains.
func xaAirWmsortRunsDesc(runs any) any {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaAirWmsortRunsDesc(xaAirWmergePassDesc(runs, nil))
	}
}

// Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties).
func xaAirWsortDesc(xs any) any {
	return xaAirWmsortRunsDesc(xaAirWrunsDesc(xs, nil, nil))
}

// Attach unquoted AST weights to scanned defs in module order.
func xaAirWeightDefsLoop(defs any, acc any) any {
	if (defs == nil) {
		return reverse(acc)
	} else {
		d := alHead(defs)
		return xaAirWeightDefsLoop(alTail(defs), alCons(alCons(xaAirDefWeight(d), d), acc))
	}
}

// Attach AIR instruction weights to lowered AIR-H functions in module order.
func xaAirWeightHfnsLoop(hfns any, acc any) any {
	if (hfns == nil) {
		return reverse(acc)
	} else {
		f := alHead(hfns)
		return xaAirWeightHfnsLoop(alTail(hfns), alCons(alCons(xaAirHfnWeight(f), f), acc))
	}
}

// Maps each pre-certification function name to its original weight so LPT chunking preserves exact baseline layout.
// local
// !unique: acc: !map, -> !map
func xaAirHfnWeightMap(hfns any, acc map[any]any) map[any]any {
	if (hfns == nil) {
		return acc
	} else {
		f := alHead(hfns)
		return xaAirHfnWeightMap(alTail(hfns), alPut(acc, xaAirFnName(f), xaAirHfnWeight(f)))
	}
}

// Pairs each function in `hfns` with its pre-certification weight from `wmap` (falling back to current weight).
// local
func xaAirWeightHfnsOrigLoop(hfns any, wmap any, acc any) any {
	if (hfns == nil) {
		return reverse(acc)
	} else {
		f := alHead(hfns)
		af := func() any { if alEq(alHead(f), alSym("ptw-l")) { return alTail(f) }; return f }()
		w0 := alGet(wmap, xaAirFnName(af))
		return xaAirWeightHfnsOrigLoop(
			alTail(hfns),
			wmap,
			alCons(alCons(func() any { if (w0 == nil) { return xaAirHfnWeight(af) }; return w0 }(), f), acc),
		)
	}
}

// Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index).
func xaAirLptMinIdx(loads any, i any, k any, bestI any, bestV any) any {
	if (i >= k) {
		return bestI
	} else {
		v := alVecRef(loads, i)
		if (v < bestV) {
			return xaAirLptMinIdx(loads, alWrap((i + 1)), k, i, v)
		} else {
			return xaAirLptMinIdx(loads, alWrap((i + 1)), k, bestI, bestV)
		}
	}
}

// Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling).
func xaAirLptAssign(witems any, loads any, bmap any, k any) any {
	if (witems == nil) {
		return alCons(loads, bmap)
	} else {
		wi := alHead(witems)
		w := alHead(wi)
		it := alTail(wi)
		bi := xaAirLptMinIdx(loads, 1, k, 0, alVecRef(loads, 0))
		nloads := i64VecSet(loads, bi, alWrap((alVecRef(loads, bi) + w)))
		cur := xaSbGetVal(bi, bmap)
		nbmap := xaSbPut(bi, alCons(it, cur), bmap)
		return xaAirLptAssign(alTail(witems), nloads, nbmap, k)
	}
}

// Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering.
func xaAirLptCollect(loads any, bmap any, i any, k any, acc any) any {
	if (i >= k) {
		return reverse(acc)
	} else {
		rev := xaSbGetVal(i, bmap)
		if (rev == nil) {
			return xaAirLptCollect(loads, bmap, alWrap((i + 1)), k, acc)
		} else {
			return xaAirLptCollect(
				loads,
				bmap,
				alWrap((i + 1)),
				k,
				alCons(alCons(alVecRef(loads, i), reverse(rev)), acc),
			)
		}
	}
}

// Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first).
func xaAirLptStripLoads(wbuckets any, acc any) any {
	if (wbuckets == nil) {
		return reverse(acc)
	} else {
		return xaAirLptStripLoads(alTail(wbuckets), alCons(alTail(alHead(wbuckets)), acc))
	}
}

// Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`.
func xaAirLptPartition(witems any, nchunks any) any {
	if (witems == nil) {
		return nil
	} else {
		n := xaListLen(witems)
		k := func() any { if (n < nchunks) { return n }; return nchunks }()
		sorted := xaAirWsortDesc(witems)
		res := xaAirLptAssign(sorted, i64VecMake(k, 0), map[any]any{}, k)
		rawB := xaAirLptCollect(alHead(res), alTail(res), 0, k, nil)
		return xaAirLptStripLoads(xaAirWsortDesc(rawB), nil)
	}
}

// Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery.
func xaAirChooseNchunks(n any, unifiedJitP any) any {
	if (n >= 256) {
		return 16
	} else if (n >= 48) {
		if alTruthy(unifiedJitP) {
			return 11
		} else {
			return 12
		}
	} else if alTruthy(unifiedJitP) {
		return 7
	} else {
		return 8
	}
}

// Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks from 64 defs on.
func xaAirM4bLowerDefsPar(defs any, sigs any, topFn any, pureClo any) any {
	n := xaListLen(defs)
	if (n >= 64) {
		k := func() any { if (n >= 160) { return 16 }; return 8 }()
		chunks := xaAirLptPartition(xaAirWeightDefsLoop(defs, nil), k)
		tasks := xaAirMkLowerTasks(chunks, 0, sigs, topFn, pureClo, nil)
		return xaAirMergeLowerChunks(pmapVec(xaAirParLowerChunk, tasks), 0, nil, nil)
	} else {
		r := xaAirParLowerChunk([]any{0, defs, sigs, topFn, pureClo})
		if alTruthy(xaAirErrP(r)) {
			panic(alTail(r))
		} else {
			return alTail(r)
		}
	}
}

// Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs.
func xaAirMkLowerTasks(chunks any, idx any, sigs any, topFn any, pureClo any, acc any) any {
	if (chunks == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirMkLowerTasks(
			alTail(chunks),
			alWrap((idx + 1)),
			sigs,
			topFn,
			pureClo,
			alCons([]any{(alWrap((idx + 1)) * 1000000), alHead(chunks), sigs, topFn, pureClo}, acc),
		)
	}
}

// Prove a private definition has no remaining direct call, tail call, or closure reference.
func xaAirM4bInlineLiveName(op any, args any, candidates any, live any) any {
	if (alTruthy(xaAirVCallOpP(op)) || alEqual(op, "h.clo.new")) {
		name := xaAirVCalleeName(args)
		if alHas(candidates, name) {
			return alPut(live, name, true)
		} else {
			return live
		}
	} else {
		return live
	}
}

// Accumulate candidate references in one lowered instruction vector.
func xaAirM4bInlineLiveInsts(ins any, i any, n any, candidates any, live any) any {
	if (i >= n) {
		return live
	} else {
		in := alAt(ins, i)
		return xaAirM4bInlineLiveInsts(
			ins,
			alWrap((i + 1)),
			n,
			candidates,
			xaAirM4bInlineLiveName(xaAirInstOp(in), xaAirInstArgs(in), candidates, live),
		)
	}
}

// Include terminators so a surviving tail call keeps its target and closure metadata.
func xaAirM4bInlineLiveBlocks(blocks any, i any, n any, candidates any, live any) any {
	if (i >= n) {
		return live
	} else {
		b := alAt(blocks, i)
		ins := xaAirBlkInsts(b)
		term := xaAirBlkTerm(b)
		next := xaAirM4bInlineLiveName(xaAirTermOp(term), xaAirTermArgs(term), candidates, live)
		return xaAirM4bInlineLiveBlocks(
			blocks,
			alWrap((i + 1)),
			n,
			candidates,
			xaAirM4bInlineLiveInsts(ins, 0, alLen(ins), candidates, next),
		)
	}
}

// Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
func xaAirM4bInlineLiveFns(fns any, candidates any, live any) any {
	if (fns == nil) {
		return live
	} else {
		blocks := xaAirFnBlocks(alHead(fns))
		return xaAirM4bInlineLiveFns(
			alTail(fns),
			candidates,
			xaAirM4bInlineLiveBlocks(blocks, 0, alLen(blocks), candidates, live),
		)
	}
}

// Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
func xaAirM4bInlineShakeFns(fns any, candidates any, live any, dead any, kept any) any {
	if (fns == nil) {
		return alCons(reverse(kept), dead)
	} else {
		fn := alHead(fns)
		name := xaAirFnName(fn)
		if (alHas(candidates, name) &&
			(!(alHas(live, name))) &&
			(!alTruthy(xaFpStdHookP(name))) &&
			(!alTruthy(xaAirRtJitFnNameP(name)))) {
			return xaAirM4bInlineShakeFns(alTail(fns), candidates, live, alPut(dead, name, true), kept)
		} else {
			return xaAirM4bInlineShakeFns(alTail(fns), candidates, live, dead, alCons(fn, kept))
		}
	}
}

// Drop closure and backtrace data for the private definitions removed from codegen.
func xaAirM4bInlineKeepOrd(names any, dead any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xaAirM4bInlineKeepOrd(
			alTail(names),
			dead,
			func() any { if alHas(dead, alHead(names)) { return acc }; return alCons(alHead(names), acc) }(),
		)
	}
}

// Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
func xaAirM4bWorkerCmod(mod any, prof any) any {
	return makeXaCmod(
		nil,
		nil,
		xaCmodXcmid(mod),
		func() any { if alTruthy(prof) { return xaCmodXcmfuns(mod) }; return nil }(),
		nil,
		nil,
		nil,
		nil,
		nil,
		xaCmodXcmsyms(mod),
		nil,
		xaCmodXcmstrs(mod),
		nil,
		xaCmodXcmbigs(mod),
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		xaCmodXcmprof(mod),
		xaCmodXcmobjpfx(mod),
		xaCmodXcmpure(mod),
		xaCmodO2P(mod),
		xaCmodXcmqlbls(mod),
		xaCmodXcmdbg(mod),
	)
}

// Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
// registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
func xaAirM4bParFusedChunk(task any) any {
	k := nth(0, task)
	baseId := nth(1, task)
	baseDid := nth(2, task)
	chunkDefs := nth(3, task)
	cmodp := nth(4, task)
	fnSigs := nth(5, task)
	flmIn := nth(6, task)
	fnLblMap0 := func() any { if ((!(flmIn == nil)) && alHas(flmIn, alSym("xa-fpx-preconditions"))) { return flmIn }; return xaBeX64FpxLabelMap(flmIn) }()
	topFn := nth(7, task)
	wopts := nth(8, task)
	initJitP := nth(0, wopts)
	prof := nth(1, wopts)
	inlineP := nth(2, wopts)
	pureClo := nth(3, wopts)
	wt4 := alTail(alTail(alTail(alTail(wopts))))
	hoistBclo := func() any { if pairp(wt4) { return alHead(wt4) }; return nil }()
	hoistTgt := func() any { if (pairp(wt4) && pairp(alTail(wt4))) { return alHead(alTail(wt4)) }; return nil }()
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, pureClo, nil, nil, topFn)
	lr := xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
	if alTruthy(xaAirErrP(lr)) {
		panic(alTail(lr))
	} else {
		hfuncs := alHead(alTail(lr))
		chunkData := alTail(alTail(lr))
		dataMap := xaAirBuildDataMapLoop(chunkData, map[any]any{})
		dataKinds := xaAirH2lBuildDataKinds(chunkData, map[any]any{})
		hfuncs1 := func() any { if alTruthy(inlineP) { return xaAirOptHKnownCloLocal(hfuncs) }; return hfuncs }()
		objpfx := xaCat3("_c", alStr(k), "_")
		fnLblMap := xaAirRegLiftedLamsPfxLoop(hfuncs1, fnLblMap0, objpfx, 0)
		m0 := xaCmodUpd(
			cmodp,
			_code,
			nil,
			_cold,
			nil,
			_id,
			baseId,
			_lams,
			nil,
			_symord,
			nil,
			_strord,
			nil,
			_bigord,
			nil,
			_quos,
			nil,
			_data,
			xaAirEmitLamClosLoop(hfuncs1, fnLblMap, topFn, fnLblMap0, nil),
			_dbg,
			xaDwsDbgWorker(xaCmodXcmdbg(cmodp), baseId),
		)
		bcloTbl := func() any {
			if alTruthy(initJitP) {
				return map[any]any{}
			} else if (!(hoistBclo == nil)) {
				return hoistBclo
			} else {
				return xaAirRtBcloTable()
			}
		}()
		target := func() any { if (hoistTgt == nil) { return xaAirRaTargetX64() }; return hoistTgt }()
		pctx := func() any { if (prof == nil) { return nil }; return alCons(xaCmodXcmfuns(m0), topFn) }()
		res := xaAirM4bParFusedChunkLoop(
			hfuncs1,
			dataKinds,
			fnLblMap,
			dataMap,
			bcloTbl,
			m0,
			xaStreamNew(0, nil),
			nil,
			target,
			initJitP,
			map[any]any{},
			nil,
			map[any]any{},
			nil,
			pctx,
			nil,
		)
		mf := nth(0, res)
		csst := nth(1, res)
		sdefs := nth(2, res)
		jit0 := nth(3, res)
		bseen0 := nth(4, res)
		bacc0 := nth(5, res)
		rtRefs := nth(6, res)
		b1 := func() any { if (alTruthy(jit0) || (chunkData == nil)) { return alCons(bseen0, bacc0) }; return xaAirRtScanSexpBclos(chunkData, bcloTbl, bseen0, bacc0) }()
		mfd := xaCmodXcmdata(mf)
		mfq := xaCmodXcmquos(mf)
		b2 := func() any { if (alTruthy(jit0) || (mfd == nil)) { return b1 }; return xaAirRtScanSexpBclos(mfd, bcloTbl, alHead(b1), alTail(b1)) }()
		b3 := func() any { if (alTruthy(jit0) || (mfq == nil)) { return b2 }; return xaAirRtScanSexpBclos(mfq, bcloTbl, alHead(b2), alTail(b2)) }()
		bclos := func() any { if alTruthy(jit0) { return nil }; return reverse(alTail(b3)) }()
		jitF := alOr(jit0, func() any { return xaAirM4bAnyFullRuntimeRefP(bclos) })
		cpos0 := alHead(csst)
		cpad := xaAlign16Pad(cpos0)
		cpos := alWrap((cpos0 + cpad))
		cacc := xaPushNops(cpad, nth(2, csst))
		packed := xaParPackCacc(cacc, 0, nil, nil)
		pchunk := []any{
			cpos,
			nth(0, packed),
			nth(1, packed),
			nth(2, packed),
			sdefs,
			xaCmodXcmcold(mf),
			xaCmodXcmsymord(mf),
			xaCmodXcmstrord(mf),
			xaCmodXcmbigord(mf),
			mfq,
			mfd,
			xaCmodXcmdbg(mf),
		}
		return []any{pchunk, jitF, bclos, func() any { if alTruthy(jitF) { return nil }; return rtRefs }()}
	}
}

// Sum cons-cell counts of all static quote images (`>= xa-qs-min-cells` cells) in `(qid . qv)` list `quos`.
// local
func xaAirM4bQsCellsSum(quos any, acc any) any {
	if (quos == nil) {
		return acc
	} else {
		qv := alTail(alHead(quos))
		n := func() any { if pairp(qv) { return xaQsCellsLoop([]any{qv}, 0) }; return -1 }()
		return xaAirM4bQsCellsSum(
			alTail(quos),
			func() any { if (n >= xaQsMinCells()) { return alWrap((acc + n)) }; return acc }(),
		)
	}
}

// Convert total static quote image cell count `qs-cells` into exact `xa_qs_*` prefault helper roots.
// local
func xaAirM4bQsRoots(qsCells any) any {
	if (qsCells <= 0) {
		return nil
	} else if (qsCells >= 65536) {
		return []any{"rt_w2s_qs_prefault", "rt_w2s_qs_pf_kick"}
	} else {
		return []any{"rt_w2s_qs_pf_kick"}
	}
}

// Unpack parallel fused M4b worker results into chunks while merging JIT flags, static quote cell totals, and
// deduplicated runtime refs (including exact bigint/quote initializer roots discovered per chunk).
func xaAirM4bUnpackFusedLoop(rawVec any, idx any, n any, chunksRev any, jitP any, bseen any, bacc any, rseen any, racc any, qsCells any) any {
	if (idx >= n) {
		return []any{xaAirListToVec(reverse(chunksRev)), jitP, reverse(bacc), racc, qsCells}
	} else {
		it := alAt(rawVec, idx)
		pch := nth(0, it)
		cjit := nth(1, it)
		cbclos := nth(2, it)
		crefs := nth(3, it)
		njit := alOr(jitP, func() any { return cjit })
		cquos := nth(9, pch)
		nqs := func() any { if alTruthy(njit) { return qsCells }; return xaAirM4bQsCellsSum(cquos, qsCells) }()
		qrefs0 := func() any { if (alTruthy(njit) || (nth(8, pch) == nil)) { return nil }; return []any{"rt_cstr_to_num"} }()
		qrefs := func() any { if alTruthy(njit) { return nil }; return xaAirRtScanQuosRoots(cquos, nil, qrefs0) }()
		crefs1 := func() any { if (qrefs == nil) { return crefs }; return xaRevPrepend(qrefs, crefs) }()
		br := func() any { if alTruthy(njit) { return alCons(bseen, bacc) }; return xaAirM4bDedupRefsLoop(cbclos, bseen, bacc) }()
		rr := func() any { if alTruthy(njit) { return alCons(rseen, racc) }; return xaAirM4bDedupRefsLoop(crefs1, rseen, racc) }()
		return xaAirM4bUnpackFusedLoop(
			rawVec,
			alWrap((idx + 1)),
			n,
			alCons(pch, chunksRev),
			njit,
			alHead(br),
			alTail(br),
			alHead(rr),
			alTail(rr),
			nqs,
		)
	}
}

// Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
// runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
func xaAirM4bSelectRtRaw(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, bcloTbl any) any {
	return xaAirM4bSelectRtRawIndexed(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, nil)
}

// Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
// With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
// selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
func xaAirM4bSelectRtRawIndexed(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, bcloTbl any, index any) any {
	return xaAirM4bSelectRtRawPrep(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, index, nil, true)
}

// Select the runtime using the fused wave's preparation `prep` when available.
func xaAirM4bSelectRtRawPrep(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, bcloTbl any, index any, prep any, compactP any) any {
	if alTruthy(usesJitP) {
		if alTruthy(xaAirM4bTmplHaveP()) {
			return xaCompRtFullFast()
		} else {
			return xaAirRtFullRawAndLblMap()
		}
	} else {
		cliMainP := xaAirM4bMainExportP(cmod0b)
		ddP := alOr(
			xaAirRtInListP("rt_b_cli_args", uRefs),
			func() any {
				return xaAirRtInListP("rt_clo_cli_args", bcloRefs0)
			},
		)
		bcloFns := xaAirM4bBcloTargetFns(bcloRefs0, bcloTbl, nil)
		initQ := xaAirRtScanQuosRoots(
			xaCmodXcmquos(cmod0b),
			nil,
			func() any { if (xaCmodXcmbigord(cmod0b) == nil) { return nil }; return []any{"rt_cstr_to_num"} }(),
		)
		qExtra := func() any {
			if pairp(hasQuosP) {
				return hasQuosP
			} else if (hasQuosP == nil) {
				return nil
			} else {
				return []any{
					"rt_w2s_qs_prefault",
					"rt_w2s_qs_pf_kick",
					"rt_w2p_alloc_vec_nil",
					"rt_b_cons",
					"rt_b_map_from_pairs",
					"rt_f64_box",
					"rt_cstr_to_num",
				}
			}
		}()
		uAll := xaAppendFast(bcloFns, xaAppendFast(initQ, qExtra))
		er0 := func() any {
			if alTruthy(compactP) {
				sb := xaAirM4bStaticRtRootsCompact(ddP)
				s1 := func() any { if alTruthy(cliMainP) { return sb }; return xaRevPrepend(xaAirM4bGenericCliRoots(), sb) }()
				return xaRevPrepend(uAll, s1)
			} else {
				return xaRevPrepend(
					qExtra,
					alCons("rt_cstr_to_num", alCons("rt_f64_box", alCons("rt_w2p_alloc_vec_nil", xaAirM4bExtraRootsOpts(cmod0b, bcloRefs0, bcloTbl, nil)))),
				)
			}
		}()
		roots := func() any { if alTruthy(cliMainP) { return er0 }; return xaAirM4bUnbackedJitRoots(uRefs, bcloRefs0, er0, compactP) }()
		daemonP := xaAirM4bDaemonExportP(cmod0b)
		allZeroP := alAnd((!alTruthy(cliMainP)), func() any { return xaAirM4bExportsAllZeroP(cmod0b) })
		hasReplP := alAnd((!alTruthy(cliMainP)), func() any { return xaAirM4bExportsHasReplStepP(cmod0b) })
		alts := func() any { if alTruthy(compactP) { return xaAirRtCompactElfAltsExt(uRefs, uAll, roots, daemonP, cmod0b, cliMainP, allZeroP, hasReplP) }; return nil }()
		parP := alOr(xaAirRtRefsUseParP(uRefs), func() any { return xaAirRtRefsUseParP(roots) })
		linkMode := func() any { if alTruthy(compactP) { return alCons(alSym("compact"), alts) }; return true }()
		fast := func() any { if ((index == nil) || alTruthy(xaCmodSandboxP(cmod0b))) { return nil }; return xaAirM4bSelectRtTmplAlts(index, uRefs, roots, bcloTbl, prep, compactP, alts, parP) }()
		if (!(fast == nil)) {
			return fast
		} else {
			r1 := xaAirRtShakenRawFromRefsOpts("x86-64", uRefs, roots, linkMode, index)
			v1 := nth(4, r1)
			if (alTruthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", v1)) &&
				(!(alTruthy(xaSbHasP("rt_sandbox_worker_main", v1))))) {
				return xaAirRtShakenRawFromRefsOpts(
					"x86-64",
					uRefs,
					alCons("rt_sandbox_worker_main", roots),
					linkMode,
					index,
				)
			} else {
				return r1
			}
		}
	}
}

// Template-only runtime selection for a static x86-64 compile with explicit compact alias list `alts`.
// local
func xaAirM4bSelectRtTmplAlts(index any, uRefs any, roots any, bcloTbl any, prep any, compactP any, alts any, parP any) any {
	li := xaAirM4bTmplStandaloneLinkInfoAlts(index, alts)
	if (li == nil) {
		return nil
	} else {
		rnames := alHead(li)
		recs := nth(2, li)
		wl0 := func() any { if alTruthy(compactP) { return xaRevPrepend(xaAirRtCompactCoreRoots(), xaRevPrepend(roots, uRefs)) }; return xaAirM4bTmplErrRoots(rnames, xaRevPrepend(xaAirRtShakeCoreRoots(), xaRevPrepend(roots, uRefs))) }()
		seed := func() any {
			if ((!alTruthy(compactP)) &&
				(!(prep == nil)) &&
				(!(alAt(prep, 4) == nil)) &&
				alEq(compactP, alAt(prep, 7)) &&
				(!alTruthy(parP))) {
				return alAt(prep, 4)
			} else {
				return map[any]any{}
			}
		}()
		v0 := xaAirM4bTmplReach(wl0, seed, recs, alHead(alTail(li)), bcloTbl, index)
		v1 := func() any {
			if ((!(v0 == nil)) &&
				alTruthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", v0)) &&
				(!(alTruthy(xaSbHasP("rt_sandbox_worker_main", v0))))) {
				return xaAirM4bTmplReach([]any{"rt_sandbox_worker_main"}, v0, recs, alHead(alTail(li)), bcloTbl, index)
			} else {
				return v0
			}
		}()
		kept := func() any { if (v1 == nil) { return nil }; return xaAirM4bTmplKept(rnames, v1, recs, nil) }()
		if (xaListLen(kept) < 2) {
			return nil
		} else if (prep == nil) {
			return []any{xaCompRtLiveDataSelect(v1), kept, nil, nil, v1}
		} else {
			live := xaAirRtLiveDataItems(alAt(prep, 1), v1, nil, nil)
			return []any{alHead(live), kept, nil, nil, v1, []any{alTail(live)}}
		}
	}
}

// Template-only runtime selection for a static x86-64 compile using the default standalone JIT alias set.
func xaAirM4bSelectRtTmpl(index any, uRefs any, roots any, bcloTbl any, prep any, compactP any) any {
	return xaAirM4bSelectRtTmplAlts(
		index,
		uRefs,
		roots,
		bcloTbl,
		prep,
		compactP,
		func() any { if alTruthy(compactP) { return xaAirRtStandaloneJitAlts() }; return nil }(),
		true,
	)
}

// M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
// stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
// collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms cli-main-p rt-kept).
func xaAirM4bStage2RtFromRefs(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, jitNoteP any, compactP any) any {
	return xaAirM4bStage2RtPrepTbl(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		hasQuosP,
		jitNoteP,
		nil,
		compactP,
		nil,
	)
}

// Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
// A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
func xaAirM4bStage2RtPrep(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, jitNoteP any, prep any, compactP any) any {
	return xaAirM4bStage2RtPrepTbl(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		hasQuosP,
		jitNoteP,
		prep,
		compactP,
		nil,
	)
}

// `xa-air-m4b-stage2-rt-prep` reusing a hoisted `bclo-tbl0` and lazily indexing only the needed template variant/pieces.
// local
func xaAirM4bStage2RtPrepTbl(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, jitNoteP any, prep any, compactP any, bcloTbl0 any) any {
	bcloTbl := func() any { if (bcloTbl0 == nil) { return xaAirRtBcloTable() }; return bcloTbl0 }()
	index := func() any { if (prep == nil) { return xaCompTmplIndexFast(xaAirM4bTmplTexts(), xaCmodO2P(cmod0b)) }; return alAt(prep, 5) }()
	raw := xaAirM4bSelectRtRawPrep(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		hasQuosP,
		bcloTbl,
		index,
		prep,
		compactP,
	)
	rtData := nth(0, raw)
	rtRforms := nth(1, raw)
	rtFnLblMap := nth(3, raw)
	rtKept := func() any { if alTruthy(usesJitP) { return nil }; return nth(4, raw) }()
	cliMainP := alAnd((!alTruthy(usesJitP)), func() any { return xaAirM4bMainExportP(cmod0b) })
	trampIr := func() any { if (alTruthy(compactP) && (!alTruthy(usesJitP))) { return xaAirM4bTrampolineIrMask(xaAirM4bTrampMaskFromKept(cliMainP, rtKept, uRefs, bcloRefs0)) }; return xaAirM4bTrampolineIrOpts(cliMainP) }()
	sst1a := xaStreamAddIr(
		trampIr,
		4194304,
		xaStreamNew(
			func() any { if alTruthy(jitNoteP) { return xaElfAirJitCodeOff() }; return xaElfCodeOff() }(),
			nil,
		),
	)
	sst1 := func() any {
		if alTruthy(usesJitP) {
			return xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304, sst1a)
		} else {
			stubs := xaAirM4bNonjitStubsIr(rtKept)
			if (stubs == nil) {
				return sst1a
			} else {
				return xaStreamAddIr(stubs, 4194304, sst1a)
			}
		}
	}()
	rpr := xaAirParLowerCompileRt(
		rtRforms,
		"x86-64",
		nth(2, raw),
		func() any { if alTruthy(usesJitP) { return nil }; return bcloTbl }(),
		rtData,
		rtFnLblMap,
		nil,
		cmod0b,
		sst1,
		index,
	)
	cmod0d := nth(0, rpr)
	sst2a := nth(1, rpr)
	sst2 := func() any {
		if alTruthy(usesJitP) {
			return sst2a
		} else {
			return []any{
				alHead(sst2a),
				xaM4bApplyZeroStubLbls(xaAirRtZeroStubAlts(), nth(1, sst2a)),
				nth(2, sst2a),
			}
		}
	}()
	bcloRefs := func() any {
		if alTruthy(usesJitP) {
			return mapKeys(bcloTbl)
		} else if pairp(nth(5, raw)) {
			return xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromLists(nth(2, rpr), alHead(nth(5, raw))))
		} else {
			return xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromFnLists(nth(2, rpr), rtData, nil, bcloTbl))
		}
	}()
	jitSyms := func() any {
		if alTruthy(usesJitP) {
			rtData0 := xaAirM4bRtDataOptsTbl(bcloRefs, nil, bcloTbl)
			defLbls := xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1, sst2)))
			return xaAirRtFilterDefinedSyms(xaAirRtJitSymsX64(rtFnLblMap, xaBeX64FpxUserTable()), defLbls, nil)
		} else {
			return nil
		}
	}()
	return []any{cmod0d, sst2, bcloRefs, jitSyms, cliMainP, rtKept}
}

// Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
func xaAirM4bParVhlChunk(task any) any {
	baseDid := nth(0, task)
	chunkDefs := nth(1, task)
	fnSigs := nth(2, task)
	topFn := nth(3, task)
	pureClo := nth(4, task)
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, pureClo, nil, nil, topFn)
	lr := xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
	if alTruthy(xaAirErrP(lr)) {
		return lr
	} else {
		hfuncs := alHead(alTail(lr))
		chunkData := alTail(alTail(lr))
		dataKinds := xaAirH2lBuildDataKinds(chunkData, map[any]any{})
		lfuncs := xaAirParVhlList(hfuncs, dataKinds, nil, nil)
		return xaAirOk(alCons(lfuncs, chunkData))
	}
}

// M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
// !caps: (!jit !io !try)
func xaAirM4bStage1User(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaAirM4bStage1UserMt(forms, capsStr, shk, pure, o2, nil)
}

// `xa-air-m4b-stage1-user` for a multi-target object build (`mt-opts` from xa-mt-opts-mk; nil = stock ELF64).
// !caps: (!jit !io !try)
func xaAirM4bStage1UserMt(forms any, capsStr any, shk any, pure any, o2 any, mtOpts any) any {
	return xaAirM4bStage1UserMtOpts(forms, capsStr, shk, pure, o2, mtOpts, nil)
}

// Prepare lowered user AIR for multi-target callers, checking it against unprivileged rules under sandboxing or a cap grant.
// !caps: (!jit !io !try)
func xaAirM4bStage1UserMtOpts(forms any, capsStr any, shk any, pure any, o2 any, mtOpts any, preemptP any) any {
	return xaAirM4bStage1UserMtFpc(forms, capsStr, shk, pure, o2, mtOpts, preemptP, nil)
}

// `xa-air-m4b-stage1-user-mt-opts` threading an explicit `--fp-contract` override (`"fast"`, `"off"`, or `nil` for CLI fallback).
// !caps: (!jit !io !try)
func xaAirM4bStage1UserMtFpc(forms any, capsStr any, shk any, pure any, o2 any, mtOpts any, preemptP any, fpContract any) any {
	cmod00 := func() any {
		if (mtOpts == nil) {
			return xaXaoCmodFpContractMode(
				xaAirPrepCmodOpts(forms, capsStr, shk, nil, pure, o2, nil, nil, true),
				fpContract,
			)
		} else {
			return xaXaoCmodFpContractMode(
				xaAirPrepCmodCore(
					forms,
					capsStr,
					shk,
					nil,
					pure,
					o2,
					nil,
					nil,
					true,
					xaAirCliTcMode(),
					nil,
					nil,
					mtOpts,
				),
				fpContract,
			)
		}
	}()
	cmod0 := func() any { if alTruthy(preemptP) { return xaCmodWithAcrPreempt(cmod00) }; return cmod00 }()
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	sb := xaCmodSandboxP(cmod0)
	verifyP := alOr(sb, func() any { return (!(xaCmodCaps(cmod0) == nil)) })
	parP := ((sb == nil) && (verifyP == nil) && (nF0 >= 160) && (xaAirWproofModuleProposalsP(cmod0) == nil))
	resPr := func() any {
		if alTruthy(parP) {
			sr := xaAirLScanCmod(cmod0, topFn, nil)
			if alTruthy(xaAirErrP(sr)) {
				panic(alTail(sr))
			} else {
				fnSigs := nth(0, alTail(sr))
				defs := nth(1, alTail(sr))
				pureClo := xaAirLCmodPureCloP(cmod0, true)
				nDefs := xaListLen(defs)
				nworkers := 8
				qd := alDiv(nDefs, nworkers)
				rd := alMod(nDefs, nworkers)
				tasks := xaAirSplitChunksLoop(
					defs,
					0,
					nworkers,
					qd,
					rd,
					0,
					1000000,
					fnSigs,
					topFn,
					pureClo,
					nil,
					nil,
					nil,
				)
				resVec := pmapVec(xaAirM4bParVhlChunk, tasks)
				mpr := xaAirMergeLowerChunks(resVec, 0, nil, nil)
				lfuncs := alHead(mpr)
				modData := alTail(mpr)
				fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
				cmod0b := xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0))
				dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
				lmod := xaAirMkMod("module", modData, lfuncs, []any{"target-independent"})
				return []any{fnLblMap, cmod0b, dataMap, lmod}
			}
		} else {
			lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
			hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
			modData := xaAirModData(hmod)
			dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
			lmod := xaAirOptCompileHmod(nil, hmod)
			lfuncs := xaAirModFuncs(lmod)
			fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
			cmod0b := xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0))
			return []any{fnLblMap, cmod0b, dataMap, lmod}
		}
	}()
	fnLblMap := nth(0, resPr)
	cmod0b := nth(1, resPr)
	dataMap := nth(2, resPr)
	lmod := nth(3, resPr)
	_verify := func() any { if alTruthy(verifyP) { return xaAirM4bVerifyUser(lmod) }; return true }()
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0b)
	usesJitP := xaAirM4bModUsesJitP(lmod, bcloRefs0)
	return []any{topFn, fnLblMap, cmod0b, dataMap, lmod, usesJitP, bcloRefs0}
}

// Abort before emission if user AIR violates the module verifier's unprivileged rules.
func xaAirM4bVerifyUser(lmod any) any {
	return xaAirM4bRequireVerified(xaAirVerifyModOpts(lmod, nil))
}

// Convert a verifier failure into a compiler diagnostic before any user code emission.
func xaAirM4bRequireVerified(res any) any {
	if alTruthy(alHead(res)) {
		return true
	} else {
		panic(xaAirDrvJoinErrs(nth(1, res), ""))
	}
}

// Collect exact x86-64 initializer runtime roots required by AIR functions `lfuncs` and module data `mod-data`.
// local
func xaAirM4bModInitRoots(lfuncs any, modData any) any {
	return xaAirRtScanModDataRoots(
		modData,
		true,
		func() any { if alTruthy(xaAirRtScanFnsImmfP(lfuncs)) { return []any{"rt_b_f64"} }; return nil }(),
	)
}

// Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` using a pre-built `bclo-tbl`.
// local
func xaAirM4bRtDataForLiveTbl(bcloRefs any, jitSyms any, usesJitP any, sst any, udata any, bcloTbl any) any {
	live := func() any { if alTruthy(usesJitP) { return nil }; return xaAirM4bCollectUdataLbls(udata, xaAirM4bCollectCodeaccLbls(nth(2, sst), map[any]any{})) }()
	return xaAirM4bRtDataShakenTbl(bcloRefs, jitSyms, live, bcloTbl)
}

// Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` (full layout for JIT hosts).
// local
func xaAirM4bRtDataForLive(bcloRefs any, jitSyms any, usesJitP any, sst any, udata any) any {
	return xaAirM4bRtDataForLiveTbl(bcloRefs, jitSyms, usesJitP, sst, udata, nil)
}

// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note) reusing a hoisted `bclo-tbl`.
// local
func xaAirM4bStage2RtOptsTbl(lmod any, cmod0b any, usesJitP any, bcloRefs0 any, jitNoteP any, bcloTbl any) any {
	lfuncs := func() any { if (alTruthy(usesJitP) || (lmod == nil)) { return nil }; return xaAirModFuncs(lmod) }()
	uRefs := func() any { if (lfuncs == nil) { return nil }; return xaAirRtShakeScanModFns(lfuncs, nil) }()
	qRoots := func() any { if (alTruthy(usesJitP) || (lmod == nil)) { return nil }; return xaAirM4bModInitRoots(lfuncs, xaAirModData(lmod)) }()
	return xaAirM4bStage2RtPrepTbl(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		qRoots,
		jitNoteP,
		nil,
		true,
		bcloTbl,
	)
}

// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
// compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
func xaAirM4bStage2RtOpts(lmod any, cmod0b any, usesJitP any, bcloRefs0 any, jitNoteP any) any {
	return xaAirM4bStage2RtOptsTbl(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP, nil)
}

// True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
// so it carries the `M4B_X64_JIT_V01` ELF note that `alien --jit-aln` requires.
// Get the named export's membership without rebuilding the full ordered exports list.
func xaAirM4bJitNoteP(usesJitP any, cmod any) any {
	return alAnd(
		usesJitP,
		func() any {
			return alAnd(
				xaSbHasP("xa-jit-compile", xaCmodXcmfuns(cmod)),
				func() any {
					return alAnd(
						xaStrInListP("xa-jit-compile", xaCmodXcmfunord(cmod)),
						func() any {
							return func() any {
								exports := xaCmodXcmexports(cmod)
								if (exports == nil) {
									return (xaSbGetVal("xa-jit-compile", xaCmodXcmlocals(cmod)) == nil)
								} else {
									return xaStrInListP("xa-jit-compile", exports)
								}
							}()
						},
					)
				},
			)
		},
	)
}

// M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
func xaAirM4bStage3Compile(lfuncs any, fnLblMap any, dataMap any, cmod0d any, topFn any, sst2 any) any {
	fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0d), nil, nil)
	fpr := xaAirParCompileFns(alHead(fSp), nil, fnLblMap, dataMap, cmod0d, nil, sst2)
	cmod1 := xaCmodUpd(alHead(fpr), _code, nil)
	sst3 := alTail(fpr)
	tpr := xaAirCompileTopIrs(alTail(fSp), fnLblMap, dataMap, cmod1, nil, nil)
	ipr := xaAirM4bCompileInitProgram(alHead(tpr), topFn, sst3)
	modf := alHead(ipr)
	sstf := xaAirStreamIrs(alTail(tpr), alTail(ipr))
	return alCons(modf, sstf)
}

// Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
// `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
// It first tries the overlapped pipeline (`xa-air-m4b-overlap-elf`). If that raises anything, the canonical sequential
// pipeline runs instead, outside the trap, so every error (and which error wins) is exactly the canonical one.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfFullProf(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	hd := xaAirPrepCmodHead(
		forms,
		capsStr,
		shk,
		prof,
		pure,
		o2,
		contracts,
		traceFn,
		true,
		xaAirCliTcMode(),
		nil,
		nil,
		nil,
	)
	return xaAirM4bElfFromPrep(alAt(hd, 0), alAt(hd, 1), o2, prof)
}

// Verified builds materialize a whole user module and never retry with the unchecked fused pipeline.
// !caps: (!jit !io !try)
func xaAirM4bElfFromPrep(mod1c any, mres0 any, o2 any, prof any) any {
	mod := xaXaoCmodFpContract(mod1c)
	if alTruthy(xaCliVerifyIrP()) {
		return xaAirM4bVerifiedCmodElf(xaAirPrepCmodCanonTail(mod, mres0, o2), prof)
	} else {
		r := xaTry(
			func() any {
				return xaAirM4bOverlapElf(mod, mres0, o2, prof)
			},
		)
		if alEqual(alAt(r, 0), alSym("ok")) {
			return alAt(r, 1)
		} else {
			return xaCompileAirM4bCmodElf(xaAirPrepCmodCanonTail(mod, mres0, o2), prof)
		}
	}
}

// Checked twin of `xa-compile-air-m4b-cmod-elf-chk`: the same `-O2` inline plan and inlining decisions, then one
// sequential finish that verifies the optimized user AIR and every function's backend IR before emission.
// !caps: (!jit !try)
func xaAirM4bVerifiedCmodElf(cmod any, prof any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	noInl := xaAirM4bNoInlineP(cmod, prof)
	inlineP := alAnd(
		xaCmodO2P(cmod),
		func() any {
			return ((!alTruthy(xaCmodSandboxP(cmod))) && (noInl == nil))
		},
	)
	plan := func() any { if alTruthy(inlineP) { return xaAirM4bInlinePlan(cmod) }; return map[any]any{} }()
	if (alLen(plan) > 0) {
		pk := xaAirM4bO2InlinePick(cmod, plan, topFn)
		return xaAirM4bFinishHmodIr(
			nth(0, pk),
			topFn,
			nil,
			nil,
			true,
			xaAirMkMod("module", nth(2, pk), nth(1, pk), []any{"target-independent"}),
			true,
		)
	} else {
		lr := xaAirLLowerModCmodOpts(cmod, topFn, []any{"module", true, nil})
		hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
		return xaAirM4bFinishHmodIr(cmod, topFn, prof, inlineP, noInl, hmod, true)
	}
}

// Overlapped back half of `xa-compile-air-m4b-elf-full-prof`: the pure validating type check (the `-O2` declared-type
// precheck when it applies, else the final pass's generic checker) is deferred into the parallel codegen wave as one
// more task. Every path runs a pending check before returning, and deferring changes no module, so a returned ELF is
// byte-identical to the canonical one; on any raise the caller falls back to the canonical pipeline.
// !caps: (!jit !try)
func xaAirM4bOverlapElf(mod1c any, mres0 any, o2 any, prof any) any {
	chk0 := func() any { if (alTruthy(o2) && alTruthy(xaO2PrecheckAppliesP(mod1c))) { return []any{alSym("o2pre"), mod1c, mres0} }; return nil }()
	tl := xaAirPrepCmodTail(mod1c, mres0, o2, (!(chk0 == nil)), (chk0 == nil))
	chk := func() any { if (chk0 == nil) { return alTail(tl) }; return chk0 }()
	return xaCompileAirM4bCmodElfChk(alHead(tl), prof, chk)
}

// Test whether a lowercased symbol name is one of the four JIT/sandbox builtins requiring the full runtime.
func xaAirM4bJitBiNameP(nm any) any {
	return (alEqual(nm, "xa-jit-call") ||
		alEqual(nm, "xa-jit-sandbox") ||
		alEqual(nm, "xa-jit-sandbox-stats") ||
		alEqual(nm, "xa-jit-sandbox-isolated"))
}

// Check whether any symbol inside an S-expression binder/pattern tree matches a JIT builtin name.
func xaAirM4bSexpHasJitBiP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			if alTruthy(xaAirM4bJitBiNameP(alStr(x))) {
				return true
			} else {
				return xaAirM4bSexpHasJitBiP(rem)
			}
		} else if pairp(x) {
			return xaAirM4bSexpHasJitBiP(alCons(alHead(x), alCons(alTail(x), rem)))
		} else {
			return xaAirM4bSexpHasJitBiP(rem)
		}
	}
}

// Push each element of a proper or dotted expression list onto the scan worklist `stk`.
func xaAirM4bPushElems(xs any, stk any) any {
	if pairp(xs) {
		return xaAirM4bPushElems(alTail(xs), alCons(alHead(xs), stk))
	} else {
		return stk
	}
}

// Check whether any binder LHS in a `let`/`let*`/`par-let` binding list shadows a JIT builtin name, pushing RHS expressions onto `stk`.
func xaAirM4bScanLetBnds(bnds any, stk any) any {
	if (pairp(bnds) == nil) {
		return alCons(nil, stk)
	} else if pairp(alHead(bnds)) {
		b := alHead(bnds)
		if alTruthy(xaAirM4bSexpHasJitBiP([]any{alHead(b)})) {
			return alCons(true, nil)
		} else {
			return xaAirM4bScanLetBnds(alTail(bnds), xaAirM4bPushElems(alTail(b), stk))
		}
	} else {
		return xaAirM4bScanLetBnds(alTail(bnds), stk)
	}
}

// Check whether any `match` arm pattern shadows a JIT builtin name, pushing arm body expressions onto `stk`.
func xaAirM4bScanMatchArms(arms any, stk any) any {
	if (pairp(arms) == nil) {
		return alCons(nil, stk)
	} else if pairp(alHead(arms)) {
		arm := alHead(arms)
		if alTruthy(xaAirM4bSexpHasJitBiP([]any{alHead(arm)})) {
			return alCons(true, nil)
		} else {
			return xaAirM4bScanMatchArms(alTail(arms), xaAirM4bPushElems(alTail(arm), stk))
		}
	} else {
		return xaAirM4bScanMatchArms(alTail(arms), stk)
	}
}

// Push test and body expressions of every `cond` clause onto `stk` without treating clauses as call forms.
func xaAirM4bPushCondCls(cls any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else if pairp(alHead(cls)) {
		return xaAirM4bPushCondCls(alTail(cls), xaAirM4bPushElems(alHead(cls), stk))
	} else {
		return xaAirM4bPushCondCls(alTail(cls), stk)
	}
}

// Push body expressions of every `case` clause onto `stk`, skipping quoted datum key heads.
func xaAirM4bPushCaseCls(cls any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else if pairp(alHead(cls)) {
		return xaAirM4bPushCaseCls(alTail(cls), xaAirM4bPushElems(alTail(alHead(cls)), stk))
	} else {
		return xaAirM4bPushCaseCls(alTail(cls), stk)
	}
}

// Scan an unquoted expression worklist for unshadowed `(xa-jit-call ...)` / `(xa-jit-sandbox* ...)` calls.
func xaAirM4bExprJitScan(stk any, found any) any {
	if (stk == nil) {
		return found
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (!pairp(x)) {
			return xaAirM4bExprJitScan(rem, found)
		} else {
			hd := alHead(x)
			tl := alTail(x)
			if (!symbolp(hd)) {
				return xaAirM4bExprJitScan(alCons(hd, xaAirM4bPushElems(tl, rem)), found)
			} else if alEq(hd, alSym("quote")) {
				return xaAirM4bExprJitScan(rem, found)
			} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("let*")) || alEq(hd, alSym("par-let"))) && pairp(tl)) {
				br := xaAirM4bScanLetBnds(alHead(tl), xaAirM4bPushElems(alTail(tl), rem))
				if alTruthy(alHead(br)) {
					return nil
				} else {
					return xaAirM4bExprJitScan(alTail(br), found)
				}
			} else if ((alEq(hd, alSym("lambda")) || alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) &&
				pairp(tl)) {
				if alTruthy(xaAirM4bSexpHasJitBiP([]any{alHead(tl)})) {
					return nil
				} else {
					return xaAirM4bExprJitScan(xaAirM4bPushElems(alTail(tl), rem), found)
				}
			} else if (alEq(hd, alSym("match")) && pairp(tl)) {
				mr := xaAirM4bScanMatchArms(alTail(tl), alCons(alHead(tl), rem))
				if alTruthy(alHead(mr)) {
					return nil
				} else {
					return xaAirM4bExprJitScan(alTail(mr), found)
				}
			} else if alEq(hd, alSym("cond")) {
				return xaAirM4bExprJitScan(xaAirM4bPushCondCls(tl, rem), found)
			} else if (alEq(hd, alSym("case")) && pairp(tl)) {
				return xaAirM4bExprJitScan(xaAirM4bPushCaseCls(alTail(tl), alCons(alHead(tl), rem)), found)
			} else {
				hn := alStr(hd)
				if alEqual(hn, "__xa_vec_lit") {
					return xaAirM4bExprJitScan(rem, found)
				} else if ((!(alEqual(hn, "xa-jit-call"))) && alTruthy(xaAirM4bJitBiNameP(hn))) {
					return xaAirM4bExprJitScan(xaAirM4bPushElems(tl, rem), true)
				} else {
					return xaAirM4bExprJitScan(xaAirM4bPushElems(tl, rem), found)
				}
			}
		}
	}
}

// Scan reachable module functions for any unshadowed call to a JIT builtin so full RT linking can overlap user codegen.
func xaAirM4bDefunsJitCallP(names any, funs any) any {
	if (names == nil) {
		return nil
	} else {
		frec := alTail(xaSbGet(alHead(names), funs))
		pnames := xaParamNamesList(nth(2, frec), nil)
		if ((!alTruthy(xaAirM4bSexpHasJitBiP(pnames))) && alTruthy(xaAirM4bExprJitScan(nth(3, frec), nil))) {
			return true
		} else {
			return xaAirM4bDefunsJitCallP(alTail(names), funs)
		}
	}
}

// Conservative zero-false-positive pre-JIT check on `cmod0`: true if a JIT host entrypoint is defined or an unshadowed JIT builtin call exists.
func xaAirM4bPreJitP(cmod0 any) any {
	funs0 := xaCmodXcmfuns(cmod0)
	if ((!(xaSbGet("xa-jit-compile", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-compile-sandbox", funs0) == nil)) ||
		(!(xaSbGet("xa_jit_compile", funs0) == nil)) ||
		(!(xaSbGet("xa_jit_compile_sandbox", funs0) == nil))) {
		return true
	} else if ((!(xaSbGet("xa-jit-call", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-sandbox", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-sandbox-stats", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-sandbox-isolated", funs0) == nil))) {
		return nil
	} else if alTruthy(xaAirM4bExprJitScan(xaCmodXcmtops(cmod0), nil)) {
		return true
	} else {
		return xaAirM4bDefunsJitCallP(xaCmodXcmfunord(cmod0), funs0)
	}
}

// Check whether an AIR operand list contains an `imm-sym` referencing any JIT/sandbox runtime routine or closure.
func xaAirM4bOpsJitP(ops any) any {
	if (ops == nil) {
		return nil
	} else {
		o := alHead(ops)
		if (pairp(o) &&
			alEq(alHead(o), alSym("imm-sym")) &&
			alTruthy(xaAirM4bFullRuntimeRefP(alStr(nth(1, o))))) {
			return true
		} else {
			return xaAirM4bOpsJitP(alTail(ops))
		}
	}
}

// Check whether any instruction in a block instruction vector references a JIT runtime symbol.
func xaAirM4bInstsJitP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirM4bOpsJitP(xaAirInstArgs(alAt(insts, i)))) {
		return true
	} else {
		return xaAirM4bInstsJitP(insts, alWrap((i + 1)), n)
	}
}

// Check whether any block of a lowered AIR function references a JIT runtime symbol.
func xaAirM4bBlksJitP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		b := alAt(blks, i)
		ins := xaAirBlkInsts(b)
		if (alTruthy(xaAirM4bInstsJitP(ins, 0, alLen(ins))) ||
			alTruthy(xaAirM4bOpsJitP(xaAirTermArgs(xaAirBlkTerm(b))))) {
			return true
		} else {
			return xaAirM4bBlksJitP(blks, alWrap((i + 1)), n)
		}
	}
}

// Exact JIT-requirement check over already-lowered AIR-H functions (exits on first JIT reference).
func xaAirM4bHfuncsJitP(fns any) any {
	if (fns == nil) {
		return nil
	} else {
		fn := alHead(fns)
		blks := xaAirFnBlocks(fn)
		if (alTruthy(xaAirRtJitFnNameP(xaAirFnName(fn))) ||
			alTruthy(xaAirM4bBlksJitP(blks, 0, alLen(blks)))) {
			return true
		} else {
			return xaAirM4bHfuncsJitP(alTail(fns))
		}
	}
}

// Parallel fused worker compiling a slice of already-lowered AIR-H functions (H-opt -> H2L -> L-opt -> BE -> stream).
func xaAirM4bParFusedHfuncChunk(task any) any {
	baseId := nth(0, task)
	chunkHfuncs := nth(1, task)
	cmodw := nth(2, task)
	dataKinds := nth(3, task)
	flmIn := nth(4, task)
	fnLblMap := func() any { if ((!(flmIn == nil)) && alHas(flmIn, alSym("xa-fpx-preconditions"))) { return flmIn }; return xaBeX64FpxLabelMap(flmIn) }()
	dataMap := nth(5, task)
	topFn := nth(6, task)
	wopts := nth(7, task)
	initJitP := nth(0, wopts)
	prof := nth(1, wopts)
	wt2 := alTail(alTail(wopts))
	hoistBclo := func() any { if pairp(wt2) { return alHead(wt2) }; return nil }()
	hoistTgt := func() any { if (pairp(wt2) && pairp(alTail(wt2))) { return alHead(alTail(wt2)) }; return nil }()
	kdCtx := func() any { if (pairp(wt2) && pairp(alTail(wt2)) && pairp(alTail(alTail(wt2)))) { return alHead(alTail(alTail(wt2))) }; return nil }()
	m0 := xaCmodUpd(
		cmodw,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
		_dbg,
		xaDwsDbgWorker(xaCmodXcmdbg(cmodw), baseId),
	)
	bcloTbl := func() any {
		if alTruthy(initJitP) {
			return map[any]any{}
		} else if (!(hoistBclo == nil)) {
			return hoistBclo
		} else {
			return xaAirRtBcloTable()
		}
	}()
	target := func() any { if (hoistTgt == nil) { return xaAirRaTargetX64() }; return hoistTgt }()
	pctx := func() any { if (prof == nil) { return nil }; return alCons(xaCmodXcmfuns(m0), topFn) }()
	res := xaAirM4bParFusedChunkLoop(
		chunkHfuncs,
		dataKinds,
		fnLblMap,
		dataMap,
		bcloTbl,
		m0,
		xaStreamNew(0, nil),
		nil,
		target,
		initJitP,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		pctx,
		kdCtx,
	)
	mf := nth(0, res)
	csst := nth(1, res)
	sdefs := nth(2, res)
	jit0 := nth(3, res)
	bseen0 := nth(4, res)
	bacc0 := nth(5, res)
	rtRefs := nth(6, res)
	mfd := xaCmodXcmdata(mf)
	mfq := xaCmodXcmquos(mf)
	b2 := func() any { if (alTruthy(jit0) || (mfd == nil)) { return alCons(bseen0, bacc0) }; return xaAirRtScanSexpBclos(mfd, bcloTbl, bseen0, bacc0) }()
	b3 := func() any { if (alTruthy(jit0) || (mfq == nil)) { return b2 }; return xaAirRtScanSexpBclos(mfq, bcloTbl, alHead(b2), alTail(b2)) }()
	bclos := func() any { if alTruthy(jit0) { return nil }; return reverse(alTail(b3)) }()
	jitF := alOr(jit0, func() any { return xaAirM4bAnyFullRuntimeRefP(bclos) })
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	pchunk := []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		sdefs,
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		mfq,
		mfd,
		xaCmodXcmdbg(mf),
	}
	return []any{pchunk, jitF, bclos, func() any { if alTruthy(jitF) { return nil }; return rtRefs }()}
}

// Single-worker full-JIT RT compiler running inside the unified `pmap-vec` wave: loads raw RT forms, pre-interns
// RT data, parses the template table, links all routines (with live fallback), packs bytes, and builds JIT sym candidates.
func xaCompRtParFullWorker(task any) any {
	baseId := nth(0, task)
	mod1b := nth(1, task)
	rtFast := xaCompRtFullFast()
	rtData := nth(0, rtFast)
	rtRforms := nth(1, rtFast)
	rtFnLblMap := nth(3, rtFast)
	m0a := xaCmodUpd(
		mod1b,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
	)
	m0 := xaAirPreinternDataLoop(rtData, m0a)
	tmpl := xaCompTmplIndex(xaAirM4bTmplTexts())
	starts := xaCompRtTmplStarts(rtRforms, tmpl, m0, nil)
	res := func() any {
		if (!(starts == nil)) {
			return xaCompRtTmplChunkLoop(starts, xaCmodXcmid(m0), m0, 0, nil, nil, nil, nil, tmpl)
		} else {
			fullForms := xaAirRtFullMergedForms()
			sigs := xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs())
			fullLblMap := xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, map[any]any{}))
			rtDm := xaBeX64BuildDataMapLoop(rtData, map[any]any{})
			target := xaAirRaTargetX64()
			return xaAirParRtLowerCompileLoop(
				rtRforms,
				"x86-64",
				sigs,
				nil,
				fullLblMap,
				rtDm,
				m0,
				xaStreamNew(0, nil),
				nil,
				target,
				nil,
				tmpl,
			)
		}
	}()
	mf := nth(0, res)
	csst := nth(1, res)
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	return []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		nth(2, res),
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
		xaAirRtJitSymsX64(rtFnLblMap, xaBeX64FpxUserTable()),
	}
}

// Unified single-wave worker dispatching user def chunks, user AIR-H chunks, the full RT worker, and a deferred
// frontend type check (`tychk`, see `xa-air-run-deferred-chk`) in one `pmap-vec`.
func xaAirM4bUnifiedWorker(task any) any {
	tag := alHead(task)
	if alEq(tag, alSym("tychk")) {
		return xaAirRunDeferredChk(alTail(task))
	} else if alEq(tag, alSym("rt-full")) {
		return xaCompRtParFullWorker(alTail(task))
	} else if alEq(tag, alSym("rt")) {
		return xaCompRtParTmplChunk(alTail(task))
	} else if alEq(tag, alSym("hfn")) {
		return alHead(xaAirM4bParFusedHfuncChunk(alTail(task)))
	} else {
		return alHead(xaAirM4bParFusedChunk(alTail(task)))
	}
}

// Pack LPT def chunks into a list of `xa-air-m4b-par-fused-chunk` tasks (tagged with `tag` when non-nil).
func xaAirM4bMkDefTasks(chunks any, k any, id0 any, cmodw any, fnSigs any, fnLblMap0 any, topFn any, wopts any, tag any, acc any) any {
	if (chunks == nil) {
		return reverse(acc)
	} else {
		raw := []any{
			k,
			(id0 + ((k + 1) * 10000000)),
			((k + 1) * 1000000),
			alHead(chunks),
			cmodw,
			fnSigs,
			fnLblMap0,
			topFn,
			wopts,
		}
		item := func() any { if (tag == nil) { return raw }; return alCons(tag, raw) }()
		return xaAirM4bMkDefTasks(
			alTail(chunks),
			alWrap((k + 1)),
			id0,
			cmodw,
			fnSigs,
			fnLblMap0,
			topFn,
			wopts,
			tag,
			alCons(item, acc),
		)
	}
}

// Pack LPT AIR-H function chunks into a list of `xa-air-m4b-par-fused-hfunc-chunk` tasks (tagged with `tag` when non-nil).
func xaAirM4bMkHfnTasks(chunks any, k any, id0 any, cmodw any, dataKinds any, fnLblMap any, dataMap any, topFn any, wopts any, tag any, acc any) any {
	if (chunks == nil) {
		return reverse(acc)
	} else {
		raw := []any{
			(id0 + ((k + 1) * 10000000)),
			alHead(chunks),
			cmodw,
			dataKinds,
			fnLblMap,
			dataMap,
			topFn,
			wopts,
		}
		item := func() any { if (tag == nil) { return raw }; return alCons(tag, raw) }()
		return xaAirM4bMkHfnTasks(
			alTail(chunks),
			alWrap((k + 1)),
			id0,
			cmodw,
			dataKinds,
			fnLblMap,
			dataMap,
			topFn,
			wopts,
			tag,
			alCons(item, acc),
		)
	}
}

// `pmap-vec` worker for a non-JIT fused wave: `(tychk . chk)` runs a deferred type check, `(rtprep . task)` the runtime
// preparation (`xa-air-m4b-rt-prep`), and `(hfn . task)` and `(def . task)` return the complete fused AIR-H / def chunk
// results.
func xaAirM4bChkWaveWorker(task any) any {
	tag := alHead(task)
	if alEq(tag, alSym("tychk")) {
		return xaAirRunDeferredChk(alTail(task))
	} else if alEq(tag, alSym("rtprep")) {
		return xaAirM4bRtPrep(alTail(task))
	} else if alEq(tag, alSym("hfn")) {
		return xaAirM4bParFusedHfuncChunk(alTail(task))
	} else {
		return xaAirM4bParFusedChunk(alTail(task))
	}
}

// Runtime work a shaken static M4b compile needs from no user runtime reference, run as one more task of the fused user
// wave (a worker that finished its chunks takes it while the slowest chunk finishes) instead of on the critical path
// after the wave: the trampoline stream at the static code offset, the parsed non-PAL portable data records with their
// builtin closures, the builtin closures of a module's data and quotes and of AIR data, the template index and the
// template reachability closure of the roots every static ELF keeps (nil without complete templates). Transferring
// them back costs the main thread far less than building them. `task` is (cmodp-or-nil ir-data-or-nil cli-main-p o2-p).
// Returns #(trampoline-sst data-items cmod-bclos data-bclos visited index cli-main-p compact-p).
func xaAirM4bRtPrep(task any) any {
	return xaAirM4bRtPrepIndex(task, xaCompTmplIndex(xaAirM4bTmplTexts()))
}

// `xa-air-m4b-rt-prep` over a given template index (the template generator checks freshly built tables with it).
func xaAirM4bRtPrepIndex(task any, index any) any {
	cmodp := nth(0, task)
	md := nth(1, task)
	cliMainP := nth(2, task)
	bcloTbl := xaAirRtBcloTable()
	pal := xaAirRtPalData()
	compactP := true
	prepAlts := alCons(alCons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"), xaAirRtStandaloneJitAlts())
	li := xaAirM4bTmplStandaloneLinkInfoAlts(index, prepAlts)
	return []any{
		xaStreamAddIr(xaAirM4bTrampolineIrOpts(cliMainP), 4194304, xaStreamNew(xaElfCodeOff(), nil)),
		xaAirRtStaticDataItems(xaAirRtFullDataFormsPal(pal), xaAirM4bStaticPalLabels(pal), bcloTbl, nil),
		func() any { if (cmodp == nil) { return nil }; return xaAirRtCollectBcloRefs(nil, cmodp) }(),
		func() any { if (md == nil) { return nil }; return reverse(alTail(xaAirRtScanSexpBclos(md, bcloTbl, map[any]any{}, nil))) }(),
		func() any {
			if (li == nil) {
				return nil
			} else {
				return xaAirM4bTmplReach(
					xaAirM4bTmplErrRoots(alHead(li), xaRevPrepend(xaAirRtShakeCoreRoots(), xaAirM4bStaticRtRoots())),
					map[any]any{},
					nth(2, li),
					alHead(alTail(li)),
					bcloTbl,
					index,
				)
			}
		}(),
		index,
		cliMainP,
		compactP,
	}
}

// The PAL-only data labels a static x86-64 ELF drops unconditionally (keeping `rt_d_ffi_*` gated by `rt_ffi_trap_msg`).
func xaAirM4bStaticPalLabels(pal any) any {
	if alTruthy(xaAirRtStaticTargetP("x86-64")) {
		return xaAirRtPalNonffiLabelSet(pal, map[any]any{})
	} else {
		return map[any]any{}
	}
}

// Collect `v[i..k)` into a fresh vector, walking `k` down (used to drop the deferred-check slot from wave results).
func xaAirVecFromLoop(v any, i any, k any, acc any) any {
	if (k <= i) {
		return xaAirListToVec(acc)
	} else {
		return xaAirVecFromLoop(v, i, alWrap((k - 1)), alCons(alAt(v, alWrap((k - 1))), acc))
	}
}

// Scan a `cmod`'s data and quote lists for builtin-closure references using a pre-built `bclo-tbl`.
// local
func xaAirM4bCmodBclosTbl(cmod any, bcloTbl any) any {
	d := xaCmodXcmdata(cmod)
	q := xaCmodXcmquos(cmod)
	if ((d == nil) && (q == nil)) {
		return nil
	} else {
		r0 := func() any { if (d == nil) { return alCons(map[any]any{}, nil) }; return xaAirRtScanSexpBclos(d, bcloTbl, map[any]any{}, nil) }()
		r1 := func() any { if (q == nil) { return r0 }; return xaAirRtScanSexpBclos(q, bcloTbl, alHead(r0), alTail(r0)) }()
		return reverse(alTail(r1))
	}
}

// Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus optional runtime preparation task `prep`
// and deferred type check `chk`. When `prep` is nil, no heavy runtime index or data graph crosses the worker
// transfer buffer (`rt_w2p_xfer_pack_opt`), and an unchecked wave dispatches `pmap-vec` directly without tagging.
// Returns (chunk-results . preparation).
func xaAirM4bPmapFused(tasks any, tag any, chk any, prep any) any {
	n := alLen(tasks)
	if ((prep == nil) && (chk == nil)) {
		return alCons(pmapVec(
			func() any { if alEq(tag, alSym("hfn")) { return xaAirM4bParFusedHfuncChunk }; return xaAirM4bParFusedChunk }(),
			tasks,
		), nil)
	} else if (prep == nil) {
		rv := pmapVec(
			xaAirM4bChkWaveWorker,
			xaAirListToVec(xaAirM4bTagTasksLoop(tasks, tag, alWrap((n - 1)), []any{alCons(alSym("tychk"), chk)})),
		)
		return alCons(xaAirVecFromLoop(rv, 0, n, nil), nil)
	} else {
		tail := alCons(alCons(alSym("rtprep"), prep), func() any { if (chk == nil) { return nil }; return []any{alCons(alSym("tychk"), chk)} }())
		rv := pmapVec(
			xaAirM4bChkWaveWorker,
			xaAirListToVec(xaAirM4bTagTasksLoop(tasks, tag, alWrap((n - 1)), tail)),
		)
		return alCons(xaAirVecFromLoop(rv, 0, n, nil), alAt(rv, n))
	}
}

// Tag every task of `tasks[0..i]` with `tag`, preserving order.
func xaAirM4bTagTasksLoop(tasks any, tag any, i any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaAirM4bTagTasksLoop(tasks, tag, alWrap((i - 1)), alCons(alCons(tag, alAt(tasks, i)), acc))
	}
}

// Execute User chunks, optional Top chunk, and the single full RT worker in ONE `pmap-vec` wave for full-JIT builds,
// hiding all RT loading, template indexing, and linking completely behind user codegen, then emit the deterministic ELF64.
// A pending deferred type check `chk` rides the same wave as its last task (see `xa-air-m4b-pmap-fused`).
func xaAirM4bFinishUnifiedJit(cmodp any, topFn any, userTasks any, topTask any, kUser any, idBase any, chk any) any {
	hasTop := (!(topTask == nil))
	rtOff := func() any { if alTruthy(hasTop) { return alWrap((kUser + 1)) }; return kUser }()
	cmodwRt := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
	idRt := (idBase + ((rtOff + 3) * 10000000))
	rtTask := alCons(alSym("rt-full"), []any{idRt, cmodwRt})
	tailTasks := func() any { if alTruthy(hasTop) { return []any{topTask, rtTask} }; return []any{rtTask} }()
	allList := xaAppendFast(userTasks, tailTasks)
	resVec := func() any {
		if (chk == nil) {
			return pmapVec(xaAirM4bUnifiedWorker, xaAirListToVec(allList))
		} else {
			rv := pmapVec(
				xaAirM4bUnifiedWorker,
				xaAirListToVec(xaAppendFast(allList, []any{alCons(alSym("tychk"), chk)})),
			)
			return xaAirVecFromLoop(rv, 0, alWrap((alLen(rv) - 1)), nil)
		}
	}()
	jitNoteP := xaAirM4bJitNoteP(true, cmodp)
	sst0 := xaStreamNew(
		func() any { if alTruthy(jitNoteP) { return xaElfAirJitCodeOff() }; return xaElfCodeOff() }(),
		nil,
	)
	sst1a := xaStreamAddIr(xaAirM4bTrampolineIr(), 4194304, sst0)
	sst1 := xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304, sst1a)
	rpos0 := alHead(sst1)
	rpad0 := xaAlign16Pad(rpos0)
	rpr := xaParMergeChunksRange(
		resVec,
		rtOff,
		alWrap((rtOff + 1)),
		cmodp,
		4194304,
		alWrap((rpos0 + rpad0)),
		nth(1, sst1),
		xaPushNops(rpad0, nth(2, sst1)),
		xaCmodXcmcold(cmodp),
		xaCmodXcmsyms(cmodp),
		xaCmodXcmsymord(cmodp),
		xaCmodXcmstrs(cmodp),
		xaCmodXcmstrord(cmodp),
		xaCmodXcmbigs(cmodp),
		xaCmodXcmbigord(cmodp),
		xaCmodXcmquos(cmodp),
		xaCmodXcmdata(cmodp),
		true,
	)
	cmod0d := alHead(rpr)
	sst2 := alTail(rpr)
	rtJitCands := nth(11, alAt(resVec, rtOff))
	bcloRefs := mapKeys(xaAirRtBcloTable())
	rtData0 := xaAirM4bRtDataOpts(bcloRefs, nil)
	defLbls := xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1, sst2)))
	jitSyms := xaAirRtFilterDefinedSyms(rtJitCands, defLbls, nil)
	upos0 := alHead(sst2)
	upad0 := xaAlign16Pad(upos0)
	fpr := xaParMergeChunksRange(
		resVec,
		0,
		kUser,
		cmod0d,
		4194304,
		alWrap((upos0 + upad0)),
		nth(1, sst2),
		xaPushNops(upad0, nth(2, sst2)),
		xaCmodXcmcold(cmod0d),
		xaCmodXcmsyms(cmod0d),
		xaCmodXcmsymord(cmod0d),
		xaCmodXcmstrs(cmod0d),
		xaCmodXcmstrord(cmod0d),
		xaCmodXcmbigs(cmod0d),
		xaCmodXcmbigord(cmod0d),
		xaCmodXcmquos(cmod0d),
		xaCmodXcmdata(cmod0d),
		true,
	)
	topCres := func() any { if alTruthy(hasTop) { return alAt(resVec, kUser) }; return nil }()
	cmod1a := xaCmodUpd(alHead(fpr), _code, nil)
	cmod1b := func() any { if (topCres == nil) { return cmod1a }; return xaAirMergeChunkCmod(topCres, cmod1a) }()
	cmod1 := xaCmodUpd(cmod1b, _id, (idBase + ((rtOff + 5) * 10000000)))
	sst3 := alTail(fpr)
	iq := xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3)
	ipr := alHead(iq)
	modf := alHead(ipr)
	sstf0 := alTail(ipr)
	sstf := func() any { if (topCres == nil) { return sstf0 }; return xaAirAppendChunkCode(topCres, 4194304, sstf0) }()
	rtdata := xaAirM4bRtDataOpts(bcloRefs, jitSyms)
	udata := xaAirM4bUserDataQs(modf, alTail(iq))
	return xaDwarfFinishElf(
		modf,
		sstf,
		rtdata,
		udata,
		func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
	)
}

// Compile already-lowered AIR-H functions in a parallel fused pipeline (LPT chunks + single-wave RT overlap when JIT),
// running a pending deferred type check `chk` inside the codegen wave.
func xaAirM4bFinishHmodPar(cmod0 any, topFn any, prof any, hfuncs any, modData any, chk any) any {
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	wcr := xaAirWproofCertifyFnsOpt(hfuncs, xaAirH2lBuildDataKinds(modData, map[any]any{}))
	dataKinds := alTail(wcr)
	kdCtx := xaAirOptKdCollectSeeds(alHead(wcr), modData)
	ptw := func() any { if (prof == nil) { return xaAirPwfPtwParPrep(alHead(wcr), dataKinds, modData, fnLblMap0) }; return []any{alHead(wcr), nil, nil} }()
	regFns := func() any { if (nth(2, ptw) == nil) { return hfuncs }; return xaAppendFast(hfuncs, nth(2, ptw)) }()
	fnLblMap1 := xaAirRegLiftedLamsLoop(regFns, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(regFns, fnLblMap1, topFn, cmod0)
	fnLblMap := xaBeX64FpxLabelMap(fnLblMap1)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	cmodp := xaAirPreinternDataLoop(modData, cmod0b)
	fSp := xaAirSplitTopFn(nth(0, ptw), topFn, xaCmodXcmfuns(cmodp), nil, nil)
	lSp := func() any { if (nth(1, ptw) == nil) { return alCons(nil, nil) }; return xaAirSplitTopFn(nth(1, ptw), topFn, xaCmodXcmfuns(cmodp), nil, nil) }()
	uHfns := func() any { if (alHead(lSp) == nil) { return alHead(fSp) }; return xaAppendFast(alHead(fSp), xaAirPwfPtwTag(alHead(lSp), nil)) }()
	topHfns := func() any { if (alTail(lSp) == nil) { return alTail(fSp) }; return xaAppendFast(alTail(fSp), xaAirPwfPtwTag(alTail(lSp), nil)) }()
	hjit := xaAirM4bHfuncsJitP(hfuncs)
	bcloTbl := func() any { if alTruthy(hjit) { return nil }; return xaAirRtBcloTable() }()
	cmodBclos0 := func() any { if alTruthy(hjit) { return nil }; return xaAirM4bCmodBclosTbl(cmodp, bcloTbl) }()
	preJitP := alOr(hjit, func() any { return xaAirM4bAnyFullRuntimeRefP(cmodBclos0) })
	cmodw := xaAirM4bWorkerCmod(cmodp, prof)
	id0 := xaCmodXcmid(cmodp)
	nU := xaListLen(uHfns)
	nchunks := xaAirChooseNchunks(nU, preJitP)
	uWeighted := func() any { if alTruthy(xaSbHasP(xaAirWproofTblKey(), dataKinds)) { return xaAirWeightHfnsLoop(uHfns, nil) }; return xaAirWeightHfnsOrigLoop(uHfns, xaAirHfnWeightMap(hfuncs, map[any]any{}), nil) }()
	uChunks := xaAirLptPartition(uWeighted, nchunks)
	kUser := xaListLen(uChunks)
	target := xaAirRaTargetX64()
	wopts := []any{preJitP, prof, bcloTbl, target, kdCtx}
	if alTruthy(preJitP) {
		uTasks := xaAirM4bMkHfnTasks(
			uChunks,
			0,
			id0,
			cmodw,
			dataKinds,
			fnLblMap,
			dataMap,
			topFn,
			wopts,
			alSym("hfn"),
			nil,
		)
		topTask := func() any {
			if (topHfns == nil) {
				return nil
			} else {
				return alCons(alSym("hfn"), []any{
					(id0 + ((kUser + 1) * 10000000)),
					topHfns,
					cmodw,
					dataKinds,
					fnLblMap,
					dataMap,
					topFn,
					wopts,
				})
			}
		}()
		return xaAirM4bFinishUnifiedJit(cmodp, topFn, uTasks, topTask, kUser, id0, chk)
	} else {
		uTasks := xaAirM4bMkHfnTasks(uChunks, 0, id0, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts, nil, nil)
		hasTop := (!(topHfns == nil))
		allTasks := xaAirListToVec(
			func() any {
				if alTruthy(hasTop) {
					return xaAppendFast(
						uTasks,
						[]any{
							[]any{
								(id0 + ((kUser + 1) * 10000000)),
								topHfns,
								cmodw,
								dataKinds,
								fnLblMap,
								dataMap,
								topFn,
								wopts,
							},
						},
					)
				} else {
					return uTasks
				}
			}(),
		)
		wave := xaAirM4bPmapFused(allTasks, alSym("hfn"), chk, nil)
		rawVec := alHead(wave)
		topRaw := func() any { if alTruthy(hasTop) { return alAt(rawVec, kUser) }; return nil }()
		unp0 := xaAirM4bUnpackFusedLoop(
			rawVec,
			0,
			kUser,
			nil,
			preJitP,
			map[any]any{},
			nil,
			map[any]any{},
			nil,
			0,
		)
		unp := func() any {
			if (topRaw == nil) {
				return unp0
			} else {
				tUnp := xaAirM4bUnpackFusedLoop(
					[]any{topRaw},
					0,
					1,
					nil,
					nth(1, unp0),
					map[any]any{},
					nil,
					map[any]any{},
					nil,
					nth(4, unp0),
				)
				tj := nth(1, tUnp)
				tb := func() any { if alTruthy(tj) { return nil }; return xaAirM4bMergeBclos(nth(2, tUnp), nth(2, unp0)) }()
				tr := func() any { if alTruthy(tj) { return nil }; return xaAppendFast(nth(3, tUnp), nth(3, unp0)) }()
				return []any{nth(0, unp0), tj, tb, tr, nth(4, tUnp)}
			}
		}()
		userResVec := nth(0, unp)
		topCres := func() any { if (topRaw == nil) { return nil }; return nth(0, topRaw) }()
		jitChunks := nth(1, unp)
		chunkBclos := nth(2, unp)
		uRefs := nth(3, unp)
		qsRoots := xaAirM4bQsRoots(nth(4, unp))
		mdBclos := func() any { if (alTruthy(jitChunks) || (modData == nil)) { return nil }; return reverse(alTail(xaAirRtScanSexpBclos(modData, bcloTbl, map[any]any{}, nil))) }()
		cmodBclos := func() any { if alTruthy(jitChunks) { return nil }; return cmodBclos0 }()
		bcloRefs0 := func() any { if alTruthy(jitChunks) { return nil }; return xaAirM4bMergeBclos(chunkBclos, xaAirM4bMergeBclos(mdBclos, cmodBclos)) }()
		usesJitP := alOr(jitChunks, func() any { return xaAirM4bAnyFullRuntimeRefP(bcloRefs0) })
		jitNoteP := xaAirM4bJitNoteP(usesJitP, cmodp)
		cmodRt0 := xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3) * 10000000)))
		s2 := xaAirM4bStage2RtPrepTbl(
			uRefs,
			cmodRt0,
			usesJitP,
			bcloRefs0,
			qsRoots,
			jitNoteP,
			nil,
			true,
			bcloTbl,
		)
		cmod0d := nth(0, s2)
		sst2 := nth(1, s2)
		bcloRefs := nth(2, s2)
		jitSyms := nth(3, s2)
		pos0 := alHead(sst2)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst2))
		fpr := xaParMergeChunksOpts(
			userResVec,
			0,
			cmod0d,
			4194304,
			pos0a,
			nth(1, sst2),
			acc0a,
			xaCmodXcmcold(cmod0d),
			xaCmodXcmsyms(cmod0d),
			xaCmodXcmsymord(cmod0d),
			xaCmodXcmstrs(cmod0d),
			xaCmodXcmstrord(cmod0d),
			xaCmodXcmbigs(cmod0d),
			xaCmodXcmbigord(cmod0d),
			xaCmodXcmquos(cmod0d),
			xaCmodXcmdata(cmod0d),
			true,
		)
		cmod1a := xaCmodUpd(alHead(fpr), _code, nil)
		cmod1 := func() any { if (topCres == nil) { return cmod1a }; return xaAirMergeChunkCmod(topCres, cmod1a) }()
		sst3 := alTail(fpr)
		iq := xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3)
		ipr := alHead(iq)
		modf := alHead(ipr)
		sstf0 := alTail(ipr)
		sstf := func() any { if (topCres == nil) { return sstf0 }; return xaAirAppendChunkCode(topCres, 4194304, sstf0) }()
		bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl)) }()
		udata := xaAirM4bUserDataQs(modf, alTail(iq))
		rtdata := xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl)
		return xaDwarfFinishElf(
			modf,
			sstf,
			rtdata,
			udata,
			func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
		)
	}
}

// The candidates of `cands` the private screen picked (plan count >= 1).
// local
func xaAirM4bInlinePrivateCands(names any, cands any, plan any, acc any) any {
	if (names == nil) {
		return acc
	} else if (alGet(plan, alHead(names)) > 0) {
		return xaAirM4bInlinePrivateCands(
			alTail(names),
			cands,
			plan,
			alPut(acc, alHead(names), alGet(cands, alHead(names))),
		)
	} else {
		return xaAirM4bInlinePrivateCands(alTail(names), cands, plan, acc)
	}
}

// The private names (plan entry >= 0) among `names`: only those may be dropped once nothing references them.
// local
func xaAirM4bInlineShakeable(names any, plan any, acc any) any {
	if (names == nil) {
		return acc
	} else if (alGet(plan, alHead(names)) >= 0) {
		return xaAirM4bInlineShakeable(alTail(names), plan, alPut(acc, alHead(names), true))
	} else {
		return xaAirM4bInlineShakeable(alTail(names), plan, acc)
	}
}

// True when a block of `bs` from `i` on is a loop header.
// local
func xaAirM4bBlksLoopP(bs any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(alVecRef(bs, i)), "loop-header")) {
		return true
	} else {
		return xaAirM4bBlksLoopP(bs, alWrap((i + 1)), n)
	}
}

// AIR-H instruction count of `fn`, the thin budget's size measure (blocks cost nothing there: the straight-line blocks
// an inlined site leaves behind are merged or fall through after legalization).
// local
func xaAirM4bFnInsts(fn any) any {
	bs := xaAirFnBlocks(fn)
	return xaAirOptHInlineCountInstsBlks(bs, 0, alLen(bs), 0)
}

// Summed AIR-H instruction count of `fns`.
// local
func xaAirM4bFnsInsts(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		return xaAirM4bFnsInsts(alTail(fns), alWrap((acc + xaAirM4bFnInsts(alHead(fns)))))
	}
}

// One thin pass over `fns`: rewrite each function whose loop-carrying status equals `loops` with the thin callees `tc`,
// keeping a rewrite only while the summed instruction growth fits `room`. Returns `(fns room changed)`.
// local
func xaAirM4bThinPass(fns any, tc any, thin any, loops any, room any, changed any, acc any) any {
	if (fns == nil) {
		return []any{reverse(acc), room, changed}
	} else {
		fn := alHead(fns)
		bs := xaAirFnBlocks(fn)
		take := ((room > 0) && alEq(loops, xaAirM4bBlksLoopP(bs, 0, alLen(bs))))
		nf := func() any { if alTruthy(take) { return alHead(xaAirM4bInlineAirFns([]any{fn}, tc, thin, nil)) }; return fn }()
		d := func() any { if alEq(nf, fn) { return 0 }; return alWrap((xaAirM4bFnInsts(nf) - xaAirM4bFnInsts(fn))) }()
		ok := ((!(alEq(nf, fn))) && (d <= room))
		return xaAirM4bThinPass(
			alTail(fns),
			tc,
			thin,
			loops,
			func() any { if alTruthy(ok) { return alWrap((room - d)) }; return room }(),
			alOr(changed, func() any { return ok }),
			alCons(func() any { if alTruthy(ok) { return nf }; return fn }(), acc),
		)
	}
}

// Thin phase: inline the thin callees `tc` (thin set `thin`) outside cold blocks, loop-carrying functions first, while the
// summed AIR-H instruction growth stays within 6% of the module's instructions plus the runtime estimate (thin sites
// mostly fold away: each replaces a call, and with it the boxes of its `f64` arguments and result). Returns the
// rewritten functions, or nil when nothing changed.
// local
func xaAirM4bInlineThinPhase(fns any, tc any, thin any, rtEst any) any {
	if (alLen(tc) == 0) {
		return nil
	} else {
		room := alWrap(alDiv(alWrap((6 * alWrap((xaAirM4bFnsInsts(fns, 0) + rtEst)))), 100))
		p1 := xaAirM4bThinPass(fns, tc, thin, true, room, nil, nil)
		p2 := xaAirM4bThinPass(nth(0, p1), tc, thin, nil, nth(1, p1), nth(2, p1), nil)
		if alTruthy(nth(2, p2)) {
			return nth(0, p2)
		} else {
			return nil
		}
	}
}

// Rewrite `fns` with the private candidates `pc` (at most 3 sites per caller), drop the names of `shk` left
// unreferenced and run the generic AIR-H inliner. Returns `(cmod . fns)`.
// local
func xaAirM4bInlineApply(cmod any, fns any, pc any, shk any, kinds any) any {
	rw := func() any { if (alLen(pc) == 0) { return fns }; return xaAirM4bInlineAirFns(fns, pc, map[any]any{}, nil) }()
	shaken := xaAirM4bInlineShakeFns(
		rw,
		shk,
		xaAirM4bInlineLiveFns(rw, shk, map[any]any{}),
		map[any]any{},
		nil,
	)
	return alCons(xaCmodUpd(cmod, _funord, xaAirM4bInlineKeepOrd(xaCmodXcmfunord(cmod), alTail(shaken), nil)), xaAirOptHInlineM4bFns(alHead(shaken), kinds))
}

// Inline the candidates of `ct` `(cands . thin)` into `fns`: the budgeted thin phase first, then the private picks at
// their remaining sites under the original 1% guard measured from the thin result, so thin inlining never costs the
// private picks their place; private names left unreferenced are dropped. Returns `(cmod . fns)`.
// local
func xaAirM4bInlinePhases(cmod any, fns any, ct any, plan any, kinds any) any {
	cands := alHead(ct)
	thin := alTail(ct)
	rtEst := func() any { if alTruthy(xaAirM4bHfuncsJitP(fns)) { return 18000 }; return 6000 }()
	fnsT := xaAirM4bInlineThinPhase(
		fns,
		xaAirM4bInlineSubMap(mapKeys(cands), cands, thin, map[any]any{}),
		thin,
		rtEst,
	)
	thinOk := (!(fnsT == nil))
	fns1 := func() any { if alTruthy(thinOk) { return fnsT }; return fns }()
	pc := xaAirM4bInlinePrivateCands(mapKeys(cands), cands, plan, map[any]any{})
	tshk := func() any { if alTruthy(thinOk) { return xaAirM4bInlineShakeable(mapKeys(thin), plan, map[any]any{}) }; return map[any]any{} }()
	shk := xaAirM4bInlineShakeable(mapKeys(pc), plan, tshk)
	base := xaAirM4bCountFnsInsts(fns1, 0)
	r := func() any { if (alLen(pc) == 0) { return nil }; return xaAirM4bInlineApply(cmod, fns1, pc, shk, kinds) }()
	delta := func() any { if (r == nil) { return 0 }; return alWrap((xaAirM4bCountFnsInsts(alTail(r), 0) - base)) }()
	if ((!(r == nil)) && ((delta <= 0) || ((delta * 100) <= alWrap((base + rtEst))))) {
		return r
	} else if alTruthy(thinOk) {
		return xaAirM4bInlineApply(cmod, fnsT, map[any]any{}, tshk, kinds)
	} else {
		return alCons(cmod, xaAirOptHInlineM4bFns(fns, kinds))
	}
}

// Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
// (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
func xaAirM4bO2InlineSinglePass(cmod any, plan0 any, chk any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	pk := xaAirM4bO2InlinePick(cmod, plan0, topFn)
	finalCmod := nth(0, pk)
	finalFns := nth(1, pk)
	data := nth(2, pk)
	if (xaListLen(finalFns) >= 64) {
		return xaAirM4bFinishHmodPar(finalCmod, topFn, nil, finalFns, data, chk)
	} else {
		_c := xaAirRunDeferredChk(chk)
		return xaAirM4bFinishHmod(
			finalCmod,
			topFn,
			nil,
			nil,
			true,
			xaAirMkMod("module", data, finalFns, []any{"target-independent"}),
		)
	}
}

// Lower once and apply the `-O2` inline plan, returning `(cmod fns data)`; shared by the stock and checked builds so
// both inline identically. The plan gains the raw worker of each dual-entry candidate (xa-air-m4b-inline-plan-duals).
func xaAirM4bO2InlinePick(cmod any, plan0 any, topFn any) any {
	sr := xaAirLScanCmod(cmod, topFn, nil)
	sigs := func() any { if alTruthy(xaAirErrP(sr)) { return func() any { panic(alTail(sr)) }() }; return nth(0, alTail(sr)) }()
	plan := xaAirM4bInlinePlanDuals(mapKeys(plan0), sigs, plan0)
	defs := nth(1, alTail(sr))
	pureClo := xaAirLCmodPureCloP(cmod, true)
	hd := xaAirM4bLowerDefsPar(defs, sigs, topFn, pureClo)
	fns := xaAirLTagModLocals(alHead(hd), cmod, topFn, nil)
	data := alTail(hd)
	kinds := xaAirOptHInlineBuildDataKinds(data, map[any]any{})
	ct := xaAirM4bInlineFinalCands(
		xaAirM4bInlineAirCandidates(
			fns,
			plan,
			sigs,
			kinds,
			xaAirLBuildFnMap(fns, map[any]any{}),
			map[any]any{},
		),
		plan,
	)
	picked := func() any { if (alLen(alHead(ct)) == 0) { return alCons(cmod, xaAirOptHInlineM4bFns(fns, kinds)) }; return xaAirM4bInlinePhases(cmod, fns, ct, plan, kinds) }()
	return []any{alHead(picked), alTail(picked), data}
}

// Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
// it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
// Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElf(cmod any, prof any) any {
	return xaCompileAirM4bCmodElfChk(cmod, prof, nil)
}

// `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
// the parallel codegen wave, or before codegen on the sequential paths. A `--caps` build inlines like any other: the
// frontend has already checked the whole program against its grant, and every inlinee is capability-free
// (xa-air-m4b-inline-capfree-p); only the sandbox (whose step budget counts calls) keeps its calls.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElfChk(cmod any, prof any, chk any) any {
	enabled := alAnd(
		xaCmodO2P(cmod),
		func() any {
			return ((!alTruthy(xaCmodSandboxP(cmod))) && (!(alTruthy(xaAirM4bNoInlineP(cmod, prof)))))
		},
	)
	plan := func() any { if alTruthy(enabled) { return xaAirM4bInlinePlan(cmod) }; return map[any]any{} }()
	if (alLen(plan) > 0) {
		return xaAirM4bO2InlineSinglePass(cmod, plan, chk)
	} else {
		return xaCompileAirM4bCmodElfPlan(cmod, prof, chk)
	}
}

// Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
// pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen. Only the sandbox
// selects the sequential uninlined path; a `--caps` grant changes no code generation.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElfPlan(cmod0 any, prof any, chk any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	sb := xaCmodSandboxP(cmod0)
	noInl := xaAirM4bNoInlineP(cmod0, prof)
	inlineP := alAnd(xaCmodO2P(cmod0), func() any { return ((noInl == nil) && (sb == nil)) })
	wpP := alAnd(
		(sb == nil),
		func() any {
			return alAnd(
				(nF0 >= 64),
				func() any {
					return alOr(
						xaAirWproofModuleProposalsP(cmod0),
						func() any {
							return alAnd(
								xaCmodO2P(cmod0),
								func() any {
									return alAnd(
										(prof == nil),
										func() any {
											return alAnd((nF0 <= 2048), func() any { return xaAirPwfUtblPvecP(xaCmodUtbl(cmod0)) })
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
	parFusedP := ((sb == nil) && (nF0 >= 64) && (wpP == nil))
	if alTruthy(parFusedP) {
		sr := xaAirLScanCmod(cmod0, topFn, nil)
		fnLblMap0 := xaBeX64FpxLabelMap(xaAirAddScanDefLbls(sr, xaAirBuildFnLblMap(cmod0, topFn)))
		if alTruthy(xaAirErrP(sr)) {
			panic(alTail(sr))
		} else {
			fnSigs := nth(0, alTail(sr))
			dSp := xaAirSplitTopDefs(nth(1, alTail(sr)), topFn, nil, nil)
			defs := alHead(dSp)
			topDefs := alTail(dSp)
			preJitP := xaAirM4bPreJitP(cmod0)
			cmodp := xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0))
			cmodw := xaAirM4bWorkerCmod(cmodp, prof)
			id0 := xaCmodXcmid(cmodp)
			bcloTbl := func() any { if alTruthy(preJitP) { return nil }; return xaAirRtBcloTable() }()
			target := xaAirRaTargetX64()
			wopts := []any{preJitP, prof, inlineP, xaAirLCmodPureCloP(cmod0, true), bcloTbl, target}
			nchunks := xaAirChooseNchunks(xaListLen(defs), preJitP)
			uChunks := xaAirLptPartition(xaAirWeightDefsLoop(defs, nil), nchunks)
			kUser := xaListLen(uChunks)
			if alTruthy(preJitP) {
				uTasks := xaAirM4bMkDefTasks(uChunks, 0, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, alSym("def"), nil)
				topTask := func() any {
					if (topDefs == nil) {
						return nil
					} else {
						return alCons(alSym("def"), []any{
							kUser,
							(id0 + ((kUser + 1) * 10000000)),
							((kUser + 1) * 1000000),
							topDefs,
							cmodw,
							fnSigs,
							fnLblMap0,
							topFn,
							wopts,
						})
					}
				}()
				return xaAirM4bFinishUnifiedJit(cmodp, topFn, uTasks, topTask, kUser, id0, chk)
			} else {
				uTasks := xaAirM4bMkDefTasks(uChunks, 0, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, nil, nil)
				hasTop := (!(topDefs == nil))
				allTasks := xaAirListToVec(
					func() any {
						if alTruthy(hasTop) {
							return xaAppendFast(
								uTasks,
								[]any{
									[]any{
										kUser,
										(id0 + ((kUser + 1) * 10000000)),
										((kUser + 1) * 1000000),
										topDefs,
										cmodw,
										fnSigs,
										fnLblMap0,
										topFn,
										wopts,
									},
								},
							)
						} else {
							return uTasks
						}
					}(),
				)
				wave := xaAirM4bPmapFused(allTasks, alSym("def"), chk, nil)
				rawVec := alHead(wave)
				topRaw := func() any { if alTruthy(hasTop) { return alAt(rawVec, kUser) }; return nil }()
				unp0 := xaAirM4bUnpackFusedLoop(
					rawVec,
					0,
					kUser,
					nil,
					preJitP,
					map[any]any{},
					nil,
					map[any]any{},
					nil,
					0,
				)
				unp := func() any {
					if (topRaw == nil) {
						return unp0
					} else {
						tUnp := xaAirM4bUnpackFusedLoop(
							[]any{topRaw},
							0,
							1,
							nil,
							nth(1, unp0),
							map[any]any{},
							nil,
							map[any]any{},
							nil,
							nth(4, unp0),
						)
						tj := nth(1, tUnp)
						tb := func() any { if alTruthy(tj) { return nil }; return xaAirM4bMergeBclos(nth(2, tUnp), nth(2, unp0)) }()
						tr := func() any { if alTruthy(tj) { return nil }; return xaAppendFast(nth(3, tUnp), nth(3, unp0)) }()
						return []any{nth(0, unp0), tj, tb, tr, nth(4, tUnp)}
					}
				}()
				userResVec := nth(0, unp)
				topCres := func() any { if (topRaw == nil) { return nil }; return nth(0, topRaw) }()
				jitChunks := nth(1, unp)
				chunkBclos := nth(2, unp)
				uRefs := nth(3, unp)
				qsRoots := xaAirM4bQsRoots(nth(4, unp))
				cmodBclos := func() any { if alTruthy(jitChunks) { return nil }; return xaAirM4bCmodBclosTbl(cmodp, bcloTbl) }()
				bcloRefs0 := func() any { if alTruthy(jitChunks) { return nil }; return xaAirM4bMergeBclos(chunkBclos, cmodBclos) }()
				usesJitP := alOr(jitChunks, func() any { return xaAirM4bAnyFullRuntimeRefP(bcloRefs0) })
				jitNoteP := xaAirM4bJitNoteP(usesJitP, cmodp)
				cmodRt0 := xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3) * 10000000)))
				s2 := xaAirM4bStage2RtPrepTbl(
					uRefs,
					cmodRt0,
					usesJitP,
					bcloRefs0,
					qsRoots,
					jitNoteP,
					nil,
					true,
					bcloTbl,
				)
				cmod0d := nth(0, s2)
				sst2 := nth(1, s2)
				bcloRefs := nth(2, s2)
				jitSyms := nth(3, s2)
				pos0 := alHead(sst2)
				pad0 := xaAlign16Pad(pos0)
				pos0a := alWrap((pos0 + pad0))
				acc0a := xaPushNops(pad0, nth(2, sst2))
				fpr := xaParMergeChunksOpts(
					userResVec,
					0,
					cmod0d,
					4194304,
					pos0a,
					nth(1, sst2),
					acc0a,
					xaCmodXcmcold(cmod0d),
					xaCmodXcmsyms(cmod0d),
					xaCmodXcmsymord(cmod0d),
					xaCmodXcmstrs(cmod0d),
					xaCmodXcmstrord(cmod0d),
					xaCmodXcmbigs(cmod0d),
					xaCmodXcmbigord(cmod0d),
					xaCmodXcmquos(cmod0d),
					xaCmodXcmdata(cmod0d),
					true,
				)
				cmod1a := xaCmodUpd(alHead(fpr), _code, nil)
				cmod1 := func() any { if (topCres == nil) { return cmod1a }; return xaAirMergeChunkCmod(topCres, cmod1a) }()
				sst3 := alTail(fpr)
				iq := xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3)
				ipr := alHead(iq)
				modf := alHead(ipr)
				sstf0 := alTail(ipr)
				sstf := func() any { if (topCres == nil) { return sstf0 }; return xaAirAppendChunkCode(topCres, 4194304, sstf0) }()
				bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl)) }()
				udata := xaAirM4bUserDataQs(modf, alTail(iq))
				rtdata := xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl)
				return xaDwarfFinishElf(
					modf,
					sstf,
					rtdata,
					udata,
					func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
				)
			}
		}
	} else if alTruthy(wpP) {
		return xaAirM4bWproofRoute(cmod0, topFn, prof, chk)
	} else {
		_c := xaAirRunDeferredChk(chk)
		lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
		hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
		return xaAirM4bFinishHmod(cmod0, topFn, prof, inlineP, noInl, hmod)
	}
}

// Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
func xaAirM4bFinishHmod(cmod0 any, topFn any, prof any, inlineP any, noInl any, hmod any) any {
	return xaAirM4bFinishHmodIr(cmod0, topFn, prof, inlineP, noInl, hmod, nil)
}

// Verify the fully optimized module before emission and request post-RA checks for every user function.
func xaAirM4bFinishHmodIr(cmod0 any, topFn any, prof any, inlineP any, noInl any, hmod any, verifyIr any) any {
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	hfuncs1 := func() any { if alTruthy(inlineP) { return xaAirOptHInlineM4bFns(hfuncs0, xaAirOptHInlineBuildDataKinds(modData, map[any]any{})) }; return hfuncs0 }()
	hmod1 := func() any { if alTruthy(inlineP) { return xaAirMkMod(xaAirModName(hmod), modData, hfuncs1, xaAirModAttrs(hmod)) }; return hmod }()
	lmod0 := xaAirOptCompileHmodOpts(nil, hmod1, alOr(inlineP, func() any { return noInl }))
	lfuncs0 := xaAirModFuncs(lmod0)
	fnLblMap := xaAirRegLiftedLamsLoop(lfuncs0, fnLblMap0, 0)
	cmod0b := xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs0, fnLblMap, topFn, cmod0))
	lmod := func() any {
		if (prof == nil) {
			return lmod0
		} else {
			return xaAirMkMod(
				xaAirModName(lmod0),
				xaAirModData(lmod0),
				xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0b), topFn, nil),
				xaAirModAttrs(lmod0),
			)
		}
	}()
	_verify := func() any { if alTruthy(verifyIr) { return xaAirM4bVerifyUser(lmod) }; return true }()
	bcloTbl := xaAirRtBcloTable()
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0b)
	usesJitP := xaAirM4bModUsesJitP(lmod, bcloRefs0)
	jitNoteP := xaAirM4bJitNoteP(usesJitP, cmod0b)
	s2 := xaAirM4bStage2RtOptsTbl(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP, bcloTbl)
	cmod0d := nth(0, s2)
	sst2 := nth(1, s2)
	bcloRefs := nth(2, s2)
	jitSyms := nth(3, s2)
	ipr := func() any { if alTruthy(verifyIr) { return xaAirM4bStage3Verified(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2) }; return xaAirM4bStage3Compile(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2) }()
	modf := alHead(ipr)
	sstf := alTail(ipr)
	bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl)) }()
	udata := xaBuildUserDataPooled(modf)
	rtdata := xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl)
	return xaDwarfFinishElf(
		modf,
		sstf,
		rtdata,
		udata,
		func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
	)
}

// Emit checked functions and top-level initialization in the same order as the stock ELF path.
// Compile user AIR-L functions with the verified single-threaded IR pipeline, returning `(list modf sstf user-irs pre-init)`.
// local
func xaAirM4bStage3VerifiedIrs(funcs any, fnLblMap any, dataMap any, cmod any, topFn any, sst any) any {
	split := xaAirSplitTopFn(funcs, topFn, xaCmodXcmfuns(cmod), nil, nil)
	tgt := xaAirRaTargetX64()
	user := xaObjX64CompileFnsTdIr(alHead(split), fnLblMap, dataMap, cmod, tgt, nil, true, nil)
	top := xaObjX64CompileFnsTdIr(alTail(split), fnLblMap, dataMap, alHead(user), tgt, nil, true, nil)
	init := xaAirM4bCompileInitProgram(alHead(top), topFn, xaAirStreamIrs(alTail(user), sst))
	return []any{
		alHead(init),
		xaAirStreamIrs(alTail(top), alTail(init)),
		xaAppendFast(alTail(user), alTail(top)),
		alHead(top),
	}
}

// local
func xaAirM4bStage3Verified(funcs any, fnLblMap any, dataMap any, cmod any, topFn any, sst any) any {
	r := xaAirM4bStage3VerifiedIrs(funcs, fnLblMap, dataMap, cmod, topFn, sst)
	return alCons(nth(0, r), nth(1, r))
}

// A distinct native ELF entry prevents older compilers from silently accepting a verified build request.
// !caps: (!jit !io !fs-ro !try)
func xaCompileAirElfVerified(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any, a64 any, dbg any) any {
	if (xaCliVerifyIrP() == nil) {
		panic("Missing --verify-ir for the verified ELF entry")
	} else if (alTruthy(a64) && alTruthy(dbg)) {
		return xaCompileAirA64ElfDbg(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, dbg)
	} else if alTruthy(a64) {
		return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn)
	} else if alTruthy(dbg) {
		return xaCompileAirM4bElfDbg(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, dbg)
	} else {
		return xaCompileAirM4bElfFullProf(forms, capsStr, shk, prof, pure, o2, contracts, traceFn)
	}
}

// Default-option M4b build (no profiling, contracts, or tracing).
// !caps: (!jit !io !try)
func xaCompileAirM4bElfFull(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaCompileAirM4bElfFullProf(forms, capsStr, shk, nil, pure, o2, nil, nil)
}

// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfPacked(forms any) any {
	return xaCompileAirM4bElfFull(forms, "all", true, true, nil)
}

// Compile forms at `-O2` into a packed shaken M4b AIR-runtime ELF64 binary (the `alien -O2` build).
// !caps: (!jit !io !try)
func xaCompileAirM4bElfO2(forms any) any {
	return xaCompileAirM4bElfFull(forms, "all", true, true, true)
}

// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary with runtime `requires`/`ensures` checks enabled.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfContracts(forms any) any {
	return xaCompileAirM4bElfFullProf(forms, "all", true, nil, true, nil, true, nil)
}

// `-O2` twin of `xa-compile-air-m4b-elf-contracts` (runtime contract checks on the `-O2` build).
// !caps: (!jit !io !try)
func xaCompileAirM4bElfContractsO2(forms any) any {
	return xaCompileAirM4bElfFullProf(forms, "all", true, nil, true, true, true, nil)
}

// Compile the trusted `tools/xa_eval_ext.aln` evaluator into a packed M4b ELF64 binary with the host actor stash ops
// (`__xa_recv_stash_take` / `__xa_recv_stash_put`) admitted; every other source keeps rejecting them.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfEval(forms any) any {
	tcMode := func() any {
		if alTruthy(xaCliNoTypecheckP()) {
			return true
		} else if alTruthy(xaCliStrictTypesP()) {
			return alSym("strict")
		} else {
			return nil
		}
	}()
	return xaCompileAirM4bCmodElf(
		xaAirPrepCmodCore(forms, "all", true, nil, true, nil, nil, nil, true, tcMode, nil, true, nil),
		nil,
	)
}

// Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary (string <= 32 MiB, or chunk list > 32 MiB).
// !caps: (!jit !io !try)
func xaCompileAirM4bElf(forms any) any {
	packed := xaCompileAirM4bElfPacked(forms)
	return xaChunksToHexSafe(alTail(packed))
}

// Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
// no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
func xaDaemonPrefix() any {
	return nil
}

// Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
// prefix is unused).
// !caps: (!jit !io !try)
func xaDaemonCompile(forms any, _pfx any) any {
	return xaCompileAirM4bElfPacked(forms)
}

// Resolve stub `(name . kind)` pairs against the final label table `tbl` into `(name kind start-va nil)`.
// local
func xaM4bImgStubs(pairs any, tbl any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		nm := alHead(alHead(pairs))
		va := xaLblGetVal(nm, tbl)
		return xaM4bImgStubs(
			alTail(pairs),
			tbl,
			func() any { if numberp(va) { return alCons([]any{nm, alSym("stub"), va, nil}, acc) }; return acc }(),
		)
	}
}

// Resolve linked runtime routine names in `[4194496, code-end-va)` against `tbl` and the whole-runtime `fpre` table.
// local
func xaM4bImgRts(rnames any, fpre any, tbl any, codeEndVa any, seen any, acc any) any {
	if (rnames == nil) {
		return acc
	} else {
		nm := alHead(rnames)
		va := xaLblGetVal(nm, tbl)
		if (numberp(va) && (va >= 4194496) && (va < codeEndVa) && (!(alHas(seen, nm)))) {
			return xaM4bImgRts(
				alTail(rnames),
				fpre,
				tbl,
				codeEndVa,
				alPut(seen, nm, true),
				alCons([]any{nm, alSym("rt"), va, (!(xaSbGetVal(nm, fpre) == nil))}, acc),
			)
		} else {
			return xaM4bImgRts(alTail(rnames), fpre, tbl, codeEndVa, seen, acc)
		}
	}
}

// Resolve user AIR-L functions against `fn-lbl-map` and `tbl` into `(lbl 'user start-va air-name)`.
// local
func xaM4bImgUsers(lfuncs any, fnLblMap any, tbl any, seen any, acc any) any {
	if (lfuncs == nil) {
		return acc
	} else {
		nm := xaAirFnName(alHead(lfuncs))
		ent := alGet(fnLblMap, nm)
		lbl := func() any { if pairp(ent) { return alHead(ent) }; return nil }()
		va := func() any { if stringp(lbl) { return xaLblGetVal(lbl, tbl) }; return nil }()
		if (numberp(va) && (!(alHas(seen, lbl)))) {
			return xaM4bImgUsers(
				alTail(lfuncs),
				fnLblMap,
				tbl,
				alPut(seen, lbl, true),
				alCons([]any{lbl, alSym("user"), va, nm}, acc),
			)
		} else {
			return xaM4bImgUsers(alTail(lfuncs), fnLblMap, tbl, seen, acc)
		}
	}
}

// Collect all top-level tiled items (stubs, runtime routines, user functions, `xa_init_program`) for `(rt-air-v1 ...)`.
// local
func xaM4bImgCollectItems(trampIr any, stubIr any, rtKeptMap any, lfuncs any, fnLblMap any, fpre any, tbl any, codeEndVa any) any {
	s0 := xaM4bIrTopLabels(trampIr, alSym("stub"), map[any]any{}, nil)
	s1 := xaM4bIrTopLabels(stubIr, alSym("stub"), alHead(s0), alTail(s0))
	s2 := func() any { if numberp(xaLblGetVal("xa_init_program", tbl)) { return alCons(alCons("xa_init_program", alSym("stub")), alTail(s1)) }; return alTail(s1) }()
	seen1 := alPut(alHead(s1), "xa_init_program", true)
	a0 := xaM4bImgStubs(s2, tbl, nil)
	rnames := func() any { if (rtKeptMap == nil) { return nil }; return mapKeys(rtKeptMap) }()
	a1 := xaM4bImgRts(rnames, fpre, tbl, codeEndVa, seen1, a0)
	return xaM4bImgUsers(lfuncs, fnLblMap, tbl, seen1, a1)
}

// Compile `forms` to a verified production M4b x86-64 ELF at `elf-path` and write its matching `(rt-air-v1 ...)`
// AIR-H/AIR-L/MIR verification dump to `dump-path` for offline `alien-ir-verify --image` verification.
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirM4bImageTo(forms any, elfPath any, dumpPath any, o2 any) any {
	cmod0 := xaXaoCmodFpContract(xaAirPrepCmodOpts(forms, "all", true, nil, true, o2, nil, nil, true))
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	modData := xaAirModData(hmod)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	lmod := xaAirOptCompileHmod(nil, hmod)
	lfuncs := xaAirModFuncs(lmod)
	fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
	cmod0b := xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0))
	_verify := xaAirM4bVerifyUser(lmod)
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0b)
	bcloTbl := xaAirRtBcloTable()
	index := xaCompTmplIndex(xaAirM4bTmplTexts())
	uRefs := xaAirRtShakeScanModFns(lfuncs, nil)
	qRoots := xaAirM4bModInitRoots(lfuncs, modData)
	raw := xaAirM4bSelectRtRawPrep(uRefs, cmod0b, nil, bcloRefs0, qRoots, bcloTbl, index, nil, true)
	cliMainP := xaAirM4bMainExportP(cmod0b)
	trampIr := xaAirM4bTrampolineIrMask(xaAirM4bTrampMaskFromKept(cliMainP, nth(4, raw), uRefs, bcloRefs0))
	stubIr := xaAirM4bNonjitStubsIr(nth(4, raw))
	sst1a := xaStreamAddIr(trampIr, 4194304, xaStreamNew(xaElfCodeOff(), nil))
	sst1 := func() any { if (stubIr == nil) { return sst1a }; return xaStreamAddIr(stubIr, 4194304, sst1a) }()
	rpr := xaAirParLowerCompileRt(
		nth(1, raw),
		"x86-64",
		nth(2, raw),
		bcloTbl,
		nth(0, raw),
		nth(3, raw),
		nil,
		cmod0b,
		sst1,
		index,
	)
	sst2a := nth(1, rpr)
	sst2 := []any{
		alHead(sst2a),
		xaM4bApplyZeroStubLbls(xaAirRtZeroStubAlts(), nth(1, sst2a)),
		nth(2, sst2a),
	}
	bcloRefs := func() any {
		if pairp(nth(5, raw)) {
			return xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromLists(nth(2, rpr), alHead(nth(5, raw))))
		} else {
			return xaAirM4bMergeBclos(
				bcloRefs0,
				xaAirRtBcloRefsFromFnLists(nth(2, rpr), nth(0, raw), nil, bcloTbl),
			)
		}
	}()
	ipr3 := xaAirM4bStage3VerifiedIrs(lfuncs, fnLblMap, dataMap, nth(0, rpr), topFn, sst2)
	modf := nth(0, ipr3)
	sstf := nth(1, ipr3)
	userIrs := nth(2, ipr3)
	preInit := nth(3, ipr3)
	initQuos := reverse(xaCmodXcmquos(preInit))
	initArgs := []any{
		xaCmodXcmid(preInit),
		topFn,
		(!(xaCmodXcmtops(preInit) == nil)),
		reverse(xaCmodXcmsymord(preInit)),
		reverse(xaCmodXcmbigord(preInit)),
		func() any { if (initQuos == nil) { return nil }; return reverse(xaCmodXcmstrord(preInit)) }(),
		initQuos,
	}
	jtblM := xaM4bJtblsToMap(
		xaDumpAirMirExtractJtbls(xaCmodXcmdata(modf), nil, nil, map[any]any{}, nil),
		map[any]any{},
	)
	bcloRefsF := xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf))
	udata := xaBuildUserDataPooled(modf)
	rtdata := xaAirM4bRtDataForLive(bcloRefsF, nil, nil, sstf, udata)
	bsssize := 0
	parts := xaStreamFinishElfParts(sstf, rtdata, udata, bsssize, nil)
	elfBytes := xaChunksToBytes(alTail(alAt(parts, 0)))
	_welf := xaObjWriteFile(elfPath, elfBytes)
	tbl3 := alAt(parts, 1)
	fpre := xaBeX64FpxUserTable()
	rawItems := xaM4bImgCollectItems(
		trampIr,
		stubIr,
		nth(4, raw),
		lfuncs,
		fnLblMap,
		fpre,
		tbl3,
		alWrap((4194304 + alAt(parts, 2))),
	)
	coreRoots := xaAirRtCompactCoreRoots()
	errRoots := xaAirM4bTmplErrRoots(coreRoots, nil)
	ctx := []any{
		alSym("rt-air-ctx"),
		elfBytes,
		tbl3,
		alAt(parts, 2),
		alAt(parts, 3),
		alAt(parts, 4),
		alAt(parts, 5),
		bcloRefsF,
		nil,
		rtdata,
		udata,
		bsssize,
		rawItems,
		coreRoots,
		errRoots,
		nil,
		nth(2, sstf),
		userIrs,
		initArgs,
	}
	smir := xaM4bFmtUserMirIrs(userIrs, lfuncs, fnLblMap, jtblM, xaCmodXcmdata(modf), alCons("(\n", nil))
	dump := xaCat5(
		xaCat5(
			"(",
			xaBeX64MirDumpRoot(),
			func() any { if alTruthy(o2) { return " \"air-m4b-o2\"" }; return " \"air-m4b\"" }(),
			"\n",
			xaAirPrintMod(hmod),
		),
		"\n",
		xaAirPrintMod(lmod),
		"\n",
		xaCat3(smir, xaBeX64MirDumpRtAir(ctx), ")\n"),
	)
	writeFile(dumpPath, dump)
	return "OK"
}

