// [Alien pure view (go) | 205 fns, 0 structs | 68 effectful]
// effects: sys-exec=14, spawn=2
package alien

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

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
func alVecGetOr(v any, i any, d any) any {
	xs, ok := v.([]any)
	if !ok {
		panic("vec-get-or: expected vec")
	}
	var idx int64
	switch iv := i.(type) {
	case int64:
		idx = iv
	case int:
		idx = int64(iv)
	default:
		panic("vec-get-or: expected integer index")
	}
	if idx < 0 {
		idx += int64(len(xs))
	}
	if idx < 0 || idx >= int64(len(xs)) {
		return d
	}
	return xs[idx]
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
func alIsVec(x any) bool { _, ok := x.([]any); return ok }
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
func alApply(fn any, args any) any { _ = args; return fn }
func alRecv() any { return nil }
func alValues(xs ...any) []any { return xs }

// Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning.
func xalMacTolower(c int64) int64 {
	if ((c >= 65) && (c <= 90)) {
		return alWrap((c + 32))
	} else {
		return c
	}
}

// Check whether a byte terminates a Lisp symbol token during defmacro prescanning.
func xalMacDelimP(c int64) bool {
	return ((c <= 32) ||
		(c == 40) ||
		(c == 41) ||
		(c == 59) ||
		(c == 34) ||
		(c == 39) ||
		(c == 44) ||
		(c == 96))
}

// Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search.
func xalMacSkipCmt(s string, i int64, n int64) int64 {
	nl := bytesFindByte(s, i, 10)
	if (nl < 0) {
		return n
	} else {
		return nl
	}
}

// Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning.
func xalMacSkipStr(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else {
		c := alAt(s, i)
		if (c == 34) {
			return alWrap((i + 1))
		} else if ((c == 92) && (alWrap((i + 1)) < n)) {
			return xalMacSkipStr(s, alWrap((i + 2)), n)
		} else {
			return xalMacSkipStr(s, alWrap((i + 1)), n)
		}
	}
}

// Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword.
func xalMacMatchAtP(s string, i int64, n int64) bool {
	return ((alWrap((i + 8)) <= n) &&
		(xalMacTolower(alAt(s, i)) == 100) &&
		(xalMacTolower(alAt(s, alWrap((i + 1)))) == 101) &&
		(xalMacTolower(alAt(s, alWrap((i + 2)))) == 102) &&
		(xalMacTolower(alAt(s, alWrap((i + 3)))) == 109) &&
		(xalMacTolower(alAt(s, alWrap((i + 4)))) == 97) &&
		(xalMacTolower(alAt(s, alWrap((i + 5)))) == 99) &&
		(xalMacTolower(alAt(s, alWrap((i + 6)))) == 114) &&
		(xalMacTolower(alAt(s, alWrap((i + 7)))) == 111) &&
		((alWrap((i + 8)) == n) || alTruthy(xalMacDelimP(alAt(s, alWrap((i + 8)))))))
}

// Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning.
func xalMacBarUnesc(c int64) int64 {
	if (c == 110) {
		return 10
	} else if (c == 116) {
		return 9
	} else if (c == 114) {
		return 13
	} else if (c == 34) {
		return 34
	} else if (c == 92) {
		return 92
	} else {
		return c
	}
}

// Return the expected lowercase ASCII byte at offset pos of 'defmacro'.
func xalMacDefmacroByte(pos int64) int64 {
	if (pos == 0) {
		return 100
	} else if (pos == 1) {
		return 101
	} else if (pos == 2) {
		return 102
	} else if (pos == 3) {
		return 109
	} else if (pos == 4) {
		return 97
	} else if (pos == 5) {
		return 99
	} else if (pos == 6) {
		return 114
	} else if (pos == 7) {
		return 111
	} else {
		return -1
	}
}

// Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'.
func xalMacScanBar(s string, idx int64, n int64, pos int64, ok bool) struct{ Head bool; Tail int64 } {
	if (idx >= n) {
		return struct{ Head bool; Tail int64 }{Head: nil, Tail: n}
	} else {
		c := alAt(s, idx)
		if (c == 124) {
			return struct{ Head bool; Tail int64 }{Head: alAnd(ok, func() any { return (pos == 8) }), Tail: alWrap((idx + 1))}
		} else if (c == 92) {
			if (alWrap((idx + 1)) >= n) {
				return struct{ Head bool; Tail int64 }{Head: nil, Tail: n}
			} else {
				uc := xalMacBarUnesc(alAt(s, alWrap((idx + 1))))
				nok := alAnd(ok, func() any { return ((pos < 8) && (xalMacTolower(uc) == xalMacDefmacroByte(pos))) })
				return xalMacScanBar(s, alWrap((idx + 2)), n, alWrap((pos + 1)), nok)
			}
		} else {
			nok := alAnd(ok, func() any { return ((pos < 8) && (xalMacTolower(c) == xalMacDefmacroByte(pos))) })
			return xalMacScanBar(s, alWrap((idx + 1)), n, alWrap((pos + 1)), nok)
		}
	}
}

// Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro.
func xalMayHaveDefmacroLoop(s string, i int64, n int64, prevDelim bool) bool {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if (c == 59) {
			return xalMayHaveDefmacroLoop(s, xalMacSkipCmt(s, alWrap((i + 1)), n), n, true)
		} else if (c == 34) {
			return xalMayHaveDefmacroLoop(s, xalMacSkipStr(s, alWrap((i + 1)), n), n, true)
		} else if (alTruthy(prevDelim) && (c == 124)) {
			res := xalMacScanBar(s, alWrap((i + 1)), n, 0, true)
			if alTruthy(alHead(res)) {
				return true
			} else {
				return xalMayHaveDefmacroLoop(s, alTail(res), n, true)
			}
		} else if alTruthy(xalMacDelimP(c)) {
			return xalMayHaveDefmacroLoop(s, alWrap((i + 1)), n, true)
		} else if (alTruthy(prevDelim) && alTruthy(xalMacMatchAtP(s, i, n))) {
			return true
		} else {
			return xalMayHaveDefmacroLoop(s, alWrap((i + 1)), n, nil)
		}
	}
}

// Rule out ordinary macro-free units with native byte search before the exact lexical scan.
// A vertical bar keeps the slow path: escapes can spell defmacro without that byte substring.
// local
func xalMayHaveDefmacroP(s *string) bool {
	return (alTruthy(s) &&
		((bytesFindByte(s, 0, 124) >= 0) || (stringFind(stringDowncase(s), "defmacro", 0) >= 0)) &&
		alTruthy(func() any {
			n := alLen(s)
			return xalMayHaveDefmacroLoop(s, xalSkipShebang(s, n), n, true)
		}()))
}

// Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro.
// !caps: (!fs-ro !try)
func xalAnyHasDefmacroLoopWith(fstats any, srcMap any) (any, any) {
	if (fstats == nil) {
		return nil, nil
	} else {
		fs := alHead(fstats)
		idx := alAt(fs, 0)
		p := alAt(fs, 1)
		h16 := alAt(fs, 4)
		cached := func() any { if alTruthy(srcMap) { return alGet(srcMap, idx) }; return nil }()
		src := alOr(cached, func() any { return xalReadMatchingSource(p, h16) })
		if (src == nil) {
			return nil, alCat("Source changed during XAO build: ", p)
		} else if alTruthy(xalMayHaveDefmacroP(src)) {
			return true, nil
		} else {
			return xalAnyHasDefmacroLoopWith(alTail(fstats), srcMap)
		}
	}
}

// Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro.
// !caps: (!fs-ro !try)
func xalAnyHasDefmacroLoop(fstats any) any {
	return xalAnyHasDefmacroLoopWith(fstats, nil)
}

// Read every manifest unit source (reusing in-memory src-map when present, verified against scan-time SHA-256), returning digests and sources in order.
// !caps: (!fs-ro !try)
func xalPackageUnitSrcsLoopWith(fstats XalVeclist, srcMap any, shasRev XalStrlist, srcsRev XalStrlist) (any, any, any) {
	if (fstats == nil) {
		return reverse(shasRev), reverse(srcsRev), nil
	} else {
		fs := alHead(fstats)
		idx := alAt(fs, 0)
		p := alAt(fs, 1)
		h16 := alAt(fs, 4)
		cached := func() any { if alTruthy(srcMap) { return alGet(srcMap, idx) }; return nil }()
		src := alOr(cached, func() any { return xalReadMatchingSource(p, h16) })
		if (src == nil) {
			return nil, nil, alCat("Source changed during XAO build: ", p)
		} else {
			return xalPackageUnitSrcsLoopWith(alTail(fstats), srcMap, alCons(h16, shasRev), alCons(src, srcsRev))
		}
	}
}

// Read every manifest unit source (verified against its scan-time SHA-256), returning the digests and sources in order.
// !caps: (!fs-ro !try)
func xalPackageUnitSrcsLoop(fstats XalVeclist, shasRev XalStrlist, srcsRev XalStrlist) any {
	return xalPackageUnitSrcsLoopWith(fstats, nil, shasRev, srcsRev)
}

// Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items.
func xalPreludeMacroNamesLoop(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) && symbolp(alHead(it))) {
			tag := stringDowncase(alStr(alHead(it)))
			if (alEqual(tag, "xao-pre-item") &&
				pairp(alTail(it)) &&
				pairp(alTail(alTail(it))) &&
				(alTail(alTail(alTail(it))) == nil)) {
				form := nth(2, it)
				if (pairp(form) &&
					symbolp(alHead(form)) &&
					alEqual(stringDowncase(alStr(alHead(form))), "defmacro") &&
					pairp(alTail(form)) &&
					symbolp(nth(1, form))) {
					return xalPreludeMacroNamesLoop(alTail(items), alPut(acc, stringDowncase(alStr(nth(1, form))), true))
				} else {
					return xalPreludeMacroNamesLoop(alTail(items), acc)
				}
			} else if (alEqual(tag, "xao-pre-alias") ||
				(alEqual(tag, "xao-pre-types") && pairp(alTail(it)) && (alTail(alTail(it)) == nil)) ||
				(alEqual(tag, "xao-pre-mods") && pairp(alTail(it)) && (alTail(alTail(it)) == nil))) {
				return xalPreludeMacroNamesLoop(alTail(items), acc)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion.
// !caps: !try
func xalPreludeMacroNames(preTxt any) any {
	pr := xalDupParse(preTxt)
	if alTruthy(alHead(pr)) {
		return xalPreludeMacroNamesLoop(alTail(pr), map[any]any{})
	} else {
		return nil
	}
}

// Conservatively scan a unit's source for defmacro/module/import/__xam_*/escapes/control bytes or any macro name in pmset.
func xalUnitNeedsMexpLoop(s any, i any, n any, pmset any) any {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
			return xalUnitNeedsMexpLoop(s, bytesSkipWs(s, alWrap((i + 1))), n, pmset)
		} else if (c < 32) {
			return true
		} else if (c == 59) {
			return xalUnitNeedsMexpLoop(s, xalMacSkipCmt(s, alWrap((i + 1)), n), n, pmset)
		} else if (c == 34) {
			return xalUnitNeedsMexpLoop(s, xalMacSkipStr(s, alWrap((i + 1)), n), n, pmset)
		} else if ((c == 124) || (c == 92)) {
			return true
		} else if alTruthy(xalPrescanDelimP(c)) {
			return xalUnitNeedsMexpLoop(s, alWrap((i + 1)), n, pmset)
		} else {
			e := xalPrescanAtomEnd(s, i, n)
			if ((e < n) &&
				((alAt(s, e) == 124) ||
					(alAt(s, e) == 92) ||
					((alAt(s, e) < 32) && (!((alAt(s, e) == 9) || (alAt(s, e) == 10) || (alAt(s, e) == 13)))))) {
				return true
			} else {
				tok := stringDowncase(alSub(s, i, e))
				tl := alLen(tok)
				if (alEqual(tok, "defmacro") || alEqual(tok, "module") || alEqual(tok, "import")) {
					return true
				} else if ((tl >= 6) && alTruthy(stringEqAt(tok, 0, "__xam_"))) {
					return true
				} else if alHas(pmset, tok) {
					return true
				} else {
					return xalUnitNeedsMexpLoop(s, e, n, pmset)
				}
			}
		}
	}
}

// Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true).
func xalUnitNeedsMexpP(src any, pmset any) any {
	if ((pmset == nil) || (src == nil)) {
		return true
	} else {
		n := alLen(src)
		return xalUnitNeedsMexpLoop(src, xalSkipShebang(src, n), n, pmset)
	}
}

// Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit using narrow keys.
func xalXmePathNarrow(cacheDir string, compKey string, idx int64, srcSha string, typesSha string, macSha string, modsSha string) string {
	return xalPathJoin(
		cacheDir,
		alCat("xme_", xalSha256MultiHex([]any{compKey, "xme6", alStr(idx), srcSha, typesSha, macSha, modsSha}), ".xme"),
	)
}

// Index `(mname exps typs nullaries macs)` entries of `(xao-pre-mods (...))` into `lowercase-mname -> formatted-entry`.
func xalIndexPreModEntries(ents any, acc any) any {
	if (!pairp(ents)) {
		return acc
	} else {
		e := alHead(ents)
		return xalIndexPreModEntries(
			alTail(ents),
			func() any { if (pairp(e) && stringp(alHead(e))) { return alPut(acc, stringDowncase(alHead(e)), formatSexp(e)) }; return acc }(),
		)
	}
}

// Partition parsed macro prelude forms into `(types-sha mod-map all-mods-sha mac-items-sha)` for narrow `.xme` keys.
func xalSplitPreludeParts(items any, typesSha any, modMap any, allModsSha any, macAcc any) any {
	if (!pairp(items)) {
		return []any{typesSha, modMap, allModsSha, xalSha256MultiHex(reverse(macAcc))}
	} else {
		it := alHead(items)
		if (pairp(it) && symbolp(alHead(it))) {
			tag := stringDowncase(alStr(alHead(it)))
			if (alEqual(tag, "xao-pre-types") && pairp(alTail(it)) && (alTail(alTail(it)) == nil)) {
				return xalSplitPreludeParts(alTail(items), xalSha256Hex(formatSexp(it)), modMap, allModsSha, macAcc)
			} else if (alEqual(tag, "xao-pre-mods") && pairp(alTail(it)) && (alTail(alTail(it)) == nil)) {
				return xalSplitPreludeParts(
					alTail(items),
					typesSha,
					xalIndexPreModEntries(alHead(alTail(it)), modMap),
					xalSha256Hex(formatSexp(it)),
					macAcc,
				)
			} else {
				return xalSplitPreludeParts(
					alTail(items),
					typesSha,
					modMap,
					allModsSha,
					alCons(formatSexp(it), macAcc),
				)
			}
		} else {
			return xalSplitPreludeParts(
				alTail(items),
				typesSha,
				modMap,
				allModsSha,
				alCons(formatSexp(it), macAcc),
			)
		}
	}
}

// Parse `pre-txt` into its narrow-key prelude components; falls back cleanly to hashing full `pre-txt` if unparsable.
// !caps: !try
func xalSplitPrelude(preTxt string, preSha string) []any {
	pr := xalDupParse(preTxt)
	if alTruthy(alHead(pr)) {
		return xalSplitPreludeParts(alTail(pr), "", map[any]any{}, "", nil)
	} else {
		return []any{preSha, map[any]any{}, preSha, preSha}
	}
}

// Scan a unit's source for `(module ...)`, `(import M ...)`, and `M/...` references to modules in `mod-map`.
// Returns `(values has-mod-imp ref-set conservative-p)`.
func xalUnitModRefsLoop(s string, i int64, n int64, modMap map[string]string, afterLp bool, wantImp bool, hasMi bool, refs XalStrset) (any, any, any) {
	if (i >= n) {
		return hasMi, refs, nil
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
			return xalUnitModRefsLoop(s, bytesSkipWs(s, alWrap((i + 1))), n, modMap, afterLp, wantImp, hasMi, refs)
		} else if (c < 32) {
			return true, refs, true
		} else if (c == 59) {
			return xalUnitModRefsLoop(
				s,
				xalMacSkipCmt(s, alWrap((i + 1)), n),
				n,
				modMap,
				afterLp,
				wantImp,
				hasMi,
				refs,
			)
		} else if (c == 34) {
			return xalUnitModRefsLoop(s, xalMacSkipStr(s, alWrap((i + 1)), n), n, modMap, nil, nil, hasMi, refs)
		} else if ((c == 124) || (c == 92)) {
			return true, refs, true
		} else if (c == 40) {
			return xalUnitModRefsLoop(s, alWrap((i + 1)), n, modMap, true, nil, hasMi, refs)
		} else if alTruthy(xalPrescanDelimP(c)) {
			return xalUnitModRefsLoop(s, alWrap((i + 1)), n, modMap, nil, nil, hasMi, refs)
		} else {
			e := xalPrescanAtomEnd(s, i, n)
			if ((e < n) &&
				((alAt(s, e) == 124) ||
					(alAt(s, e) == 92) ||
					((alAt(s, e) < 32) && (!((alAt(s, e) == 9) || (alAt(s, e) == 10) || (alAt(s, e) == 13)))))) {
				return true, refs, true
			} else {
				tok := stringDowncase(alSub(s, i, e))
				sl := stringFind(tok, "/", 0)
				pfx := func() any { if (sl > 0) { return alSub(tok, 0, sl) }; return "" }()
				refs1 := func() any { if alTruthy(wantImp) { return alPut(refs, tok, true) }; return refs }()
				refs2 := func() any { if ((sl > 0) && alHas(modMap, pfx)) { return alPut(refs1, pfx, true) }; return refs1 }()
				isImp := alAnd(afterLp, func() any { return alEqual(tok, "import") })
				isMod := alAnd(afterLp, func() any { return alEqual(tok, "module") })
				return xalUnitModRefsLoop(
					s,
					e,
					n,
					modMap,
					nil,
					isImp,
					alOr(hasMi, func() any { return alOr(isImp, func() any { return isMod }) }),
					refs2,
				)
			}
		}
	}
}

// Compute narrow `(values unit-types-sha unit-mods-sha)` for one unit against `pre-parts`.
func xalUnitNarrowPreShas(src string, preParts []any) any {
	typesSha := alAt(preParts, 0)
	modMap := alAt(preParts, 1)
	allModsSha := alAt(preParts, 2)
	n := alLen(src)
	hasMi, refs, consP := xalUnitModRefsLoop(src, xalSkipShebang(src, n), n, modMap, nil, nil, nil, map[any]any{})
	if (!alTruthy(hasMi)) {
		return alValues("", "")
	} else if alTruthy(consP) {
		return alValues(typesSha, allModsSha)
	} else {
		ks := xalSortStrList(mapKeys(refs))
		ms := xalRefModEntriesLoop(ks, modMap, nil)
		return alValues(typesSha, func() any { if (ms == nil) { return "" }; return xalSha256MultiHex(ms) }())
	}
}

// Collect deterministic `"mname:entry"` strings for sorted referenced module names `ks`.
func xalRefModEntriesLoop(ks XalStrlist, modMap map[string]string, acc XalStrlist) XalStrlist {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		return xalRefModEntriesLoop(alTail(ks), modMap, alCons(alCat(k, ":", alMapGetOr(modMap, k, "")), acc))
	}
}

// Probe HMAC-authenticated .xme expanded units (keyed narrowly on imported module sigs + macro items, skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses.
// !caps: (!fs-ro !try)
func xalXmeCollectLoop(fstats XalVeclist, srcShas XalStrlist, srcs XalStrlist, pmset any, prePath string, preSha string, preParts []any, compKey string, cacheDir string, compilerBin string, secret string, queued XalStrset, jobsRev XalVeclist, entriesRev []any) (any, any) {
	if (fstats == nil) {
		return reverse(jobsRev), reverse(entriesRev)
	} else {
		fs := alHead(fstats)
		idx := alAt(fs, 0)
		p := alAt(fs, 1)
		sz := alAt(fs, 2)
		h16 := alAt(fs, 4)
		srcSha := alHead(srcShas)
		src := alHead(srcs)
		if (!(alTruthy(xalUnitNeedsMexpP(src, pmset)))) {
			return xalXmeCollectLoop(
				alTail(fstats),
				alTail(srcShas),
				alTail(srcs),
				pmset,
				prePath,
				preSha,
				preParts,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				queued,
				jobsRev,
				alCons(alCons(nil, fs), entriesRev),
			)
		} else {
			uTypesSha, uModsSha := xalUnitNarrowPreShas(src, preParts)
			xp := xalXmePathNarrow(cacheDir, compKey, idx, srcSha, uTypesSha, alAt(preParts, 3), uModsSha)
			need := ((!(alHas(queued, xp))) && (!(alTruthy(xalAuthenticP(secret, xp)))))
			queued2 := func() any { if alTruthy(need) { return alPut(queued, xp, true) }; return queued }()
			jobs2 := func() any {
				if alTruthy(need) {
					return alCons([]any{
						alSym("mexp"),
						compilerBin,
						p,
						prePath,
						[]any{cacheDir, idx, h16, srcSha, preSha, compKey},
						xp,
						sz,
						secret,
					}, jobsRev)
				} else {
					return jobsRev
				}
			}()
			return xalXmeCollectLoop(
				alTail(fstats),
				alTail(srcShas),
				alTail(srcs),
				pmset,
				prePath,
				preSha,
				preParts,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				queued2,
				jobs2,
				alCons(alCons(true, xp), entriesRev),
			)
		}
	}
}

// Authenticate and hash cached .xme expanded units while collecting per-unit wave-defined macro and unqualified
// import owners from each authenticated `.xme` header and passing skipped no-op unit fstats through directly.
// !caps: (!fs-ro !try)
func xalXmeLoadFstats(entries []any, secret string, idx int64, pathsRev XalStrlist, fstatsRev XalVeclist, mowners map[string]int64, iowners map[string]int64) (any, any, any, any, any) {
	if (entries == nil) {
		return reverse(pathsRev), reverse(fstatsRev), mowners, iowners, nil
	} else {
		ent := alHead(entries)
		if (alHead(ent) == nil) {
			fs := alTail(ent)
			return xalXmeLoadFstats(
				alTail(entries),
				secret,
				alWrap((idx + 1)),
				alCons(alAt(fs, 1), pathsRev),
				alCons(fs, fstatsRev),
				mowners,
				iowners,
			)
		} else {
			xp := alTail(ent)
			txt := xalReadAuthentic(secret, xp)
			if (txt == nil) {
				return nil, nil, map[any]any{}, map[any]any{}, alCat("Cannot read cached macro expansion: ", xp)
			} else {
				meta := xalParseXmeMeta(txt)
				if (meta == nil) {
					return nil, nil, map[any]any{}, map[any]any{}, alCat("Malformed cached macro expansion metadata: ", xp)
				} else {
					return xalXmeLoadFstats(
						alTail(entries),
						secret,
						alWrap((idx + 1)),
						alCons(xp, pathsRev),
						alCons([]any{idx, xp, alLen(txt), 0, xalHash16(txt)}, fstatsRev),
						xalPutOwner(alHead(meta), idx, mowners),
						xalPutOwner(alTail(meta), idx, iowners),
					)
				}
			}
		}
	}
}

// Compute the per-unit prelude slice cache path (`xpu_<sha256>.xpu`), mixing unit index only when `defmacro` may appear.
func xalUprePath(cacheDir string, compKey string, idx int64, srcSha string, mayMac bool) string {
	parts := func() any { if alTruthy(mayMac) { return []any{compKey, "xpu4", alStr(idx), srcSha} }; return []any{compKey, "xpu4", srcSha} }()
	return xalPathJoin(cacheDir, alCat("xpu_", xalSha256MultiHex(parts), ".xpu"))
}

