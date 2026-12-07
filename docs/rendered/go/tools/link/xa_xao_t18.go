// [Alien pure view (go) | 28 fns, 0 structs | 1 effectful]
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

