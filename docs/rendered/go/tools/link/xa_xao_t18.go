// [Alien pure view (go) | 71 fns, 0 structs | 1 effectful]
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
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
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

// True when a binary object payload is a Wave-T18 `XAO8` object (magic plus the 100-byte header).
func xalT18cXao8P(raw string) bool {
	return ((alLen(raw) >= 100) && alTruthy(stringEqAt(raw, 0, "XAO8")))
}

// XAO8 wire section names in header order: the 20 XAO7 sections, then the borrow-mask sections.
func xalT18cXao8SecNames() []string {
	return []any{
		"obj_id",
		"init_sym",
		"text",
		"gdata",
		"mdata",
		"cdata",
		"text_defs",
		"gdata_defs",
		"mdata_defs",
		"cdata_defs",
		"text_rel32",
		"cdata_rel64",
		"rel_syms",
		"exports",
		"xclo_defs",
		"uexp",
		"uchk",
		"cexp",
		"cchk",
		"btbl",
		"bexp",
		"bchk",
	}
}

// Packed `UNIQ_BORROW` map of a decoded object (slot 25), empty for an XAO7 object or an older vector.
func xalT18cObjBexp(obj []any) string {
	if (alLen(obj) > 25) {
		return alAt(obj, 25)
	} else {
		return ""
	}
}

// Packed `UNIQ_BORROW_CHECKED` map of a decoded object (slot 26), empty for an XAO7 object or an older vector.
func xalT18cObjBchk(obj []any) string {
	if (alLen(obj) > 26) {
		return alAt(obj, 26)
	} else {
		return ""
	}
}

// True when `[pos, end)` is a well-framed `[u32 slen, name, u64 mask]*` borrow table whose every mask fits 60 bits.
func xalT18cBorBinOkP(bin string, pos int64, end int64) bool {
	if (pos >= end) {
		return (pos == end)
	} else if (alWrap((pos + 4)) > end) {
		return nil
	} else {
		slen := bytesU32At(bin, pos)
		if ((slen > 268435456) || (slen > alWrap((end - alWrap((pos + 4)))))) {
			return nil
		} else {
			vpos := alWrap((alWrap((pos + 4)) + slen))
			npos := alWrap((vpos + 8))
			return ((npos <= end) &&
				(bytesU32At(bin, alWrap((vpos + 4))) < 268435456) &&
				alTruthy(xalT18cBorBinOkP(bin, npos, end)))
		}
	}
}

// Validates both XAO8 borrow sections given the section start offsets `pv` of the decoder.
func xalT18cBorSecsOk(raw string, pv []any) bool {
	return (alTruthy(xalT18cBorBinOkP(raw, alAt(pv, 20), alAt(pv, 21))) &&
		alTruthy(xalT18cBorBinOkP(raw, alAt(pv, 21), alAt(pv, 22))))
}

// Packed exported borrow masks of a cached signature summary (slot 11), empty for an older summary.
func xalT18cSumBor(sum []any) string {
	if (alLen(sum) > 11) {
		return alAt(sum, 11)
	} else {
		return ""
	}
}

// Reserved capability-map key carrying function `nm`'s borrow mask on the extern channel (no symbol starts with a
// space, so the key never collides with a capability entry).
func xalT18cBorKey(nm string) string {
	return alCat(" ?b ", nm)
}

// Folds one unit's packed borrow masks into the capability map under the reserved borrow keys.
func xalT18cMergeBorLoop(bin string, pos int64, n int64, cmap XalIntmap) XalIntmap {
	if (pos >= n) {
		return cmap
	} else {
		nm, p1 := xalReadStrAt(bin, pos)
		return xalT18cMergeBorLoop(
			bin,
			alWrap((p1 + 8)),
			n,
			alPut(cmap, xalT18cBorKey(nm), xalReadU64At(bin, p1)),
		)
	}
}

// Folds a unit's packed borrow masks into the extern channel's capability map.
func xalT18cMergeBor(bin string, cmap XalIntmap) XalIntmap {
	if (alLen(bin) == 0) {
		return cmap
	} else {
		return xalT18cMergeBorLoop(bin, 0, alLen(bin), cmap)
	}
}

// Drops a stale borrow mask when a later unit redefines `nm` (mirrors the umap / cmap deletion).
func xalT18cDelBor(cmap XalIntmap, nm string) XalIntmap {
	k := xalT18cBorKey(nm)
	if alHas(cmap, k) {
		return alNarrow[XalIntmap](alDel(cmap, k))
	} else {
		return cmap
	}
}

// Borrow mask the extern channel publishes for `sym`, or 0.
func xalT18cBorOf(cmap XalIntmap, sym string) int64 {
	b := alMapGetOr(cmap, xalT18cBorKey(sym), 0)
	if (b > 0) {
		return b
	} else {
		return 0
	}
}

// True for an exact borrow head token (`&vec`, `&strbuf` ...), never `&rest` or another `&` marker.
func xalT18cBorTokP(tok string) bool {
	return (alEqual(tok, "&vec") ||
		alEqual(tok, "&map") ||
		alEqual(tok, "&record") ||
		alEqual(tok, "&strbuf") ||
		alEqual(tok, "&i64-vec") ||
		alEqual(tok, "&f64-vec") ||
		alEqual(tok, "&f32-vec") ||
		alEqual(tok, "&i32-vec") ||
		alEqual(tok, "&u8-vec"))
}

// Signature-scanner step for the current parameter list: sets bit `pc - 1` of the definition's borrow mask (scanner
// state slot 14) for a bare borrow type `(x &strbuf)` (relative depth 3, second token) or a borrow application head
// `(x (&vec T))` (relative depth 4), mirroring the `!` detection; returns the new slot-14 mask.
func xalT18cScanBorBit(mst []any, rdepth int64, pc int64, isSym bool, tok string) int64 {
	bm0 := alAt(mst, 14)
	k := alWrap((pc - 1))
	ptok := alAt(mst, 8)
	hit := alAnd(
		isSym,
		func() any {
			return alAnd(
				(k >= 0),
				func() any {
					return alAnd(
						(k < 60),
						func() any {
							return alAnd(
								xalT18cBorTokP(tok),
								func() any {
									return (((rdepth == 3) && (ptok == 1)) || ((rdepth == 4) && (ptok == 2)))
								},
							)
						},
					)
				},
			)
		},
	)
	if (alTruthy(hit) && ((bm0 & alWrap(alShl(1, k))) == 0)) {
		return (bm0 | alWrap(alShl(1, k)))
	} else {
		return bm0
	}
}

