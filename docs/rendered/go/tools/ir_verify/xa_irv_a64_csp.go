// [Alien pure view (go) | 265 fns, 0 structs | 0 effectful]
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
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case int:
		return int64(v)
	case float64:
		return int64(v)
	case string:
		var n int64
		neg := false
		i := 0
		if i < len(v) && v[i] == '-' { neg = true; i++ }
		for ; i < len(v) && v[i] >= '0' && v[i] <= '9'; i++ { n = n*10 + int64(v[i]-'0') }
		if neg { return -n }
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
func alMapFold[A any, K comparable, V any](fn func(A, K, V) A, init A, m map[K]V) A {
	acc := init
	for k, v := range m {
		acc = fn(acc, k, v)
	}
	return acc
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
func alValues(xs ...any) []any { return xs }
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

// Symbol or string name of evidence head `x` ("" for anything else).
// local
func xavA64CspHead(x any) string {
	if pairp(x) {
		h := alHead(x)
		if (symbolp(h) || stringp(h)) {
			return alStr(h)
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// Name of an atom (symbol or string), else "".
// local
func xavA64CspAtom(x any) string {
	if (symbolp(x) || stringp(x)) {
		return alStr(x)
	} else {
		return ""
	}
}

// The unique `(csp-v1 ...)` section of evidence sections `secs`, or a diagnostic string (unknown or duplicate section).
// local
func xavA64CspFindSec(secs any, found any) any {
	if (secs == nil) {
		if (found == nil) {
			return "evidence lacks its (csp-v1 ...) section"
		} else {
			return found
		}
	} else if (!pairp(secs)) {
		return "malformed evidence section list"
	} else if alEqual(xavA64CspHead(alHead(secs)), "csp-v1") {
		if (found == nil) {
			return xavA64CspFindSec(alTail(secs), alHead(secs))
		} else {
			return "duplicate (csp-v1 ...) evidence section"
		}
	} else if alTruthy(func() any {
		h := xavA64CspHead(alHead(secs))
		return (alEqual(h, "tier2-v1") || alEqual(h, "air-fn") || alEqual(h, "rodata"))
	}()) {
		return xavA64CspFindSec(alTail(secs), found)
	} else {
		return alCat("unknown evidence section: ", xavA64CspHead(alHead(secs)))
	}
}

// Canonical path name of an imap / def / origin path form: "main", "fast", "slow", "rt-cold", "dup" (`(dup K)`, the
// K-th duplicate of an instruction's hot code a pass copied, K >= 1) or "pro" (`(pro)`, a shrink-wrapped frame push
// between a prefix and the body), else "".
// local
func xavA64CspPath(p any) string {
	s := func() any { if pairp(p) { return xavA64CspHead(p) }; return xavA64CspAtom(p) }()
	if (pairp(p) && alEqual(s, "rt-cold") && (xavListLen(p) == 2) && alTruthy(fixnump(nth(1, p)))) {
		return "rt-cold"
	} else if (pairp(p) &&
		alEqual(s, "dup") &&
		(xavListLen(p) == 2) &&
		alTruthy(fixnump(nth(1, p))) &&
		(nth(1, p) >= 1)) {
		return "dup"
	} else if (pairp(p) && alEqual(s, "pro") && (alTail(p) == nil)) {
		return "pro"
	} else if pairp(p) {
		return ""
	} else if (alEqual(s, "main") || alEqual(s, "fast") || alEqual(s, "slow")) {
		return s
	} else {
		return ""
	}
}

// True for a fixnum list of length `k`.
// local
func xavA64CspFxListP(xs any, k int64) bool {
	if (k == 0) {
		return (xs == nil)
	} else if (!pairp(xs)) {
		return nil
	} else if (!alTruthy(fixnump(alHead(xs)))) {
		return nil
	} else {
		return xavA64CspFxListP(alTail(xs), alWrap((k - 1)))
	}
}

// Diagnostic for a malformed `(BLK IDX PATH START END)` imap entry list, or nil.
// local
func xavA64CspImapShapeErr(es any) *string {
	if (es == nil) {
		return nil
	} else if (!pairp(es)) {
		return "malformed (imap ...) section"
	} else if alTruthy(func() any {
		e := alHead(es)
		return (!(pairp(e) &&
			(xavListLen(e) == 5) &&
			alTruthy(fixnump(nth(0, e))) &&
			alTruthy(fixnump(nth(1, e))) &&
			(!(alEqual(xavA64CspPath(nth(2, e)), ""))) &&
			alTruthy(fixnump(nth(3, e))) &&
			alTruthy(fixnump(nth(4, e)))))
	}()) {
		return alCat("malformed imap range: ", alStr(alHead(es)))
	} else {
		return xavA64CspImapShapeErr(alTail(es))
	}
}

// True when `as` is a non-empty list of `(PATH MACH-IDX RES-POS)` anchors.
// local
func xavA64CspAnchorsP(as any) bool {
	return (pairp(as) &&
		alTruthy(xavListFold(
			func(ok bool, a any) bool {
				return (alTruthy(ok) &&
					pairp(a) &&
					(((xavListLen(a) == 3) && (!(alEqual(xavA64CspPath(nth(0, a)), "")))) ||
						((xavListLen(a) == 4) && alTruthy(xavA64CspDupAnchorP(a)) && stringp(nth(3, a)))) &&
					alTruthy(fixnump(nth(1, a))) &&
					alTruthy(fixnump(nth(2, a))))
			},
			true,
			as,
		)))
}

// True for a duplicate-range anchor `(dup J POS LOC)` (the value computed again by a copy of its position's code, in
// register LOC of its own).
// local
func xavA64CspDupAnchorP(a any) bool {
	return (pairp(a) && (xavListLen(a) == 4) && alEqual(xavA64CspAtom(nth(0, a)), "dup"))
}

// Location of anchor `a` of a def record of location `loc`: its own for a duplicate-range anchor.
// local
func xavA64CspAnchorLoc(a []any, loc string) string {
	if alTruthy(xavA64CspDupAnchorP(a)) {
		return nth(3, a)
	} else {
		return loc
	}
}

// Diagnostic for a malformed `(VID ((PATH J RES) | (dup J RES LOC) ...) LOC)` def list, or nil.
// local
func xavA64CspDefShapeErr(ds any) *string {
	if (ds == nil) {
		return nil
	} else if (!pairp(ds)) {
		return "malformed (def ...) section"
	} else if alTruthy(func() any {
		d := alHead(ds)
		return (!(pairp(d) &&
			(xavListLen(d) == 3) &&
			stringp(nth(0, d)) &&
			alTruthy(xavA64CspAnchorsP(nth(1, d))) &&
			stringp(nth(2, d))))
	}()) {
		return alCat("malformed def record: ", alStr(alHead(ds)))
	} else {
		return xavA64CspDefShapeErr(alTail(ds))
	}
}

// Diagnostic for a malformed `(IDX ORIGIN SP)` call record list, or nil.
// local
func xavA64CspCallsShapeErr(recs any) *string {
	if (recs == nil) {
		return nil
	} else if (!pairp(recs)) {
		return "malformed (calls ...) section"
	} else if alTruthy(func() any {
		r := alHead(recs)
		return (!(pairp(r) &&
			(xavListLen(r) == 3) &&
			alTruthy(fixnump(nth(0, r))) &&
			pairp(nth(1, r)) &&
			alTruthy(fixnump(nth(2, r)))))
	}()) {
		return alCat("malformed call record: ", alStr(alHead(recs)))
	} else {
		return xavA64CspCallsShapeErr(alTail(recs))
	}
}

// Diagnostic for a malformed `(site IDX (plan (REG CLASS OFF) ...))` record list, or nil (an empty plan is legal: a
// converted call with nothing live in caller-saved registers).
// local
func xavA64CspSitesShapeErr(sites any) *string {
	if (sites == nil) {
		return nil
	} else if (!pairp(sites)) {
		return "malformed site list"
	} else if alTruthy(func() any {
		s := alHead(sites)
		return (!(alEqual(xavA64CspHead(s), "site") &&
			(xavListLen(s) == 3) &&
			alTruthy(fixnump(nth(1, s))) &&
			alEqual(xavA64CspHead(nth(2, s)), "plan") &&
			alTruthy(xavA64CspPlanShapeP(alTail(nth(2, s))))))
	}()) {
		return alCat("malformed site record: ", alStr(alHead(sites)))
	} else {
		return xavA64CspSitesShapeErr(alTail(sites))
	}
}

// True when every plan entry is `("xN"|"dN" val|raw|fp OFF)`.
// local
func xavA64CspPlanShapeP(ents any) bool {
	if (ents == nil) {
		return true
	} else if (!pairp(ents)) {
		return nil
	} else if alTruthy(func() any {
		e := alHead(ents)
		return alAnd(
			pairp(e),
			func() any {
				return alAnd(
					(xavListLen(e) == 3),
					func() any {
						return alAnd(
							stringp(nth(0, e)),
							func() any {
								return alAnd(
									fixnump(nth(2, e)),
									func() any {
										return func() any {
											c := xavA64CspAtom(nth(1, e))
											return (alEqual(c, "val") || alEqual(c, "raw") || alEqual(c, "fp"))
										}()
									},
								)
							},
						)
					},
				)
			},
		)
	}()) {
		return xavA64CspPlanShapeP(alTail(ents))
	} else {
		return nil
	}
}

// `xs` without its first `k` elements.
// local
func xavA64CspDrop(xs any, k int64) any {
	if ((k <= 0) || (!pairp(xs))) {
		return xs
	} else {
		return xavA64CspDrop(alTail(xs), alWrap((k - 1)))
	}
}

// True for an instruction that ends a straight-line run: a label, branch, call, return or trap.
// local
func xavA64CspCutP(ins []any) bool {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("bl"), alSym("blr"), alSym("brk"):
		return true
	default:
		return nil
	}
}

// True for a branch or return that ends a machine basic block (calls do not).
// local
func xavA64CspBrP(ins []any) bool {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("brk"):
		return true
	default:
		return nil
	}
}

// True for an unconditional transfer (no fallthrough successor).
// local
func xavA64CspUncondP(ins []any) bool {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("b"), alSym("b-far"), alSym("ret"), alSym("br"), alSym("brk"):
		return true
	default:
		return nil
	}
}

// Branch target label of `ins` (the last label-like operand of a branch), or nil.
// local
func xavA64CspBrTgt(ins []any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("b"), alSym("b-far"):
		return xavI1(ins)
	case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"):
		return xavI2(ins)
	case alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
		return xavI3(ins)
	default:
		return nil
	}
}

// Verifier noreturn routine set (`bl` of one is followed by `brk #0`): every `rt_err_*`, the bounds, divide, stack,
// fuel, capability and out-of-memory traps.
func xavA64CspNoreturnP(lbl any) bool {
	return (stringp(lbl) &&
		(alTruthy(xavStrStartsWithP(lbl, "rt_err_")) ||
			alEqual(lbl, "rt_prim_oob") ||
			alEqual(lbl, "rt_prim_oob_val") ||
			alEqual(lbl, "rt_div_zero") ||
			alEqual(lbl, "rt_sb_stack_err") ||
			alEqual(lbl, "rt_sandbox_fuel_err") ||
			alEqual(lbl, "rt_sb_cap_err") ||
			alEqual(lbl, "rt_gc_oom") ||
			alEqual(lbl, "rt_fatal_str")))
}

// GPR read mask of `ins`: value sources plus the base (and index) register of every memory access.
// local
func xavA64CspGprReads(ins []any) int64 {
	base := func() any {
		__xar_case_k := alHead(ins)
		switch __xar_case_k {
		case alSym("ldur-x"), alSym("ldr-x"), alSym("ldur-w"), alSym("ldr-w"), alSym("ldur-h"), alSym("ldr-h"), alSym("ldur-b"), alSym("ldr-b"), alSym("ldursw-x"), alSym("ldrsw-x"), alSym("ldursh-x"), alSym("ldrsh-x"), alSym("ldursb-x"), alSym("ldrsb-x"), alSym("ldur-d"), alSym("ldr-d"), alSym("ldur-s"), alSym("ldr-s"), alSym("ldur-q"), alSym("ldr-q"), alSym("stur-x"), alSym("str-x"), alSym("stur-w"), alSym("str-w"), alSym("stur-h"), alSym("str-h"), alSym("stur-b"), alSym("str-b"), alSym("stur-d"), alSym("str-d"), alSym("stur-s"), alSym("str-s"), alSym("stur-q"), alSym("str-q"), alSym("ldr-rx"), alSym("ldr-rd"), alSym("str-rx"), alSym("str-rd"), alSym("ldar-x"), alSym("ldar-w"), alSym("ldaxr-x"), alSym("ldaxr-w"):
			return xavI2(ins)
		case alSym("ldp-off"), alSym("ldp-d-off"), alSym("ldp-q-off"), alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"), alSym("ldp-post"), alSym("stp-pre"):
			return xavI3(ins)
		default:
			return -1
		}
	}()
	dyn := xavA64DynIndex(ins)
	return ((xavA64GprValReadMask(ins) | func() any { if (alTruthy(fixnump(base)) && (base >= 0) && (base < 31)) { return xavBit(base) }; return 0 }()) | func() any { if (alTruthy(fixnump(dyn)) && (dyn >= 0) && (dyn < 31) && (!(alEqual(dyn, base)))) { return xavBit(dyn) }; return 0 }())
}

// FP/SIMD read mask of `ins`: compute sources plus the stored registers of FP and Q stores.
// local
func xavA64CspFpReads(ins []any) int64 {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("stur-d"), alSym("str-d"), alSym("stur-s"), alSym("str-s"), alSym("stur-q"), alSym("str-q"), alSym("str-rd"):
		return xavA64Vbit(xavI1(ins))
	case alSym("stp-d-off"), alSym("stp-q-off"):
		return (xavA64Vbit(xavI1(ins)) | xavA64Vbit(xavI2(ins)))
	default:
		return xavA64FpSrcMask(ins)
	}
}

// `(base . (lo . hi))` of a store to `[base + off]` (single, pair, partial or FP), or nil.
// local
func xavA64CspStoreSpan(ins []any) any {
	isSt, base, lo, hi := xavA64StoreSpan(ins)
	if (alTruthy(isSt) && (!(alEq(alHead(ins), alSym("stp-pre"))))) {
		return alCons(base, alCons(lo, hi))
	} else {
		return nil
	}
}

// `(base . (lo . width))` of an immediate-offset load (single or pair), or nil.
// local
func xavA64CspLoadSpan(ins []any) any {
	op := alHead(ins)
	w := xavA64LoadWidth(op)
	pairP := member(op, []any{alSym("ldp-off"), alSym("ldp-d-off"), alSym("ldp-q-off")})
	if ((w == 0) || alEq(op, alSym("ldp-post")) || (xavA64DynIndex(ins) >= 0)) {
		return nil
	} else {
		return alCons(func() any { if alTruthy(pairP) { return xavI3(ins) }; return xavI2(ins) }(), alCons(xavA64LoadOff(ins), w))
	}
}

// True when op stores a full 8-byte X register word (single or pair).
// local
func xavA64CspXstoreP(op any) bool {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("stur-x"), alSym("str-x"), alSym("stp-off"):
		return true
	default:
		return nil
	}
}

// Constant held by GPR `r` at index `k` from a `movz`/`movk` chain in v[i, k), or -1 when unknown (xzr counts as 0).
// local
func xavA64CspConst(v []any, i int64, k int64, r int64, acc int64) int64 {
	if (r == 31) {
		return 0
	} else if (i >= k) {
		return acc
	} else {
		ins := alAt(v, i)
		return xavA64CspConst(
			v,
			alWrap((i + 1)),
			k,
			r,
			func() any {
				if (alEq(alHead(ins), alSym("movz")) && alEqual(xavI1(ins), r)) {
					return alWrap(alShl(xavI2(ins), alWrap((16 * xavI3(ins)))))
				} else if (alEq(alHead(ins), alSym("movk")) && alEqual(xavI1(ins), r) && (acc >= 0)) {
					return (alWrap((acc - (acc & alWrap(alShl(65535, alWrap((16 * xavI3(ins)))))))) | alWrap(alShl(xavI2(ins), alWrap((16 * xavI3(ins))))))
				} else if (!((xavA64GprWriteMask(ins) & xavBit(r)) == 0)) {
					return -1
				} else {
					return acc
				}
			}(),
		)
	}
}

// First index of the frame push `(stp-pre 29 30 31 -2)` in v[i, n), or -1.
// local
func xavA64CspPush(v []any, i int64, n int64) int64 {
	if (i >= n) {
		return -1
	} else if alEqual(alAt(v, i), []any{alSym("stp-pre"), 29, 30, 31, -2}) {
		return i
	} else {
		return xavA64CspPush(v, alWrap((i + 1)), n)
	}
}

// Association lookup of `k` in alist `xs`, or nil.
// local
func xavA64CspAlist(k any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(alHead(xs)), k) {
		return alHead(xs)
	} else {
		return xavA64CspAlist(k, alTail(xs))
	}
}

// `xb` without register `r` when the write mask `wm` (-1: unconditionally) covers it.
// local
func xavA64CspXbDrop(r int64, xb any, wm int64) any {
	if ((wm & xavBit(r)) == 0) {
		return xb
	} else {
		return xavListFold(
			func(acc any, e any) any {
				if alEqual(alHead(e), r) {
					return acc
				} else {
					return append(acc, []any{e})
				}
			},
			nil,
			xb,
		)
	}
}

// Straight-line x29-relative address registers `xb` (`(reg . off)`, `off` nil when x29-derived with an unknown
// offset) after `ins`, over every GPR: moves, `add`/`sub` immediates (`i12` forms shifted by 12) and register adds of
// a known `movz` constant (`kb`: constant registers) keep exact offsets; any other write of an x29-derived source makes
// the destination unknown; other writes drop the register.
// local
func xavA64CspXbStep(ins []any, xb any, kb any) any {
	op := alHead(ins)
	wm := xavA64GprWriteMask(ins)
	d := xavI1(ins)
	src := xavA64GprValReadMask(ins)
	b2 := xavA64CspFb(xavI2(ins), xb)
	b3 := xavA64CspFb(xavI3(ins), xb)
	subP := member(op, []any{alSym("sub-i"), alSym("sub-i12"), alSym("sub-r")})
	off := func() any {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("mov-rr"):
			return b2
		case alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"):
			if alTruthy(fixnump(b2)) {
				k := func() any { if alTruthy(member(op, []any{alSym("add-i12"), alSym("sub-i12")})) { return alWrap((xavI3(ins) * 4096)) }; return xavI3(ins) }()
				if alTruthy(subP) {
					return alWrap((b2 - k))
				} else {
					return alWrap((b2 + k))
				}
			} else {
				return b2
			}
		case alSym("add-r"), alSym("sub-r"):
			c3 := xavA64CspAlist(xavI3(ins), kb)
			if (alTruthy(fixnump(b2)) && pairp(c3)) {
				if alTruthy(subP) {
					return alWrap((b2 - alTail(c3)))
				} else {
					return alWrap((b2 + alTail(c3)))
				}
			} else if ((!(b2 == nil)) || (!(b3 == nil))) {
				return alSym("unk")
			} else {
				return nil
			}
		default:
			if alTruthy(xavA64CspAnyFbP(src, xb)) {
				return alSym("unk")
			} else {
				return nil
			}
		}
	}()
	if (alEq(op, alSym("bl")) || alEq(op, alSym("blr"))) {
		return xavA64CspXbDropMask(xb, wm)
	} else if ((wm == 0) || (!alTruthy(fixnump(d))) || (d >= 31)) {
		return xb
	} else if (off == nil) {
		return xavA64CspXbDrop(d, xb, -1)
	} else {
		return alCons(alCons(d, func() any { if alEq(off, alSym("unk")) { return nil }; return off }()), xavA64CspXbDrop(d, xb, -1))
	}
}

// x29 offset of address register `r` under `xb`: 0 for x29 itself, the recorded offset, `unk` for an x29-derived
// register of unknown offset, else nil.
// local
func xavA64CspFb(r any, xb any) any {
	if alEqual(r, 29) {
		return 0
	} else if (!alTruthy(fixnump(r))) {
		return nil
	} else if pairp(xavA64CspAlist(r, xb)) {
		o := alTail(xavA64CspAlist(r, xb))
		if (o == nil) {
			return alSym("unk")
		} else {
			return o
		}
	} else {
		return nil
	}
}

// True when a register of read mask `m` is x29 or x29-derived under `xb`.
// local
func xavA64CspAnyFbP(m int64, xb any) bool {
	return ((!((m & xavBit(29)) == 0)) ||
		alTruthy(xavListFold(
			func(acc bool, e any) bool {
				return (alTruthy(acc) || (!((m & xavBit(alHead(e))) == 0)))
			},
			nil,
			xb,
		)))
}

// `xb` without the registers of write mask `wm`.
// local
func xavA64CspXbDropMask(xb any, wm int64) any {
	return xavListFold(
		func(acc any, e any) any {
			if ((wm & xavBit(alHead(e))) == 0) {
				return append(acc, []any{e})
			} else {
				return acc
			}
		},
		nil,
		xb,
	)
}

// Constant registers `kb` (`(reg . value)`) after `ins`: `movz` defines, `movk` updates, any other write drops.
// local
func xavA64CspKbStep(ins []any, kb any) any {
	op := alHead(ins)
	d := xavI1(ins)
	wm := xavA64GprWriteMask(ins)
	old := func() any { if alTruthy(fixnump(d)) { return xavA64CspAlist(d, kb) }; return nil }()
	kb1 := xavA64CspXbDropMask(kb, wm)
	if alEq(op, alSym("movz")) {
		return alCons(alCons(d, alWrap(alShl(xavI2(ins), alWrap((16 * xavI3(ins)))))), kb1)
	} else if (alEq(op, alSym("movk")) && pairp(old)) {
		acc := alTail(old)
		return alCons(alCons(d, (alWrap((acc - (acc & alWrap(alShl(65535, alWrap((16 * xavI3(ins)))))))) | alWrap(alShl(xavI2(ins), alWrap((16 * xavI3(ins))))))), kb1)
	} else {
		return kb1
	}
}

// `(lo . hi)` x29-relative byte span of store `ins` under the address registers `xb`, `unk` for a store through an
// x29-derived register of unknown offset, or nil for a non-frame store.
// local
func xavA64CspFspan(ins []any, xb any) any {
	sp := xavA64CspStoreSpan(ins)
	adj := func() any { if pairp(sp) { return xavA64CspFb(alHead(sp), xb) }; return nil }()
	if (adj == nil) {
		return nil
	} else if alEq(adj, alSym("unk")) {
		return alSym("unk")
	} else {
		return alCons(alWrap((adj + alHead(alTail(sp)))), alWrap((adj + alTail(alTail(sp)))))
	}
}

// True when vector register `r` holds a nil vector at `j`: its last write in v(p, j] is `v-dup-gpr` of a GPR holding 7.
// local
func xavA64CspVnilP(v []any, p int64, j int64, r any) bool {
	if (j <= p) {
		return nil
	} else if (!((xavA64FpDestMask(alAt(v, j)) & xavA64Vbit(r)) == 0)) {
		ins := alAt(v, j)
		return (alEq(alHead(ins), alSym("v-dup-gpr")) &&
			(xavA64CspConst(v, alWrap((p + 1)), j, xavI3(ins), -1) == 7))
	} else {
		return xavA64CspVnilP(v, p, alWrap((j - 1)), r)
	}
}

// True when GPR `r` may source the prologue word at x29 offset `woff` (nil when unknown) at index `i` (push at `p`):
// `xzr`, a callee-saved GPR `x19..x25`, or `x16`/`x17` holding nil (7), or any known constant for the header word.
// The GC footprint words are restricted further by xav-a64-csp-pro-store-err.
// local
func xavA64CspProSrcOk(v []any, p int64, i int64, r any, woff any) bool {
	if (!alTruthy(fixnump(r))) {
		return nil
	} else if ((r == 31) || ((r >= 19) && (r <= 25))) {
		return true
	} else if ((r == 16) || (r == 17)) {
		c := xavA64CspConst(v, alWrap((p + 1)), i, r, -1)
		if alEqual(woff, -8) {
			return (c >= 0)
		} else {
			return (c == 7)
		}
	} else {
		return nil
	}
}

// True for the instruction at `i` of the frame-setup sequence after the push at `p` (`xb`: x29-derived address
// registers): frame pointer and stack adjustments, `x16`/`x17` constants and frame addresses, the nil vector, stores of
// prologue sources (xav-a64-csp-pro-src-ok, `d8..d15`, nil vectors) and the uncounted `stp Rt, xzr, [x29, #-16]` raw
// save with its zero count. The first other instruction ends it.
func xavA64CspProP(v []any, p int64, i int64, xb any) bool {
	ins := alAt(v, i)
	op := alHead(ins)
	fs := xavA64CspFspan(ins, xb)
	w0 := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
	w1 := func() any { if pairp(fs) { return alWrap((alHead(fs) + 8)) }; return nil }()
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("mov-rr"):
		return alEqual(ins, []any{alSym("mov-rr"), 29, 31})
	case alSym("sub-i"), alSym("sub-i12"):
		return ((alEqual(xavI1(ins), 31) && alEqual(xavI2(ins), 31)) ||
			((alEqual(xavI1(ins), 16) || alEqual(xavI1(ins), 17)) && alEqual(xavI2(ins), 29)))
	case alSym("add-i"):
		return ((alEqual(xavI1(ins), 16) || alEqual(xavI1(ins), 17)) && alEqual(xavI2(ins), 29))
	case alSym("sub-ext"):
		return (alEqual(xavI1(ins), 31) && alEqual(xavI2(ins), 31))
	case alSym("movz"), alSym("movk"):
		return (alEqual(xavI1(ins), 16) || alEqual(xavI1(ins), 17))
	case alSym("v-dup-gpr"):
		return (alEqual(xavI3(ins), 16) || alEqual(xavI3(ins), 17))
	case alSym("stur-x"), alSym("str-x"):
		return (pairp(fs) && alTruthy(xavA64CspProSrcOk(v, p, i, xavI1(ins), w0)))
	case alSym("stp-off"):
		return (pairp(fs) &&
			((alEqual(xavI2(ins), 31) && alEqual(xavI3(ins), 29) && alEqual(xavI4(ins), -2)) ||
				(alTruthy(xavA64CspProSrcOk(v, p, i, xavI1(ins), w0)) &&
					alTruthy(xavA64CspProSrcOk(v, p, i, xavI2(ins), w1)))))
	case alSym("stur-d"), alSym("str-d"):
		return (pairp(fs) && alTruthy(fixnump(xavI1(ins))) && (xavI1(ins) >= 8) && (xavI1(ins) <= 15))
	case alSym("stp-d-off"):
		return (pairp(fs) &&
			alTruthy(fixnump(xavI1(ins))) &&
			(xavI1(ins) >= 8) &&
			(xavI1(ins) <= 15) &&
			alTruthy(fixnump(xavI2(ins))) &&
			(xavI2(ins) >= 8) &&
			(xavI2(ins) <= 15))
	case alSym("stur-q"), alSym("str-q"):
		return (pairp(fs) && alTruthy(xavA64CspVnilP(v, p, alWrap((i - 1)), xavI1(ins))))
	case alSym("stp-q-off"):
		return (pairp(fs) &&
			alTruthy(xavA64CspVnilP(v, p, alWrap((i - 1)), xavI1(ins))) &&
			alTruthy(xavA64CspVnilP(v, p, alWrap((i - 1)), xavI2(ins))))
	default:
		return nil
	}
}

// First index at or after `i` outside the prologue region of the push at `p`, or n.
func xavA64CspProEnd(v []any, p int64, i int64, n int64, xb any) int64 {
	if (i >= n) {
		return n
	} else if alTruthy(xavA64CspProP(v, p, i, xb)) {
		return xavA64CspProEnd(v, p, alWrap((i + 1)), n, xavA64CspXbStep(alAt(v, i), xb, nil))
	} else {
		return i
	}
}

// Index of the count-header store (span covering `[x29 - 8, x29)`) in the region v[i, e), or -1.
// local
func xavA64CspHdr(v []any, i int64, e int64, xb any) int64 {
	if (i >= e) {
		return -1
	} else {
		fs := xavA64CspFspan(alAt(v, i), xb)
		if (pairp(fs) && (alHead(fs) < 0) && (alTail(fs) > -8)) {
			return i
		} else {
			return xavA64CspHdr(v, alWrap((i + 1)), e, xavA64CspXbStep(alAt(v, i), xb, nil))
		}
	}
}

// Last index in the region v[i, e) of a store overlapping `[x29 - 8*(N+1), x29)`, at least `last`.
// local
func xavA64CspLastFpStore(v []any, i int64, e int64, nn int64, last int64, xb any) int64 {
	if (i >= e) {
		return last
	} else {
		fs := xavA64CspFspan(alAt(v, i), xb)
		return xavA64CspLastFpStore(
			v,
			alWrap((i + 1)),
			e,
			nn,
			func() any { if (pairp(fs) && (alHead(fs) < 0) && (alTail(fs) > alWrap((-8 * alWrap((nn + 1)))))) { return i }; return last }(),
			xavA64CspXbStep(alAt(v, i), xb, nil),
		)
	}
}

// Slot count written by the header store `h` of the region of the push at `p`: the constant of `Rt2` of
// `stp Rt1, Rt2, [x29, #-16]` or of `Rt` of `stur Rt, [x29, #-8]`; 0 for any other shape.
// local
func xavA64CspHdrCount(v []any, p int64, h int64) int64 {
	ins := alAt(v, h)
	if (alEq(alHead(ins), alSym("stp-off")) && alEqual(xavI3(ins), 29) && alEqual(xavI4(ins), -2)) {
		return xavA64CspConst(v, alWrap((p + 1)), h, xavI2(ins), -1)
	} else if (alEq(alHead(ins), alSym("stur-x")) && alEqual(xavI2(ins), 29) && alEqual(xavI3(ins), -8)) {
		return xavA64CspConst(v, alWrap((p + 1)), h, xavI1(ins), -1)
	} else {
		return 0
	}
}

// `(N . PEND)` of the first counted prologue region of v[i, n): the count its header writes and the index of its last
// footprint store, or `(0 . -1)` when no frame-push region writes a count (frameless, uncounted, bare trap pads).
// local
func xavA64CspFrameFrom(v []any, i int64, n int64) any {
	p := xavA64CspPush(v, i, n)
	e := func() any { if (p < 0) { return -1 }; return xavA64CspProEnd(v, p, alWrap((p + 1)), n, nil) }()
	h := func() any { if (p < 0) { return -1 }; return xavA64CspHdr(v, alWrap((p + 1)), e, nil) }()
	nn := func() any { if (h < 0) { return 0 }; return xavA64CspHdrCount(v, p, h) }()
	if (p < 0) {
		return alCons(0, -1)
	} else if (nn > 0) {
		return alCons(nn, xavA64CspLastFpStore(v, alWrap((p + 1)), e, nn, h, nil))
	} else {
		return xavA64CspFrameFrom(v, alWrap((p + 1)), n)
	}
}

// `(N . PEND)` re-derived from the prologue regions of `v` (xav-a64-csp-frame-from).
func xavA64CspFrame(v []any) any {
	return xavA64CspFrameFrom(v, 0, alLen(v))
}

// Prologue-region map of `v`: a vector holding, at every index inside a frame-push region, the index of its push
// (-1 elsewhere).
// local
func xavA64CspProMap(v []any, i int64, n int64, acc []any, p int64, pe int64) []any {
	if (i >= n) {
		return alApply(vec, reverse(acc))
	} else {
		pushP := alEqual(alAt(v, i), []any{alSym("stp-pre"), 29, 30, 31, -2})
		p1 := func() any { if alTruthy(pushP) { return i }; return p }()
		pe1 := func() any {
			if alTruthy(pushP) {
				return xavA64CspProEnd(v, i, alWrap((i + 1)), n, nil)
			} else if (i >= pe) {
				return -1
			} else {
				return pe
			}
		}()
		return xavA64CspProMap(
			v,
			alWrap((i + 1)),
			n,
			alCons(func() any { if ((!alTruthy(pushP)) && (pe1 >= 0) && (i < pe1)) { return p1 }; return -1 }(), acc),
			p1,
			pe1,
		)
	}
}

// True when GPR `r` holds `7` at index `i` (region from `p`) or is a root register `x19..x22`.
// local
func xavA64CspRootOrNilP(v []any, p int64, i int64, r any) bool {
	return (alTruthy(fixnump(r)) &&
		(((r >= 19) && (r <= 22)) || (xavA64CspConst(v, alWrap((p + 1)), i, r, -1) == 7)))
}

// Diagnostic for a prologue-region store `ins` at `i` writing the count header (count `nn`, push at `p`), or nil:
// `stp Rt1, Rt2, [x29, #-16]` with `Rt2` the count and `Rt1` nil or a root register, `stur Rt, [x29, #-8]` with the
// count, or a zero count in an uncounted frame.
// local
func xavA64CspProHdrErr(v []any, p int64, i int64, nn int64, ins []any) *string {
	stpP := (alEq(alHead(ins), alSym("stp-off")) && alEqual(xavI3(ins), 29) && alEqual(xavI4(ins), -2))
	sturP := (alEq(alHead(ins), alSym("stur-x")) && alEqual(xavI2(ins), 29) && alEqual(xavI3(ins), -8))
	if (!(alTruthy(stpP) || alTruthy(sturP))) {
		return alCat("@", alStr(i), ": count header written by a store that is no counted header shape")
	} else if (!(xavA64CspHdrCount(v, p, i) == nn)) {
		return alCat("@", alStr(i), ": prologue count header does not store the slot count ", alStr(nn))
	} else if (alTruthy(stpP) && (nn > 0) && (!(alTruthy(xavA64CspRootOrNilP(v, p, i, xavI1(ins)))))) {
		return alCat("@", alStr(i), ": counted prologue stp slot 0 holds neither nil nor a root register")
	} else {
		return nil
	}
}

