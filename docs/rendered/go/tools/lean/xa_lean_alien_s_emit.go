// [Alien pure view (go) | 52 fns, 0 structs | 0 effectful]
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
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

// Converts a validated Alien-S leaf, struct, or field name into its readable Lean 4 definition identifier.
func xalAsFnIdent(raw string) string {
	r := xalAsLeanDefIdent(raw)
	if alTruthy(alHead(r)) {
		return alTail(r)
	} else {
		return xalLeanIdent(raw)
	}
}

// Returns the 2-character lowercase hex escape `_xHH_` for byte `b` in 0..255.
// local
func xalAsHexEscape(b int64) string {
	hex := "0123456789abcdef"
	hi := (alShr(b, 4) & 15)
	lo := (b & 15)
	return alCat("_x", alSub(hex, hi, alWrap((hi + 1))), alSub(hex, lo, alWrap((lo + 1))), "_")
}

// Tail-recursively encodes each byte of `s` with a prefix-free injective code (`_` -> `_u`, `-` -> `_d`, other -> `_xHH_`).
// local
func xalAsVarEncodeLoop(s string, i int64, n int64, acc []string) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		c := alAt(s, i)
		if (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || ((c >= 48) && (c <= 57))) {
			return xalAsVarEncodeLoop(s, alWrap((i + 1)), n, alCons(alSub(s, i, alWrap((i + 1))), acc))
		} else if (c == 95) {
			return xalAsVarEncodeLoop(s, alWrap((i + 1)), n, alCons("_u", acc))
		} else if (c == 45) {
			return xalAsVarEncodeLoop(s, alWrap((i + 1)), n, alCons("_d", acc))
		} else {
			return xalAsVarEncodeLoop(s, alWrap((i + 1)), n, alCons(xalAsHexEscape(c), acc))
		}
	}
}

// Injectively encodes an Alien-S parameter or local name under the `v_` prefix, disjoint from `t_*`, keywords, and prelude symbols.
func xalAsVarBase(raw string) string {
	return alCat("v_", xalAsVarEncodeLoop(raw, 0, alLen(raw), nil))
}

// Returns true if ASCII byte `c` can appear inside a Lean 4 identifier token.
// local
func xalAsIdentByteP(c int64) bool {
	return (((c >= 65) && (c <= 90)) ||
		((c >= 97) && (c <= 122)) ||
		((c >= 48) && (c <= 57)) ||
		(c == 95) ||
		(c == 39))
}

// Scans Lean source string `src` outside double-quoted strings for whole-token occurrence of identifier `nm`.
// local
func xalAsIdentUsedLoop(nm string, nlen int64, src string, slen int64, i int64, inStr bool) bool {
	if (i >= slen) {
		return nil
	} else {
		c := alAt(src, i)
		if alTruthy(inStr) {
			if (c == 92) {
				return xalAsIdentUsedLoop(nm, nlen, src, slen, alWrap((i + 2)), true)
			} else if (c == 34) {
				return xalAsIdentUsedLoop(nm, nlen, src, slen, alWrap((i + 1)), nil)
			} else {
				return xalAsIdentUsedLoop(nm, nlen, src, slen, alWrap((i + 1)), true)
			}
		} else if (c == 34) {
			return xalAsIdentUsedLoop(nm, nlen, src, slen, alWrap((i + 1)), true)
		} else if ((alWrap((i + nlen)) <= slen) &&
			alTruthy(stringEqAt(src, i, nm)) &&
			((i == 0) || (!(alTruthy(xalAsIdentByteP(alAt(src, alWrap((i - 1)))))))) &&
			((alWrap((i + nlen)) == slen) || (!(alTruthy(xalAsIdentByteP(alAt(src, alWrap((i + nlen))))))))) {
			return true
		} else {
			return xalAsIdentUsedLoop(nm, nlen, src, slen, alWrap((i + 1)), nil)
		}
	}
}

// Returns true when Lean identifier `nm` is referenced outside string literals in `src`.
func xalAsIdentUsedP(nm string, src string) bool {
	if ((alLen(nm) == 0) || alEqual(nm, "_")) {
		return nil
	} else {
		return xalAsIdentUsedLoop(nm, alLen(nm), src, alLen(src), 0, nil)
	}
}

// Returns `nm` if used in `body`, else `"_"` so `lean -DwarningAsError=true` emits zero unused-variable warnings.
func xalAsBlankUnused(nm string, body string) string {
	if alTruthy(xalAsIdentUsedP(nm, body)) {
		return nm
	} else {
		return "_"
	}
}

// Formats a right-nested Lean type tuple from a list of type strings (`Unit` when empty).
func xalAsTupleType(tys []string) string {
	if (tys == nil) {
		return "Unit"
	} else if (alTail(tys) == nil) {
		return alHead(tys)
	} else {
		return alCat(alHead(tys), " × (", xalAsTupleType(alTail(tys)), ")")
	}
}

// Formats a right-nested Lean value or pattern tuple from a list of element strings (`()` when empty).
func xalAsTupleVal(vs []string) string {
	if (vs == nil) {
		return "()"
	} else if (alTail(vs) == nil) {
		return alHead(vs)
	} else {
		return alCat("(", alHead(vs), ", ", xalAsTupleVal(alTail(vs)), ")")
	}
}

// Formats a right-nested Lean pattern tuple blanking any variable unused in `body`.
func xalAsTuplePat(vs []string, body string) string {
	if (vs == nil) {
		return "_"
	} else if (alTail(vs) == nil) {
		return xalAsBlankUnused(alHead(vs), body)
	} else {
		return alCat("(", xalAsBlankUnused(alHead(vs), body), ", ", xalAsTuplePat(alTail(vs), body), ")")
	}
}

// Maps `mslots` `(slot-key . 'slice|'io)` to their Lean type strings.
func xalAsMslotsTypes(mslots []struct{ Head string; Tail AlSym }, acc []string) []string {
	if (mslots == nil) {
		return reverse(acc)
	} else {
		return xalAsMslotsTypes(
			alTail(mslots),
			alCons(func() any { if alEq(alTail(alHead(mslots)), alSym("io")) { return "IoEnv σ" }; return "Slice" }(), acc),
		)
	}
}