// Adds the borrow masks of a closing `(module ...)` block's exported definitions (qualified `<mod>/<name>`) to the
// unit's exported borrow map; `mdefs` holds `(vec kind name arity umask cmask bmask)` entries.
func xalT18cModBor(curMod string, mexp XalStrset, mdefs []any, bmap XalIntmap) XalIntmap {
	if (mdefs == nil) {
		return bmap
	} else {
		ent := alHead(mdefs)
		raw := alAt(ent, 1)
		bm := func() any { if (alLen(ent) > 5) { return alAt(ent, 5) }; return 0 }()
		isExp := (alHas(mexp, raw) || alHas(mexp, "*") || alHas(mexp, ":all"))
		return xalT18cModBor(
			curMod,
			mexp,
			alTail(mdefs),
			func() any { if ((alAt(ent, 0) == 1) && alTruthy(isExp) && (bm > 0)) { return alPut(bmap, alCat(curMod, "/", raw), bm) }; return bmap }(),
		)
	}
}

// Two definers of one COMDAT symbol must publish the same borrow mask for its function `fn`.
func xalT18cComdatBorAgreeP(fn string, a []any, b []any) bool {
	return alEqual(alGet(xalUnpackU64Map(xalT18cObjBexp(a)), fn), alGet(xalUnpackU64Map(xalT18cObjBexp(b)), fn))
}

// Union of every object's exported borrow masks (name -> mask; COMDAT definers agree by `xal-check-dup-syms`).
func xalT18cAllBexp(iobjs []XalIdxobjpair, mp XalIntmap) XalIntmap {
	if (iobjs == nil) {
		return mp
	} else {
		be := xalT18cObjBexp(alTail(alHead(iobjs)))
		return xalT18cAllBexp(
			alTail(iobjs),
			func() any { if (alLen(be) == 0) { return mp }; return xalUnpackU64MapLoop(be, 0, alLen(be), mp) }(),
		)
	}
}

// Checks one caller's checked borrow masks for the functions it calls directly (`refs`): every bit must be published by
// the callee, else the caller lent a `!T` value to a parameter that may now consume or retain it. A checked name the
// caller never calls (a constrained generic its own Pass B instantiated, an interface stub it only imported) owns no
// cross-unit call to protect, exactly as `xal-check-obj-uniq-rels` only checks relocated callees.
func xalT18cChkBchk(ks []string, bchk XalIntmap, allBexp XalIntmap, refs XalIntmap) any {
	if (ks == nil) {
		return nil
	} else {
		fn := alHead(ks)
		want := alGet(bchk, fn)
		have := alMapGetOr(allBexp, fn, 0)
		if ((want > 0) && alHas(refs, fn) && (!((want & have) == want))) {
			return alCat("Link error: cross-unit &borrow contract mismatch for ", fn)
		} else {
			return xalT18cChkBchk(alTail(ks), bchk, allBexp, refs)
		}
	}
}

// Set of function names an object's external relocations call (`xfn:` / `xa_fn_` symbols, with and without a `$u`
// unchecked-entry suffix), read from its packed rel-syms table.
func xalT18cRelFns(rbin string, pos int64, n int64, acc XalIntmap) XalIntmap {
	if (pos >= n) {
		return acc
	} else {
		sym, npos := xalReadStrAt(rbin, pos)
		pr := xalParseRelSym(sym)
		return xalT18cRelFns(
			rbin,
			npos,
			n,
			func() any {
				if (alTruthy(pr) && alEq(alAt(pr, 0), alSym("fn"))) {
					a1 := alPut(acc, alAt(pr, 1), 1)
					if alTruthy(alAt(pr, 2)) {
						return alPut(a1, alAt(pr, 2), 1)
					} else {
						return a1
					}
				} else {
					return acc
				}
			}(),
		)
	}
}

// Verifies every object's `UNIQ_BORROW_CHECKED` map against the published borrow masks.
func xalT18cVerifyBorLoop(iobjs []XalIdxobjpair, allBexp XalIntmap) any {
	if (iobjs == nil) {
		return nil
	} else {
		obj := alTail(alHead(iobjs))
		bchk := xalUnpackU64Map(xalT18cObjBchk(obj))
		err := func() any {
			if (alLen(bchk) == 0) {
				return nil
			} else {
				return xalT18cChkBchk(
					mapKeys(bchk),
					bchk,
					allBexp,
					xalT18cRelFns(alAt(obj, 13), 0, alLen(alAt(obj, 13)), map[any]any{}),
				)
			}
		}()
		if alTruthy(err) {
			return err
		} else {
			return xalT18cVerifyBorLoop(alTail(iobjs), allBexp)
		}
	}
}

// Link-time borrow contract check, run next to `xal-verify-uniq-links`: iterates every caller's checked borrow map
// unconditionally (also when no unit publishes any borrow mask). Returns an error string or nil.
func xalVerifyBorrowLinks(iobjs []XalIdxobjpair) any {
	return xalT18cVerifyBorLoop(iobjs, xalT18cAllBexp(iobjs, map[any]any{}))
}

// XAO1 text of a one-function self-test object `id` defining `fn` (and calling `callee` when non-empty), with extra
// metadata `meta` lines before END.
func xalT18cStObj(id string, fn string, callee string, meta string) string {
	return bytesConcat(
		[]any{
			"XAO1 ",
			id,
			"\nINIT NONE\n",
			func() any { if (alLen(callee) == 0) { return "TEXT_LEN 1\nTEXT_HEX c3\n" }; return "TEXT_LEN 5\nTEXT_HEX e800000000\n" }(),
			"TEXT_DEF xfn:",
			fn,
			" 0\n",
			func() any { if (alLen(callee) == 0) { return "" }; return alCat("TEXT_REL32 1 xfn:", callee, "\n") }(),
			"GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \n",
			meta,
			"END\n",
		},
	)
}

// Parses and re-encodes a self-test object through the binary wire format: (vec obj wire-bytes) or an error string.
func xalT18cStWire(text string) any {
	o, e := xalParseXao1(text)
	if alTruthy(e) {
		return alCat("Self-test failed: t18c XAO1 parse: ", e)
	} else {
		w := xalEncodeXao2(o)
		o2, e2 := xalDecodeXao2(w)
		if alTruthy(e2) {
			return alCat("Self-test failed: t18c XAO decode: ", e2)
		} else {
			return []any{o2, w}
		}
	}
}