// True when the word at x29 offset `w` lies in the GC slot footprint `[x29 - 8*(N+1), x29 - 8)`.
// local
func xavA64CspInFpP(w int64, nn int64) bool {
	return ((nn > 0) && (w < -8) && (w >= alWrap((-8 * alWrap((nn + 1))))))
}

// Diagnostic for one prologue-region store at `i` (fs its x29 span, count `nn`, push at `p`), or nil: a header store
// must have a counted header shape (xav-a64-csp-pro-hdr-err); every GC slot word is written by an aligned 8-byte X
// store of nil or a root register `x19..x22` (never a D register, a raw callee-saved `x23..x25` or `xzr`) or by a
// nil Q vector.
// local
func xavA64CspProStoreErr(v []any, p int64, i int64, nn int64, fs any) *string {
	ins := alAt(v, i)
	op := alHead(ins)
	w0 := func() any { if pairp(fs) { return alHead(fs) }; return 0 }()
	if (!(pairp(fs) && (alHead(fs) < 0) && (alTail(fs) > alWrap((-8 * alWrap((nn + 1))))))) {
		return nil
	} else if (alTail(fs) > -8) {
		return xavA64CspProHdrErr(v, p, i, nn, ins)
	} else if (!((alWrap((0 - w0)) & 7) == 0)) {
		return alCat("@", alStr(i), ": prologue stores a misaligned word into a GC slot")
	} else if alTruthy(func() any {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("stur-x"), alSym("str-x"):
			return xavA64CspProWordOkP(v, p, i, nn, xavI1(ins), w0)
		case alSym("stp-off"):
			return alAnd(
				xavA64CspProWordOkP(v, p, i, nn, xavI1(ins), w0),
				func() any {
					return xavA64CspProWordOkP(v, p, i, nn, xavI2(ins), alWrap((w0 + 8)))
				},
			)
		case alSym("stur-q"), alSym("str-q"):
			return true
		case alSym("stp-q-off"):
			return true
		default:
			return nil
		}
	}()) {
		return nil
	} else {
		return alCat("@", alStr(i), ": prologue ", alStr(op), " writes a raw, FP or non-root word into the GC slot footprint")
	}
}

// True when GPR `r` may source the prologue word at x29 offset `w`: any prologue source outside the GC footprint, nil or
// a root register `x19..x22` inside it.
// local
func xavA64CspProWordOkP(v []any, p int64, i int64, nn int64, r any, w int64) bool {
	return ((!(alTruthy(xavA64CspInFpP(w, nn)))) || alTruthy(xavA64CspRootOrNilP(v, p, i, r)))
}

// Runtime routines the compiler lowers as non-safepoint `call.rt` (the verifier's copy of xa-be-a64-rt-nogc-p, its word
// builtins and the portable FFI helpers).
// local
func xavA64CspRtNogcNames() []any {
	return []any{
		"rt_cmp",
		"rt_b_eq",
		"rt_b_lt",
		"rt_b_gt",
		"rt_b_le",
		"rt_b_ge",
		"rt_b_not",
		"rt_cmp_i",
		"rt_b_len",
		"rt_b_nth",
		"rt_b_fxor",
		"rt_b_null",
		"rt_b_vecp",
		"rt_b_mapp",
		"rt_b_pidp",
		"rt_b_f64p",
		"rt_b_fx_lt",
		"rt_b_fx_gt",
		"rt_b_fx_le",
		"rt_b_fx_ge",
		"rt_b_fx_eq",
		"rt_b_fxand",
		"rt_b_fxxor",
		"rt_b_fxshl",
		"rt_b_fxshr",
		"rt_b_pairp",
		"rt_b_equal",
		"rt_el_core",
		"rt_b_fx_add",
		"rt_b_fx_sub",
		"rt_b_fx_mul",
		"rt_b_fx_div",
		"rt_b_fx_mod",
		"rt_b_slicep",
		"rt_b_length",
		"rt_b_f64_lt",
		"rt_b_f64_gt",
		"rt_b_f64_eq",
		"rt_rem_slot",
		"rt_b_num_eq",
		"rt_f64_both",
		"rt_b_symbolp",
		"rt_b_stringp",
		"rt_b_numberp",
		"rt_b_futurep",
		"rt_b_u8_vecp",
		"rt_b_vec_len",
		"rt_b_map_len",
		"rt_slice_chk",
		"rt_b_map_has",
		"rt_b_map_get",
		"rt_f64_unbox",
		"rt_crc32c_hw",
		"rt_b_fx_sub_v",
		"rt_b_f64_vecp",
		"rt_b_i64_vecp",
		"rt_b_f32_vecp",
		"rt_b_i32_vecp",
		"rt_equal_bool",
		"rt_b_slice_eq",
		"rt_val_to_i64",
		"rt_ryu_ent_mv",
		"rt_ryu_format",
		"rt_err_u8_rng",
		"rt_err_i32_rng",
		"rt_b_functionp",
		"rt_b_slice_len",
		"rt_b_char_code",
		"rt_b_slice_ref",
		"rt_arena_enter",
		"rt_big_cmp_abs",
		"rt_b_u8_vec_len",
		"rt_b_u8_vec_ref",
		"rt_b_u8_vec_sum",
		"rt_str_range_eq",
		"rt_b_bytes_byte",
		"rt_b_unix_close",
		"rt_b_f64_vec_len",
		"rt_b_i64_vec_len",
		"rt_b_f32_vec_len",
		"rt_b_i32_vec_len",
		"rt_b_string_find",
		"rt_b_i32_vec_ref",
		"rt_b_u8_vec_find",
		"rt_b_map_get_raw",
		"rt_b_map_has_raw",
		"rt_arena_exit_mv",
		"rt_b_char_code_at",
		"rt_b_string_eq_at",
		"rt_b_bytes_u32_at",
		"rt_val_to_raw_i64",
		"rt_w1d_in_nursery",
		"rt_b_string_length",
		"rt_b_bytes_skip_ws",
		"rt_arena_unwind_to",
		"rt_b_recv_deadline",
		"rt_b_f64_vec_sum_u",
		"rt_b_f64_vec_dot_u",
		"rt_b_recv_stash_put",
		"rt_b_shm_ring_close",
		"rt_w1d_vec_writable",
		"rt_w1d_hash_seed",
		"rt_map_get_str_range",
		"rt_b_map_get_sym_raw",
		"rt_b_map_has_sym_raw",
		"rt_b_map_get_id_sub",
		"rt_b_map_get_str_sub",
		"rt_b_bytes_find_byte",
		"rt_b_recv_stash_take",
		"rt_b_shm_ring_attach",
		"rt_sha1_blocks_shani",
		"rt_sha256_blocks_shani",
		"rt_arena_unwind_to_depth",
		"rt_b_bytes_find_non_ascii",
		"rt_b_bytes_find_html_special",
		"rt_b_i64_popcnt",
		"rt_b_i64_ctz",
		"rt_b_i64_clz",
		"rt_b_bytes_u16_at",
		"rt_b_bytes_u56_at",
		"rt_b_bytes_u16be_at",
		"rt_b_bytes_u32be_at",
		"rt_b_u8_vec_u16_at",
		"rt_b_u8_vec_u32_at",
		"rt_b_u8_vec_u56_at",
		"rt_b_fxmulhi",
		"rt_b_i64_bit_raw",
		"rt_w1d_strbuf_writable",
		"rt_aead_hw_probe",
		"rt_w1d_val_to_low_u64",
		"rt_b_u64_add_carry",
		"rt_b_u64_sub_borrow",
		"rt_b_u64_eq",
		"rt_b_u64_lt",
		"rt_b_u64_le",
		"rt_b_u64_gt",
		"rt_b_u64_ge",
		"rt_aead_aes128_ecb_hw",
		"rt_aead_aes128_gcm_hw",
		"rt_aead_aes256_gcm_hw",
		"rt_aead_chacha20_avx2",
		"rt_aead_chacha20_avx512",
		"rt_aead_aes256_gcm_siv_hw",
		"rt_argon2_fill_block_avx512",
		"rt_argon2_fill_block_avx2",
		"rt_media_hw_probe",
		"rt_crc32_ieee_hw",
		"rt_adler32_hw",
		"rt_r4_byte_op_hw",
		"rt_r4_swizzle4_hw",
		"rt_r4_deinterleave_hw",
		"rt_r4_interleave_hw",
		"rt_r4_macc_u8_hw",
		"rt_r4_resample_h_hw",
		"rt_r4_resample_v16_hw",
		"rt_b_crc32_ieee_str",
		"rt_b_crc32_ieee_u8_vec",
		"rt_b_adler32_update",
		"rt_b_adler32_combine",
		"rt_ext_bytes_len",
		"rt_ext_bytes_u8_at",
		"rt_ext_bytes_u16_at",
		"rt_ext_bytes_u32_at",
		"rt_ext_bytes_eq",
		"rt_ext_bytes_eq_str_at",
		"rt_ext_bytes_cmp_str_range",
		"rt_ext_bytes_crc32c",
		"rt_ffi_find_json_special",
		"rt_ffi_skip_json_ws",
		"rt_ffi_span_eq",
		"rt_ffi_memeq",
		"rt_ffi_copy_at",
		"rt_ffi_memcpy",
		"rt_ffi_memset",
		"rt_ffi_read_u8",
		"rt_ffi_write_u8",
		"rt_ffi_read_i64_fx",
		"rt_ffi_read_i32",
		"rt_ffi_read_u32",
		"rt_ffi_write_i32",
		"rt_ffi_write_i64",
		"rt_ffi_write_f64",
		"rt_ffi_write_f32",
		"rt_ffi_read_u32_be",
		"rt_ffi_write_u32_be",
		"rt_ffi_write_u64_be",
		"rt_ffi_f64_dot_ptr_u",
		"rt_ffi_scan_copy_json_str",
		"rt_ffi_parse_i64_to",
		"rt_ffi_parse_f64_to",
		"rt_ffi_read_leb128_to",
		"rt_ffi_read_zigzag_to",
		"rt_ffi_read_zigzag_array",
		"rt_ffi_write_leb128",
		"rt_ffi_write_zigzag",
		"rt_ffi_write_zigzag_from",
		"rt_ffi_write_zigzag_array",
		"rt_ffi_write_bytes",
		"rt_ffi_write_i64_dec",
	}
}

// nogc runtime routines that are still no no-heap-regs callees (arena, variadic argv, GC metadata and the fixnum
// helpers that may promote), the verifier's copy of xa-be-a64-rt-nhr-p's exclusions.
// local
func xavA64CspRtNhrExclP(c string) bool {
	return (alTruthy(xavStrStartsWithP(c, "rt_arena_")) ||
		alTruthy(member(
			c,
			[]any{
				"rt_b_vec",
				"rt_b_add",
				"rt_b_sub",
				"rt_b_mul",
				"rt_b_list",
				"rt_b_print",
				"rt_b_apply",
				"rt_b_error",
				"rt_b_append",
				"rt_b_funcall",
				"rt_b_map_new",
				"rt_b_fx_sub_v",
				"rt_b_print_err",
				"rt_b_string_append",
				"rt_b_xa_jit_sandbox",
				"rt_b_xa_jit_sandbox_stats",
				"rt_b_xa_jit_sandbox_isolated",
				"rt_rem_slot",
				"rt_b_recv_stash_put",
				"rt_ffi_memset",
				"rt_fatal_str",
				"rt_w1d_in_nursery",
				"rt_w1d_vec_writable",
				"rt_w1d_hash_seed",
				"rt_w1d_strbuf_writable",
				"rt_b_fx_add",
				"rt_b_fx_sub",
				"rt_b_fx_mul",
				"rt_b_fx_div",
				"rt_b_fx_mod",
			},
		)))
}

// AIR-L `l.*` opcodes no no-heap-regs function may contain (allocation, polls, syscalls, barriers, heap and
// thread-context registers, arenas).
// local
func xavA64CspNhrLBadP(op string) bool {
	return (alTruthy(member(
			op,
			[]any{
				"l.alloc",
				"l.alloc.fill",
				"l.gc.poll",
				"l.sys",
				"l.store.wb",
				"l.fp.get",
				"l.hp.get",
				"l.hp.set",
				"l.hl.get",
				"l.hl.set",
				"l.tc.load",
				"l.tc.store",
			},
		)) ||
		alTruthy(xavStrStartsWithP(op, "l.arena")))
}

// Callee name of a call's operands (`(sym NAME)`, a string or a symbol first operand), or "".
// local
func xavA64CspCallee(args any) string {
	if (!pairp(args)) {
		return ""
	} else {
		a0 := alHead(args)
		if (pairp(a0) && alTruthy(member(xavA64CspHead(a0), []any{"sym", "str"})) && pairp(alTail(a0))) {
			return xavA64CspAtom(nth(1, a0))
		} else {
			return xavA64CspAtom(a0)
		}
	}
}

// No-heap-regs dependency state after one call (the verifier's copy of xa-be-a64-nhr-call-deps): `deps` (t: none yet,
// a list: module callees) or nil when the call is not provably heap-register free.
// local
func xavA64CspNhrCall(op string, args any, cls any, deps any, nogc map[any]any) any {
	c := xavA64CspCallee(args)
	if (alEqual(c, "") || alTruthy(xavAirClausesHasAttrP(cls, "safepoint"))) {
		return nil
	} else if alTruthy(member(op, []any{"call", "call.u", "tailcall", "tailcall.u"})) {
		return alCons(c, func() any { if alEq(deps, true) { return nil }; return deps }())
	} else if (alHas(nogc, c) && (!alTruthy(xavA64CspRtNhrExclP(c)))) {
		return deps
	} else {
		return nil
	}
}

// Dependency state of one parsed instruction `pi` = `(dsts op args clauses)`.
// local
func xavA64CspNhrInst(pi []any, deps any, nogc map[any]any) any {
	op := nth(1, pi)
	if (deps == nil) {
		return nil
	} else if (alTruthy(member(op, []any{"call", "call.u", "tailcall", "tailcall.u"})) ||
		alEqual(op, "call.rt") ||
		alEqual(op, "tailcall.rt")) {
		return xavA64CspNhrCall(op, nth(2, pi), nth(3, pi), deps, nogc)
	} else if (alEqual(op, "h.const") || alEqual(op, "h.refine") || alTruthy(xavStrStartsWithP(op, "v."))) {
		return deps
	} else if (alTruthy(xavStrStartsWithP(op, "l.")) && (!alTruthy(xavA64CspNhrLBadP(op)))) {
		return deps
	} else if alTruthy(member(op, []any{"ret", "jump", "br", "switch", "unreachable"})) {
		return deps
	} else if (alEqual(op, "trap") && (!(alEqual(xavA64CspCallee(nth(2, pi)), "user")))) {
		return deps
	} else {
		return nil
	}
}

// No-heap-regs dependency state of the parsed AIR function model `af` (xav-a64-csp-air-fn).
// local
func xavA64CspNhrFnDeps(af []any, nogc map[any]any) any {
	if alTruthy(alAt(af, 9)) {
		return nil
	} else {
		return xavListFold(
			func(deps any, b any) any {
				return xavA64CspNhrInst(
					alAt(b, 4),
					xavListFold(
						func(d any, pi any) any {
							return xavA64CspNhrInst(pi, d, nogc)
						},
						deps,
						alAt(b, 3),
					),
					nogc,
				)
			},
			true,
			alAt(af, 1),
		)
	}
}

// Greatest no-heap-regs fixpoint over `cands` (name -> deps): drop every candidate with a callee outside the set.
// local
func xavA64CspNhrFix(cands map[any]any) map[any]any {
	next := alMapFold(func(acc map[any]any, k string, deps any) map[any]any {
		if (pairp(deps) &&
			(!(alTruthy(xavListFold(
				func(ok bool, c any) bool {
					return (alTruthy(ok) && alHas(cands, c))
				},
				true,
				deps,
			))))) {
			return acc
		} else {
			return alNarrow[map[any]any](alPut(acc, k, deps))
		}
	}, map[any]any{}, cands)
	if (alLen(next) == alLen(cands)) {
		return cands
	} else {
		return xavA64CspNhrFix(next)
	}
}

// Prepared module of a dump for the csp shard: `(vec 'csp-prep lmod fns nhr legacy-p labels nogc)` with `fns` the parsed
// AIR function models by name, `nhr` the no-heap-regs function set, `labels` AIR name -> entry label from the entries'
// `(imap (fn NAME))` claims. A nil `lmod` prepares an AIR-free dump.
func xavA64CspPrep(lmod any, mirFns any, rtTbls []any) []any {
	nogc := xavListFold(
		func(m map[any]any, s any) map[any]any {
			return alNarrow[map[any]any](alPut(m, s, true))
		},
		map[any]any{},
		xavA64CspRtNogcNames(),
	)
	items := func() any { if (pairp(lmod) && pairp(alTail(lmod))) { return alTail(alTail(lmod)) }; return nil }()
	fns := xavListFold(
		func(m map[any]any, it any) map[any]any {
			if (pairp(it) && alEqual(xavA64CspHead(it), "func") && (xavListLen(it) >= 6)) {
				af := xavA64CspAirFn(it)
				if vecp(af) {
					return alNarrow[map[any]any](alPut(m, alAt(af, 0), af))
				} else {
					return m
				}
			} else {
				return m
			}
		},
		map[any]any{},
		func() any { if (xavListLen(items) >= 0) { return items }; return nil }(),
	)
	cands := alMapFold(func(m map[any]any, k string, af any) map[any]any {
		d := xavA64CspNhrFnDeps(af, nogc)
		if (d == nil) {
			return m
		} else {
			return alNarrow[map[any]any](alPut(m, k, d))
		}
	}, map[any]any{}, fns)
	return []any{
		alSym("csp-prep"),
		lmod,
		fns,
		xavA64CspNhrFix(cands),
		xavA64CspLegacyP(rtTbls),
		xavA64CspLabels(mirFns, map[any]any{}),
		nogc,
	}
}

// Like xav-a64-csp-prep, recording whether `form` uses a historical `-v1` root under `--legacy-dump`.
func xavA64CspPrepForm(form any, lmod any, mirFns any, rtTbls []any) []any {
	p := xavA64CspPrep(lmod, mirFns, rtTbls)
	return alNarrow[[]any](alPut(p, 4, alAnd(alAt(p, 4), func() any { return alEqual(nth(1, xavMirDumpRootOf(form, "a64")), 1) })))
}

// `rt-tbls` for `--strict-binding`, kept for command-line compatibility: every binding inconsistency is fatal by default.
func xavA64CspStrictTbls(rtTbls []any) []any {
	return rtTbls
}

// AIR name -> entry label map of the entries `fents` (their `(imap (fn NAME) ...)` claims).
// local
func xavA64CspLabels(fents any, m map[any]any) map[any]any {
	if (!pairp(fents)) {
		return m
	} else {
		fe := alHead(fents)
		sec := func() any { if (pairp(fe) && (xavListLen(fe) == 7) && pairp(nth(6, fe))) { return xavA64CspFindSec(alTail(alTail(nth(6, fe))), nil) }; return nil }()
		im := func() any { if (pairp(sec) && (xavListLen(sec) >= 4)) { return nth(3, sec) }; return nil }()
		fnf := func() any { if (pairp(im) && pairp(alTail(im))) { return nth(1, im) }; return nil }()
		return xavA64CspLabels(
			alTail(fents),
			func() any { if (pairp(fnf) && alEqual(xavA64CspHead(fnf), "fn") && pairp(alTail(fnf)) && stringp(nth(0, fe))) { return alPut(m, xavA64CspAtom(nth(1, fnf)), nth(0, fe)) }; return m }(),
		)
	}
}

// The raw AIR-L module behind a prepared module (or `x` itself), for shards that read the dump's own AIR-L.
func xavA64CspRawLmod(x any) any {
	if (vecp(x) && (alLen(x) > 1) && alEq(alAt(x, 0), alSym("csp-prep"))) {
		return alAt(x, 1)
	} else {
		return x
	}
}

// `rt-tbls` marked to accept historical `-v1` dump roots (`--legacy-dump`).
func xavA64CspLegacyTbls(rtTbls []any) []any {
	return append(rtTbls, []any{alSym("legacy-dump")})
}

// True when `rt-tbls` carries the `--legacy-dump` mark.
func xavA64CspLegacyP(rtTbls []any) bool {
	return xavListFold(
		func(acc bool, x any) bool {
			return (alTruthy(acc) || alEq(x, alSym("legacy-dump")))
		},
		nil,
		rtTbls,
	)
}

// Raw `(attrs ...)` clause list of a raw block form (its 4th element when it is an attrs form), else nil.
// local
func xavA64CspBattrs(bf any) any {
	b0 := xavA64CspDrop(bf, 3)
	if (pairp(b0) && pairp(alHead(b0)) && alEqual(xavA64CspHead(alHead(b0)), "attrs")) {
		return alTail(alHead(b0))
	} else {
		return nil
	}
}

// Parsed model of a `(func NAME PARAMS -> RETS [attrs] blocks...)` form, or a diagnostic string:
// `(vec name blocks b2i val-ty fparams fattrs nblk succs fn-ok handler-p bvec fix-names)` with each block
// `(vec bid bname bparams insts term battrs insts-vec cold-p)` (instructions parsed `(dsts op args clauses)`).
func xavA64CspAirFn(form any) any {
	name := xavA64CspAtom(nth(1, form))
	body0 := xavA64CspDrop(form, 5)
	hasA := (pairp(body0) && pairp(alHead(body0)) && alEqual(xavA64CspHead(alHead(body0)), "attrs"))
	bforms := func() any { if alTruthy(hasA) { return alTail(body0) }; return body0 }()
	okP, fparams, errP := func() any { if (nth(2, form) == nil) { return alValues(true, nil, nil) }; return xavAirParseParamsLoop(nth(2, form), nil) }()
	okB, blks, b2i, _, _, errB := func() any { if alTruthy(okP) { return xavAirParseBlocksLoop(bforms, 0, nil, map[any]any{}, map[any]any{}, map[any]any{}, name) }; return alValues(nil, nil, nil, nil, nil, errP) }()
	if (!alTruthy(okB)) {
		return alCat("unparsable AIR-L function ", name, ": ", alStr(errB))
	} else {
		return xavA64CspAirFnMk(
			name,
			blks,
			bforms,
			b2i,
			fparams,
			func() any { if alTruthy(hasA) { return alTail(alHead(body0)) }; return nil }(),
			xavA64CspFixNames(form, map[any]any{}),
		)
	}
}

// Set of the value names form `x` (a raw AIR-L function) declares fixnums: a parameter `(NAME val (... fix ...))` and the
// single destination of an instruction carrying `(facts ... fix ...)` (the facts the register allocator keeps a value
// out of the roots by: a fixnum is no heap pointer).
// local
func xavA64CspFixNames(x any, m map[any]any) map[any]any {
	if (!pairp(x)) {
		return m
	} else if ((xavListLen(x) == 3) &&
		(symbolp(nth(0, x)) || stringp(nth(0, x))) &&
		alEqual(xavA64CspAtom(nth(1, x)), "val") &&
		pairp(nth(2, x)) &&
		alTruthy(xavListFold(
			func(a bool, f any) bool {
				return (alTruthy(a) || alEqual(xavA64CspAtom(f), "fix"))
			},
			nil,
			nth(2, x),
		))) {
		return alNarrow[map[any]any](alPut(m, xavA64CspAtom(nth(0, x)), true))
	} else if (alEqual(xavA64CspHead(x), "=") &&
		pairp(alTail(x)) &&
		pairp(nth(1, x)) &&
		(xavListLen(nth(1, x)) == 2) &&
		alTruthy(xavListFold(
			func(acc bool, c any) bool {
				return (alTruthy(acc) ||
					(pairp(c) &&
						alEqual(xavA64CspHead(c), "facts") &&
						alTruthy(xavListFold(
							func(a bool, f any) bool {
								return (alTruthy(a) || alEqual(xavA64CspAtom(f), "fix"))
							},
							nil,
							alTail(c),
						))))
			},
			nil,
			xavA64CspDrop(x, 3),
		))) {
		return alNarrow[map[any]any](alPut(m, xavA64CspAtom(nth(0, nth(1, x))), true))
	} else {
		return xavListFold(
			func(acc map[any]any, y any) map[any]any {
				return xavA64CspFixNames(y, acc)
			},
			m,
			x,
		)
	}
}

// Assemble the model of xav-a64-csp-air-fn from its parsed blocks.
// local
func xavA64CspAirFnMk(name string, blks []any, bforms []any, b2i map[any]any, fparams []any, fattrs any, fixm map[any]any) []any {
	bl := xavA64CspBlkModels(blks, bforms, nil)
	vt := xavListFold(
		func(m map[any]any, b any) map[any]any {
			return xavA64CspBlkTypes(b, m)
		},
		xavListFold(
			func(m map[any]any, p any) map[any]any {
				return alNarrow[map[any]any](alPut(m, alHead(p), alTail(p)))
			},
			map[any]any{},
			fparams,
		),
		bl,
	)
	hp := xavListFold(
		func(acc bool, b any) bool {
			return (alTruthy(acc) || alTruthy(xavAirListHasIdP(alAt(b, 5), "handler")))
		},
		nil,
		bl,
	)
	bad := xavListFold(
		func(acc bool, b any) bool {
			return (alTruthy(acc) ||
				alTruthy(xavListFold(
					func(a bool, pi any) bool {
						return (alTruthy(a) ||
							alTruthy(member(nth(1, pi), []any{"h.catch.enter", "h.arena.enter", "h.arena.exit"})))
					},
					nil,
					alAt(b, 3),
				)))
		},
		nil,
		bl,
	)
	ok := ((!alTruthy(hp)) &&
		(!alTruthy(bad)) &&
		(!(alTruthy(xavAirListHasIdP(fattrs, "isr")))) &&
		(!(alTruthy(xavAirListHasIdP(fattrs, "acr-preempt")))))
	return []any{
		name,
		bl,
		b2i,
		vt,
		fparams,
		fattrs,
		xavListLen(bl),
		xavA64CspSuccs(bl, b2i),
		ok,
		hp,
		alApply(vec, bl),
		fixm,
	}
}

// Block models of the parsed blocks `blks` with their raw forms `bfs`, on `acc`.
// local
func xavA64CspBlkModels(blks []any, bfs []any, acc []any) []any {
	if ((blks == nil) || (!pairp(bfs))) {
		return reverse(acc)
	} else {
		b := alHead(blks)
		ba := xavA64CspBattrs(alHead(bfs))
		return xavA64CspBlkModels(
			alTail(blks),
			alTail(bfs),
			alCons([]any{
				nth(0, b),
				nth(1, b),
				nth(2, b),
				nth(3, b),
				nth(4, b),
				ba,
				alApply(vec, nth(3, b)),
				xavAirListHasIdP(ba, "cold"),
			}, acc),
		)
	}
}

// `val-ty` extended with the types of block model `b`'s parameters and destinations.
// local
func xavA64CspBlkTypes(b []any, m map[any]any) map[any]any {
	return xavListFold(
		func(acc map[any]any, pi any) map[any]any {
			return xavListFold(
				func(a map[any]any, d any) map[any]any {
					return alNarrow[map[any]any](alPut(a, alHead(d), alTail(d)))
				},
				acc,
				nth(0, pi),
			)
		},
		xavListFold(
			func(acc map[any]any, p any) map[any]any {
				return alNarrow[map[any]any](alPut(acc, alHead(p), alTail(p)))
			},
			m,
			alAt(b, 2),
		),
		alAt(b, 3),
	)
}

// Successor vector of the block models `bl`: per block the `(target-bid . args)` edges of its terminator and of the
// `(blk ...)` operands of its instructions.
// local
func xavA64CspSuccs(bl []any, b2i map[any]any) []any {
	return alApply(vec, xavA64CspRevFold(
		func(acc []any, b any) []any {
			ok, tg, _, _ := xavAirTermInfo(alAt(b, 4))
			edges := append(
				func() any { if alTruthy(ok) { return tg }; return nil }(),
				xavListFold(
					func(a []any, pi any) []any {
						return append(a, xavAirCollectBlkOpndsLoop(nth(2, pi), nil))
					},
					nil,
					alAt(b, 3),
				),
			)
			return alCons(reverse(
				xavListFold(
					func(a []any, e any) []any {
						if alHas(b2i, alHead(e)) {
							return alCons(alCons(alGet(b2i, alHead(e)), alTail(e)), a)
						} else {
							return a
						}
					},
					nil,
					edges,
				),
			), acc)
		},
		nil,
		bl,
	))
}

// Value names an instruction or terminator `pi` reads (its operands, edge arguments included).
// local
func xavA64CspUses(pi []any, termP bool) []any {
	if alTruthy(termP) {
		ok, _, vs, _ := xavAirTermInfo(pi)
		if alTruthy(ok) {
			return vs
		} else {
			return xavAirOpndsVarsLoop(nth(2, pi), nil)
		}
	} else {
		return xavAirOpndsVarsLoop(nth(2, pi), nil)
	}
}

// `fold` of `f` over `xs` consing onto a list, reversed at the end (linear in the length of `xs`).
// local
func xavA64CspRevFold(f any, acc []any, xs []any) []any {
	return reverse(xavListFold(f, acc, xs))
}

// Live-in sets (vector of maps) of the AIR blocks of `af`, each block's live parameters included: backward SSA
// liveness to a fixpoint (an edge argument is a use of the predecessor's terminator when its target parameter is live,
// block parameters are definitions of the successor). The sweeps keep the sets in a `bid -> set` map, so one sweep is
// linear in the function size.
// local
func xavA64CspLiveIn(af []any) []any {
	m := xavA64CspLiveIter(af, map[any]any{}, 0)
	return alApply(vec, xavA64CspMapList(m, alWrap((alAt(af, 6) - 1)), map[any]any{}, nil))
}

// Values of map `m` at keys 0 .. `i` in order (`dflt` for an absent key), onto `acc`.
// local
func xavA64CspMapList(m map[any]any, i int64, dflt any, acc []any) []any {
	if (i < 0) {
		return acc
	} else {
		return xavA64CspMapList(m, alWrap((i - 1)), dflt, alCons(alMapGetOr(m, i, dflt), acc))
	}
}

// One backward sweep of xav-a64-csp-live-in, repeated until no set grows (bounded by the block count plus 2).
// local
func xavA64CspLiveIter(af []any, li map[any]any, it int64) map[any]any {
	nl := xavA64CspLiveSweep(af, li, alWrap((alAt(af, 6) - 1)))
	if ((it > alWrap((alAt(af, 6) + 2))) ||
		alTruthy(xavA64CspLiveSameP(nl, li, alWrap((alAt(af, 6) - 1))))) {
		return nl
	} else {
		return xavA64CspLiveIter(af, nl, alWrap((it + 1)))
	}
}

// True when the live-in maps `a` and `b` hold sets of equal sizes for blocks `i` down to 0 (sets only grow).
// local
func xavA64CspLiveSameP(a map[any]any, b map[any]any, i int64) bool {
	if (i < 0) {
		return true
	} else if (!(alLen(alMapGetOr(a, i, map[any]any{})) == alLen(alMapGetOr(b, i, map[any]any{})))) {
		return nil
	} else {
		return xavA64CspLiveSameP(a, b, alWrap((i - 1)))
	}
}

// Backward sweep over blocks `i` down to 0 updating their live-in sets.
// local
func xavA64CspLiveSweep(af []any, li map[any]any, i int64) map[any]any {
	if (i < 0) {
		return li
	} else {
		return xavA64CspLiveSweep(af, alPut(li, i, xavA64CspLiveEntry(af, li, i)), alWrap((i - 1)))
	}
}

// Values live at the entry of block `bid`, its live parameters included.
// local
func xavA64CspLiveEntry(af []any, li any, bid int64) map[any]any {
	iv := alAt(alAt(alAt(af, 10), bid), 6)
	return xavA64CspLiveBack(iv, alWrap((alLen(iv) - 1)), -1, xavA64CspLiveTerm(af, li, bid))
}

// Values live just before the terminator of block `bid`: its live-out set and the terminator's reads.
// local
func xavA64CspLiveTerm(af []any, li any, bid int64) map[any]any {
	return xavListFold(
		func(m map[any]any, u any) map[any]any {
			return alNarrow[map[any]any](alPut(m, u, true))
		},
		xavA64CspLiveOut(af, li, bid),
		xavA64CspTermUses(af, li, alAt(alAt(alAt(af, 10), bid), 4)),
	)
}

// Value names terminator `term` reads under the live-in sets `li`: its operands outside its edges and every edge
// argument whose target parameter is live (an argument of a dead parameter is no use, the register allocator drops it).
// local
func xavA64CspTermUses(af []any, li any, term []any) []any {
	ok, tg, vs, _ := xavAirTermInfo(term)
	if (!alTruthy(ok)) {
		return xavAirOpndsVarsLoop(nth(2, term), nil)
	} else {
		return xavListFold(
			func(acc []any, e any) []any {
				sb := alMapGetOr(alAt(af, 2), alHead(e), -1)
				ps := func() any { if (sb >= 0) { return alAt(alAt(alAt(af, 10), sb), 2) }; return nil }()
				lv := func() any { if (sb >= 0) { return xavA64CspLiAt(li, sb) }; return map[any]any{} }()
				return xavA64CspEdgeUses(alTail(e), ps, lv, (sb < 0), acc)
			},
			xavListFold(
				func(acc []any, e any) []any {
					return xavA64CspMsub(acc, xavAirOpndsVarsLoop(alTail(e), nil))
				},
				vs,
				tg,
			),
			tg,
		)
	}
}