// Packs current live Lean variable names for `mslots` from `live` map into a `MutState` tuple expression.
func xalAsPackMs(mslots []struct{ Head string; Tail AlSym }, live map[string]string) string {
	return xalAsTupleVal(xalAsLiveVars(mslots, live, nil))
}

// Collects current live Lean variable names for `mslots` in slot order.
func xalAsLiveVars(mslots []struct{ Head string; Tail AlSym }, live map[string]string, acc []string) []string {
	if (mslots == nil) {
		return reverse(acc)
	} else {
		return xalAsLiveVars(alTail(mslots), live, alCons(live[alHead(alHead(mslots))], acc))
	}
}

// Allocates a fresh SSA temporary strictly under the disjoint `t_<n>` prefix, returning `(cons fresh-name est')`.
func xalAsFreshVar(_pfx string, est []any) struct{ Head string; Tail []any } {
	id := alAt(est, 0)
	nm := alCat("t_", alStr(id))
	return struct{ Head string; Tail []any }{Head: nm, Tail: []any{
		alWrap((id + 1)),
		alAt(est, 1),
		alAt(est, 2),
		alAt(est, 3),
		alAt(est, 4),
		alAt(est, 5),
		alAt(est, 6),
	}}
}

// Allocates a fresh lexical variable id `lid`, returning `(cons lid est')`.
func xalAsFreshLid(est []any) struct{ Head int64; Tail []any } {
	lid := alAt(est, 1)
	return struct{ Head int64; Tail []any }{Head: lid, Tail: []any{
		alAt(est, 0),
		alWrap((lid + 1)),
		alAt(est, 2),
		alAt(est, 3),
		alAt(est, 4),
		alAt(est, 5),
		alAt(est, 6),
	}}
}

// Updates `est`'s `live` map for one mutable state slot `key -> new-var`.
func xalAsSetLive(est []any, key string, v string) []any {
	return []any{
		alAt(est, 0),
		alAt(est, 1),
		alAt(est, 2),
		alAt(est, 3),
		alPut(alAt(est, 4), key, v),
		alAt(est, 5),
		alAt(est, 6),
	}
}

// Replaces `est`'s `live` map completely.
func xalAsReplaceLive(est []any, nlive map[string]string) []any {
	return []any{alAt(est, 0), alAt(est, 1), alAt(est, 2), alAt(est, 3), nlive, alAt(est, 5), alAt(est, 6)}
}

// Replaces `est`'s `scope` map while keeping all updated `vals`, `live`, counters, and `loop-defs`.
func xalAsReplaceScope(est []any, nscope map[string]int64) []any {
	return []any{
		alAt(est, 0),
		alAt(est, 1),
		nscope,
		alAt(est, 3),
		alAt(est, 4),
		alAt(est, 5),
		alAt(est, 6),
	}
}

// Updates `est`'s `vals` map for lexical id `lid -> new-var`.
func xalAsSetVal(est []any, lid int64, v string) []any {
	return []any{
		alAt(est, 0),
		alAt(est, 1),
		alAt(est, 2),
		alPut(alAt(est, 3), lid, v),
		alAt(est, 4),
		alAt(est, 5),
		alAt(est, 6),
	}
}

// Binds a new lexical scalar variable `src-nm -> (fresh lid -> lv)` in `est`.
func xalAsBindScalar(est []any, srcNm string, lv string) []any {
	r := xalAsFreshLid(est)
	lid := alHead(r)
	e1 := alTail(r)
	return []any{
		alAt(e1, 0),
		alAt(e1, 1),
		alPut(alAt(e1, 2), srcNm, lid),
		alPut(alAt(e1, 3), lid, lv),
		alAt(e1, 4),
		alAt(e1, 5),
		alAt(e1, 6),
	}
}

// Allocates fresh Lean variable names for every slot in `slots`, returning `(vec vars-list new-live est')`.
func xalAsFreshSlots(slots []struct{ Head string; Tail AlSym }, live map[string]string, est []any, acc []string) []any {
	if (slots == nil) {
		return []any{reverse(acc), live, est}
	} else {
		sl := alHead(slots)
		k := alHead(sl)
		pfx := func() any { if alEq(alTail(sl), alSym("io")) { return "io" }; return xalAsVarBase(k) }()
		fv := xalAsFreshVar(pfx, est)
		return xalAsFreshSlots(alTail(slots), alPut(live, k, alHead(fv)), alTail(fv), alCons(alHead(fv), acc))
	}
}

// Advances index `i` past a maximal contiguous run of Lean identifier bytes in `src`.
// local
func xalAsScanIdentEnd(src string, slen int64, i int64) int64 {
	if ((i < slen) && alTruthy(xalAsIdentByteP(alAt(src, i)))) {
		return xalAsScanIdentEnd(src, slen, alWrap((i + 1)))
	} else {
		return i
	}
}

// Collects all whole-token Lean identifiers occurring outside double-quoted strings in `src` into `acc`.
// local
func xalAsCollectIdentsLoop(src string, slen int64, i int64, inStr bool, acc map[string]bool) map[string]bool {
	if (i >= slen) {
		return acc
	} else {
		c := alAt(src, i)
		if alTruthy(inStr) {
			if (c == 92) {
				return xalAsCollectIdentsLoop(src, slen, alWrap((i + 2)), true, acc)
			} else if (c == 34) {
				return xalAsCollectIdentsLoop(src, slen, alWrap((i + 1)), nil, acc)
			} else {
				return xalAsCollectIdentsLoop(src, slen, alWrap((i + 1)), true, acc)
			}
		} else if (c == 34) {
			return xalAsCollectIdentsLoop(src, slen, alWrap((i + 1)), true, acc)
		} else if alTruthy(xalAsIdentByteP(c)) {
			j := xalAsScanIdentEnd(src, slen, alWrap((i + 1)))
			tok := alSub(src, i, j)
			acc2 := func() any { if alHas(acc, tok) { return acc }; return alPut(acc, tok, true) }()
			return xalAsCollectIdentsLoop(src, slen, j, nil, acc2)
		} else {
			return xalAsCollectIdentsLoop(src, slen, alWrap((i + 1)), nil, acc)
		}
	}
}

// Returns `nm` when present in `used`, else `"_"` to suppress unused-variable warnings.
// local
func xalAsBlankFromSet(nm string, used map[string]bool) string {
	if ((alLen(nm) > 0) && (!(alEqual(nm, "_"))) && alHas(used, nm)) {
		return nm
	} else {
		return "_"
	}
}