// Wave-T18 borrow-mask linker checks over objects: XAO8 only with borrows, XAO7 decoding with empty borrow slots,
// XAO1 round trip, the unconditional checked-map verification and the COMDAT borrow comparison. nil or an error.
func xalStT18cObjChecks() any {
	rc := xalT18cStWire(xalT18cStObj("o_b1_", "rd", "", "UNIQ_BORROW rd 1\n"))
	rn := xalT18cStWire(xalT18cStObj("o_b2_", "rd", "", ""))
	rk := xalT18cStWire(xalT18cStObj("o_b3_", "main", "rd", "UNIQ_BORROW_CHECKED rd 1\n"))
	rd1 := xalT18cStWire(xalT18cStObj("o_d1_", "__xat_f", "", "UNIQ_BORROW __xat_f 1\nCAP_EXPORT __xat_gid:__xat_f 7\n"))
	rd2 := xalT18cStWire(xalT18cStObj("o_d2_", "__xat_f", "", "CAP_EXPORT __xat_gid:__xat_f 7\n"))
	if stringp(rc) {
		return rc
	} else if stringp(rn) {
		return rn
	} else if stringp(rk) {
		return rk
	} else if stringp(rd1) {
		return rd1
	} else if stringp(rd2) {
		return rd2
	} else if (!(alTruthy(stringEqAt(alAt(rc, 1), 0, "XAO8")))) {
		return "Self-test failed: t18c borrowing object not encoded as XAO8"
	} else if (!(alTruthy(stringEqAt(alAt(rn, 1), 0, "XAO7")))) {
		return "Self-test failed: t18c borrow-free object not encoded as XAO7"
	} else if (!(alEqual(xalT18cObjBexp(alAt(rn, 0)), "") && alEqual(xalT18cObjBchk(alAt(rn, 0)), ""))) {
		return "Self-test failed: t18c XAO7 object did not decode with empty borrow slots"
	} else if (!(alEqual(alGet(xalUnpackU64Map(xalT18cObjBexp(alAt(rc, 0))), "rd"), 1))) {
		return "Self-test failed: t18c XAO8 bexp slot lost"
	} else if (stringFind(xalSerializeXao1(alAt(rk, 0)), "UNIQ_BORROW_CHECKED rd 1\n", 0) < 0) {
		return "Self-test failed: t18c UNIQ_BORROW_CHECKED missing from XAO1 serialization"
	} else if alTruthy(xalVerifyBorrowLinks(xalIdxList([]any{alAt(rc, 0), alAt(rk, 0)}, 0, nil))) {
		return "Self-test failed: t18c valid borrow link rejected"
	} else if (!(alEqual(xalVerifyBorrowLinks(xalIdxList([]any{alAt(rn, 0), alAt(rk, 0)}, 0, nil)), "Link error: cross-unit &borrow contract mismatch for rd"))) {
		return "Self-test failed: t18c stale callee borrow mask not rejected (no unit exports any mask)"
	} else if (xalCheckDupSyms(xalIdxList([]any{alAt(rd1, 0), alAt(rd2, 0)}, 0, nil)) == nil) {
		return "Self-test failed: t18c COMDAT duplicates with different borrow masks were folded"
	} else if alTruthy(xalCheckDupSyms(xalIdxList([]any{alAt(rd1, 0), alAt(rd1, 0)}, 0, nil))) {
		return "Self-test failed: t18c identical COMDAT borrow masks rejected"
	} else {
		return nil
	}
}

// Source with a 61-parameter function whose only borrow is parameter 60 (never published).
func xalT18cStP60Src(i int64, acc string) string {
	if (i >= 60) {
		return alCat("(def wide (", acc, " (z &strbuf)) -> i64 0)\n")
	} else {
		return xalT18cStP60Src(alWrap((i + 1)), alCat(acc, " (p", alStr(i), " i64)"))
	}
}

// Wave-T18 signature-scan and extern-channel checks: the scanner publishes borrow masks (summary slot 11, also in a
// module), never one for a parameter at index 60, the warm XSG8 cache keeps slot 11, and the extern value carries
// `(arity umask cmask . bmask)`.
func xalStT18cSigChecks() any {
	h := "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
	src := "(def rd ((a i64) (v (&vec i64)) (s &strbuf) (w !vec)) -> i64 (len v))\n(def plain ((xs &rest)) 0)\n"
	sum := xalScanSummary(src, alLen(src), 1, h)
	bm := xalUnpackU64Map(xalT18cSumBor(sum))
	um := xalUnpackU64Map(alAt(sum, 8))
	msrc := "(module mb (export rd) (def rd ((v (&map str i64))) -> i64 0) (def hid ((v &u8-vec)) -> i64 0))\n"
	mbm := xalUnpackU64Map(xalT18cSumBor(xalScanSummary(msrc, alLen(msrc), 1, h)))
	wsrc := xalT18cStP60Src(0, "")
	wbm := xalUnpackU64Map(xalT18cSumBor(xalScanSummary(wsrc, alLen(wsrc), 1, h)))
	blob := xalEncSigEntries([]any{"u.aln"}, alPut(map[any]any{}, "u.aln", sum), []any{bytesU32(1), "XSG8"})
	warm := alGet(xalDecSigEntries(blob, 8, alLen(blob), 1, map[any]any{}), "u.aln")
	cm := xalT18cMergeBor(xalT18cSumBor(sum), map[any]any{})
	ev := xalExtSigVal("rd", 4, um, cm)
	if (!(alEqual(alGet(bm, "rd"), 6))) {
		return alCat("Self-test failed: t18c scanner borrow mask for rd: ", alStr(alGet(bm, "rd")))
	} else if alHas(bm, "plain") {
		return "Self-test failed: t18c scanner took &rest for a borrow"
	} else if (!(alEqual(alGet(um, "rd"), 8))) {
		return "Self-test failed: t18c scanner unique mask changed by borrows"
	} else if (!(alEqual(alGet(mbm, "mb/rd"), 1) && (!(alHas(mbm, "mb/hid"))))) {
		return "Self-test failed: t18c module borrow masks"
	} else if alHas(wbm, "wide") {
		return "Self-test failed: t18c borrow at parameter index 60 was published"
	} else if (!(alEqual(xalT18cSumBor(warm), xalT18cSumBor(sum)))) {
		return "Self-test failed: t18c warm sig cache lost bor-bin"
	} else if (!(alEqual(ev, alCons(4, alCons(8, alCons(0, 6)))))) {
		return alCat("Self-test failed: t18c extern value ", alStr(ev))
	} else if (!(alEqual(xalFormatExterns([]any{alCons("rd", ev)}), "((\"rd\" 4 8 0 . 6))\n"))) {
		return alCat("Self-test failed: t18c extern format ", xalFormatExterns([]any{alCons("rd", ev)}))
	} else {
		return nil
	}
}