// `acc` with the variables of the edge arguments `as` whose parameter of `ps` is live in `lv` (all when `all-p`).
// local
func xavA64CspEdgeUses(as any, ps []any, lv map[any]any, allP bool, acc []any) []any {
	if (!pairp(as)) {
		return acc
	} else {
		return xavA64CspEdgeUses(
			alTail(as),
			func() any { if pairp(ps) { return alTail(ps) }; return nil }(),
			lv,
			allP,
			func() any { if (alTruthy(allP) || (!pairp(ps)) || alHas(lv, alHead(alHead(ps)))) { return append(xavAirOpndVars(alHead(as), nil), acc) }; return acc }(),
		)
	}
}

// `xs` without one occurrence of each element of `ys`.
// local
func xavA64CspMsub(xs []any, ys []any) []any {
	if (ys == nil) {
		return xs
	} else {
		return xavA64CspMsub(xavA64CspDel1(xs, alHead(ys)), alTail(ys))
	}
}

// `xs` without its first occurrence of `y`.
// local
func xavA64CspDel1(xs []any, y any) []any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), y) {
		return alTail(xs)
	} else {
		return alCons(alHead(xs), xavA64CspDel1(alTail(xs), y))
	}
}

// Live-in set of block `i` from the live-in sets `li` (the final vector, or the sweep's map).
// local
func xavA64CspLiAt(li any, i int64) map[any]any {
	if vecp(li) {
		return alAt(li, i)
	} else {
		return alNarrow[map[any]any](alMapGetOr(li, i, map[any]any{}))
	}
}

// Live-out set of block `bid`: the union of its successors' live-in sets without their parameters.
// local
func xavA64CspLiveOut(af []any, li any, bid int64) map[any]any {
	return xavListFold(
		func(m map[any]any, e any) map[any]any {
			ps := alAt(alAt(alAt(af, 10), alHead(e)), 2)
			return alMapFold(func(a map[any]any, k string, v any) map[any]any {
				if alTruthy(xavA64CspAlist(k, ps)) {
					return a
				} else {
					return alNarrow[map[any]any](alPut(a, k, true))
				}
			}, m, xavA64CspLiAt(li, alHead(e)))
		},
		map[any]any{},
		alAt(alAt(af, 7), bid),
	)
}

// Values live just after instruction `idx` of block `bid` (-1: the block entry, block parameters removed).
// local
func xavA64CspLiveBefore(af []any, li any, bid int64, idx int64) map[any]any {
	b := alAt(alAt(af, 10), bid)
	iv := alAt(b, 6)
	l0 := xavA64CspLiveTerm(af, li, bid)
	l1 := xavA64CspLiveBack(iv, alWrap((alLen(iv) - 1)), idx, l0)
	if (idx < 0) {
		return xavListFold(
			func(m map[any]any, p any) map[any]any {
				return alNarrow[map[any]any](alDel(m, alHead(p)))
			},
			l1,
			alAt(b, 2),
		)
	} else {
		return l1
	}
}

// Backward liveness over instructions iv[k] down to (excluding) `stop`.
// local
func xavA64CspLiveBack(iv []any, k int64, stop int64, live map[any]any) map[any]any {
	if (k <= stop) {
		return live
	} else {
		pi := alAt(iv, k)
		l1 := xavListFold(
			func(m map[any]any, d any) map[any]any {
				return alNarrow[map[any]any](alDel(m, alHead(d)))
			},
			live,
			nth(0, pi),
		)
		return xavA64CspLiveBack(
			iv,
			alWrap((k - 1)),
			stop,
			xavListFold(
				func(m map[any]any, u any) map[any]any {
					return alNarrow[map[any]any](alPut(m, u, true))
				},
				l1,
				xavA64CspUses(pi, nil),
			),
		)
	}
}

// `L(c)`: names of the values live across instruction `idx` of block `bid` (live after it, its own results removed).
func xavA64CspLiveAcross(af []any, li []any, bid int64, idx int64) []any {
	if ((bid < 0) || (idx < 0) || (idx >= alLen(alAt(alAt(alAt(af, 10), bid), 6)))) {
		return nil
	} else {
		return xavA64CspLiveAcrossIns(af, li, bid, idx)
	}
}

// xav-a64-csp-live-across of an instruction (not a terminator) position.
// local
func xavA64CspLiveAcrossIns(af []any, li []any, bid int64, idx int64) []any {
	b := alAt(alAt(af, 10), bid)
	pi := alAt(alAt(b, 6), idx)
	l := xavListFold(
		func(m map[any]any, d any) map[any]any {
			return alNarrow[map[any]any](alDel(m, alHead(d)))
		},
		xavA64CspLiveBefore(af, li, bid, idx),
		nth(0, pi),
	)
	return mapKeys(l)
}

// Parsed AIR instruction `idx` of block `bid` (the terminator when `idx` is the instruction count), or nil.
// local
func xavA64CspAirIns(af []any, bid int64, idx int64) any {
	if ((bid < 0) || (bid >= alAt(af, 6))) {
		return nil
	} else {
		b := alAt(alAt(af, 10), bid)
		if (idx < 0) {
			return nil
		} else if (idx < alLen(alAt(b, 6))) {
			return alAt(alAt(b, 6), idx)
		} else if (idx == alLen(alAt(b, 6))) {
			return alAt(b, 4)
		} else {
			return nil
		}
	}
}

// True for the AIR call opcodes with a machine call per lowering path.
// local
func xavA64CspCallOpP(op any) bool {
	return member(op, []any{"call", "call.u", "call.rt", "call.clo", "call.ext", "call.ext.raw"})
}

// Recomputed safepoint bit of AIR call `pi` (the verifier's copy of the MIR rules): `call.ext*` none; `call.rt` none
// for a nogc routine or a pure `(nogc ...)` attribute without `safepoint`; `call` / `call.u` none for a no-heap-regs
// callee without `safepoint`; every other call one.
func xavA64CspAirSp(prep []any, pi []any) int64 {
	op := nth(1, pi)
	c := xavA64CspCallee(nth(2, pi))
	spAttr := xavAirClausesHasAttrP(nth(3, pi), "safepoint")
	if alTruthy(member(op, []any{"call.ext", "call.ext.raw"})) {
		return 0
	} else if alEqual(op, "call.rt") {
		if ((!alTruthy(spAttr)) && (alHas(alAt(prep, 6), c) || alTruthy(xavA64CspPureNogcP(nth(3, pi))))) {
			return 0
		} else {
			return 1
		}
	} else if alTruthy(member(op, []any{"call", "call.u"})) {
		if ((!alTruthy(spAttr)) && alHas(alAt(prep, 3), c)) {
			return 0
		} else {
			return 1
		}
	} else {
		return 1
	}
}

// True when the instruction clauses `cls` carry a non-empty `(attr nogc ...)` whose effect masks clear alloc, move
// and hp (bits 4, 8 and 16, as xa-air-v-attr-eff-mask reads them).
// local
func xavA64CspPureNogcP(cls any) bool {
	ng := xavListFold(
		func(acc any, c any) any {
			if ((acc == nil) &&
				pairp(c) &&
				alEqual(xavA64CspHead(c), "attr") &&
				pairp(alTail(c)) &&
				alEqual(xavA64CspAtom(nth(1, c)), "nogc") &&
				pairp(alTail(alTail(c)))) {
				return alTail(alTail(c))
			} else {
				return acc
			}
		},
		nil,
		func() any { if pairp(cls) { return cls }; return nil }(),
	)
	return (pairp(ng) && (!(alHead(ng) == nil)) && ((xavA64CspEffMask(cls, 0) & 28) == 0))
}

// Union of the numeric effect masks of an attribute list: `(eff N)` / `(effects N)` and `(attr eff N)` clauses.
// local
func xavA64CspEffMask(xs any, acc int64) int64 {
	if (!pairp(xs)) {
		return acc
	} else if alTruthy(func() any {
		c := alHead(xs)
		return alAnd(
			pairp(c),
			func() any {
				return alAnd(
					member(xavA64CspHead(c), []any{"eff", "effects"}),
					func() any {
						return alAnd(pairp(alTail(c)), func() any { return fixnump(nth(1, c)) })
					},
				)
			},
		)
	}()) {
		return xavA64CspEffMask(alTail(xs), (acc | nth(1, alHead(xs))))
	} else if alTruthy(func() any {
		c := alHead(xs)
		return alAnd(
			pairp(c),
			func() any {
				return alAnd(
					alEqual(xavA64CspHead(c), "attr"),
					func() any {
						return alAnd(
							(xavListLen(c) == 3),
							func() any {
								return alAnd(
									member(xavA64CspAtom(nth(1, c)), []any{"eff", "effects"}),
									func() any {
										return fixnump(nth(2, c))
									},
								)
							},
						)
					},
				)
			},
		)
	}()) {
		return xavA64CspEffMask(alTail(xs), (acc | nth(2, alHead(xs))))
	} else {
		return xavA64CspEffMask(alTail(xs), acc)
	}
}

// True when AIR instruction `(bid, idx)` of `af` is an eligible A1 cold safepoint call: `call`, `call.u` or `call.rt`
// with a recomputed safepoint, in a cold block of a function without handler, catch or arena region (or `isr` /
// `acr-preempt` attribute).
func xavA64CspEligibleP(prep []any, af []any, bid int64, idx int64) bool {
	pi := xavA64CspAirIns(af, bid, idx)
	return (alTruthy(alAt(af, 8)) &&
		pairp(pi) &&
		(idx < alLen(alAt(alAt(alAt(af, 10), bid), 6))) &&
		alTruthy(member(nth(1, pi), []any{"call", "call.u", "call.rt"})) &&
		alTruthy(alAt(alAt(alAt(af, 10), bid), 7)) &&
		(xavA64CspAirSp(prep, pi) == 1))
}

// True for a frame address token `(f . OFF)` or `fpu`.
// local
func xavA64CspFrameTokP(x any) bool {
	return (alEq(x, alSym("fpu")) || (pairp(x) && alEq(alHead(x), alSym("f"))))
}

// Join of two tokens: equal tokens stay, two value tokens keep the names they share (weak unless both are strong), `clob` and
// `undef` dominate, mixing a frame address with anything else gives `fpu` (a store through it fails closed), two
// different words no path makes a heap pointer (xav-a64-csp-fxk-p) join to `fxk`, two other GC-safe words
// (xav-a64-csp-gc-safe-p over the GC-safe value names `gcs`) join to `gcok` (a word the
// collector may scan, of no known value), any other mix `unk`.
// local
func xavA64CspTjoin(a any, b any, gcs map[any]any) any {
	if alEqual(a, b) {
		return a
	} else if (pairp(xavA64CspTnames(a)) &&
		pairp(xavA64CspTnames(b)) &&
		pairp(xavA64CspTinter(xavA64CspTnames(a), xavA64CspTnames(b)))) {
		return xavA64CspTmk(
			func() any {
				if (alEq(alHead(a), alSym("f0")) && alEq(alHead(b), alSym("f0"))) {
					return alSym("f0")
				} else if (alEq(alHead(a), alSym("v")) && alEq(alHead(b), alSym("v"))) {
					return alSym("v")
				} else {
					return alSym("w")
				}
			}(),
			xavA64CspTinter(xavA64CspTnames(a), xavA64CspTnames(b)),
		)
	} else if (alEq(a, alSym("clob")) || alEq(b, alSym("clob"))) {
		return alSym("clob")
	} else if (alEq(a, alSym("stale")) || alEq(b, alSym("stale"))) {
		return alSym("stale")
	} else if (alEq(a, alSym("undef")) || alEq(b, alSym("undef"))) {
		return alSym("undef")
	} else if (alTruthy(xavA64CspFrameTokP(a)) || alTruthy(xavA64CspFrameTokP(b))) {
		return alSym("fpu")
	} else if (alTruthy(xavA64CspTcTokP(a)) || alTruthy(xavA64CspTcTokP(b))) {
		return alSym("tcu")
	} else if (alTruthy(xavA64CspTag0P(a, gcs)) && alTruthy(xavA64CspTag0P(b, gcs))) {
		return alSym("tag0")
	} else if (alTruthy(xavA64CspFxkP(a, gcs)) && alTruthy(xavA64CspFxkP(b, gcs))) {
		return alSym("fxk")
	} else if (alTruthy(xavA64CspGcSafeP(a, gcs)) && alTruthy(xavA64CspGcSafeP(b, gcs))) {
		return alSym("gcok")
	} else if ((alTruthy(xavA64CspGcSafeP(a, gcs)) ||
			alEq(a, alSym("eroot")) ||
			(pairp(a) && alEq(alHead(a), alSym("e")) && (alTail(a) >= 19) && (alTail(a) <= 22))) &&
		(alTruthy(xavA64CspGcSafeP(b, gcs)) ||
			alEq(b, alSym("eroot")) ||
			(pairp(b) && alEq(alHead(b), alSym("e")) && (alTail(b) >= 19) && (alTail(b) <= 22)))) {
		return alSym("eroot")
	} else if (alTruthy(xavA64CspDpJoinP(a, gcs)) || alTruthy(xavA64CspDpJoinP(b, gcs))) {
		return alSym("dp")
	} else {
		return alSym("unk")
	}
}

// True for a word no path makes a heap pointer: nil, t, a fixnum constant, a `b1` value or tag-0 fixnum (`gcs` maps
// their names to `b1`/`tag0`, xav-a64-csp-gc-names), `tag0`, or `fxk` (a join of such words).
// local
func xavA64CspFxkP(x any, gcs map[any]any) bool {
	if (alEq(x, alSym("fxk")) || alEq(x, alSym("tag0"))) {
		return true
	} else if (!pairp(x)) {
		return nil
	} else if alEq(alHead(x), alSym("f0")) {
		return true
	} else if alEq(alHead(x), alSym("csel")) {
		return (alTruthy(xavA64CspFxkP(nth(1, x), gcs)) && alTruthy(xavA64CspFxkP(nth(2, x), gcs)))
	} else if alEq(alHead(x), alSym("k")) {
		return ((alTail(x) == 7) || (alTail(x) == 15) || ((alTail(x) & 7) == 0))
	} else if alTruthy(member(alHead(x), []any{alSym("v"), alSym("w")})) {
		return (pairp(xavA64CspTnames(x)) &&
			alTruthy(xavListFold(
				func(acc bool, nm any) bool {
					return (alTruthy(acc) &&
						(!(member(alMapGetOr(gcs, nm, nil), []any{alSym("b1"), alSym("tag0")}) == nil)))
				},
				true,
				xavA64CspTnames(x),
			)))
	} else {
		return nil
	}
}

// True for a token a GC slot may hold: nil or a fixnum constant, `gcok`, `fxk`, `tag0`, or a value whose name is in `gcs`
// (`val`, `b1`, and `tag0` values by identity class, xav-a64-csp-gc-names).
// local
func xavA64CspGcSafeP(x any, gcs map[any]any) bool {
	if (alEq(x, alSym("gcok")) || alEq(x, alSym("fxk")) || alEq(x, alSym("tag0"))) {
		return true
	} else if (!pairp(x)) {
		return nil
	} else if alEq(alHead(x), alSym("f0")) {
		return true
	} else if alEq(alHead(x), alSym("csel")) {
		return (alTruthy(xavA64CspGcSafeP(nth(1, x), gcs)) && alTruthy(xavA64CspGcSafeP(nth(2, x), gcs)))
	} else if alEq(alHead(x), alSym("k")) {
		return ((alTail(x) == 7) || (alTail(x) == 15) || ((alTail(x) & 7) == 0))
	} else if alTruthy(member(alHead(x), []any{alSym("v"), alSym("w")})) {
		return xavListFold(
			func(acc bool, nm any) bool {
				return (alTruthy(acc) || alHas(gcs, nm))
			},
			nil,
			xavA64CspTnames(x),
		)
	} else {
		return nil
	}
}

// Value names of a value token: `(v . NAME)` / `(w . NAME)` / `(f0 . NAME)` (strong / weak / tag-000), or
// `(kind . (NAME ...))` for the several SSA values whose bits one word holds; nil for any other token.
// local
func xavA64CspTnames(x any) []any {
	if (!(pairp(x) &&
		(alEq(alHead(x), alSym("v")) || alEq(alHead(x), alSym("w")) || alEq(alHead(x), alSym("f0"))))) {
		return nil
	} else if stringp(alTail(x)) {
		return []any{alTail(x)}
	} else {
		return alTail(x)
	}
}

// Value token of kind `kind` over the names `ns` (deduplicated and sorted, so equal sets are equal tokens), `unk` when
// empty.
// local
func xavA64CspTmk(kind any, ns []any) any {
	ss := xavListFold(
		func(acc []any, nm any) []any {
			return xavA64CspSins(acc, nm)
		},
		nil,
		ns,
	)
	if (ss == nil) {
		return alSym("unk")
	} else if (alTail(ss) == nil) {
		return alCons(kind, alHead(ss))
	} else {
		return alCons(kind, ss)
	}
}

// Sorted string list `xs` with `nm` inserted once.
// local
func xavA64CspSins(xs []any, nm any) []any {
	if (xs == nil) {
		return []any{nm}
	} else if alEqual(alHead(xs), nm) {
		return xs
	} else if alTruthy(xavA64CspStrLt(nm, alHead(xs), 0)) {
		return alCons(nm, xs)
	} else {
		return alCons(alHead(xs), xavA64CspSins(alTail(xs), nm))
	}
}

// True when string `a` sorts before `b` (bytewise from `i`, a prefix first).
// local
func xavA64CspStrLt(a string, b string, i int64) bool {
	if (i >= alLen(b)) {
		return nil
	} else if (i >= alLen(a)) {
		return true
	} else if (alAt(a, i) < alAt(b, i)) {
		return true
	} else if (alAt(a, i) > alAt(b, i)) {
		return nil
	} else {
		return xavA64CspStrLt(a, b, alWrap((i + 1)))
	}
}

// Names of `a` also in `b`.
// local
func xavA64CspTinter(a []any, b []any) []any {
	return xavListFold(
		func(acc []any, nm any) []any {
			if alTruthy(member(nm, b)) {
				return alCons(nm, acc)
			} else {
				return acc
			}
		},
		nil,
		a,
	)
}

// True when value token `x` names `nm`.
// local
func xavA64CspTokHasP(x any, nm any) bool {
	return (!(member(nm, xavA64CspTnames(x)) == nil))
}

// Entry state of a function: registers hold their entry values, x28 the TC base, x29 the frame base, frame unwritten.
// local
func xavA64CspStEntry() []any {
	return xavA64CspStFill(
		0,
		[]any{map[any]any{}, alSym("undef")},
		func(r int64) any {
			if (r == 29) {
				return alCons(alSym("f"), 0)
			} else if (r == 28) {
				return alCons(alSym("tc"), 0)
			} else if (r == 31) {
				return alSym("unk")
			} else {
				return alCons(alSym("e"), r)
			}
		},
	)
}

// State of a block reached only by the unwinder or an address (no CFG predecessor): every token unknown.
// local
func xavA64CspStUnknown() []any {
	return xavA64CspStFill(
		0,
		[]any{map[any]any{}, alSym("unk")},
		func(r int64) any {
			if (r == 29) {
				return alCons(alSym("f"), 0)
			} else if (r == 28) {
				return alCons(alSym("tc"), 0)
			} else {
				return alSym("unk")
			}
		},
	)
}

// 66-slot state with register `r < 64` set by `f` and the two frame slots `tail`, built from index `r`.
// local
func xavA64CspStFill(r int64, tail []any, f func(int64) any) []any {
	return alApply(vec, append(xavA64CspStRegs(63, f, nil), tail))
}

// Register tokens `f(0) .. f(r)` as a list.
// local
func xavA64CspStRegs(r int64, f func(int64) any, acc []any) []any {
	if (r < 0) {
		return acc
	} else {
		return xavA64CspStRegs(alWrap((r - 1)), f, alCons(f(r), acc))
	}
}

// Join of two states (slot by slot; frame words absent on one side read as its absent-word token).
// local
func xavA64CspStJoin(a []any, b []any, gcs map[any]any) []any {
	da := alAt(a, 65)
	db := alAt(b, 65)
	fa := alAt(a, 64)
	fb := alAt(b, 64)
	tda := alMapGetOr(fa, 1000000, alSym("unk"))
	tdb := alMapGetOr(fb, 1000000, alSym("unk"))
	fm := func() any {
		if (alEq(fa, fb) && alEqual(da, db)) {
			return fa
		} else {
			return alMapFold(func(m map[any]any, k int64, t1 any) map[any]any {
				if alHas(fb, k) {
					return m
				} else {
					j1 := xavA64CspTjoin(t1, func() any { if (k >= 1000000) { return tdb }; return db }(), gcs)
					if alEqual(j1, t1) {
						return m
					} else {
						return alNarrow[map[any]any](alPut(m, k, j1))
					}
				}
			}, alMapFold(func(m map[any]any, k int64, t2 any) map[any]any {
				t1 := alMapGetOr(fa, k, func() any { if (k >= 1000000) { return tda }; return da }())
				j1 := xavA64CspTjoin(t1, t2, gcs)
				if (alHas(fa, k) && alEqual(j1, t1)) {
					return m
				} else {
					return alNarrow[map[any]any](alPut(m, k, j1))
				}
			}, fa, fb), fa)
		}
	}()
	return alNarrow[[]any](alPut(alPut(xavA64CspRegJoin(a, b, 0, a, gcs), 64, fm), 65, xavA64CspTjoin(da, db, gcs)))
}

// `acc` with registers [r, 64) joined from `a` and `b`.
// local
func xavA64CspRegJoin(a []any, b []any, r int64, acc []any, gcs map[any]any) []any {
	if (r >= 64) {
		return acc
	} else if alEqual(alAt(a, r), alAt(b, r)) {
		return xavA64CspRegJoin(a, b, alWrap((r + 1)), acc, gcs)
	} else {
		return xavA64CspRegJoin(
			a,
			b,
			alWrap((r + 1)),
			alPut(acc, r, xavA64CspTjoin(alAt(a, r), alAt(b, r), gcs)),
			gcs,
		)
	}
}

// True when states `a` and `b` are equal.
// local
func xavA64CspStEqP(a []any, b []any) bool {
	return (alTruthy(xavA64CspRegEqP(a, b, 0)) &&
		alEqual(alAt(a, 65), alAt(b, 65)) &&
		(alLen(alAt(a, 64)) == alLen(alAt(b, 64))) &&
		alTruthy(alMapFold(func(ok bool, k int64, t1 any) bool {
			return (alTruthy(ok) && alEqual(t1, alMapGetOr(alAt(b, 64), k, alSym("none"))))
		}, true, alAt(a, 64))))
}

// True when the register slots [r, 64) of `a` and `b` are equal.
// local
func xavA64CspRegEqP(a []any, b []any, r int64) bool {
	if (r >= 64) {
		return true
	} else if (!(alEqual(alAt(a, r), alAt(b, r)))) {
		return nil
	} else {
		return xavA64CspRegEqP(a, b, alWrap((r + 1)))
	}
}

// State `st` renamed by the alist `pairs`, all at once. A `(from . to)` entry of value tokens adds the name of `to` to
// every word holding `from`'s name (the edge argument keeps its own: it may still be live); a token entry (`(e . r)`,
// the entry registers) replaces the token. A `(slot from . to)` entry names only register `slot`, when it holds
// `from`'s name or, for `from` = `(c . gc-names)` (a constant `val` argument, which the allocator may take from any
// register known to hold it), any GC-safe word, or, for `(sel . 0)`, a fresh word (the branchless select of two edges);
// else, the parameter not in its register, it acts like a plain entry. Every parameter name is first dropped from
// every word (it is redefined on this edge).
// local
func xavA64CspRename(st []any, pairs []any, gcs map[any]any) []any {
	if (pairs == nil) {
		return st
	} else {
		tn := func(pr any) any {
			if alTruthy(fixnump(alHead(pr))) {
				return alTail(alTail(alTail(pr)))
			} else {
				return alTail(alTail(pr))
			}
		}
		hits := xavListFold(
			func(m map[any]any, pr any) map[any]any {
				x := func() any {
					if (!alTruthy(fixnump(alHead(pr)))) {
						return nil
					} else if (alHead(pr) >= 0) {
						return alAt(st, alHead(pr))
					} else {
						return alMapGetOr(alAt(st, 64), alHead(pr), alAt(st, 65))
					}
				}()
				fr := func() any { if alTruthy(fixnump(alHead(pr))) { return alHead(alTail(pr)) }; return nil }()
				if (!alTruthy(fixnump(alHead(pr)))) {
					return m
				} else if (pairp(xavA64CspTnames(fr)) && alTruthy(xavA64CspTokHasP(x, alHead(xavA64CspTnames(fr))))) {
					return alNarrow[map[any]any](alPut(m, alHead(pr), tn(pr)))
				} else if (pairp(fr) && alEq(alHead(fr), alSym("c")) && alTruthy(xavA64CspGcSafeP(x, alTail(fr)))) {
					return alNarrow[map[any]any](alPut(m, alHead(pr), tn(pr)))
				} else if (pairp(fr) &&
					alEq(alHead(fr), alSym("sel")) &&
					alTruthy(xavA64CspSelMatchP(x, alTail(fr), gcs))) {
					return alNarrow[map[any]any](alPut(m, alHead(pr), tn(pr)))
				} else {
					return m
				}
			},
			map[any]any{},
			pairs,
		)
		ph := alMapFold(func(m map[any]any, k int64, x any) map[any]any {
			return alNarrow[map[any]any](alPut(m, x, true))
		}, map[any]any{}, hits)
		ent := xavListFold(
			func(acc any, pr any) any {
				fr := func() any { if alTruthy(fixnump(alHead(pr))) { return alHead(alTail(pr)) }; return alHead(pr) }()
				to_2 := func() any { if alTruthy(fixnump(alHead(pr))) { return alTail(alTail(pr)) }; return alTail(pr) }()
				fn := xavA64CspTnames(fr)
				if ((!alTruthy(fixnump(alHead(pr)))) &&
					pairp(fr) &&
					alTruthy(member(alHead(fr), []any{alSym("e"), alSym("k")}))) {
					return []any{alAt(acc, 0), alPut(alAt(acc, 1), fr, to_2), alAt(acc, 2)}
				} else if (fn == nil) {
					return []any{
						alAt(acc, 0),
						alAt(acc, 1),
						func() any { if pairp(to_2) { return alPut(alAt(acc, 2), alTail(to_2), true) }; return alAt(acc, 2) }(),
					}
				} else if (alTruthy(fixnump(alHead(pr))) && alHas(ph, alTail(to_2))) {
					return []any{alAt(acc, 0), alAt(acc, 1), alPut(alAt(acc, 2), alTail(to_2), true)}
				} else {
					return []any{
						alPut(alAt(acc, 0), alHead(fn), xavA64CspSins(alMapGetOr(alAt(acc, 0), alHead(fn), nil), alTail(to_2))),
						alAt(acc, 1),
						alPut(alAt(acc, 2), alTail(to_2), true),
					}
				}
			},
			[]any{map[any]any{}, map[any]any{}, map[any]any{}},
			pairs,
		)
		rn := func(x any) any {
			return xavA64CspRenTok(x, alAt(ent, 0), alAt(ent, 1), alAt(ent, 2), gcs)
		}
		s1 := alPut(xavA64CspStMapRegs(st, 0, rn), 64, alMapFold(func(m map[any]any, k int64, t1 any) map[any]any {
			return alNarrow[map[any]any](alPut(m, k, rn(t1)))
		}, map[any]any{}, alAt(st, 64)))
		return alMapFold(func(s2 []any, k int64, nm any) []any {
			if (k >= 0) {
				return alNarrow[[]any](alPut(s2, k, xavA64CspTokAdd(alAt(s2, k), nm)))
			} else {
				return alNarrow[[]any](alPut(s2, 64, alPut(alAt(s2, 64), k, xavA64CspTokAdd(alMapGetOr(alAt(s2, 64), k, alSym("unk")), nm))))
			}
		}, s1, hits)
	}
}

// Token `x` renamed (xav-a64-csp-rename): a replaced entry token, or a value token without the redefined names `tos`
// and with every name `gm` maps one of its names to (preserving `fxk`/`gcok` if the last name of a GC-safe word is
// dropped); any other token unchanged.
// local
func xavA64CspRenTok(x any, gm map[any]any, tm map[any]any, tos map[any]any, gcs map[any]any) any {
	ns := xavA64CspTnames(x)
	if (pairp(x) && alHas(tm, x)) {
		return alGet(tm, x)
	} else if (ns == nil) {
		return x
	} else {
		r := xavA64CspTmk(
			alHead(x),
			xavListFold(
				func(acc []any, nm any) []any {
					return append(
						alMapGetOr(gm, nm, nil),
						func() any { if alHas(tos, nm) { return acc }; return alCons(nm, acc) }(),
					)
				},
				nil,
				ns,
			),
		)
		if (!(alEq(r, alSym("unk")))) {
			return r
		} else if alTruthy(xavA64CspGcSafeP(x, gcs)) {
			return alSym("gcok")
		} else {
			return alSym("unk")
		}
	}
}

// Token `x` with the name `nm` added (a weak token of `nm` when `x` names no value).
// local
func xavA64CspTokAdd(x any, nm any) any {
	if pairp(xavA64CspTnames(x)) {
		return xavA64CspTmk(alHead(x), alCons(nm, xavA64CspTnames(x)))
	} else {
		return alCons(alSym("w"), nm)
	}
}

// True when tokens `a` and `b` share a value name.
// local
func xavA64CspSameValP(a any, b any) bool {
	return pairp(xavA64CspTinter(xavA64CspTnames(a), xavA64CspTnames(b)))
}

// `st` with every register token [r, 64) mapped through `f`, skipping vector copy when unchanged.
// local
func xavA64CspStMapRegs(st []any, r int64, f func(any) any) []any {
	if (r >= 64) {
		return st
	} else {
		v := alAt(st, r)
		nv := f(v)
		return xavA64CspStMapRegs(
			func() any { if alEq(nv, v) { return st }; return alPut(st, r, nv) }(),
			alWrap((r + 1)),
			f,
		)
	}
}

// Token of GPR operand `r` (`sp-p`: register 31 is sp, else the zero register).
// local
func xavA64CspGtok(st []any, r any, spP bool) any {
	if (!alTruthy(fixnump(r))) {
		return alSym("unk")
	} else if (r == 31) {
		if alTruthy(spP) {
			return alAt(st, 31)
		} else {
			return alCons(alSym("k"), 0)
		}
	} else if (r < 0) {
		return alSym("unk")
	} else {
		return alAt(st, r)
	}
}

// `st` with GPR `r` set to `x` (writes to register 31 as the zero register are dropped).
// local
func xavA64CspGset(st []any, r any, x any) []any {
	if (alTruthy(fixnump(r)) && (r >= 0) && (r < 31)) {
		return alNarrow[[]any](alPut(st, r, x))
	} else {
		return st
	}
}

// Token of `a + k` for a token `a`: frame addresses and constants offset exactly, `fpu` stays, tag-000 words plus a
// multiple of 8 stay `tag0`, others become fresh.
// local
func xavA64CspTadd(a any, k int64, fresh any) any {
	if (pairp(a) && alEq(alHead(a), alSym("f"))) {
		return alCons(alSym("f"), alWrap((alTail(a) + k)))
	} else if alEq(a, alSym("fpu")) {
		return alSym("fpu")
	} else if (pairp(a) && alEq(alHead(a), alSym("tc"))) {
		return alCons(alSym("tc"), alWrap((alTail(a) + k)))
	} else if alEq(a, alSym("tcu")) {
		return alSym("tcu")
	} else if (pairp(a) && alEq(alHead(a), alSym("k"))) {
		return alCons(alSym("k"), alWrap((alTail(a) + k)))
	} else if (alEq(a, alSym("tag0")) && ((k & 7) == 0)) {
		return alSym("tag0")
	} else {
		return fresh
	}
}

// Token of a register add / subtract of tokens `a` and `b`: frame/TC address plus constant exact, any other mix with a
// frame/TC address `fpu`/`tcu`, two constants folded, two tag-000 words stay `tag0`, anything else fresh.
// local
func xavA64CspTaddR(a any, b any, subP bool, fresh any, gcs map[any]any) any {
	kc := func(x any) bool {
		return (pairp(x) && alEq(alHead(x), alSym("k")))
	}
	if (alTruthy(kc(b)) && (!alTruthy(kc(a)))) {
		return xavA64CspTadd(
			a,
			func() any { if alTruthy(subP) { return alWrap((0 - alTail(b))) }; return alTail(b) }(),
			func() any {
				if alTruthy(xavA64CspFrameTokP(a)) {
					return alSym("fpu")
				} else if alTruthy(xavA64CspTcTokP(a)) {
					return alSym("tcu")
				} else {
					return fresh
				}
			}(),
		)
	} else if (alTruthy(kc(a)) &&
		(!alTruthy(subP)) &&
		(alTruthy(xavA64CspFrameTokP(b)) || alTruthy(xavA64CspTcTokP(b)))) {
		return xavA64CspTadd(
			b,
			alTail(a),
			func() any { if alTruthy(xavA64CspFrameTokP(b)) { return alSym("fpu") }; return alSym("tcu") }(),
		)
	} else if (alTruthy(kc(a)) && alTruthy(kc(b))) {
		return alCons(alSym("k"), func() any { if alTruthy(subP) { return alWrap((alTail(a) - alTail(b))) }; return alWrap((alTail(a) + alTail(b))) }())
	} else if (alTruthy(xavA64CspFrameTokP(a)) || alTruthy(xavA64CspFrameTokP(b))) {
		return alSym("fpu")
	} else if (alTruthy(xavA64CspTcTokP(a)) || alTruthy(xavA64CspTcTokP(b))) {
		return alSym("tcu")
	} else if (alTruthy(xavA64CspTag0P(a, gcs)) && alTruthy(xavA64CspTag0P(b, gcs))) {
		return alSym("tag0")
	} else {
		return fresh
	}
}