// Appends `n` closing parentheses onto `sb`.
// local
// !unique: sb: !strbuf, -> !strbuf
func xalAsPushRparens(sb Strbuf, n int64) Strbuf {
	if (n <= 0) {
		return sb
	} else {
		return xalAsPushRparens(strbufPushByteBang(sb, 41), alWrap((n - 1)))
	}
}

// Tail-recursively formats a right-nested Lean tuple pattern into `sb`, blanking names absent from `used`.
// local
// !unique: sb: !strbuf
func xalAsTuplePatSb(vs []string, used map[string]bool, opens int64, sb Strbuf) string {
	if (alTail(vs) == nil) {
		var sb1 Strbuf = strbufPushStrBang(sb, xalAsBlankFromSet(alHead(vs), used)) // !unique
		var sb2 Strbuf = xalAsPushRparens(sb1, opens) // !unique
		return strbufToStr(sb2)
	} else {
		var sb1 Strbuf = strbufPushByteBang(sb, 40) // !unique
		var sb2 Strbuf = strbufPushStrBang(sb1, xalAsBlankFromSet(alHead(vs), used)) // !unique
		var sb3 Strbuf = strbufPushStrBang(sb2, ", ") // !unique
		return xalAsTuplePatSb(alTail(vs), used, alWrap((opens + 1)), sb3)
	}
}

// Formats a right-nested Lean pattern tuple blanking any variable absent from `used`.
// local
func xalAsTuplePatSet(vs []string, used map[string]bool) string {
	if (vs == nil) {
		return "_"
	} else if (alTail(vs) == nil) {
		return xalAsBlankFromSet(alHead(vs), used)
	} else {
		return xalAsTuplePatSb(vs, used, 0, strbufNew(64))
	}
}

// Appends `n` ASCII space bytes onto `sb` in 64-byte chunks.
// local
// !unique: sb: !strbuf, -> !strbuf
func xalAsPushSpaces(sb Strbuf, n int64) Strbuf {
	sp64 := "                                                                "
	if (n <= 0) {
		return sb
	} else if (n >= 64) {
		return xalAsPushSpaces(strbufPushStrBang(sb, sp64), alWrap((n - 64)))
	} else {
		return strbufPushSliceBang(sb, sp64, 0, n)
	}
}

// Tail-recursively appends `s[i..n)` into `sb`, inserting `sp` spaces after every internal newline.
// local
// !unique: sb: !strbuf, -> !strbuf
func xalAsPushIndentedLoop(sb Strbuf, s string, i int64, n int64, sp int64) Strbuf {
	hit := bytesFindByte(s, i, 10)
	if ((hit < 0) || (alWrap((hit + 1)) == n)) {
		return strbufPushSliceBang(sb, s, i, n)
	} else {
		var sb1 Strbuf = strbufPushSliceBang(sb, s, i, alWrap((hit + 1))) // !unique
		var sb2 Strbuf = xalAsPushSpaces(sb1, sp) // !unique
		return xalAsPushIndentedLoop(sb2, s, alWrap((hit + 1)), n, sp)
	}
}

// Appends `s` into `sb` with `sp` leading spaces on its first line and after every internal newline.
// local
// !unique: sb: !strbuf, -> !strbuf
func xalAsPushIndented(sb Strbuf, s string, sp int64) Strbuf {
	if (sp <= 0) {
		return strbufPushStrBang(sb, s)
	} else {
		return xalAsPushIndentedLoop(xalAsPushSpaces(sb, sp), s, 0, alLen(s), sp)
	}
}

// Tail-recursively appends `s[i..n)` into `sb`, inserting `pad` after every internal newline.
// local
// !unique: sb: !strbuf
func xalAsIndentSb(sb Strbuf, s string, i int64, n int64, pad string) string {
	hit := bytesFindByte(s, i, 10)
	if ((hit < 0) || (alWrap((hit + 1)) == n)) {
		return strbufToStr(strbufPushSliceBang(sb, s, i, n))
	} else {
		var sb1 Strbuf = strbufPushSliceBang(sb, s, i, alWrap((hit + 1))) // !unique
		var sb2 Strbuf = strbufPushStrBang(sb1, pad) // !unique
		return xalAsIndentSb(sb2, s, alWrap((hit + 1)), n, pad)
	}
}

// Formats an indented block by prefixing `pad` to every line of `s`.
func xalAsIndent(s string, pad string) string {
	n := alLen(s)
	return xalAsIndentSb(strbufPushStrBang(strbufNew(alWrap((n + alLen(pad)))), pad), s, 0, n, pad)
}

// Builds `(cons header-str adds-indent-p)` for one step against the live `used` identifier set, or `(cons "" nil)` for unknown tags.
// local
func xalAsStepHeader(st []any, used map[string]bool) struct{ Head string; Tail bool } {
	tag := alAt(st, 0)
	if alEq(tag, alSym("let-val")) {
		return struct{ Head string; Tail bool }{Head: alCat("let ", xalAsBlankFromSet(alAt(st, 1), used), " : ", alAt(st, 2), " := ", alAt(st, 3), "\n"), Tail: nil}
	} else if alEq(tag, alSym("let-tuple")) {
		return struct{ Head string; Tail bool }{Head: alCat("let ", xalAsTuplePatSet(alAt(st, 1), used), " := ", alAt(st, 2), "\n"), Tail: nil}
	} else if alEq(tag, alSym("opt-val")) {
		return struct{ Head string; Tail bool }{Head: alCat("match ", alAt(st, 2), " with\n", "| none => SRes.trap ", alAt(st, 3), "\n", "| some ", xalAsBlankFromSet(alAt(st, 1), used), " =>\n"), Tail: true}
	} else if alEq(tag, alSym("opt-pair")) {
		return struct{ Head string; Tail bool }{Head: alCat("match ", alAt(st, 3), " with\n", "| none => SRes.trap ", alAt(st, 4), "\n", "| some (", xalAsBlankFromSet(alAt(st, 1), used), ", ", xalAsBlankFromSet(alAt(st, 2), used), ") =>\n"), Tail: true}
	} else if alEq(tag, alSym("sres-sub")) {
		return struct{ Head string; Tail bool }{Head: alCat("match ", alAt(st, 3), " with\n", "| SRes.trap ms_t => SRes.trap ms_t\n", "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n", "| SRes.ok ", xalAsBlankFromSet(alAt(st, 1), used), " ", xalAsTuplePatSet(alAt(st, 2), used), " =>\n"), Tail: true}
	} else if alEq(tag, alSym("sres-call")) {
		return struct{ Head string; Tail bool }{Head: alCat("match ", alAt(st, 1), " with\n", "| SRes.trap ", alAt(st, 3), " => SRes.trap ", alAt(st, 4), "\n", "| SRes.outOfFuel ", alAt(st, 5), " => SRes.outOfFuel ", alAt(st, 6), "\n", "| SRes.ok ", xalAsBlankFromSet(alAt(st, 2), used), " ", xalAsTuplePatSet(alAt(st, 7), used), " =>\n"), Tail: true}
	} else {
		return struct{ Head string; Tail bool }{Head: "", Tail: nil}
	}
}