// Every Wave-T18 borrow-mask linker self-test.
func xalStT18cBorrowChecks() any {
	return alOr(xalStT18cObjChecks(), func() any { return xalStT18cSigChecks() })
}

// Real two-unit XIF1 / XAO builds with borrows (x86-64): a `&` helper exported from one unit is lent a `!vec` and a
// `!strbuf` from another, which updates both in place afterwards; a constrained generic with a `&` parameter, which
// the caller instantiates itself, links; a borrow escape and a sibling update of a lent variable are rejected.
// !caps: (!io !fs !exec !actors !try)
func xalStT18cXif(comp string) any {
	return alOr(
		xalStXifBuild(
			comp,
			"cross-unit &borrow lend",
			[]any{
				"(def rd ((v (&vec i64))) -> i64 (len v)) (def rd2 ((a i64) (s &strbuf)) -> i64 (fx+ a (strbuf-len s)))",
				"(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd v)) ((w (!vec i64)) (vec-set v 0 40))\n                  ((s !strbuf) (strbuf-push-str! (strbuf-new 4) \"ab\")) (m (rd2 1 s))\n                  ((s2 !strbuf) (strbuf-push-str! s \"c\")))\n             (fx+ (fx+ n (at w 0)) (fx+ m (strbuf-len s2)))))",
			},
			"49",
			nil,
		),
		func() any {
			return alOr(
				xalStXifBuild(
					comp,
					"cross-unit &borrow sibling update",
					[]any{
						"(def rd2 ((v (&vec i64)) (w (vec i64))) -> i64 (fx+ (len v) (len w)))",
						"(def main () -> i64 (let (((v (!vec i64)) (vec 1 2))) (rd2 v (vec-set v 0 9))))",
					},
					"cannot consume borrowed unique variable v in sibling argument",
					true,
				),
				func() any {
					return alOr(
						xalStXifBuild(
							comp,
							"cross-unit &borrow constrained generic",
							[]any{
								"(trait (Tag a) (tag ((x a)) -> i64)) (impl (Tag i64) (def tag ((x i64)) -> i64 x))\n             (def (rd (a Tag)) ((x a) (v (&vec i64))) -> i64 (+ (tag x) (len v)))\n             (def u1-call () -> i64\n               (let* (((v (!vec i64)) (vec 1 2)) (n (rd 5 v)) ((v2 (!vec i64)) (vec-set v 0 10))) (+ n (at v2 0))))",
								"(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd 7 v)) ((v2 (!vec i64)) (vec-set v 0 20)))\n             (+ (u1-call) (+ n (at v2 0)))))",
							},
							"47",
							nil,
						),
						func() any {
							return xalStXifBuild(
								comp,
								"cross-unit &borrow escape",
								[]any{"(def keep ((v (&vec i64))) -> (vec i64) v)", "(def main () -> i64 (len (keep (vec 1))))"},
								"Borrow error: borrowed parameter v of keep cannot be returned",
								true,
							)
						},
					)
				},
			)
		},
	)
}

// True for the exact XIF1 feature markers accepted by the Wave-T21 linker: t15, t18, and t21.
func xalT18FeatMarkerP(m string) bool {
	return (alEqual(m, "(__xa_xif_feat \"t15\")") ||
		alEqual(m, "(__xa_xif_feat \"t18\")") ||
		alEqual(m, "(__xa_xif_feat \"t21\")"))
}

// Whitelist of valid capability base names, mirroring `xa-cap-name-valid-p` in src/xa_comp_mac_struct.aln.
func xalT18CapBaseP(low string) bool {
	return (alEqual(low, "io") ||
		alEqual(low, "fs-ro") ||
		alEqual(low, "fs-rw") ||
		alEqual(low, "fs") ||
		alEqual(low, "net") ||
		alEqual(low, "exec") ||
		alEqual(low, "actors") ||
		alEqual(low, "jit") ||
		alEqual(low, "try") ||
		alEqual(low, "dyn") ||
		alEqual(low, "ffi"))
}

// FBIP-capable container base names, mirroring `xa-type-fbip-base-p` in src/xa_comp_mac.aln.
func xalT18FbipBaseP(low string) bool {
	return (alEqual(low, "strbuf") ||
		alEqual(low, "vec") ||
		alEqual(low, "map") ||
		alEqual(low, "i64-vec") ||
		alEqual(low, "f64-vec") ||
		alEqual(low, "f32-vec") ||
		alEqual(low, "i32-vec") ||
		alEqual(low, "u8-vec"))
}

// True for a lowercase `"!cap"` capability string (excluding `!pure` and effect variables).
func xalT18CapStrP(x any) bool {
	return (stringp(x) &&
		(alLen(x) >= 2) &&
		(alAt(x, 0) == 33) &&
		alEqual(x, stringDowncase(x)) &&
		alTruthy(xalT18CapBaseP(alSub(x, 1, alLen(x)))))
}

// True for a valid lowercase `"!e"` effect variable string (not pure, unique, a capability, or an FBIP base).
func xalT18EffVarStrP(x any) bool {
	return (stringp(x) &&
		(alLen(x) >= 2) &&
		(alAt(x, 0) == 33) &&
		alEqual(x, stringDowncase(x)) &&
		(stringFind(x, "/", 0) < 0) &&
		(stringFind(x, " ", 0) < 0) &&
		alTruthy(func() any {
			low := alSub(x, 1, alLen(x))
			return ((!(alEqual(low, "pure"))) &&
				(!(alEqual(low, "unique"))) &&
				(!alTruthy(xalT18CapBaseP(low))) &&
				(!alTruthy(xalT18FbipBaseP(low))))
		}()))
}

// True for a proper list of valid effect variable strings.
func xalT18EffVarsP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT18EffVarStrP(alHead(xs))) {
		return xalT18EffVarsP(alTail(xs))
	} else {
		return nil
	}
}

// True for one valid effect-parameter variance string (`"co"`, `"contra"`, or `"inv"`).
func xalT18VarianceP(x any) bool {
	return (stringp(x) && (alEqual(x, "co") || alEqual(x, "contra") || alEqual(x, "inv")))
}