// State after a fresh write of every GPR of mask `wm` and FP register of mask `fm` by instruction `j`, fresh tokens
// becoming `fpu`/`tcu` when a source operand (`src` GPR mask) is a frame/TC address or `(dp . j)` when `dp-p` holds.
// local
func xavA64CspWriteFresh(st []any, wm int64, fm int64, j int64, src int64, dpP bool) []any {
	x := func() any {
		if alTruthy(xavA64CspMaskFrameP(st, src, 0)) {
			return alSym("fpu")
		} else if alTruthy(xavA64CspMaskTcP(st, src, 0)) {
			return alSym("tcu")
		} else if alTruthy(dpP) {
			return alCons(alSym("dp"), j)
		} else {
			return alCons(alSym("i"), j)
		}
	}()
	return xavA64CspFreshLoop(
		xavA64CspFreshLoop(st, wm, 0, 31, 0, x),
		fm,
		0,
		32,
		32,
		func() any { if alTruthy(dpP) { return alCons(alSym("dp"), j) }; return alCons(alSym("i"), j) }(),
	)
}

// True when a GPR of mask `m` (from `r`) holds a frame address token.
// local
func xavA64CspMaskFrameP(st []any, m int64, r int64) bool {
	if (r >= 31) {
		return nil
	} else if ((!((m & xavBit(r)) == 0)) && alTruthy(xavA64CspFrameTokP(alAt(st, r)))) {
		return true
	} else {
		return xavA64CspMaskFrameP(st, m, alWrap((r + 1)))
	}
}

// `st` with slot `base + r` set to `x` for every bit `r < lim` of mask `m` (a fresh `(i . J)` / `(dp . J)` made
// distinct per slot, `(tag . 64 J + slot)`, since the written registers hold different words).
// local
func xavA64CspFreshLoop(st []any, m int64, r int64, lim int64, base int64, x any) []any {
	if ((r >= lim) || (m == 0)) {
		return st
	} else if ((m & xavBit(r)) == 0) {
		return xavA64CspFreshLoop(st, m, alWrap((r + 1)), lim, base, x)
	} else {
		return xavA64CspFreshLoop(
			alPut(st, alWrap((base + r)), func() any { if (pairp(x) && (alEq(alHead(x), alSym("i")) || alEq(alHead(x), alSym("dp")))) { return alCons(alHead(x), alWrap((alWrap((alTail(x) * 64)) + alWrap((base + r))))) }; return x }()),
			alWrap((m - xavBit(r))),
			alWrap((r + 1)),
			lim,
			base,
			x,
		)
	}
}

// Frame word map `fm` after a store of bytes [lo, hi): every overlapped word dropped, then the aligned 8-byte words
// of `ws` (`(off . token)`) written.
// local
func xavA64CspFmStore(fm map[any]any, lo int64, hi int64, ws []any) map[any]any {
	m1 := func() any {
		if (alLen(fm) < alWrap((hi - lo))) {
			return alMapFold(func(m map[any]any, k int64, t1 any) map[any]any {
				if ((k < hi) && (alWrap((k + 8)) > lo)) {
					return m
				} else {
					return alNarrow[map[any]any](alPut(m, k, t1))
				}
			}, map[any]any{}, fm)
		} else {
			return xavA64CspFmDel(fm, alWrap((lo - 7)), hi)
		}
	}()
	return xavListFold(
		func(m map[any]any, w any) map[any]any {
			return alNarrow[map[any]any](alPut(m, alHead(w), alTail(w)))
		},
		m1,
		ws,
	)
}

// `m` without the word keys [k, hi) (the words a store of [k + 7, hi) overlaps).
// local
func xavA64CspFmDel(m map[any]any, k int64, hi int64) map[any]any {
	if (k >= hi) {
		return m
	} else {
		return xavA64CspFmDel(
			func() any { if alHas(m, k) { return alDel(m, k) }; return m }(),
			alWrap((k + 1)),
			hi,
		)
	}
}

// State after store `ins` at `j` through a frame base of offset `o` (its span from xav-a64-csp-store-span): 8-byte X
// and D words take their source tokens, nil-vector Q words the vector's constant, partial and other words fresh.
// local
func xavA64CspStepStore(st []any, ins []any, j int64, o int64, cx []any) []any {
	sp := xavA64CspStoreSpan(ins)
	lo := alWrap((o + alHead(alTail(sp))))
	hi := alWrap((o + alTail(alTail(sp))))
	op := alHead(ins)
	fr := alCons(alSym("i"), alWrap((alWrap((j * 64)) + 62)))
	ws := func() any {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("stur-x"), alSym("str-x"):
			return []any{alCons(lo, xavA64CspGtok(st, xavI1(ins), nil))}
		case alSym("stur-d"), alSym("str-d"):
			return []any{alCons(lo, alAt(st, alWrap((32 + xavI1(ins)))))}
		case alSym("stp-off"):
			return []any{
				alCons(lo, xavA64CspGtok(st, xavI1(ins), nil)),
				alCons(alWrap((lo + 8)), xavA64CspGtok(st, xavI2(ins), nil)),
			}
		case alSym("stp-d-off"):
			return []any{
				alCons(lo, alAt(st, alWrap((32 + xavI1(ins))))),
				alCons(alWrap((lo + 8)), alAt(st, alWrap((32 + xavI2(ins))))),
			}
		case alSym("stur-q"), alSym("str-q"):
			q := xavA64CspQtok(alAt(st, alWrap((32 + xavI1(ins)))), fr, alAt(cx, 2), alAt(cx, 6))
			return []any{alCons(lo, q), alCons(alWrap((lo + 8)), q)}
		case alSym("stp-q-off"):
			q1 := xavA64CspQtok(alAt(st, alWrap((32 + xavI1(ins)))), fr, alAt(cx, 2), alAt(cx, 6))
			q2 := xavA64CspQtok(alAt(st, alWrap((32 + xavI2(ins)))), fr, alAt(cx, 2), alAt(cx, 6))
			return []any{
				alCons(lo, q1),
				alCons(alWrap((lo + 8)), q1),
				alCons(alWrap((lo + 16)), q2),
				alCons(alWrap((lo + 24)), q2),
			}
		default:
			return xavA64CspFreshWords(lo, hi, fr)
		}
	}()
	return alNarrow[[]any](alPut(st, 64, xavA64CspFmStore(alAt(st, 64), lo, hi, ws)))
}

// Fresh tokens for the aligned words of a partial store of [lo, hi) that lie fully inside it (none for a sub-word).
// local
func xavA64CspFreshWords(lo int64, hi int64, fr any) []any {
	if (((alWrap((0 - lo)) & 7) == 0) && (alWrap((hi - lo)) >= 8)) {
		return []any{alCons(lo, fr)}
	} else {
		panic("non-exhaustive")
	}
}

// State after a call at `j`: the result registers `x0 .. x(g-1)` and `d0 .. d(f-1)` fresh, every other caller-saved
// register (`x0..x18`, `x30`, `d0..d7`, `d16..d31`) clobbered; at a safepoint (`sp-p`) every `val` token outside the
// root registers and the GC footprint (`nn` slots) turns stale.
// local
func xavA64CspStepCall(st []any, j int64, g int64, f int64, spP bool, vt any, nn int64, raw map[any]any) []any {
	s1 := xavA64CspClobRange(st, 0, 19, g, j)
	s2a := alPut(xavA64CspClobRange(xavA64CspClobRange(s1, 32, 40, alWrap((32 + f)), j), 48, 64, 0, j), 30, alSym("clob"))
	td := func() any { if (alTruthy(spP) && mapp(vt)) { return alSym("stale") }; return alSym("clob") }()
	s2 := alPut(s2a, 64, alPut(alMapFold(func(m map[any]any, k int64, t1 any) map[any]any {
		return alNarrow[map[any]any](alPut(m, k, func() any { if (k >= 1000000) { return td }; return t1 }()))
	}, map[any]any{}, alAt(s2a, 64)), 1000000, td))
	if (alTruthy(spP) && mapp(vt)) {
		return xavA64CspStale(s2, vt, nn, raw)
	} else {
		return s2
	}
}

// `st` with slots [r, e) clobbered, except the slots below `keep`, which become fresh results of `j` (one distinct
// token per result register).
// local
func xavA64CspClobRange(st []any, r int64, e int64, keep int64, j int64) []any {
	if (r >= e) {
		return st
	} else {
		return xavA64CspClobRange(
			alPut(st, r, func() any { if (r < keep) { return alCons(alSym("i"), alWrap((alWrap((j * 64)) + r))) }; return alSym("clob") }()),
			alWrap((r + 1)),
			e,
			keep,
			j,
		)
	}
}

// True for a value token naming a value whose AIR type (`vt`) is `val`, unless a name of it is in `raw` (an identity
// class only raw members of which, `l.val.bits` copies, live across the call, or a pointer-free one: the token's bits,
// which all its names share, stay a raw word).
// local
func xavA64CspValTokP(x any, vt map[any]any, raw map[any]any) bool {
	return ((!(pairp(x) && alEq(alHead(x), alSym("f0")))) &&
		alTruthy(xavListFold(
			func(acc bool, nm any) bool {
				return (alTruthy(acc) || alEqual(alMapGetOr(vt, nm, "val"), "val"))
			},
			nil,
			xavA64CspTnames(x),
		)) &&
		(!(alTruthy(xavListFold(
			func(acc bool, nm any) bool {
				return (alTruthy(acc) || alHas(raw, nm))
			},
			nil,
			xavA64CspTnames(x),
		)))))
}

// Safepoint invalidation: `val` tokens and GC-safe words of unknown value (`gcok`, a `val` a join lost the name of) in
// `x23..x25`, FP registers and frame words outside the GC footprint become `stale` (the collector moves the object and
// updates only roots and GC slots); reading a stale word is rejected like a clobbered one (xav-a64-csp-clob-read-err).
// local
func xavA64CspStale(st []any, vt map[any]any, nn int64, raw map[any]any) []any {
	s1 := xavA64CspStaleRegs(st, vt, 23, 26, raw)
	s2 := xavA64CspStaleDpRegs(xavA64CspStaleRegs(s1, vt, 32, 64, raw), 19, 23)
	return alNarrow[[]any](alPut(s2, 64, alMapFold(func(m map[any]any, k int64, t1 any) map[any]any {
		return alNarrow[map[any]any](alPut(m, k, func() any {
			if (alTruthy(xavA64CspStaleTokP(t1, vt, raw)) &&
				(!(alTruthy(xavA64CspInFpP(k, nn)))) &&
				(k < 1000000)) {
				return alSym("stale")
			} else {
				return t1
			}
		}()))
	}, map[any]any{}, alAt(s2, 64))))
}

// `st` with the `val`, `gcok`, and entry-root tokens of slots [r, e) stale.
// local
func xavA64CspStaleRegs(st []any, vt map[any]any, r int64, e int64, raw map[any]any) []any {
	if (r >= e) {
		return st
	} else if alTruthy(xavA64CspStaleTokP(alAt(st, r), vt, raw)) {
		return xavA64CspStaleRegs(alPut(st, r, alSym("stale")), vt, alWrap((r + 1)), e, raw)
	} else {
		return xavA64CspStaleRegs(st, vt, alWrap((r + 1)), e, raw)
	}
}

// State after instruction `ins` at `j` (`cx` = `(vec defs calls vt nn names raw)`: def anchors `j -> ((name . slot)
// ...)`, call facts `j -> (g f sp-p)`, fresh-word names of xav-a64-csp-move-names, the raw roots of each safepoint call,
// xav-a64-csp-raw-roots), before its def anchors are applied (xav-a64-csp-step).
// local
func xavA64CspStepRaw(st []any, ins []any, j int64, cx []any) []any {
	op := alHead(ins)
	d := xavI1(ins)
	fr := alCons(alSym("i"), alWrap((alWrap((j * 64)) + 63)))
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("lbl"):
		if (alAt(cx, 2) == nil) {
			return st
		} else {
			return alNarrow[[]any](alPut(alPut(st, 16, alSym("clob")), 17, alSym("clob")))
		}
	case alSym("mov-rr"):
		if (alEqual(d, 29) && alEqual(xavI2(ins), 31)) {
			return alNarrow[[]any](alPut(alPut(st, 29, alCons(alSym("f"), 0)), 31, alCons(alSym("f"), 0)))
		} else if alEqual(d, 31) {
			return alNarrow[[]any](alPut(st, 31, xavA64CspGtok(st, xavI2(ins), true)))
		} else {
			return xavA64CspGset(st, d, xavA64CspGtok(st, xavI2(ins), true))
		}
	case alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"):
		k := func() any { if alTruthy(member(op, []any{alSym("add-i12"), alSym("sub-i12")})) { return alWrap((xavI3(ins) * 4096)) }; return xavI3(ins) }()
		src := xavA64CspGtok(st, xavI2(ins), true)
		x0 := xavA64CspTadd(
			src,
			func() any { if alTruthy(member(op, []any{alSym("sub-i"), alSym("sub-i12"), alSym("subs-i")})) { return alWrap((0 - k)) }; return k }(),
			fr,
		)
		x := func() any {
			if (alEqual(x0, fr) && ((k & 7) == 0) && alTruthy(xavA64CspTag0P(src, alAt(cx, 6)))) {
				return alSym("tag0")
			} else if (alEqual(x0, fr) && alTruthy(xavA64CspPtrSrcP(src, alAt(cx, 2), alAt(cx, 6)))) {
				return alCons(alSym("dp"), alTail(fr))
			} else {
				return x0
			}
		}()
		if alEqual(d, 31) {
			return alNarrow[[]any](alPut(st, 31, x))
		} else {
			return xavA64CspGset(st, d, x)
		}
	case alSym("add-r"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"):
		a := xavA64CspGtok(st, xavI2(ins), nil)
		b := xavA64CspGtok(st, xavI3(ins), nil)
		x0 := xavA64CspTaddR(a, b, member(op, []any{alSym("sub-r"), alSym("subs-r")}), fr, alAt(cx, 6))
		x := func() any {
			if (alEqual(x0, fr) &&
				(alTruthy(xavA64CspPtrSrcP(a, alAt(cx, 2), alAt(cx, 6))) ||
					alTruthy(xavA64CspPtrSrcP(b, alAt(cx, 2), alAt(cx, 6))))) {
				return alCons(alSym("dp"), alTail(fr))
			} else {
				return x0
			}
		}()
		return xavA64CspGset(st, d, x)
	case alSym("mul"):
		a := xavA64CspGtok(st, xavI2(ins), nil)
		b := xavA64CspGtok(st, xavI3(ins), nil)
		if ((!alTruthy(xavA64CspFrameTokP(a))) &&
			(!alTruthy(xavA64CspFrameTokP(b))) &&
			(!alTruthy(xavA64CspTcTokP(a))) &&
			(!alTruthy(xavA64CspTcTokP(b))) &&
			(!(alTruthy(xavA64CspPtrSrcP(a, alAt(cx, 2), alAt(cx, 6))))) &&
			(!(alTruthy(xavA64CspPtrSrcP(b, alAt(cx, 2), alAt(cx, 6))))) &&
			(alTruthy(xavA64CspTag0P(a, alAt(cx, 6))) || alTruthy(xavA64CspTag0P(b, alAt(cx, 6))))) {
			return xavA64CspGset(st, d, alSym("tag0"))
		} else {
			return xavA64CspStepMem(st, ins, j, cx)
		}
	case alSym("adr-ldr-x"):
		sym := xavI2(ins)
		if alEqual(sym, "rt_val_t") {
			return xavA64CspGset(st, d, alCons(alSym("k"), 15))
		} else if (stringp(sym) &&
			(alEqual(sym, "rt_val_empty_str") ||
				alTruthy(xavStrStartsWithP(sym, "xsym_")) ||
				alTruthy(xavStrStartsWithP(sym, "xq_")) ||
				alTruthy(xavStrStartsWithP(sym, "xbig_")))) {
			return xavA64CspGset(st, d, alSym("gcok"))
		} else {
			return xavA64CspStepMem(st, ins, j, cx)
		}
	case alSym("adr-lbl-add"):
		sym := xavI2(ins)
		if (stringp(sym) && alTruthy(xavStrStartsWithP(sym, "xstr_")) && alEqual(xavI3(ins), 2)) {
			return xavA64CspGset(st, d, alSym("gcok"))
		} else {
			return xavA64CspStepMem(st, ins, j, cx)
		}
	case alSym("movz"):
		return xavA64CspGset(st, d, alCons(alSym("k"), alWrap(alShl(xavI2(ins), alWrap((16 * xavI3(ins)))))))
	case alSym("movn"):
		return xavA64CspGset(
			st,
			d,
			alCons(alSym("k"), alWrap((-1 - alWrap(alShl(xavI2(ins), alWrap((16 * xavI3(ins)))))))),
		)
	case alSym("ubfm"):
		c := xavA64CspGtok(st, xavI2(ins), nil)
		if ((!alTruthy(xavA64CspFrameTokP(c))) &&
			(!alTruthy(xavA64CspTcTokP(c))) &&
			(!(alTruthy(xavA64CspPtrSrcP(c, alAt(cx, 2), alAt(cx, 6))))) &&
			alTruthy(fixnump(xavI3(ins))) &&
			alTruthy(fixnump(xavI4(ins))) &&
			(xavI3(ins) == alWrap((xavI4(ins) + 1))) &&
			(xavI4(ins) <= 60)) {
			return xavA64CspGset(st, d, alSym("tag0"))
		} else {
			return xavA64CspStepMem(st, ins, j, cx)
		}
	case alSym("csel"):
		return xavA64CspGset(
			st,
			d,
			xavA64CspCselTok(
				xavA64CspGtok(st, xavI2(ins), nil),
				xavA64CspGtok(st, xavI3(ins), nil),
				alAt(cx, 6),
			),
		)
	case alSym("csneg"):
		a := xavA64CspGtok(st, xavI2(ins), nil)
		b := xavA64CspGtok(st, xavI3(ins), nil)
		if ((!alTruthy(xavA64CspFrameTokP(b))) &&
			(!alTruthy(xavA64CspTcTokP(b))) &&
			(!(alTruthy(xavA64CspPtrSrcP(b, alAt(cx, 2), alAt(cx, 6))))) &&
			alTruthy(xavA64CspTag0P(b, alAt(cx, 6)))) {
			return xavA64CspGset(st, d, xavA64CspCselTok(a, alSym("tag0"), alAt(cx, 6)))
		} else {
			return xavA64CspStepMem(st, ins, j, cx)
		}
	case alSym("orr-r-lsl"), alSym("add-r-lsl"), alSym("sub-r-lsl"), alSym("eor-r-lsl"), alSym("and-r-lsl"):
		a := xavA64CspGtok(st, xavI2(ins), nil)
		b := xavA64CspGtok(st, xavI3(ins), nil)
		sh := xavI4(ins)
		if ((!alTruthy(xavA64CspFrameTokP(a))) &&
			(!alTruthy(xavA64CspFrameTokP(b))) &&
			(!alTruthy(xavA64CspTcTokP(a))) &&
			(!alTruthy(xavA64CspTcTokP(b))) &&
			(!(alTruthy(xavA64CspPtrSrcP(a, alAt(cx, 2), alAt(cx, 6))))) &&
			(!(alTruthy(xavA64CspPtrSrcP(b, alAt(cx, 2), alAt(cx, 6))))) &&
			alTruthy(fixnump(sh)) &&
			(sh >= 0) &&
			(sh < 64)) {
			if ((alEq(op, alSym("add-r-lsl")) || alEq(op, alSym("sub-r-lsl"))) &&
				pairp(a) &&
				alEq(alHead(a), alSym("k")) &&
				pairp(b) &&
				alEq(alHead(b), alSym("k")) &&
				(sh < 60)) {
				return xavA64CspGset(
					st,
					d,
					alCons(alSym("k"), func() any { if alEq(op, alSym("add-r-lsl")) { return alWrap((alTail(a) + alWrap(alShl(alTail(b), sh)))) }; return alWrap((alTail(a) - alWrap(alShl(alTail(b), sh)))) }()),
				)
			} else if (((sh >= 3) || alTruthy(xavA64CspTag0P(b, alAt(cx, 6)))) &&
				(alEq(op, alSym("and-r-lsl")) || alTruthy(xavA64CspTag0P(a, alAt(cx, 6))))) {
				return xavA64CspGset(st, d, alSym("tag0"))
			} else {
				return xavA64CspStepMem(st, ins, j, cx)
			}
		} else {
			return xavA64CspStepMem(st, ins, j, cx)
		}
	case alSym("and-bm"), alSym("orr-bm"), alSym("eor-bm"):
		c := xavA64CspGtok(st, xavI2(ins), nil)
		if (alEq(op, alSym("and-bm")) &&
			(!alTruthy(xavA64CspFrameTokP(c))) &&
			(!alTruthy(xavA64CspTcTokP(c))) &&
			(!(alTruthy(xavA64CspPtrSrcP(c, alAt(cx, 2), alAt(cx, 6))))) &&
			alTruthy(fixnump(xavI3(ins))) &&
			alTruthy(fixnump(xavI4(ins))) &&
			(xavI3(ins) > 0) &&
			(xavI3(ins) <= 61) &&
			(xavI4(ins) < xavI3(ins))) {
			return xavA64CspGset(st, d, alSym("tag0"))
		} else if (pairp(c) &&
			alEq(alHead(c), alSym("k")) &&
			alEqual(xavI3(ins), 0) &&
			alTruthy(fixnump(xavI4(ins))) &&
			(xavI4(ins) >= 0) &&
			(xavI4(ins) < 60)) {
			m := alWrap((alWrap(alShl(1, alWrap((xavI4(ins) + 1)))) - 1))
			return xavA64CspGset(
				st,
				d,
				alCons(alSym("k"), func() any {
					__xar_case_k_2 := op
					switch __xar_case_k_2 {
					case alSym("and-bm"):
						return (alTail(c) & m)
					case alSym("orr-bm"):
						return ((alTail(c) & alWrap((-1 - m))) | m)
					default:
						return (alTail(c) ^ m)
					}
				}()),
			)
		} else {
			return xavA64CspStepMem(st, ins, j, cx)
		}
	case alSym("orr-r"), alSym("eor-r"), alSym("and-r"), alSym("madd"), alSym("msub"), alSym("neg-r"), alSym("lslv"):
		s1 := xavA64CspStepTag0(st, ins, d, alAt(cx, 2), alAt(cx, 6))
		if (s1 == nil) {
			return xavA64CspStepMem(st, ins, j, cx)
		} else {
			return s1
		}
	case alSym("movk"):
		c := xavA64CspGtok(st, d, nil)
		return xavA64CspGset(
			st,
			d,
			func() any {
				if (pairp(c) && alEq(alHead(c), alSym("k"))) {
					return alCons(alSym("k"), (alWrap((alTail(c) - (alTail(c) & alWrap(alShl(65535, alWrap((16 * xavI3(ins)))))))) | alWrap(alShl(xavI2(ins), alWrap((16 * xavI3(ins)))))))
				} else if alTruthy(xavA64CspFrameTokP(c)) {
					return alSym("fpu")
				} else if alTruthy(xavA64CspTcTokP(c)) {
					return alSym("tcu")
				} else if alTruthy(xavA64CspPtrSrcP(c, alAt(cx, 2), alAt(cx, 6))) {
					return alCons(alSym("dp"), alTail(fr))
				} else {
					return fr
				}
			}(),
		)
	case alSym("fmov-dd"):
		return alNarrow[[]any](alPut(st, alWrap((32 + d)), alAt(st, alWrap((32 + xavI2(ins))))))
	case alSym("fmov-xd"):
		return xavA64CspGset(st, d, alAt(st, alWrap((32 + xavI2(ins)))))
	case alSym("fmov-dx"):
		return alNarrow[[]any](alPut(st, alWrap((32 + d)), xavA64CspGtok(st, xavI2(ins), nil)))
	case alSym("v-dup-gpr"):
		return alNarrow[[]any](alPut(st, alWrap((32 + xavI2(ins))), func() any {
			c := xavA64CspGtok(st, xavI3(ins), nil)
			if (pairp(c) && alEq(alHead(c), alSym("k"))) {
				return c
			} else if alTruthy(xavA64CspFrameTokP(c)) {
				return alSym("fpu")
			} else if alTruthy(xavA64CspTcTokP(c)) {
				return alSym("tcu")
			} else if alTruthy(xavA64CspPtrSrcP(c, alAt(cx, 2), alAt(cx, 6))) {
				return alCons(alSym("dp"), alTail(fr))
			} else {
				return fr
			}
		}()))
	case alSym("bl"), alSym("blr"):
		ci := alMapGetOr(alAt(cx, 1), j, []any{8, 8, true})
		s3 := xavA64CspStepCall(
			st,
			j,
			nth(0, ci),
			nth(1, ci),
			nth(2, ci),
			alAt(cx, 2),
			alAt(cx, 3),
			alMapGetOr(alAt(cx, 5), j, map[any]any{}),
		)
		if (alEq(op, alSym("bl")) && alTruthy(xavA64CspRtValRetP(xavI1(ins)))) {
			return alNarrow[[]any](alPut(s3, 0, alSym("gcok")))
		} else {
			return s3
		}
	case alSym("stp-pre"):
		return xavA64CspStepStpPre(st, ins)
	case alSym("ldp-post"):
		return xavA64CspStepLdpPost(st, ins, j, cx)
	case alSym("add-ext"), alSym("sub-ext"):
		if alEqual(d, 31) {
			return alNarrow[[]any](alPut(st, 31, xavA64CspTaddR(
				xavA64CspGtok(st, xavI2(ins), true),
				xavA64CspGtok(st, xavI3(ins), nil),
				alEq(op, alSym("sub-ext")),
				alSym("unk"),
				alAt(cx, 6),
			)))
		} else {
			src := xavA64GprValReadMask(ins)
			return xavA64CspWriteFresh(
				st,
				xavA64GprWriteMask(ins),
				0,
				j,
				src,
				xavA64CspMaskPtrP(st, src, 0, alAt(cx, 2), alAt(cx, 6)),
			)
		}
	default:
		return xavA64CspStepMem(st, ins, j, cx)
	}
}

// State after instruction `ins` at `j` with its checked def anchors applied: each `(token slot . root-p)` writes the token
// into the slot (the anchor of an identity-class root first drops the name from every older copy).
// An anchor on a register move or frame reload (xav-a64-csp-copy-src) also names the copied bits: when the source held a fresh word `(i . J)`, every copy of
// that word takes the value's token (a pass may compute a value into a scratch register and move it to the RA's
// register later, keeping a copy); when the source holds another AIR value, the move copies that value and the anchor
// claim is dropped (conservative: the claimed value is then just not held there).
// local
func xavA64CspStep(st []any, ins []any, j int64, cx []any) []any {
	s0 := xavA64CspStepRaw(st, ins, j, cx)
	nm := alMapGetOr(alAt(cx, 4), j, nil)
	s1 := func() any {
		if (nm == nil) {
			return s0
		} else {
			return xavListFold(
				func(s []any, pr any) []any {
					return xavA64CspSubstTok(xavA64CspKill(s, alTail(alTail(pr)), alAt(cx, 6)), alHead(pr), alTail(pr))
				},
				s0,
				nm,
			)
		}
	}()
	return xavListFold(
		func(s []any, d any) []any {
			sl := alHead(alTail(d))
			src := xavA64CspCopySrc(st, ins, sl)
			tk := func() any {
				if (alTruthy(xavA64CspTag0P(alAt(s0, sl), alAt(cx, 6))) &&
					pairp(alHead(d)) &&
					alTruthy(member(alHead(alHead(d)), []any{alSym("v"), alSym("w")}))) {
					return alCons(alSym("f0"), alTail(alHead(d)))
				} else {
					return alHead(d)
				}
			}()
			if (alTruthy(xavA64CspFrameTokP(alAt(s0, sl))) || alTruthy(xavA64CspTcTokP(alAt(s0, sl)))) {
				return s
			} else if pairp(xavA64CspTnames(src)) {
				return s
			} else if (pairp(src) && alEq(alHead(src), alSym("i"))) {
				return xavA64CspSubstTok(
					alPut(xavA64CspKillIf(s, alTail(alHead(d)), alTail(alTail(d)), alAt(cx, 6)), sl, tk),
					src,
					tk,
				)
			} else {
				return alNarrow[[]any](alPut(xavA64CspKillIf(s, alTail(alHead(d)), alTail(alTail(d)), alAt(cx, 6)), sl, tk))
			}
		},
		s1,
		alMapGetOr(alAt(cx, 0), j, nil),
	)
}

// `st` with the value name `nm` dropped from every word (a def anchor of `nm` redefines it: older copies hold an older
// instance's bits, preserving `fxk`/`gcok` GC-safety when the last name of a GC-safe token is dropped).
// local
func xavA64CspKill(st []any, nm any, gcs map[any]any) []any {
	rn := func(x any) any {
		if alTruthy(xavA64CspTokHasP(x, nm)) {
			r := xavA64CspTmk(
				alHead(x),
				xavListFold(
					func(a []any, n any) []any {
						if alEqual(n, nm) {
							return a
						} else {
							return alCons(n, a)
						}
					},
					nil,
					xavA64CspTnames(x),
				),
			)
			if (!(alEq(r, alSym("unk")))) {
				return r
			} else if alTruthy(xavA64CspGcSafeP(x, gcs)) {
				return alSym("gcok")
			} else {
				return alSym("unk")
			}
		} else {
			return x
		}
	}
	s1 := xavA64CspStMapRegs(st, 0, rn)
	m0 := alAt(s1, 64)
	m1 := alMapFold(func(m map[any]any, k int64, t1 any) map[any]any {
		t2 := rn(t1)
		if alEq(t2, t1) {
			return m
		} else {
			return alNarrow[map[any]any](alPut(m, k, t2))
		}
	}, m0, m0)
	if alEq(m1, m0) {
		return s1
	} else {
		return alNarrow[[]any](alPut(s1, 64, m1))
	}
}

// `st` with `nm` dropped (xav-a64-csp-kill) when `kill-p` (an anchor of the identity class's root itself; a copy's
// anchor names the same bits).
// local
func xavA64CspKillIf(st []any, nm any, killP any, gcs map[any]any) []any {
	if alTruthy(killP) {
		return xavA64CspKill(st, nm, gcs)
	} else {
		return st
	}
}

// `st` with every word holding token `from` set to `to`.
// local
func xavA64CspSubstTok(st []any, from any, to_2 any) []any {
	rn := func(x any) any {
		if alEqual(x, from) {
			return to_2
		} else {
			return x
		}
	}
	s1 := xavA64CspStMapRegs(st, 0, rn)
	m0 := alAt(s1, 64)
	m1 := alMapFold(func(m map[any]any, k int64, t1 any) map[any]any {
		t2 := rn(t1)
		if alEq(t2, t1) {
			return m
		} else {
			return alNarrow[map[any]any](alPut(m, k, t2))
		}
	}, m0, m0)
	if alEq(m1, m0) {
		return s1
	} else {
		return alNarrow[[]any](alPut(s1, 64, m1))
	}
}

// Token a copying instruction `ins` copies in state `st`: the source of a register move, or the frame word of an 8-byte
// load through a frame address (a reload); nil for any other instruction.
// local
func xavA64CspCopySrc(st []any, ins []any, sl int64) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("mov-rr"):
		return xavA64CspGtok(st, xavI2(ins), true)
	case alSym("fmov-xd"), alSym("fmov-dd"):
		return alAt(st, alWrap((32 + xavI2(ins))))
	case alSym("fmov-dx"):
		return xavA64CspGtok(st, xavI2(ins), nil)
	case alSym("ldur-x"), alSym("ldr-x"), alSym("ldur-d"), alSym("ldr-d"):
		b := xavA64CspGtok(st, xavI2(ins), true)
		if (pairp(b) && alEq(alHead(b), alSym("f")) && alTruthy(fixnump(xavI3(ins)))) {
			return alMapGetOr(alAt(st, 64), alWrap((alTail(b) + alHead(alTail(xavA64CspLoadSpan(ins))))), alAt(st, 65))
		} else {
			return nil
		}
	case alSym("ldp-off"):
		b := xavA64CspGtok(st, xavI3(ins), true)
		if (pairp(b) && alEq(alHead(b), alSym("f")) && alTruthy(fixnump(xavI4(ins)))) {
			lo := alWrap((alTail(b) + alHead(alTail(xavA64CspLoadSpan(ins)))))
			if alEqual(sl, xavI1(ins)) {
				return alMapGetOr(alAt(st, 64), lo, alAt(st, 65))
			} else if alEqual(sl, xavI2(ins)) {
				return alMapGetOr(alAt(st, 64), alWrap((lo + 8)), alAt(st, 65))
			} else {
				return nil
			}
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Leader flags of v[i, n): index 0, every label and every instruction after a branch, return or trap.
// local
func xavA64CspLeaders(v []any, i int64, n int64, prevBr bool, acc []any) []any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ld := alOr(
			(i == 0),
			func() any {
				return alOr(prevBr, func() any { return alEq(alHead(alAt(v, i)), alSym("lbl")) })
			},
		)
		return xavA64CspLeaders(
			v,
			alWrap((i + 1)),
			n,
			xavA64CspBrP(alAt(v, i)),
			func() any { if alTruthy(ld) { return alCons(i, acc) }; return acc }(),
		)
	}
}