// Resolves innermost-first `steps` into outermost-first `(header . adds-indent-p)` items while accumulating used identifiers.
// local
func xalAsResolveSteps(steps [][]any, used map[string]bool, acc []struct{ Head string; Tail bool }) []struct{ Head string; Tail bool } {
	if (steps == nil) {
		return acc
	} else {
		item := xalAsStepHeader(alHead(steps), used)
		hdr := alHead(item)
		if (alLen(hdr) == 0) {
			return xalAsResolveSteps(alTail(steps), used, acc)
		} else {
			return xalAsResolveSteps(
				alTail(steps),
				xalAsCollectIdentsLoop(hdr, alLen(hdr), 0, nil, used),
				alCons(item, acc),
			)
		}
	}
}

// Emits outermost-first step headers and final `body` into `sb` directly at each line's exact indentation depth.
// local
// !unique: sb: !strbuf
func xalAsEmitStepsSb(items []struct{ Head string; Tail bool }, depth int64, body string, sb Strbuf) string {
	if (items == nil) {
		if (alLen(body) == 0) {
			return strbufToStr(sb)
		} else {
			return strbufToStr(xalAsPushIndented(sb, body, alWrap((depth * 2))))
		}
	} else {
		it := alHead(items)
		var sb1 Strbuf = xalAsPushIndented(sb, alHead(it), alWrap((depth * 2))) // !unique
		nd := func() any { if alTruthy(alTail(it)) { return alWrap((depth + 1)) }; return depth }()
		return xalAsEmitStepsSb(alTail(items), nd, body, sb1)
	}
}

// Wraps accumulated expression steps (stored innermost-first in `steps`) around continuation `body`.
func xalAsWrapSteps(steps [][]any, body string) string {
	if (steps == nil) {
		return body
	} else {
		used := xalAsCollectIdentsLoop(body, alLen(body), 0, nil, map[any]any{})
		items := xalAsResolveSteps(steps, used, nil)
		if (items == nil) {
			return body
		} else {
			return xalAsEmitStepsSb(items, 0, body, strbufNew(alWrap((alLen(body) + 256))))
		}
	}
}

// Returns true when an expression has zero traps, zero MutState reads/writes, and zero calls (pure Lean term).
func xalAsExprPureP(x any) bool {
	if (numberp(x) || symbolp(x)) {
		return true
	} else if (!(pairp(x) && alTruthy(xalProperListP(x)) && symbolp(alHead(x)))) {
		return nil
	} else {
		op := alHead(x)
		if (alEq(op, alSym("len")) || alEq(op, alSym("sizeof")) || alEq(op, alSym("offsetof"))) {
			return true
		} else if (alEq(op, alSym("+")) ||
			alEq(op, alSym("-")) ||
			alEq(op, alSym("*")) ||
			alEq(op, alSym("umulh")) ||
			alEq(op, alSym("mulh")) ||
			alEq(op, alSym("bit-and")) ||
			alEq(op, alSym("bit-or")) ||
			alEq(op, alSym("bit-xor")) ||
			alEq(op, alSym("shl")) ||
			alEq(op, alSym("shr")) ||
			alEq(op, alSym("sar")) ||
			alEq(op, alSym("=")) ||
			alEq(op, alSym("!=")) ||
			alEq(op, alSym("<")) ||
			alEq(op, alSym("<=")) ||
			alEq(op, alSym(">")) ||
			alEq(op, alSym(">=")) ||
			alEq(op, alSym("u<")) ||
			alEq(op, alSym("u<=")) ||
			alEq(op, alSym("u>")) ||
			alEq(op, alSym("u>=")) ||
			alEq(op, alSym("ctz")) ||
			alEq(op, alSym("clz")) ||
			alEq(op, alSym("popcnt")) ||
			alEq(op, alSym("popcnt-swar")) ||
			alEq(op, alSym("bswap64")) ||
			alEq(op, alSym("neg")) ||
			alEq(op, alSym("bit-not")) ||
			alEq(op, alSym("and")) ||
			alEq(op, alSym("or")) ||
			alEq(op, alSym("not")) ||
			alEq(op, alSym("if"))) {
			return xalListAllP(xalAsExprPureP, alTail(x))
		} else {
			return nil
		}
	}
}

// Resolves the current Lean variable name for slice parameter `snm` (live snapshot if mutable, else ro param).
func xalAsSliceCurVar(snm string, ectx []any, est []any) string {
	live := alAt(est, 4)
	if alHas(live, snm) {
		return alNarrow[string](alGet(live, snm))
	} else {
		return alNarrow[string](alGet(alAt(ectx, 8), snm))
	}
}

// Emits a signed 64-bit integer literal (fixnum or BigInt in -2^63..2^63-1) as `sWord <n>`.
func xalAsEmitLit(n any) string {
	if (n < 0) {
		return alCat("(sWord (", alStr(n), "))")
	} else {
		return alCat("(sWord ", alStr(n), ")")
	}
}