// True for a proper list of valid variance strings.
func xalT18VariancesP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT18VarianceP(alHead(xs))) {
		return xalT18VariancesP(alTail(xs))
	} else {
		return nil
	}
}

// Byte-order strict less-than comparison helper on two strings starting at index `i`.
func xalT18StrLtAt(a string, b string, i int64, na int64, nb int64) bool {
	if ((i >= na) && (i >= nb)) {
		return nil
	} else if (i >= na) {
		return true
	} else if (i >= nb) {
		return nil
	} else if (alAt(a, i) < alAt(b, i)) {
		return true
	} else if (alAt(a, i) > alAt(b, i)) {
		return nil
	} else {
		return xalT18StrLtAt(a, b, alWrap((i + 1)), na, nb)
	}
}

// Strict byte-value ordering on strings for checking normal-form sorted, deduplicated effect lists.
func xalT18StrLtP(a string, b string) bool {
	return xalT18StrLtAt(a, b, 0, alLen(a), alLen(b))
}

// True for the `:eff` keyword symbol heading a Wave-T18 trait2 or impl2 effect slot.
func xalT18EffKwP(x any) bool {
	return (symbolp(x) && (!(x == nil)) && alEqual(stringDowncase(alStr(x)), ":eff"))
}

// Validates index 8 of `__xa_trait_meta2`: `(:eff ("!e" ...) ("co"|"contra"|"inv" ...))` with equal non-empty lengths.
func xalT18TraitEffP(slot any) bool {
	return (pairp(slot) &&
		alTruthy(xalXifProperListP(slot)) &&
		(xalListLen(slot) == 3) &&
		alTruthy(xalT18EffKwP(nth(0, slot))) &&
		pairp(nth(1, slot)) &&
		alTruthy(xalT18EffVarsP(nth(1, slot))) &&
		alTruthy(xalT15DistinctP(nth(1, slot), map[any]any{})) &&
		alTruthy(xalT18VariancesP(nth(2, slot))) &&
		(xalListLen(nth(1, slot)) == xalListLen(nth(2, slot))))
}

// True when one method effect entry is `"!pure"`, a valid capability string, or a declared trait effect parameter.
func xalT18MethodEffOkP(e any, eparams XalStrlist) bool {
	return (stringp(e) &&
		(alEqual(e, "!pure") || alTruthy(xalT18CapStrP(e)) || alTruthy(xalT15MemberP(e, eparams))))
}

// Validates a `__xa_trait_meta2` method's effect list against the trait's declared effect parameters.
func xalT18MethodEffsP(es any, eparams XalStrlist) bool {
	if (es == nil) {
		return true
	} else if (!pairp(es)) {
		return nil
	} else if alTruthy(xalT18MethodEffOkP(alHead(es), eparams)) {
		return xalT18MethodEffsP(alTail(es), eparams)
	} else {
		return nil
	}
}

// Validates one slot-4 variable entry of `__xa_impl_meta2`, rejecting `"!e"` effect params and `":where"` keywords.
func xalT18IvarEntryP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if (alTruthy(xalT15StrP(alHead(xs))) &&
		(!(alAt(alHead(xs), 0) == 33)) &&
		(!(alAt(alHead(xs), 0) == 58))) {
		return xalT18IvarEntryP(alTail(xs))
	} else {
		return nil
	}
}

// Validates a normal-form effect list in `impl_meta2` index 6: strictly ascending valid capability or listed param strings, no `"!pure"`.
func xalT18EffNormListP(xs any, eparams XalStrlist, prev *string) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else {
		s := alHead(xs)
		return (stringp(s) &&
			(alTruthy(xalT18CapStrP(s)) || alTruthy(xalT15MemberP(s, eparams))) &&
			((prev == nil) || alTruthy(xalT18StrLtP(prev, s))) &&
			alTruthy(xalT18EffNormListP(alTail(xs), eparams, s)))
	}
}

// Validates one effect argument `E` in `impl_meta2` index 6: either a normal-form list or a bare listed `"!e"` string.
func xalT18EffArgP(e any, eparams XalStrlist) bool {
	if stringp(e) {
		return xalT15MemberP(e, eparams)
	} else if (e == nil) {
		return true
	} else if (pairp(e) && alTruthy(xalXifProperListP(e))) {
		return xalT18EffNormListP(e, eparams, nil)
	} else {
		return nil
	}
}

// Validates a proper list of effect arguments in `impl_meta2` index 6.
func xalT18EffArgsP(es any, eparams XalStrlist) bool {
	if (es == nil) {
		return true
	} else if (!pairp(es)) {
		return nil
	} else if alTruthy(xalT18EffArgP(alHead(es), eparams)) {
		return xalT18EffArgsP(alTail(es), eparams)
	} else {
		return nil
	}
}

// Records any listed effect parameters appearing in a validated effect argument `e` into `det`.
func xalT18CollectDet(e any, eparams XalStrlist, det XalStrset) XalStrset {
	if (e == nil) {
		return det
	} else if stringp(e) {
		if alTruthy(xalT15MemberP(e, eparams)) {
			return alNarrow[XalStrset](alPut(det, e, true))
		} else {
			return det
		}
	} else if pairp(e) {
		d1 := func() any { if (stringp(alHead(e)) && alTruthy(xalT15MemberP(alHead(e), eparams))) { return alPut(det, alHead(e), true) }; return det }()
		return xalT18CollectDet(alTail(e), eparams, d1)
	} else {
		return det
	}
}

// Validates the effect-argument tail of one `:where` constraint in `impl_meta2` index 6 and tracks determined params.
func xalT18ConsEffsP(es any, eparams XalStrlist, det XalStrset) any {
	if (es == nil) {
		return alCons(true, det)
	} else if (!pairp(es)) {
		return nil
	} else if alTruthy(xalT18EffArgP(alHead(es), eparams)) {
		return xalT18ConsEffsP(alTail(es), eparams, xalT18CollectDet(alHead(es), eparams, det))
	} else {
		return nil
	}
}