// Validate and parse one cached `(xao-unit-pre types mods has-exp self-items need-full pub-defs ext-refs)` record.
// !caps: !try
func xalParseUpre(txt string) any {
	r := tryParseLisp(txt)
	if (alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1)) && (alTail(alAt(r, 1)) == nil)) {
		f := alHead(alAt(r, 1))
		if (pairp(f) &&
			alTruthy(xalXifProperListP(f)) &&
			(xalListLen(f) == 8) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "xao-unit-pre")) {
			return f
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Clean up temporary files created by a failed or aborted `'upre` job.
// !caps: !fs
func xalCleanupUpreTmps(job []any, ts string) any {
	meta := alAt(job, 4)
	cdir := alAt(meta, 0)
	idx := alAt(meta, 1)
	suffix := alCat("p", alStr(idx), "_", ts, ".aln")
	sysUnlink(xalPathJoin(cdir, alCat(".tmp_upresrc_", suffix)))
	sysUnlink(xalPathJoin(cdir, alCat(".tmp_upreout_", suffix)))
	return xalCleanupAtomicTmps(alAt(job, 5), alCat("upre", alStr(idx)), ts)
}

// Execute a `'upre` job: verify source, run `xa-xao-unit-prelude-slice`, validate, and HMAC-cache `.xpu`.
// !caps: (!io !fs !exec)
func xalExecUpreJobNt(job []any, ts string) any {
	comp := alAt(job, 1)
	srcPath := alAt(job, 2)
	meta := alAt(job, 4)
	out := alAt(job, 5)
	secret := alAt(job, 7)
	cdir := alAt(meta, 0)
	idx := alAt(meta, 1)
	srcH16 := alAt(meta, 2)
	srcSha := alAt(meta, 3)
	source := xalReadMatchingSourceNotry(srcPath, srcH16)
	suffix := alCat("p", alStr(idx), "_", ts, ".aln")
	srcTmp := xalPathJoin(cdir, alCat(".tmp_upresrc_", suffix))
	outTmp := xalPathJoin(cdir, alCat(".tmp_upreout_", suffix))
	if ((source == nil) || (!(alEqual(xalSha256Hex(source), srcSha)))) {
		return alCat("Source changed during XAO build: ", srcPath)
	} else {
		bytesWriteFile(source, srcTmp, 420)
		res := sysExec(
			[]any{
				comp,
				"--call",
				"xa-xao-unit-prelude-slice",
				"--aln-file-arg",
				srcTmp,
				"--arg",
				alStr(idx),
				"--format-program",
				"--out",
				outTmp,
			},
			"",
		)
		rc := alHead(res)
		sysUnlink(srcTmp)
		if (!(rc == 0)) {
			sysUnlink(outTmp)
			if alTruthy(xalXao6MissingErrP(alHead(alTail(res)), nth(2, res))) {
				return "__xal_upre_unsupported__"
			} else {
				return bytesConcat(
					[]any{
						"Compiler failed for ",
						srcPath,
						" (prelude slice, rc=",
						alStr(rc),
						"):\nstdout: ",
						xalTailStr(alHead(alTail(res)), 800),
						"\nstderr: ",
						xalTailStr(nth(2, res), 800),
					},
				)
			}
		} else {
			st := sysStat(outTmp)
			if ((st == nil) || (alHead(st) <= 0)) {
				sysUnlink(outTmp)
				return alCat("Compiler produced empty prelude slice for ", srcPath)
			} else {
				txt := readFile(outTmp)
				sysUnlink(outTmp)
				if (xalParseUpre(txt) == nil) {
					return alCat("Compiler produced malformed prelude slice for ", srcPath)
				} else if alTruthy(xalAtomicWriteAuthTs(secret, txt, out, 420, alCat("upre", alStr(idx)), ts)) {
					return nil
				} else {
					return alCat("Failed writing prelude slice for ", srcPath)
				}
			}
		}
	}
}

// Probe cached per-unit `.xpu` slices and queue parallel `'upre` jobs for misses.
// !caps: (!fs-ro !try)
func xalUpreCollectLoop(fstats XalVeclist, srcShas XalStrlist, srcs XalStrlist, compKey string, cacheDir string, compilerBin string, secret string, queued XalStrset, jobsRev XalVeclist, entriesRev []any) (any, any) {
	if (fstats == nil) {
		return reverse(jobsRev), reverse(entriesRev)
	} else {
		fs := alHead(fstats)
		idx := alAt(fs, 0)
		p := alAt(fs, 1)
		sz := alAt(fs, 2)
		h16 := alAt(fs, 4)
		srcSha := alHead(srcShas)
		src := alHead(srcs)
		xp := xalUprePath(cacheDir, compKey, idx, srcSha, xalMayHaveDefmacroP(src))
		hit := xalReadAuthentic(secret, xp)
		if alTruthy(hit) {
			return xalUpreCollectLoop(
				alTail(fstats),
				alTail(srcShas),
				alTail(srcs),
				compKey,
				cacheDir,
				compilerBin,
				secret,
				queued,
				jobsRev,
				alCons(alCons(alSym("hit"), hit), entriesRev),
			)
		} else {
			need := (!(alHas(queued, xp)))
			queued2 := func() any { if alTruthy(need) { return alPut(queued, xp, true) }; return queued }()
			jobs2 := func() any { if alTruthy(need) { return alCons([]any{alSym("upre"), compilerBin, p, nil, []any{cacheDir, idx, h16, srcSha}, xp, sz, secret}, jobsRev) }; return jobsRev }()
			return xalUpreCollectLoop(
				alTail(fstats),
				alTail(srcShas),
				alTail(srcs),
				compKey,
				cacheDir,
				compilerBin,
				secret,
				queued2,
				jobs2,
				alCons(alCons(alSym("miss"), xp), entriesRev),
			)
		}
	}
}

// Merge `(name arity)` type pairs into `tmap` (last definition wins, matching `xa-xao-prescan-types`).
func xalUpreMergeTypes(ts any, tmap any) any {
	if (!pairp(ts)) {
		return tmap
	} else {
		e := alHead(ts)
		nm := func() any { if (pairp(e) && stringp(alHead(e))) { return stringDowncase(alHead(e)) }; return "" }()
		return xalUpreMergeTypes(
			alTail(ts),
			func() any { if (alLen(nm) == 0) { return tmap }; return alPut(tmap, nm, e) }(),
		)
	}
}

// Convert a merged type-entry map into a deterministically sorted list of `(name arity)` pairs.
func xalUpreTypesList(ks XalStrlist, tmap any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		return xalUpreTypesList(alTail(ks), tmap, alCons(alGet(tmap, alHead(ks)), acc))
	}
}

// Insert a list of lowercase symbol names into a set map.
func xalUprePutStrs(xs any, acc any) any {
	if (!pairp(xs)) {
		return acc
	} else {
		return xalUprePutStrs(
			alTail(xs),
			func() any { if stringp(alHead(xs)) { return alPut(acc, stringDowncase(alHead(xs)), true) }; return acc }(),
		)
	}
}

// Insert qualified `mname/exp` names for each module's export list into `pub-set`.
func xalUprePutModPubs(ms any, pubSet any) any {
	if (!pairp(ms)) {
		return pubSet
	} else {
		e := alHead(ms)
		mnm := func() any { if (pairp(e) && stringp(alHead(e))) { return stringDowncase(alHead(e)) }; return "" }()
		exps := func() any { if (pairp(e) && pairp(alTail(e))) { return alHead(alTail(e)) }; return nil }()
		return xalUprePutModPubs(
			alTail(ms),
			func() any { if (alLen(mnm) == 0) { return pubSet }; return xalUprePutModExps(mnm, exps, pubSet) }(),
		)
	}
}

// Insert `mnm/exp` and `@t:mnm/exp` entries for one module's export list into `pub-set`.
func xalUprePutModExps(mnm string, exps any, pubSet any) any {
	if (!pairp(exps)) {
		return pubSet
	} else {
		return xalUprePutModExps(
			mnm,
			alTail(exps),
			func() any {
				if stringp(alHead(exps)) {
					q := alCat(mnm, "/", stringDowncase(alHead(exps)))
					return alPut(alPut(pubSet, q, true), alCat("@t:", q), true)
				} else {
					return pubSet
				}
			}(),
		)
	}
}

// Return true if any external macro reference in `refs` matches a public definition in `pub-set`.
func xalUpreRefsHitPubP(refs XalStrlist, pubSet any) bool {
	if (refs == nil) {
		return nil
	} else if alHas(pubSet, alHead(refs)) {
		return true
	} else {
		return xalUpreRefsHitPubP(alTail(refs), pubSet)
	}
}

// Merge `(mname exps typs nullaries macs)` entries from one unit slice, rejecting duplicate module names.
func xalUpreMergeMods(ms any, seen any, accRev any) (any, any, any) {
	if (!pairp(ms)) {
		return seen, accRev, nil
	} else {
		e := alHead(ms)
		nm := func() any { if (pairp(e) && stringp(alHead(e))) { return stringDowncase(alHead(e)) }; return "" }()
		if (alLen(nm) == 0) {
			return xalUpreMergeMods(alTail(ms), seen, accRev)
		} else if alHas(seen, nm) {
			return seen, accRev, alCat("Module error: duplicate module ", nm)
		} else {
			return xalUpreMergeMods(alTail(ms), alPut(seen, nm, true), alCons(e, accRev))
		}
	}
}