// Emits a binary ALU, shift, or comparison expression over already-emitted Lean operand strings `a` and `b`.
// local
func xalAsFmtBinop(op AlSym, a string, b string) string {
	if alEq(op, alSym("+")) {
		return alCat("(", a, " + ", b, ")")
	} else if alEq(op, alSym("-")) {
		return alCat("(", a, " - ", b, ")")
	} else if alEq(op, alSym("*")) {
		return alCat("(", a, " * ", b, ")")
	} else if alEq(op, alSym("umulh")) {
		return alCat("(sUmulh ", a, " ", b, ")")
	} else if alEq(op, alSym("mulh")) {
		return alCat("(sMulh ", a, " ", b, ")")
	} else if alEq(op, alSym("bit-and")) {
		return alCat("(", a, " &&& ", b, ")")
	} else if alEq(op, alSym("bit-or")) {
		return alCat("(", a, " ||| ", b, ")")
	} else if alEq(op, alSym("bit-xor")) {
		return alCat("(", a, " ^^^ ", b, ")")
	} else if alEq(op, alSym("shl")) {
		return alCat("(sShl ", a, " ", b, ")")
	} else if alEq(op, alSym("shr")) {
		return alCat("(sShr ", a, " ", b, ")")
	} else if alEq(op, alSym("sar")) {
		return alCat("(sSar ", a, " ", b, ")")
	} else if alEq(op, alSym("=")) {
		return alCat("(", a, " == ", b, ")")
	} else if alEq(op, alSym("!=")) {
		return alCat("(", a, " != ", b, ")")
	} else if alEq(op, alSym("<")) {
		return alCat("(BitVec.slt ", a, " ", b, ")")
	} else if alEq(op, alSym("<=")) {
		return alCat("(BitVec.sle ", a, " ", b, ")")
	} else if alEq(op, alSym(">")) {
		return alCat("(BitVec.slt ", b, " ", a, ")")
	} else if alEq(op, alSym(">=")) {
		return alCat("(BitVec.sle ", b, " ", a, ")")
	} else if alEq(op, alSym("u<")) {
		return alCat("(BitVec.ult ", a, " ", b, ")")
	} else if alEq(op, alSym("u<=")) {
		return alCat("(BitVec.ule ", a, " ", b, ")")
	} else if alEq(op, alSym("u>")) {
		return alCat("(BitVec.ult ", b, " ", a, ")")
	} else if alEq(op, alSym("u>=")) {
		return alCat("(BitVec.ule ", b, " ", a, ")")
	} else {
		return alCat("(", a, " + ", b, ")")
	}
}

// Emits a unary ALU expression over already-emitted Lean operand string `a`.
// local
func xalAsFmtUnop(op AlSym, a string) string {
	if alEq(op, alSym("ctz")) {
		return alCat("(sCtz ", a, ")")
	} else if alEq(op, alSym("clz")) {
		return alCat("(sClz ", a, ")")
	} else if alEq(op, alSym("popcnt")) {
		return alCat("(sPopcnt ", a, ")")
	} else if alEq(op, alSym("popcnt-swar")) {
		return alCat("(sPopcntSwar ", a, ")")
	} else if alEq(op, alSym("bswap64")) {
		return alCat("(sBswap64 ", a, ")")
	} else if alEq(op, alSym("neg")) {
		return alCat("(-", a, ")")
	} else if alEq(op, alSym("bit-not")) {
		return alCat("(~~~", a, ")")
	} else {
		return a
	}
}

// Emits a pure short-circuit `and` / `or` list directly as Lean `&&` / `||`.
// local
func xalAsEmitPureLogic(op AlSym, xs []any, ectx []any, est []any) string {
	sep := func() any { if alEq(op, alSym("and")) { return " && " }; return " || " }()
	parts := xalAsEmitPureList(xs, ectx, est, nil)
	if (alTail(parts) == nil) {
		return alHead(parts)
	} else {
		return alCat("(", xalJoin(parts, sep), ")")
	}
}

// Emits a list of guaranteed-pure expressions into Lean strings.
// local
func xalAsEmitPureList(xs []any, ectx []any, est []any, acc []string) []string {
	if (xs == nil) {
		return reverse(acc)
	} else {
		r := xalAsEmitExpr(alHead(xs), ectx, est, nil)
		return xalAsEmitPureList(alTail(xs), ectx, est, alCons(alAt(r, 0), acc))
	}
}

// Emits an effectful or trapping `and`/`or` chain as an `SRes Bool MutState` expression preserving LHS mutations.
// local
func xalAsEmitLogicSres(op AlSym, xs []any, ectx []any, est []any) struct{ Head string; Tail []any } {
	r := xalAsEmitExpr(alHead(xs), ectx, est, nil)
	v := alAt(r, 0)
	e1 := alAt(r, 1)
	st1 := alAt(r, 2)
	ms1 := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
	if (alTail(xs) == nil) {
		return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(st1, alCat("SRes.ok ", v, " ", ms1)), Tail: e1}
	} else {
		restR := xalAsEmitLogicSres(op, alTail(xs), ectx, e1)
		restS := alHead(restR)
		e2 := alTail(restR)
		branch := func() any { if alEq(op, alSym("and")) { return alCat("if !(", v, ") then\n  SRes.ok false ", ms1, "\nelse\n", xalAsIndent(restS, "  ")) }; return alCat("if ", v, " then\n  SRes.ok true ", ms1, "\nelse\n", xalAsIndent(restS, "  ")) }()
		return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(st1, branch), Tail: e2}
	}
}

// Emits an effectful or trapping expression-position `(if c a b)` as `SRes Word MutState`.
// local
func xalAsEmitIfExprSres(c any, a any, b any, ectx []any, est []any) struct{ Head string; Tail []any } {
	rc := xalAsEmitExpr(c, ectx, est, nil)
	cv := alAt(rc, 0)
	e1 := alAt(rc, 1)
	stc := alAt(rc, 2)
	ra := xalAsEmitExpr(a, ectx, e1, nil)
	ea := alAt(ra, 1)
	sa := xalAsWrapSteps(
		alAt(ra, 2),
		alCat("SRes.ok ", alAt(ra, 0), " ", xalAsPackMs(alAt(ectx, 5), alAt(ea, 4))),
	)
	e1b := []any{alAt(ea, 0), alAt(ea, 1), alAt(e1, 2), alAt(e1, 3), alAt(e1, 4), alAt(ea, 5), alAt(ea, 6)}
	rb := xalAsEmitExpr(b, ectx, e1b, nil)
	eb := alAt(rb, 1)
	sb := xalAsWrapSteps(
		alAt(rb, 2),
		alCat("SRes.ok ", alAt(rb, 0), " ", xalAsPackMs(alAt(ectx, 5), alAt(eb, 4))),
	)
	body := alCat("if ", cv, " then\n", xalAsIndent(sa, "  "), "\nelse\n", xalAsIndent(sb, "  "))
	return struct{ Head string; Tail []any }{Head: xalAsWrapSteps(stc, body), Tail: eb}
}