// Machine CFG of `v`: `(vec starts ends block-of-index succs preds refs)` over the basic blocks starting at the leaders
// (successors: fallthrough, local branch targets, and for `br` the arm labels of its jump table among the entry's
// manifests `jl`, xav-a64-csp-br-table); `refs` is the set of every atom an instruction operand or a jump table names
// (the labels a block without predecessors may still be entered through).
// local
func xavA64CspCfg(v []any, jl any) []any {
	n := alLen(v)
	sv := alApply(vec, xavA64CspLeaders(v, 0, n, nil, nil))
	nb := alLen(sv)
	ev := alApply(vec, xavA64CspEnds(sv, 1, nb, n, nil))
	bo := xavA64CspRangeVec(xavA64CspBlkRanges(sv, ev, alWrap((nb - 1)), nil), n)
	lm := xavA64CspLblMap(v, 0, n, map[any]any{})
	su := alApply(vec, xavA64CspSuccList(v, sv, ev, bo, lm, jl, 0, nb, nil))
	return []any{
		sv,
		ev,
		bo,
		su,
		alApply(vec, xavA64CspMapList(xavA64CspPreds(su, 0, nb, map[any]any{}), alWrap((nb - 1)), nil, nil)),
		xavA64CspAtoms(jl, xavA64CspOpAtoms(v, 0, n, map[any]any{})),
	}
}

// `m` with every atom of the operands of the non-label instructions of v[i, n).
// local
func xavA64CspOpAtoms(v []any, i int64, n int64, m map[any]any) map[any]any {
	if (i >= n) {
		return m
	} else if alEq(alHead(alAt(v, i)), alSym("lbl")) {
		return xavA64CspOpAtoms(v, alWrap((i + 1)), n, m)
	} else {
		return xavA64CspOpAtoms(v, alWrap((i + 1)), n, xavA64CspAtoms(alTail(alAt(v, i)), m))
	}
}

// `m` with every string and fixnum atom of the tree `x`.
// local
func xavA64CspAtoms(x any, m map[any]any) map[any]any {
	if (stringp(x) || alTruthy(fixnump(x))) {
		return alNarrow[map[any]any](alPut(m, x, true))
	} else if pairp(x) {
		return xavA64CspAtoms(alTail(x), xavA64CspAtoms(alHead(x), m))
	} else {
		return m
	}
}

// Block end indices (exclusive): the next leader, `n` for the last block.
// local
func xavA64CspEnds(sv []any, i int64, nb int64, n int64, acc []any) []any {
	if (i > nb) {
		return reverse(acc)
	} else {
		return xavA64CspEnds(
			sv,
			alWrap((i + 1)),
			nb,
			n,
			alCons(func() any { if (i < nb) { return alAt(sv, i) }; return n }(), acc),
		)
	}
}

// Ascending `(start end bid)` ranges of the blocks 0 .. `b`, onto `acc` (for the block-of-index vector).
// local
func xavA64CspBlkRanges(sv []any, ev []any, b int64, acc []any) []any {
	if (b < 0) {
		return acc
	} else {
		return xavA64CspBlkRanges(sv, ev, alWrap((b - 1)), alCons([]any{alAt(sv, b), alAt(ev, b), b}, acc))
	}
}

// Successor lists of blocks [b, nb).
// local
func xavA64CspSuccList(v []any, sv []any, ev []any, bo []any, lm map[any]any, jl any, b int64, nb int64, acc []any) []any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		li := alAt(v, alWrap((alAt(ev, b) - 1)))
		tgt := xavA64CspBrTgt(li)
		ti := func() any { if (tgt == nil) { return -1 }; return alMapGetOr(lm, tgt, -1) }()
		s1 := func() any { if (alTruthy(xavA64CspUncondP(li)) || (alWrap((b + 1)) >= nb)) { return nil }; return []any{alWrap((b + 1))} }()
		s2 := func() any { if (ti >= 0) { return alCons(alAt(bo, ti), s1) }; return s1 }()
		s3 := func() any {
			if alEq(alHead(li), alSym("br")) {
				return xavListFold(
					func(a []any, l any) []any {
						if alHas(lm, l) {
							return alCons(alAt(bo, alGet(lm, l)), a)
						} else {
							return a
						}
					},
					s2,
					xavA64CspBrTable(v, alWrap((alAt(ev, b) - 2)), alAt(sv, b), jl),
				)
			} else {
				return s2
			}
		}()
		return xavA64CspSuccList(v, sv, ev, bo, lm, jl, alWrap((b + 1)), nb, alCons(s3, acc))
	}
}

// Arm labels of the jump table a `br` dispatches through: the table named by the nearest `adr-lbl` of a jump-table
// label in its block (v[j] back to the block start `s`), every label of every table `jl` when none is found.
// local
func xavA64CspBrTable(v []any, j int64, s int64, jl any) []any {
	if (j < s) {
		return xavA64CspJtLbls(jl, nil)
	} else if (alTruthy(member(alHead(alAt(v, j)), []any{alSym("adr-lbl"), alSym("adr-lbl-add")})) &&
		stringp(xavI2(alAt(v, j)))) {
		t1 := xavListFold(
			func(acc any, tb any) any {
				if ((acc == nil) && pairp(tb) && alEqual(alHead(tb), xavI2(alAt(v, j)))) {
					return tb
				} else {
					return acc
				}
			},
			nil,
			func() any { if pairp(jl) { return jl }; return nil }(),
		)
		if pairp(t1) {
			return xavA64CspJtLbls(alTail(t1), nil)
		} else {
			return xavA64CspJtLbls(jl, nil)
		}
	} else {
		return xavA64CspBrTable(v, alWrap((j - 1)), s, jl)
	}
}

// Predecessor lists (a `bid -> list` map) from the successor lists.
// local
func xavA64CspPreds(su []any, b int64, nb int64, pm map[any]any) map[any]any {
	if (b >= nb) {
		return pm
	} else {
		return xavA64CspPreds(
			su,
			alWrap((b + 1)),
			nb,
			xavListFold(
				func(p map[any]any, s any) map[any]any {
					return alNarrow[map[any]any](alPut(p, s, alCons(b, alMapGetOr(p, s, nil))))
				},
				pm,
				alAt(su, b),
			),
		)
	}
}

// Local labels named by the entry's jump-table manifests (any string inside them).
// local
func xavA64CspJtLbls(x any, acc []any) []any {
	if stringp(x) {
		return alCons(x, acc)
	} else if pairp(x) {
		return xavA64CspJtLbls(alTail(x), xavA64CspJtLbls(alHead(x), acc))
	} else {
		return acc
	}
}

// Rename alists, in application order, for the CFG edge ending at index `j - 1` (owner `o`) into the start of AIR block
// `bid` (`ax` = `(vec af fparams-layout owners aliases hot-map machine-vector param-registers tc-params gc-names consts)`): the edge
// arguments of the owner block's edge to `bid`
// become the block's parameters when the owner is its terminator or the last of its instructions with code, through a
// chain of codeless blocks when the owner block reaches `bid` only through them (their code fused away, so the machine
// edge skips them). When the owner block reaches `bid` by no such path but has a single successor and the edge leaves the
// owner's range (target owner `tw`), the edge goes to that successor (a pass may own its entry label by another block,
// such as a shrink-wrapped loop header). From the prologue into the entry block the function parameters' entry
// registers become the parameters.
// local
func xavA64CspEdgeRen(ax []any, o any, bid int64, tw any) []any {
	af := alAt(ax, 0)
	if ((o == nil) && (bid == 0)) {
		return []any{alAt(ax, 1)}
	} else if (o == nil) {
		ch := xavA64CspEdgePath(ax, 0, bid, 4)
		if alEq(ch, alSym("none")) {
			return nil
		} else {
			return ch
		}
	} else if (!(vecp(o) &&
		(!(alTruthy(alAt(o, 3)))) &&
		alTruthy(func() any {
			ni := alLen(alAt(alAt(alAt(af, 10), alAt(o, 0)), 6))
			return alOr(
				(!(alAt(o, 0) == bid)),
				func() any {
					return alOr(
						(alAt(o, 1) == ni),
						func() any {
							return xavA64CspEmptyBetweenP(alAt(ax, 4), alAt(o, 0), alWrap((alAt(o, 1) + 1)), alWrap((ni + 1)))
						},
					)
				},
			)
		}()))) {
		return nil
	} else {
		ch := xavA64CspEdgePath(ax, alAt(o, 0), bid, 4)
		es := alAt(alAt(af, 7), alAt(o, 0))
		one := (alEq(ch, alSym("none")) && pairp(es) && (alTail(es) == nil) && (!(alEqual(tw, o))))
		if (!(alEq(ch, alSym("none")))) {
			return ch
		} else if alTruthy(one) {
			c2 := xavA64CspEdgePath(ax, alAt(o, 0), alHead(alHead(es)), 4)
			if alEq(c2, alSym("none")) {
				return nil
			} else {
				return c2
			}
		} else {
			return xavA64CspPredEdgeRen(ax, alAt(o, 0), bid)
		}
	}
}

// Rename alists of the AIR path from block `x` to block `bid`: the direct edge, else the shortest path through codeless
// blocks (breadth first, each block once), or `none`.
// local
func xavA64CspEdgePath(ax []any, x int64, bid int64, fuel int64) any {
	return xavA64CspEdgePaths(ax, x, bid)
}

// Breadth-first search of xav-a64-csp-edge-path over the frontier `cur` (next frontier `nxt`, `par` mapping each reached
// block to `(parent . edge-args)`, `k` blocks visited).
// local
func xavA64CspEdgeBfs(ax []any, bid int64, cur []any, nxt []any, par map[any]any, k int64) any {
	if ((cur == nil) && (nxt == nil)) {
		return alSym("none")
	} else if (cur == nil) {
		return xavA64CspEdgeBfs(ax, bid, reverse(nxt), nil, par, k)
	} else if (k > 256) {
		return alSym("none")
	} else {
		af := alAt(ax, 0)
		u := alHead(cur)
		es := alAt(alAt(af, 7), u)
		hit := xavA64CspAlist(bid, es)
		if pairp(hit) {
			return xavA64CspEdgeChain(ax, par, u, []any{xavA64CspEdgesRen(ax, es, bid)})
		} else {
			r := xavListFold(
				func(acc any, e2 any) any {
					if (alHas(alHead(acc), alHead(e2)) || (!(alTruthy(xavA64CspCodelessP(ax, alHead(e2), 0))))) {
						return acc
					} else {
						return alCons(alPut(alHead(acc), alHead(e2), alCons(u, alTail(e2))), alCons(alHead(e2), alTail(acc)))
					}
				},
				alCons(par, nxt),
				es,
			)
			return xavA64CspEdgeBfs(ax, bid, alTail(cur), alTail(r), alHead(r), alWrap((k + 1)))
		}
	}
}

// True when the hot ranges of block `bid` from position `i` through its terminator hold labels and unconditional
// branches only (`ax` slot 5: the machine vector): a block whose code a pass threaded or fused away, or whose only code
// is the jump a threaded branch skips (no data effect lies on the skipped path).
// local
func xavA64CspCodelessP(ax []any, bid int64, i int64) bool {
	ni := alLen(alAt(alAt(alAt(alAt(ax, 0), 10), bid), 6))
	h := alMapGetOr(alAt(ax, 4), xavA64CspPk(bid, i), nil)
	if (i > ni) {
		return true
	} else if (pairp(h) && (!(alTruthy(xavA64CspLblsOnlyP(alAt(ax, 5), nth(0, h), nth(1, h)))))) {
		return nil
	} else {
		return xavA64CspCodelessP(ax, bid, alWrap((i + 1)))
	}
}

// True when v[s, e) holds labels and unconditional `b` branches only.
// local
func xavA64CspLblsOnlyP(v []any, s int64, e int64) bool {
	if (s >= e) {
		return true
	} else if (!(alTruthy(member(alHead(alAt(v, s)), []any{alSym("lbl"), alSym("b")})))) {
		return nil
	} else {
		return xavA64CspLblsOnlyP(v, alWrap((s + 1)), e)
	}
}

// Rename alist of the edges `es` into block `bid`: the first edge's, plus the register-specific pairs of every further
// edge to `bid` (a two-way branch into one block with different arguments: the register holding an argument decides, or
// a fresh word there, the branchless select of the two, `(sel . 0)`).
// local
func xavA64CspEdgesRen(ax []any, es []any, bid int64) []any {
	ps := alAt(alAt(alAt(alAt(ax, 0), 10), bid), 2)
	n := xavA64CspEdgesTo(es, bid, 0)
	al := alHead(xavListFold(
		func(acc any, e any) any {
			if (!(alHead(e) == bid)) {
				return acc
			} else if (!alTruthy(alTail(acc))) {
				return alCons(xavA64CspArgRen(alTail(e), ps, alHead(acc), ax, (n == 1)), true)
			} else {
				return alCons(xavA64CspArgRen(alTail(e), ps, alHead(acc), ax, nil), true)
			}
		},
		alCons(nil, nil),
		es,
	))
	if (n > 1) {
		return xavA64CspAddSelPairs(al)
	} else {
		return al
	}
}

// Number of the edges of `es` into block `bid`, plus `k`.
// local
func xavA64CspEdgesTo(es []any, bid int64, k int64) int64 {
	if (es == nil) {
		return k
	} else if (alHead(alHead(es)) == bid) {
		return xavA64CspEdgesTo(alTail(es), bid, alWrap((k + 1)))
	} else {
		return xavA64CspEdgesTo(alTail(es), bid, k)
	}
}

// Rename chain from the search root to block `u` (parents `par`), followed by the alists `tail`.
// local
func xavA64CspEdgeChain(ax []any, par map[any]any, u int64, tail []any) []any {
	p := alMapGetOr(par, u, alCons(-1, nil))
	if (alHead(p) < 0) {
		return tail
	} else {
		return xavA64CspEdgeChain(
			ax,
			par,
			alHead(p),
			alCons(xavA64CspEdgesRen(ax, alAt(alAt(alAt(ax, 0), 7), alHead(p)), u), tail),
		)
	}
}

// `st` renamed by each alist of `chain` in turn (xav-a64-csp-rename).
// local
func xavA64CspRenameChain(st []any, chain []any, gcs map[any]any) []any {
	return xavListFold(
		func(s1 []any, pairs any) []any {
			return xavA64CspRename(s1, pairs, gcs)
		},
		st,
		chain,
	)
}

// `((v . arg) . (v . param))` pairs of edge arguments `as` and block parameters `ps` (variable arguments only, each
// argument through the alias map, `ax` slot 3), as `(slot . pair)` for a parameter whose entry register the binding
// records (`ax` slot 6, xav-a64-csp-param-locs): that register takes the parameter's name, and every other copy of the
// argument too when the edge is the only one from its block into the target (`uniq`; of a two-way branch into one
// block with different arguments only the register can tell which edge ran); a constant argument (`ax` slot 9) of a
// GC-safe parameter (slot 8) also matches a register holding any GC-safe word.
// local
func xavA64CspArgRen(as any, ps []any, acc []any, ax []any, uniq bool) []any {
	if ((!pairp(as)) || (ps == nil)) {
		return acc
	} else {
		return xavA64CspArgRen(
			alTail(as),
			alTail(ps),
			func() any {
				if symbolp(alHead(as)) {
					al := alAt(ax, 3)
					fa := xavA64CspRoot(al, alStr(alHead(as)), 16)
					tp := xavA64CspRoot(al, alHead(alHead(ps)), 16)
					sl := alMapGetOr(alAt(ax, 6), alHead(alHead(ps)), -1)
					kw := alMapGetOr(alAt(ax, 9), fa, nil)
					acc0 := func() any { if alTruthy(fixnump(kw)) { return alCons(alCons(alCons(alSym("k"), kw), alCons(alSym("w"), tp)), acc) }; return acc }()
					if ((!(sl == -1)) && alHas(alAt(ax, 8), tp)) {
						a1 := alCons(alCons(sl, alCons(alCons(alSym("c"), alAt(ax, 8)), alCons(alSym("w"), tp))), alCons(alCons(sl, alCons(alCons(alSym("v"), fa), alCons(alSym("v"), tp))), alCons(alCons(sl, alCons(alCons(alSym("w"), fa), alCons(alSym("w"), tp))), acc0)))
						if alTruthy(uniq) {
							return alCons(alCons(alCons(alSym("v"), fa), alCons(alSym("v"), tp)), alCons(alCons(alCons(alSym("w"), fa), alCons(alSym("w"), tp)), a1))
						} else {
							return a1
						}
					} else if (!(sl == -1)) {
						a1 := alCons(alCons(sl, alCons(alCons(alSym("v"), fa), alCons(alSym("v"), tp))), alCons(alCons(sl, alCons(alCons(alSym("w"), fa), alCons(alSym("w"), tp))), acc0))
						if alTruthy(uniq) {
							return alCons(alCons(alCons(alSym("v"), fa), alCons(alSym("v"), tp)), alCons(alCons(alCons(alSym("w"), fa), alCons(alSym("w"), tp)), a1))
						} else {
							return a1
						}
					} else {
						return alCons(alCons(alCons(alSym("v"), fa), alCons(alSym("v"), tp)), alCons(alCons(alCons(alSym("w"), fa), alCons(alSym("w"), tp)), acc0))
					}
				} else {
					return acc
				}
			}(),
			ax,
			uniq,
		)
	}
}

// Entry rename of the function parameters `fparams`: GPR-class parameters arrive in `x0..x7`, `f64`/`f32` ones in
// `d0..d7` (0..7) and `d16..d23` (8..15, raw-f64-v2 ABI), in order (others stay unbound or on the caller stack).
// local
func xavA64CspParamRen(ps []any, g int64, f int64, acc []any, eqv map[any]any) []any {
	if (ps == nil) {
		return acc
	} else {
		ty := alTail(alHead(ps))
		fpP := member(ty, []any{"f64", "f32"})
		vecP := alEqual(ty, "vec")
		slot := func() any {
			if alTruthy(vecP) {
				return -1
			} else if alTruthy(fpP) {
				if (f < 8) {
					return alWrap((32 + f))
				} else if (f < 16) {
					return alWrap((40 + f))
				} else {
					return -1
				}
			} else {
				if (g < 8) {
					return g
				} else {
					return -1
				}
			}
		}()
		return xavA64CspParamRen(
			alTail(ps),
			func() any { if (alTruthy(fpP) || alTruthy(vecP)) { return g }; return alWrap((g + 1)) }(),
			func() any { if (alTruthy(fpP) || alTruthy(vecP)) { return alWrap((f + 1)) }; return f }(),
			func() any { if (slot >= 0) { return alCons(alCons(alCons(alSym("e"), slot), alCons(alSym("v"), xavA64CspRoot(eqv, alHead(alHead(ps)), 16))), acc) }; return acc }(),
			eqv,
		)
	}
}

// Thread-context and Tier-2 stack words `(key . token)` of the overflow parameters `ps`: GPR parameters past the eighth
// travel in `[x28 + 512 + 8 eidx]` (xav-a64-csp-tc-key); `f64`/`f32` parameters past the sixteenth travel on the caller
// stack at `[x29 + 16 + 8*(f - 16)]`.
// local
func xavA64CspParamTc(ps []any, g int64, f int64, e int64, acc []any, eqv map[any]any) []any {
	if (ps == nil) {
		return acc
	} else {
		ty := alTail(alHead(ps))
		fpP := member(ty, []any{"f64", "f32"})
		vecP := alEqual(ty, "vec")
		fpv := alOr(fpP, func() any { return vecP })
		overTc := func() any {
			if alTruthy(fpP) {
				return nil
			} else if alTruthy(vecP) {
				return (f >= 8)
			} else {
				return (g >= 8)
			}
		}()
		tk := alCons(alSym("v"), xavA64CspRoot(eqv, alHead(alHead(ps)), 16))
		acc1 := func() any {
			if (alTruthy(fpP) && (f >= 16)) {
				return alCons(alCons(alWrap((16 + alWrap((8 * alWrap((f - 16)))))), tk), acc)
			} else if (alTruthy(overTc) && (!alTruthy(vecP))) {
				return alCons(alCons(xavA64CspTcKey(alWrap((512 + alWrap((8 * e))))), tk), acc)
			} else {
				return acc
			}
		}()
		return xavA64CspParamTc(
			alTail(ps),
			func() any { if alTruthy(fpv) { return g }; return alWrap((g + 1)) }(),
			func() any { if alTruthy(fpv) { return alWrap((f + 1)) }; return f }(),
			func() any { if alTruthy(overTc) { return alWrap((e + func() any { if alTruthy(vecP) { return 2 }; return 1 }())) }; return e }(),
			acc1,
			eqv,
		)
	}
}

// The thread-context and caller incoming stack-argument words of frame map `fm` (a frame push or pop starts a new frame,
// while the thread context and caller Tier-2 stack-argument window `[x29 + 16 ..)` stay).
// local
func xavA64CspTcWords(fm map[any]any) map[any]any {
	return alMapFold(func(m map[any]any, k int64, t1 any) map[any]any {
		if ((k >= 1000000) || (k >= 16)) {
			return alNarrow[map[any]any](alPut(m, k, t1))
		} else {
			return m
		}
	}, map[any]any{}, fm)
}

// Frame-map key of the thread-context word `[x28 + off]` of the extra-argument area (offsets 512 up to 8704; a call
// clobbers them), or -1.
// local
func xavA64CspTcKey(off int64) int64 {
	if ((off >= 512) && (off < 8704) && ((off & 7) == 0)) {
		return alWrap((1000000 + off))
	} else {
		return -1
	}
}

// In-state of machine block `b`: the join of its predecessors' out-states (each renamed on an edge into the AIR block
// that `b` starts or lies in, xav-a64-csp-edge-ren: a pass may place a block's entry label, such as a shrink-wrapped
// loop header, inside its range), the entry state for block 0 (its parameter registers already holding the parameters' tokens,
// so a prologue spill of a parameter stores its token), nil while no predecessor has a state.
// local
func xavA64CspInState(b int64, cfg []any, outs map[any]any, ax []any, bstart map[any]any, v []any) any {
	s := alAt(alAt(cfg, 0), b)
	e := alAt(alAt(cfg, 1), b)
	ov := alAt(ax, 2)
	tw := alAt(ov, s)
	bid := func() any {
		if alHas(bstart, s) {
			return alGet(bstart, s)
		} else if ((e == alWrap((s + 1))) && alEq(alHead(alAt(v, s)), alSym("lbl")) && alHas(bstart, e)) {
			return alGet(bstart, e)
		} else if vecp(tw) {
			return alAt(tw, 0)
		} else {
			return -1
		}
	}()
	return xavListFold(
		func(acc any, p any) any {
			o := alMapGetOr(outs, p, nil)
			if (o == nil) {
				return acc
			} else {
				o1 := xavA64CspEdgeRefine(o, v, cfg, p, b, ax, bid)
				ps := alAt(alAt(cfg, 0), p)
				pe := alAt(alAt(cfg, 1), p)
				dupLbl := (alHas(bstart, s) &&
					(!(alHas(bstart, ps))) &&
					(pe == s) &&
					(pe == alWrap((ps + 1))) &&
					alEq(alHead(alAt(v, ps)), alSym("lbl")))
				ch := func() any { if ((bid >= 0) && (!alTruthy(dupLbl))) { return xavA64CspEdgeRen(ax, xavA64CspEdgeOwner(cfg, ov, p, 4), bid, tw) }; return nil }()
				r0 := func() any { if pairp(ch) { return xavA64CspBadSelClob(o1, xavA64CspRenameChain(o1, ch, alAt(ax, 8)), v, cfg, p, ch, alAt(ax, 8)) }; return o1 }()
				r := func() any { if (bid >= 0) { return xavA64CspEdgeMovSync(r0, v, cfg, p) }; return r0 }()
				if (acc == nil) {
					return r
				} else {
					return xavA64CspStJoin(acc, r, alAt(ax, 8))
				}
			}
		},
		func() any {
			if (b == 0) {
				s0 := xavA64CspRename(xavA64CspStEntry(), alAt(ax, 1), alAt(ax, 8))
				return alPut(s0, 64, xavListFold(
					func(m map[any]any, kt any) map[any]any {
						return alNarrow[map[any]any](alPut(m, alHead(kt), alTail(kt)))
					},
					alAt(s0, 64),
					alAt(ax, 7),
				))
			} else {
				return nil
			}
		}(),
		alAt(alAt(cfg, 4), b),
	)
}

// AIR owner of the edge leaving machine block `p`: the owner of its last instruction with one, else (a block of prologue
// code only, such as a shrink-wrap bridge pushing the frame) the edge owner of its single predecessor (`k` such steps at
// most), else nil (the prologue).
// local
func xavA64CspEdgeOwner(cfg []any, ov []any, p int64, k int64) any {
	o := xavA64CspLastOwner(ov, alWrap((alAt(alAt(cfg, 1), p) - 1)), alAt(alAt(cfg, 0), p))
	ps := alAt(alAt(cfg, 4), p)
	if vecp(o) {
		return o
	} else if ((k > 0) && pairp(ps) && (alTail(ps) == nil)) {
		return xavA64CspEdgeOwner(cfg, ov, alHead(ps), alWrap((k - 1)))
	} else {
		return nil
	}
}

// The owner of the last instruction of ov[s, j] with an AIR owner, or nil.
// local
func xavA64CspLastOwner(ov []any, j int64, s int64) any {
	if (j < s) {
		return nil
	} else if vecp(alAt(ov, j)) {
		return alAt(ov, j)
	} else {
		return xavA64CspLastOwner(ov, alWrap((j - 1)), s)
	}
}

// Apply a mid-block AIR edge rename from `j - 1` into AIR block `bid` at `j`, clobbering any wrong-operand `csel`.
// local
func xavA64CspMidRen(st []any, v []any, j int64, bid int64, ax []any) []any {
	ch := xavA64CspEdgeRen(ax, alAt(alAt(ax, 2), alWrap((j - 1))), bid, alAt(alAt(ax, 2), j))
	if pairp(ch) {
		return xavA64CspBadSelClobIns(
			st,
			xavA64CspRenameChain(st, ch, alAt(ax, 8)),
			alAt(v, alWrap((j - 1))),
			ch,
			alAt(ax, 8),
		)
	} else {
		return st
	}
}

// Out-state of block `b` from in-state `st` (mid-block AIR block starts renamed from the previous owner, a wrong-operand
// `csel` before the start clobbered on both arms, including the `csneg` arm that renames after its step).
// local
func xavA64CspRunBlk(v []any, j int64, e int64, st []any, cx []any, ax []any, bstart map[any]any, s int64) []any {
	if (j >= e) {
		return st
	} else {
		bid := func() any { if (j > s) { return alMapGetOr(bstart, j, -1) }; return -1 }()
		ins := alAt(v, j)
		if ((bid >= 0) && alEq(alHead(ins), alSym("csneg"))) {
			st1 := xavA64CspStep(st, ins, j, cx)
			ch := xavA64CspEdgeRen(ax, alAt(alAt(ax, 2), alWrap((j - 1))), bid, alAt(alAt(ax, 2), j))
			st2 := xavA64CspRenameChain(st1, ch, alAt(ax, 8))
			st3 := func() any { if pairp(ch) { return xavA64CspBadSelClobIns(st1, st2, alAt(v, alWrap((j - 1))), ch, alAt(ax, 8)) }; return st2 }()
			return xavA64CspRunBlk(v, alWrap((j + 1)), e, st3, cx, ax, bstart, s)
		} else {
			st1 := func() any { if (bid >= 0) { return xavA64CspMidRen(st, v, j, bid, ax) }; return st }()
			return xavA64CspRunBlk(v, alWrap((j + 1)), e, xavA64CspStep(st1, ins, j, cx), cx, ax, bstart, s)
		}
	}
}

// Sweep budget of the token fixpoint: far above the loop nesting depth plus the lattice height that bound the sweeps
// of a monotone run.
// local
func xavA64CspFixSweeps() int64 {
	return 4096
}

// Worklist fixpoint of block in/out states: `(vec ins outs)` (vectors over the blocks), nil when it needs more than
// `fuel` sweeps; blocks without a reaching predecessor get the unknown state (handler and address-taken entries) once
// the worklist drains. The states live in `bid -> state` maps and the pending blocks in a set swept in block order
// (the emission order, close to a reverse postorder), so each step costs no copy of the block table.
// local
func xavA64CspFix(v []any, cfg []any, cx []any, ax []any, bstart map[any]any, wl []any, ins map[any]any, outs map[any]any, fuel int64) any {
	nb := alLen(alAt(cfg, 0))
	return xavA64CspFixRun(v, cfg, cx, ax, bstart, xavA64CspSetOf(wl), 0, ins, outs, fuel, nb, 0)
}

// Set of the elements of `xs`.
// local
func xavA64CspSetOf(xs []any) map[any]any {
	return xavListFold(
		func(m map[any]any, x any) map[any]any {
			return alNarrow[map[any]any](alPut(m, x, true))
		},
		map[any]any{},
		xs,
	)
}

// First pending block of `pend` in [b, nb), or -1.
// local
func xavA64CspNextPend(pend map[any]any, b int64, nb int64) int64 {
	if (b >= nb) {
		return -1
	} else if alHas(pend, b) {
		return b
	} else {
		return xavA64CspNextPend(pend, alWrap((b + 1)), nb)
	}
}

// Sweep loop of xav-a64-csp-fix from block `c` over the pending set `pend`; `u0` is the first block that may still
// lack an in-state, `fuel` the sweeps left.
// local
func xavA64CspFixRun(v []any, cfg []any, cx []any, ax []any, bstart map[any]any, pend map[any]any, c int64, ins map[any]any, outs map[any]any, fuel int64, nb int64, u0 int64) any {
	b := func() any { if (alLen(pend) == 0) { return -1 }; return xavA64CspNextPend(pend, c, nb) }()
	if (fuel <= 0) {
		return nil
	} else if ((b < 0) && (alLen(pend) > 0)) {
		return xavA64CspFixRun(v, cfg, cx, ax, bstart, pend, 0, ins, outs, alWrap((fuel - 1)), nb, u0)
	} else if (b < 0) {
		u := xavA64CspFirstNull(ins, u0, nb, v, cfg)
		if (u < 0) {
			return []any{
				alApply(vec, xavA64CspMapList(ins, alWrap((nb - 1)), nil, nil)),
				alApply(vec, xavA64CspMapList(outs, alWrap((nb - 1)), nil, nil)),
			}
		} else {
			return xavA64CspFixRun(
				v,
				cfg,
				cx,
				ax,
				bstart,
				alPut(map[any]any{}, u, true),
				u,
				alPut(ins, u, xavA64CspStUnknown()),
				outs,
				fuel,
				nb,
				alWrap((u + 1)),
			)
		}
	} else {
		rest := alDel(pend, b)
		in0 := func() any { if ((b > 0) && (alAt(alAt(cfg, 4), b) == nil)) { return alMapGetOr(ins, b, nil) }; return xavA64CspInState(b, cfg, outs, ax, bstart, v) }()
		if (in0 == nil) {
			return xavA64CspFixRun(v, cfg, cx, ax, bstart, rest, b, ins, outs, fuel, nb, u0)
		} else {
			o1 := xavA64CspRunBlk(
				v,
				alAt(alAt(cfg, 0), b),
				alAt(alAt(cfg, 1), b),
				in0,
				cx,
				ax,
				bstart,
				alAt(alAt(cfg, 0), b),
			)
			o0 := alMapGetOr(outs, b, nil)
			o := func() any { if (o0 == nil) { return o1 }; return xavA64CspStJoin(o0, o1, alAt(ax, 8)) }()
			if ((!(o0 == nil)) && alTruthy(xavA64CspStEqP(o, o0))) {
				return xavA64CspFixRun(v, cfg, cx, ax, bstart, rest, b, alPut(ins, b, in0), outs, fuel, nb, u0)
			} else {
				return xavA64CspFixRun(
					v,
					cfg,
					cx,
					ax,
					bstart,
					xavListFold(
						func(m map[any]any, s any) map[any]any {
							return alNarrow[map[any]any](alPut(m, s, true))
						},
						rest,
						alAt(alAt(cfg, 3), b),
					),
					b,
					alPut(ins, b, in0),
					alPut(outs, b, o),
					fuel,
					nb,
					u0,
				)
			}
		}
	}
}

// First block in [i, nb) of `ins` without an in-state that may still be entered (it begins with a label some operand or
// jump table names), or -1: a block nothing reaches (code a pass left behind an unconditional branch) gets no state
// and is never checked, since it never runs.
// local
func xavA64CspFirstNull(ins map[any]any, i int64, nb int64, v []any, cfg []any) int64 {
	if (i >= nb) {
		return -1
	} else if ((!(alHas(ins, i))) &&
		(alAt(alAt(cfg, 4), i) == nil) &&
		alTruthy(func() any {
			l0 := alAt(v, alAt(alAt(cfg, 0), i))
			return (alEq(alHead(l0), alSym("lbl")) && stringp(xavI1(l0)) && alHas(alAt(cfg, 5), xavI1(l0)))
		}())) {
		return i
	} else {
		return xavA64CspFirstNull(ins, alWrap((i + 1)), nb, v, cfg)
	}
}

// Slot of a register location name ("x3" -> 3, "d5" -> 37), or -1.
// local
func xavA64CspLocSlot(s string) int64 {
	rg := xavA64CspReg(s)
	if (rg == nil) {
		return -1
	} else if alEqual(alHead(rg), "x") {
		if (alTail(rg) < 31) {
			return alTail(rg)
		} else {
			return -1
		}
	} else {
		return alWrap((32 + alTail(rg)))
	}
}