// Merge self-contained `xao-pre-item`/`xao-pre-alias` items, flagging duplicate exported macro names as `dup-p`.
func xalUpreMergeItems(items any, mseen any, accRev any, dupP any) (any, any, any) {
	if (!pairp(items)) {
		return mseen, accRev, dupP
	} else {
		it := alHead(items)
		isMac := alAnd(
			pairp(it),
			func() any {
				return alAnd(
					symbolp(alHead(it)),
					func() any {
						return alAnd(
							alEqual(stringDowncase(alStr(alHead(it))), "xao-pre-item"),
							func() any {
								return alAnd(
									pairp(alTail(it)),
									func() any {
										return alAnd(
											pairp(alTail(alTail(it))),
											func() any {
												return func() any {
													fm := nth(2, it)
													return (pairp(fm) &&
														symbolp(alHead(fm)) &&
														alEqual(stringDowncase(alStr(alHead(fm))), "defmacro") &&
														pairp(alTail(fm)) &&
														symbolp(nth(1, fm)))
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
		mnm := func() any { if alTruthy(isMac) { return stringDowncase(alStr(nth(1, nth(2, it)))) }; return "" }()
		if (alTruthy(isMac) && alHas(mseen, mnm)) {
			return xalUpreMergeItems(alTail(items), mseen, alCons(it, accRev), true)
		} else {
			return xalUpreMergeItems(
				alTail(items),
				func() any { if alTruthy(isMac) { return alPut(mseen, mnm, true) }; return mseen }(),
				alCons(it, accRev),
				dupP,
			)
		}
	}
}

// Format a list of S-expressions separated by newlines.
func xalFormatSexpLines(xs any, acc any) string {
	if (xs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalFormatSexpLines(alTail(xs), alCons("\n", alCons(formatSexp(alHead(xs)), acc)))
	}
}

// Load and merge all cached `.xpu` slices; returns `(values status pre-txt err)` where status is `'priv-only`, `'empty`, `'ok`, or `'full`.
// Falls back to `'full` whenever any unit's exported macro references a symbol publicly defined by any manifest unit.
// !caps: (!fs-ro !try)
func xalUpreLoadMerge(entries any, secret any, tmap any, mseen any, modsRev any, macseen any, itemsRev any, pubSet any, extSet any, hasExp any, needFull any) (any, any, any) {
	if (entries == nil) {
		typesList := func() any { if (alLen(tmap) == 0) { return nil }; return xalUpreTypesList(xalSortStrList(mapKeys(tmap)), tmap, nil) }()
		hitPub := xalUpreRefsHitPubP(mapKeys(extSet), pubSet)
		if (alTruthy(needFull) || alTruthy(hitPub)) {
			return alSym("full"), "", nil
		} else if (!alTruthy(hasExp)) {
			i1 := func() any { if (modsRev == nil) { return nil }; return []any{[]any{alSym("xao-pre-mods"), reverse(modsRev)}} }()
			i2 := func() any { if (typesList == nil) { return i1 }; return alCons([]any{alSym("xao-pre-types"), typesList}, i1) }()
			if (i2 == nil) {
				return alSym("empty"), "", nil
			} else {
				return alSym("priv-only"), xalFormatSexpLines(i2, nil), nil
			}
		} else {
			i0 := reverse(itemsRev)
			i1 := func() any { if (modsRev == nil) { return i0 }; return alCons([]any{alSym("xao-pre-mods"), reverse(modsRev)}, i0) }()
			i2 := func() any { if (typesList == nil) { return i1 }; return alCons([]any{alSym("xao-pre-types"), typesList}, i1) }()
			return alSym("ok"), xalFormatSexpLines(i2, nil), nil
		}
	} else {
		ent := alHead(entries)
		txt := func() any { if alEq(alHead(ent), alSym("hit")) { return alTail(ent) }; return xalReadAuthentic(secret, alTail(ent)) }()
		if (txt == nil) {
			return alSym("full"), "", alCat("Cannot read cached prelude slice: ", func() any { if alEq(alHead(ent), alSym("hit")) { return "<hit>" }; return alTail(ent) }())
		} else {
			f := xalParseUpre(txt)
			if (f == nil) {
				return alSym("full"), "", "Malformed cached prelude slice"
			} else {
				tmap2 := xalUpreMergeTypes(nth(1, f), tmap)
				mseen2, mods2, merr := xalUpreMergeMods(nth(2, f), mseen, modsRev)
				if alTruthy(merr) {
					return alSym("full"), "", merr
				} else {
					macseen2, items2, dupP := xalUpreMergeItems(nth(4, f), macseen, itemsRev, nil)
					pub2 := xalUprePutModPubs(nth(2, f), xalUprePutStrs(nth(6, f), pubSet))
					ext2 := xalUprePutStrs(nth(7, f), extSet)
					return xalUpreLoadMerge(
						alTail(entries),
						secret,
						tmap2,
						mseen2,
						mods2,
						macseen2,
						items2,
						pub2,
						ext2,
						alOr(hasExp, func() any { return (!(nth(3, f) == nil)) }),
						alOr(needFull, func() any { return alOr((!(nth(5, f) == nil)), func() any { return dupP }) }),
					)
				}
			}
		}
	}
}

// When any manifest file has a defmacro, build or assemble the prelude from cached per-unit slices (falling back to
// whole-manifest extraction only when exported macros reference manifest-defined helpers/overrides or macro generators)
// and expand affected units in parallel (.xme).
// !caps: (!io !fs !exec !actors !try)
func xalPrepareMacroFstatsWith(userPaths any, fstats any, srcMap any, compKey any, cacheDir any, compilerBin any, secret any, nw any) any {
	hasMac, herr := xalAnyHasDefmacroLoopWith(fstats, srcMap)
	if alTruthy(herr) {
		return alValues(nil, nil, nil, "", map[any]any{}, map[any]any{}, herr)
	} else if (hasMac == nil) {
		return alValues(userPaths, fstats, srcMap, "", map[any]any{}, map[any]any{}, nil)
	} else {
		srcShas, srcs, cerr := xalPackageUnitSrcsLoopWith(fstats, srcMap, nil, nil)
		if alTruthy(cerr) {
			return alValues(nil, nil, nil, "", map[any]any{}, map[any]any{}, cerr)
		} else {
			ts := alStr(sysTimeNs())
			ujobs, uentries := xalUpreCollectLoop(
	fstats,
	srcShas,
	srcs,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	map[any]any{},
	nil,
	nil,
)
			uerr := xalRunCompileJobs(ujobs, nw)
			if (alTruthy(uerr) && alEqual(uerr, "__xal_upre_unsupported__")) {
				effP, effF, preTxt, xmeM, xmeI, err := xalPrepareMacroFstatsFull(
	userPaths,
	fstats,
	srcShas,
	srcs,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	nw,
	ts,
)
				return alValues(effP, effF, func() any { if (alLen(preTxt) == 0) { return srcMap }; return nil }(), preTxt, xmeM, xmeI, err)
			} else if alTruthy(uerr) {
				return alValues(nil, nil, nil, "", map[any]any{}, map[any]any{}, uerr)
			} else {
				ust, preTxt, merr := xalUpreLoadMerge(
	uentries,
	secret,
	map[any]any{},
	map[any]any{},
	nil,
	map[any]any{},
	nil,
	map[any]any{},
	map[any]any{},
	nil,
	nil,
)
				if alTruthy(merr) {
					return alValues(nil, nil, nil, "", map[any]any{}, map[any]any{}, merr)
				} else if alEq(ust, alSym("empty")) {
					return alValues(userPaths, fstats, srcMap, "", map[any]any{}, map[any]any{}, nil)
				} else if (alEq(ust, alSym("ok")) || alEq(ust, alSym("priv-only"))) {
					effP, effF, pt, xmeM, xmeI, err := xalMacroFstatsFromPrelude(
	preTxt,
	userPaths,
	fstats,
	srcShas,
	srcs,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	nw,
	ts,
)
					return alValues(effP, effF, nil, pt, xmeM, xmeI, err)
				} else {
					effP, effF, pt, xmeM, xmeI, err := xalPrepareMacroFstatsFull(
	userPaths,
	fstats,
	srcShas,
	srcs,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	nw,
	ts,
)
					return alValues(effP, effF, func() any { if (alLen(pt) == 0) { return srcMap }; return nil }(), pt, xmeM, xmeI, err)
				}
			}
		}
	}
}

// Path of the authenticated memo of the macro prelude extracted from one exact ordered list of unit sources: the
// extraction is a pure function of the compiler and those sources, so a plan miss over unchanged sources (warm objects)
// skips re-parsing every unit in a compiler process.
func xalPreludeMemoPath(cacheDir string, compKey string, srcShas XalStrlist) string {
	return xalPathJoin(
		cacheDir,
		alCat("xmq_", xalSha256MultiHex(alCons(compKey, alCons("xmpq1", srcShas))), ".xmq"),
	)
}

// Package the unit sources (one quoted string per unit, in manifest order) as the macro-prelude extractor's input.
func xalPackageAllSrc(srcs XalStrlist, acc XalStrlist) string {
	if (srcs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalPackageAllSrc(alTail(srcs), alCons("\n", alCons(formatSexp(alHead(srcs)), acc)))
	}
}

// Run the compiler's whole-manifest macro-prelude extraction over the packaged unit sources, returning
// (values prelude-text nil) or (values nil error).
// !caps: (!fs !exec !try)
func xalExtractMacroPrelude(srcs XalStrlist, compilerBin string, cacheDir string, ts string) (any, any) {
	allTmp := xalPathJoin(cacheDir, alCat(".tmp_mall_", ts, ".aln"))
	preTmp := xalPathJoin(cacheDir, alCat(".tmp_mpre_out_", ts, ".aln"))
	wr := xaTry(
		func() any {
			return bytesWriteFile(xalPackageAllSrc(srcs, nil), allTmp, 420)
		},
	)
	if (!(alEq(alAt(wr, 0), alSym("ok")))) {
		sysUnlink(allTmp)
		return nil, alCat("Failed writing macro prelude input: ", alAt(wr, 1))
	} else {
		res := sysExec(
			[]any{
				compilerBin,
				"--call",
				"xa-xao-macro-prelude-srcs",
				"--aln-file-arg",
				allTmp,
				"--format-program",
				"--out",
				preTmp,
			},
			"",
		)
		rc := alHead(res)
		sysUnlink(allTmp)
		if (!(rc == 0)) {
			sysUnlink(preTmp)
			return nil, bytesConcat(
				[]any{
					"Compiler failed extracting manifest macro prelude (rc=",
					alStr(rc),
					"):\nstdout: ",
					xalTailStr(alHead(alTail(res)), 800),
					"\nstderr: ",
					xalTailStr(nth(2, res), 800),
				},
			)
		} else {
			st := sysStat(preTmp)
			if ((st == nil) || (alHead(st) < 0)) {
				sysUnlink(preTmp)
				return nil, "Compiler produced no macro prelude output"
			} else {
				rd := func() any {
					if (alHead(st) == 0) {
						return []any{alSym("ok"), ""}
					} else {
						return xaTry(
							func() any {
								return readFile(preTmp)
							},
						)
					}
				}()
				sysUnlink(preTmp)
				if (!(alEq(alAt(rd, 0), alSym("ok")))) {
					return nil, alCat("Failed reading macro prelude output: ", alAt(rd, 1))
				} else if (!(alEq(alAt(tryParseLisp(alAt(rd, 1)), 0), alSym("ok")))) {
					return nil, "Compiler produced malformed manifest macro prelude"
				} else {
					return alAt(rd, 1), nil
				}
			}
		}
	}
}

// Cache the extracted prelude (.xmp) and expand only the units that use its macros (.xme), in parallel, using narrow per-unit keys.
// !caps: (!io !fs !exec !actors !try)
func xalMacroFstatsFromPrelude(preTxt string, userPaths XalStrlist, fstats XalVeclist, srcShas XalStrlist, srcs XalStrlist, compKey string, cacheDir string, compilerBin string, secret string, nw int64, ts string) (any, any, any, any, any, any) {
	if (alLen(preTxt) == 0) {
		return userPaths, fstats, "", map[any]any{}, map[any]any{}, nil
	} else {
		preSha := xalSha256MultiHex([]any{compKey, "xmac2", preTxt})
		prePath := xalPathJoin(cacheDir, alCat("xmp_", preSha, ".xmp"))
		existingPre := xalReadAuthentic(secret, prePath)
		preRes := func() any {
			if ((!(existingPre == nil)) && alEqual(existingPre, preTxt)) {
				return []any{alSym("ok"), true}
			} else {
				return xaTry(
					func() any {
						return xalAtomicWriteAuthTs(secret, preTxt, prePath, 420, "xmp", ts)
					},
				)
			}
		}()
		if (!(alEq(alAt(preRes, 0), alSym("ok")))) {
			xalCleanupAtomicTmps(prePath, "xmp", ts)
			return nil, nil, "", map[any]any{}, map[any]any{}, alCat("Failed writing macro prelude cache: ", prePath, " (", alAt(preRes, 1), ")")
		} else if (!(alTruthy(alAt(preRes, 1)))) {
			return nil, nil, "", map[any]any{}, map[any]any{}, alCat("Failed writing macro prelude cache: ", prePath)
		} else {
			pmset := xalPreludeMacroNames(preTxt)
			preParts := xalSplitPrelude(preTxt, preSha)
			jobs, entries := xalXmeCollectLoop(
	fstats,
	srcShas,
	srcs,
	pmset,
	prePath,
	preSha,
	preParts,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	map[any]any{},
	nil,
	nil,
)
			jerr := xalRunCompileJobs(jobs, nw)
			if alTruthy(jerr) {
				return nil, nil, "", map[any]any{}, map[any]any{}, jerr
			} else {
				effPaths, effFstats, xmeM, xmeI, lerr := xalXmeLoadFstats(entries, secret, 0, nil, nil, map[any]any{}, map[any]any{})
				if alTruthy(lerr) {
					return nil, nil, "", map[any]any{}, map[any]any{}, lerr
				} else {
					return effPaths, effFstats, preTxt, xmeM, xmeI, nil
				}
			}
		}
	}
}

// Fallback whole-manifest prelude extraction (used only when a unit has cross-unit macro helpers/generators).
// !caps: (!io !fs !exec !actors !try)
func xalPrepareMacroFstatsFull(userPaths XalStrlist, fstats XalVeclist, srcShas XalStrlist, srcs XalStrlist, compKey string, cacheDir string, compilerBin string, secret string, nw int64, ts string) (any, any, any, any, any, any) {
	memoPath := xalPreludeMemoPath(cacheDir, compKey, srcShas)
	memo := xalReadAuthentic(secret, memoPath)
	if (!(memo == nil)) {
		return xalMacroFstatsFromPrelude(
			memo,
			userPaths,
			fstats,
			srcShas,
			srcs,
			compKey,
			cacheDir,
			compilerBin,
			secret,
			nw,
			ts,
		)
	} else {
		preTxt, perr := xalExtractMacroPrelude(srcs, compilerBin, cacheDir, ts)
		if alTruthy(perr) {
			return nil, nil, "", map[any]any{}, map[any]any{}, perr
		} else {
			mw := xaTry(
				func() any {
					return xalAtomicWriteAuthTs(secret, preTxt, memoPath, 420, "xmq", ts)
				},
			)
			if (alEq(alAt(mw, 0), alSym("ok")) && alTruthy(alAt(mw, 1))) {
				_ = nil
			} else {
				xalCleanupAtomicTmps(memoPath, "xmq", ts)
			}
			return xalMacroFstatsFromPrelude(
				preTxt,
				userPaths,
				fstats,
				srcShas,
				srcs,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				nw,
				ts,
			)
		}
	}
}

// When any manifest file has a defmacro, extract (or reuse per-unit slices) shared macro prelude (.xmp) and expand only
// affected units in parallel (.xme).
// !caps: (!io !fs !exec !actors !try)
func xalPrepareMacroFstats(userPaths XalStrlist, fstats XalVeclist, compKey string, cacheDir string, compilerBin string, secret string, nw int64) (any, any, any, any, any, any) {
	effP, effF, _, preTxt, xmeM, xmeI, err := xalPrepareMacroFstatsWith(userPaths, fstats, nil, compKey, cacheDir, compilerBin, secret, nw)
	return effP, effF, preTxt, xmeM, xmeI, err
}

// Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses.
// !caps: (!fs-ro !try)
func xalPlanUserObjs(origPaths any, paths any, hashes any, sizes any, sums any, idx any, compilerBin any, compilerKey any, cacheDir any, secret any, gmap any, umap any, cmap any, modSigMap any, globalDeclsH16 any, ictx any, tgtTag any, usedIds any, x2pathsRev any, jobsRev any, uhits any, umisses any, rawsMap any) any {
	if (paths == nil) {
		return []any{reverse(x2pathsRev), reverse(jobsRev), uhits, umisses, rawsMap}
	} else {
		origPath := alHead(origPaths)
		srcPath := alHead(paths)
		srcH16 := alHead(hashes)
		srcSz := alHead(sizes)
		sum := alHead(sums)
		baseId := alCat("o", xalHash8(origPath), "_")
		objId := func() any { if alHas(usedIds, baseId) { return alCat(baseId, alStr(idx), "_") }; return baseId }()
		nused := alPut(usedIds, objId, true)
		cbin := alAt(sum, 5)
		pbin := alAt(sum, 10)
		ibin := alAt(sum, 6)
		xms := xalXifModsFor(idx, cbin, pbin, ibin, ictx)
		xcbin := func() any { if (alLen(alAt(xms, 2)) == 0) { return cbin }; return alCat(cbin, alAt(xms, 2)) }()
		extsRaw := func() any {
			if (alLen(ibin) == 0) {
				return xalCollectExternsBin(xcbin, 0, alLen(xcbin), gmap, umap, cmap, nil)
			} else {
				selfSigs := xalCollectTbinSet(alAt(sum, 4), 0, alLen(alAt(sum, 4)), map[any]any{})
				var em0 XalUniqanymap = xalCollectExternsMap(xcbin, 0, alLen(xcbin), gmap, umap, cmap, map[any]any{})
				em1 := xalCollectImportExterns(ibin, 0, alLen(ibin), modSigMap, selfSigs, em0)
				return xalMapToAlist(mapKeys(em1), em1, nil)
			}
		}()
		selfrec := alGet(alAt(ictx, 0), idx)
		exts := xalSortByCarStr(
			xalXifDropSelf(
				xalTgenAddExterns(extsRaw, alAt(xms, 3)),
				xalXifSelfNames(alAt(selfrec, 2), map[any]any{}),
				nil,
			),
		)
		extBytes := alCat(xalFormatExterns(exts), xalXifItemsWithPins(xalXifTextOf(xms, xcbin, ictx), xalXifPinFor(ictx, idx)))
		keyParts := func() any { if (alLen(globalDeclsH16) == 0) { return []any{compilerKey, "xif5", objId, srcH16, extBytes} }; return []any{compilerKey, "xif5", objId, srcH16, extBytes, globalDeclsH16} }()
		key16 := xalHash16Multi(keyParts)
		rawStem := xalStripExt(xalPathBasename(origPath))
		stem := xalSafeStem(rawStem, alCat("eng", alStr(idx)))
		x2path := xalPathJoin(cacheDir, alCat(stem, "_", key16, ".xao2"))
		rawHit := xalReadAuthentic(secret, x2path)
		if alTruthy(rawHit) {
			return xalPlanUserObjs(
				alTail(origPaths),
				alTail(paths),
				alTail(hashes),
				alTail(sizes),
				alTail(sums),
				alWrap((idx + 1)),
				compilerBin,
				compilerKey,
				cacheDir,
				secret,
				gmap,
				umap,
				cmap,
				modSigMap,
				globalDeclsH16,
				ictx,
				tgtTag,
				nused,
				alCons(x2path, x2pathsRev),
				jobsRev,
				alWrap((uhits + 1)),
				umisses,
				alPut(rawsMap, x2path, rawHit),
			)
		} else {
			tcMode := func() any { if pairp(tgtTag) { return alTail(tgtTag) }; return "" }()
			realTgt := func() any { if pairp(tgtTag) { return alHead(tgtTag) }; return tgtTag }()
			job := []any{
				alSym("user"),
				compilerBin,
				srcPath,
				objId,
				[]any{stem, extBytes, cacheDir, idx, srcH16, origPath, realTgt, tcMode},
				x2path,
				srcSz,
				secret,
			}
			return xalPlanUserObjs(
				alTail(origPaths),
				alTail(paths),
				alTail(hashes),
				alTail(sizes),
				alTail(sums),
				alWrap((idx + 1)),
				compilerBin,
				compilerKey,
				cacheDir,
				secret,
				gmap,
				umap,
				cmap,
				modSigMap,
				globalDeclsH16,
				ictx,
				tgtTag,
				nused,
				alCons(x2path, x2pathsRev),
				alCons(job, jobsRev),
				uhits,
				alWrap((umisses + 1)),
				rawsMap,
			)
		}
	}
}

// Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map.
// !caps: (!fs-ro !try)
func xalPlanAllObjs(origPaths any, paths any, hashes any, sizes any, sums any, cfg any, rawsMap any) (any, any, any, any, any) {
	gmap := alAt(cfg, 3)
	umap := alAt(cfg, 4)
	cmap := alAt(cfg, 5)
	tgtTag := alVecGetOr(cfg, 8, nil)
	modSigMap := xalBuildModSigMap(sums, gmap, umap, cmap)
	gdecls := xalCollectGlobalDeclsH16(sums, nil, nil)
	r := xalPlanUserObjs(
		origPaths,
		paths,
		hashes,
		sizes,
		sums,
		0,
		alAt(cfg, 0),
		alAt(cfg, 1),
		alAt(cfg, 2),
		alAt(cfg, 6),
		gmap,
		umap,
		cmap,
		modSigMap,
		gdecls,
		alAt(cfg, 7),
		tgtTag,
		map[any]any{},
		nil,
		nil,
		0,
		0,
		rawsMap,
	)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3), alAt(r, 4)
}

// Convert nanoseconds to rounded tenths of a millisecond for build timing summaries.
func xalNsToMs10(ns int64) int64 {
	return alWrap(alDiv(alWrap((ns + 50000)), 100000))
}

// Format tenths of a millisecond as '<whole>.<frac>'.
func xalFmtMs10(ms10 int64) string {
	return alCat(alStr(alWrap(alDiv(ms10, 10))), ".", alStr(alMod(ms10, 10)))
}

// Clean up an unused preflight staging directory when a build aborts before ELF publication.
// !caps: !exec
func xalCleanupStageInfo(stageInfo any) any {
	if (alTruthy(stageInfo) && alEq(alAt(stageInfo, 0), alSym("stage"))) {
		return xalRmEmptyStage(alAt(stageInfo, 1))
	} else {
		return nil
	}
}

// Abort a build: drop the preflight staging dir (if any) and return `(values nil err)`.
// local
// !caps: !exec
func xalFailStaged(stageInfo any, err any) (any, any) {
	xalCleanupStageInfo(stageInfo)
	return nil, err
}

// Shared load+link tail for both plan-hit fast path and full incremental build path
// !caps: (!io !fs !exec !actors !try)
func xalFinishBuildStaged(allX2s any, verifiedRaws any, rawsMap any, meta any, tTot0 any, scanNs any, compNs any, stageInfo any) (any, any) {
	outElf := alAt(meta, 0)
	manifestPath := alAt(meta, 1)
	compilerBin := alAt(meta, 2)
	cacheDir := alAt(meta, 3)
	nUser := alAt(meta, 4)
	includeStdlib := alAt(meta, 5)
	hits := alAt(meta, 6)
	missesTot := alAt(meta, 7)
	uhits := alAt(meta, 8)
	umisses := alAt(meta, 9)
	rtHit := alAt(meta, 10)
	stdHit := alAt(meta, 11)
	nw := alAt(meta, 12)
	bssSize := alAt(meta, 13)
	tLoad0 := sysTimeNs()
	effStage := func() any { if (alTruthy(stageInfo) && alEq(alAt(stageInfo, 0), alSym("priv"))) { return []any{alSym("priv"), alAt(stageInfo, 1), alStr(sysTimeNs())} }; return stageInfo }()
	loaded, lerr := xalLoadXao2SeqMap(alAt(meta, 14), allX2s, verifiedRaws, rawsMap, nil)
	if alTruthy(lerr) {
		return xalFailStaged(stageInfo, lerr)
	} else {
		rtObj := alPut(alHead(loaded), 2, true)
		allObjs := alCons(rtObj, alTail(loaded))
		loadNs := alWrap((sysTimeNs() - tLoad0))
		tLink0 := sysTimeNs()
		lstats, lkerr := xalLinkXaoObjectsStaged(allObjs, outElf, bssSize, nw, effStage)
		if alTruthy(lkerr) {
			return xalFailStaged(stageInfo, lkerr)
		} else {
			linkNs := alWrap((sysTimeNs() - tLink0))
			totNs := alWrap((sysTimeNs() - tTot0))
			return []any{
				outElf,
				manifestPath,
				compilerBin,
				cacheDir,
				xalListLen(allObjs),
				nUser,
				includeStdlib,
				hits,
				missesTot,
				uhits,
				umisses,
				rtHit,
				stdHit,
				xalNsToMs10(scanNs),
				xalNsToMs10(compNs),
				xalNsToMs10(loadNs),
				xalNsToMs10(linkNs),
				xalNsToMs10(totNs),
				alAt(lstats, 1),
				alAt(lstats, 2),
				alAt(lstats, 3),
				alAt(lstats, 5),
				alAt(lstats, 6),
				alAt(lstats, 7),
				alAt(lstats, 8),
			}, nil
		}
	}
}

// Main incremental build entry: returns (values stats-vec err-or-nil)
// Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
// `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
// (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
func xalReapStaleTmpsScript() string {
	return alCat("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; ", "if xp_bsd; then (cd -P -- \"$directory\" && /usr/bin/find . ! -name . -prune -type f -user \"$me\" ", "-name '.tmp_*' -mmin \"+$age\" -exec /bin/rm -f -- {} +) 2>/dev/null || true; else ", "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" ", "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; fi; ")
}

// Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
// the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
// key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
// Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
// old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
// without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
// Regular, user-owned, non-symlink files directly inside the validated cache dir only.
func xalReapOldFormatScript() string {
	return alCat("(if xp_bsd; then cd -P -- \"$directory\" || exit 1; set -- -E . ! -name . -prune -type f -user \"$me\"; else ", "set -- \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" -regextype posix-extended; fi; ", "/usr/bin/find \"$@\" -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' ", "-exec /bin/sh -c 'for f; do case \"$f\" in ", "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; ", "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; ", "esac; done' _ {} +) 2>/dev/null || true; ")
}

// Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`.
func xalHexRunP(s any, i any, rem any) any {
	if (rem <= 0) {
		return true
	} else {
		b := alAt(s, i)
		if (((b >= 48) && (b <= 57)) || ((b >= 97) && (b <= 102))) {
			return xalHexRunP(s, alWrap((i + 1)), alWrap((rem - 1)))
		} else {
			return nil
		}
	}
}

// Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys).
func xalLegacyHex16BeforeP(s any, end any) any {
	return alAnd(
		(end >= 18),
		func() any {
			return alAnd(
				(alAt(s, alWrap((end - 17))) == 95),
				func() any {
					return xalHexRunP(s, alWrap((end - 16)), 16)
				},
			)
		},
	)
}

// Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]).
func xalMayBeLegacyEntryP(name any) any {
	n := alLen(name)
	if ((n >= 12) &&
		alTruthy(stringEqAt(name, 0, "_sigs_v")) &&
		(alAt(name, 7) >= 49) &&
		(alAt(name, 7) <= 53)) {
		return true
	} else if ((n >= 12) && alTruthy(stringEqAt(name, 0, "_plan_v1.bin"))) {
		return true
	} else if ((n >= 23) && alTruthy(stringEqAt(name, alWrap((n - 5)), ".xao2"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 5)))
	} else if ((n >= 27) && alTruthy(stringEqAt(name, alWrap((n - 9)), ".xao2.mac"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 9)))
	} else if ((n >= 22) && alTruthy(stringEqAt(name, alWrap((n - 4)), ".xif"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 4)))
	} else if ((n >= 26) && alTruthy(stringEqAt(name, alWrap((n - 8)), ".xif.mac"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 8)))
	} else if ((n >= 22) && alTruthy(stringEqAt(name, alWrap((n - 4)), ".xme"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 4)))
	} else if ((n >= 26) && alTruthy(stringEqAt(name, alWrap((n - 8)), ".xme.mac"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 8)))
	} else {
		return nil
	}
}

// Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed.
func xalScanReapNeedsLoop(ents any, needTmp any, needOld any) (any, any) {
	if ((ents == nil) || (alTruthy(needTmp) && alTruthy(needOld))) {
		return needTmp, needOld
	} else {
		nm := alHead(ents)
		nt := alOr(
			needTmp,
			func() any {
				return alAnd((alLen(nm) >= 5), func() any { return stringEqAt(nm, 0, ".tmp_") })
			},
		)
		no := alOr(needOld, func() any { return xalMayBeLegacyEntryP(nm) })
		return xalScanReapNeedsLoop(alTail(ents), nt, no)
	}
}

// Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches.
// !caps: (!fs-ro !try)
func xalCacheReapNeeds(dir any) (any, any) {
	rd := xaTry(
		func() any {
			return sysReaddir(dir)
		},
	)
	if alEq(alAt(rd, 0), alSym("ok")) {
		return xalScanReapNeedsLoop(alAt(rd, 1), nil, nil)
	} else {
		return true, true
	}
}

// POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
// using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
func xalCheckCacheEntriesScript() any {
	return alCat("_ce_find() { if xp_bsd; then for _ce in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do ", "[ -e \"$_ce\" ] || [ -L \"$_ce\" ] || continue; _cs=$(st '%u %a %h %F' \"$_ce\") || return 1; _ce_check || return 1; done; return 0; fi; ", "bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 \\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; ", "_ce_check() ( _nl=$(printf '\\n_'); _nl=${_nl%_}; ", "set -f; IFS=$_nl; for _ln in $_cs; do ", "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; ", "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && ", "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; ", "done; ); ", "set --; _cnt=0; _over=0; for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do ", "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; _cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; ", "set -- \"$@\" \"$_e\"; done; if [ \"$_over\" -eq 1 ]; then _ce_find; elif [ $# -gt 0 ]; then ", "if _cs=$(st '%u %a %h %F' \"$@\" 2>/dev/null); then _ce_check; else _ce_find; fi; fi; ")
}

// Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL).
func xalHasBadCtrlLoop(s any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if ((alAt(s, i) < 32) || (alAt(s, i) == 127)) {
		return true
	} else {
		return xalHasBadCtrlLoop(s, alWrap((i + 1)), n)
	}
}

// Return true if a path contains unsafe ASCII control bytes.
func xalHasBadCtrlP(s any) any {
	if (s == nil) {
		return nil
	} else {
		return xalHasBadCtrlLoop(s, 0, alLen(s))
	}
}

// Check whether a path is non-empty and begins with '/'.
func xalAbsPathP(p any) any {
	return ((!(p == nil)) && (alLen(p) > 0) && (alAt(p, 0) == 47))
}

// Check whether a path segment list contains "." or ".." dot segments.
func xalHasDotSegP(segs any) any {
	if (segs == nil) {
		return nil
	} else if (alEqual(alHead(segs), ".") || alEqual(alHead(segs), "..")) {
		return true
	} else {
		return xalHasDotSegP(alTail(segs))
	}
}

// Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK); an entry that cannot be probed
// (EACCES, ENOTDIR, ELOOP) counts as one, so prefix walks over user-supplied cache paths fail closed.
// !caps: (!fs-ro !try)
func xalLstatSymlinkP(p any) any {
	st := xalLstatOrErr(p)
	return (alEq(st, alSym("err")) || ((!(st == nil)) && ((nth(2, st) & 61440) == 40960)))
}

// Check via sys-stat whether a path exists and resolves to a directory.
// !caps: (!fs-ro !try)
func xalDirP(p any) any {
	st := xalStatQuiet(p)
	return ((!(st == nil)) && (!(nth(3, st) == nil)))
}

// Compare needle bytes against haystack starting at byte offset pos.
func xalMatchAtLoop(hay any, pos any, needle any, j any, nlen any) any {
	if (j >= nlen) {
		return true
	} else if (alAt(hay, alWrap((pos + j))) == alAt(needle, j)) {
		return xalMatchAtLoop(hay, pos, needle, alWrap((j + 1)), nlen)
	} else {
		return nil
	}
}

// Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match.
func xalProcEnvFindLoop(buf any, pos any, n any, name any, nlen any) any {
	if (pos >= n) {
		return nil
	} else {
		nul := bytesFindByte(buf, pos, 0)
		end := func() any { if (nul < 0) { return n }; return nul }()
		elen := alWrap((end - pos))
		if ((elen > nlen) &&
			(alAt(buf, alWrap((pos + nlen))) == 61) &&
			alTruthy(xalMatchAtLoop(buf, pos, name, 0, nlen))) {
			return alCons(true, alSub(buf, alWrap((pos + alWrap((nlen + 1)))), end))
		} else {
			return xalProcEnvFindLoop(buf, alWrap((end + 1)), n, name, nlen)
		}
	}
}

// Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
// !caps: (!fs-ro !exec !try)
func xalGetenv(name any) any {
	pr := xaTry(
		func() any {
			return readFile("/proc/self/environ")
		},
	)
	if alEq(alAt(pr, 0), alSym("ok")) {
		buf := alAt(pr, 1)
		hit := xalProcEnvFindLoop(buf, 0, alLen(buf), name, alLen(name))
		if (hit == nil) {
			return nil
		} else {
			return alTail(hit)
		}
	} else {
		shCmd := "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\""
		ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", name}, "")
		if (nth(0, ex) == 0) {
			return nth(1, ex)
		} else {
			return nil
		}
	}
}

// Read physical current working directory via sys-getcwd under xa-try, returning nil on failure.
// !caps: (!fs-ro !try)
func xalCurrentDir() any {
	r := xaTry(
		func() any {
			return sysGetcwd()
		},
	)
	if (alEq(alAt(r, 0), alSym("ok")) && alTruthy(xalAbsPathP(alAt(r, 1)))) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f);
// a component that cannot be probed resolves to nil like a missing one.
// !caps: (!fs-ro !try)
func xalRealpathFLoop(cur any, segs any, hops any, wantDir any) any {
	if (hops > 40) {
		return nil
	} else if (segs == nil) {
		if (alTruthy(wantDir) &&
			alTruthy(func() any {
				st := xalLstatQuiet(cur)
				return ((st == nil) || (nth(3, st) == nil))
			}())) {
			return nil
		} else {
			return cur
		}
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xalRealpathFLoop(cur, rem, hops, wantDir)
		} else if alEqual(seg, "..") {
			cst := xalLstatQuiet(cur)
			if ((cst == nil) || (nth(3, cst) == nil)) {
				return nil
			} else {
				return xalRealpathFLoop(xalAbsParent(cur), rem, hops, wantDir)
			}
		} else {
			next := func() any { if alEqual(cur, "/") { return alCat("/", seg) }; return alCat(cur, "/", seg) }()
			st := xalLstatQuiet(next)
			if ((!(st == nil)) && ((nth(2, st) & 61440) == 40960)) {
				tgt := xalReadlinkQuiet(next)
				if ((tgt == nil) || (alLen(tgt) == 0) || alTruthy(xalHasBadCtrlP(tgt))) {
					return nil
				} else {
					ttrail := ((alLen(tgt) > 1) && (alAt(tgt, alWrap((alLen(tgt) - 1))) == 47))
					nwant := func() any { if (rem == nil) { return alOr(wantDir, func() any { return ttrail }) }; return wantDir }()
					tsegs := xalSplitSegs(tgt)
					base := func() any { if alTruthy(xalAbsPathP(tgt)) { return "/" }; return cur }()
					return xalRealpathFLoop(base, append(tsegs, rem), alWrap((hops + 1)), nwant)
				}
			} else if (rem == nil) {
				if (alTruthy(wantDir) && ((st == nil) || (nth(3, st) == nil))) {
					return nil
				} else {
					return next
				}
			} else if ((!(st == nil)) && (!(nth(3, st) == nil))) {
				return xalRealpathFLoop(next, rem, hops, wantDir)
			} else {
				return nil
			}
		}
	}
}

// Resolve canonical absolute path via native syscalls without forking, or return nil on failure.
// !caps: (!fs-ro !try)
func xalRealpathF(path any) any {
	if ((path == nil) || (alLen(path) == 0) || alTruthy(xalHasBadCtrlP(path))) {
		return nil
	} else {
		wantDir := ((alLen(path) > 1) && (alAt(path, alWrap((alLen(path) - 1))) == 47))
		absP := func() any {
			if alTruthy(xalAbsPathP(path)) {
				return path
			} else {
				cwd := xalCurrentDir()
				if (cwd == nil) {
					return nil
				} else {
					return xalPathJoin(cwd, path)
				}
			}
		}()
		if (absP == nil) {
			return nil
		} else {
			return xalRealpathFLoop("/", xalSplitSegs(absP), 0, wantDir)
		}
	}
}

// Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil.
// !caps: (!fs-ro !exec !try)
func xalLogicalCwd() any {
	phys := xalCurrentDir()
	if (phys == nil) {
		return nil
	} else {
		pwdRaw := xalGetenv("PWD")
		if ((!(pwdRaw == nil)) && alTruthy(xalAbsPathP(pwdRaw)) && (!alTruthy(xalHasBadCtrlP(pwdRaw)))) {
			pwdClean := xalStripTrailSlashes(pwdRaw)
			if ((!alTruthy(xalHasDotSegP(xalSplitSegs(pwdClean)))) &&
				alTruthy(xalDirP(pwdClean)) &&
				alEqual(xalRealpathF(pwdClean), phys)) {
				return pwdClean
			} else {
				return phys
			}
		} else {
			return phys
		}
	}
}

// Only the protected Apple /tmp and /var aliases can be crossed by a writable cache path.
// local
// !caps: !exec
func xalOsLinkP(path string) bool {
	return ((alEqual(path, "/tmp") || alEqual(path, "/var")) &&
		(alHead(sysExec([]any{"/bin/sh", "-c", alCat(xalBsdHostScript(), "os_lnk \"$1\""), "_", path}, "")) == 0))
}

// Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
// !caps: (!fs-ro !exec !try)
func xalWalkAbsSymlinkStack(segs any, stk any) any {
	if (segs == nil) {
		return nil
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xalWalkAbsSymlinkStack(rem, stk)
		} else if alEqual(seg, "..") {
			return xalWalkAbsSymlinkStack(rem, func() any { if (stk == nil) { return nil }; return alTail(stk) }())
		} else {
			next := func() any { if (stk == nil) { return alCat("/", seg) }; return alCat(alHead(stk), "/", seg) }()
			if (!alTruthy(xalLstatSymlinkP(next))) {
				return xalWalkAbsSymlinkStack(rem, alCons(next, stk))
			} else if alTruthy(xalOsLinkP(next)) {
				return xalWalkAbsSymlinkStack(rem, []any{alCat("/private", next), "/private"})
			} else {
				return next
			}
		}
	}
}

// Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks.
// !caps: (!fs-ro !exec !try)
func xalCheckAbsSymlinkHit(absPath any) any {
	return xalWalkAbsSymlinkStack(xalSplitSegs(absPath), nil)
}

// Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found.
// !caps: (!fs-ro !exec !try)
func xalPathSymlinkHit(path any) any {
	if ((path == nil) || (alLen(path) == 0)) {
		return nil
	} else if alTruthy(xalHasBadCtrlP(path)) {
		return path
	} else {
		p := xalStripTrailSlashes(path)
		if alTruthy(xalAbsPathP(p)) {
			return xalCheckAbsSymlinkHit(p)
		} else {
			lcwd := xalLogicalCwd()
			if (lcwd == nil) {
				return path
			} else {
				return xalCheckAbsSymlinkHit(xalPathJoin(lcwd, p))
			}
		}
	}
}

// Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files.
// !caps: (!fs-ro !exec !try)
func xalPrepareCacheDir(path any) any {
	if ((path == nil) ||
		(alLen(path) == 0) ||
		alTruthy(xalHasBadCtrlP(path)) ||
		(!(xalPathSymlinkHit(path) == nil))) {
		return nil
	} else {
		cpath := xalStripTrailSlashes(path)
		lst := xalLstatOrErr(cpath)
		if (alEq(lst, alSym("err")) || (alTruthy(lst) && ((nth(2, lst) & 61440) == 40960))) {
			return nil
		} else {
			needTmp, needOld := func() any { if (alTruthy(lst) && alTruthy(nth(3, lst))) { return xalCacheReapNeeds(cpath) }; return alValues(nil, nil) }()
			check := alCat("set -eu; umask 077; LC_ALL=C; export LC_ALL; ", xalBsdHostScript(), xalBsdStatScript(), xalBsdRealpathScript(), xalChkPfxScript(), "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(_rp_m \"$1\"); chk_pfx \"$directory\"; ", xalShMeScript(), xalCheckAncestorsScript(), "[ -d \"$directory\" ] || _mkdir \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; ", "_ds=$(st '%u %a' \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; { [ \"$2\" = 700 ] || [ \"$2\" = 2700 ]; }; ", xalCheckCacheEntriesScript(), func() any { if alTruthy(needTmp) { return xalReapStaleTmpsScript() }; return "" }(), func() any { if alTruthy(needOld) { return xalReapOldFormatScript() }; return "" }(), "printf %s \"$directory\"")
			res := sysExec([]any{"/bin/sh", "-c", check, "_", cpath}, "")
			if (alHead(res) == 0) {
				return alHead(alTail(res))
			} else {
				return nil
			}
		}
	}
}

// Strip trailing '/' bytes from a non-root path.
func xalStripTrailSlashesLoop(p any, hi any) any {
	if ((hi > 1) && (alAt(p, alWrap((hi - 1))) == 47)) {
		return xalStripTrailSlashesLoop(p, alWrap((hi - 1)))
	} else {
		return alSub(p, 0, hi)
	}
}

// Return path with redundant trailing '/' characters removed while preserving "/".
func xalStripTrailSlashes(p any) any {
	n := alLen(p)
	if (n <= 1) {
		return p
	} else {
		return xalStripTrailSlashesLoop(p, n)
	}
}

// Tail-recursively split a POSIX path string on '/' into non-empty segments.
func xalSplitSegsLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		return reverse(func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }())
	} else if (alAt(s, i) == 47) {
		acc2 := func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }()
		return xalSplitSegsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), acc2)
	} else {
		return xalSplitSegsLoop(s, alWrap((i + 1)), n, start, acc)
	}
}

// Split a POSIX path on '/' into non-empty components.
func xalSplitSegs(s any) any {
	return xalSplitSegsLoop(s, 0, alLen(s), 0, nil)
}