// Validates the type-argument prefix and effect-argument tail of one `:where` constraint in `impl_meta2` index 6.
func xalT18ConsArgsP(args any, ivars XalStrlist, eparams XalStrlist, ntys int64, det XalStrset) any {
	if (args == nil) {
		if (ntys > 0) {
			return alCons(true, det)
		} else {
			return nil
		}
	} else if (!pairp(args)) {
		return nil
	} else if (stringp(alHead(args)) && (alLen(alHead(args)) > 0) && (!(alAt(alHead(args), 0) == 33))) {
		if (alEqual(alHead(args), stringDowncase(alHead(args))) &&
			(alTruthy(xalT15MemberP(alHead(args), ivars)) || (alAt(alHead(args), 0) == 40))) {
			return xalT18ConsArgsP(alTail(args), ivars, eparams, alWrap((ntys + 1)), det)
		} else {
			return nil
		}
	} else if (ntys > 0) {
		return xalT18ConsEffsP(args, eparams, det)
	} else {
		return nil
	}
}

// Validates all `:where` constraints in `impl_meta2` index 6, returning `(cons t det-set)` or nil.
func xalT18ConsListP(cs any, ivars XalStrlist, eparams XalStrlist, det XalStrset) any {
	if (cs == nil) {
		return alCons(true, det)
	} else if (!pairp(cs)) {
		return nil
	} else {
		c := alHead(cs)
		if (pairp(c) &&
			alTruthy(xalXifProperListP(c)) &&
			alTruthy(xalT15NameP(alHead(c))) &&
			pairp(alTail(c))) {
			r := xalT18ConsArgsP(alTail(c), ivars, eparams, 0, det)
			if (r == nil) {
				return nil
			} else {
				return xalT18ConsListP(alTail(cs), ivars, eparams, alTail(r))
			}
		} else {
			return nil
		}
	}
}

// Checks the determination rule: every listed effect parameter appears in `det`.
func xalT18AllDetP(eparams XalStrlist, det XalStrset) bool {
	if (eparams == nil) {
		return true
	} else if alHas(det, alHead(eparams)) {
		return xalT18AllDetP(alTail(eparams), det)
	} else {
		return nil
	}
}

// Validates index 6 of `__xa_impl_meta2`: `(:eff ("!e" ...) (E1 ...) (("<trait>" "<tyarg>" ... E ...) ...))`.
func xalT18ImplEffP(slot any, ivars XalStrlist) bool {
	return (pairp(slot) &&
		alTruthy(xalXifProperListP(slot)) &&
		(xalListLen(slot) == 4) &&
		alTruthy(xalT18EffKwP(nth(0, slot))) &&
		alTruthy(xalT18EffVarsP(nth(1, slot))) &&
		alTruthy(xalT15DistinctP(nth(1, slot), map[any]any{})) &&
		(pairp(nth(1, slot)) || pairp(nth(2, slot))) &&
		alTruthy(xalT18EffArgsP(nth(2, slot), nth(1, slot))) &&
		alTruthy(func() any {
			r := xalT18ConsListP(nth(3, slot), ivars, nth(1, slot), map[any]any{})
			return alAnd((!(r == nil)), func() any { return xalT18AllDetP(nth(1, slot), alTail(r)) })
		}()))
}

// True when a parsed XIF1 metadata text is a 9-element `__xa_trait_meta2` or 7-element `__xa_impl_meta2`.
func xalT18MetaNeedsMarkerP(m string) bool {
	h := xalT15MetaHead(m)
	if (!(alEqual(h, "__xa_trait_meta2") || alEqual(h, "__xa_impl_meta2"))) {
		return nil
	} else {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1)) && pairp(alHead(alAt(r, 1))))) {
			return nil
		} else {
			n := xalListLen(alHead(alAt(r, 1)))
			return ((alEqual(h, "__xa_trait_meta2") && (n == 9)) || (alEqual(h, "__xa_impl_meta2") && (n == 7)))
		}
	}
}

// Scans one interface's metadata list to verify whether any record requires the `t18` feature marker.
func xalT18MetasNeedMarkerP(ms XalStrlist) bool {
	if (ms == nil) {
		return nil
	} else if alTruthy(xalT18MetaNeedsMarkerP(alHead(ms))) {
		return true
	} else {
		return xalT18MetasNeedMarkerP(alTail(ms))
	}
}

// Interface-level gate: 9-element `trait2` and 7-element `impl2` records are accepted only with `(__xa_xif_feat "t18")`.
func xalT18IfaceMetaOkP(metas XalStrlist) bool {
	if alTruthy(xalT15MemberP("(__xa_xif_feat \"t18\")", metas)) {
		return true
	} else {
		return (!alTruthy(xalT18MetasNeedMarkerP(metas)))
	}
}

// True for a `!`-prefixed effect symbol allowed inside a list effect argument (valid cap or effect var, not `!pure`).
func xalT18EffListSymP(x any) bool {
	return (symbolp(x) &&
		(!(x == nil)) &&
		alTruthy(func() any {
			raw := alStr(x)
			return alAnd(
				(alLen(raw) >= 2),
				func() any {
					return alAnd(
						(alAt(raw, 0) == 33),
						func() any {
							return alAnd(
								(stringFind(raw, "/", 0) < 0),
								func() any {
									return func() any {
										low := stringDowncase(alSub(raw, 1, alLen(raw)))
										return ((!(alEqual(low, "pure"))) && (!(alEqual(low, "unique"))) && (!alTruthy(xalT18FbipBaseP(low))))
									}()
								},
							)
						},
					)
				},
			)
		}()))
}

// True for a non-empty proper list of effect symbols such as `(!io !fs)` in a stub constraint header.
func xalT18HdrEffListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT18EffListSymP(alHead(xs))) {
		return xalT18HdrEffListP(alTail(xs))
	} else {
		return nil
	}
}

// Validates arguments of a parenthesized generic header entry, allowing list effect args like `(!io !fs)`.
func xalT18HdrEntryArgsP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if ((symbolp(alHead(xs)) && (!(alHead(xs) == nil))) ||
		(pairp(alHead(xs)) &&
			alTruthy(xalXifProperListP(alHead(xs))) &&
			alTruthy(xalT18HdrEffListP(alHead(xs))))) {
		return xalT18HdrEntryArgsP(alTail(xs))
	} else {
		return nil
	}
}

// True for the `dyn` type head symbol in an XIF1 signature stub.
func xalT18DynHeadP(h any) bool {
	return (symbolp(h) && (!(h == nil)) && alEqual(stringDowncase(alStr(h)), "dyn"))
}