// `(kind . num)` of a register name ("x3" -> (x . 3), "d16" -> (d . 16)), or nil.
// local
func xavA64CspReg(s string) any {
	if (alLen(s) < 2) {
		return nil
	} else {
		k := alSub(s, 0, 1)
		ds := alSub(s, 1, alLen(s))
		if ((alEqual(k, "x") || alEqual(k, "d")) && (alLen(ds) <= 2) && alTruthy(xavA64CspDigitsP(ds, 0))) {
			return alCons(k, alInt(ds))
		} else {
			return nil
		}
	}
}

// True when `s` from `i` holds only decimal digits.
// local
func xavA64CspDigitsP(s string, i int64) bool {
	if (i >= alLen(s)) {
		return true
	} else if ((alAt(s, i) >= 48) && (alAt(s, i) <= 57)) {
		return xavA64CspDigitsP(s, alWrap((i + 1)))
	} else {
		return nil
	}
}

// Diagnostic for a store outside every prologue region at `i` (frame span `fs`, count `nn`) whose bytes touch the count
// header or the GC footprint, or nil: no store writes the header; a footprint store is an aligned 8-byte X store whose
// every footprint word receives nil, a `val` token or a value of unknown provenance, never a raw AIR value, a frame
// address or a clobbered register.
// local
func xavA64CspBodyStoreErr(st []any, ins []any, i int64, nn int64, fs any, vt any, vr map[any]any) *string {
	op := alHead(ins)
	if ((alHead(fs) < 0) && (alTail(fs) > -8)) {
		return alCat("@", alStr(i), ": store to the count header [x29 - 8] outside the prologue")
	} else if (!((nn > 0) && (alHead(fs) < -8) && (alTail(fs) > alWrap((-8 * alWrap((nn + 1))))))) {
		return nil
	} else if (!(alTruthy(xavA64CspXstoreP(op)) && ((alWrap((0 - alHead(fs))) & 7) == 0))) {
		return alCat("@", alStr(i), ": ", alStr(op), " writes a raw, partial or misaligned word into the GC slot footprint")
	} else {
		bad := xavListFold(
			func(acc any, w any) any {
				if ((!(acc == nil)) || (!(alTruthy(xavA64CspInFpP(alHead(w), nn))))) {
					return acc
				} else {
					return xavA64CspGcWordBad(alTail(w), vt, vr)
				}
			},
			nil,
			xavA64CspXstoreWords(st, ins, alHead(fs)),
		)
		if (bad == nil) {
			return nil
		} else {
			return alCat("@", alStr(i), ": ", alStr(op), " stores ", bad, " into a GC slot")
		}
	}
}

// `(off . token)` words an aligned X store `ins` of span start `lo` writes.
// local
func xavA64CspXstoreWords(st []any, ins []any, lo int64) []any {
	if alEq(alHead(ins), alSym("stp-off")) {
		return []any{
			alCons(lo, xavA64CspGtok(st, xavI1(ins), nil)),
			alCons(alWrap((lo + 8)), xavA64CspGtok(st, xavI2(ins), nil)),
		}
	} else {
		return []any{alCons(lo, xavA64CspGtok(st, xavI1(ins), nil))}
	}
}

// Description of a token no GC slot may hold, or nil. A GC slot word is nil or a fixnum constant (low 3 bits clear),
// the token of a `val` value (strong or weak, by its identity class, xav-a64-csp-val-roots), or a `b1` value (0, or 1,
// whose tag-1 word points into page 0, outside every heap, so the collector skips it); any other token (a raw `i64`,
// `ptr`, `f64` or vector value, a frame address, a fresh or unknown word, an entry or clobbered register, a raw
// constant) is rejected. An AIR-free dump (`vt` nil) has no value tokens: only constants, frame addresses and
// clobbered registers are judged.
// local
func xavA64CspGcWordBad(x any, vt any, vr map[any]any) *string {
	ty := func() any { if (pairp(xavA64CspTnames(x)) && mapp(vt)) { return alMapGetOr(vt, alHead(xavA64CspTnames(x)), "?") }; return "" }()
	if alTruthy(xavA64CspFrameTokP(x)) {
		return "a frame address"
	} else if alEq(x, alSym("clob")) {
		return "a clobbered register"
	} else if (alEq(x, alSym("gcok")) ||
		alEq(x, alSym("fxk")) ||
		alEq(x, alSym("tag0")) ||
		alEq(x, alSym("eroot"))) {
		return nil
	} else if (pairp(x) && alEq(alHead(x), alSym("f0"))) {
		return nil
	} else if (pairp(x) && alEq(alHead(x), alSym("e")) && (alTail(x) >= 19) && (alTail(x) <= 22)) {
		return nil
	} else if (pairp(x) && alEq(alHead(x), alSym("csel"))) {
		return alOr(
			xavA64CspGcWordBad(nth(1, x), vt, vr),
			func() any {
				return xavA64CspGcWordBad(nth(2, x), vt, vr)
			},
		)
	} else if (pairp(x) && alEq(alHead(x), alSym("k"))) {
		if ((alTail(x) == 7) || (alTail(x) == 15) || ((alTail(x) & 7) == 0)) {
			return nil
		} else {
			return alCat("the raw constant ", alStr(alTail(x)))
		}
	} else if (!mapp(vt)) {
		return nil
	} else if pairp(xavA64CspTnames(x)) {
		if alTruthy(xavListFold(
			func(acc bool, nm any) bool {
				return (alTruthy(acc) ||
					alTruthy(member(alMapGetOr(vt, nm, "?"), []any{"val", "b1"})) ||
					alHas(vr, nm))
			},
			nil,
			xavA64CspTnames(x),
		)) {
			return nil
		} else {
			return alCat("the raw ", ty, " value ", alHead(xavA64CspTnames(x)))
		}
	} else {
		return alCat("a word of unproven type ", alStr(x))
	}
}

// True when a register of `regs` or a frame word of `st` admitted by `ok-w` holds a token naming `name`.
// local
func xavA64CspHeldP(st []any, name string, regs []any, okW func(int64) bool) bool {
	return (alTruthy(xavListFold(
			func(acc bool, r any) bool {
				return (alTruthy(acc) || alTruthy(xavA64CspTokHasP(alAt(st, r), name)))
			},
			nil,
			regs,
		)) ||
		alTruthy(alMapFold(func(acc bool, k int64, t1 any) bool {
			return (alTruthy(acc) || (alTruthy(xavA64CspTokHasP(t1, name)) && alTruthy(okW(k))))
		}, nil, alAt(st, 64))))
}

// Register slot lists of xav-a64-csp-held-p: every slot, the root registers, the raw callee-saved ones.
// local
func xavA64CspAllSlots(r int64, acc []any) []any {
	if (r < 0) {
		return acc
	} else {
		return xavA64CspAllSlots(
			alWrap((r - 1)),
			func() any { if (r == 31) { return acc }; return alCons(r, acc) }(),
		)
	}
}

// A-CSP-2/3: diagnostic for the values `L(c)` (`(name . type)`) at a safepoint call `j` (pre-state `st`), or nil: no
// `ptr` or vector is live across it (P1); every `val` of `L(c)` that some location holds by name is held in a root
// register `x19..x22` or a counted GC slot (never only in a raw callee-saved register, a raw slot or a caller-saved
// register). The call's token semantics then make every other copy, and every GC-relevant word of unknown name outside
// the roots (`gcok`), stale, so no later instruction may read them (xav-a64-csp-stale).
// local
func xavA64CspR1Err(st []any, j int64, lc []any, nn int64, pl map[any]any, gcs map[any]any, fp map[any]any) *string {
	return alOr(
		xavListFold(
			func(acc any, nt any) any {
				sl := alMapGetOr(pl, alHead(nt), -1)
				if (!(acc == nil)) {
					return acc
				} else if alTruthy(member(alTail(nt), []any{"ptr", "vec"})) {
					return alCat("@", alStr(j), ": ", alTail(nt), " value ", alHead(nt), " is live across a cold safepoint")
				} else if (alEqual(alTail(nt), "val") &&
					(alTruthy(xavA64CspHeldP(
							st,
							alHead(nt),
							xavA64CspAllSlots(63, nil),
							func(k int64) bool {
								return true
							},
						)) ||
						(alHas(fp, alHead(nt)) &&
							(sl >= 19) &&
							(sl <= 22) &&
							(!(alTruthy(xavA64CspGcSafeP(alAt(st, sl), gcs)))))) &&
					(!(alTruthy(xavA64CspHeldP(
						st,
						alHead(nt),
						[]any{19, 20, 21, 22},
						func(k int64) bool {
							return xavA64CspInFpP(k, nn)
						},
					))))) {
					return alCat("@", alStr(j), ": val ", alHead(nt), " live across a cold safepoint is in no root register or GC slot")
				} else {
					return nil
				}
			},
			nil,
			lc,
		),
		func() any {
			return nil
		},
	)
}

// A-CSP-5: diagnostic for a value of `names` whose token no register or frame word holds at `j`, or nil.
// local
func xavA64CspAvailErr(st []any, j int64, names []any) *string {
	return xavListFold(
		func(acc any, nm any) any {
			if (!(acc == nil)) {
				return acc
			} else if alTruthy(xavA64CspHeldP(
				st,
				nm,
				xavA64CspAllSlots(63, nil),
				func(k int64) bool {
					return true
				},
			)) {
				return nil
			} else {
				return alCat("@", alStr(j), ": AIR value ", nm, " used after a cold safepoint is no longer held anywhere (missing or wrong", " reload)")
			}
		},
		nil,
		names,
	)
}

// Address-index mask of a frame store `ins` (the stored registers themselves may hold anything: a store of a clobbered
// register into the frame is caught where its word is used, the GC footprint rejecting it outright).
// local
func xavA64CspStoreSrcMask(ins []any) int64 {
	d := xavA64DynIndex(ins)
	if (alTruthy(fixnump(d)) && (d >= 0) && (d < 31)) {
		return xavBit(d)
	} else {
		return 0
	}
}

// Diagnostic for a read of a clobbered or stale register by `ins` at `j` (pre-state `st`), or nil: a value source of a
// computation, compare, branch or call, an address base, or the stored register of any store outside the x29 frame
// (only a frame store's token travels into a word the checks follow). A push through `sp` of a clobbered scratch
// register (the Typed Alien-S `l.cas` lowering) is exempt only in an AIR-free dump (`air-p` nil).
// local
func xavA64CspClobReadErr(st []any, ins []any, j int64, airP bool, v []any) *string {
	ss := xavA64CspStoreSpan(ins)
	frameP := (pairp(ss) &&
		pairp(xavA64CspGtok(st, alHead(ss), true)) &&
		alEq(alHead(xavA64CspGtok(st, alHead(ss), true)), alSym("f")))
	gm0 := (xavA64CspGprReads(ins) | func() any { if alEq(alHead(ins), alSym("ret")) { return (xavBit(30) | alWrap(alShl(127, 19))) }; return 0 }())
	gm := func() any {
		if alTruthy(frameP) {
			return (xavA64CspStoreSrcMask(ins) | func() any { if (alHead(ss) < 31) { return xavBit(alHead(ss)) }; return 0 }())
		} else if ((!alTruthy(airP)) && alTruthy(xavA64CspSpPushP(ins))) {
			return 0
		} else if alTruthy(xavA64CspFarX16SaveP(v, j)) {
			return 0
		} else {
			return gm0
		}
	}()
	fm := func() any { if alTruthy(frameP) { return 0 }; return xavA64CspFpReads(ins) }()
	g := xavA64CspFirstClob(st, gm, 0, 31, 0)
	f := xavA64CspFirstClob(st, fm, 0, 32, 32)
	if (g >= 0) {
		return alCat("@", alStr(j), ": x", alStr(g), " read after a call clobbered it (live across the call or a label)")
	} else if (f >= 0) {
		return alCat("@", alStr(j), ": d", alStr(f), " read after a call clobbered it")
	} else if (xavA64CspFirstStale(st, gm, 0, 31, 0) >= 0) {
		return alCat("@", alStr(j), ": x", alStr(xavA64CspFirstStale(st, gm, 0, 31, 0)), " read after a safepoint left it stale (a GC word outside the roots)")
	} else if (xavA64CspFirstStale(st, fm, 0, 32, 32) >= 0) {
		return alCat("@", alStr(j), ": d", alStr(xavA64CspFirstStale(st, fm, 0, 32, 32)), " read after a safepoint left it stale (a GC word outside the roots)")
	} else {
		return nil
	}
}

// True for an X store or pair store through `sp` (a register push below the frame, as the Typed Alien-S `l.cas`
// lowering saves its scratch registers): the pushed registers' values travel into the stack, not into a computation.
// local
func xavA64CspSpPushP(ins []any) bool {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("stp-pre"), alSym("stp-off"):
		return alEqual(xavI3(ins), 31)
	case alSym("str-x"), alSym("stur-x"), alSym("str-pre"):
		return alEqual(xavI2(ins), 31)
	default:
		return nil
	}
}

// First register `r < lim` of mask `m` whose slot `base + r` is stale (a GC word a safepoint left outside the roots),
// or -1.
// local
func xavA64CspFirstStale(st []any, m int64, r int64, lim int64, base int64) int64 {
	if ((r >= lim) || (m == 0)) {
		return -1
	} else if ((!((m & xavBit(r)) == 0)) && alEq(alAt(st, alWrap((base + r))), alSym("stale"))) {
		return r
	} else {
		return xavA64CspFirstStale(st, m, alWrap((r + 1)), lim, base)
	}
}

// First register `r < lim` of mask `m` whose slot `base + r` is clobbered, or -1.
// local
func xavA64CspFirstClob(st []any, m int64, r int64, lim int64, base int64) int64 {
	if ((r >= lim) || (m == 0)) {
		return -1
	} else if ((!((m & xavBit(r)) == 0)) && alEq(alAt(st, alWrap((base + r))), alSym("clob"))) {
		return r
	} else {
		return xavA64CspFirstClob(st, m, alWrap((r + 1)), lim, base)
	}
}