// Pop the last segment of an absolute canonical path, clamping at "/".
func xalAbsParent(cur any) any {
	n := alLen(cur)
	if (n <= 1) {
		return "/"
	} else {
		idx := xalRfindByte(cur, 47, alWrap((n - 1)))
		if (idx <= 0) {
			return "/"
		} else {
			return alSub(cur, 0, idx)
		}
	}
}

// Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m; a
// component that cannot be probed (EACCES, ENOTDIR, ELOOP) yields nil, so callers take the /bin/sh fallback.
// !caps: (!fs-ro !try)
func xalRealpathMLoop(cur any, segs any, hops any) any {
	if (hops > 40) {
		return nil
	} else if (segs == nil) {
		return cur
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xalRealpathMLoop(cur, rem, hops)
		} else if alEqual(seg, "..") {
			return xalRealpathMLoop(xalAbsParent(cur), rem, hops)
		} else {
			nextP := func() any { if alEqual(cur, "/") { return alCat("/", seg) }; return alCat(cur, "/", seg) }()
			st := xalLstatOrErr(nextP)
			if alEq(st, alSym("err")) {
				return nil
			} else if ((!(st == nil)) && ((nth(2, st) & 61440) == 40960)) {
				target := xalReadlinkQuiet(nextP)
				if ((target == nil) || (alLen(target) == 0) || alTruthy(xalHasNulP(target, 0, alLen(target)))) {
					return nil
				} else {
					base := func() any { if (alAt(target, 0) == 47) { return "/" }; return cur }()
					return xalRealpathMLoop(base, append(xalSplitSegs(target), rem), alWrap((hops + 1)))
				}
			} else {
				return xalRealpathMLoop(nextP, rem, hops)
			}
		}
	}
}

// Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop, NUL,
// an unreadable working directory, or a component that cannot be probed.
// !caps: (!fs-ro !try)
func xalRealpathMissing(path any) any {
	if ((path == nil) || (alLen(path) == 0) || alTruthy(xalHasNulP(path, 0, alLen(path)))) {
		return nil
	} else {
		absP := func() any {
			if (alAt(path, 0) == 47) {
				return path
			} else {
				cwd := xalCurrentDir()
				if ((cwd == nil) || (alLen(cwd) == 0)) {
					return nil
				} else if alEqual(cwd, "/") {
					return alCat("/", path)
				} else {
					return alCat(cwd, "/", path)
				}
			}
		}()
		if (absP == nil) {
			return nil
		} else {
			return xalRealpathMLoop("/", xalSplitSegs(absP), 0)
		}
	}
}

// Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking.
// !caps: (!fs-ro !try)
func xalResolveOutNative(out any) (any, any, any) {
	if ((out == nil) || (alLen(out) == 0)) {
		return nil, nil, nil
	} else {
		outR := xalRealpathMissing(out)
		if (outR == nil) {
			return nil, nil, nil
		} else {
			tpath := xalStripTrailSlashes(out)
			tn := alLen(tpath)
			sl := xalRfindByte(tpath, 47, alWrap((tn - 1)))
			if alEqual(tpath, "/") {
				return outR, "/", "/"
			} else if (sl >= 0) {
				d := func() any { if (sl == 0) { return "/" }; return alSub(tpath, 0, sl) }()
				b := alSub(tpath, alWrap((sl + 1)), tn)
				outP := xalRealpathMissing(d)
				if (outP == nil) {
					return nil, nil, nil
				} else {
					outD := func() any {
						if ((alLen(b) == 0) || alEqual(b, ".")) {
							return outP
						} else if alEqual(b, "..") {
							return xalRealpathMissing(alCat(outP, "/.."))
						} else if alEqual(outP, "/") {
							return alCat("/", b)
						} else {
							return alCat(outP, "/", b)
						}
					}()
					if (outD == nil) {
						return nil, nil, nil
					} else {
						return outR, outP, outD
					}
				}
			} else if (alEqual(tpath, ".") || alEqual(tpath, "..")) {
				outP := xalRealpathMissing(".")
				if (outP == nil) {
					return nil, nil, nil
				} else {
					return outR, outP, outR
				}
			} else {
				outP := xalRealpathMissing(".")
				if (outP == nil) {
					return nil, nil, nil
				} else {
					return outR, outP, func() any { if alEqual(outP, "/") { return alCat("/", tpath) }; return alCat(outP, "/", tpath) }()
				}
			}
		}
	}
}

// Check whether canonical path a equals or lies inside canonical directory b.
func xalInDirP(a any, b any) any {
	la := alLen(a)
	lb := alLen(b)
	if alEqual(a, b) {
		return true
	} else if alEqual(b, "/") {
		return true
	} else if ((la > lb) && alTruthy(stringEqAt(a, 0, b)) && (alAt(a, lb) == 47)) {
		return true
	} else {
		return nil
	}
}

// Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef).
func xalStatMayBeEfP(st1 any, st2 any) any {
	return ((!(st1 == nil)) &&
		(!(st2 == nil)) &&
		(alHead(st1) == alHead(st2)) &&
		(alHead(alTail(st1)) == alHead(alTail(st2))) &&
		(nth(2, st1) == nth(2, st2)) &&
		alEqual(nth(3, st1), nth(3, st2)))
}

// Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil.
// !caps: (!fs-ro !try)
func xalReadProcEnv() any {
	r := xaTry(
		func() any {
			return readFile("/proc/self/environ")
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil.
func xalEnvGetLoop(buf any, pos any, n any, pfx any, plen any) any {
	if (pos >= n) {
		return nil
	} else {
		nul := bytesFindByte(buf, pos, 0)
		end := func() any { if (nul < 0) { return n }; return nul }()
		nxt := func() any { if (nul < 0) { return n }; return alWrap((nul + 1)) }()
		if ((alWrap((end - pos)) >= plen) && alTruthy(stringEqAt(buf, pos, pfx))) {
			return alSub(buf, alWrap((pos + plen)), end)
		} else {
			return xalEnvGetLoop(buf, nxt, n, pfx, plen)
		}
	}
}

// Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent.
func xalEnvGet(envBuf any, name any) any {
	if (envBuf == nil) {
		return nil
	} else {
		pfx := alCat(name, "=")
		return xalEnvGetLoop(envBuf, 0, alLen(envBuf), pfx, alLen(pfx))
	}
}

// Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script.
func xalDefaultKeyFromEnv(envBuf any) (any, any) {
	akf := xalEnvGet(envBuf, "ALIEN_XAO_KEY_FILE")
	if (alTruthy(akf) && (alLen(akf) > 0)) {
		return akf, true
	} else {
		xdg := xalEnvGet(envBuf, "XDG_CONFIG_HOME")
		if (alTruthy(xdg) && (alLen(xdg) > 0)) {
			return alCat(xdg, "/alien/xao-cache.key"), nil
		} else {
			hm := xalEnvGet(envBuf, "HOME")
			if (alTruthy(hm) && (alLen(hm) > 0)) {
				return alCat(hm, "/.config/alien/xao-cache.key"), nil
			} else {
				return nil, nil
			}
		}
	}
}

// Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf").
func xalTrimTrailLf(s any, hi any) any {
	if ((hi > 0) && (alAt(s, alWrap((hi - 1))) == 10)) {
		return xalTrimTrailLf(s, alWrap((hi - 1)))
	} else {
		return alSub(s, 0, hi)
	}
}

// Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d).
func xalShResolveOutScript() string {
	return alCat(xalBsdHostScript(), xalBsdRealpathScript(), "[ -n \"$out\" ] || exit 2; ", "out_r=$(_rp_m \"$out\") || exit 2; t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; ", "case \"$t\" in /) out_p=/; out_d=/ ;; */*) d=${t%/*}; d=${d:-/}; b=${t##*/}; out_p=$(_rp_m \"$d\") || exit 2; ", "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(_rp_m \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; ", ".|..) out_p=$(_rp_m .) || exit 2; out_d=$out_r ;; *) out_p=$(_rp_m .) || exit 2; out_d=${out_p%/}/$t ;; esac; ")
}

// Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message.
func xalFormatCacheAlias(raw string) string {
	if ((alLen(raw) >= 4) && alEqual(alSub(raw, 0, 4), "key:")) {
		return alCat("XAO output aliases the XAO cache key file: ", alSub(raw, 4, alLen(raw)))
	} else if ((alLen(raw) >= 5) && alEqual(alSub(raw, 0, 5), "plan:")) {
		return alCat("XAO output aliases the XAO cache plan file: ", alSub(raw, 5, alLen(raw)))
	} else if ((alLen(raw) >= 6) && alEqual(alSub(raw, 0, 6), "cache:")) {
		return alCat("XAO output aliases the XAO cache directory or a file inside it: ", alSub(raw, 6, alLen(raw)))
	} else if ((alLen(raw) >= 6) && alEqual(alSub(raw, 0, 6), "stage:")) {
		return alCat("XAO output aliases the XAO private staging directory: ", alSub(raw, 6, alLen(raw)))
	} else {
		return alCat("XAO output aliases an XAO cache path: ", raw)
	}
}

// Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions.
// !caps: !exec
func xalOutputCacheAliasSh(output any, cacheDir any, keyPath any, planPath any, stagingDir any) any {
	check := alCat("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; ", xalShResolveOutScript(), "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; ", "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(_rp_m \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; ", "if [ -z \"$kf\" ]; then ", "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; ", "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; ", "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; ", "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; ", "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; ", "if [ -n \"$cdir\" ]; then cr=$(_rp_m \"$cdir\") || exit 2; ", "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; ", "if [ -n \"$sdir\" ]; then sr=$(_rp_m \"$sdir\") || exit 2; ", "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; ", "exit 1")
	res := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			check,
			"_",
			output,
			func() any { if (cacheDir == nil) { return "" }; return cacheDir }(),
			func() any { if (keyPath == nil) { return "" }; return keyPath }(),
			func() any { if (planPath == nil) { return "" }; return planPath }(),
			func() any { if (stagingDir == nil) { return "" }; return stagingDir }(),
		},
		"",
	)
	if (alHead(res) == 0) {
		return alValues(xalFormatCacheAlias(alHead(alTail(res))), nil)
	} else if (alHead(res) == 1) {
		return alValues(nil, nil)
	} else {
		return alValues(nil, "Cannot check XAO output against XAO cache paths")
	}
}

// Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop).
// !caps: (!fs-ro !try)
func xalNativeSameP(outR any, outD any, outSt any, target any) any {
	tr := xalRealpathMissing(target)
	if (tr == nil) {
		return alSym("fallback")
	} else if (alEqual(outR, tr) || alEqual(outD, tr)) {
		return alSym("yes")
	} else if (alTruthy(outSt) && alTruthy(xalStatMayBeEfP(outSt, xalStatQuiet(target)))) {
		return alSym("fallback")
	} else {
		return alSym("no")
	}
}

// Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)).
// !caps: (!fs-ro !try)
func xalNativeInDirP(outR any, outP any, outD any, outSt any, dir any) any {
	dr := xalRealpathMissing(dir)
	if (dr == nil) {
		return alValues(alSym("fallback"), nil)
	} else if (alTruthy(xalInDirP(outR, dr)) ||
		alTruthy(xalInDirP(outD, dr)) ||
		alTruthy(xalInDirP(outP, dr))) {
		return alValues(alSym("yes"), dr)
	} else if (alTruthy(outSt) && alTruthy(xalStatMayBeEfP(outSt, xalStatQuiet(dir)))) {
		return alValues(alSym("fallback"), dr)
	} else {
		return alValues(alSym("no"), dr)
	}
}

// Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
// or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
// !caps: (!fs-ro !exec !try)
func xalOutputCacheAlias(output any, cacheDir any, keyPath any, planPath any, stagingDir any) any {
	outR, outP, outD := xalResolveOutNative(output)
	if (outR == nil) {
		return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
	} else {
		envBuf := func() any { if ((keyPath == nil) || (alLen(keyPath) == 0)) { return xalReadProcEnv() }; return nil }()
		kf := func() any {
			if (alTruthy(keyPath) && (alLen(keyPath) > 0)) {
				return keyPath
			} else if (envBuf == nil) {
				return nil
			} else {
				dkf, _ := xalDefaultKeyFromEnv(envBuf)
				return alOr(dkf, func() any { return "" })
			}
		}()
		if (kf == nil) {
			return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
		} else {
			outSt := xalStatQuiet(output)
			kres := func() any { if (alLen(kf) > 0) { return xalNativeSameP(outR, outD, outSt, kf) }; return alSym("no") }()
			if alEq(kres, alSym("yes")) {
				return alValues(xalFormatCacheAlias(alCat("key:", kf)), nil)
			} else if alEq(kres, alSym("fallback")) {
				return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
			} else {
				pres := func() any { if (alTruthy(planPath) && (alLen(planPath) > 0)) { return xalNativeSameP(outR, outD, outSt, planPath) }; return alSym("no") }()
				if alEq(pres, alSym("yes")) {
					return alValues(xalFormatCacheAlias(alCat("plan:", planPath)), nil)
				} else if alEq(pres, alSym("fallback")) {
					return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
				} else {
					cres, cr := func() any { if (alTruthy(cacheDir) && (alLen(cacheDir) > 0)) { return xalNativeInDirP(outR, outP, outD, outSt, cacheDir) }; return alValues(alSym("no"), nil) }()
					if alEq(cres, alSym("yes")) {
						return alValues(xalFormatCacheAlias(alCat("cache:", cr)), nil)
					} else if alEq(cres, alSym("fallback")) {
						return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
					} else {
						sres, sr := func() any { if (alTruthy(stagingDir) && (alLen(stagingDir) > 0)) { return xalNativeInDirP(outR, outP, outD, outSt, stagingDir) }; return alValues(alSym("no"), nil) }()
						if alEq(sres, alSym("yes")) {
							return alValues(xalFormatCacheAlias(alCat("stage:", sr)), nil)
						} else if alEq(sres, alSym("fallback")) {
							return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
						} else {
							return alValues(nil, nil)
						}
					}
				}
			}
		}
	}
}

// Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file.
// !caps: !exec
func xalOutputInputAliasLoop(output string, inputs XalStrlist, batchSize int64) (any, any) {
	if (inputs == nil) {
		return nil, nil
	} else {
		batch, remaining := xalSplitPrefix(inputs, batchSize, nil)
		check := alCat("out=$1; shift; ", xalShResolveOutScript(), func() any { if pairp(alTail(batch)) { return alCat("check_batch() { resolved=$(_rp_m \"$@\" && printf .) || return; ", "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; ", "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; ", "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; ", "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; ", "check_batch \"$@\"; ") }; return "" }(), "for input do if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; ", "in_r=$(_rp_m \"$input\") || exit 2; if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; done; exit 1")
		res := sysExec(alCons("/bin/sh", alCons("-c", alCons(check, alCons("_", alCons(output, batch))))), "")
		if (alHead(res) == 0) {
			return alHead(alTail(res)), nil
		} else if (alHead(res) == 1) {
			return xalOutputInputAliasLoop(output, remaining, batchSize)
		} else if pairp(alTail(batch)) {
			return xalOutputInputAliasLoop(output, inputs, 1)
		} else {
			return nil, "Cannot check XAO output against build inputs"
		}
	}
}

// Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification.
// !caps: (!fs-ro !try)
func xalOutputInputAliasNativeLoop(inputs any, outR any, outD any, outSt any, needEf any) (any, any, any) {
	if (inputs == nil) {
		return nil, reverse(needEf), nil
	} else {
		inp := alHead(inputs)
		inR := xalRealpathMissing(inp)
		if (inR == nil) {
			return nil, inputs, true
		} else if (alEqual(outR, inR) || alEqual(outD, inR)) {
			return inp, nil, nil
		} else if (alTruthy(outSt) && alTruthy(xalStatMayBeEfP(outSt, xalStatQuiet(inp)))) {
			return xalOutputInputAliasNativeLoop(alTail(inputs), outR, outD, outSt, alCons(inp, needEf))
		} else {
			return xalOutputInputAliasNativeLoop(alTail(inputs), outR, outD, outSt, needEf)
		}
	}
}

// Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop).
// !caps: (!fs-ro !exec !try)
func xalOutputInputAlias(output any, inputs any) any {
	outR, _, outD := xalResolveOutNative(output)
	if (outR == nil) {
		return xalOutputInputAliasLoop(output, inputs, 16)
	} else {
		hit, needEf, fullFb := xalOutputInputAliasNativeLoop(inputs, outR, outD, xalStatQuiet(output), nil)
		if alTruthy(hit) {
			return alValues(hit, nil)
		} else if alTruthy(fullFb) {
			return xalOutputInputAliasLoop(output, inputs, 16)
		} else if (needEf == nil) {
			return alValues(nil, nil)
		} else {
			return xalOutputInputAliasLoop(output, inputs, 16)
		}
	}
}

// Normalize target triples (x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios,
// aarch64-apple-ios-sim, x86_64-pc-windows-msvc) or return nil on invalid targets.
func xalNormTarget(tgt string) any {
	if (alEqual(tgt, "x86_64-linux") || alEqual(tgt, "x86-64-linux")) {
		return "x86_64-linux"
	} else if (alEqual(tgt, "aarch64-linux") ||
		alEqual(tgt, "arm64-linux") ||
		alEqual(tgt, "aarch64") ||
		alEqual(tgt, "arm64")) {
		return "aarch64-linux"
	} else if (alEqual(tgt, "aarch64-apple-darwin") ||
		alEqual(tgt, "arm64-darwin") ||
		alEqual(tgt, "macos-arm64") ||
		alEqual(tgt, "arm64-apple-darwin")) {
		return "aarch64-apple-darwin"
	} else if (alEqual(tgt, "aarch64-apple-ios") ||
		alEqual(tgt, "arm64-ios") ||
		alEqual(tgt, "arm64-apple-ios")) {
		return "aarch64-apple-ios"
	} else if (alEqual(tgt, "aarch64-apple-ios-sim") ||
		alEqual(tgt, "arm64-ios-sim") ||
		alEqual(tgt, "arm64-apple-ios-sim")) {
		return "aarch64-apple-ios-sim"
	} else if (alEqual(tgt, "x86_64-pc-windows-msvc") ||
		alEqual(tgt, "x86-64-pc-windows-msvc") ||
		alEqual(tgt, "x86-64-windows") ||
		alEqual(tgt, "x86_64-windows") ||
		alEqual(tgt, "win64")) {
		return "x86_64-pc-windows-msvc"
	} else {
		return nil
	}
}

// Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
// Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
// !caps: (!fs-ro !exec !try)
func xalPreflightBuild(cacheDir any, outElf any) (any, any, any, any, any) {
	if ((cacheDir == nil) ||
		(alLen(cacheDir) == 0) ||
		alTruthy(xalHasBadCtrlP(cacheDir)) ||
		(!(xalPathSymlinkHit(cacheDir) == nil))) {
		return alSym("bad-cache"), nil, nil, nil, nil
	} else {
		envBuf := xalReadProcEnv()
		cdirClean := xalStripTrailSlashes(cacheDir)
		cdirLst := xalLstatOrErr(cdirClean)
		if (envBuf == nil) {
			return alSym("fallback"), nil, nil, nil, nil
		} else if (alEq(cdirLst, alSym("err")) || (alTruthy(cdirLst) && ((nth(2, cdirLst) & 61440) == 40960))) {
			return alSym("bad-cache"), nil, nil, nil, nil
		} else {
			rawKf, _ := xalDefaultKeyFromEnv(envBuf)
			rawKd := func() any { if (alTruthy(rawKf) && (alLen(rawKf) > 1) && (alAt(rawKf, 0) == 47)) { return xalStripTrailSlashes(xalPathDirname(rawKf)) }; return nil }()
			rawOd := xalPathDirname(outElf)
			cdirR := func() any { if (alTruthy(cdirLst) && alTruthy(nth(3, cdirLst))) { return xalRealpathMissing(cdirClean) }; return nil }()
			kdLst := func() any { if alTruthy(rawKd) { return xalLstatQuiet(rawKd) }; return nil }()
			kdSym := alAnd(kdLst, func() any { return ((nth(2, kdLst) & 61440) == 40960) })
			kdirR := func() any { if (alTruthy(kdLst) && alTruthy(nth(3, kdLst)) && (!alTruthy(kdSym))) { return xalRealpathMissing(rawKd) }; return nil }()
			kfR := func() any { if alTruthy(kdirR) { return xalPathJoin(kdirR, xalPathBasename(rawKf)) }; return nil }()
			kfLst := func() any { if alTruthy(kfR) { return xalLstatQuiet(kfR) }; return nil }()
			odR := xalRealpathMissing(rawOd)
			odSt := func() any { if alTruthy(odR) { return xalStatQuiet(odR) }; return nil }()
			if alTruthy(kdSym) {
				return alSym("bad-key"), nil, nil, nil, nil
			} else if ((cdirR == nil) ||
				(kdirR == nil) ||
				(kfR == nil) ||
				(kfLst == nil) ||
				(!((nth(2, kfLst) & 61440) == 32768)) ||
				(odR == nil) ||
				(odSt == nil) ||
				(!(alTruthy(nth(3, odSt))))) {
				return alSym("fallback"), nil, nil, nil, nil
			} else {
				needTmp, needOld := xalCacheReapNeeds(cdirR)
				script := alCat("set -eu; umask 077; LC_ALL=C; export LC_ALL; ", "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; ", xalBsdHostScript(), xalChkPfxScript(), xalShMeScript(), xalPgsafeDefsScript(), "chk_pfx \"$rc\" && { [ \"$rc\" = \"$cdir\" ] || chk_pfx \"$cdir\"; } || exit 11; ", "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; ", "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; ", "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; ", "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; ", "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_e=0; _over=0; ", "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do ", "case \"${_e##*/}\" in '*'|'.[!.]*'|'..?*') [ -e \"$_e\" ] || [ -L \"$_e\" ] || continue;; esac; ", "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; ", "set -- \"$@\" \"$_e\"; done; ", "if [ \"$_over\" -eq 1 ]; then exit 10; fi; ", "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; ", "_nl=$(printf '\\n_'); _nl=${_nl%_}; ", "_k=0; _e1=$((4+_n_c)); _e2=$((_e1+_n_k)); _e3=$((_e2+_n_o)); _ou=; _oa=; ", "chk_anc() { [ \"$_f\" = directory ] || exit $2; ", "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; ", "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; ", "set -f; IFS=$_nl; for _ln in $_st; do _k=$((_k+1)); [ $# -gt 0 ] || exit 10; ", "_u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; ", "if [ \"$_k\" -eq 1 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && { [ \"$_a\" = 700 ] || [ \"$_a\" = 2700 ]; } || exit 11; ", "elif [ \"$_k\" -eq 2 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] || exit 12; ", "elif [ \"$_k\" -eq 3 ]; then [ \"$_u\" = \"$me\" ] && [ $((0$_a & 077)) -eq 0 ] && [ \"$_h\" = 1 ] && ", "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 12; ", "elif [ \"$_k\" -eq 4 ]; then [ \"$_f\" = directory ] || exit 13; _ou=$_u; _oa=$_a; ", "elif [ \"$_k\" -le \"$_e1\" ]; then chk_anc \"$1\" 11; ", "elif [ \"$_k\" -le \"$_e2\" ]; then chk_anc \"$1\" 12; ", "elif [ \"$_k\" -le \"$_e3\" ]; then chk_anc \"$1\" 13; ", "else [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] && [ \"$_h\" = 1 ] && ", "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 11; fi; ", "shift; done; unset IFS; set +f; ", "[ \"$_k\" -eq $((_e3+_n_e)) ] && [ $# -eq 0 ] || exit 10; ", "directory=$cdir; ", func() any { if alTruthy(needTmp) { return xalReapStaleTmpsScript() }; return "" }(), func() any { if alTruthy(needOld) { return xalReapOldFormatScript() }; return "" }(), "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then ", "printf 'P%s' \"$odir\"; ", "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi")
				res := sysExec([]any{"/bin/sh", "-c", script, "_", cdirClean, cdirR, rawKd, kdirR, kfR, odR}, "")
				rc := alHead(res)
				out := alHead(alTail(res))
				if (rc == 11) {
					return alSym("bad-cache"), nil, nil, nil, nil
				} else if (rc == 12) {
					return alSym("bad-key"), nil, nil, nil, nil
				} else if (rc == 13) {
					return alSym("bad-out"), nil, nil, nil, nil
				} else if ((!(rc == 0)) || (alLen(out) < 2)) {
					return alSym("fallback"), nil, nil, nil, nil
				} else {
					rawSec := xalReadInput(kfR)
					sec := func() any { if alTruthy(rawSec) { return xalTrimTrailLf(rawSec, alLen(rawSec)) }; return nil }()
					tag := alAt(out, 0)
					spath := alSub(out, 1, alLen(out))
					sinfo := func() any { if (tag == 80) { return []any{alSym("priv"), spath, ""} }; return []any{alSym("stage"), spath} }()
					if ((sec == nil) || (alLen(sec) < 32)) {
						xalCleanupStageInfo(sinfo)
						return alSym("bad-key"), nil, nil, nil, nil
					} else {
						return alSym("ok"), cdirR, kfR, sec, sinfo
					}
				}
			}
		}
	}
}

// Diagnose a --cache-dir that exists but cannot be searched, or that sits below a directory that cannot be searched,
// returning a clear error string (nil when the directory is accessible or does not exist yet).
// !caps: (!fs-ro !try)
func xalCacheDirAccessErr(cacheDir string) any {
	c := xalStripTrailSlashes(cacheDir)
	st := xalLstatOrErr(c)
	if alEq(st, alSym("err")) {
		return alCat("Cannot access XAO cache directory (permission denied or not a directory): ", cacheDir)
	} else if (alTruthy(st) && alTruthy(nth(3, st)) && alEq(xalLstatOrErr(xalPathJoin(c, ".")), alSym("err"))) {
		return alCat("Cannot access XAO cache directory (permission denied): ", cacheDir)
	} else {
		return nil
	}
}

// Run the independent filesystem preflight while the coordinator hashes compiler bytes.
// local
// !caps: (!fs-ro !exec !actors !try)
func xalPreflightWorker(parent AlPid[any], cacheDir string, outElf string) any {
	res := xaTry(
		func() any {
			status, dir, key, secret, stage := xalPreflightBuild(cacheDir, outElf)
			return []any{status, dir, key, secret, stage}
		},
	)
	return send(parent, []any{alSym("xal-preflight"), self(), res})
}

// Keep the compiler snapshot local; only the small preflight result crosses an actor boundary.
// Serial/one-worker builds and small compiler files keep the cheaper sequential path.
// local
// !caps: (!fs-ro !exec !actors !try)
func xalPreflightAndKey(cacheDir string, outElf string, target string, tcMode string, bytes string, workers int64) (any, any, any, any, any, any) {
	if ((!(workers == 1)) && (alLen(bytes) >= 4194304)) {
		worker := spawn(xalPreflightWorker, []any{self(), cacheDir, outElf})
		compKey := xalCompilerCacheKeyTc(target, tcMode, bytes)
		r := func() any {
			__xar_msg := alRecv() // recv-match
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 3) && (alAt(__xar_msg, 0) == alSym("xal-preflight")) && true && true) {
				pid := alAt(__xar_msg, 1)
				_ = pid
				result := alAt(__xar_msg, 2)
				_ = result
				if alEqual(pid, worker) {
					return result
				}
			}
			return nil
		}()
		if alEq(alAt(r, 0), alSym("ok")) {
			p := alAt(r, 1)
			return alAt(p, 0), alAt(p, 1), alAt(p, 2), alAt(p, 3), alAt(p, 4), compKey
		} else {
			panic(alAt(r, 1))
		}
	} else {
		pstat, pdir, kp, sec, sinfo := xalPreflightBuild(cacheDir, outElf)
		return pstat, pdir, kp, sec, sinfo, nil
	}
}