// True for a plain trait or associated-type name symbol (non-nil, not `t`, no leading `:`, `!`, or space).
func xalT18TraitSymP(x any) bool {
	return (symbolp(x) &&
		(!(x == nil)) &&
		(!(alEq(x, true))) &&
		alTruthy(func() any {
			s := alStr(x)
			return ((alLen(s) > 0) && (!(alAt(s, 0) == 58)) && (!(alAt(s, 0) == 33)) && (!(alAt(s, 0) == 32)))
		}()))
}

// True for one effect symbol inside `(dyn ...)`, rejecting `!dyn`, `!unique`, FBIP bases, and `!pure` in lists.
func xalT18DynEffSymP(x any, allowPure bool) bool {
	return (symbolp(x) &&
		(!(x == nil)) &&
		alTruthy(func() any {
			raw := alStr(x)
			return alAnd(
				(alLen(raw) >= 2),
				func() any {
					return alAnd(
						(alAt(raw, 0) == 33),
						func() any {
							return alAnd(
								(stringFind(raw, "/", 0) < 0),
								func() any {
									return func() any {
										low := stringDowncase(alSub(raw, 1, alLen(raw)))
										if alEqual(low, "pure") {
											return allowPure
										} else if (alEqual(low, "dyn") || alEqual(low, "unique") || alTruthy(xalT18FbipBaseP(low))) {
											return nil
										} else {
											return true
										}
									}()
								},
							)
						},
					)
				},
			)
		}()))
}

// True for a non-empty proper list of distinct valid `dyn` effect symbols (e.g. `(!fs)` or `(!fs !io)`).
func xalT18DynEffListP(xs any, seen XalStrset) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT18DynEffSymP(alHead(xs), nil)) {
		k := stringDowncase(alStr(alHead(xs)))
		if alHas(seen, k) {
			return nil
		} else {
			return xalT18DynEffListP(alTail(xs), alPut(seen, k, true))
		}
	} else {
		return nil
	}
}

// True for one effect argument in a `(dyn (<trait> <E> ...))` type: `!pure`, `!cap`/`!e`, or `(!c ...)`.
func xalT18DynEffArgP(x any) bool {
	return (alTruthy(xalT18DynEffSymP(x, true)) ||
		(pairp(x) && alTruthy(xalXifProperListP(x)) && alTruthy(xalT18DynEffListP(x, map[any]any{}))))
}

// True for an associated-type binding `(= (<Assoc>) T)` inside a `(dyn ...)` spec.
func xalT18DynAssocP(x any) bool {
	return (pairp(x) &&
		alTruthy(xalXifProperListP(x)) &&
		(xalListLen(x) == 3) &&
		symbolp(nth(0, x)) &&
		(!(nth(0, x) == nil)) &&
		alEqual(alStr(nth(0, x)), "=") &&
		pairp(nth(1, x)) &&
		alTruthy(xalXifProperListP(nth(1, x))) &&
		(xalListLen(nth(1, x)) == 1) &&
		alTruthy(xalT18TraitSymP(alHead(nth(1, x)))) &&
		(!(nth(2, x) == nil)))
}

// Validates the tail `<E> ... (= (<A>) T) ...` of a `(dyn (<trait> ...))` type with no duplicate associated types.
func xalT18DynItemsP(xs any, inAssocs bool, seen XalStrset) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT18DynAssocP(alHead(xs))) {
		k := stringDowncase(alStr(alHead(nth(1, alHead(xs)))))
		if alHas(seen, k) {
			return nil
		} else {
			return xalT18DynItemsP(alTail(xs), true, alPut(seen, k, true))
		}
	} else if ((!alTruthy(inAssocs)) && alTruthy(xalT18DynEffArgP(alHead(xs)))) {
		return xalT18DynItemsP(alTail(xs), nil, seen)
	} else {
		return nil
	}
}

// Validates a `(dyn <trait>)` or `(dyn (<trait> <E> ... (= (<A>) T) ...))` type in an XIF1 signature stub.
func xalT18DynTypeP(x any) bool {
	return (pairp(x) &&
		alTruthy(xalXifProperListP(x)) &&
		(xalListLen(x) == 2) &&
		alTruthy(xalT18DynHeadP(alHead(x))) &&
		alTruthy(func() any {
			spec := nth(1, x)
			return alOr(
				xalT18TraitSymP(spec),
				func() any {
					return alAnd(
						pairp(spec),
						func() any {
							return alAnd(
								xalXifProperListP(spec),
								func() any {
									return alAnd(
										xalT18TraitSymP(alHead(spec)),
										func() any {
											return xalT18DynItemsP(alTail(spec), nil, map[any]any{})
										},
									)
								},
							)
						},
					)
				},
			)
		}()))
}

// Pushes every associated-type RHS inside a validated `(dyn ...)` form onto `rem` for nested type checking.
func xalT18DynPushItems(xs any, rem any) any {
	if (!pairp(xs)) {
		return rem
	} else if alTruthy(xalT18DynAssocP(alHead(xs))) {
		return xalT18DynPushItems(alTail(xs), alCons(nth(2, alHead(xs)), rem))
	} else {
		return xalT18DynPushItems(alTail(xs), rem)
	}
}

// Collects nested type expressions from a validated `(dyn ...)` type onto `rem`.
func xalT18DynPushTypes(x any, rem any) any {
	spec := nth(1, x)
	if pairp(spec) {
		return xalT18DynPushItems(alTail(spec), rem)
	} else {
		return rem
	}
}