// Diagnostic for instruction `ins` at `j` in pre-state `st`, or nil (`k` = `(vec nn pro-map v vt watch gc-names)`, `vt`
// nil for an AIR-free dump): clobbered reads, stores through an unknown x29-derived address, prologue and body
// footprint stores, loads of a frame word below x29 that no path to the load wrote (GC or raw slot), and the root and
// availability watches of the safepoint calls.
// local
func xavA64CspInsErr(st []any, ins []any, j int64, k []any) *string {
	nn := alAt(k, 0)
	ss := xavA64CspStoreSpan(ins)
	bt := func() any { if pairp(ss) { return xavA64CspGtok(st, alHead(ss), true) }; return nil }()
	fs := func() any { if (pairp(bt) && alEq(alHead(bt), alSym("f"))) { return alCons(alWrap((alTail(bt) + alHead(alTail(ss)))), alWrap((alTail(bt) + alTail(alTail(ss))))) }; return nil }()
	ls := func() any { if pairp(ss) { return nil }; return xavA64CspLoadSpan(ins) }()
	lt := func() any { if pairp(ls) { return xavA64CspGtok(st, alHead(ls), true) }; return nil }()
	lw := func() any { if (pairp(lt) && alEq(alHead(lt), alSym("f"))) { return alWrap((alTail(lt) + alHead(alTail(ls)))) }; return nil }()
	pro := alAt(alAt(k, 1), j)
	return alOr(
		xavA64CspClobReadErr(st, ins, j, (!(alAt(k, 3) == nil)), alAt(k, 2)),
		func() any {
			return alOr(
				xavA64CspDynAddrErr(st, ins, j),
				func() any {
					return alOr(
						xavA64CspPpErr(st, ins, j, nn),
						func() any {
							return alOr(
								func() any {
									if (alEq(bt, alSym("fpu")) && (!(alTruthy(xavA64CspFarX16SaveP(alAt(k, 2), j))))) {
										return alCat("@", alStr(j), ": store through an x29-derived register of unknown offset")
									} else if (alEq(lt, alSym("fpu")) && (!(alTruthy(xavA64CspFarX16ReloadP(alAt(k, 2), j))))) {
										return alCat("@", alStr(j), ": load through an x29-derived register of unknown offset")
									} else if alEq(lt, alSym("tcu")) {
										return alCat("@", alStr(j), ": load through a thread-context register of unknown offset")
									} else if (pairp(fs) && (pro >= 0)) {
										return xavA64CspProStoreErr(alAt(k, 2), pro, j, nn, fs)
									} else if pairp(fs) {
										return xavA64CspBodyStoreErr(st, ins, j, nn, fs, alAt(k, 3), alAt(k, 5))
									} else if (alTruthy(fixnump(lw)) &&
										(lw < 0) &&
										alEq(alMapGetOr(alAt(st, 64), lw, alAt(st, 65)), alSym("undef"))) {
										return alCat("@", alStr(j), ": load of ", func() any { if alTruthy(xavA64CspInFpP(lw, nn)) { return "a GC" }; return "a raw" }(), " frame slot [x29 - ", alStr(alWrap((0 - lw))), "] that no store on some path to it writes")
									} else {
										return nil
									}
								}(),
								func() any {
									return xavListFold(
										func(acc any, w any) any {
											if (!(acc == nil)) {
												return acc
											} else if alEq(alHead(w), alSym("r1")) {
												return xavA64CspR1Err(st, j, alTail(w), nn, alAt(k, 6), alAt(k, 5), alAt(k, 7))
											} else {
												return xavA64CspAvailErr(st, j, alTail(w))
											}
										},
										nil,
										alMapGetOr(alAt(k, 4), j, nil),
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

// Check pass over blocks [b, nb) from their fixpoint in-states: the first diagnostic, or nil; records the x29 frame
// span of every store and load on `spans` (`j -> (lo . hi)` / `j -> (lo . w)`).
// local
func xavA64CspCheckBlks(v []any, cfg []any, insV []any, cx []any, ax []any, bstart map[any]any, k []any, b int64, nb int64) *string {
	if (b >= nb) {
		return nil
	} else {
		st := alAt(insV, b)
		if (st == nil) {
			return xavA64CspCheckBlks(v, cfg, insV, cx, ax, bstart, k, alWrap((b + 1)), nb)
		} else {
			e := xavA64CspCheckRun(
				v,
				alAt(alAt(cfg, 0), b),
				alAt(alAt(cfg, 1), b),
				st,
				cx,
				ax,
				bstart,
				k,
				alAt(alAt(cfg, 0), b),
			)
			if (!(e == nil)) {
				return e
			} else {
				return xavA64CspCheckBlks(v, cfg, insV, cx, ax, bstart, k, alWrap((b + 1)), nb)
			}
		}
	}
}

// xav-a64-csp-check-blks over one block's instructions v[j, e) (block start `s`): each instruction's pre-state checks,
// then the post-instruction availability watches of xav-a64-csp-watches on its post-state.
// local
func xavA64CspCheckRun(v []any, j int64, e int64, st []any, cx []any, ax []any, bstart map[any]any, k []any, s int64) *string {
	if (j >= e) {
		return nil
	} else {
		bid := func() any { if (j > s) { return alMapGetOr(bstart, j, -1) }; return -1 }()
		st1 := func() any { if (bid >= 0) { return xavA64CspMidRen(st, v, j, bid, ax) }; return st }()
		err := xavA64CspInsErr(st1, alAt(v, j), j, k)
		st2 := func() any { if (err == nil) { return xavA64CspStep(st1, alAt(v, j), j, cx) }; return st1 }()
		pw := func() any { if (err == nil) { return alMapGetOr(alAt(k, 4), alWrap((-2 - j)), nil) }; return nil }()
		err2 := func() any {
			if (pw == nil) {
				return nil
			} else {
				return xavListFold(
					func(acc any, w any) any {
						if (acc == nil) {
							return xavA64CspAvailErr(st2, j, alTail(w))
						} else {
							return acc
						}
					},
					nil,
					pw,
				)
			}
		}()
		if (!(err == nil)) {
			return err
		} else if (!(err2 == nil)) {
			return err2
		} else {
			return xavA64CspCheckRun(v, alWrap((j + 1)), e, st2, cx, ax, bstart, k, s)
		}
	}
}

// Straight-line x29 span vectors of `v`: `(vec stores loads)` with `stores[j] = (lo . hi)` and `loads[j] = (lo . w)`
// for frame accesses through x29 or an adjacent x29-derived address register (xav-a64-csp-xb-step, reset at labels).
// local
func xavA64CspSpans(v []any, j int64, n int64, xb any, kb any, sa []any, la []any) []any {
	if (j >= n) {
		return []any{alApply(vec, reverse(sa)), alApply(vec, reverse(la))}
	} else {
		ins := alAt(v, j)
		fs := xavA64CspFspan(ins, xb)
		ls := xavA64CspLoadSpan(ins)
		lb := func() any { if pairp(ls) { return xavA64CspFb(alHead(ls), xb) }; return nil }()
		lsp := func() any { if alTruthy(fixnump(lb)) { return alCons(alWrap((lb + alHead(alTail(ls)))), alTail(alTail(ls))) }; return nil }()
		lblP := alEq(alHead(ins), alSym("lbl"))
		return xavA64CspSpans(
			v,
			alWrap((j + 1)),
			n,
			func() any { if alTruthy(lblP) { return nil }; return xavA64CspXbStep(ins, xb, kb) }(),
			func() any { if alTruthy(lblP) { return nil }; return xavA64CspKbStep(ins, kb) }(),
			alCons(func() any { if pairp(fs) { return fs }; return nil }(), sa),
			alCons(lsp, la),
		)
	}
}

// True for a multi-value receiver label or branch (`.Lmvsng_`, `.Lmvdon_`, `.Lmv8n_`), which a site scan walks across.
// local
func xavA64CspMvCutP(ins []any) bool {
	l := func() any { if alEq(alHead(ins), alSym("lbl")) { return xavI1(ins) }; return xavA64CspBrTgt(ins) }()
	return (stringp(l) &&
		(alTruthy(xavStrStartsWithP(l, ".Lmvsng_")) ||
			alTruthy(xavStrStartsWithP(l, ".Lmvdon_")) ||
			alTruthy(xavStrStartsWithP(l, ".Lmv8n_"))))
}

// True for an instruction that ends a site scan: a cut other than a multi-value receiver label or branch, or an
// epilogue callee-saved restore `(ldp-off 20 19 29 -3)`.
// local
func xavA64CspSiteCutP(ins []any) bool {
	return ((alTruthy(xavA64CspCutP(ins)) && (!alTruthy(xavA64CspMvCutP(ins)))) ||
		alEqual(ins, []any{alSym("ldp-off"), 20, 19, 29, -3}))
}

// True for a caller-saved register a cold-safepoint plan may hold (`x0..x15`, `d0..d7`, `d16..d31`).
// local
func xavA64CspCsRegP(rg any) bool {
	return (pairp(rg) &&
		alTruthy(fixnump(alTail(rg))) &&
		(alTail(rg) >= 0) &&
		alTruthy(func() any { if alEqual(alHead(rg), "x") { return (alTail(rg) <= 15) }; return ((alTail(rg) <= 31) && ((alTail(rg) <= 7) || (alTail(rg) >= 16))) }()))
}

// `(rg off)` entries of the 8-byte caller-saved register frame access at `j` (`ld-p`: loads, else stores), from the
// span vectors `sp`.
// local
func xavA64CspAccEnts(v []any, sp []any, j int64, ldP bool) []any {
	ins := alAt(v, j)
	op := alHead(ins)
	s := func() any { if alTruthy(ldP) { return alAt(alAt(sp, 1), j) }; return alAt(alAt(sp, 0), j) }()
	lo := func() any { if pairp(s) { return alHead(s) }; return 0 }()
	raw := func() any {
		if (!pairp(s)) {
			return nil
		} else if alTruthy(member(
			op,
			func() any { if alTruthy(ldP) { return []any{alSym("ldur-x"), alSym("ldr-x")} }; return []any{alSym("stur-x"), alSym("str-x")} }(),
		)) {
			return []any{[]any{alCons("x", xavI1(ins)), lo}}
		} else if alTruthy(member(
			op,
			func() any { if alTruthy(ldP) { return []any{alSym("ldur-d"), alSym("ldr-d")} }; return []any{alSym("stur-d"), alSym("str-d")} }(),
		)) {
			return []any{[]any{alCons("d", xavI1(ins)), lo}}
		} else if alEq(op, func() any { if alTruthy(ldP) { return alSym("ldp-off") }; return alSym("stp-off") }()) {
			return []any{[]any{alCons("x", xavI1(ins)), lo}, []any{alCons("x", xavI2(ins)), alWrap((lo + 8))}}
		} else if alEq(op, func() any { if alTruthy(ldP) { return alSym("ldp-d-off") }; return alSym("stp-d-off") }()) {
			return []any{[]any{alCons("d", xavI1(ins)), lo}, []any{alCons("d", xavI2(ins)), alWrap((lo + 8))}}
		} else {
			return nil
		}
	}()
	return xavListFold(
		func(acc []any, e any) []any {
			if alTruthy(xavA64CspCsRegP(nth(0, e))) {
				return alCons(e, acc)
			} else {
				return acc
			}
		},
		nil,
		raw,
	)
}

// First index of the run containing `k` (just after the previous site cut).
// local
func xavA64CspRunStart(v []any, k int64) int64 {
	if ((k < 0) || alTruthy(xavA64CspSiteCutP(alAt(v, k)))) {
		return alWrap((k + 1))
	} else {
		return xavA64CspRunStart(v, alWrap((k - 1)))
	}
}

// First index at or after `i` ending the site scan (a site cut), or `n`.
// local
func xavA64CspRunEnd(v []any, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else if alTruthy(xavA64CspSiteCutP(alAt(v, i))) {
		return i
	} else {
		return xavA64CspRunEnd(v, alWrap((i + 1)), n)
	}
}

// True when the span `s` (`(lo . hi)` or `(lo . w)` when `w-p`) overlaps the word `[off, off + 8)`.
// local
func xavA64CspSpanHitsP(s any, off int64, wP bool) bool {
	return (pairp(s) &&
		(alHead(s) < alWrap((off + 8))) &&
		(func() any { if alTruthy(wP) { return alWrap((alHead(s) + alTail(s))) }; return alTail(s) }() > off))
}

// Index of the last store to the word `off` in v[s, j], or -1 (scanning back from `j`).
// local
func xavA64CspLastStore(sp []any, j int64, s int64, off int64) int64 {
	if (j < s) {
		return -1
	} else if alTruthy(xavA64CspSpanHitsP(alAt(alAt(sp, 0), j), off, nil)) {
		return j
	} else {
		return xavA64CspLastStore(sp, alWrap((j - 1)), s, off)
	}
}

// True when no load in v(i, k) reads the word `off`.
// local
func xavA64CspNoLoadP(sp []any, i int64, k int64, off int64) bool {
	if (i >= k) {
		return true
	} else if alTruthy(xavA64CspSpanHitsP(alAt(alAt(sp, 1), i), off, true)) {
		return nil
	} else {
		return xavA64CspNoLoadP(sp, alWrap((i + 1)), k, off)
	}
}

// Index of the first instruction from `j` in its site scan that loads (`any-p`) or stores the word `off`, or -1.
// local
func xavA64CspFirstTouch(v []any, sp []any, j int64, n int64, off int64, anyP bool) int64 {
	if ((j >= n) || alTruthy(xavA64CspSiteCutP(alAt(v, j)))) {
		return -1
	} else if ((alTruthy(anyP) && alTruthy(xavA64CspSpanHitsP(alAt(alAt(sp, 1), j), off, true))) ||
		alTruthy(xavA64CspSpanHitsP(alAt(alAt(sp, 0), j), off, nil))) {
		return j
	} else {
		return xavA64CspFirstTouch(v, sp, alWrap((j + 1)), n, off, anyP)
	}
}

// Register stored to the frame word `off` by the X store at `j` (single or either half of a pair), or -1.
// local
func xavA64CspWordSrc(v []any, sp []any, j int64, off int64) int64 {
	ins := alAt(v, j)
	s := alAt(alAt(sp, 0), j)
	if (!pairp(s)) {
		return -1
	} else if (alTruthy(member(alHead(ins), []any{alSym("stur-x"), alSym("str-x")})) && (alHead(s) == off)) {
		return xavI1(ins)
	} else if (alEq(alHead(ins), alSym("stp-off")) && (alHead(s) == off)) {
		return xavI1(ins)
	} else if (alEq(alHead(ins), alSym("stp-off")) && (alWrap((alHead(s) + 8)) == off)) {
		return xavI2(ins)
	} else {
		return -1
	}
}

// True when GPR `r` holds nil at the scrub store after `lo`: scanning back from `j`, a `(movz r 7 0)` comes before any
// instruction other than a store or a frame address computation that names `r`.
// local
func xavA64CspNilSrcP(v []any, j int64, lo int64, r int64) bool {
	if (j <= lo) {
		return nil
	} else if alEqual(alAt(v, j), []any{alSym("movz"), r, 7, 0}) {
		return true
	} else if pairp(xavA64CspStoreSpan(alAt(v, j))) {
		return xavA64CspNilSrcP(v, alWrap((j - 1)), lo, r)
	} else if (!((xavA64GprWriteMask(alAt(v, j)) & xavBit(r)) == 0)) {
		return nil
	} else {
		return xavA64CspNilSrcP(v, alWrap((j - 1)), lo, r)
	}
}

// Reload index of save entry `e` = `(rg off)` of the `bl` at `k` (run start `s`), or -1 when it is no save/reload pair:
// the word's last store before the call is the save of `rg` and no load reads it before the call, and the first access
// after the call is the reload of `rg`.
// local
func xavA64CspSaveReload(v []any, sp []any, k int64, s int64, e []any) int64 {
	off := nth(1, e)
	si := xavA64CspLastStore(sp, alWrap((k - 1)), s, off)
	ri := func() any {
		if ((si >= 0) &&
			(!(member(e, xavA64CspAccEnts(v, sp, si, nil)) == nil)) &&
			alTruthy(xavA64CspNoLoadP(sp, alWrap((si + 1)), k, off))) {
			return xavA64CspFirstTouch(v, sp, alWrap((k + 1)), alLen(v), off, true)
		} else {
			return -1
		}
	}()
	if ((ri >= 0) && (!(member(e, xavA64CspAccEnts(v, sp, ri, true)) == nil))) {
		return ri
	} else {
		return -1
	}
}

// True when the GC slot `off` reloaded at `ri` is next stored with the nil scrub from `x16` / `x17` (set to nil after the
// call at `k`).
// local
func xavA64CspScrubbedP(v []any, sp []any, ri int64, off int64, k int64) bool {
	sc := xavA64CspFirstTouch(v, sp, alWrap((ri + 1)), alLen(v), off, nil)
	return ((sc >= 0) &&
		alTruthy(func() any {
			r := xavA64CspWordSrc(v, sp, sc, off)
			return alAnd(
				((r == 16) || (r == 17)),
				func() any {
					return xavA64CspNilSrcP(v, alWrap((sc - 1)), k, r)
				},
			)
		}()))
}

// Class of a plan entry: `fp` for a D register, `val` for a GC slot, `raw` otherwise.
// local
func xavA64CspClass(rg any, off int64, nn int64) string {
	if alEqual(alHead(rg), "d") {
		return "fp"
	} else if alTruthy(xavA64CspInFpP(off, nn)) {
		return "val"
	} else {
		return "raw"
	}
}

// `(plan . unscrubbed)` of the `bl` at `k`: the save/reload pairs of caller-saved registers in its run (GC slots
// only when scrubbed with nil after the reload) as `(rg class off)`, and the GC slot pairs left unscrubbed.
func xavA64CspRecognize(v []any, sp []any, k int64, nn int64) any {
	s := xavA64CspRunStart(v, alWrap((k - 1)))
	ss := xavListFold(
		func(acc []any, j any) []any {
			return append(xavA64CspAccEnts(v, sp, j, nil), acc)
		},
		nil,
		xavA64CspRange(s, k, nil),
	)
	return xavListFold(
		func(acc any, e any) any {
			cls := xavA64CspClass(nth(0, e), nth(1, e), nn)
			ent := []any{nth(0, e), cls, nth(1, e)}
			ri := func() any { if alTruthy(member(ent, alHead(acc))) { return -1 }; return xavA64CspSaveReload(v, sp, k, s, e) }()
			if (ri < 0) {
				return acc
			} else if ((!(alEqual(cls, "val"))) || alTruthy(xavA64CspScrubbedP(v, sp, ri, nth(1, e), k))) {
				return alCons(alCons(ent, alHead(acc)), alTail(acc))
			} else {
				return alCons(alHead(acc), alCons(ent, alTail(acc)))
			}
		},
		alCons(nil, nil),
		ss,
	)
}

// Indices [s, e) as a list.
// local
func xavA64CspRange(s int64, e int64, acc []any) []any {
	if (s >= e) {
		return reverse(acc)
	} else {
		return xavA64CspRange(alWrap((s + 1)), e, alCons(s, acc))
	}
}

// True when the entry lists `a` and `b` hold the same members.
// local
func xavA64CspSetEqP(a []any, b []any) bool {
	return ((xavListLen(a) == xavListLen(b)) &&
		alTruthy(xavListFold(
			func(ok bool, x any) bool {
				return (alTruthy(ok) && (!(member(x, b) == nil)))
			},
			true,
			a,
		)))
}

// True when `ins` writes plan register `rg`.
// local
func xavA64CspWritesP(ins []any, rg any) bool {
	if alEqual(alHead(rg), "x") {
		return (!((xavA64GprWriteMask(ins) & xavBit(alTail(rg))) == 0))
	} else {
		return (alTruthy(member(alHead(ins), []any{alSym("bl"), alSym("blr")})) ||
			(!((xavA64FpDestMask(ins) & xavBit(alTail(rg))) == 0)))
	}
}

// A-CSP-5: between the call at `k` and the reload at `ri`, a saved register (an ABI result register `x0..x7` / `d0..d7`
// included: a result is captured by reading it, never by writing the saved register) is never written, except by the
// far-offset address `sub Xr, x29, #k` of its own `ldr Xr, [Xr]` reload.
// local
func xavA64CspReloadErr(v []any, j int64, ri int64, rg any) *string {
	if (j >= ri) {
		return nil
	} else if (alEqual(alHead(rg), "x") &&
		alEqual(xavI2(alAt(v, ri)), alTail(rg)) &&
		alTruthy(xavA64CspAddrChainP(v, j, ri, alTail(rg)))) {
		return nil
	} else if (alEqual(alHead(rg), "x") &&
		(alTail(rg) >= 1) &&
		(alTail(rg) <= 7) &&
		alEqual(alAt(v, j), []any{alSym("csel"), alTail(rg), alTail(rg), 16, "gt"}) &&
		(j > 0) &&
		alEq(alHead(alAt(v, alWrap((j - 1)))), alSym("ccmp-i"))) {
		return xavA64CspReloadErr(v, alWrap((j + 1)), ri, rg)
	} else if alTruthy(xavA64CspWritesP(alAt(v, j), rg)) {
		return alCat("@", alStr(j), ": saved ", alHead(rg), alStr(alTail(rg)), " written between the call and its reload")
	} else {
		return xavA64CspReloadErr(v, alWrap((j + 1)), ri, rg)
	}
}

// True when v[j, ri) is the far-offset address chain of register `r` for its reload at `ri`: immediate adds and
// subtracts into `r`, the first from x29, the others from `r`.
// local
func xavA64CspAddrChainP(v []any, j int64, ri int64, r int64) bool {
	if (j >= ri) {
		return true
	} else if alTruthy(func() any {
		ins := alAt(v, j)
		return alAnd(
			member(alHead(ins), []any{alSym("sub-i"), alSym("sub-i12"), alSym("add-i"), alSym("add-i12")}),
			func() any {
				return (alEqual(xavI1(ins), r) && (alEqual(xavI2(ins), 29) || alEqual(xavI2(ins), r)))
			},
		)
	}()) {
		return xavA64CspAddrChainP(v, alWrap((j + 1)), ri, r)
	} else {
		return nil
	}
}

// All per-entry site rules for the plan `ents` of the `bl` at `k` (`nn` the counted slot count): the save area matches
// the class and no saved register is overwritten before its reload.
// local
func xavA64CspSiteEntsErr(v []any, sp []any, k int64, ents []any, nn int64) *string {
	if (ents == nil) {
		return nil
	} else {
		e := alHead(ents)
		off := nth(2, e)
		valP := alEqual(nth(1, e), "val")
		s := xavA64CspRunStart(v, alWrap((k - 1)))
		ri := xavA64CspSaveReload(v, sp, k, s, []any{nth(0, e), off})
		areaOk := func() any { if alTruthy(valP) { return xavA64CspInFpP(off, nn) }; return (alWrap((off + 8)) <= alWrap((-8 * alWrap((nn + 1))))) }()
		re := func() any { if (alTruthy(areaOk) && (ri >= 0)) { return xavA64CspReloadErr(v, alWrap((k + 1)), ri, nth(0, e)) }; return nil }()
		if (!alTruthy(areaOk)) {
			return alCat("plan entry ", alStr(e), " save slot does not match its class")
		} else if (ri < 0) {
			return alCat("plan entry ", alStr(e), " is not saved and reloaded around its call")
		} else if (!(re == nil)) {
			return re
		} else {
			return xavA64CspSiteEntsErr(v, sp, k, alTail(ents), nn)
		}
	}
}

// Normalized `(rg class off)` of a parsed plan entry, or nil when its register name is invalid.
// local
func xavA64CspNormEnt(e []any) any {
	rg := xavA64CspReg(nth(0, e))
	if (rg == nil) {
		return nil
	} else {
		return []any{rg, xavA64CspAtom(nth(1, e)), nth(2, e)}
	}
}

// Map `idx -> normalized plan` of the claimed sites, or a diagnostic (duplicate index, bad register name).
// local
func xavA64CspSitesMap(sites any, m map[any]any) any {
	if (sites == nil) {
		return m
	} else {
		s := alHead(sites)
		pl := xavListFold(
			func(acc any, e any) any {
				if (stringp(acc) || (xavA64CspNormEnt(e) == nil)) {
					return "bad"
				} else {
					return alCons(xavA64CspNormEnt(e), acc)
				}
			},
			nil,
			alTail(nth(2, s)),
		)
		if alHas(m, nth(1, s)) {
			return alCat("duplicate site record at ", alStr(nth(1, s)))
		} else if stringp(pl) {
			return alCat("site ", alStr(nth(1, s)), " names an invalid plan register")
		} else {
			return xavA64CspSitesMap(
				alTail(sites),
				alPut(m, nth(1, s), func() any { if (pl == nil) { return alSym("empty") }; return pl }()),
			)
		}
	}
}

// True for a call origin whose cold path may carry a cold-safepoint save plan: an allocation slow path `(rt alloc)` or
// an unbound origin (a hot backend call such as a write-barrier `rt_rem_slot` keeps its spilled values in GC slots,
// which are roots, and needs no scrub).
// local
func xavA64CspColdCapableP(o any) bool {
	h := xavA64CspHead(o)
	return (alEqual(h, "none") ||
		(alEqual(h, "rt") && pairp(alTail(o)) && alEqual(xavA64CspAtom(nth(1, o)), "alloc")))
}

// local
func xavA64CspSitesLoop(v []any, sp []any, i int64, n int64, nn int64, sm map[any]any, k int64, cm map[any]any, skip map[any]any) *string {
	if (i >= n) {
		if (k == alLen(sm)) {
			return nil
		} else {
			return "site record names an instruction that is no bl"
		}
	} else if ((!(alEq(alHead(alAt(v, i)), alSym("bl")))) || (alHas(skip, i) && (!(alHas(sm, i))))) {
		return xavA64CspSitesLoop(v, sp, alWrap((i + 1)), n, nn, sm, k, cm, skip)
	} else {
		rr := xavA64CspRecognize(v, sp, i, nn)
		rec := alHead(rr)
		cl0 := alMapGetOr(sm, i, nil)
		cl := func() any { if alEq(cl0, alSym("empty")) { return nil }; return cl0 }()
		if (pairp(alTail(rr)) &&
			(nth(2, alMapGetOr(cm, i, []any{i, []any{alSym("none")}, 1})) == 1) &&
			((!(cl0 == nil)) ||
				alTruthy(xavA64CspColdCapableP(nth(1, alMapGetOr(cm, i, []any{i, []any{alSym("none")}, 1})))))) {
			return alCat("@", alStr(i), ": GC slot saved and reloaded around the call without a nil scrub: ", alStr(alTail(rr)))
		} else if ((rec == nil) && (cl0 == nil)) {
			return xavA64CspSitesLoop(v, sp, alWrap((i + 1)), n, nn, sm, k, cm, skip)
		} else if (cl0 == nil) {
			return alCat("@", alStr(i), ": bl saves and reloads caller-saved registers but has no site record")
		} else if (alTail(xavA64CspOrigin(v, i, n)) == 0) {
			return alCat("@", alStr(i), ": site record on a noreturn trap call")
		} else if (!(alTruthy(xavA64CspSetEqP(cl, rec)))) {
			return alCat("@", alStr(i), ": site plan ", alStr(cl), " differs from the machine saves and reloads ", alStr(rec))
		} else {
			ee := xavA64CspSiteEntsErr(v, sp, i, cl, nn)
			if stringp(ee) {
				return alCat("@", alStr(i), ": ", ee)
			} else {
				return xavA64CspSitesLoop(v, sp, alWrap((i + 1)), n, nn, sm, alWrap((k + 1)), cm, skip)
			}
		}
	}
}

// Set of the call indices whose record is an `(air ...)` origin of an AIR call that is no eligible cold safepoint: an
// ordinary call, whose frame stores and loads around it are spills, not a save plan.
// local
func xavA64CspOrdinary(prep []any, af any, cm map[any]any) map[any]any {
	if (!vecp(af)) {
		return map[any]any{}
	} else {
		return alMapFold(func(m map[any]any, j int64, r any) map[any]any {
			o := nth(1, r)
			if (alEqual(xavA64CspHead(o), "air") &&
				(xavListLen(o) == 4) &&
				alTruthy(fixnump(nth(1, o))) &&
				alTruthy(fixnump(nth(2, o))) &&
				(!(alTruthy(xavA64CspEligibleP(prep, af, nth(1, o), nth(2, o)))))) {
				return alNarrow[map[any]any](alPut(m, j, true))
			} else {
				return m
			}
		}, map[any]any{}, cm)
	}
}

// A-CSP-1 eligibility in both directions: a site record on an AIR call is on the main-path call of an eligible one (a
// backend call of an AIR instruction's lowering, such as an `(rt alloc)` slow path, keeps its machine-checked save
// plan), and every eligible AIR call's machine call has a site record.
// local
func xavA64CspEligErr(prep []any, af []any, cm map[any]any, sm map[any]any, bound map[any]any, ov []any) *string {
	return alOr(
		alMapFold(func(acc any, j int64, pl any) any {
			if (!(acc == nil)) {
				return acc
			} else {
				rec := alMapGetOr(cm, j, nil)
				o := func() any { if pairp(rec) { return nth(1, rec) }; return nil }()
				ow := func() any { if (j < alLen(ov)) { return alAt(ov, j) }; return nil }()
				if (alEqual(xavA64CspHead(o), "air") &&
					alEqual(xavA64CspPath(nth(3, o)), "main") &&
					alTruthy(xavA64CspEligibleP(prep, af, nth(1, o), nth(2, o)))) {
					return nil
				} else if alEqual(xavA64CspHead(o), "air") {
					return alCat("@", alStr(j), ": site record on a call that is no eligible cold safepoint")
				} else if (vecp(ow) || alEq(ow, alSym("any"))) {
					return nil
				} else {
					return alCat("@", alStr(j), ": site record on a call outside every AIR instruction")
				}
			}
		}, nil, sm),
		func() any {
			return alMapFold(func(acc any, key int64, cs any) any {
				if (!(acc == nil)) {
					return acc
				} else {
					bid := alWrap((alShr(key, 16) - 1))
					idx := alWrap(((key & 65535) - 1))
					m := xavA64CspAlistV("main", cs)
					if (pairp(m) && alTruthy(xavA64CspEligibleP(prep, af, bid, idx)) && (!(alHas(sm, alHead(m))))) {
						return alCat("@", alStr(alHead(m)), ": eligible cold safepoint call (", alStr(bid), " ", alStr(idx), ") has no site record")
					} else {
						return nil
					}
				}
			}, nil, bound)
		},
	)
}

// Map `value name -> (bid idx pos)` of every instruction destination of `af`.
// local
func xavA64CspDefSites(af []any) map[any]any {
	return xavListFold(
		func(m map[any]any, b any) map[any]any {
			return alHead(xavListFold(
				func(acc any, pi any) any {
					return alCons(alHead(xavListFold(
						func(a any, d any) any {
							return alCons(alPut(alHead(a), alHead(d), []any{alAt(b, 0), alTail(acc), alTail(a)}), alWrap((alTail(a) + 1)))
						},
						alCons(alHead(acc), 0),
						nth(0, pi),
					)), alWrap((alTail(acc) + 1)))
				},
				alCons(m, 0),
				alAt(b, 3),
			))
		},
		map[any]any{},
		alAt(af, 1),
	)
}

// Diagnostic for one def anchor `(path j res)` of value `nm` at `(bid idx pos)` with location `loc`, or nil: the
// anchor lies in the instruction's range for its path, carries the value's result position, and writes the location
// in a role of the op: an AIR call's result is written by its bound machine call (`x0`, `d0` for an `f64` / `f32`),
// any other result by an instruction writing the register (a backend runtime call of the op's lowering: its `x0`),
// never by the machine call of another AIR call.
// local
func xavA64CspAnchorErr(af []any, v []any, ov []any, bound map[any]any, sp []any, nm string, ds []any, a []any, loc string, hm map[any]any, cm map[any]any) *string {
	if alTruthy(xavA64CspDupAnchorP(a)) {
		return xavA64CspDupAnchorErr(af, v, ov, nm, ds, a)
	} else {
		return xavA64CspMainAnchorErr(af, v, ov, bound, sp, nm, ds, a, loc, hm, cm)
	}
}

// Diagnostic for a duplicate-range anchor `(dup J POS LOC)` of value `nm` at `(bid idx pos)`, or nil: index J lies in
// a duplicate range of the value's AIR instruction, which is no call or identity copy, result position 0, and writes
// register LOC.
// local
func xavA64CspDupAnchorErr(af []any, v []any, ov []any, nm string, ds []any, a []any) *string {
	j := nth(1, a)
	ow := func() any { if ((j >= 0) && (j < alLen(v))) { return alAt(ov, j) }; return nil }()
	pi := xavA64CspAirIns(af, nth(0, ds), nth(1, ds))
	slot := xavA64CspLocSlot(nth(3, a))
	if (!(vecp(ow) &&
		alEqual(alAt(ow, 2), "dup") &&
		(alAt(ow, 0) == nth(0, ds)) &&
		(alAt(ow, 1) == nth(1, ds)))) {
		return alCat("duplicate def anchor of ", nm, " lies outside the duplicates of its AIR instruction")
	} else if ((pi == nil) ||
		alTruthy(xavA64CspCallOpP(nth(1, pi))) ||
		alTruthy(xavA64CspCopyOpP(nth(1, pi))) ||
		(!(nth(2, a) == 0)) ||
		(!(nth(2, ds) == 0))) {
		return alCat("duplicate def anchor of ", nm, " on no computed result")
	} else if (slot < 0) {
		return alCat("def location ", nth(3, a), " of ", nm, " is no register")
	} else if alTruthy(func() any { if (slot < 32) { return ((xavA64GprWriteMask(alAt(v, j)) & xavBit(slot)) == 0) }; return ((xavA64FpDestMask(alAt(v, j)) & xavBit(alWrap((slot - 32)))) == 0) }()) {
		return alCat("duplicate def anchor of ", nm, " does not write ", nth(3, a))
	} else {
		return nil
	}
}

// xav-a64-csp-anchor-err of a main, fast, slow or cold path anchor.
// local
func xavA64CspMainAnchorErr(af []any, v []any, ov []any, bound map[any]any, sp []any, nm string, ds []any, a []any, loc string, hm map[any]any, cm map[any]any) *string {
	path := xavA64CspPath(nth(0, a))
	j := nth(1, a)
	pi := xavA64CspAirIns(af, nth(0, ds), nth(1, ds))
	op := nth(1, pi)
	slot := xavA64CspLocSlot(loc)
	ow := func() any { if ((j >= 0) && (j < alLen(v))) { return alAt(ov, j) }; return nil }()
	ins := func() any { if vecp(ow) { return alAt(v, j) }; return nil }()
	fpP := member(alMapGetOr(alAt(af, 3), nm, "val"), []any{"f64", "f32"})
	if alTruthy(xavStrStartsWithP(loc, "=")) {
		return xavA64CspAliasErr(af, v, hm, nm, ds, a, alSub(loc, 1, alLen(loc)))
	} else if (!(vecp(ow) &&
		(alAt(ow, 0) == nth(0, ds)) &&
		alEqual(alAt(ow, 2), path) &&
		((alAt(ow, 1) == nth(1, ds)) ||
			alTruthy(xavA64CspFusedIntoP(hm, v, nth(0, ds), nth(1, ds), alAt(ow, 1)))))) {
		return alCat("def anchor of ", nm, " lies outside the ", path, " range of its AIR instruction")
	} else if (!(nth(2, a) == nth(2, ds))) {
		return alCat("def anchor of ", nm, " names result position ", alStr(nth(2, a)))
	} else if (slot < 0) {
		return alCat("def location ", loc, " of ", nm, " is no register")
	} else if (alTruthy(xavA64CspCallOpP(op)) && (nth(2, ds) == 0)) {
		if (alEqual(xavA64CspAlistV(path, alMapGetOr(bound, xavA64CspPk(nth(0, ds), nth(1, ds)), nil)), alCons(j, path)) &&
			alEqual(loc, func() any { if alTruthy(fpP) { return "d0" }; return "x0" }())) {
			return nil
		} else {
			return alCat("def of call result ", nm, " is not its machine call writing ", func() any { if alTruthy(fpP) { return "d0" }; return "x0" }())
		}
	} else if (alTruthy(xavA64CspCallOpP(op)) &&
		alEqual(xavA64CspAlistV(path, alMapGetOr(bound, xavA64CspPk(nth(0, ds), nth(1, ds)), nil)), alCons(j, path))) {
		if alEqual(loc, xavA64CspAbiRes(nth(0, pi), nth(2, ds), 0, 0, 0)) {
			return nil
		} else {
			return alCat("def of call result ", nm, " at its call is not its ABI result register")
		}
	} else if (alTruthy(member(alHead(ins), []any{alSym("bl"), alSym("blr")})) &&
		alEqual(xavA64CspHead(nth(1, alMapGetOr(cm, j, []any{j, []any{alSym("air")}, 0}))), "air")) {
		return alCat("def of ", nm, " is bound to the call of another AIR instruction")
	} else if (alTruthy(member(alHead(ins), []any{alSym("bl"), alSym("blr")})) && (!(alEqual(loc, "x0")))) {
		return alCat("def of ", nm, " at a backend call is not its result x0")
	} else if alTruthy(func() any { if (slot < 32) { return ((xavA64GprWriteMask(ins) & xavBit(slot)) == 0) }; return ((xavA64FpDestMask(ins) & xavBit(alWrap((slot - 32)))) == 0) }()) {
		return alCat("def anchor of ", nm, " does not write ", loc)
	} else {
		return nil
	}
}

// ABI register of result `pos` of the destinations `ds` (`(name . type)`) of a multi-result call: `x<g>` / `d<f>` with
// `g` / `f` the GPR and FP results before it (from position `i`), "" past the eighth of its class.
// local
func xavA64CspAbiRes(ds []any, pos int64, i int64, g int64, f int64) string {
	fpP := alAnd(pairp(ds), func() any { return member(alTail(alHead(ds)), []any{"f64", "f32"}) })
	if (ds == nil) {
		return ""
	} else if (i == pos) {
		if (func() any { if alTruthy(fpP) { return f }; return g }() >= 8) {
			return ""
		} else if alTruthy(fpP) {
			return alCat("d", alStr(f))
		} else {
			return alCat("x", alStr(g))
		}
	} else {
		return xavA64CspAbiRes(
			alTail(ds),
			pos,
			alWrap((i + 1)),
			func() any { if alTruthy(fpP) { return g }; return alWrap((g + 1)) }(),
			func() any { if alTruthy(fpP) { return alWrap((f + 1)) }; return f }(),
		)
	}
}

// True for the one-operand AIR-L identity ops (same-width bit reinterpretations, moves and refinements), whose result
// holds its operand's bits (a load is no identity: it reads memory at its operand).
// local
func xavA64CspCopyOpP(op string) bool {
	return member(
		op,
		[]any{"l.val.bits", "l.bits.val", "l.bitcast", "l.mov", "h.refine", "l.ptr.val", "l.val.ptr"},
	)
}

// True when no instruction of v[s, e) writes a register other than the scratch `x16` / `x17` (stores and compares
// only: RA glue of a copy).
// local
func xavA64CspNoRegWriteP(v []any, s int64, e int64) bool {
	if (s >= e) {
		return true
	} else if alEqual(alAt(v, s), []any{alSym("mov-rr"), 29, 31}) {
		return xavA64CspNoRegWriteP(v, alWrap((s + 1)), e)
	} else if (!((xavA64GprWriteMask(alAt(v, s)) & alWrap((alWrap((2147483647 - 65536)) - 131072))) == 0)) {
		return nil
	} else if (!(xavA64FpDestMask(alAt(v, s)) == 0)) {
		return nil
	} else {
		return xavA64CspNoRegWriteP(v, alWrap((s + 1)), e)
	}
}

// Diagnostic for a copy binding `(main -1 0)` / `=SRC` of value `nm` at `(bid idx pos)`, or nil: an identity AIR
// instruction (xav-a64-csp-copy-op-p, or `l.fix.word` of a tag-0 word) whose range writes no register and whose only
// operand is `src` (the result shares its operand's token).
// local
func xavA64CspAliasErr(af []any, v []any, hm map[any]any, nm string, ds []any, a []any, src string) *string {
	pi := xavA64CspAirIns(af, nth(0, ds), nth(1, ds))
	h := alMapGetOr(hm, xavA64CspPk(nth(0, ds), nth(1, ds)), nil)
	op := nth(1, pi)
	if ((nth(1, a) == -1) &&
		(nth(2, a) == 0) &&
		pairp(h) &&
		alTruthy(xavA64CspNoRegWriteP(v, nth(0, h), nth(1, h))) &&
		alEqual(xavA64CspUses(pi, nil), []any{src}) &&
		(alTruthy(xavA64CspCopyOpP(op)) ||
			(alEqual(op, "l.fix.word") && alTruthy(xavAirClausesHasAttrP(nth(3, pi), "tag0"))))) {
		return nil
	} else {
		return alCat("copy binding of ", nm, " to ", src, " is no codeless identity instruction")
	}
}

// True when AIR instruction `(bid, idx)` has a hot range of no code (empty, or its block's label only) and `i2` is the
// nearest instruction of its block with code after it or before it (the neighbour its lowering was merged into).
// local
func xavA64CspFusedIntoP(hm map[any]any, v []any, bid int64, idx int64, i2 int64) bool {
	h := alMapGetOr(hm, xavA64CspPk(bid, idx), nil)
	return (pairp(h) &&
		alTruthy(xavA64CspNocodeP(v, nth(0, h), nth(1, h))) &&
		(((i2 > idx) && alTruthy(xavA64CspNocodeBetweenP(hm, v, bid, alWrap((idx + 1)), i2))) ||
			((i2 < idx) && alTruthy(xavA64CspNocodeBetweenP(hm, v, bid, alWrap((i2 + 1)), idx)))))
}

// True when v[s, e) holds no instruction but labels.
// local
func xavA64CspNocodeP(v []any, s int64, e int64) bool {
	if (s >= e) {
		return true
	} else if (!(alEq(alHead(alAt(v, s)), alSym("lbl")))) {
		return nil
	} else {
		return xavA64CspNocodeP(v, alWrap((s + 1)), e)
	}
}

// True when the hot ranges of instructions [i, k) of block `bid` hold no code (xav-a64-csp-nocode-p).
// local
func xavA64CspNocodeBetweenP(hm map[any]any, v []any, bid int64, i int64, k int64) bool {
	if (i >= k) {
		return true
	} else if alTruthy(func() any {
		h := alMapGetOr(hm, xavA64CspPk(bid, i), nil)
		return (pairp(h) && (!(alTruthy(xavA64CspNocodeP(v, nth(0, h), nth(1, h))))))
	}()) {
		return nil
	} else {
		return xavA64CspNocodeBetweenP(hm, v, bid, alWrap((i + 1)), k)
	}
}

// True when the hot ranges of instructions [i, k) of block `bid` are all empty.
// local
func xavA64CspEmptyBetweenP(hm map[any]any, bid int64, i int64, k int64) bool {
	if (i >= k) {
		return true
	} else if alTruthy(func() any {
		h := alMapGetOr(hm, xavA64CspPk(bid, i), nil)
		return (pairp(h) && (nth(0, h) < nth(1, h)))
	}()) {
		return nil
	} else {
		return xavA64CspEmptyBetweenP(hm, bid, alWrap((i + 1)), k)
	}
}

// A-CSP-0 def check: `(values err defmap aliases)` with `defmap` mapping each anchor index to its `(name . slot)` writes
// (and -2 to the parameter register map of xav-a64-csp-param-locs); every record names an AIR value once, every anchor
// checks (xav-a64-csp-anchor-err) and no two values share an anchor.
// local
func xavA64CspDefsCheck(af []any, v []any, ov []any, bound map[any]any, sp []any, ds0 []any, hm map[any]any, cm map[any]any) (*string, map[any]any, map[any]any) {
	dsites := xavA64CspDefSites(af)
	prmP := func(d any) bool {
		return alEqual(nth(1, d), []any{[]any{alSym("main"), -2, 0}})
	}
	ds := xavListFold(
		func(a []any, d any) []any {
			if alTruthy(prmP(d)) {
				return a
			} else {
				return append(a, []any{d})
			}
		},
		nil,
		ds0,
	)
	pl := xavA64CspParamLocs(
		af,
		xavListFold(
			func(a []any, d any) []any {
				if alTruthy(prmP(d)) {
					return alCons(d, a)
				} else {
					return a
				}
			},
			nil,
			ds0,
		),
	)
	r := func() any { if stringp(pl) { return []any{pl, map[any]any{}} }; return xavA64CspDefsFold(af, v, ov, bound, sp, ds, dsites, hm, cm) }()
	return nth(0, r), func() any { if stringp(pl) { return nth(1, r) }; return alPut(nth(1, r), -2, pl) }(), xavListFold(
		func(m map[any]any, d any) map[any]any {
			if alTruthy(xavStrStartsWithP(nth(2, d), "=")) {
				return alNarrow[map[any]any](alPut(m, nth(0, d), alSub(nth(2, d), 1, alLen(nth(2, d)))))
			} else {
				return m
			}
		},
		map[any]any{},
		ds,
	)
}

// Map `parameter -> register slot` of the block-parameter records `ps` (`(NAME ((main -2 0)) LOC)`: the register a block
// parameter takes at its block's entry), or a diagnostic (no block parameter of `af`, a duplicate, no register).
// local
func xavA64CspParamLocs(af []any, ps []any) any {
	all := xavListFold(
		func(m map[any]any, b any) map[any]any {
			return xavListFold(
				func(m2 map[any]any, p any) map[any]any {
					return alNarrow[map[any]any](alPut(m2, alHead(p), true))
				},
				m,
				alAt(b, 2),
			)
		},
		map[any]any{},
		alAt(af, 1),
	)
	return xavListFold(
		func(acc any, d any) any {
			if stringp(acc) {
				return acc
			} else if (!(alHas(all, nth(0, d)))) {
				return alCat("parameter record names no block parameter: ", nth(0, d))
			} else if alHas(acc, nth(0, d)) {
				return alCat("duplicate parameter record of ", nth(0, d))
			} else if (xavA64CspParamLocSlot(nth(2, d)) == -1) {
				return alCat("parameter location ", nth(2, d), " of ", nth(0, d), " is no register")
			} else {
				return alPut(acc, nth(0, d), xavA64CspParamLocSlot(nth(2, d)))
			}
		},
		map[any]any{},
		ps,
	)
}

// Fold of xav-a64-csp-defs-check over the def records `ds`: `(err defmap seen)`.
// local
func xavA64CspDefsFold(af []any, v []any, ov []any, bound map[any]any, sp []any, ds []any, dsites map[any]any, hm map[any]any, cm map[any]any) []any {
	return xavListFold(
		func(acc any, d any) any {
			err := nth(0, acc)
			dm := nth(1, acc)
			seen := nth(2, acc)
			if (!(err == nil)) {
				return acc
			} else if alHas(seen, nth(0, d)) {
				return []any{alCat("duplicate def record of ", nth(0, d)), dm, seen}
			} else if (!(alHas(dsites, nth(0, d)))) {
				return []any{alCat("def record names no AIR-L value: ", nth(0, d)), dm, seen}
			} else {
				ae := xavListFold(
					func(e any, a any) any {
						if (e == nil) {
							return xavA64CspAnchorErr(
								af,
								v,
								ov,
								bound,
								sp,
								nth(0, d),
								alGet(dsites, nth(0, d)),
								a,
								nth(2, d),
								hm,
								cm,
							)
						} else {
							return e
						}
					},
					nil,
					nth(1, d),
				)
				if (!(ae == nil)) {
					return []any{ae, dm, seen}
				} else if ((!(alTruthy(xavStrStartsWithP(nth(2, d), "=")))) &&
					alTruthy(xavListFold(
						func(acc2 bool, a any) bool {
							return (alTruthy(acc2) ||
								alTruthy(xavListFold(
									func(x bool, w any) bool {
										return (alTruthy(x) || alEqual(nth(1, w), xavA64CspLocSlot(xavA64CspAnchorLoc(a, nth(2, d)))))
									},
									nil,
									alMapGetOr(dm, nth(1, a), nil),
								)))
						},
						nil,
						nth(1, d),
					))) {
					return []any{alCat("two values share the def anchor of ", nth(0, d)), dm, seen}
				} else {
					return []any{
						nil,
						func() any {
							if alTruthy(xavStrStartsWithP(nth(2, d), "=")) {
								return dm
							} else {
								return xavListFold(
									func(m map[any]any, a any) map[any]any {
										return alNarrow[map[any]any](alPut(m, nth(1, a), alCons([]any{
											nth(0, d),
											xavA64CspLocSlot(xavA64CspAnchorLoc(a, nth(2, d))),
											alOr(
												xavA64CspDupAnchorP(a),
												func() any {
													return xavA64CspInOwnP(hm, alGet(dsites, nth(0, d)), nth(1, a))
												},
											),
										}, alMapGetOr(m, nth(1, a), nil))))
									},
									dm,
									nth(1, d),
								)
							}
						}(),
						alPut(seen, nth(0, d), true),
					}
				}
			}
		},
		[]any{nil, map[any]any{}, map[any]any{}},
		ds,
	)
}

// AIR positions `(bid . idx)` of `af` reading value `nm` (operands, and terminator reads under the live-in sets `li`).
// local
func xavA64CspUsePos(af []any, li any, nm string) []any {
	return xavListFold(
		func(acc []any, b any) []any {
			iv := alAt(b, 6)
			a1 := xavListFold(
				func(a []any, i any) []any {
					if alTruthy(member(nm, xavA64CspUses(alAt(iv, i), nil))) {
						return alCons(alCons(alAt(b, 0), i), a)
					} else {
						return a
					}
				},
				acc,
				xavA64CspRange(0, alLen(iv), nil),
			)
			if alTruthy(member(nm, xavA64CspTermUses(af, li, alAt(b, 4)))) {
				return alCons(alCons(alAt(b, 0), alLen(iv)), a1)
			} else {
				return a1
			}
		},
		nil,
		alAt(af, 1),
	)
}

// Watch map `j -> ((r1 . names) | (avail . names) ...)` of the site calls `sites` (`(j bid idx held)`, `held` the names
// some register or frame word holds just before the call): no `ptr` or vector live across the call and every `val` of
// `L(c)` rooted (xav-a64-csp-r1-err), and every value of `L(c)` held before the call and every result of the call still
// available after the call, at every later instruction of the call's block that reads it and,
// when it is live out, where the call's straight-line run ends or at the block's terminator, or after the block's last
// instruction when the terminator has no code of its own (key `-2 - j`, checked once instruction `j` ran) (A-CSP-5: a
// missing or wrong reload, or a reload overwriting a result before its capture, loses a token).
// local
func xavA64CspWatches(af []any, li []any, hm map[any]any, cmCold map[any]any, sites []any, w map[any]any, al map[any]any, v []any, cs map[any]any, gcs map[any]any) map[any]any {
	if (sites == nil) {
		return w
	} else {
		s := alHead(sites)
		j := nth(0, s)
		bid := nth(1, s)
		idx := nth(2, s)
		la := xavA64CspLiveAcross(af, li, bid, idx)
		lc0 := xavListFold(
			func(a []any, nm any) []any {
				if alHas(cs, nm) {
					return a
				} else {
					return alCons(xavA64CspRoot(al, nm, 16), a)
				}
			},
			nil,
			la,
		)
		lty := xavListFold(
			func(m map[any]any, nm any) map[any]any {
				if alHas(cs, nm) {
					return m
				} else {
					r := xavA64CspRoot(al, nm, 16)
					ty := func() any { if alTruthy(member(alMapGetOr(gcs, r, nil), []any{alSym("b1"), alSym("tag0")})) { return "i64" }; return alMapGetOr(alAt(af, 3), nm, "val") }()
					if alEqual(alMapGetOr(m, r, ""), "val") {
						return m
					} else {
						return alNarrow[map[any]any](alPut(m, r, ty))
					}
				}
			},
			map[any]any{},
			la,
		)
		lc := xavListFold(
			func(a []any, nm any) []any {
				if alHas(nth(3, s), nm) {
					return alCons(nm, a)
				} else {
					return a
				}
			},
			nil,
			lc0,
		)
		pi := xavA64CspAirIns(af, bid, idx)
		res := func() any {
			if alTruthy(xavA64CspCallOpP(nth(1, pi))) {
				return xavListFold(
					func(a []any, d any) []any {
						return alCons(xavA64CspRoot(al, alHead(d), 16), a)
					},
					nil,
					nth(0, pi),
				)
			} else {
				return nil
			}
		}()
		ni := alLen(alAt(alAt(alAt(af, 10), bid), 6))
		w1 := alPut(w, j, alCons(alCons(alSym("r1"), alMapFold(func(a []any, nm any, ty any) []any {
			return alCons(alCons(nm, ty), a)
		}, nil, lty)), alMapGetOr(w, j, nil)))
		tr := alMapGetOr(hm, xavA64CspPk(bid, ni), nil)
		lt := xavA64CspLiveBefore(af, li, bid, alWrap((ni - 1)))
		lco := xavListFold(
			func(a []any, nm any) []any {
				if alTruthy(xavA64CspLiveRootP(lt, al, nm)) {
					return alCons(nm, a)
				} else {
					return a
				}
			},
			nil,
			append(res, lc),
		)
		tj0 := func() any {
			if (!pairp(tr)) {
				return -1
			} else if (nth(0, tr) < nth(1, tr)) {
				return nth(0, tr)
			} else {
				return alWrap((xavA64CspBlkLastEnd(hm, bid, ni, -1) - 1))
			}
		}()
		cut := xavA64CspFirstCut(v, alWrap((j + 1)), tj0)
		lblCutP := (((cut >= 0) && alEq(alHead(alAt(v, cut)), alSym("lbl"))) ||
			((cut < 0) && (tj0 > j) && alEq(alHead(alAt(v, tj0)), alSym("lbl"))))
		tj := func() any {
			if ((cut >= 0) && alEq(alHead(alAt(v, cut)), alSym("lbl"))) {
				return alWrap((cut - 1))
			} else if (cut >= 0) {
				return cut
			} else if alTruthy(lblCutP) {
				return alWrap((tj0 - 1))
			} else {
				return tj0
			}
		}()
		postP := alOr(lblCutP, func() any { return ((cut < 0) && pairp(tr) && (nth(0, tr) >= nth(1, tr))) })
		wk := func() any { if alTruthy(postP) { return alWrap((-2 - tj)) }; return tj }()
		w2 := func() any { if ((tj > j) || (alTruthy(postP) && (tj == j))) { return alPut(w1, wk, alCons(alCons(alSym("avail"), lco), alMapGetOr(w1, wk, nil))) }; return w1 }()
		iv := alAt(alAt(alAt(af, 10), bid), 6)
		w3 := xavA64CspColdWatch(v, cmCold, bid, idx, j, lc, res, lco, iv, ni, al, w2)
		return xavA64CspWatches(
			af,
			li,
			hm,
			cmCold,
			alTail(sites),
			xavA64CspBlkWatches(
				iv,
				alWrap((idx + 1)),
				ni,
				hm,
				bid,
				idx,
				j,
				al,
				xavA64CspSetOf(append(res, lc)),
				w3,
			),
			al,
			v,
			cs,
			gcs,
		)
	}
}

// Watch point of a use at position `u` of block `bid` (hot range start `s0`) after the call at `j` (position `idx`):
// `s0` when the use's range has code, else the start of the nearest earlier position's non-empty range after `j` (its
// lowering merged into that code, which may read the value first), else `s0`.
// local
func xavA64CspUsePoint(hm map[any]any, bid int64, u int64, idx int64, j int64, s0 int64) int64 {
	h := alMapGetOr(hm, xavA64CspPk(bid, u), nil)
	if (pairp(h) && (nth(0, h) < nth(1, h))) {
		if (nth(0, h) > j) {
			return nth(0, h)
		} else {
			return s0
		}
	} else if (u <= alWrap((idx + 1))) {
		return s0
	} else {
		p := xavA64CspUsePoint(hm, bid, alWrap((u - 1)), idx, j, s0)
		if (p > j) {
			return p
		} else {
			return s0
		}
	}
}

// Set of the constant values of `af`: `h.const` results and the one-operand identities of no variable (a constant `f64`
// bit pattern), whose words the collector never moves, so they need no root and the register allocator rebuilds them at
// their uses.
// local
func xavA64CspConsts(af []any) map[any]any {
	return xavListFold(
		func(m map[any]any, b any) map[any]any {
			return xavListFold(
				func(m2 map[any]any, pi []any) map[any]any {
					ds := nth(0, pi)
					if (pairp(ds) &&
						(alTail(ds) == nil) &&
						pairp(alHead(ds)) &&
						(xavA64CspUses(pi, nil) == nil) &&
						(alEqual(nth(1, pi), "h.const") || alTruthy(xavA64CspCopyOpP(nth(1, pi))))) {
						return alNarrow[map[any]any](alPut(m2, alHead(alHead(ds)), xavA64CspConstWord(pi)))
					} else {
						return m2
					}
				},
				m,
				alAt(b, 3),
			)
		},
		map[any]any{},
		alAt(af, 1),
	)
}

// Set of the value names state `st` holds (a register or frame word with its strong or weak token), nil: none.
// local
func xavA64CspHeldNames(st any) map[any]any {
	if (!vecp(st)) {
		return map[any]any{}
	} else {
		add := func(m map[any]any, x any) map[any]any {
			return xavListFold(
				func(m2 map[any]any, nm any) map[any]any {
					return alNarrow[map[any]any](alPut(m2, nm, true))
				},
				m,
				xavA64CspTnames(x),
			)
		}
		return alMapFold(func(m map[any]any, k int64, x any) map[any]any {
			return add(m, x)
		}, xavListFold(
			func(m map[any]any, r any) map[any]any {
				return add(m, alAt(st, r))
			},
			map[any]any{},
			xavA64CspAllSlots(63, nil),
		), alAt(st, 64))
	}
}

// Index of the first instruction of v[i, e) that ends a site scan (xav-a64-csp-site-cut-p), or -1: where the straight
// line after a site call leaves it (code a pass duplicated after the call stays inside its owner's range).
// local
func xavA64CspFirstCut(v []any, i int64, e int64) int64 {
	if (i >= e) {
		return -1
	} else if alTruthy(xavA64CspSiteCutP(alAt(v, i))) {
		return i
	} else {
		return xavA64CspFirstCut(v, alWrap((i + 1)), e)
	}
}

// End of the last non-empty hot range of block `bid` among its positions [0, i] (`best`: the largest so far), or -1.
// local
func xavA64CspBlkLastEnd(hm map[any]any, bid int64, i int64, best int64) int64 {
	if (i < 0) {
		return best
	} else {
		h := alMapGetOr(hm, xavA64CspPk(bid, i), nil)
		return xavA64CspBlkLastEnd(
			hm,
			bid,
			alWrap((i - 1)),
			func() any { if (pairp(h) && (nth(0, h) < nth(1, h)) && (nth(1, h) > best)) { return nth(1, h) }; return best }(),
		)
	}
}

// AIR positions reading a value of identity class `nm` (xav-a64-csp-use-pos over the class members).
// local
func xavA64CspUsePosRoot(af []any, li any, nm string, al map[any]any) []any {
	return alMapFold(func(acc []any, k string, ty any) []any {
		if alEqual(xavA64CspRoot(al, k, 16), nm) {
			return append(xavA64CspUsePos(af, li, k), acc)
		} else {
			return acc
		}
	}, xavA64CspUsePos(af, li, nm), alAt(af, 3))
}

// `(vec af ranges)` of the imap section `im` under prepared module `prep`: the bound AIR function (nil for an AIR-free
// dump or an `a64-aead-hw` leaf) and the range entries, or a diagnostic string.
// local
func xavA64CspBindFn(prep []any, im any, ds any) any {
	fnf := func() any { if pairp(alTail(im)) { return nth(1, im) }; return nil }()
	named := (pairp(fnf) && alEqual(xavA64CspHead(fnf), "fn") && (xavListLen(fnf) == 2))
	nm := func() any { if alTruthy(named) { return xavA64CspAtom(nth(1, fnf)) }; return "" }()
	af := func() any { if alTruthy(named) { return alMapGetOr(alAt(prep, 2), nm, nil) }; return nil }()
	if (alAt(prep, 1) == nil) {
		if ((alTail(im) == nil) && (ds == nil)) {
			return []any{nil, nil}
		} else {
			return "imap/def bindings in a dump without AIR-L"
		}
	} else if (!alTruthy(named)) {
		return "csp-v1 imap does not name its AIR-L function"
	} else if (af == nil) {
		return alCat("csp-v1 imap names no AIR-L function of the dump: ", nm)
	} else if alTruthy(xavAirListHasIdP(alAt(af, 5), "a64-aead-hw")) {
		if ((alTail(alTail(im)) == nil) && (ds == nil)) {
			return []any{nil, nil}
		} else {
			return "an a64-aead-hw leaf carries no AIR binding"
		}
	} else {
		return []any{af, alTail(alTail(im))}
	}
}

// Diagnostic for the `(ev 1 ...)` element `ev` of entry `fent` over machine vector `v` (prepared module `prep`), or nil
// when every csp-v1 record checks.
func xavA64CspCheckEv(prep []any, fent []any, ev any, v []any) *string {
	sec := func() any { if (pairp(ev) && (xavListLen(ev) >= 3)) { return xavA64CspFindSec(alTail(alTail(ev)), nil) }; return "malformed evidence" }()
	okShape := alAnd(
		pairp(sec),
		func() any {
			return alAnd(
				(xavListLen(sec) >= 7),
				func() any {
					return alAnd(
						fixnump(nth(1, sec)),
						func() any {
							return alAnd(
								fixnump(nth(2, sec)),
								func() any {
									return ((nth(1, sec) >= 0) &&
										(nth(2, sec) >= -1) &&
										alEqual(xavA64CspHead(nth(3, sec)), "imap") &&
										alEqual(xavA64CspHead(nth(4, sec)), "def") &&
										alEqual(nth(5, sec), []any{alSym("use")}) &&
										alEqual(xavA64CspHead(nth(6, sec)), "calls"))
								},
							)
						},
					)
				},
			)
		},
	)
	if stringp(sec) {
		return sec
	} else if (!alTruthy(okShape)) {
		return "malformed (csp-v1 N PEND (imap ...) (def ...) (use) (calls ...) site ...) section"
	} else if (!(xavA64CspCallsShapeErr(alTail(nth(6, sec))) == nil)) {
		return xavA64CspCallsShapeErr(alTail(nth(6, sec)))
	} else if (!(xavA64CspSitesShapeErr(xavA64CspDrop(sec, 7)) == nil)) {
		return xavA64CspSitesShapeErr(xavA64CspDrop(sec, 7))
	} else if (!(xavA64CspDefShapeErr(alTail(nth(4, sec))) == nil)) {
		return xavA64CspDefShapeErr(alTail(nth(4, sec)))
	} else {
		bf := xavA64CspBindFn(prep, nth(3, sec), alTail(nth(4, sec)))
		if stringp(bf) {
			return bf
		} else if (!(xavA64CspImapShapeErr(alAt(bf, 1)) == nil)) {
			return xavA64CspImapShapeErr(alAt(bf, 1))
		} else {
			return xavA64CspCheckBody(prep, fent, sec, alAt(bf, 0), alAt(bf, 1), v)
		}
	}
}

// Frame, binding and call checks of a well-formed csp-v1 section `sec` bound to `af` (nil: AIR-free).
// local
func xavA64CspCheckBody(prep []any, fent []any, sec []any, af any, es []any, v []any) *string {
	n := alLen(v)
	nn := nth(1, sec)
	fr := xavA64CspFrame(v)
	cm := xavA64CspCallsMap(alTail(nth(6, sec)), map[any]any{})
	sm := xavA64CspSitesMap(xavA64CspDrop(sec, 7), map[any]any{})
	if (!((alHead(fr) == nn) && (alTail(fr) == nth(2, sec)))) {
		return alCat("csp-v1 frame (N ", alStr(nn), ", PEND ", alStr(nth(2, sec)), ") differs from the prologue (N ", alStr(alHead(fr)), ", PEND ", alStr(alTail(fr)), ")")
	} else if ((nn > 0) && (!(alEqual(nth(1, fent), nn)))) {
		return alCat("csp-v1 N ", alStr(nn), " differs from the entry's counted slots ", alStr(nth(1, fent)))
	} else if stringp(cm) {
		return cm
	} else if stringp(sm) {
		return sm
	} else if (af == nil) {
		return xavA64CspCheckFull(prep, nil, v, cm, sm, nil, alTail(nth(4, sec)), nn, fent)
	} else {
		e1, b := xavA64CspImapCheck(es, af, v)
		if (!(e1 == nil)) {
			return e1
		} else {
			return xavA64CspCheckFull(prep, af, v, cm, sm, b, alTail(nth(4, sec)), nn, fent)
		}
	}
}

// Call inventory, eligibility, def anchors and the site and token checks of an entry (`af` nil: AIR-free). Every
// AIR-bearing function takes the full binding (no binding-free fallback): an imap, call or def record the machine code
// does not match is a rejection.
// local
func xavA64CspCheckFull(prep []any, af any, v []any, cm map[any]any, sm map[any]any, b any, ds []any, nn int64, fent []any) *string {
	n := alLen(v)
	ov := func() any { if vecp(b) { return alAt(b, 0) }; return alApply(vec, xavA64CspNils(n, nil)) }()
	e2, bound := xavA64CspCallsLoop(prep, af, v, 0, n, cm, ov, 0, map[any]any{})
	sp := xavA64CspSpans(v, 0, n, nil, nil, nil, nil)
	e2m := func() any { if ((e2 == nil) && vecp(af)) { return xavA64CspMissingCalls(prep, af, v, alAt(b, 1), alAt(b, 2), bound, 0) }; return nil }()
	if (!(e2 == nil)) {
		return e2
	} else if (!(e2m == nil)) {
		return e2m
	} else if (vecp(af) && alTruthy(xavA64CspEligErr(prep, af, cm, sm, bound, ov))) {
		return xavA64CspEligErr(prep, af, cm, sm, bound, ov)
	} else if alTruthy(xavA64CspSitesLoop(v, sp, 0, n, nn, sm, 0, cm, xavA64CspOrdinary(prep, af, cm))) {
		return xavA64CspSitesLoop(v, sp, 0, n, nn, sm, 0, cm, xavA64CspOrdinary(prep, af, cm))
	} else if (af == nil) {
		return xavA64CspTokens(
			prep,
			nil,
			v,
			cm,
			sm,
			nil,
			map[any]any{},
			map[any]any{},
			nn,
			fent,
			sp,
			map[any]any{},
		)
	} else {
		e3, dm, al := xavA64CspDefsCheck(af, v, ov, bound, sp, ds, alAt(b, 1), cm)
		if (!(e3 == nil)) {
			return e3
		} else {
			return xavA64CspTokens(prep, af, v, cm, sm, b, bound, dm, nn, fent, sp, al)
		}
	}
}

// Map `j -> raw roots` over the safepoint calls of `cm` with an AIR owner in `ov`: the identity-class roots (`eqv`)
// whose members live across the owner's instruction are all raw (an `l.val.bits` copy of a `val`, no `val` member) or
// whose class is pointer-free anywhere (a `b1` or a fixnum, mapped to `b1` in the GC names `gcs`): the call leaves
// their words alone (xav-a64-csp-stale).
// local
func xavA64CspRawRoots(af []any, cm map[any]any, ov []any, eqv map[any]any, gcs map[any]any) map[any]any {
	li := xavA64CspLiveIn(af)
	pf := alMapFold(func(a map[any]any, nm any, ty any) map[any]any {
		if alTruthy(member(alMapGetOr(gcs, xavA64CspRoot(eqv, nm, 16), nil), []any{alSym("b1"), alSym("tag0")})) {
			return alNarrow[map[any]any](alPut(a, nm, true))
		} else {
			return a
		}
	}, map[any]any{}, alAt(af, 3))
	return alMapFold(func(m map[any]any, j int64, r any) map[any]any {
		ow := func() any { if ((j >= 0) && (j < alLen(ov))) { return alAt(ov, j) }; return nil }()
		if (vecp(ow) && (nth(2, r) == 1)) {
			ty := xavListFold(
				func(t1 map[any]any, nm any) map[any]any {
					rt := xavA64CspRoot(eqv, nm, 16)
					if alEqual(alMapGetOr(t1, rt, ""), "val") {
						return t1
					} else {
						return alNarrow[map[any]any](alPut(t1, rt, alMapGetOr(alAt(af, 3), nm, "val")))
					}
				},
				map[any]any{},
				xavA64CspLiveAcross(af, li, alAt(ow, 0), alAt(ow, 1)),
			)
			return alNarrow[map[any]any](alPut(m, j, alMapFold(func(a map[any]any, rt any, t2 any) map[any]any {
				if (alEqual(t2, "val") &&
					(!(alTruthy(member(alMapGetOr(gcs, rt, nil), []any{alSym("b1"), alSym("tag0")}))))) {
					return a
				} else {
					return alNarrow[map[any]any](alPut(a, rt, true))
				}
			}, pf, ty)))
		} else {
			return m
		}
	}, map[any]any{}, cm)
}

// The token abstract interpretation and its check pass (A-CSP-2..6) for one entry.
// local
func xavA64CspTokens(prep []any, af any, v []any, cm map[any]any, sm map[any]any, b any, bound map[any]any, dm map[any]any, nn int64, fent []any, sp []any, al map[any]any) *string {
	n := alLen(v)
	ov := func() any { if vecp(b) { return alAt(b, 0) }; return alApply(vec, xavA64CspNils(n, nil)) }()
	cfg := xavA64CspCfg(v, func() any { if (xavListLen(fent) >= 6) { return nth(5, fent) }; return nil }())
	nb := alLen(alAt(cfg, 0))
	facts := alMapFold(func(m map[any]any, j int64, r any) map[any]any {
		return alNarrow[map[any]any](alPut(m, j, xavA64CspCallFact(af, r)))
	}, map[any]any{}, cm)
	eqv := xavA64CspEqv(af, al)
	gcs := xavA64CspGcNames(eqv, af)
	cdm0 := xavA64CspCanonDefs(func() any { if alHas(dm, -2) { return alDel(dm, -2) }; return dm }(), eqv)
	cdm := func() any { if vecp(af) { return xavA64CspDupValDefs(af, v, ov, eqv, cdm0, 0, n) }; return cdm0 }()
	cx0 := []any{
		cdm,
		facts,
		func() any { if vecp(af) { return alAt(af, 3) }; return nil }(),
		nn,
		map[any]any{},
		func() any { if vecp(af) { return xavA64CspRawRoots(af, cm, ov, eqv, gcs) }; return map[any]any{} }(),
		gcs,
	}
	li := func() any { if vecp(af) { return xavA64CspLiveIn(af) }; return nil }()
	ax := []any{
		af,
		func() any { if vecp(af) { return xavA64CspParamRen(alAt(af, 4), 0, 0, nil, eqv) }; return nil }(),
		ov,
		eqv,
		func() any { if vecp(b) { return alAt(b, 1) }; return map[any]any{} }(),
		v,
		alMapGetOr(dm, -2, map[any]any{}),
		func() any { if vecp(af) { return xavA64CspParamTc(alAt(af, 4), 0, 0, 0, nil, eqv) }; return nil }(),
		gcs,
		func() any { if vecp(af) { return xavA64CspConsts(af) }; return map[any]any{} }(),
		li,
	}
	bstart := func() any { if vecp(b) { return xavA64CspDupStarts(ov, 1, n, xavA64CspBstarts(af, alAt(b, 1))) }; return map[any]any{} }()
	fx0 := xavA64CspFix(
		v,
		cfg,
		cx0,
		ax,
		bstart,
		[]any{0},
		map[any]any{},
		map[any]any{},
		xavA64CspFixSweeps(),
	)
	sg := func() any { if vecp(fx0) { return xavA64CspMoveNames(v, cfg, alAt(fx0, 0), cx0, ax, bstart) }; return map[any]any{} }()
	cx := func() any { if (alLen(sg) == 0) { return cx0 }; return alPut(cx0, 4, sg) }()
	fx_2 := func() any {
		if (alLen(sg) == 0) {
			return fx0
		} else {
			return xavA64CspFix(
				v,
				cfg,
				cx,
				ax,
				bstart,
				[]any{0},
				map[any]any{},
				map[any]any{},
				xavA64CspFixSweeps(),
			)
		}
	}()
	sites := func() any {
		if vecp(fx_2) {
			return alMapFold(func(acc []any, j int64, r any) []any {
				ow := alAt(ov, j)
				if (vecp(ow) && (nth(2, r) == 1)) {
					return alCons([]any{
						j,
						alAt(ow, 0),
						alAt(ow, 1),
						xavA64CspHeldNames(xavA64CspStateAt(v, cfg, alAt(fx_2, 0), cx, ax, bstart, j)),
					}, acc)
				} else {
					return acc
				}
			}, nil, cm)
		} else {
			return nil
		}
	}()
	watch := func() any { if vecp(af) { return xavA64CspWatches(af, li, alAt(b, 1), alAt(b, 2), sites, map[any]any{}, eqv, v, alAt(ax, 9), gcs) }; return map[any]any{} }()
	k := []any{nn, xavA64CspProMap(v, 0, n, nil, -1, -1), v, cx, watch}
	if (!vecp(fx_2)) {
		return "the token fixpoint does not converge"
	} else {
		return xavA64CspCheckBlks(
			v,
			cfg,
			alAt(fx_2, 0),
			cx,
			ax,
			bstart,
			[]any{
				nn,
				alAt(k, 1),
				v,
				alAt(cx, 2),
				watch,
				func() any { if vecp(af) { return alAt(ax, 8) }; return map[any]any{} }(),
				alAt(ax, 6),
				func() any {
					if vecp(af) {
						return xavListFold(
							func(m map[any]any, p any) map[any]any {
								return alNarrow[map[any]any](alPut(m, xavA64CspRoot(eqv, alHead(p), 16), true))
							},
							map[any]any{},
							alAt(af, 4),
						)
					} else {
						return map[any]any{}
					}
				}(),
			},
			0,
			nb,
		)
	}
}

// Fresh-word names `J -> ((fresh . token) ...)` from the def anchors on register moves and frame reloads (first
// fixpoint `ins`): the fresh word `(i . n)` an anchored copy copies is the anchored value's word wherever it flows (its instruction `J = n / 64`
// computes it), so the second fixpoint names it where `J` writes it (xav-a64-csp-step).
// local
func xavA64CspMoveNames(v []any, cfg []any, ins []any, cx []any, ax []any, bstart map[any]any) map[any]any {
	return alMapFold(func(m map[any]any, j int64, ws any) map[any]any {
		op := alHead(alAt(v, j))
		st := func() any {
			if alTruthy(member(
				op,
				[]any{
					alSym("mov-rr"),
					alSym("fmov-dd"),
					alSym("fmov-xd"),
					alSym("fmov-dx"),
					alSym("ldur-x"),
					alSym("ldr-x"),
					alSym("ldur-d"),
					alSym("ldr-d"),
				},
			)) {
				return xavA64CspStateAt(v, cfg, ins, cx, ax, bstart, j)
			} else {
				return nil
			}
		}()
		t0 := func() any {
			if (st == nil) {
				return nil
			} else {
				return xavA64CspCopySrc(
					st,
					alAt(v, j),
					func() any { if pairp(ws) { return alHead(alTail(alHead(ws))) }; return -1 }(),
				)
			}
		}()
		if (pairp(t0) && alEq(alHead(t0), alSym("i")) && pairp(ws)) {
			jj := alShr(alTail(t0), 6)
			return alNarrow[map[any]any](alPut(m, jj, alCons(alCons(t0, alHead(alHead(ws))), alMapGetOr(m, jj, nil))))
		} else {
			return m
		}
	}, map[any]any{}, alAt(cx, 0))
}

// The state just before instruction `j` (its block's fixpoint in-state run up to `j`), or nil when unreached.
// local
func xavA64CspStateAt(v []any, cfg []any, ins []any, cx []any, ax []any, bstart map[any]any, j int64) any {
	b := alAt(alAt(cfg, 2), j)
	s0 := func() any { if (b == nil) { return nil }; return alAt(ins, b) }()
	if (s0 == nil) {
		return nil
	} else {
		return xavA64CspRunBlk(v, alAt(alAt(cfg, 0), b), j, s0, cx, ax, bstart, alAt(alAt(cfg, 0), b))
	}
}

// GC-safe value names of xav-a64-csp-gc-safe-p: the `val` identity-class roots (xav-a64-csp-val-roots), every `b1`
// value (0, or 1: a tag-1 word into page 0, outside every heap; mapped to `b1`) and the root of every class holding an
// `l.fix.word` of a tag-0 word or a value declared a fixnum (xav-a64-csp-fix-names): no heap pointer, mapped to `b1`
// too (xav-a64-csp-fxk-p).
// local
func xavA64CspGcNames(eqv map[any]any, af any) map[any]any {
	if vecp(af) {
		return xavA64CspTag0Prop(
			af,
			eqv,
			xavA64CspEntryFixNames(
				af,
				eqv,
				0,
				16,
				xavListFold(
					func(m map[any]any, b any) map[any]any {
						return xavListFold(
							func(m2 map[any]any, pi []any) map[any]any {
								if (pairp(nth(0, pi)) &&
									pairp(alHead(nth(0, pi))) &&
									((alEqual(nth(1, pi), "l.fix.word") && alTruthy(xavAirClausesHasAttrP(nth(3, pi), "tag0"))) ||
										alTruthy(xavA64CspAirTag0P(pi)))) {
									return alNarrow[map[any]any](alPut(m2, xavA64CspRoot(eqv, alHead(alHead(nth(0, pi))), 16), alSym("tag0")))
								} else {
									return m2
								}
							},
							m,
							alAt(b, 3),
						)
					},
					alMapFold(func(m map[any]any, nm string, x any) map[any]any {
						return alNarrow[map[any]any](alPut(m, xavA64CspRoot(eqv, nm, 16), alSym("tag0")))
					}, alMapFold(func(m map[any]any, nm string, ty any) map[any]any {
						if alEqual(ty, "b1") {
							return alNarrow[map[any]any](alPut(m, nm, alSym("b1")))
						} else {
							return m
						}
					}, xavA64CspValRoots(eqv, alAt(af, 3)), alAt(af, 3)), alAt(af, 11)),
					alAt(af, 1),
				),
			),
			3,
		)
	} else {
		return map[any]any{}
	}
}

// Token names a GC slot may hold: the identity-class root (xav-a64-csp-eqv) of every `val`-typed value (an
// `l.fix.word` of a tag-0 word or a re-typing copy reuses its operand's bits).
// local
func xavA64CspValRoots(eqv map[any]any, vt any) map[any]any {
	if mapp(vt) {
		return alMapFold(func(m map[any]any, nm string, ty any) map[any]any {
			if alEqual(ty, "val") {
				return alNarrow[map[any]any](alPut(m, xavA64CspRoot(eqv, nm, 16), true))
			} else {
				return m
			}
		}, map[any]any{}, vt)
	} else {
		return map[any]any{}
	}
}

// Identity classes of `af`: every destination of a one-operand identity instruction (xav-a64-csp-copy-op-p, or
// `l.fix.word` of a tag-0 word) maps to its operand, extended with the producer's copy bindings `al`; a value's
// class root (xav-a64-csp-root) names its token.
// local
func xavA64CspEqv(af any, al map[any]any) map[any]any {
	if (!vecp(af)) {
		return al
	} else {
		return xavListFold(
			func(m map[any]any, b any) map[any]any {
				return xavListFold(
					func(m2 map[any]any, pi any) map[any]any {
						vs := xavA64CspUses(pi, nil)
						if (pairp(nth(0, pi)) &&
							(alTail(nth(0, pi)) == nil) &&
							(xavListLen(vs) == 1) &&
							(alTruthy(xavA64CspCopyOpP(nth(1, pi))) ||
								(alEqual(nth(1, pi), "l.fix.word") && alTruthy(xavAirClausesHasAttrP(nth(3, pi), "tag0"))))) {
							return alNarrow[map[any]any](alPut(m2, alHead(alHead(nth(0, pi))), alHead(vs)))
						} else {
							return m2
						}
					},
					m,
					alAt(b, 3),
				)
			},
			al,
			alAt(af, 1),
		)
	}
}

// Def map `dm` (`j -> ((name slot strong-p) ...)`) as the token writes `j -> ((token slot . root-p) ...)`: `(v . ROOT)` for an
// anchor inside its instruction's own range, the weak `(w . ROOT)` for one in a neighbour its lowering merged into (a
// weak token proves availability but carries no type), ROOT the name's identity-class root.
// local
func xavA64CspCanonDefs(dm map[any]any, eqv map[any]any) map[any]any {
	return alMapFold(func(m map[any]any, j int64, ws any) map[any]any {
		return alNarrow[map[any]any](alPut(m, j, xavListFold(
			func(a []any, w any) []any {
				return alCons(alCons(alCons(func() any { if alTruthy(nth(2, w)) { return alSym("v") }; return alSym("w") }(), xavA64CspRoot(eqv, nth(0, w), 16)), alCons(nth(1, w), alEqual(xavA64CspRoot(eqv, nth(0, w), 16), nth(0, w)))), a)
			},
			nil,
			ws,
		)))
	}, map[any]any{}, dm)
}

// True when anchor index `j` lies inside the own hot range of the AIR position `ds` = `(bid idx pos)` and the next
// position of the block has code of its own (an empty next range means a two-instruction fusion whose code, owned by
// this position, computes the next instruction's result: the binding is then weak).
// local
func xavA64CspInOwnP(hm map[any]any, ds []any, j int64) bool {
	h := alMapGetOr(hm, xavA64CspPk(nth(0, ds), nth(1, ds)), nil)
	h2 := alMapGetOr(hm, xavA64CspPk(nth(0, ds), alWrap((nth(1, ds) + 1))), nil)
	return (pairp(h) &&
		(j >= nth(0, h)) &&
		(j < nth(1, h)) &&
		(!(pairp(h2) && (nth(0, h2) == nth(1, h2)))))
}

// True when some value of the live set `live` has `nm` as its alias root.
// local
func xavA64CspLiveRootP(live map[any]any, al map[any]any, nm string) bool {
	return alMapFold(func(acc bool, k string, x any) bool {
		return (alTruthy(acc) || alEqual(xavA64CspRoot(al, k, 16), nm))
	}, nil, live)
}

// `(g f sp-p)` call fact of call record `r`: result registers kept fresh (one GPR and one FP result for a single-result
// AIR call, all eight of each otherwise) and whether the call is a safepoint.
// local
func xavA64CspCallFact(af any, r []any) []any {
	o := nth(1, r)
	if (vecp(af) && alEqual(xavA64CspHead(o), "air")) {
		pi := xavA64CspAirIns(af, nth(1, o), nth(2, o))
		if (pairp(pi) && (xavListLen(nth(0, pi)) <= 1)) {
			return []any{1, 1, (nth(2, r) == 1)}
		} else {
			return []any{8, 8, (nth(2, r) == 1)}
		}
	} else {
		return []any{8, 8, (nth(2, r) == 1)}
	}
}

// Root of value name `nm` through the alias map `al` (at most 16 steps).
// local
func xavA64CspRoot(al map[any]any, nm string, k int64) string {
	if ((k <= 0) || (!(alHas(al, nm)))) {
		return nm
	} else {
		return xavA64CspRoot(al, alGet(al, nm), alWrap((k - 1)))
	}
}

// `m` with the start of every duplicate run of the owners ov[j, n) (an instruction owned by a `dup` range whose
// predecessor is no duplicate of the same block) mapped to its block: control entering the copy enters that block (its
// edge renames apply there, a pass placed the copy after other code without a label).
// local
func xavA64CspDupStarts(ov []any, j int64, n int64, m map[any]any) map[any]any {
	if (j >= n) {
		return m
	} else {
		o := alAt(ov, j)
		p := alAt(ov, alWrap((j - 1)))
		return xavA64CspDupStarts(
			ov,
			alWrap((j + 1)),
			n,
			func() any {
				if (vecp(o) &&
					alEqual(alAt(o, 2), "dup") &&
					(!(vecp(p) && alEqual(alAt(p, 2), "dup") && (alAt(p, 0) == alAt(o, 0)))) &&
					(!(alHas(m, j)))) {
					return alPut(m, j, alAt(o, 0))
				} else {
					return m
				}
			}(),
		)
	}
}

// Map `index -> bid` of the start of every AIR block whose hot ranges hold code (the rename points of the token pass).
// local
func xavA64CspBstarts(af []any, hm map[any]any) map[any]any {
	return xavListFold(
		func(m map[any]any, b any) map[any]any {
			bid := alAt(b, 0)
			h0 := alMapGetOr(hm, xavA64CspPk(bid, 0), nil)
			ht := alMapGetOr(hm, xavA64CspPk(bid, alLen(alAt(b, 6))), nil)
			if (pairp(h0) && pairp(ht) && (nth(0, h0) < nth(1, ht)) && (!(alHas(m, nth(0, h0))))) {
				return alNarrow[map[any]any](alPut(m, nth(0, h0), bid))
			} else {
				return m
			}
		},
		map[any]any{},
		alAt(af, 1),
	)
}

// Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against the cold
// safepoint rules under the prepared dump module `lmod` (xav-a64-csp-prep): (values ok msg). A `-v2` dump rejects an
// entry without its 7th evidence element before this shard runs, and a `-v1` dump reaches it only with `--legacy-dump`.
func xavA64CspCheck(fent []any, imap any, cfg any, lmod any) (bool, string) {
	if (!(xavListLen(fent) == 7)) {
		return true, "OK"
	} else {
		prep := func() any { if (vecp(lmod) && (alLen(lmod) > 1) && alEq(alAt(lmod, 0), alSym("csp-prep"))) { return lmod }; return xavA64CspPrep(lmod, nil, nil) }()
		ev := nth(6, fent)
		if (alTruthy(alAt(prep, 4)) &&
			pairp(ev) &&
			(xavListLen(ev) >= 3) &&
			alEqual(xavA64CspFindSec(alTail(alTail(ev)), nil), "evidence lacks its (csp-v1 ...) section")) {
			return true, "OK"
		} else {
			err := xavA64CspCheckEv(
				prep,
				fent,
				ev,
				func() any { if vecp(imap) { return imap }; return alApply(vec, nth(4, fent)) }(),
			)
			if (err == nil) {
				return true, "OK"
			} else {
				return nil, alCat(alStr(nth(0, fent)), ": [A-CSP] ", err)
			}
		}
	}
}