// Emits a `call-leaf` argument list left-to-right, evaluating scalar args and resolving live slice snapshots.
// local
func xalAsEmitCallArgs(args []any, cparams [][]any, ectx []any, est []any, steps [][]any, aStrs []string, slMap map[string]string) []any {
	if (args == nil) {
		return []any{reverse(aStrs), slMap, est, steps}
	} else {
		a := alHead(args)
		cp := alHead(cparams)
		pnm := alAt(cp, 0)
		pk := alAt(cp, 1)
		if alEq(pk, alSym("i64")) {
			r := xalAsEmitExpr(a, ectx, est, steps)
			return xalAsEmitCallArgs(
				alTail(args),
				alTail(cparams),
				ectx,
				alAt(r, 1),
				alAt(r, 2),
				alCons(alAt(r, 0), aStrs),
				slMap,
			)
		} else {
			snm := alStr(a)
			svar := xalAsSliceCurVar(snm, ectx, est)
			return xalAsEmitCallArgs(
				alTail(args),
				alTail(cparams),
				ectx,
				est,
				steps,
				alCons(svar, aStrs),
				alPut(slMap, pnm, snm),
			)
		}
	}
}

// Maps callee MutState slots to caller slot keys `(caller-key . 'slice|'io)` for exact 3-way writeback.
// local
func xalAsMapCalleeSlots(cms []struct{ Head string; Tail AlSym }, slMap map[string]string, acc []struct{ Head string; Tail AlSym }) []struct{ Head string; Tail AlSym } {
	if (cms == nil) {
		return reverse(acc)
	} else {
		sl := alHead(cms)
		k := alHead(sl)
		kind := alTail(sl)
		ck := func() any { if alEq(kind, alSym("io")) { return "io" }; return slMap[k] }()
		return xalAsMapCalleeSlots(alTail(cms), slMap, alCons(alCons(ck, kind), acc))
	}
}

// Emits `(call-leaf callee arg...)` with exact `mut->ro` snapshot passing and 3-way `ok`/`trap`/`outOfFuel` writeback.
// local
func xalAsEmitCallLeaf(x []any, ectx []any, est []any, steps [][]any) []any {
	cnm := alStr(nth(1, x))
	cal := alGet(alAt(ectx, 2), cnm)
	cparams := alAt(cal, 1)
	cio := alAt(cal, 4)
	cms := alAt(cal, 6)
	ar := xalAsEmitCallArgs(alTail(alTail(x)), cparams, ectx, est, steps, nil, map[any]any{})
	aStrs := alAt(ar, 0)
	slMap := alAt(ar, 1)
	e1 := alAt(ar, 2)
	st1 := alAt(ar, 3)
	liveBefore := alAt(e1, 4)
	fullArgs := func() any { if alTruthy(cio) { return xalAppendFast(aStrs, []any{"oracle", alGet(liveBefore, "io")}) }; return aStrs }()
	calRef := alCat(alAt(ectx, 9), ".", xalAsFnIdent(cnm))
	callExpr := func() any { if (fullArgs == nil) { return calRef }; return alCat(calRef, " ", xalJoin(fullArgs, " ")) }()
	mapped := xalAsMapCalleeSlots(cms, slMap, nil)
	rv := xalAsFreshVar("rv", e1)
	tr := xalAsFreshSlots(mapped, liveBefore, alTail(rv), nil)
	of := xalAsFreshSlots(mapped, liveBefore, alAt(tr, 2), nil)
	ok := xalAsFreshSlots(mapped, liveBefore, alAt(of, 2), nil)
	tpat := func() any { if (alAt(tr, 0) == nil) { return "_" }; return xalAsTupleVal(alAt(tr, 0)) }()
	tms := xalAsPackMs(alAt(ectx, 5), alAt(tr, 1))
	opat := func() any { if (alAt(of, 0) == nil) { return "_" }; return xalAsTupleVal(alAt(of, 0)) }()
	oms := xalAsPackMs(alAt(ectx, 5), alAt(of, 1))
	e2 := xalAsReplaceLive(alAt(ok, 2), alAt(ok, 1))
	step := []any{alSym("sres-call"), callExpr, alHead(rv), tpat, tms, opat, oms, alAt(ok, 0)}
	return []any{alHead(rv), e2, alCons(step, st1)}
}

// Emits a single-value ISA expression (`a64-mrs`, `x64-in8/16/32`, `x64-rdmsr`, `x64-rdtsc`) stepping `IoEnv`.
// local
func xalAsEmitIsaExpr(x []any, op AlSym, ectx []any, est []any, steps [][]any) []any {
	rOp := func() any {
		if alEq(op, alSym("a64-mrs")) {
			si := xalAsSysregInfo(alStr(nth(1, x)))
			sr := func() any { if (si == nil) { return "" }; return alHead(si) }()
			return []any{alCat("(IoOp.a64Mrs \"", sr, "\")"), est, steps}
		} else if alEq(op, alSym("x64-rdtsc")) {
			return []any{"IoOp.x64Rdtsc", est, steps}
		} else {
			ra := xalAsEmitExpr(nth(1, x), ectx, est, steps)
			av := alAt(ra, 0)
			ops := func() any {
				if alEq(op, alSym("x64-in8")) {
					return alCat("(IoOp.x64In 1 ", av, ")")
				} else if alEq(op, alSym("x64-in16")) {
					return alCat("(IoOp.x64In 2 ", av, ")")
				} else if alEq(op, alSym("x64-in32")) {
					return alCat("(IoOp.x64In 4 ", av, ")")
				} else {
					return alCat("(IoOp.x64Rdmsr ", av, ")")
				}
			}()
			return []any{ops, alAt(ra, 1), alAt(ra, 2)}
		}
	}()
	e1 := alAt(rOp, 1)
	st1 := alAt(rOp, 2)
	ioCur := alGet(alAt(e1, 4), "io")
	rv := xalAsFreshVar("isa", e1)
	nio := xalAsFreshVar("io", alTail(rv))
	e2 := xalAsSetLive(alTail(nio), "io", alHead(nio))
	rhs := alCat("sIsaWord oracle ", alAt(rOp, 0), " ", ioCur)
	step := []any{alSym("let-tuple"), []any{alHead(rv), alHead(nio)}, rhs}
	return []any{alHead(rv), e2, alCons(step, st1)}
}