// Positive and negative checks for Wave-T18 Pillar B feature markers, 9-element trait2, and 7-element impl2 records.
func xalT18StMeta() *string {
	tr8c := "(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s) (\"m\" str)) i64 (\"!io\") nil)) nil nil nil)"
	tr9 := "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))"
	im6 := "(__xa_impl_meta2 \"store\" (\"mem\") ((\"store-get\" \"__xat_impl_store_mem_storez2dget\")) nil nil)"
	im7c := "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))"
	im7p := "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))"
	im7b := "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") (\"!e\") ((\"store\" \"s\" \"!e\"))))"
	im7m := "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\" \"!io\")) ((\"store\" \"s\" (\"!e\")))))"
	tgen := "(__xa_tgen_meta \"lookup\" t (defun (lookup a !e :where (store a !e)) ((st a) (k str)) -> str !e (let ((v (store-get st k))) (if v v \"\"))) nil (\"store-get\"))"
	bad := []any{
		"(__xa_xif_feat \"t99\")",
		"(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s)) i64 (\"!x\") nil)) nil nil nil)",
		"(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"bogus\")))",
		"(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\" \"!e\") (\"co\" \"inv\")))",
		"(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!x\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))",
		"(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!io\") (\"co\")))",
		"(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!vec\") (\"co\")))",
		"(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff () ()))",
		"(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\" \"inv\")))",
		"(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) nil))",
		"(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"show\" \"s\"))))",
		"(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\") (\"!e\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
		"(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\") (\":where\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
		"(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!io\" \"!fs\")) nil))",
		"(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!fs\" \"!fs\")) nil))",
		"(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!pure\")) nil))",
		"(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!x\")) nil))",
		"(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"z\" (\"!e\")))))",
		"(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil nil nil))",
	}
	if (!(alTruthy(xalXifValidMetaP("(__xa_xif_feat \"t15\")")) &&
		alTruthy(xalXifValidMetaP("(__xa_xif_feat \"t18\")")) &&
		(xalXifMetaDupKey("(__xa_xif_feat \"t18\")") == nil))) {
		return "Self-test failed: Wave-T18 feature marker validation or dup key"
	} else if (!(alTruthy(xalXifValidMetaP(tr8c)) &&
		alTruthy(xalXifValidMetaP(tr9)) &&
		alTruthy(xalXifValidMetaP(im6)) &&
		alTruthy(xalXifValidMetaP(im7c)) &&
		alTruthy(xalXifValidMetaP(im7p)) &&
		alTruthy(xalXifValidMetaP(im7b)) &&
		alTruthy(xalXifValidMetaP(im7m)) &&
		alTruthy(xalXifValidMetaP(tgen)))) {
		return "Self-test failed: Wave-T18 rejected a well-formed trait2/impl2/tgen record"
	} else if alTruthy(xalStAnyValidMetaP(bad)) {
		return "Self-test failed: Wave-T18 accepted a malformed meta2 or feature record"
	} else if (!(alEqual(xalXifTraitMethodsOf([]any{tr9}, nil), []any{alCons("store-get", "store")}))) {
		return "Self-test failed: 9-element trait2 members were not collected"
	} else {
		return nil
	}
}

// Interface-level marker gating, overlap invariance over index 6, `:where` list effect args, and `(dyn ...)` stubs.
func xalT18StIface() *string {
	tr9 := "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))"
	im6 := "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil)"
	im7 := "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))"
	xifOk := bytesConcat(
		[]any{
			"XIF1\nM (__xa_xif_feat \"t15\")\nM (__xa_xif_feat \"t18\")\nM ",
			tr9,
			"\nM ",
			im7,
			"\nS lookup 2 (def (lookup a !e) ((st a) (k str)) -> str !e nil)\n",
		},
	)
	xifNoT18Tr := bytesConcat([]any{"XIF1\nM (__xa_xif_feat \"t15\")\nM ", tr9, "\n"})
	xifNoT18Im := bytesConcat([]any{"XIF1\nM (__xa_xif_feat \"t15\")\nM ", im7, "\n"})
	imap := alPut(alPut(map[any]any{}, 0, []any{nil, []any{im6}}), 1, []any{nil, []any{im7}})
	paths := []any{"u1.xao", "u2.xao"}
	if alTruthy(xalErrOf(xalXifParse(xifOk))) {
		return "Self-test failed: XIF1 rejected a valid Wave-T18 interface with t18 marker"
	} else if (!(alTruthy(xalErrOf(xalXifParse(xifNoT18Tr))) && alTruthy(xalErrOf(xalXifParse(xifNoT18Im))))) {
		return "Self-test failed: XIF1 accepted a 9-element trait2 or 7-element impl2 without the t18 marker"
	} else if (!(alTruthy(xalStHasP(xalT15OverlapCheck(0, 2, imap, paths, nil), "overlapping impls of trait store")))) {
		return "Self-test failed: overlap pass failed to detect overlap between 6-element and 7-element impl2"
	} else if (!(alTruthy(xalXifValidStubP(
			"lookup",
			"(def (lookup a !e :where (Store a !e)) ((st a) (k str)) -> str !e nil)",
		)) &&
		alTruthy(xalXifValidStubP(
			"lookup",
			"(def (lookup a :where (Store a (!io !fs))) ((st a) (k str)) -> str (!io !fs) nil)",
		)) &&
		alTruthy(xalXifHdrTparamP(alHead(alAt(tryParseLisp("(Store a (!io !fs))"), 1)))))) {
		return "Self-test failed: XIF1 rejected :where effect args in generic stub header"
	} else if (!(alTruthy(xalXifValidStubP(
			"total",
			"(def total ((xs (list (dyn (source (!fs))))) (k str)) -> i64 !fs nil)",
		)) &&
		alTruthy(xalXifValidStubP("mk", "(def mk () -> (dyn (source !pure)) nil)")) &&
		alTruthy(xalXifValidStubP(
			"it",
			"(def (it !e) ((x (dyn (m/iter !e (= (item) (record (:k i64))))))) -> i64 !e nil)",
		)) &&
		alTruthy(xalXifValidStubP("bare", "(def bare ((x (dyn show))) -> str nil)")) &&
		alTruthy(xalXifValidStubP("param-dyn", "(def param-dyn ((dyn i64)) -> i64 nil)")))) {
		return "Self-test failed: XIF1 rejected a valid (dyn ...) type in a signature stub"
	} else if (alTruthy(xalXifValidStubP("bad1", "(def bad1 ((x (dyn))) -> i64 nil)")) ||
		alTruthy(xalXifValidStubP("bad2", "(def bad2 ((x (dyn (source !dyn)))) -> i64 nil)")) ||
		alTruthy(xalXifValidStubP("bad3", "(def bad3 ((x (dyn (source (!pure))))) -> i64 nil)")) ||
		alTruthy(xalXifValidStubP("bad4", "(def bad4 ((x (dyn (source (= (item) i64) !fs)))) -> i64 nil)")) ||
		alTruthy(xalXifValidStubP(
			"bad5",
			"(def bad5 ((x (dyn (source (= (item) i64) (= (item) str))))) -> i64 nil)",
		)) ||
		alTruthy(xalXifValidStubP("bad6", "(def bad6 ((x (dyn (source (= (item) (record (:k))))))) -> i64 nil)"))) {
		return "Self-test failed: XIF1 accepted a malformed (dyn ...) type in a signature stub"
	} else {
		return nil
	}
}

// Runs all Wave-T18 Pillar B linker self-tests, returning the first failure message or nil.
func xalRunSelfTestT18() *string {
	return alOr(xalT18StMeta(), func() any { return xalT18StIface() })
}