// Encode typechecking, verification, float contraction, `-O2`, `--acr`/`--acr-coop`, and AArch64 LSE into the cache key.
func xalCompilerBuildModeEx(tcMode string, verifyIr bool, fpc string, o2 bool, acrMode string, a64Lse string) string {
	m0 := xalCompilerBuildMode(tcMode, verifyIr, fpc)
	m1 := func() any { if alTruthy(o2) { return alCat(m0, "+O2") }; return m0 }()
	m2 := func() any {
		if alEqual(acrMode, "acr") {
			return alCat(m1, "+acr")
		} else if alEqual(acrMode, "acr-coop") {
			return alCat(m1, "+acr-coop")
		} else {
			return m1
		}
	}()
	return xalCompilerBuildModeLse(m2, a64Lse)
}

// Detect the `+O2` optimization suffix in a compiler build mode.
func xalO2ModeP(mode string) bool {
	return (stringFind(mode, "+O2", 0) >= 0)
}

// Recover the ACR runtime mode (`"acr-coop"`, `"acr"`, or `""`) from a compiler build mode.
func xalAcrModeOf(mode string) string {
	if (stringFind(mode, "+acr-coop", 0) >= 0) {
		return "acr-coop"
	} else if (stringFind(mode, "+acr", 0) >= 0) {
		return "acr"
	} else {
		return ""
	}
}

// Recover the AArch64 LSE override flag (`"--no-a64-lse"`, `"--a64-lse"`, or `nil`) from a compiler build mode.
// local
func xalA64LseDdFlag(mode string) any {
	if (stringFind(mode, "+no-a64-lse", 0) >= 0) {
		return "--no-a64-lse"
	} else if (stringFind(mode, "+a64-lse", 0) >= 0) {
		return "--a64-lse"
	} else {
		return nil
	}
}

// Recover the AArch64 dotprod override flag (`"--no-a64-dotprod"`, `"--a64-dotprod"`, or `nil`) from a build mode.
// local
func xalA64DpDdFlag(mode string) any {
	if (stringFind(mode, "+no-a64-dotprod", 0) >= 0) {
		return "--no-a64-dotprod"
	} else if (stringFind(mode, "+a64-dotprod", 0) >= 0) {
		return "--a64-dotprod"
	} else {
		return nil
	}
}

// Compiler flags after `--` forwarded to user and stdlib compilation jobs (`--verify-ir` first for `xa-cli-verify-ir-p`).
func xalBuildDdFlagsExt(mode string) XalStrlist {
	acr := xalAcrModeOf(mode)
	lse := xalA64LseDdFlag(mode)
	dp := xalA64DpDdFlag(mode)
	return append(
		func() any { if alTruthy(xalVerifyIrModeP(mode)) { return []any{"--verify-ir"} }; return nil }(),
		append(
			func() any { if (stringFind(mode, "+fp-contract=fast", 0) >= 0) { return []any{"--fp-contract=fast"} }; return nil }(),
			append(
				func() any { if alTruthy(xalO2ModeP(mode)) { return []any{"-O2"} }; return nil }(),
				append(
					func() any {
						if alEqual(acr, "acr") {
							return []any{"--acr"}
						} else if alEqual(acr, "acr-coop") {
							return []any{"--acr-coop"}
						} else {
							return nil
						}
					}(),
					append(
						func() any { if alTruthy(lse) { return []any{lse} }; return nil }(),
						func() any { if alTruthy(dp) { return []any{dp} }; return nil }(),
					),
				),
			),
		),
	)
}

// Cache key for `_runtime_acr_<sha>.xao2`: keyed per compiler binary and target so one ACR runtime serves all modes.
func xalRtAcrKey(target string, compKey string, compBytes any) string {
	if stringp(compBytes) {
		return xalHash16Multi([]any{xalCacheFormatVer(), target, "acr-rt1", sha256(compBytes)})
	} else {
		return compKey
	}
}

// Probe before using the post-delimiter flag that older compilers would silently ignore.
// local
// !caps: !exec
func xalCompilerVerifyIrP(compiler string) bool {
	r := sysExec([]any{compiler, "--call", "xa-cli-verify-ir-p", "--", "--verify-ir"}, "")
	return ((alHead(r) == 0) && alEqual(nth(1, r), "t\n"))
}

// Build with a compiler mode that encodes typechecking and optional IR verification for the cache.
// !caps: (!io !fs !exec !actors !try)
func xalBuildManifestTargetTc(manifestPath any, outElf any, compilerBin any, cacheDir any, wbPair any, target any, tcMode any) any {
	ntgt := xalNormTarget(func() any { if ((target == nil) || alEqual(target, "")) { return "x86_64-linux" }; return target }())
	tcm := func() any { if ((tcMode == nil) || alEqual(tcMode, "")) { return "" }; return tcMode }()
	cacc := func() any { if ((cacheDir == nil) || alEqual(cacheDir, "")) { return nil }; return xalCacheDirAccessErr(cacheDir) }()
	if (ntgt == nil) {
		return alValues(nil, alCat("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): ", target))
	} else if alTruthy(cacc) {
		return alValues(nil, cacc)
	} else {
		bytes := xalReadInput(compilerBin)
		if (bytes == nil) {
			return alValues(nil, alCat("Cannot read native compiler: ", compilerBin))
		} else {
			prePlan := xalPathJoin(cacheDir, xalPlanFileNameFor(ntgt))
			calias, cerr := xalOutputCacheAlias(outElf, cacheDir, nil, prePlan, nil)
			if alTruthy(cerr) {
				return alValues(nil, cerr)
			} else if alTruthy(calias) {
				return alValues(nil, calias)
			} else {
				upaths, merr := xalReadManifest(manifestPath)
				ialias, ierr := func() any { if (!alTruthy(merr)) { return xalOutputInputAlias(outElf, alCons(compilerBin, alCons(manifestPath, upaths))) }; return alValues(nil, nil) }()
				if alTruthy(merr) {
					return alValues(nil, merr)
				} else if alTruthy(ierr) {
					return alValues(nil, ierr)
				} else if alTruthy(ialias) {
					return alValues(nil, alCat("XAO output aliases a build input: ", ialias))
				} else {
					pstat, pdir, kp, sec, sinfo, preKey := xalPreflightAndKey(cacheDir, outElf, ntgt, tcm, bytes, alHead(wbPair))
					if alEq(pstat, alSym("bad-cache")) {
						return alValues(nil, "XAO cache must be a private, user-owned directory containing regular cache files")
					} else if alEq(pstat, alSym("bad-key")) {
						return alValues(nil, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)")
					} else if alEq(pstat, alSym("bad-out")) {
						return alValues(nil, "Cannot stage XAO output under an untrusted or inaccessible directory")
					} else if alEq(pstat, alSym("ok")) {
						key := alOr(preKey, func() any { return xalCompilerCacheKeyTc(ntgt, tcm, bytes) })
						sdir := func() any { if (alTruthy(sinfo) && alEq(alAt(sinfo, 0), alSym("stage"))) { return alAt(sinfo, 1) }; return nil }()
						return xalBuildManifestPrivate(
							manifestPath,
							outElf,
							[]any{nil, key, compilerBin, sec, ntgt, kp, sdir, bytes, sinfo, upaths, tcm},
							pdir,
							wbPair,
						)
					} else {
						privateDir := xalPrepareCacheDir(cacheDir)
						if (privateDir == nil) {
							return alValues(nil, "XAO cache must be a private, user-owned directory containing regular cache files")
						} else {
							secret, keyPath, serr := xalResolveCacheSecretWithPath()
							if alTruthy(serr) {
								return alValues(nil, serr)
							} else {
								key := alOr(preKey, func() any { return xalCompilerCacheKeyTc(ntgt, tcm, bytes) })
								return xalBuildManifestPrivate(
									manifestPath,
									outElf,
									[]any{nil, key, compilerBin, secret, ntgt, keyPath, nil, bytes, nil, upaths, tcm},
									privateDir,
									wbPair,
								)
							}
						}
					}
				}
			}
		}
	}
}

// Top-level incremental manifest builder defaulting to normal typechecking.
// !caps: (!io !fs !exec !actors !try)
func xalBuildManifestTarget(manifestPath any, outElf any, compilerBin any, cacheDir any, wbPair any, target any) any {
	return xalBuildManifestTargetTc(manifestPath, outElf, compilerBin, cacheDir, wbPair, target, "")
}

// Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib.
// !caps: (!io !fs !exec !actors !try)
func xalRtCompileWorker(parent AlPid[any], job []any) any {
	err := xalExecCompileJob(job)
	return send(parent, []any{alSym("rt-done"), self(), err})
}

// Wait for the background _runtime compilation actor (if spawned) and return its error status.
// !caps: !actors
func xalJoinRtActor(rtPid any) any {
	if (rtPid == nil) {
		return nil
	} else {
		__xar_msg := alRecv() // recv-match
		if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 3) && (alAt(__xar_msg, 0) == alSym("rt-done")) && true && true) {
			pid := alAt(__xar_msg, 1)
			_ = pid
			err := alAt(__xar_msg, 2)
			_ = err
			if alEqual(pid, rtPid) {
				return err
			}
		}
		return nil
	}
}

// Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds.
// !caps: (!io !fs !exec !actors !try)
func xalIncrPipeline(userPaths any, fstats any, srcMap any, rtX2 any, rtHit any, rtRaw any, rtSeqJob any, manifestPath any, outElf any, compilerBin any, compKey any, compilerLabel any, secret any, target any, isA64 any, cacheDir any, nw any, bssSize any, tScan0 any, tcMode any) any {
	return xalLetChain(
		xalPipeFail(),
		nUser(xalListLen(userPaths))(
			bindOk(
				effPaths(effFstats, effSrcMap, preTxt, xmeMowners, xmeIowners, macErr),
				xalPrepareMacroFstatsWith(userPaths, fstats, srcMap, compKey, cacheDir, compilerBin, secret, nw),
			),
			sigCachePath(xalPathJoin(cacheDir, xalSigFileNameFor(target))),
			sigCache0(xalLoadSigCache(secret, sigCachePath)),
			func() any {
				_, _, _, _ = xalPrepAllSources(userPaths, effFstats, sigCache0)
				return nil
			}(),
			missMap(xalRunScanMissesWith(misses, nw, effSrcMap)),
			changed(xalFirstMissingScan(misses, missMap)),
			failWhen(changed, alCat("Source changed during XAO build: ", changed)),
			func() any {
				_, _, _ = xalMergeAllSummaries(userPaths, hitMap, missMap, sigCache0)
				return nil
			}(),
			_sv(func() any { if (!(misses == nil)) { return xalSaveSigCache(secret, sigCachePath, sigCache1) }; return nil }()),
			includeStdlib((!alTruthy(hasStdParse))),
			scanNs(alWrap((sysTimeNs() - tScan0))),
			tComp0(sysTimeNs()),
			stdX2(xalPathJoin(cacheDir, alCat("_stdlib_", compKey, ".xao2"))),
			stdRaw0(func() any { if alTruthy(includeStdlib) { return xalReadAuthentic(secret, stdX2) }; return nil }()),
			stdHit(func() any { if alTruthy(includeStdlib) { return (!(stdRaw0 == nil)) }; return true }()),
			stdEntry(
				func() any {
					if alEqual(target, "aarch64-linux") {
						return "xa-compile-stdlib-xao-a64"
					} else {
						return "xa-compile-stdlib-xao-air-x64"
					}
				}(),
			),
			bj0(func() any { if (alTruthy(includeStdlib) && (!alTruthy(stdHit))) { return []any{[]any{alSym("base"), compilerBin, stdEntry, "_stdlib", cacheDir, stdX2, 500000, secret, tcMode}} }; return nil }()),
			baseJobs(func() any { if alTruthy(rtSeqJob) { return alCons(rtSeqJob, bj0) }; return bj0 }()),
			func() any {
				_, _ = xalXifCollectLoopWith(
				userPaths,
				effPaths,
				hashes,
				sizes,
				0,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				effSrcMap,
				nil,
				nil,
			)
				return nil
			}(),
			failIf(xalRunCompileJobs(append(baseJobs, xifJobs), nw)),
			stdRaw(func() any { if (alTruthy(includeStdlib) && (stdRaw0 == nil)) { return xalReadAuthentic(secret, stdX2) }; return stdRaw0 }()),
			bindOk(
				stdObj(serr),
				func() any { if alTruthy(includeStdlib) { return func() any { if (stdRaw == nil) { return alValues(nil, alCat("Missing or unauthenticated XAO2 cache file: ", stdX2)) }; return xalDecodeXao2Safe(stdRaw) }() }; return alValues(nil, nil) }(),
			),
			gmap0(
				func() any {
					if alTruthy(includeStdlib) {
						eb := alAt(stdObj, 14)
						return xalSeedStdlibSigs(eb, 0, alLen(eb), map[any]any{})
					} else {
						return map[any]any{}
					}
				}(),
			),
			umap0(func() any { if alTruthy(includeStdlib) { return xalUnpackU64Map(alAt(stdObj, 16)) }; return map[any]any{} }()),
			cmap0(func() any { if alTruthy(includeStdlib) { return xalUnpackU64Map(alAt(stdObj, 18)) }; return map[any]any{} }()),
			func() any {
				_, _, _ = xalMergeAllSigs(sums, gmap0, umap0, cmap0)
				return nil
			}(),
			bindOk(imap0(lerr), xalXifLoadAll(xifXps, secret, 0, map[any]any{})),
			failIf(
				alOr(
					xalXifDupCheck(0, alLen(xifXps), imap0, userPaths, map[any]any{}),
					func() any {
						return func() any {
							if alTruthy(xalXifAnyTraitP(0, alLen(xifXps), imap0)) {
								nU := alLen(xifXps)
								modExps := xalPreludeModExports(preTxt, xalImapModExports(0, nU, imap0, map[any]any{}))
								mowners := xalMergeOwnerMap(
									xmeMowners,
									xalPreludeMacroOwners(preTxt, nUser, xalMacroOwnerMap(userPaths, 0, map[any]any{})),
								)
								iowners := xalMergeOwnerMap(xmeIowners, xalImportOwnerMap(userPaths, modExps, 0, map[any]any{}))
								sowners := xalScopeOwnerMap(userPaths, modExps, 0, map[any]any{})
								return xalXifTraitCollideCheckWith(imap0, sums, nU, userPaths, mowners, iowners, sowners)
							} else {
								return nil
							}
						}()
					},
				),
			),
			bindOk(
				imap(rerr),
				xalXifRefine(
					imap0,
					xalXifContext(imap0, nUser, map[any]any{}),
					sums,
					userPaths,
					effPaths,
					hashes,
					sizes,
					compKey,
					cacheDir,
					compilerBin,
					secret,
					effSrcMap,
					nw,
				),
			),
			sovr(xalStdlibOverrides(sums, gmap0, map[any]any{})),
			ictx(
				xalXifWithPins(
					xalXifContext(imap, nUser, xalSigStdlibOverrides(0, nUser, imap, gmap0, sovr)),
					xalDbasePins(imap0, nUser),
				),
			),
			func() any {
				_, _, _ = xalSigOverrideSigs(
				mapKeys(alAt(ictx, 2)),
				alAt(ictx, 2),
				alAt(ictx, 4),
				sovr,
				xalXifSeedGmap(mapKeys(alAt(ictx, 2)), alAt(ictx, 2), gmap1),
				umap,
				cmap,
			)
				return nil
			}(),
			cmap2(xalXifSeedImplCaps(mapKeys(alAt(ictx, 2)), alAt(ictx, 2), cmap1)),
			raws0(
				func() any {
					m0 := func() any { if alTruthy(rtRaw) { return alPut(map[any]any{}, rtX2, rtRaw) }; return map[any]any{} }()
					if alTruthy(stdRaw) {
						return alPut(m0, stdX2, stdRaw)
					} else {
						return m0
					}
				}(),
			),
			func() any {
				_, _, _, _, _ = xalPlanAllObjs(
				userPaths,
				effPaths,
				hashes,
				sizes,
				sums,
				[]any{compilerBin, compKey, cacheDir, gmap, umap2, cmap2, secret, ictx, alCons(target, tcMode)},
				raws0,
			)
				return nil
			}(),
			failIf(xalRunCompileJobs(compJobs, nw)),
			allX2s(alCons(rtX2, func() any { if alTruthy(includeStdlib) { return alCons(stdX2, userX2s) }; return userX2s }())),
			btot(alWrap((1 + func() any { if alTruthy(includeStdlib) { return 1 }; return 0 }()))),
			bhits(alWrap((func() any { if alTruthy(rtHit) { return 1 }; return 0 }() + func() any { if (alTruthy(includeStdlib) && alTruthy(stdHit)) { return 1 }; return 0 }()))),
			hits(alWrap((bhits + uhits))),
			missesTot(alWrap((alWrap((btot - bhits)) + umisses))),
			meta(
				[]any{
					outElf,
					manifestPath,
					compilerLabel,
					cacheDir,
					nUser,
					includeStdlib,
					hits,
					missesTot,
					uhits,
					umisses,
					rtHit,
					stdHit,
					nw,
					bssSize,
					secret,
				},
			),
		),
		[]any{allX2s, meta, scanNs, tComp0, nil, rawsMap},
	)
}

// Wrap an incremental-pipeline error in its 6-slot result vector `#(nil nil 0 0 err nil)`.
// local
func xalPipeFail(err any) []any {
	return []any{nil, nil, 0, 0, err, nil}
}

// Validate target/mode flags (`-O2` works on x86_64-linux and aarch64-linux; `--acr` is x86_64-linux only)
// and probe the exact compiler snapshot before enabling verified jobs.
// !caps: (!io !fs !exec !actors !try)
func xalRunMissBuild(userPaths any, fstats any, srcMap any, mkey any, planPath any, manifestPath any, outElf any, compilerBin any, compBytes any, compKey any, compilerLabel any, secret any, target any, isA64 any, cacheDir any, nw any, bssSize any, tTot0 any, tScan0 any, stageInfo any, tcMode any) any {
	if (alTruthy(isA64) && (!(alEqual(xalAcrModeOf(tcMode), "")))) {
		return xalFailStaged(
			stageInfo,
			"--acr / --acr-coop in alien-link is currently supported for x86_64-linux only",
		)
	} else if (alTruthy(xalVerifyIrModeP(tcMode)) && (!alTruthy(xalCompilerVerifyIrP(compilerBin)))) {
		return xalFailStaged(stageInfo, "Compiler does not support --verify-ir")
	} else {
		return xalRunMissBuildChecked(
			userPaths,
			fstats,
			srcMap,
			mkey,
			planPath,
			manifestPath,
			outElf,
			compilerBin,
			compBytes,
			compKey,
			compilerLabel,
			secret,
			target,
			isA64,
			cacheDir,
			nw,
			bssSize,
			tTot0,
			tScan0,
			stageInfo,
			tcMode,
		)
	}
}

// Execute the object pipeline with the accepted compiler and save the authenticated plan.
// local
// !caps: (!io !fs !exec !actors !try)
func xalRunMissBuildChecked(userPaths any, fstats any, srcMap any, mkey any, planPath any, manifestPath any, outElf any, compilerBin any, compBytes any, compKey any, compilerLabel any, secret any, target any, isA64 any, cacheDir any, nw any, bssSize any, tTot0 any, tScan0 any, stageInfo any, tcMode any) any {
	acrP := (!(alEqual(xalAcrModeOf(tcMode), "")))
	rtX2 := func() any { if alTruthy(acrP) { return xalPathJoin(cacheDir, alCat("_runtime_acr_", xalRtAcrKey(target, compKey, compBytes), ".xao2")) }; return xalPathJoin(cacheDir, alCat("_runtime_", compKey, ".xao2")) }()
	rtRaw := xalReadAuthentic(secret, rtX2)
	rtHit := (!(rtRaw == nil))
	rtEntry := func() any {
		if alEqual(target, "aarch64-linux") {
			return "xa-compile-rt-xao-a64"
		} else if alTruthy(acrP) {
			return "xa-compile-rt-acr-xao-air-x64"
		} else {
			return "xa-compile-rt-xao-air-x64"
		}
	}()
	rtBmode := func() any {
		if alTruthy(isA64) {
			m0 := func() any {
				if (stringFind(tcMode, "+no-a64-lse", 0) >= 0) {
					return "+no-a64-lse"
				} else if (stringFind(tcMode, "+a64-lse", 0) >= 0) {
					return "+a64-lse"
				} else {
					return ""
				}
			}()
			m1 := func() any {
				if (stringFind(tcMode, "+no-a64-dotprod", 0) >= 0) {
					return alCat(m0, "+no-a64-dotprod")
				} else if (stringFind(tcMode, "+a64-dotprod", 0) >= 0) {
					return alCat(m0, "+a64-dotprod")
				} else {
					return m0
				}
			}()
			if alEqual(m1, "") {
				return nil
			} else {
				return m1
			}
		} else {
			return nil
		}
	}()
	rtJob := func() any {
		if (!alTruthy(rtHit)) {
			if alTruthy(rtBmode) {
				return []any{
					alSym("base"),
					compilerBin,
					rtEntry,
					func() any { if alTruthy(acrP) { return "_runtime_acr" }; return "_runtime" }(),
					cacheDir,
					rtX2,
					200000,
					secret,
					rtBmode,
				}
			} else {
				return []any{
					alSym("base"),
					compilerBin,
					rtEntry,
					func() any { if alTruthy(acrP) { return "_runtime_acr" }; return "_runtime" }(),
					cacheDir,
					rtX2,
					200000,
					secret,
				}
			}
		} else {
			return nil
		}
	}()
	rtPid := func() any { if (alTruthy(rtJob) && (nw > 1)) { return spawn(xalRtCompileWorker, []any{self(), rtJob}) }; return nil }()
	rtSeqJob := func() any { if (alTruthy(rtJob) && (nw <= 1)) { return rtJob }; return nil }()
	pres := xalT21aRunPipe(
		func() any {
			return xalIncrPipeline(
				userPaths,
				fstats,
				srcMap,
				rtX2,
				rtHit,
				rtRaw,
				rtSeqJob,
				manifestPath,
				outElf,
				compilerBin,
				compKey,
				compilerLabel,
				secret,
				target,
				isA64,
				cacheDir,
				nw,
				bssSize,
				tScan0,
				tcMode,
			)
		},
	)
	rtErr := xalJoinRtActor(rtPid)
	pipeErr := alAt(pres, 4)
	if alTruthy(pipeErr) {
		return xalFailStaged(stageInfo, pipeErr)
	} else if alTruthy(rtErr) {
		return xalFailStaged(stageInfo, rtErr)
	} else {
		allX2s := alAt(pres, 0)
		meta := alAt(pres, 1)
		scanNs := alAt(pres, 2)
		compNs := alWrap((sysTimeNs() - alAt(pres, 3)))
		rawsMap := alAt(pres, 5)
		_sp := xalSavePlan(secret, planPath, mkey, alAt(meta, 5), allX2s)
		return xalFinishBuildStaged(allX2s, nil, rawsMap, meta, tTot0, scanNs, compNs, stageInfo)
	}
}

// Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700).
// !caps: (!io !fs !try)
func xalEnsureCachedCompilerSnap(cacheDir any, compKey any, compBytes any) any {
	snap := xalPathJoin(cacheDir, alCat("_compiler_", compKey, ".bin"))
	st := xalLstatQuiet(snap)
	if (alTruthy(st) &&
		((nth(2, st) & 61440) == 32768) &&
		(alHead(st) == alLen(compBytes)) &&
		(!((nth(2, st) & 64) == 0)) &&
		alTruthy(func() any {
			existing := xalReadInput(snap)
			return alAnd(existing, func() any { return alEqual(existing, compBytes) })
		}())) {
		return snap
	} else {
		wr := xaTry(
			func() any {
				return xalAtomicWrite(compBytes, snap, 448, "comp")
			},
		)
		if (alEq(alAt(wr, 0), alSym("ok")) && alTruthy(alAt(wr, 1))) {
			return snap
		} else {
			return nil
		}
	}
}

// Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build.
// !caps: (!io !fs !exec !actors !try)
func xalRunMissWithCompiler(userPaths any, fstats any, srcMap any, mkey any, planPath any, manifestPath any, outElf any, compilerBin any, compBytes any, compKey any, compilerLabel any, secret any, target any, isA64 any, cacheDir any, nw any, bssSize any, tTot0 any, tScan0 any, stageInfo any, tcMode any) any {
	if (!(compilerBin == nil)) {
		return xalRunMissBuild(
			userPaths,
			fstats,
			srcMap,
			mkey,
			planPath,
			manifestPath,
			outElf,
			compilerBin,
			compBytes,
			compKey,
			compilerLabel,
			secret,
			target,
			isA64,
			cacheDir,
			nw,
			bssSize,
			tTot0,
			tScan0,
			stageInfo,
			tcMode,
		)
	} else if (compBytes == nil) {
		return xalFailStaged(stageInfo, "Cannot write the native compiler snapshot")
	} else {
		cachedSnap := xalEnsureCachedCompilerSnap(cacheDir, compKey, compBytes)
		if alTruthy(cachedSnap) {
			return xalRunMissBuild(
				userPaths,
				fstats,
				srcMap,
				mkey,
				planPath,
				manifestPath,
				outElf,
				cachedSnap,
				compBytes,
				compKey,
				compilerLabel,
				secret,
				target,
				isA64,
				cacheDir,
				nw,
				bssSize,
				tTot0,
				tScan0,
				stageInfo,
				tcMode,
			)
		} else {
			dir, err := xalOutputStaging(outElf)
			if alTruthy(err) {
				return xalFailStaged(stageInfo, err)
			} else {
				snapshot := xalPathJoin(dir, "compiler")
				written := xaTry(
					func() any {
						return bytesWriteFile(compBytes, snapshot, 448)
					},
				)
				if alEq(alAt(written, 0), alSym("ok")) {
					stats, buildErr := xalRunMissBuild(
	userPaths,
	fstats,
	srcMap,
	mkey,
	planPath,
	manifestPath,
	outElf,
	snapshot,
	compBytes,
	compKey,
	compilerLabel,
	secret,
	target,
	isA64,
	cacheDir,
	nw,
	bssSize,
	tTot0,
	tScan0,
	stageInfo,
	tcMode,
)
					xalRmTempDir(dir)
					return alValues(stats, buildErr)
				} else {
					xalRmTempDir(dir)
					xalCleanupStageInfo(stageInfo)
					return alValues(nil, "Cannot write the native compiler snapshot")
				}
			}
		}
	}
}

// Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking.
// !caps: (!io !fs !exec !actors !try)
func xalBuildManifestPrivate(manifestPath string, outElf string, compiler []any, cacheDir string, wbPair XalIntpair) any {
	workers := alHead(wbPair)
	bssSize := alTail(wbPair)
	tTot0 := sysTimeNs()
	compilerBin := alAt(compiler, 0)
	compKey := alAt(compiler, 1)
	compilerLabel := alAt(compiler, 2)
	secret := alAt(compiler, 3)
	rawTarget := alVecGetOr(compiler, 4, "x86_64-linux")
	keyPath := alVecGetOr(compiler, 5, nil)
	stagingDir := alVecGetOr(compiler, 6, nil)
	compBytes := alVecGetOr(compiler, 7, nil)
	stageInfo := alVecGetOr(compiler, 8, nil)
	preUpaths := alVecGetOr(compiler, 9, nil)
	tcMode := alVecGetOr(compiler, 10, "")
	target := xalNormTarget(func() any { if ((rawTarget == nil) || alEqual(rawTarget, "")) { return "x86_64-linux" }; return rawTarget }())
	isA64 := alEqual(target, "aarch64-linux")
	if (target == nil) {
		return xalFailStaged(
			stageInfo,
			alCat("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): ", rawTarget),
		)
	} else if ((workers < 0) || (workers > 64)) {
		return xalFailStaged(stageInfo, "Invalid workers (must be 0..64)")
	} else if ((bssSize < 0) || (bssSize > 268435456)) {
		return xalFailStaged(stageInfo, "Invalid bss-size (must be 0..268435456)")
	} else if (alTruthy(xalDbgModeP(tcMode)) &&
		(!(alEqual(target, "x86_64-linux") || alEqual(target, "aarch64-linux")))) {
		return xalFailStaged(
			stageInfo,
			alCat("-g / --debug-prefix-map is only supported on Linux ELF64 targets (x86_64-linux, aarch64-linux), not ", target),
		)
	} else if alEqual(target, "aarch64-apple-darwin") {
		return xalBuildMachoManifest(manifestPath, outElf, compiler, cacheDir, wbPair, tTot0)
	} else if (alEqual(target, "aarch64-apple-ios") ||
		alEqual(target, "aarch64-apple-ios-sim") ||
		alEqual(target, "x86_64-pc-windows-msvc")) {
		return xalBuildExtTargetManifest(target, manifestPath, outElf, compiler, cacheDir, wbPair, tTot0)
	} else if alTruthy(xalDbgModeP(tcMode)) {
		return xalBuildLinuxDbgManifest(target, manifestPath, outElf, compiler, cacheDir, wbPair, tTot0)
	} else {
		return xalLetChain(
			xalFailStaged(stageInfo),
			(nw(func() any { if (workers <= 0) { return 4 }; return workers }()))(
				tScan0(sysTimeNs()),
				planPath(xalPathJoin(cacheDir, xalPlanFileNameFor(target))),
				bindOk(calias(cerr), xalOutputCacheAlias(outElf, cacheDir, keyPath, planPath, stagingDir)),
				failIf(calias),
				func() any {
					_, _ = func() any { if alTruthy(preUpaths) { return alValues(preUpaths, nil) }; return xalReadManifest(manifestPath) }()
					return nil
				}(),
				func() any {
					_, _ = func() any { if ((!alTruthy(merr)) && (preUpaths == nil)) { return xalOutputInputAlias(outElf, alCons(compilerLabel, alCons(manifestPath, userPaths))) }; return alValues(nil, nil) }()
					return nil
				}(),
				failIf(merr),
				failIf(aliasErr),
				failWhen(alias, alCat("XAO output aliases a build input: ", alias)),
				bindOk(fstats(srcMap, ferr), xalHashAllSourcesWithSrcs(userPaths, nw)),
				nUser(xalListLen(userPaths)),
				mkey(xalManifestKey(compKey, fstats)),
				func() any {
					_, _, _, _ = xalTryLoadPlanPar(secret, planPath, mkey, cacheDir, nw)
					return nil
				}(),
			),
			func() any {
				if alTruthy(planOk) {
					scanNs := alWrap((sysTimeNs() - tScan0))
					nAll := xalListLen(pX2s)
					meta := []any{
						outElf,
						manifestPath,
						compilerLabel,
						cacheDir,
						nUser,
						pIncStd,
						nAll,
						0,
						nUser,
						0,
						true,
						true,
						nw,
						bssSize,
						secret,
					}
					return xalFinishBuildStaged(pX2s, pRaws, nil, meta, tTot0, scanNs, 0, stageInfo)
				} else {
					dupErr := xalManifestDupErrWithSrcs(userPaths, nw, srcMap)
					if stringp(dupErr) {
						return xalFailStaged(stageInfo, dupErr)
					} else {
						return xalRunMissWithCompiler(
							userPaths,
							fstats,
							srcMap,
							mkey,
							planPath,
							manifestPath,
							outElf,
							compilerBin,
							compBytes,
							compKey,
							compilerLabel,
							secret,
							target,
							isA64,
							cacheDir,
							nw,
							bssSize,
							tTot0,
							tScan0,
							stageInfo,
							tcMode,
						)
					}
				}
			}(),
		)
	}
}

// Module prefix of a qualified name (`m` of `m/f`), or "" for an unqualified name, as `xa-tr-name-mod` reads it.
func xalTgenModOf(nm string) string {
	sl := xalXifLastSlash(nm, 0, alLen(nm), -1)
	if (sl <= 0) {
		return ""
	} else {
		return alSub(nm, 0, sl)
	}
}

// A published name: non-empty, lowercase, outside the reserved `__xat_` namespace.
func xalTgenNameP(nm any) bool {
	return (stringp(nm) &&
		(alLen(nm) > 0) &&
		alEqual(nm, stringDowncase(nm)) &&
		(stringFind(nm, "__xat_", 0) < 0))
}

// An integer in `[lo, hi)`.
func xalTgenIntInP(x any, lo int64, hi int64) bool {
	return (numberp(x) && (!f64p(x)) && (x >= lo) && (x < hi))
}

// One generic header entry: a bare type or effect parameter, or a constrained `(a Trait ...)` list of symbols.
func xalTgenTpP(x any) bool {
	return ((symbolp(x) && (!(x == nil))) ||
		(pairp(x) && alTruthy(xalXifProperListP(x)) && pairp(alTail(x)) && alTruthy(xalXifSymListP(x))))
}

// Every entry of a header tail is a valid generic parameter, and at least one (`seen`) carries a trait constraint.
func xalTgenTpsP(xs any, seen bool) bool {
	if (xs == nil) {
		return seen
	} else if (pairp(xs) && symbolp(alHead(xs)) && alEqual(stringDowncase(alStr(alHead(xs))), ":where")) {
		return xalT15WhereP(alTail(xs))
	} else if (pairp(xs) && alTruthy(xalTgenTpP(alHead(xs)))) {
		return xalTgenTpsP(alTail(xs), alOr(seen, func() any { return pairp(alHead(xs)) }))
	} else {
		return nil
	}
}