// Emits RAM/struct/MMIO/atomic load or RMW expressions, threading MutState left-to-right.
// local
func xalAsEmitMemExpr(x []any, op AlSym, ectx []any, est []any, steps [][]any) []any {
	if alEq(op, alSym("len")) {
		return []any{alCat(xalAsSliceCurVar(alStr(nth(1, x)), ectx, est), ".len"), est, steps}
	} else if (alEq(op, alSym("at")) ||
		alEq(op, alSym("at-unchecked")) ||
		alEq(op, alSym("load-u16")) ||
		alEq(op, alSym("load-u32")) ||
		alEq(op, alSym("load-u64"))) {
		w := func() any {
			if (alEq(op, alSym("at")) || alEq(op, alSym("at-unchecked"))) {
				return 1
			} else if alEq(op, alSym("load-u16")) {
				return 2
			} else if alEq(op, alSym("load-u32")) {
				return 4
			} else {
				return 8
			}
		}()
		snm := alStr(nth(1, x))
		ri := xalAsEmitExpr(nth(2, x), ectx, est, steps)
		e1 := alAt(ri, 1)
		svar := xalAsSliceCurVar(snm, ectx, e1)
		rv := xalAsFreshVar("ld", e1)
		ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
		step := []any{
			alSym("opt-val"),
			alHead(rv),
			alCat("Slice.load ", alStr(w), " ", svar, " ", alAt(ri, 0)),
			ms,
		}
		return []any{alHead(rv), alTail(rv), alCons(step, alAt(ri, 2))}
	} else if alEq(op, alSym("field-get")) {
		srec := alGet(alAt(ectx, 1), alStr(nth(1, x)))
		frec := alGet(alAt(srec, 5), alStr(nth(2, x)))
		snm := alStr(nth(3, x))
		ri := xalAsEmitExpr(nth(4, x), ectx, est, steps)
		e1 := alAt(ri, 1)
		svar := xalAsSliceCurVar(snm, ectx, e1)
		rv := xalAsFreshVar("fld", e1)
		ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
		expr := alCat("Slice.fieldLoad ", alStr(alAt(frec, 1)), " ", alStr(alAt(frec, 2)), " ", svar, " ", alAt(ri, 0))
		step := []any{alSym("opt-val"), alHead(rv), expr, ms}
		return []any{alHead(rv), alTail(rv), alCons(step, alAt(ri, 2))}
	} else if (alEq(op, alSym("mmio-load-u8")) ||
		alEq(op, alSym("mmio-load-u16")) ||
		alEq(op, alSym("mmio-load-u32")) ||
		alEq(op, alSym("mmio-load-u64"))) {
		w := func() any {
			if alEq(op, alSym("mmio-load-u8")) {
				return 1
			} else if alEq(op, alSym("mmio-load-u16")) {
				return 2
			} else if alEq(op, alSym("mmio-load-u32")) {
				return 4
			} else {
				return 8
			}
		}()
		snm := alStr(nth(1, x))
		ri := xalAsEmitExpr(nth(2, x), ectx, est, steps)
		e1 := alAt(ri, 1)
		svar := xalAsSliceCurVar(snm, ectx, e1)
		ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
		rv := xalAsFreshVar("mv", e1)
		if alEqual(alAt(ectx, 3), "trace") {
			nio := xalAsFreshVar("io", alTail(rv))
			ioCur := alGet(alAt(e1, 4), "io")
			expr := alCat("Slice.mmioLoad ", alStr(w), " oracle ", svar, " ", alAt(ri, 0), " ", ioCur)
			e2 := xalAsSetLive(alTail(nio), "io", alHead(nio))
			step := []any{alSym("opt-pair"), alHead(rv), alHead(nio), expr, ms}
			return []any{alHead(rv), e2, alCons(step, alAt(ri, 2))}
		} else {
			step := []any{
				alSym("opt-val"),
				alHead(rv),
				alCat("Slice.mmioLoadRam ", alStr(w), " ", svar, " ", alAt(ri, 0)),
				ms,
			}
			return []any{alHead(rv), alTail(rv), alCons(step, alAt(ri, 2))}
		}
	} else if alEq(op, alSym("atomic-load-acq-u64")) {
		snm := alStr(nth(1, x))
		ri := xalAsEmitExpr(nth(2, x), ectx, est, steps)
		e1 := alAt(ri, 1)
		svar := xalAsSliceCurVar(snm, ectx, e1)
		rv := xalAsFreshVar("al", e1)
		ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
		step := []any{alSym("opt-val"), alHead(rv), alCat("Slice.atomicLoadAcq ", svar, " ", alAt(ri, 0)), ms}
		return []any{alHead(rv), alTail(rv), alCons(step, alAt(ri, 2))}
	} else if alEq(op, alSym("atomic-xadd-u64!")) {
		snm := alStr(nth(1, x))
		ri := xalAsEmitExpr(nth(2, x), ectx, est, steps)
		rd := xalAsEmitExpr(nth(3, x), ectx, alAt(ri, 1), alAt(ri, 2))
		e1 := alAt(rd, 1)
		svar := xalAsSliceCurVar(snm, ectx, e1)
		ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
		rv := xalAsFreshVar("ax", e1)
		ns := xalAsFreshVar(xalAsVarBase(snm), alTail(rv))
		e2 := xalAsSetLive(alTail(ns), snm, alHead(ns))
		step := []any{
			alSym("opt-pair"),
			alHead(rv),
			alHead(ns),
			alCat("Slice.atomicXadd ", svar, " ", alAt(ri, 0), " ", alAt(rd, 0)),
			ms,
		}
		return []any{alHead(rv), e2, alCons(step, alAt(rd, 2))}
	} else {
		snm := alStr(nth(1, x))
		ri := xalAsEmitExpr(nth(2, x), ectx, est, steps)
		re := xalAsEmitExpr(nth(3, x), ectx, alAt(ri, 1), alAt(ri, 2))
		rd := xalAsEmitExpr(nth(4, x), ectx, alAt(re, 1), alAt(re, 2))
		e1 := alAt(rd, 1)
		svar := xalAsSliceCurVar(snm, ectx, e1)
		ms := xalAsPackMs(alAt(ectx, 5), alAt(e1, 4))
		rv := xalAsFreshVar("ac", e1)
		ns := xalAsFreshVar(xalAsVarBase(snm), alTail(rv))
		e2 := xalAsSetLive(alTail(ns), snm, alHead(ns))
		expr := alCat("Slice.atomicCas ", svar, " ", alAt(ri, 0), " ", alAt(re, 0), " ", alAt(rd, 0))
		step := []any{alSym("opt-pair"), alHead(rv), alHead(ns), expr, ms}
		return []any{alHead(rv), e2, alCons(step, alAt(rd, 2))}
	}
}

// Emits any Typed Alien-S expression left-to-right, returning `(vec val-str est' steps-rev)`.
func xalAsEmitExpr(x any, ectx []any, est []any, steps [][]any) []any {
	if numberp(x) {
		return []any{xalAsEmitLit(x), est, steps}
	} else if symbolp(x) {
		lid := alGet(alAt(est, 2), alStr(x))
		return []any{alGet(alAt(est, 3), lid), est, steps}
	} else {
		op := alHead(x)
		if (alEq(op, alSym("and")) || alEq(op, alSym("or"))) {
			if alTruthy(xalAsExprPureP(x)) {
				return []any{xalAsEmitPureLogic(op, alTail(x), ectx, est), est, steps}
			} else {
				sr := xalAsEmitLogicSres(op, alTail(x), ectx, est)
				rv := xalAsFreshVar("b", alTail(sr))
				fs := xalAsFreshSlots(alAt(ectx, 5), alAt(alTail(rv), 4), alTail(rv), nil)
				e2 := xalAsReplaceLive(alAt(fs, 2), alAt(fs, 1))
				step := []any{alSym("sres-sub"), alHead(rv), alAt(fs, 0), alCat("(", alHead(sr), ")")}
				return []any{alHead(rv), e2, alCons(step, steps)}
			}
		} else if alEq(op, alSym("not")) {
			r := xalAsEmitExpr(nth(1, x), ectx, est, steps)
			return []any{alCat("(!(", alAt(r, 0), "))"), alAt(r, 1), alAt(r, 2)}
		} else if alEq(op, alSym("if")) {
			if alTruthy(xalAsExprPureP(x)) {
				rc := xalAsEmitExpr(nth(1, x), ectx, est, nil)
				ra := xalAsEmitExpr(nth(2, x), ectx, est, nil)
				rb := xalAsEmitExpr(nth(3, x), ectx, est, nil)
				return []any{alCat("(if ", alAt(rc, 0), " then ", alAt(ra, 0), " else ", alAt(rb, 0), ")"), est, steps}
			} else {
				sr := xalAsEmitIfExprSres(nth(1, x), nth(2, x), nth(3, x), ectx, est)
				rv := xalAsFreshVar("iv", alTail(sr))
				fs := xalAsFreshSlots(alAt(ectx, 5), alAt(alTail(rv), 4), alTail(rv), nil)
				e2 := xalAsReplaceLive(alAt(fs, 2), alAt(fs, 1))
				step := []any{alSym("sres-sub"), alHead(rv), alAt(fs, 0), alCat("(", alHead(sr), ")")}
				return []any{alHead(rv), e2, alCons(step, steps)}
			}
		} else if (alEq(op, alSym("+")) ||
			alEq(op, alSym("-")) ||
			alEq(op, alSym("*")) ||
			alEq(op, alSym("umulh")) ||
			alEq(op, alSym("mulh")) ||
			alEq(op, alSym("bit-and")) ||
			alEq(op, alSym("bit-or")) ||
			alEq(op, alSym("bit-xor")) ||
			alEq(op, alSym("shl")) ||
			alEq(op, alSym("shr")) ||
			alEq(op, alSym("sar")) ||
			alEq(op, alSym("=")) ||
			alEq(op, alSym("!=")) ||
			alEq(op, alSym("<")) ||
			alEq(op, alSym("<=")) ||
			alEq(op, alSym(">")) ||
			alEq(op, alSym(">=")) ||
			alEq(op, alSym("u<")) ||
			alEq(op, alSym("u<=")) ||
			alEq(op, alSym("u>")) ||
			alEq(op, alSym("u>="))) {
			r1 := xalAsEmitExpr(nth(1, x), ectx, est, steps)
			r2 := xalAsEmitExpr(nth(2, x), ectx, alAt(r1, 1), alAt(r1, 2))
			return []any{xalAsFmtBinop(op, alAt(r1, 0), alAt(r2, 0)), alAt(r2, 1), alAt(r2, 2)}
		} else if (alEq(op, alSym("ctz")) ||
			alEq(op, alSym("clz")) ||
			alEq(op, alSym("popcnt")) ||
			alEq(op, alSym("popcnt-swar")) ||
			alEq(op, alSym("bswap64")) ||
			alEq(op, alSym("neg")) ||
			alEq(op, alSym("bit-not"))) {
			r1 := xalAsEmitExpr(nth(1, x), ectx, est, steps)
			return []any{xalAsFmtUnop(op, alAt(r1, 0)), alAt(r1, 1), alAt(r1, 2)}
		} else if alEq(op, alSym("sizeof")) {
			return []any{xalAsEmitLit(alAt(alGet(alAt(ectx, 1), alStr(nth(1, x))), 1)), est, steps}
		} else if alEq(op, alSym("offsetof")) {
			srec := alGet(alAt(ectx, 1), alStr(nth(1, x)))
			frec := alGet(alAt(srec, 5), alStr(nth(2, x)))
			return []any{xalAsEmitLit(alAt(frec, 1)), est, steps}
		} else if alEq(op, alSym("call-leaf")) {
			return xalAsEmitCallLeaf(x, ectx, est, steps)
		} else if (!(xalAsIsaInfo(op) == nil)) {
			return xalAsEmitIsaExpr(x, op, ectx, est, steps)
		} else {
			return xalAsEmitMemExpr(x, op, ectx, est, steps)
		}
	}
}