// The template definition: a proper `def`/`def-`/`defun`/`defun-local` form defining exactly `nm` under a
// constrained generic header, with a proper parameter list and a body.
func xalTgenDefP(f any, nm string) bool {
	return (pairp(f) &&
		alTruthy(xalXifProperListP(f)) &&
		(xalListLen(f) >= 4) &&
		symbolp(alHead(f)) &&
		(!(alHead(f) == nil)) &&
		alTruthy(func() any {
			h := stringDowncase(alStr(alHead(f)))
			return (alEqual(h, "def") || alEqual(h, "def-") || alEqual(h, "defun") || alEqual(h, "defun-local"))
		}()) &&
		alTruthy(func() any {
			hdr := nth(1, f)
			return alAnd(
				pairp(hdr),
				func() any {
					return alAnd(
						xalXifProperListP(hdr),
						func() any {
							return alAnd(
								symbolp(alHead(hdr)),
								func() any {
									return alAnd(
										(!(alHead(hdr) == nil)),
										func() any {
											return alAnd(
												alEqual(stringDowncase(alStr(alHead(hdr))), nm),
												func() any {
													return xalTgenTpsP(alTail(hdr), nil)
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
		}()) &&
		alTruthy(xalXifProperListP(nth(2, f))) &&
		alTruthy(xalTgenHasBodyP(alTail(alTail(alTail(f))))))
}

// The link list: `("<fn>" <ar> <umask> <cmask> <pub> <stub>)` entries naming functions of the template's own module
// (a top-level template links only public top-level functions), an arity below 4096, a non-negative fixnum unique
// mask, a capability mask of defined bits (0..9) and a body-less `defun` stub of exactly that name and arity.
func xalTgenLinksP(ls any, mod string) bool {
	if (ls == nil) {
		return true
	} else if (!pairp(ls)) {
		return nil
	} else {
		e := alHead(ls)
		return (pairp(e) &&
			alTruthy(xalXifProperListP(e)) &&
			(xalListLen(e) == 6) &&
			alTruthy(xalTgenNameP(nth(0, e))) &&
			alEqual(xalTgenModOf(nth(0, e)), mod) &&
			alTruthy(xalTgenIntInP(nth(1, e), 0, 4096)) &&
			numberp(nth(2, e)) &&
			(!(f64p(nth(2, e)))) &&
			(nth(2, e) >= 0) &&
			(nth(2, e) <= 1152921504606846975) &&
			alTruthy(xalTgenIntInP(nth(3, e), 0, 1024)) &&
			((nth(4, e) == nil) || alEq(nth(4, e), true)) &&
			((!(alEqual(mod, ""))) || alEq(nth(4, e), true)) &&
			alTruthy(xalTgenStubP(nth(5, e), nth(0, e), nth(1, e))) &&
			alTruthy(xalTgenLinksP(alTail(ls), mod)))
	}
}

// The tail of a stub after its parameters: an optional `-> <ret>`, an optional capability spec, then the `nil` body.
func xalTgenStubTailP(xs any) bool {
	r1 := func() any { if (pairp(xs) && alEq(alHead(xs), alSym("->")) && pairp(alTail(xs))) { return alTail(alTail(xs)) }; return xs }()
	r2 := func() any { if (pairp(r1) && pairp(alTail(r1)) && alTruthy(xalTgenCapSpecP(alHead(r1)))) { return alTail(r1) }; return r1 }()
	return (pairp(r2) && (alHead(r2) == nil) && (alTail(r2) == nil))
}

// A capability spec: a `!cap` symbol or a non-empty proper list of them.
func xalTgenCapSpecP(x any) bool {
	return (alTruthy(xalTgenBangP(x)) ||
		(pairp(x) && alTruthy(xalXifProperListP(x)) && alTruthy(xalTgenAllBangP(x))))
}

// A non-nil symbol spelled with a leading `!`.
func xalTgenBangP(x any) bool {
	return (symbolp(x) && (!(x == nil)) && (alLen(alStr(x)) > 1) && (alAt(alStr(x), 0) == 33))
}

// Every element of a proper list is a `!` symbol.
func xalTgenAllBangP(xs any) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(xalTgenBangP(alHead(xs))) {
		return xalTgenAllBangP(alTail(xs))
	} else {
		return nil
	}
}

// A template body follows the parameters, an optional `-> <ret>` and an optional capability spec.
func xalTgenHasBodyP(xs any) bool {
	r1 := func() any { if (pairp(xs) && alEq(alHead(xs), alSym("->")) && pairp(alTail(xs))) { return alTail(alTail(xs)) }; return xs }()
	r2 := func() any { if (pairp(r1) && pairp(alTail(r1)) && alTruthy(xalTgenCapSpecP(alHead(r1)))) { return alTail(r1) }; return r1 }()
	return pairp(r2)
}

// A link-list signature stub: `(defun <hdr> (<params>) [-> <ret>] [<caps>] nil)` defining exactly `nm` under a plain
// or unconstrained generic header, with `ar` parameters and no `&rest` tail.
func xalTgenStubP(st any, nm string, ar int64) bool {
	return (pairp(st) &&
		alTruthy(xalXifProperListP(st)) &&
		alEq(alHead(st), alSym("defun")) &&
		(xalListLen(st) >= 4) &&
		alTruthy(xalTgenStubTailP(alTail(alTail(alTail(st))))) &&
		alTruthy(func() any {
			hdr := nth(1, st)
			return alOr(
				(symbolp(hdr) && (!(hdr == nil)) && alEqual(stringDowncase(alStr(hdr)), nm)),
				func() any {
					return alAnd(
						pairp(hdr),
						func() any {
							return alAnd(
								xalXifProperListP(hdr),
								func() any {
									return alAnd(
										symbolp(alHead(hdr)),
										func() any {
											return alAnd(
												(!(alHead(hdr) == nil)),
												func() any {
													return alAnd(
														alEqual(stringDowncase(alStr(alHead(hdr))), nm),
														func() any {
															return xalXifSymListP(alTail(hdr))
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
		}()) &&
		alTruthy(xalXifProperListP(nth(2, st))) &&
		(!(alTruthy(xalTgenHasRestP(nth(2, st))))) &&
		(xalXifParamCount(nth(2, st), 0) == ar))
}

// Whether a parameter list carries an `&rest` marker.
func xalTgenHasRestP(ps any) bool {
	if (!pairp(ps)) {
		return nil
	} else if (symbolp(alHead(ps)) &&
		(!(alHead(ps) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		return true
	} else {
		return xalTgenHasRestP(alTail(ps))
	}
}

// Validate one parsed `__xa_tgen_meta` record, mirroring `xa-tgx-valid-meta-p` in src/xa_comp_traits.aln.
func xalTgenValidP(f any) bool {
	return (pairp(f) &&
		alTruthy(xalXifProperListP(f)) &&
		(xalListLen(f) == 6) &&
		alTruthy(xalTgenNameP(nth(1, f))) &&
		((nth(2, f) == nil) || alEq(nth(2, f), true)) &&
		alTruthy(xalTgenDefP(nth(3, f), nth(1, f))) &&
		alTruthy(xalTgenLinksP(nth(4, f), xalTgenModOf(nth(1, f)))) &&
		alTruthy(xalTgenFreesP(nth(5, f))))
}

// The free-reference list: a proper list of published names.
func xalTgenFreesP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xalTgenNameP(alHead(xs)))) {
		return xalTgenFreesP(alTail(xs))
	} else {
		return nil
	}
}

// Parsed `__xa_tgen_meta` records among a list of pulled metadata texts, plus the import shape of the Wave-T18E
// parameterized-impl and default-method records (`xal-xu-tgen-forms`), whose link and free lists work the same way.
func xalTgenForms(metas XalStrlist, acc []any) []any {
	if (metas == nil) {
		return acc
	} else {
		return xalTgenForms(
			alTail(metas),
			func() any {
				if alTruthy(stringEqAt(alHead(metas), 0, "(__xa_tgen_meta")) {
					r := tryParseLisp(alHead(metas))
					if (alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1))) {
						return alCons(alHead(alAt(r, 1)), acc)
					} else {
						return acc
					}
				} else {
					return xalXuTgenForms(alHead(metas), acc)
				}
			}(),
		)
	}
}

// Adds every string of a list to a set unless `self` (the caller's own definitions) holds it.
func xalTgenAddNames(xs any, self XalStrset, acc XalStrset) XalStrset {
	if (!pairp(xs)) {
		return acc
	} else if alHas(self, alHead(xs)) {
		return xalTgenAddNames(alTail(xs), self, acc)
	} else {
		return xalTgenAddNames(alTail(xs), self, alPut(acc, alHead(xs), true))
	}
}

// Adds the link-list names of one record to a set unless `self` holds them.
func xalTgenAddLinks(ls any, self XalStrset, acc XalStrset) XalStrset {
	if (!pairp(ls)) {
		return acc
	} else if alHas(self, nth(0, alHead(ls))) {
		return xalTgenAddLinks(alTail(ls), self, acc)
	} else {
		return xalTgenAddLinks(alTail(ls), self, alPut(acc, nth(0, alHead(ls)), true))
	}
}

// The candidate references the imported templates of a record list add to a caller: each record's free
// references and linked functions, never a name the caller defines itself (a caller definition must not be
// overridden by an extern, and one that collides with a template reference is refused by the caller's compile).
func xalTgenTokens(fs []any, self XalStrset, acc XalStrset) XalStrset {
	if (fs == nil) {
		return acc
	} else {
		return xalTgenTokens(
			alTail(fs),
			self,
			xalTgenAddLinks(nth(4, alHead(fs)), self, xalTgenAddNames(nth(5, alHead(fs)), self, acc)),
		)
	}
}

// Extern entry value of one link-list entry, in the `xal-ext-sig-val` shape.
func xalTgenExtVal(e any) any {
	ar := nth(1, e)
	um := nth(2, e)
	cm := nth(3, e)
	if (cm > 0) {
		return alCons(ar, alCons(um, cm))
	} else if (um > 0) {
		return alCons(ar, um)
	} else {
		return ar
	}
}

// Map of the externs the link lists of a record list declare, `name -> extern value`.
func xalTgenLinkMap(fs []any, acc map[string]any) map[string]any {
	if (fs == nil) {
		return acc
	} else {
		return xalTgenLinkMap(alTail(fs), xalTgenLinkMapOne(nth(4, alHead(fs)), acc))
	}
}

// Adds one record's link-list entries to an extern map.
func xalTgenLinkMapOne(ls any, acc map[string]any) map[string]any {
	if (!pairp(ls)) {
		return acc
	} else {
		return xalTgenLinkMapOne(alTail(ls), alPut(acc, nth(0, alHead(ls)), xalTgenExtVal(alHead(ls))))
	}
}

// Pull closure of a unit's imported templates: their symbols are scanned like the unit's own candidate references,
// pulling the sibling units and signatures they name, until no new symbol appears (bounded, since each round only
// grows `toks`). Returns (vec mods sigs toks forms).
func xalTgenExtend(self int64, ictx []any, mods any, sigs any, toks XalStrset, rounds int64, own XalStrset) []any {
	fs := xalTgenForms(xalXifModsMetas(xalXifSortFx(mapKeys(mods)), alAt(ictx, 0), nil), nil)
	ntoks := xalTgenTokens(fs, own, toks)
	if ((fs == nil) || (alLen(ntoks) == alLen(toks)) || (rounds > 64)) {
		return []any{mods, sigs, ntoks, fs}
	} else {
		bin := xalXifNamesBin(xalSortStrList(mapKeys(ntoks)), nil)
		r := xalXifScanCands(bin, 0, alLen(bin), self, ictx, mods, sigs)
		seed := xalXifClosureSeed(mapKeys(alAt(r, 1)), alAt(ictx, 2), mapKeys(alAt(r, 0)), alAt(ictx, 0), nil)
		m2 := xalXifMetaClosure(seed, self, ictx, alAt(r, 0))
		return xalTgenExtend(self, ictx, m2, alAt(r, 1), ntoks, alWrap((rounds + 1)), own)
	}
}

// Adds the names of a packed `[u32 len, name]*` table to a set: applied to a unit's XSG8 pruned references, the
// names it both references and defines itself (public, `def-` and module members alike).
func xalTgenBinNames(bin string, pos int64, n int64, acc any) XalStrset {
	if (pos >= n) {
		return acc
	} else {
		nm, np := xalReadStrAt(bin, pos)
		return xalTgenBinNames(bin, np, n, alPut(acc, nm, true))
	}
}

// Adds the extern entries of a template link map that a unit's externs alist does not already carry.
func xalTgenAddExterns(exts []XalStranypair, lm map[string]any) []XalStranypair {
	if (alLen(lm) == 0) {
		return exts
	} else {
		have := xalTgenExtNames(exts, map[any]any{})
		return xalTgenAddExternsLoop(mapKeys(lm), lm, have, exts)
	}
}

// The names of an externs alist.
func xalTgenExtNames(exts []XalStranypair, acc XalStrset) XalStrset {
	if (exts == nil) {
		return acc
	} else {
		return xalTgenExtNames(alTail(exts), alPut(acc, alHead(alHead(exts)), true))
	}
}

// Appends every link-map entry whose name `have` lacks.
func xalTgenAddExternsLoop(ks XalStrlist, lm map[string]any, have XalStrset, acc []XalStranypair) []XalStranypair {
	if (ks == nil) {
		return acc
	} else {
		return xalTgenAddExternsLoop(
			alTail(ks),
			lm,
			have,
			func() any { if alHas(have, alHead(ks)) { return acc }; return alCons(alCons(alHead(ks), lm[alHead(ks)]), acc) }(),
		)
	}
}

// A COMDAT symbol: the function or closure symbol of a compiler-generated `__xat_` definition (a template instance
// or impl helper). No source definition can spell such a name (compiler and linker reject it), and every unit derives
// it identically from one published template and the manifest's single impl per `(trait, type)`.
func xalComdatSymP(sym string) bool {
	return ((alTruthy(stringEqAt(sym, 0, "xfn:")) || alTruthy(stringEqAt(sym, 0, "xclo:"))) &&
		(stringFind(sym, "__xat_", 0) >= 0))
}

// Lowercase function name a `xfn:` / `xclo:` symbol carries (the CAP_EXPORT / UNIQ_EXPORT key).
func xalDupSymFn(sym string) string {
	return stringDowncase(alSub(sym, func() any { if alTruthy(stringEqAt(sym, 0, "xfn:")) { return 4 }; return 5 }(), alLen(sym)))
}

// Two definers of one COMDAT symbol must export the same capability, uniqueness and (Wave-T18) borrow masks for it.
func xalComdatAgreeP(sym string, a []any, b []any) bool {
	fn := xalDupSymFn(sym)
	return (alTruthy(xalT18cComdatBorAgreeP(fn, a, b)) &&
		alEqual(alGet(xalUnpackU64Map(alAt(a, 18)), fn), alGet(xalUnpackU64Map(alAt(b, 18)), fn)) &&
		alEqual(alGet(xalUnpackU64Map(alAt(a, 16)), fn), alGet(xalUnpackU64Map(alAt(b, 16)), fn)))
}

// Wave-T15 (Section 3.6): two definers of one COMDAT symbol fold only when both record a generated-body identity
// for it and the identities are equal; a missing or differing identity is a link error, never a fold. The compiler
// records the identity as the `__xat_gid:<fn>` entry of the object's CAP_EXPORT table (`xa-trmp-fmt-gen-idents`),
// a name no function can take, so every object format and cache path carries it unchanged.
func xalComdatIdentP(sym string, a []any, b []any) bool {
	k := alCat("__xat_gid:", xalDupSymFn(sym))
	ia := alGet(xalUnpackU64Map(alAt(a, 18)), k)
	ib := alGet(xalUnpackU64Map(alAt(b, 18)), k)
	return ((!(ia == nil)) && (!(ib == nil)) && alEqual(ia, ib))
}

// Checks one packed `[u32 off, u32 slen, sym]*` definition table of user object `idx` against the owners seen so far.
func xalDupSymsBin(bin string, pos int64, n int64, idx int64, obj []any, owners XalIntmap, objs XalIdxvecmap) []any {
	if (pos >= n) {
		return []any{owners, nil}
	} else {
		slen := xalReadU32At(bin, alWrap((pos + 4)))
		s0 := alWrap((pos + 8))
		sym := xalReadSliceAt(bin, s0, slen, "def sym")
		prev := func() any { if (alTruthy(stringEqAt(sym, 0, "xfn:")) || alTruthy(stringEqAt(sym, 0, "xclo:"))) { return alGet(owners, sym) }; return nil }()
		if ((prev == nil) || (prev == idx)) {
			return xalDupSymsBin(
				bin,
				alWrap((s0 + slen)),
				n,
				idx,
				obj,
				func() any { if (alTruthy(stringEqAt(sym, 0, "xfn:")) || alTruthy(stringEqAt(sym, 0, "xclo:"))) { return alPut(owners, sym, idx) }; return owners }(),
				objs,
			)
		} else if (!alTruthy(xalComdatSymP(sym))) {
			return []any{
				owners,
				alCat("Link error: symbol ", sym, " is defined by both units ", alAt(alGet(objs, prev), 0), " and ", alAt(obj, 0)),
			}
		} else if (!(alTruthy(xalComdatAgreeP(sym, alGet(objs, prev), obj)))) {
			return []any{
				owners,
				alCat("Link error: template instance ", sym, " has different capability or uniqueness exports in units ", alAt(alGet(objs, prev), 0), " and ", alAt(obj, 0)),
			}
		} else if (!(alTruthy(xalComdatIdentP(sym, alGet(objs, prev), obj)))) {
			return []any{
				owners,
				alCat("Link error: generated symbol ", sym, " differs between ", alAt(alGet(objs, prev), 0), " and ", alAt(obj, 0)),
			}
		} else {
			return xalDupSymsBin(bin, alWrap((s0 + slen)), n, idx, obj, owners, objs)
		}
	}
}

// Walks every user object's global text and deferred closure definitions in manifest order (`xal-check-dup-syms`).
func xalDupSymsLoop(iobjs []XalIdxobjpair, owners XalIntmap, objs XalIdxvecmap) any {
	if (iobjs == nil) {
		return nil
	} else {
		idx := alHead(alHead(iobjs))
		obj := alTail(alHead(iobjs))
		if (alTruthy(alAt(obj, 2)) || (!(alTruthy(xalObjHasLocalPfx(alAt(obj, 0)))))) {
			return xalDupSymsLoop(alTail(iobjs), owners, objs)
		} else {
			objs1 := alPut(objs, idx, obj)
			r1 := xalDupSymsBin(alAt(obj, 7), 0, alLen(alAt(obj, 7)), idx, obj, owners, objs1)
			r2 := func() any { if alTruthy(alAt(r1, 1)) { return r1 }; return xalDupSymsBin(alAt(obj, 15), 0, alLen(alAt(obj, 15)), idx, obj, alAt(r1, 0), objs1) }()
			if alTruthy(alAt(r2, 1)) {
				return alAt(r2, 1)
			} else {
				return xalDupSymsLoop(alTail(iobjs), alAt(r2, 0), objs1)
			}
		}
	}
}

// Rejects a function or closure symbol two user units both define, except a COMDAT `__xat_` duplicate whose
// exports agree; the layout passes then keep its first definition (`xal-reg-defs-loop`, `xal-scan-xclo-defs-loop`).
// Returns an error string or nil.
func xalCheckDupSyms(iobjs []XalIdxobjpair) any {
	return xalDupSymsLoop(iobjs, map[any]any{}, map[any]any{})
}

// Capability mask of an `S` stub's trailing capability spec (the form before its `nil` body), or 0.
func xalStubCapMask(stub any) int64 {
	n := func() any { if alTruthy(xalXifProperListP(stub)) { return xalListLen(stub) }; return 0 }()
	c := func() any { if (n >= 5) { return nth(alWrap((n - 2)), stub) }; return nil }()
	if alTruthy(xalTgenBangP(c)) {
		return xalCapTokMask(stringDowncase(alStr(c)))
	} else if (pairp(c) && alTruthy(xalTgenCapSpecP(c))) {
		return xalStubCapListMask(c, 0)
	} else {
		return 0
	}
}

// Sum of the masks of a list of `!cap` symbols.
func xalStubCapListMask(cs any, acc int64) int64 {
	if (cs == nil) {
		return acc
	} else {
		return xalStubCapListMask(alTail(cs), (acc | xalCapTokMask(stringDowncase(alStr(alHead(cs))))))
	}
}

// Seeds the capability masks of the Wave-T9C impl helpers (`__xat_impl_*`) from their `S` stubs. No source scan sees a
// lowered impl name, so without this a caller's extern for an effectful impl method carries mask 0 and either fails
// the link-time CAP_EXPORT equality or misses the caller's compile-time capability check.
func xalXifSeedImplCaps(names XalStrlist, smap XalVecmap, cmap XalIntmap) XalIntmap {
	if (names == nil) {
		return cmap
	} else {
		nm := alHead(names)
		return xalXifSeedImplCaps(
			alTail(names),
			smap,
			func() any {
				if (alTruthy(stringEqAt(nm, 0, "__xat_impl_")) && (!(alHas(cmap, nm)))) {
					r := tryParseLisp(alAt(alGet(smap, nm), 2))
					st := func() any { if (alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1))) { return alHead(alAt(r, 1)) }; return nil }()
					cm := func() any { if (st == nil) { return 0 }; return xalStubCapMask(st) }()
					if (cm > 0) {
						return alPut(cmap, nm, cm)
					} else {
						return cmap
					}
				} else {
					return cmap
				}
			}(),
		)
	}
}

// Stdlib-override set `acc` plus every XIF1 signature name that user units `i..n-1` publish over a stdlib export. A
// generated struct, ADT or newtype helper (`get-or` of `(newtype Get i64 or)`) overrides the stdlib function at link
// time like a top-level `def`, but only the `def` reaches the source scan's override set.
func xalSigStdlibOverrides(i int64, n int64, imap XalIdxvecmap, std XalIntmap, acc XalStrset) XalStrset {
	if (i >= n) {
		return acc
	} else {
		return xalSigStdlibOverrides(
			alWrap((i + 1)),
			n,
			imap,
			std,
			xalSigOverridesOf(alAt(alGet(imap, i), 2), std, acc),
		)
	}
}

// One unit's signature loop of `xal-sig-stdlib-overrides`.
func xalSigOverridesOf(sigs XalVeclist, std XalIntmap, acc XalStrset) XalStrset {
	if (sigs == nil) {
		return acc
	} else {
		low := stringDowncase(alAt(alHead(sigs), 0))
		return xalSigOverridesOf(
			alTail(sigs),
			std,
			func() any { if alHas(std, low) { return alPut(acc, low, true) }; return acc }(),
		)
	}
}

// Gives each signature of `smap` that overrides a stdlib function without a scanned `def` (in `ovr`, not in `sovr`) its
// own arity and drops the stdlib's unique, capability and borrow masks, as `xal-merge-top-ord-bin` does for a `def`,
// so a caller's extern for such a helper is checked against the helper it links to, not the stdlib function.
func xalSigOverrideSigs(names XalStrlist, smap XalVecmap, ovr XalStrset, sovr XalStrset, gmap XalIntmap, umap XalIntmap, cmap XalIntmap) (any, any, any) {
	if (names == nil) {
		return gmap, umap, cmap
	} else {
		nm := alHead(names)
		low := stringDowncase(nm)
		if (alHas(ovr, low) && (!(alHas(sovr, low)))) {
			return xalSigOverrideSigs(
				alTail(names),
				smap,
				ovr,
				sovr,
				alPut(gmap, nm, alAt(alGet(smap, nm), 1)),
				func() any { if alHas(umap, nm) { return alDel(umap, nm) }; return umap }(),
				xalT18cDelBor(func() any { if alHas(cmap, nm) { return alDel(cmap, nm) }; return cmap }(), nm),
			)
		} else {
			return xalSigOverrideSigs(alTail(names), smap, ovr, sovr, gmap, umap, cmap)
		}
	}
}

// Read an unsigned 16-bit little-endian integer at byte offset `off` in `bs`.
// local
func xalCoffU16le(bs string, off int64) int64 {
	return (alAt(bs, off) | alWrap(alShl(alAt(bs, alWrap((off + 1))), 8)))
}

// Read an unsigned 32-bit little-endian integer at byte offset `off` in `bs`.
// local
func xalCoffU32le(bs string, off int64) int64 {
	return ((alAt(bs, off) | alWrap(alShl(alAt(bs, alWrap((off + 1))), 8))) | (alWrap(alShl(alAt(bs, alWrap((off + 2))), 16)) | alWrap(alShl(alAt(bs, alWrap((off + 3))), 24))))
}

// Encode an unsigned 32-bit big-endian integer as a 4-byte binary string for COFF `.lib` linker member `/`.
// local
func xalCoffU32be(v int64) string {
	return xalBytesOf([]any{(alShr(v, 24) & 255), (alShr(v, 16) & 255), (alShr(v, 8) & 255), (v & 255)})
}

// Validate a Win64 x86-64 COFF `.obj` header (`IMAGE_FILE_MACHINE_AMD64 == 0x8664` and in-bounds symbol table).
// local
func xalCoffX64ValidP(bs string) bool {
	n := alLen(bs)
	if (n < 20) {
		return nil
	} else {
		mach := xalCoffU16le(bs, 0)
		symOff := xalCoffU32le(bs, 8)
		nsyms := xalCoffU32le(bs, 12)
		return ((mach == 34404) &&
			((symOff == 0) || ((symOff >= 20) && (alWrap((symOff + alWrap((nsyms * 18)))) <= n))))
	}
}

// Scan up to `lim` bytes in `bs` starting at `i` for a NUL terminator.
// local
func xalCoffNulEnd(bs string, i int64, lim int64) int64 {
	if ((i >= lim) || (alAt(bs, i) == 0)) {
		return i
	} else {
		return xalCoffNulEnd(bs, alWrap((i + 1)), lim)
	}
}

// Decode a COFF symbol name at `pos` (8-byte inline short name or `strtab-off + offset` long name).
// local
func xalCoffSymName(bs string, pos int64, strtabOff int64, n int64) string {
	if (xalCoffU32le(bs, pos) == 0) {
		soff := alWrap((strtabOff + xalCoffU32le(bs, alWrap((pos + 4)))))
		if ((soff < strtabOff) || (soff >= n)) {
			return ""
		} else {
			return alSub(bs, soff, xalCoffNulEnd(bs, soff, n))
		}
	} else {
		return alSub(bs, pos, xalCoffNulEnd(bs, pos, alWrap((pos + 8))))
	}
}

// Collect all defined external symbol names (`SectionNumber > 0`, `StorageClass == 2`) from a COFF `.obj`.
// local
func xalCoffExtSymsLoop(bs string, symOff int64, nsyms int64, strtabOff int64, n int64, idx int64, acc XalStrlist) XalStrlist {
	if (idx >= nsyms) {
		return reverse(acc)
	} else {
		pos := alWrap((symOff + alWrap((idx * 18))))
		sec := xalCoffU16le(bs, alWrap((pos + 12)))
		sclass := alAt(bs, alWrap((pos + 16)))
		naux := alAt(bs, alWrap((pos + 17)))
		nextIdx := alWrap((idx + alWrap((1 + naux))))
		if ((sec > 0) && (sec < 32768) && (sclass == 2)) {
			nm := xalCoffSymName(bs, pos, strtabOff, n)
			return xalCoffExtSymsLoop(
				bs,
				symOff,
				nsyms,
				strtabOff,
				n,
				nextIdx,
				func() any { if (alLen(nm) > 0) { return alCons(nm, acc) }; return acc }(),
			)
		} else {
			return xalCoffExtSymsLoop(bs, symOff, nsyms, strtabOff, n, nextIdx, acc)
		}
	}
}

// Right-pad `s` with ASCII spaces to exact width `w` (truncating if longer) for `ar` headers.
// local
func xalCoffSpPad(s string, w int64, acc XalStrlist) string {
	n := alLen(s)
	if (n >= w) {
		return alSub(s, 0, w)
	} else if (alWrap((n + xalListLen(acc))) == w) {
		return alCat(s, bytesConcat(acc))
	} else {
		return xalCoffSpPad(s, w, alCons(" ", acc))
	}
}

// Format a 60-byte standard `ar` member header for COFF `.lib` archives.
// local
func xalCoffArHdr(name string, sz int64, mode string) string {
	return alCat(xalCoffSpPad(name, 16, nil), "0           ", "0     ", "0     ", xalCoffSpPad(mode, 8, nil), xalCoffSpPad(alStr(sz), 10, nil), "`\n")
}

// Repeat `u32be(off)` `cnt` times for the COFF `.lib` first-linker member offset table.
// local
func xalCoffRepOff(offB string, cnt int64, acc XalStrlist) string {
	if (cnt <= 0) {
		return bytesConcat(acc)
	} else {
		return xalCoffRepOff(offB, alWrap((cnt - 1)), alCons(offB, acc))
	}
}

// Concatenate `syms` as NUL-terminated strings for the COFF `.lib` first-linker member string table.
// local
func xalCoffNulJoin(syms XalStrlist, acc XalStrlist) string {
	if (syms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalCoffNulJoin(alTail(syms), alCons(bytesByte(0), alCons(alHead(syms), acc)))
	}
}

// Pack a single Win64 COFF `.obj` into a standard COFF `.lib` archive (`!<arch>\n` + `/` linker member + `<name>/`).
// local
func xalCoffLibPack(memberName string, objBytes string) string {
	n := alLen(objBytes)
	symOff := xalCoffU32le(objBytes, 8)
	nsyms := xalCoffU32le(objBytes, 12)
	strtabOff := alWrap((symOff + alWrap((nsyms * 18))))
	syms := func() any { if ((symOff > 0) && (nsyms > 0)) { return xalCoffExtSymsLoop(objBytes, symOff, nsyms, strtabOff, n, 0, nil) }; return nil }()
	cnt := xalListLen(syms)
	strTbl := xalCoffNulJoin(syms, nil)
	tocLen := alWrap((4 + alWrap((alWrap((cnt * 4)) + alLen(strTbl)))))
	tocPad := func() any { if ((tocLen & 1) == 1) { return "\n" }; return "" }()
	memOff := alWrap((68 + alWrap((tocLen + alLen(tocPad)))))
	tocBody := alCat(xalCoffU32be(cnt), xalCoffRepOff(xalCoffU32be(memOff), cnt, nil), strTbl)
	objPad := func() any { if ((n & 1) == 1) { return "\n" }; return "" }()
	return bytesConcat(
		[]any{
			"!<arch>\n",
			xalCoffArHdr("/", tocLen, "0"),
			tocBody,
			tocPad,
			xalCoffArHdr(alCat(memberName, "/"), n, "100644"),
			objBytes,
			objPad,
		},
	)
}

// Build `xa-compile-air-obj-cli` argv for iOS (`--lib` enforced), iOS-Sim (`--lib`), or Win64 COFF targets.
// local
func xalExtObjArgv(compBin string, target string, tcMode string, inFlag string, inVal string, outObj string) XalStrlist {
	isIos := (alEqual(target, "aarch64-apple-ios") || alEqual(target, "aarch64-apple-ios-sim"))
	b0 := append(
		[]any{compBin, "--call", "xa-compile-air-obj-cli", "--", "--target", target},
		func() any { if alTruthy(isIos) { return []any{"--lib", "--out-obj", outObj} }; return []any{"--out-obj", outObj} }(),
	)
	b1 := func() any { if alTruthy(xalO2ModeP(tcMode)) { return append(b0, []any{"-O2"}) }; return append(b0, []any{"-O1"}) }()
	b2 := func() any {
		if (stringFind(tcMode, "strict", 0) >= 0) {
			return append(b1, []any{"--strict-types"})
		} else if (stringFind(tcMode, "notc", 0) >= 0) {
			return append(b1, []any{"--no-typecheck"})
		} else {
			return b1
		}
	}()
	b3 := func() any { if (stringFind(tcMode, "verify-ir", 0) >= 0) { return append(b2, []any{"--verify-ir"}) }; return b2 }()
	b4 := func() any { if (stringFind(tcMode, "+fp-contract=fast", 0) >= 0) { return append(b3, []any{"--fp-contract=fast"}) }; return b3 }()
	lse := func() any { if alTruthy(isIos) { return xalA64LseDdFlag(tcMode) }; return nil }()
	dp := func() any { if alTruthy(isIos) { return xalA64DpDdFlag(tcMode) }; return nil }()
	b5 := func() any { if alTruthy(lse) { return append(b4, []any{lse}) }; return b4 }()
	b6 := func() any { if alTruthy(dp) { return append(b5, []any{dp}) }; return b5 }()
	return append(b6, []any{inFlag, inVal})
}

// Compile or reuse the cached iOS Mach-O `.o` or Win64 COFF `.obj` using the verified compiler snapshot and
// TOCTOU-free staged source copies, with key-bound SHA-256 verification and mode-0600 atomic cache publication.
// local
// !caps: (!io !fs !exec !try)
func xalExtEnsureObj(target string, topoIdxs []int64, fvec []any, ordHashes XalStrlist, srcMap any, compiler []any, tcMode string, cacheDir string) (any, any, any, any) {
	isWin := alEqual(target, "x86_64-pc-windows-msvc")
	compKey := alAt(compiler, 1)
	okey := xalHash16Multi(alCons("ext-obj-v1", alCons(compKey, alCons(target, alCons(tcMode, ordHashes)))))
	pfx := func() any { if alTruthy(isWin) { return "coff_" }; return "ios_" }()
	ext := func() any { if alTruthy(isWin) { return ".obj" }; return ".o" }()
	dom := func() any { if alTruthy(isWin) { return "COFF-OBJ-V1\n" }; return "IOS-OBJ-V1\n" }()
	objPath := xalPathJoin(cacheDir, alCat(pfx, okey, ext))
	shaPath := xalPathJoin(cacheDir, alCat(pfx, okey, ".sha256"))
	cObj := xalReadInput(objPath)
	cSha := xalReadInput(shaPath)
	validC := alAnd(
		stringp(cObj),
		func() any {
			return func() any { if alTruthy(isWin) { return xalCoffX64ValidP(cObj) }; return xalMachoArm64ValidP(cObj) }()
		},
	)
	hitP := alAnd(
		validC,
		func() any {
			return (stringp(cSha) && alEqual(xalSha256Hex(alCat(dom, okey, "\n", cObj)), cSha))
		},
	)
	if alTruthy(hitP) {
		return objPath, cObj, true, nil
	} else {
		snap0 := alAt(compiler, 0)
		compBytes := alVecGetOr(compiler, 7, nil)
		compBin := func() any {
			if (stringp(snap0) && (alLen(snap0) > 0)) {
				return snap0
			} else if stringp(compBytes) {
				return xalEnsureCachedCompilerSnap(cacheDir, compKey, compBytes)
			} else {
				return nil
			}
		}()
		if (compBin == nil) {
			return nil, nil, nil, alCat("Cannot materialize private compiler snapshot for ", target, " build")
		} else {
			tmpTag := alStr(sysTimeNs())
			stageDir := alCat(objPath, ".src.", tmpTag)
			if (!alTruthy(sysMkdir(stageDir))) {
				return nil, nil, nil, alCat("Cannot create private source staging directory: ", stageDir)
			} else {
				stagedPaths, serr := xalMachoStageSrcs(topoIdxs, fvec, srcMap, stageDir, 0, nil)
				if alTruthy(serr) {
					xalMachoUnlinkList(stagedPaths)
					xalRmEmptyStage(stageDir)
					return nil, nil, nil, serr
				} else {
					tmpObj := alCat(objPath, ".tmp.", tmpTag)
					singleP := (pairp(stagedPaths) && (alTail(stagedPaths) == nil))
					tmpMan := func() any { if alTruthy(singleP) { return nil }; return alCat(objPath, ".man.", tmpTag) }()
					_wm := func() any { if alTruthy(tmpMan) { return bytesWriteFile(bytesConcat(xalMachoManLines(stagedPaths, nil)), tmpMan, 384) }; return nil }()
					argv := xalExtObjArgv(
						compBin,
						target,
						tcMode,
						func() any { if alTruthy(tmpMan) { return "--aln-manifest" }; return "--file" }(),
						alOr(tmpMan, func() any { return alHead(stagedPaths) }),
						tmpObj,
					)
					ex := sysExec(argv, "")
					if alTruthy(tmpMan) {
						sysUnlink(tmpMan)
					}
					xalMachoUnlinkList(stagedPaths)
					xalRmEmptyStage(stageDir)
					if (!(alHead(ex) == 0)) {
						sysUnlink(tmpObj)
						return nil, nil, nil, alCat(target, " object compile failed: ", nth(2, ex), alHead(alTail(ex)))
					} else {
						bs := xalReadInput(tmpObj)
						if (!(stringp(bs) &&
							alTruthy(func() any { if alTruthy(isWin) { return xalCoffX64ValidP(bs) }; return xalMachoArm64ValidP(bs) }()))) {
							sysUnlink(tmpObj)
							return nil, nil, nil, alCat("Invalid object emitted for ", target)
						} else {
							dig := xalSha256Hex(alCat(dom, okey, "\n", bs))
							tmpSha := alCat(shaPath, ".tmp.", tmpTag)
							chOk := (alHead(sysExec([]any{"/bin/chmod", "0600", tmpObj}, "")) == 0)
							pubOk := alAnd(
								chOk,
								func() any {
									return alAnd(
										bytesWriteFile(dig, tmpSha, 384),
										func() any {
											return alAnd(sysRename(tmpObj, objPath), func() any { return sysRename(tmpSha, shaPath) })
										},
									)
								},
							)
							if alTruthy(pubOk) {
								return objPath, bs, nil, nil
							} else {
								xaTry(
									func() any {
										return sysUnlink(tmpObj)
									},
								)
								xaTry(
									func() any {
										return sysUnlink(tmpSha)
									},
								)
								return nil, nil, nil, alCat("Cannot publish cached object: ", objPath)
							}
						}
					}
				}
			}
		}
	}
}

// Build deterministic JSON link plan sidecar for iOS, iOS-Sim, or Win64 cached static libraries.
// local
func xalExtLinkPlanJson(target string, outPath string, objPath string, parseHits int64, parseMisses int64, objHit bool) string {
	cmd := func() any {
		if alEqual(target, "aarch64-apple-ios") {
			return []any{"clang", "-arch", "arm64", "-mios-version-min=17.0", "-Wl,-dead_strip", outPath}
		} else if alEqual(target, "aarch64-apple-ios-sim") {
			return []any{"clang", "-arch", "arm64", "-mios-simulator-version-min=17.0", "-Wl,-dead_strip", outPath}
		} else {
			return []any{
				"lld-link",
				"/nologo",
				"/subsystem:console",
				outPath,
				"kernel32.lib",
				"ws2_32.lib",
				"bcrypt.lib",
				"libcmt.lib",
			}
		}
	}()
	return bytesConcat(
		[]any{
			"{\n",
			"  \"target\": ",
			xalJsonStr(target),
			",\n",
			"  \"archive\": ",
			xalJsonStr(outPath),
			",\n",
			"  \"object\": ",
			xalJsonStr(objPath),
			",\n",
			"  \"link_cmd\": ",
			xalMachoJsonArr(cmd, nil),
			",\n",
			"  \"mod_parse_hits\": ",
			alStr(parseHits),
			",\n",
			"  \"mod_parse_misses\": ",
			alStr(parseMisses),
			",\n",
			"  \"obj_hit\": ",
			func() any { if alTruthy(objHit) { return "true" }; return "false" }(),
			"\n",
			"}\n",
		},
	)
}

// Incremental cached static-library builder for `aarch64-apple-ios`, `aarch64-apple-ios-sim`, and `x86_64-pc-windows-msvc`.
// Emits an 8-byte aligned Apple/BSD `__.SYMDEF SORTED` `.a` (iOS/iOS-sim, `--lib`) or standard COFF `.lib` (Win64).
// !caps: (!io !fs !exec !actors !try)
func xalBuildExtTargetManifest(target string, manifestPath string, outPath string, compiler []any, cacheDir string, wbPair XalIntpair, tTot0 int64) (any, any) {
	nw := func() any { if (alHead(wbPair) <= 0) { return 4 }; return alHead(wbPair) }()
	compKey := alAt(compiler, 1)
	compilerLabel := alAt(compiler, 2)
	keyPath := alVecGetOr(compiler, 5, nil)
	stagingDir := alVecGetOr(compiler, 6, nil)
	stageInfo := alVecGetOr(compiler, 8, nil)
	preUpaths := alVecGetOr(compiler, 9, nil)
	tcMode := alVecGetOr(compiler, 10, "")
	acrM := xalAcrModeOf(tcMode)
	isWin := alEqual(target, "x86_64-pc-windows-msvc")
	tScan0 := sysTimeNs()
	if (!(alEqual(acrM, ""))) {
		return xalFailStaged(
			stageInfo,
			alCat("--acr / --acr-coop is not supported on --target ", target, " in alien-link"),
		)
	} else {
		userPaths, merr := func() any { if alTruthy(preUpaths) { return alValues(preUpaths, nil) }; return xalReadManifest(manifestPath) }()
		if alTruthy(merr) {
			return xalFailStaged(stageInfo, merr)
		} else {
			planP := alCat(outPath, func() any { if alTruthy(isWin) { return ".win64-link.json" }; return ".ios-link.json" }())
			planErr := xalMachoPlanSafeErr(
				planP,
				cacheDir,
				keyPath,
				stagingDir,
				compilerLabel,
				manifestPath,
				userPaths,
			)
			if alTruthy(planErr) {
				return xalFailStaged(stageInfo, planErr)
			} else {
				fstats, srcMap, ferr := xalHashAllSourcesWithSrcs(userPaths, nw)
				if alTruthy(ferr) {
					return xalFailStaged(stageInfo, ferr)
				} else {
					fvec := alApply(vec, fstats)
					nUser := alLen(fvec)
					metas, modOwner, parseHits, parseMisses := xalMachoLoadMetasLoop(0, nUser, fvec, srcMap, compKey, cacheDir, nil, map[any]any{}, 0, 0)
					scanNs := alWrap((sysTimeNs() - tScan0))
					tComp0 := sysTimeNs()
					topoIdxs := xalMachoTopoAll(0, nUser, metas, modOwner, map[any]any{}, nil)
					ordHashes := xalMachoIdxField(topoIdxs, fvec, 4, nil)
					objPath, objBytes, objHit, oerr := xalExtEnsureObj(target, topoIdxs, fvec, ordHashes, srcMap, compiler, tcMode, cacheDir)
					if alTruthy(oerr) {
						return xalFailStaged(stageInfo, oerr)
					} else {
						compNs := alWrap((sysTimeNs() - tComp0))
						tLnk0 := sysTimeNs()
						arBytes := func() any { if alTruthy(isWin) { return xalCoffLibPack("app.obj", objBytes) }; return xalBsdArPack("app.o", objBytes) }()
						planJson := xalExtLinkPlanJson(target, outPath, objPath, parseHits, parseMisses, objHit)
						linkErr := xalMachoPublishPair(outPath, arBytes, planP, planJson, stageInfo)
						if alTruthy(linkErr) {
							return xalFailStaged(stageInfo, linkErr)
						} else {
							lnkNs := alWrap((sysTimeNs() - tLnk0))
							totNs := alWrap((sysTimeNs() - tTot0))
							outBs := alOr(xalReadInput(outPath), func() any { return "" })
							outSz := alLen(outBs)
							xalCleanupStageInfo(stageInfo)
							return []any{
								outPath,
								manifestPath,
								compilerLabel,
								cacheDir,
								nUser,
								nUser,
								nil,
								parseHits,
								parseMisses,
								parseHits,
								parseMisses,
								objHit,
								nil,
								alWrap(alDiv(alWrap((scanNs + 50000)), 100000)),
								alWrap(alDiv(alWrap((compNs + 50000)), 100000)),
								0,
								alWrap(alDiv(alWrap((lnkNs + 50000)), 100000)),
								alWrap(alDiv(alWrap((totNs + 50000)), 100000)),
								outSz,
								alLen(objBytes),
								0,
								0,
								0,
								0,
								0,
								target,
								planP,
							}, nil
						}
					}
				}
			}
		}
	}
}

// True when `tc-mode` carries the `-g` / `--debug-info` (`+dbg`) flag.
func xalDbgModeP(tcMode string) bool {
	return (stringFind(tcMode, "+dbg", 0) >= 0)
}

// Convert one lowercase/uppercase hex ASCII byte to 0..15, or -1 if invalid.
// local
func xalDbgHexVal(c int64) int64 {
	if ((c >= 48) && (c <= 57)) {
		return alWrap((c - 48))
	} else if ((c >= 97) && (c <= 102)) {
		return alWrap((c - 87))
	} else if ((c >= 65) && (c <= 70)) {
		return alWrap((c - 55))
	} else {
		return -1
	}
}

// Decode a hex-encoded byte string `s` from `i` to `n`.
// local
func xalDbgHexDecode(s string, i int64, n int64, acc XalStrlist) string {
	if (alWrap((i + 1)) >= n) {
		return bytesConcat(reverse(acc))
	} else {
		hi := xalDbgHexVal(alAt(s, i))
		lo := xalDbgHexVal(alAt(s, alWrap((i + 1))))
		if ((hi < 0) || (lo < 0)) {
			return bytesConcat(reverse(acc))
		} else {
			return xalDbgHexDecode(s, alWrap((i + 2)), n, alCons(bytesByte((alWrap(alShl(hi, 4)) | lo)), acc))
		}
	}
}

// Extract all `+dmap:<hex>` `--debug-prefix-map` `(old . new)` pairs from `tc-mode` in CLI order.
// local
func xalDbgExtractMaps(tcMode string, pos int64, acc []XalStrpair) []XalStrpair {
	hit := stringFind(tcMode, "+dmap:", pos)
	if (hit < 0) {
		return reverse(acc)
	} else {
		hs := alWrap((hit + 6))
		nxt := stringFind(tcMode, "+", hs)
		he := func() any { if (nxt < 0) { return alLen(tcMode) }; return nxt }()
		raw := xalDbgHexDecode(alSub(tcMode, hs, he), 0, alWrap((he - hs)), nil)
		eqp := stringFind(raw, "=", 0)
		acc2 := func() any { if (eqp > 0) { return alCons(alCons(alSub(raw, 0, eqp), alSub(raw, alWrap((eqp + 1)), alLen(raw))), acc) }; return acc }()
		return xalDbgExtractMaps(tcMode, he, acc2)
	}
}

// Format `s` as an Alien double-quoted string literal escaping `\`, `"`, `\n`, `\r`, `\t` and dropping raw controls.
// local
func xalDbgLispStrLoop(s string, i int64, n int64, acc XalStrlist) string {
	if (i >= n) {
		return alCat("\"", bytesConcat(reverse(acc)), "\"")
	} else {
		c := alAt(s, i)
		return xalDbgLispStrLoop(
			s,
			alWrap((i + 1)),
			n,
			func() any {
				if (c == 92) {
					return alCons("\\\\", acc)
				} else if (c == 34) {
					return alCons("\\\"", acc)
				} else if (c == 10) {
					return alCons("\\n", acc)
				} else if (c == 13) {
					return alCons("\\r", acc)
				} else if (c == 9) {
					return alCons("\\t", acc)
				} else if ((c < 32) || (c == 127)) {
					return acc
				} else {
					return alCons(bytesByte(c), acc)
				}
			}(),
		)
	}
}

// Format a list of strings as an Alien string list literal `("a" "b" ...)`.
// local
func xalDbgLispSlist(xs XalStrlist, acc XalStrlist) string {
	if (xs == nil) {
		return alCat("(", bytesConcat(reverse(acc)), ")")
	} else {
		return xalDbgLispSlist(
			alTail(xs),
			alCons(alCat(func() any { if (acc == nil) { return "" }; return " " }(), xalDbgLispStrLoop(alHead(xs), 0, alLen(alHead(xs)), nil)), acc),
		)
	}
}

// Format a list of `(old . new)` pairs as an Alien alist literal `(("old" . "new") ...)`.
// local
func xalDbgLispPlist(ps []XalStrpair, acc XalStrlist) string {
	if (ps == nil) {
		return alCat("(", bytesConcat(reverse(acc)), ")")
	} else {
		p := alHead(ps)
		return xalDbgLispPlist(
			alTail(ps),
			alCons(alCat(func() any { if (acc == nil) { return "" }; return " " }(), "(", xalDbgLispStrLoop(alHead(p), 0, alLen(alHead(p)), nil), " . ", xalDbgLispStrLoop(alTail(p), 0, alLen(alTail(p)), nil), ")"), acc),
		)
	}
}

// Resolve the current working directory via `pwd`, falling back to `"/"`.
// local
// !caps: (!exec !try)
func xalDbgCwd() string {
	r := sysExec([]any{"pwd"}, "")
	o := alHead(alTail(r))
	if ((alHead(r) == 0) && (alLen(o) > 1)) {
		return alSub(o, 0, alWrap((alLen(o) - 1)))
	} else {
		return "/"
	}
}

// Make relative paths absolute against `cwd` while preserving manifest order.
// local
func xalDbgAbsPaths(cwd string, ps XalStrlist, acc XalStrlist) XalStrlist {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		ap := func() any { if ((alLen(p) > 0) && (alAt(p, 0) == 47)) { return p }; return xalPathJoin(cwd, p) }()
		return xalDbgAbsPaths(cwd, alTail(ps), alCons(ap, acc))
	}
}

// Collect source hashes from `fvec` in manifest order `0..n-1`.
// local
func xalDbgOrderedHashes(fvec []any, i int64, n int64, acc XalStrlist) XalStrlist {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xalDbgOrderedHashes(fvec, alWrap((i + 1)), n, alCons(alAt(alAt(fvec, i), 4), acc))
	}
}

// True when `bs` begins with a valid 64-byte ELF header (`\x7fELF`).
// local
func xalDbgElfValidP(bs any) bool {
	return (stringp(bs) &&
		(alLen(bs) >= 64) &&
		(alAt(bs, 0) == 127) &&
		(alAt(bs, 1) == 69) &&
		(alAt(bs, 2) == 76) &&
		(alAt(bs, 3) == 70))
}

// Build compiler argv for Linux ELF64 `-g` build using the verified compiler snapshot, placing compiler-side flags after `--`.
// local
func xalDbgCompileArgv(compBin string, target string, tcMode string, manPath string, outElf string, dbgSpec string) XalStrlist {
	isA64 := alEqual(target, "aarch64-linux")
	o2 := xalO2ModeP(tcMode)
	acr := xalAcrModeOf(tcMode)
	vir := xalVerifyIrModeP(tcMode)
	plus := stringFind(tcMode, "+", 0)
	tcm := func() any { if (plus < 0) { return tcMode }; return alSub(tcMode, 0, plus) }()
	entry := func() any {
		if (!(alEqual(acr, ""))) {
			if alTruthy(isA64) {
				return "xa-acr-compile-a64-elf-opts"
			} else {
				return "xa-acr-compile-elf-opts"
			}
		} else if alTruthy(vir) {
			return "xa-compile-air-elf-verified"
		} else if alTruthy(isA64) {
			return "xa-compile-air-a64-elf-dbg"
		} else {
			return "xa-compile-air-m4b-elf-dbg"
		}
	}()
	argsS := func() any {
		if (!(alEqual(acr, ""))) {
			return alCat("(", func() any { if alTruthy(o2) { return "t " }; return "nil " }(), func() any { if alEqual(acr, "acr-coop") { return "nil " }; return "t " }(), "nil \"all\" nil ", dbgSpec, ")")
		} else if alTruthy(vir) {
			return alCat("(\"all\" t nil t ", func() any { if alTruthy(o2) { return "t " }; return "nil " }(), "nil nil ", func() any { if alTruthy(isA64) { return "t " }; return "nil " }(), dbgSpec, ")")
		} else {
			return alCat("(\"all\" t nil t ", func() any { if alTruthy(o2) { return "t " }; return "nil " }(), "nil nil ", dbgSpec, ")")
		}
	}()
	b0 := []any{compBin, "--call", entry, "--aln-manifest", manPath, "--args", argsS, "--out-elf", outElf}
	b1 := func() any {
		if alEqual(tcm, "strict") {
			return append(b0, []any{"--strict-types"})
		} else if alEqual(tcm, "notc") {
			return append(b0, []any{"--no-typecheck"})
		} else {
			return b0
		}
	}()
	lse := func() any { if alTruthy(isA64) { return xalA64LseDdFlag(tcMode) }; return nil }()
	dp := func() any { if alTruthy(isA64) { return xalA64DpDdFlag(tcMode) }; return nil }()
	fpc := (stringFind(tcMode, "+fp-contract=fast", 0) >= 0)
	extra := append(
		func() any { if alTruthy(vir) { return []any{"--verify-ir"} }; return nil }(),
		append(
			func() any { if alTruthy(fpc) { return []any{"--fp-contract=fast"} }; return nil }(),
			append(
				func() any { if alTruthy(lse) { return []any{lse} }; return nil }(),
				func() any { if alTruthy(dp) { return []any{dp} }; return nil }(),
			),
		),
	)
	if alTruthy(extra) {
		return append(b1, alCons("--", extra))
	} else {
		return b1
	}
}

// Re-verify every manifest source file still matches its pre-compile digest before publishing to the cache.
// local
// !caps: (!fs-ro !try)
func xalDbgHashesMatchP(ps XalStrlist, hs XalStrlist) bool {
	if (ps == nil) {
		return (hs == nil)
	} else if (hs == nil) {
		return nil
	} else if (xalReadMatchingSource(alHead(ps), alHead(hs)) == nil) {
		return nil
	} else {
		return xalDbgHashesMatchP(alTail(ps), alTail(hs))
	}
}

// Read a little-endian unsigned 64-bit integer from `bs` at byte offset `off`.
// local
func xalDbgRdU64Le(bs string, off int64) int64 {
	return (alAt(bs, off) | (alWrap(alShl(alAt(bs, alWrap((off + 1))), 8)) | (alWrap(alShl(alAt(bs, alWrap((off + 2))), 16)) | (alWrap(alShl(alAt(bs, alWrap((off + 3))), 24)) | (alWrap(alShl(alAt(bs, alWrap((off + 4))), 32)) | (alWrap(alShl(alAt(bs, alWrap((off + 5))), 40)) | (alWrap(alShl(alAt(bs, alWrap((off + 6))), 48)) | alWrap(alShl(alAt(bs, alWrap((off + 7))), 56)))))))))
}

// Encode a 64-bit integer as 8 little-endian bytes.
// local
func xalDbgWrU64Le(v int64) string {
	return bytesConcat(
		[]any{
			bytesByte((v & 255)),
			bytesByte((alShr(v, 8) & 255)),
			bytesByte((alShr(v, 16) & 255)),
			bytesByte((alShr(v, 24) & 255)),
			bytesByte((alShr(v, 32) & 255)),
			bytesByte((alShr(v, 40) & 255)),
			bytesByte((alShr(v, 48) & 255)),
			bytesByte((alShr(v, 56) & 255)),
		},
	)
}

// Expand the RW `PT_LOAD` segment's `p_memsz` by `bss-size - 180224` when `--bss-size > 180224`.
// local
func xalDbgPatchBssSize(bs string, bssSize int64) *string {
	if (bssSize == 180224) {
		return bs
	} else if ((alLen(bs) < 176) ||
		(!(alAt(bs, 120) == 1)) ||
		(!(alAt(bs, 121) == 0)) ||
		(!(alAt(bs, 122) == 0)) ||
		(!(alAt(bs, 123) == 0)) ||
		(!(alAt(bs, 124) == 6)) ||
		(!(alAt(bs, 125) == 0)) ||
		(!(alAt(bs, 126) == 0)) ||
		(!(alAt(bs, 127) == 0))) {
		return nil
	} else {
		oldMemsz := xalDbgRdU64Le(bs, 160)
		newMemsz := alWrap((oldMemsz + alWrap((bssSize - 180224))))
		return bytesConcat([]any{alSub(bs, 0, 160), xalDbgWrU64Le(newMemsz), alSub(bs, 168, alLen(bs))})
	}
}

// Compile or reuse a content-addressed whole-program Linux ELF64 `-g` executable in `cache-dir` with key-bound SHA-256 verification.
// local
// !caps: (!io !fs !exec !try)
func xalDbgEnsureElf(target string, absPaths XalStrlist, ordHashes XalStrlist, compiler []any, tcMode string, bssSize int64, cacheDir string, cwd string) (any, any, any) {
	compKey := alAt(compiler, 1)
	dkey := xalHash16Multi(alCons("elf-dbg-v1", alCons(compKey, alCons(target, alCons(tcMode, alCons(alStr(bssSize), alCons(cwd, append(absPaths, ordHashes))))))))
	elfPath := xalPathJoin(cacheDir, alCat("elfdbg_", dkey, ".elf"))
	shaPath := xalPathJoin(cacheDir, alCat("elfdbg_", dkey, ".sha256"))
	cElf := xalReadInput(elfPath)
	cSha := xalReadInput(shaPath)
	hitP := alAnd(
		xalDbgElfValidP(cElf),
		func() any {
			return (stringp(cSha) && alEqual(xalSha256Hex(alCat("ELF-DBG-V1\n", dkey, "\n", cElf)), cSha))
		},
	)
	if alTruthy(hitP) {
		return cElf, true, nil
	} else {
		snap0 := alAt(compiler, 0)
		compBytes := alVecGetOr(compiler, 7, nil)
		compBin := func() any {
			if (stringp(snap0) && (alLen(snap0) > 0)) {
				return snap0
			} else if stringp(compBytes) {
				return xalEnsureCachedCompilerSnap(cacheDir, compKey, compBytes)
			} else {
				return nil
			}
		}()
		if (compBin == nil) {
			return nil, nil, "Cannot materialize private compiler snapshot for -g ELF64 build"
		} else {
			tag := alStr(sysTimeNs())
			tmpMan := alCat(elfPath, ".man.", tag)
			tmpElf := alCat(elfPath, ".tmp.", tag)
			tmpSha := alCat(shaPath, ".tmp.", tag)
			pmaps := xalDbgExtractMaps(tcMode, 0, nil)
			dspec := alCat("(", xalDbgLispStrLoop(cwd, 0, alLen(cwd), nil), " ", xalDbgLispSlist(reverse(absPaths), nil), " () ", xalDbgLispPlist(pmaps, nil), " nil)")
			wmOk := bytesWriteFile(bytesConcat(xalMachoManLines(absPaths, nil)), tmpMan, 384)
			if (!alTruthy(wmOk)) {
				xaTry(
					func() any {
						return sysUnlink(tmpMan)
					},
				)
				return nil, nil, "Cannot write temporary manifest for -g ELF64 build"
			} else {
				ex := sysExec(xalDbgCompileArgv(compBin, target, tcMode, tmpMan, tmpElf, dspec), "")
				xaTry(
					func() any {
						return sysUnlink(tmpMan)
					},
				)
				if (!(alHead(ex) == 0)) {
					xaTry(
						func() any {
							return sysUnlink(tmpElf)
						},
					)
					return nil, nil, alCat("-g ELF64 compile failed: ", nth(2, ex), alHead(alTail(ex)))
				} else if (!(alTruthy(xalDbgHashesMatchP(absPaths, ordHashes)))) {
					xaTry(
						func() any {
							return sysUnlink(tmpElf)
						},
					)
					return nil, nil, "Source changed during -g ELF64 build"
				} else {
					bs0 := xalReadInput(tmpElf)
					if (!alTruthy(xalDbgElfValidP(bs0))) {
						xaTry(
							func() any {
								return sysUnlink(tmpElf)
							},
						)
						return nil, nil, "Invalid ELF64 binary emitted for -g build"
					} else {
						bs := xalDbgPatchBssSize(bs0, bssSize)
						if (bs == nil) {
							xaTry(
								func() any {
									return sysUnlink(tmpElf)
								},
							)
							return nil, nil, "Cannot patch RW PT_LOAD p_memsz for --bss-size in -g ELF64"
						} else {
							wroteP := alOr((bssSize == 180224), func() any { return bytesWriteFile(bs, tmpElf, 384) })
							dig := xalSha256Hex(alCat("ELF-DBG-V1\n", dkey, "\n", bs))
							chOk := alAnd(
								wroteP,
								func() any {
									return (alHead(sysExec([]any{"/bin/chmod", "0600", tmpElf}, "")) == 0)
								},
							)
							pubOk := alAnd(
								chOk,
								func() any {
									return alAnd(
										bytesWriteFile(dig, tmpSha, 384),
										func() any {
											return alAnd(sysRename(tmpElf, elfPath), func() any { return sysRename(tmpSha, shaPath) })
										},
									)
								},
							)
							if alTruthy(pubOk) {
								return bs, nil, nil
							} else {
								xaTry(
									func() any {
										return sysUnlink(tmpElf)
									},
								)
								xaTry(
									func() any {
										return sysUnlink(tmpSha)
									},
								)
								return nil, nil, alCat("Cannot publish cached -g ELF64 binary: ", elfPath)
							}
						}
					}
				}
			}
		}
	}
}

// Whole-program cached Linux ELF64 `-g` builder preserving full DWARF sections across all manifest modules.
// !caps: (!io !fs !exec !actors !try)
func xalBuildLinuxDbgManifest(target string, manifestPath string, outElf string, compiler []any, cacheDir string, wbPair XalIntpair, tTot0 int64) any {
	nw := func() any { if (alHead(wbPair) <= 0) { return 4 }; return alHead(wbPair) }()
	bssSize := alTail(wbPair)
	compilerLabel := alAt(compiler, 2)
	keyPath := alVecGetOr(compiler, 5, nil)
	stagingDir := alVecGetOr(compiler, 6, nil)
	stageInfo := alVecGetOr(compiler, 8, nil)
	preUpaths := alVecGetOr(compiler, 9, nil)
	tcMode := alVecGetOr(compiler, 10, "")
	tScan0 := sysTimeNs()
	planPath := xalPathJoin(cacheDir, xalPlanFileNameFor(target))
	if (bssSize < 180224) {
		return xalFailStaged(
			stageInfo,
			"--bss-size < 180224 is not supported with -g (minimum runtime BSS is 180224)",
		)
	} else {
		return xalLetChain(
			xalFailStaged(stageInfo),
			(bindOk(calias(cerr), xalOutputCacheAlias(outElf, cacheDir, keyPath, planPath, stagingDir)))(
				failIf(calias),
				func() any {
					_, _ = func() any { if alTruthy(preUpaths) { return alValues(preUpaths, nil) }; return xalReadManifest(manifestPath) }()
					return nil
				}(),
				func() any {
					_, _ = func() any { if ((!alTruthy(merr)) && (preUpaths == nil)) { return xalOutputInputAlias(outElf, alCons(compilerLabel, alCons(manifestPath, userPaths))) }; return alValues(nil, nil) }()
					return nil
				}(),
				failIf(merr),
				failIf(aliasErr),
				failWhen(alias, alCat("XAO output aliases a build input: ", alias)),
				bindOk(fstats(srcMap, ferr), xalHashAllSourcesWithSrcs(userPaths, nw)),
			),
			func() any {
				dupErr := xalManifestDupErrWithSrcs(userPaths, nw, srcMap)
				if stringp(dupErr) {
					return xalFailStaged(stageInfo, dupErr)
				} else {
					fvec := alApply(vec, fstats)
					nUser := alLen(fvec)
					cwd := xalDbgCwd()
					absPaths := xalDbgAbsPaths(cwd, userPaths, nil)
					ordHashes := xalDbgOrderedHashes(fvec, 0, nUser, nil)
					scanNs := alWrap((sysTimeNs() - tScan0))
					tComp0 := sysTimeNs()
					elfBytes, hitP, cerr2 := xalDbgEnsureElf(target, absPaths, ordHashes, compiler, tcMode, bssSize, cacheDir, cwd)
					if alTruthy(cerr2) {
						return xalFailStaged(stageInfo, cerr2)
					} else {
						compNs := alWrap((sysTimeNs() - tComp0))
						tLnk0 := sysTimeNs()
						if (!(alTruthy(xalPublishElfWithStage(elfBytes, outElf, stageInfo)))) {
							return xalFailStaged(stageInfo, alCat("Failed to publish -g ELF64 atomically to ", outElf))
						} else {
							lnkNs := alWrap((sysTimeNs() - tLnk0))
							totNs := alWrap((sysTimeNs() - tTot0))
							hits := func() any { if alTruthy(hitP) { return 1 }; return 0 }()
							misses := func() any { if alTruthy(hitP) { return 0 }; return 1 }()
							xalCleanupStageInfo(stageInfo)
							return alValues([]any{
								outElf,
								manifestPath,
								compilerLabel,
								cacheDir,
								nUser,
								nUser,
								true,
								hits,
								misses,
								hits,
								misses,
								hitP,
								true,
								alWrap(alDiv(alWrap((scanNs + 50000)), 100000)),
								alWrap(alDiv(alWrap((compNs + 50000)), 100000)),
								0,
								alWrap(alDiv(alWrap((lnkNs + 50000)), 100000)),
								alWrap(alDiv(alWrap((totNs + 50000)), 100000)),
								alLen(elfBytes),
								0,
								0,
								0,
								0,
								0,
								0,
								"linux-dbg-elf",
								target,
							}, nil)
						}
					}
				}
			}(),
		)
	}
}

